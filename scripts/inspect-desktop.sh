#!/bin/bash
# Lists the desktop, login, network, firmware and locale setup of the rescue image (read-only). Run as root with WORK set.
set -uo pipefail
loop=$(losetup -rPf --show "${WORK:?set WORK}/cm1406-rescue.img"); m=$(mktemp -d)
trap 'umount -R "$m" 2>/dev/null; losetup -d "$loop"; rmdir "$m"' EXIT
sleep 1
mount -o ro "${loop}p4" "$m"; mount -o ro,noload "${loop}p3" "$m/boot"
cat "$m/etc/debian_version" "$m/etc/hostname"
echo "##### packages"
awk '$1=="Package:"{k=$2} $1=="Version:"{print k,$2}' "$m/var/lib/dpkg/status" \
  | grep -E '^(xfce4|xfwm4|lightdm|gdm3|sddm|slick|xserver-xorg|xorg|firefox|chromium|network-manager|pipewire|pulseaudio|wireplumber|alsa-ucm|bluez|blueman|mesa|libgl1-mesa|libegl-mesa|task-|velvet|locales|console-setup|keyboard-conf|firmware|sudo|gnome-shell|labwc|zram|onboard|libmali)' 
awk '$1=="Package:"' "$m/var/lib/dpkg/status" | wc -l
echo "##### config"
cat "$m"/etc/apt/sources.list "$m"/etc/apt/sources.list.d/* 2>/dev/null
cat "$m/etc/default/keyboard" "$m/etc/default/locale" "$m/etc/locale.gen" 2>/dev/null | grep -v '^#'
grep -E ':[0-9]{4}:' "$m/etc/passwd"
readlink "$m/etc/systemd/system/default.target" "$m/etc/systemd/system/display-manager.service"
ls "$m/etc/systemd/system/multi-user.target.wants" "$m/etc/lightdm" "$m/etc/lightdm/lightdm.conf.d" "$m/etc/X11/xorg.conf.d" 2>/dev/null
cat "$m"/etc/X11/xorg.conf.d/* 2>/dev/null
cat "$m/etc/velvettools/"* 2>/dev/null
echo "##### firmware / audio"
ls "$m/lib/firmware/mediatek" | head -80
ls "$m/lib/firmware/mediatek/mt7925" "$m/lib/firmware/mediatek/mt8189"
ls "$m"/usr/share/alsa/ucm2/conf.d | grep -i mt81
cat "$m"/etc/modprobe.d/* 2>/dev/null | grep -v '^#'
df -h "$m" "$m/boot"
