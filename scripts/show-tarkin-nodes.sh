#!/bin/bash
# Prints the eMMC, USB hub and keyboard parts of the merged CM1406 device tree (SKU 4101 variant).
set -euo pipefail
cd "${WORK:-$HOME/cm1406}/recovery"
dtb=merged/mt8189-skywalker-tarkin-kb-cm1406-backlight.dtb
dtc -q -I dtb -O dts "$dtb" > dt/kb.dts
node() { awk -v n="$1" 'index($0,n" {"){p=1} p{print; o=gsub(/{/,"{"); c=gsub(/}/,"}"); d+=o-c; if(d==0) exit}' dt/kb.dts; }
for n in 'mmc@11230000' 'mmc0-default-pins' 'mmc0-uhs-pins' 'usb@11260000' 'usb-hub-pins' 'keyboard-controller' 'backlight'; do
  echo "##### $n"; node "$n" | cut -c1-2500
done
for d in merged/*.dtb; do
  n=$(fdtget "$d" /__symbols__ keyboard_controller)
  echo "$(basename "$d") keymap $(fdtget -t x "$d" "$n" linux,keymap | md5sum | cut -c1-8) physmap $(fdtget -t x "$d" "$n" function-row-physmap | md5sum | cut -c1-8)"
done
grep -nE 'trackpad@|swing' dt/kb.dts
cd ../linux-next/arch/arm64/boot/dts/mediatek
sed -n 588,622p mt8189.dtsi
sed -n 210,234p mt8391-genio-common.dtsi
sed -n 476,540p mt8391-genio-common.dtsi
