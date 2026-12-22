#!/bin/bash
# Extracts KERN-A, its FIT contents and the needed ROOT-A files from the ChromeOS recovery zip.
# The recovery zip is only read. Output goes to $WORK (Linux filesystem, for speed).
set -euo pipefail

here=$(cd "$(dirname "$0")/.." && pwd)
WORK=${WORK:-$HOME/cm1406}
out=$WORK/recovery
zip=$(ls "$here"/utils/*skywalker*.bin.zip)
mkdir -p "$out"

if [ ! -f "$out/kern-a.bin" ] || [ ! -f "$out/root-a.img" ]; then
  python3 - "$zip" "$out" <<'EOF'
import struct, sys, zipfile
src, out = sys.argv[1:]
SECTOR = 512
with zipfile.ZipFile(src) as z, z.open(z.infolist()[0]) as f:
    head = f.read(1 << 20)
    lba, count, size = struct.unpack("<QII", head[512 + 72:512 + 88])
    want = {}
    for i in range(count):
        e = head[lba * SECTOR + i * size:lba * SECTOR + (i + 1) * size]
        name = e[56:128].decode("utf-16le").rstrip("\0")
        if name in ("KERN-A", "ROOT-A"):
            first, last = struct.unpack("<QQ", e[32:48])
            want[name] = (first * SECTOR, (last + 1) * SECTOR)
    pos = len(head)
    for name, (start, end) in sorted(want.items(), key=lambda kv: kv[1]):
        while pos < start:
            pos += len(f.read(min(1 << 24, start - pos)))
        path = f"{out}/{name.lower()}" + (".bin" if name == "KERN-A" else ".img")
        with open(path, "wb") as o:
            while pos < end:
                buf = f.read(min(1 << 24, end - pos))
                if not buf:
                    sys.exit(f"unexpected end of image in {name}")
                o.write(buf)
                pos += len(buf)
        print("wrote", path)
EOF
fi

cd "$out"
futility vbutil_kernel --verify kern-a.bin | tee kern-a.info
futility vbutil_kernel --get-vmlinuz kern-a.bin --vmlinuz-out kernel.itb
dumpimage -l kernel.itb > fit.txt

rm -rf dt && mkdir dt
python3 - fit.txt <<'EOF' > images.tsv
import re, sys
for m in re.finditer(r"^ Image (\d+) \((.+?)\)\n((?:  .*\n)+)", open(sys.argv[1]).read(), re.M):
    d = re.search(r"Description:\s+(.*)", m[3])
    t = re.search(r"Type:\s+(.*)", m[3])
    c = re.search(r"Compression:\s+(.*)", m[3])
    print(m[1], m[2], d[1] if d else "-", t[1] if t else "-", c[1] if c else "-", sep="\t")
EOF
cat images.tsv | grep -iE 'tarkin|kernel' || true
