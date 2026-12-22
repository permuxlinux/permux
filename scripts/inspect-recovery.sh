#!/bin/bash
# Prints the overlays' content and the ROOT-A directories that matter for the port (read-only).
cd "${WORK:-$HOME/cm1406}/recovery" || exit 1
for f in dt/*tarkin-kb-cm1406.dtbo dt/*tarkin-ca-kb-cm1406.dtbo dt/*tarkin-kb-cm1406-backlight.dtbo; do
  echo "### $f"
  dtc -q -I dtb -O dts "$f" | head -45
done
file root-a.img
for d in / /lib/modules /lib/firmware /lib/firmware/mediatek /lib/firmware/mediatek/mt8189 /lib/firmware/mediatek/mt7925 \
         /usr/share/alsa/ucm /usr/share/vboot/devkeys; do
  echo "### $d"
  debugfs -R "ls -p $d" root-a.img 2>/dev/null | cut -d/ -f6 | tr '\n' ' '
  echo
done
