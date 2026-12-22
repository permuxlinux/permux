#!/bin/bash
# Adds the mainline Panfrost kernel to a copy of the rescue image. The 6.6 kernel stays the default in both slots;
# on the device `sudo vttest <version>` boots mainline once, then the firmware falls back to 6.6.
# Only works on image files, never on a real disk. Run as root with WORK set.
set -euo pipefail

here=$(cd "$(dirname "$0")/.." && pwd)
WORK=${WORK:?set WORK}
export WORK
out=$WORK/build
img=$WORK/cm1406-test.img
kver=$(cat "$out/include/config/kernel.release")

rm -rf "$WORK/modroot" "$WORK/dtbs-first" "$WORK/dtbs-full"
make -s -C "$WORK/linux-next" ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- O="$out" \
  INSTALL_MOD_PATH="$WORK/modroot" INSTALL_MOD_STRIP=1 modules_install
rm -f "$WORK/modroot/lib/modules/$kver"/{build,source}
bash "$here/scripts/make-tarkin-dtbs.sh" first "$WORK/dtbs-first"
bash "$here/scripts/make-tarkin-dtbs.sh" full "$WORK/dtbs-full" >/dev/null

cp --sparse=always "$WORK/cm1406-rescue.img" "$img"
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
mount "${loop}p3" "$m/boot"

cp -r "$WORK/modroot/lib/modules/$kver" "$m/lib/modules/"
chown -R root:root "$m/lib/modules/$kver"
cp "$out/arch/arm64/boot/Image" "$m/boot/Image-$kver"
cp "$out/.config" "$m/boot/config-$kver"
cp "$out/System.map" "$m/boot/System.map-$kver"
share=$m/usr/local/share/panfrost-dtb
mkdir -p "$m/boot/dtb-$kver" "$share/base" "$share/complet"
cp "$WORK"/dtbs-first/*.dtb "$m/boot/dtb-$kver/"
cp "$WORK"/dtbs-first/*.dtb "$share/base/"
cp "$WORK"/dtbs-full/*.dtb "$share/complet/"
install -m 755 "$here/overlay/usr/local/sbin/test-panfrost" "$m/usr/local/sbin/test-panfrost"
echo "$kver" > "$m/etc/velvettools/panfrost-kver"
echo base > "$m/etc/velvettools/panfrost-mode"

mount --bind /dev "$m/dev"
mount -t proc proc "$m/proc"
mount -t sysfs sys "$m/sys"
mount -t tmpfs tmpfs "$m/tmp"
in_root() { chroot "$m" /usr/bin/env PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin "$@"; }
in_root depmod "$kver"
in_root CUSTOM_ROOT_PARAMETER=root=LABEL=rootpart NO_FLASH=yes vtbuild "$kver"
# vtcheck installs a kernel permanently when its hash file matches: keep it away from the experimental one, and
# never let an initramfs update flash a kernel by itself.
rm -f "$m/boot/hash-$kver" "$m/etc/velvettools/testing"
sed -i 's/^flash=auto/flash=manual/' "$m/etc/velvettools/config"

echo "##### French, no suspend"
mv "$m/etc/resolv.conf" "$m/etc/resolv.conf.orig" 2>/dev/null || true
cat /etc/resolv.conf > "$m/etc/resolv.conf"
printf '#!/bin/sh\nexit 101\n' > "$m/usr/sbin/policy-rc.d"; chmod 755 "$m/usr/sbin/policy-rc.d"
in_root apt-get -q update
in_root DEBIAN_FRONTEND=noninteractive apt-get -q -y --no-install-recommends install firefox-esr-l10n-fr hunspell-fr
in_root apt-get clean
rm -f "$m/usr/sbin/policy-rc.d" "$m/etc/resolv.conf"
mv "$m/etc/resolv.conf.orig" "$m/etc/resolv.conf" 2>/dev/null || true
echo 'fr_FR.UTF-8 UTF-8' >> "$m/etc/locale.gen"
in_root locale-gen
echo 'LANG=fr_FR.UTF-8' > "$m/etc/default/locale"
sed -i 's/^XKBLAYOUT=.*/XKBLAYOUT="fr,us"/; s/^XKBVARIANT=.*/XKBVARIANT=","/; s/^XKBOPTIONS=.*/XKBOPTIONS="grp:alt_shift_toggle"/' "$m/etc/default/keyboard"
ln -sf /usr/share/zoneinfo/Europe/Paris "$m/etc/localtime"; echo Europe/Paris > "$m/etc/timezone"
# Resume is unproven on this board
in_root systemctl mask sleep.target suspend.target hibernate.target hybrid-sleep.target
mkdir -p "$m/etc/systemd/logind.conf.d"
printf '[Login]\nHandleLidSwitch=ignore\nHandleLidSwitchExternalPower=ignore\n' > "$m/etc/systemd/logind.conf.d/cm1406.conf"
echo "##### checks"
kpart=$m/boot/vmlinux.kpart-initrd-$kver
ls -l "$kpart"
futility vbutil_kernel --verify "$kpart" | sed -n '/Flags/,$p'
[ "$(stat -c %s "$kpart")" -le $((262144 * 512)) ] && echo "PASS fits the kernel partition"
in_root lsinitramfs "/boot/initrd.img-$kver" | grep -E 'btrfs\.ko|mt7925|panfrost' || echo "NO btrfs module in the initramfs"
find "$m/lib/modules/$kver" -name 'mt7925e*' -o -name 'pcie-mediatek-gen3*' -o -name 'rtw88_8821au*' | sed "s,$m,,"
ls -l "$m/lib/firmware/mediatek/mt7925" 2>/dev/null || echo "NO MT7925 firmware"
ls -l "$m"/usr/lib/aarch64-linux-gnu/dri/{panfrost,mediatek}_dri.so 2>&1 || true
awk '$1=="Package:"{k=$2} $1=="Version:"&&(k=="libgl1-mesa-dri"||k=="mesa-utils"||k=="linux-image-arm64"){print k,$2}' "$m/var/lib/dpkg/status"
grep -rlE 'mali|libmali' "$m/etc/ld.so.conf.d" "$m/etc/environment" "$m/etc/modprobe.d" "$m/etc/X11" 2>/dev/null || true
ls "$m/lib/modules"; df -h "$m" "$m/boot"
sync
umount -R "$m"
btrfs check --readonly "${loop}p4" 2>&1 | tail -3
e2fsck -fn "${loop}p3" | tail -1
losetup -d "$loop"
cgpt show "$img" | grep -A3 Kernel
