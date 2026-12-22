#!/bin/bash
# Unpacks the Tarkin device trees from the recovery FIT and merges the overlays of every CM1406
# configuration into plain DTBs, because velvet-tools' vtbuild only takes .dtb files.
# Each merged DTB lists its SKUs in the root compatible, so depthcharge can pick the right one.
set -euo pipefail

WORK=${WORK:-$HOME/cm1406}
cd "$WORK/recovery"
rm -rf dt merged
mkdir -p dt merged

while IFS=$'\t' read -r idx node desc type comp; do
  case "$desc" in
    *tarkin*)
      dumpimage -T flat_dt -p "$idx" -o "dt/$desc.lz4" kernel.itb > /dev/null
      lz4 -dqf "dt/$desc.lz4" "dt/$desc"
      rm "dt/$desc.lz4"
      ;;
  esac
done < images.tsv

python3 - <<'EOF'
import subprocess
def run(*a):
    return subprocess.run(a, check=True, capture_output=True, text=True).stdout.strip()
names = {}
for line in open("images.tsv"):
    idx, node, desc, *_ = line.rstrip("\n").split("\t")
    names[node] = desc
prefix = "mt8189-skywalker-tarkin"
for conf in run("fdtget", "-l", "kernel.itb", "/configurations").split():
    path = "/configurations/" + conf
    fdts = [names[n] for n in run("fdtget", "kernel.itb", path, "fdt").split()]
    if fdts[0] != prefix + ".dtb" or not any("cm1406" in f for f in fdts):
        continue
    skus = run("fdtget", "kernel.itb", path, "compatible").split()
    ts = "-ts" if any("touchscreen" in f for f in fdts) else ""
    last = fdts[-1][len(prefix) + 1:-len(".dtbo")]
    out = f"merged/{prefix}-{last}{ts}.dtb"
    run("fdtoverlay", "-i", "dt/" + fdts[0], "-o", out, *["dt/" + f for f in fdts[1:]])
    run("fdtput", "-t", "s", out, "/", "compatible", *skus, "google,tarkin", "mediatek,mt8189")
    print(out)
    print("   ", run("fdtget", out, "/", "compatible"))
EOF
