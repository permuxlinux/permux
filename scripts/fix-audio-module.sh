#!/bin/bash
# Fixes the NULL dai_name crash in the MT8189 machine driver, saves it as a patch and rebuilds that module only.
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd); W=${WORK:-$HOME/cm1406}
f=sound/soc/mediatek/mt8189/mt8189-nau8825.c
cd "$W/linux-next"
python3 - "$f" <<'EOF'
import sys
p = sys.argv[1]; s = open(p).read()
old = "\tfor_each_card_prelinks(card, i, dai_link) {\n\t\tif (strcmp(dai_link->name, \"TDM_DPTX_BE\") == 0) {"
new = ("\tfor_each_card_prelinks(card, i, dai_link) {\n"
       "\t\t/* Links the device tree doesn't describe keep the dummy codec, which has no name yet */\n"
       "\t\tif (!dai_link->num_codecs || !dai_link->codecs->dai_name)\n\t\t\tcontinue;\n\n"
       "\t\tif (strcmp(dai_link->name, \"TDM_DPTX_BE\") == 0) {")
if new not in s:
    assert s.count(old) == 1
    open(p, "w").write(s.replace(old, new))
EOF
git diff -- "$f" | tee "$here/kernel/patches/0001-mt8189-nau8825-skip-undescribed-links.patch"
rel=$(cat "$W/build/include/config/kernel.release")
make -s -C "$W/linux-next" ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- O="$W/build" -j"$(nproc)" modules 2>&1 | grep -E 'rror|arning' || true
[ "$rel" = "$(cat "$W/build/include/config/kernel.release")" ] || { echo "kernel release changed"; exit 1; }
ko=$W/build/${f%.c}.ko
modinfo -F vermagic "$ko"; ls -l "$ko"
aarch64-linux-gnu-strip --strip-debug -o "$W/mt8189-nau8825.ko" "$ko"
base64 -w0 "$W/mt8189-nau8825.ko" > "$W/mt8189-nau8825.b64"
