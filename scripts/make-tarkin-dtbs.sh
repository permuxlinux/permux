#!/bin/bash
# Makes one mainline device tree per CM1406 keyboard variant: takes the compiled tree and copies the SKU compatibles,
# the keymap and the keyboard backlight from ChromeOS's merged trees. Same file names as the 6.6 ones, so
# /etc/velvettools/dtbs matches both kernels.
# Usage: make-tarkin-dtbs.sh first|full <output dir>
set -euo pipefail
WORK=${WORK:-$HOME/cm1406}
base=${BUILD_DIR:-$WORK/build}/arch/arm64/boot/dts/mediatek/mt8189-tarkin-$1.dtb
out=$2
mkdir -p "$out"
kb=/soc/spi@11010800/ec@0/keyboard-controller
fdtget "$base" "$kb" compatible >/dev/null
for ref in "$WORK"/recovery/merged/*.dtb; do
  d=$out/$(basename "$ref")
  # Room for the longer properties
  dtc -q -I dtb -O dtb -p 4096 -o "$d" "$base"
  fdtput -t s "$d" / compatible $(fdtget "$ref" / compatible)
  for p in linux,keymap function-row-physmap; do
    fdtput -t x "$d" "$kb" "$p" $(fdtget -t x "$ref" "$kb" "$p")
  done
  case $ref in
    *-backlight*)
      fdtput -c "$d" "${kb%/*}/keyboard-backlight"
      fdtput -t s "$d" "${kb%/*}/keyboard-backlight" compatible google,cros-kbd-led-backlight ;;
  esac
  for p in linux,keymap function-row-physmap; do
    [ "$(fdtget -t x "$d" "$kb" "$p")" = "$(fdtget -t x "$ref" "$kb" "$p")" ] || { echo "MISMATCH $d $p"; exit 1; }
  done
  [ "$(fdtget "$d" / compatible)" = "$(fdtget "$ref" / compatible)" ] || { echo "MISMATCH $d compatible"; exit 1; }
  echo "$(basename "$d"): $(fdtget "$d" / compatible | cut -d' ' -f1)..."
done
