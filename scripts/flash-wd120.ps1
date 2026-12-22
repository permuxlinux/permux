# Ecrit l'image sur le SSD USB WD 120 Go (confirme par l'utilisateur) et relit tout pour verifier. A lancer en administrateur.
# -Previous : image que le disque contient deja, deja verifiee. Seuls les blocs qui different sont alors ecrits, puis relus.
param([Parameter(Mandatory)][string]$Image, [Parameter(Mandatory)][string]$Log, [string]$Previous)
$ErrorActionPreference = 'Stop'
Start-Transcript -Path $Log -Force | Out-Null
$src = $null; $dst = $null; $old = $null
try {
    $found = @(Get-Disk | Where-Object {
        $_.BusType -eq 'USB' -and $_.FriendlyName -like 'WDC WDS1*20G2G0B*' -and
        $_.Size -gt 115e9 -and $_.Size -lt 125e9 -and -not $_.IsBoot -and -not $_.IsSystem })
    if ($found.Count -ne 1) { throw "WD 120 Go USB : $($found.Count) disque(s) trouve(s), arret." }
    $disk = $found[0]
    $len = (Get-Item -LiteralPath $Image).Length
    if ($len % 512 -ne 0 -or $len -gt $disk.Size) { throw "Taille d'image invalide : $len" }
    "Cible : disque $($disk.Number) $($disk.FriendlyName) $($disk.Size) octets"

    if (-not $Previous -and $disk.PartitionStyle -ne 'RAW') { Clear-Disk -Number $disk.Number -RemoveData -RemoveOEM -Confirm:$false }

    $chunk = 4MB
    $buf = New-Object byte[] $chunk
    $src = [IO.File]::OpenRead($Image)
    $dst = New-Object IO.FileStream("\\.\PhysicalDrive$($disk.Number)", [IO.FileMode]::Open, [IO.FileAccess]::ReadWrite, [IO.FileShare]::ReadWrite, $chunk)

    function Read-Full($stream, $buffer, $count) {
        $n = 0
        while ($n -lt $count) { $r = $stream.Read($buffer, $n, $count - $n); if ($r -le 0) { throw 'Lecture incomplete' }; $n += $r }
    }

    if ($Previous) {
        Add-Type -Namespace Native -Name Mem -MemberDefinition '[DllImport("msvcrt.dll", CallingConvention = CallingConvention.Cdecl)] public static extern int memcmp(byte[] a, byte[] b, UIntPtr n);'
        $old = [IO.File]::OpenRead($Previous)
        if ($old.Length -ne $len) { throw 'Les deux images n''ont pas la meme taille.' }
        $was = New-Object byte[] $chunk; $now = New-Object byte[] $chunk; $changed = @()
        for ($pos = [long]0; $pos -lt $len; $pos += $n) {
            $n = [int][Math]::Min([long]$chunk, [long]($len - $pos))
            Read-Full $src $buf $n; Read-Full $old $was $n
            if ([Native.Mem]::memcmp($buf, $was, [UIntPtr][uint32]$n) -eq 0) { continue }
            $null = $dst.Seek($pos, 'Begin'); Read-Full $dst $now $n
            if ([Native.Mem]::memcmp($now, $was, [UIntPtr][uint32]$n) -ne 0) { throw "Le disque ne contient pas l'image precedente (position $pos)." }
            $null = $dst.Seek($pos, 'Begin'); $dst.Write($buf, 0, $n); $changed += $pos
        }
        $dst.Flush($true)
        foreach ($pos in $changed) {
            $n = [int][Math]::Min([long]$chunk, [long]($len - $pos))
            $null = $src.Seek($pos, 'Begin'); Read-Full $src $buf $n
            $null = $dst.Seek($pos, 'Begin'); Read-Full $dst $now $n
            if ([Native.Mem]::memcmp($now, $buf, [UIntPtr][uint32]$n) -ne 0) { throw "VERIFICATION ECHOUEE (position $pos)" }
        }
        "$($changed.Count) blocs de 4 Mo ecrits et relus"
        'RESULTAT OK'
        return
    }

    # Le premier bloc (table de partitions) part en dernier, pour que Windows ne monte rien pendant l'ecriture.
    $first = New-Object byte[] $chunk
    Read-Full $src $first $chunk
    $null = $dst.Seek($chunk, 'Begin')
    for ($pos = [long]$chunk; $pos -lt $len; $pos += $n) {
        $n = [int][Math]::Min([long]$chunk, [long]($len - $pos))
        Read-Full $src $buf $n
        $dst.Write($buf, 0, $n)
    }
    $dst.Flush($true)
    $null = $dst.Seek(0, 'Begin')
    $dst.Write($first, 0, $chunk)
    $dst.Flush($true)
    'Ecriture terminee, relecture...'

    $a = [Security.Cryptography.SHA256]::Create(); $b = [Security.Cryptography.SHA256]::Create()
    $null = $src.Seek(0, 'Begin'); $null = $dst.Seek(0, 'Begin')
    for ($pos = [long]0; $pos -lt $len; $pos += $n) {
        $n = [int][Math]::Min([long]$chunk, [long]($len - $pos))
        Read-Full $src $buf $n; $null = $a.TransformBlock($buf, 0, $n, $null, 0)
        Read-Full $dst $buf $n; $null = $b.TransformBlock($buf, 0, $n, $null, 0)
    }
    $null = $a.TransformFinalBlock($buf, 0, 0); $null = $b.TransformFinalBlock($buf, 0, 0)
    $ha = [BitConverter]::ToString($a.Hash); $hb = [BitConverter]::ToString($b.Hash)
    "image  $ha"; "disque $hb"
    if ($ha -ne $hb) { throw 'VERIFICATION ECHOUEE' }
    'RESULTAT OK'
} catch {
    "RESULTAT ECHEC : $_"
} finally {
    if ($dst) { $dst.Dispose() }
    if ($src) { $src.Dispose() }
    if ($old) { $old.Dispose() }
    Stop-Transcript | Out-Null
}
