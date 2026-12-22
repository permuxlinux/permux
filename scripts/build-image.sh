#!/bin/bash
# Stage 2, fast: the desktop image + the Permux packages of repo/ + the installer = $WORK/cm1406-permux.img.
# KernelA is the Permux kernel, KernelB the ChromeOS 6.6 one. Run as root with WORK set.
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd); export WORK=${WORK:?set WORK}
. "$here/scripts/image-lib.sh"
img=$WORK/cm1406-permux.img pool=${REPO_DIR:-$here/repo}/pool/main
cp --sparse=always "$WORK/cm1406-desktop.img" "$img"
open_image "$img"

echo "##### packages"
newest() { ls "$pool/$1"_*.deb | sort -V | tail -1; }
mkdir "$m/tmp/debs"
meta=$(newest linux-image-permux)
kpkg=$(dpkg-deb -f "$meta" Depends | grep -oE 'linux-image-[^ ,]+' | head -1)
kernel=$(newest "$kpkg")
kver=$(dpkg-deb -c "$kernel" | sed -n 's,.* \./boot/Image-,,p')
for p in permux permux-{archive,tools,hardware,vaapi,vulkan,opengl,desktop,boot,splash,kde,xfce,installer}; do cp "$(newest $p)" "$m/tmp/debs/"; done
cp "$meta" "$kernel" "$m/tmp/debs/"
have=$(ls "$m/tmp/debs")
in_root apt-get -q update > /dev/null
# shellcheck disable=SC2086
apt_in -o Dpkg::Options::=--force-confnew install $(sed 's,^,/tmp/debs/,' <<< "$have") > "$WORK/image-packages.log" 2>&1 || { tail -30 "$WORK/image-packages.log"; exit 1; }
# Everything else is there because one of these asks for it: that is how "permux desktop only" removes a whole desktop
# shellcheck disable=SC2046
in_root apt-mark auto $(sed 's/_.*//' <<< "$have") $(grep -hv '^#' "$here"/packaging/desktop-{common,kde,xfce}) \
  keyd plymouth power-profiles-daemon systemd-zram-generator libinput-tools iw vainfo mesa-utils-bin libgles2 libvulkan1 \
  python3-pyqt6 python3-gi gir1.2-gtk-3.0 xserver-xorg-video-fbdev > /dev/null
in_root apt-mark manual permux permux-kde permux-xfce permux-installer > /dev/null
in_root dpkg --audit
in_root apt-get clean
echo "kernel $kver"

echo "##### only this kernel and the spare"
for i in "$m"/boot/Image-*; do
  k=${i##*/Image-}
  case $k in "$kver"|"$spare") ;; *) echo "removing $k"; rm -rf "$m/lib/modules/$k" "$m"/boot/*-"$k" "$m"/boot/*-"$k.old" ;; esac
done
rm -rf "$m"/usr/local/sbin/{kernel-secours,test-panfrost} "$m/usr/local/share/panfrost-dtb" "$m"/etc/velvettools/panfrost-*
# A plain grey login screen for XFCE. Without it the one of Debian is used
rm -f "$m/etc/lightdm/slick-greeter.conf"
fix_xfce_panel
# This one came from ChromeOS and may not be published. permux-vaapi has the one of MediaTek
rm -f "$m/usr/lib/firmware/mediatek/mt8189/scp.img"

echo "##### live session"
# The installer never copies these files (LIVE_ONLY in permux-install) nor /home, and removes its own package
install -Dm 644 "$here/installer/permux-installer.desktop" "$m/etc/xdg/autostart/permux-installer.desktop"
echo 'linux ALL=(root) NOPASSWD: /usr/lib/permux/installer/permux-install' > "$m/etc/sudoers.d/permux-live"
chmod 440 "$m/etc/sudoers.d/permux-live"; in_root visudo -c > /dev/null
mkdir -p "$m/etc/sddm.conf.d" "$m/home/linux/.config"
printf '[Autologin]\nUser=linux\nSession=plasma\n' > "$m/etc/sddm.conf.d/permux-live.conf"
printf '[Daemon]\nAutolock=false\nLockOnResume=false\n' > "$m/home/linux/.config/kscreenlockerrc"
# Without a wallet KDE stores the Wi-Fi password in NetworkManager, where the installer can take it from
printf '[Wallet]\nEnabled=false\nFirst Use=false\n' > "$m/home/linux/.config/kwalletrc"
in_root chown -R linux:linux /home/linux
# Empty, not "uninitialized": that word means "first boot" to systemd, which then enables every service again
: > "$m/etc/machine-id"; rm -f "$m/var/lib/dbus/machine-id" "$m/var/lib/systemd/random-seed"

echo "##### kernels"
for k in "$kver" "$spare"; do
  rm -f "$m/boot/vmlinux.kpart-initrd-$k"*
  touch "$m/boot/norebuild"; in_root update-initramfs -u -k "$k" 2>&1 | grep -v 'missing firmware' || true; rm -f "$m/boot/norebuild"
  in_root CUSTOM_ROOT_PARAMETER=root=LABEL=rootpart NO_FLASH=yes vtbuild "$k" > "$WORK/vtbuild.log" 2>&1 || true
  # vtbuild exits with 0 on most errors
  [ -s "$m/boot/vmlinux.kpart-initrd-$k" ] || { tail -20 "$WORK/vtbuild.log"; exit 1; }
  [ "$(stat -c %s "$m/boot/vmlinux.kpart-initrd-$k")" -le $((262144 * 512)) ] || { echo "$k does not fit its partition"; exit 1; }
done
rm -f "$m"/boot/hash-* "$m/etc/velvettools/testing"
i=1
for k in "$kver" "$spare"; do
  dd if=/dev/zero of="${loop}p$i" bs=1M status=none 2>/dev/null || true
  dd if="$m/boot/vmlinux.kpart-initrd-$k" of="${loop}p$i" bs=1M conv=fsync status=none
  i=$((i + 1))
done
df -h "$m" "$m/boot" | tail -2
forget_deleted
close_image
cgpt add -i 1 -S 1 -T 2 -P 10 "$img"
cgpt add -i 2 -S 1 -T 0 -P 5 "$img"
