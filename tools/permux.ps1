# Runs tools/permux inside WSL from Windows, as root for the commands that need it.
#   .\tools\permux.ps1 status
param([string]$Command = 'help', [Parameter(ValueFromRemainingArguments)][string[]]$Rest)
$distro = if ($env:PERMUX_WSL) { $env:PERMUX_WSL } else { 'Ubuntu' }
$env:WSL_UTF8 = 1
$root = Split-Path $PSScriptRoot
$linux = (wsl -d $distro -- wslpath -a ($root -replace '\\', '/')).Trim()
$work = if ($env:WORK) { $env:WORK } else { (wsl -d $distro -- sh -c 'echo ~/cm1406').Trim() }
$pass = @("WORK=$work") + @('JOBS', 'KERNEL', 'CB', 'CB_PASS', 'CB_USER', 'BUILD_DIR', 'REPO_DIR', 'KEEP', 'APT_URL', 'REBASE', 'SERVER_HOST', 'SERVER_USER', 'SERVER_PASS', 'SERVER_FOLDER' |
    ForEach-Object { $v = [Environment]::GetEnvironmentVariable($_); if ($v) { "$_=$v" } })
$user = if ($Command -in 'setup', 'image', 'release-files', 'test-installer', 'test-repo', 'test-boot', 'test-splash') { @('-u', 'root') } else { @() }
$Rest = @($Rest | Where-Object { $_ } | ForEach-Object { if (Test-Path $_) { (wsl -d $distro -- wslpath -a ((Resolve-Path $_).Path -replace '\\', '/')).Trim() } else { $_ } })
wsl -d $distro @user -- env @pass bash "$linux/tools/permux" $Command @Rest
exit $LASTEXITCODE
