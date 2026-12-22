#!/bin/bash
# Unpacks the Velvet OS test image and shows its layout, boot files and tools (mounted read-only). Run as root.
set -euo pipefail

here=$(cd "$(dirname "$0")/.." && pwd)
WORK=${WORK:?set WORK}
img=$WORK/velvet-orig.img
[ -f "$img" ] || { gzip -dc "$here"/downloads/chromebook_skywalker-*.img.gz > "$img.part"; mv "$img.part" "$img"; }
cgpt show "$img"

loop=$(losetup -Pf --show -r "$img")
m=$(mktemp -d)
trap 'umount -R "$m" 2>/dev/null || true; losetup -d "$loop"; rmdir "$m"' EXIT
sleep 1
lsblk -o NAME,SIZE,FSTYPE,LABEL "$loop"
mount -o ro "${loop}p4" "$m"
mount -o ro,noload "${loop}p3" "$m/boot"

futility vbutil_kernel --verify "${loop}p1" | sed -n '/Preamble/,$p'
ls -la "$m/boot" "$m"/boot/dtb-*
cat "$m/etc/fstab"
ls "$m/lib/modules" "$m/etc/velvettools" 2>/dev/null || true
cat "$m"/boot/cmdline* "$m"/etc/modprobe.d/* 2>/dev/null || true
ls "$m/lib/firmware/mediatek" | head -60
ls "$m/lib/firmware/mediatek/mt7925" || true
chroot_pkgs='velvet-tools libgl1-mesa-dri network-manager firmware-mediatek u-boot-tools vboot-kernel-utils rsync gdisk cgpt mesa-utils'
for p in $chroot_pkgs; do
  awk -v p="$p" '$1=="Package:"{k=$2} $1=="Version:"&&k==p{print p, $2}' "$m/var/lib/dpkg/status"
done
df -h "$m" "$m/boot"
