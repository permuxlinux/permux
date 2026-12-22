#!/bin/bash
# Builds the CM1406 rescue image: Velvet OS test image + merged CM1406 device trees (ChromeOS 6.6 kernel).
# Only works on image files, never on a real disk. Run as root with WORK set.
set -euo pipefail

here=$(cd "$(dirname "$0")/.." && pwd)
WORK=${WORK:?set WORK}
kver=6.6.119-skw-150+
img=$WORK/cm1406-rescue.img
dtbs=$WORK/recovery/merged

cp --sparse=always "$WORK/velvet-orig.img" "$img"
# The stock root filesystem is full; 7 GB still fits an 8 GB stick.
truncate -s 7000000000 "$img"
echo ', +' | sfdisk --no-reread -q -N 4 "$img"

loop=$(losetup -Pf --show "$img")
m=$(mktemp -d)
cleanup() {
  umount -R "$m" 2>/dev/null || true
  losetup -d "$loop" 2>/dev/null || true
  rmdir "$m" 2>/dev/null || true
}
trap cleanup EXIT
sleep 1

mount -o compress-force=zstd,noatime "${loop}p4" "$m"
btrfs filesystem resize max "$m"
mount "${loop}p3" "$m/boot"

cp -v "$dtbs"/*.dtb "$m/boot/dtb-$kver/"
# Read by vtbuild, so kernels rebuilt later (updates, vtinstall to the eMMC) keep the CM1406 trees.
echo 'mt8189-skywalker-tarkin-*cm1406*.dtb' > "$m/etc/velvettools/dtbs"
echo -n 'console=tty1 rootwait ro fsck.fix=yes fsck.repair=yes net.ifnames=0 ipv6.disable=1 loglevel=6 panic=10' \
  > "$m/boot/cmdline-custom"

mount --bind /dev "$m/dev"
mount -t proc proc "$m/proc"
mount -t sysfs sys "$m/sys"
mount -t tmpfs tmpfs "$m/tmp"
chroot "$m" /usr/bin/env PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
  CUSTOM_ROOT_PARAMETER=root=LABEL=rootpart NO_FLASH=yes vtbuild "$kver"

kpart=$m/boot/vmlinux.kpart-initrd-$kver
# Both slots get the same kernel: the stock table tries KernelB first.
for p in 1 2; do
  dd if=/dev/zero of="${loop}p$p" bs=1M status=none 2>/dev/null || true
  dd if="$kpart" of="${loop}p$p" bs=1M conv=fsync status=none
done
rm -f "$kpart.old"

futility vbutil_kernel --get-vmlinuz "${loop}p1" --vmlinuz-out "$WORK/rescue.itb"
futility vbutil_kernel --verify "${loop}p1" | sed -n '/Flags/,$p'
dumpimage -l "$WORK/rescue.itb" | grep -E 'Description|Configuration|FDT' | head -40
df -h "$m" "$m/boot"
ls "$m/lib/modules/$kver" >/dev/null
find "$m/lib/modules/$kver" -name 'mt7925e*' -o -name 'btmtk*' -o -name 'panfrost*' -o -name 'mt8189*' | sed "s,$m,,"
sync
umount -R "$m"
btrfs check --readonly "${loop}p4" 2>&1 | tail -4
e2fsck -fn "${loop}p3" | tail -2
losetup -d "$loop"
cgpt show "$img"
