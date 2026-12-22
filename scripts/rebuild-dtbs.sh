#!/bin/bash
# Rebuilds only the CM1406 device trees against the existing kernel build and checks the parts that matter.
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd); W=${WORK:-$HOME/cm1406}; export WORK=$W
cp "$here"/kernel/dts/*.dts* "$W/linux-next/arch/arm64/boot/dts/mediatek/"
make -s -C "$W/linux-next" ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- O="$W/build" mediatek/mt8189-tarkin-first.dtb mediatek/mt8189-tarkin-full.dtb
rm -rf "$W/dtbs-first" "$W/dtbs-full"
for v in first full; do bash "$here/scripts/make-tarkin-dtbs.sh" $v "$W/dtbs-$v" | wc -l; done
d=$W/dtbs-full/mt8189-skywalker-tarkin-kb-cm1406-backlight.dtb
fdtget "$d" /soc/usb@11270000 pinctrl-names
fdtget "$d" /soc/pinctrl@10005000/bt-pins/pins-bt-kill pinmux
fdtget "$d" /sound compatible; fdtget "$d" /soc/i2c@11b20000/audio-codec@1a compatible
dtc -q -I dtb -O dts "$d" | grep -cE 'rt5682|rt1019' || true
grep -rnE '0x0489, 0xe11e' "$W/linux-next/drivers/bluetooth" || echo 'BT id 0489:e11e NOT listed'
grep -E 'CONFIG_BT_HCIBTUSB|CONFIG_BT_MTK' "$W/build/.config"
tar -C "$W/dtbs-full" -cz . | base64 -w0 > "$W/dtbs-full.b64"; ls -l "$W/dtbs-full.b64"
