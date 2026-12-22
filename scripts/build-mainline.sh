#!/bin/bash
# Configures and cross-compiles the mainline kernel: quigon's trimmed config + what Debian/Velvet OS on Tarkin needs.
# Usage: build-mainline.sh [dtb name...]   (default: both CM1406 trees)
# BUILD_DIR=dir  LOCALVERSION=-name  other output directory and kernel name
# The number of -permuxN goes up by itself when something changed since the kernel in repo/, see kernel-inputs.sh.
set -euo pipefail

here=$(cd "$(dirname "$0")/.." && pwd)
WORK=${WORK:-$HOME/cm1406}
src=$WORK/linux-next out=${BUILD_DIR:-$WORK/build} log=${BUILD_DIR:-$WORK/build}.log
empty=$WORK/empty-initramfs
mkdir -p "$empty" "$out"
inputs=$(bash "$here/scripts/kernel-inputs.sh")
LOCALVERSION=${LOCALVERSION:--permux$(bash "$here/scripts/kernel-inputs.sh" number)}
dtbs=("$@"); [ $# -gt 0 ] || dtbs=(mediatek/mt8189-tarkin-first mediatek/mt8189-tarkin-full)
M=(make -C "$src" ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- O="$out")

bash "$here/refs/lenovo-slim3-chromebook-omarchy/scripts/mainline-config.sh" \
  "$src" "$out" "$empty" CROSS_COMPILE=aarch64-linux-gnu-
# Debian brings its own initramfs in the FIT; the root is btrfs on USB, the Wi-Fi an MT7925. The vcodec clocks are built
# in: the power controller and the IOMMU (so the display and USB) wait for them.
"$src/scripts/config" --file "$out/.config" \
  --set-str INITRAMFS_SOURCE "" --set-str LOCALVERSION "$LOCALVERSION" \
  -e RD_ZSTD -e RD_GZIP -e EXT4_FS -m BTRFS_FS -e BTRFS_FS_POSIX_ACL -m VFAT_FS -m FUSE_FS -m OVERLAY_FS \
  -e USB_STORAGE -e USB_UAS -e BLK_DEV_SD -e USB_HID -e HID_GENERIC -e HID_MULTITOUCH \
  -e USB_XHCI_MTK -e USB_ONBOARD_DEV -m MT7925E -m SND_SOC_RT5645 -m LEDS_CROS_EC -e CROS_KBD_LED_BACKLIGHT \
  -e CHROMEOS_OF_HW_PROBER -e I2C_HID_OF -e MMC_MTK \
  -e COMMON_CLK_MT8189_VCODEC -m MTK_SCP -m RPMSG_MTK_SCP -m VIDEO_MEDIATEK_VCODEC -e DMABUF_HEAPS -e DMABUF_HEAPS_SYSTEM
# merge_config.sh cannot take a path with spaces
fragment=$out/permux.config; cat "$here"/kernel/config/{debian,permux}.config > "$fragment"
"$src/scripts/kconfig/merge_config.sh" -m -O "$out" "$out/.config" "$fragment" > /dev/null
"${M[@]}" -s olddefconfig
lost=$(grep -E '^(CONFIG_|# CONFIG_.* is not set)' "$fragment" | while IFS= read -r l; do
  case $l in
    \#*) o=${l#\# }; ! grep -qE "^${o%% *}=" "$out/.config" || echo "$l" ;;
    *) grep -qxF "$l" "$out/.config" || echo "$l   -> $(grep -E "^(# )?${l%%=*}[= ]" "$out/.config" || echo absent)" ;;
  esac
done)
[ -z "$lost" ] || { echo "kernel/config not applied:"; echo "$lost"; exit 1; }
for o in DRM_PANFROST DRM_MEDIATEK PHY_MTK_EDP COMMON_CLK_MT8189_MFG BTRFS_FS MT7925E USB_STORAGE USB_XHCI_MTK \
         KEYBOARD_CROS_EC CHROMEOS_OF_HW_PROBER MMC_MTK FRAMEBUFFER_CONSOLE I2C_HID_OF SND_SOC_RT5645 MTK_LVTS_THERMAL \
         COMMON_CLK_MT8189_VCODEC MTK_SCP VIDEO_MEDIATEK_VCODEC DMABUF_HEAPS_SYSTEM; do
  grep -E "^CONFIG_$o=" "$out/.config" || echo "NOT SET: $o"
done

cp "$here"/kernel/dts/*.dts* "$src/arch/arm64/boot/dts/mediatek/"
# Touchpad variants are marked fail-needs-probe; the prober has to know the board.
prober=$src/drivers/platform/chrome/chromeos_of_hw_prober.c
grep -q google,tarkin "$prober" || sed -i '0,/^\t\t\.compatible = "google,voltorb",$/s//\t\t.compatible = "google,tarkin",\n\t\t.prober = chromeos_i2c_component_prober,\n\t\t.data = \&chromeos_i2c_probe_dumb_trackpad,\n\t}, {\n&/' "$prober"

for p in "$here"/kernel/patches/*.patch; do
  git -C "$src" apply --reverse --check "$p" 2>/dev/null || git -C "$src" apply "$p"
done

rm -f "$out/arch/arm64/boot/Image" "$out/permux-inputs"
if ! "${M[@]}" -s -j"${JOBS:-$(nproc)}" KCFLAGS=-mtune=cortex-a76.cortex-a55 Image modules "${dtbs[@]/%/.dtb}" > "$log" 2>&1; then
  echo "BUILD FAILED"; grep -nE 'error|Error|undefined' "$log" | head -40; exit 1
fi
grep -E 'arning' "$log" | head -40 || true
"${M[@]}" -s kernelrelease
echo "$inputs" > "$out/permux-inputs"
image=$out/arch/arm64/boot/Image
ls -l "$image" "$out"/arch/arm64/boot/dts/mediatek/*.dtb
# depthcharge decompresses into a fixed buffer; ChromeOS's own kernel is about 33 MB.
size=$(stat -c %s "$image")
[ "$size" -le 33000000 ] && echo "size ok" || echo "WARNING: Image larger than 33 MB"
