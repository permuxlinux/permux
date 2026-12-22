#!/bin/bash
# Stage 1, slow: up-to-date Debian with KDE, XFCE and Brave in French, without the Permux kernel and packages.
# Result: $WORK/cm1406-desktop.img, reused until REBASE=yes. Run as root with WORK set.
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd); export WORK=${WORK:?set WORK}
. "$here/scripts/image-lib.sh"
# Renamed at the very end: an interrupted build is never reused
img=$WORK/cm1406-desktop.part
list() { local f; for f in "$@"; do grep -v '^#' "$here/packaging/$f"; done; }

cp --sparse=always "$WORK/cm1406-rescue.img" "$img"
# Room for KDE: 2 GB more, all for the root partition
truncate -s +2G "$img"
sgdisk -e "$img" > /dev/null
start=$(cgpt show -i 4 -b "$img")
cgpt add -i 4 -s $(( ($(stat -c %s "$img") / 512 - start - 2048) / 2048 * 2048 )) "$img"
open_image "$img"
btrfs filesystem resize max "$m"

# vtcheck installs a kernel by itself when its hash file matches, and an initramfs update must not write a slot
rm -f "$m"/boot/hash-* "$m/etc/velvettools/testing"
sed -i 's/^flash=auto/flash=manual/' "$m/etc/velvettools/config"
touch "$m/boot/norebuild"

echo "##### without the parts nobody uses here"
in_root apt-get -q update
# Firmware: this Chromebook only needs MediaTek; Realtek and Ralink are for USB adapters
# shellcheck disable=SC2046
apt_in purge task-xfce-desktop task-desktop tasksel firefox-esr 'firefox-esr-l10n-*' debian-faq doc-debian reportbug onboard glmark2-x11 \
  quodlibet exfalso xsane xfburn orca synaptic gnome-system-monitor gnome-system-tools inetutils-telnet traceroute wamerican \
  'exim4*' bsd-mailx \
  $(in_root dpkg-query -W -f '${Package}\n' 'firmware-*' | grep -vxE 'firmware-(mediatek|realtek|misc-nonfree|ath9k-htc|carl9170|linux-free)')
in_root apt-mark manual firmware-mediatek firmware-realtek firmware-misc-nonfree > /dev/null
apt_in -o Dpkg::Options::=--force-confold full-upgrade

echo "##### Brave, from its own APT repository, instead of Firefox"
apt_in install curl ca-certificates
in_root curl -fsSLo /usr/share/keyrings/brave-browser-archive-keyring.gpg https://brave-browser-apt-release.s3.brave.com/brave-browser-archive-keyring.gpg
in_root curl -fsSLo /etc/apt/sources.list.d/brave-browser-release.sources https://brave-browser-apt-release.s3.brave.com/brave-browser.sources
in_root apt-get -q update

echo "##### both desktops, and what the Permux packages depend on"
# shellcheck disable=SC2046
apt_in -o Dpkg::Options::=--force-confold install $(list desktop-common desktop-kde desktop-xfce) \
  keyd plymouth power-profiles-daemon systemd-zram-generator libinput-tools iw vainfo mesa-utils-bin libgles2 libvulkan1 \
  python3-pyqt6 python3-gi gir1.2-gtk-3.0
apt_in autoremove --purge
in_root systemctl disable lightdm.service || true
in_root systemctl enable sddm.service
echo /usr/bin/sddm > "$m/etc/X11/default-display-manager"
in_root systemctl disable NetworkManager-wait-online.service || true
printf '[Layout]\nLayoutList=fr,us\nUse=true\nOptions=grp:alt_shift_toggle\nResetOldOptions=true\n' > "$m/etc/xdg/kxkbrc"
printf '\n[Plugins]\nblurEnabled=false\ncontrastEnabled=false\n' >> "$m/etc/xdg/kwinrc"
printf '\n[KDE]\nAnimationDurationFactor=0.5\n' >> "$m/etc/xdg/kdeglobals"
echo permux > "$m/etc/hostname"; sed -i 's/changeme/permux/' "$m/etc/hosts"

echo "##### French, no suspend in the live session"
echo 'fr_FR.UTF-8 UTF-8' >> "$m/etc/locale.gen"
in_root locale-gen
echo 'LANG=fr_FR.UTF-8' > "$m/etc/default/locale"
sed -i 's/^XKBLAYOUT=.*/XKBLAYOUT="fr,us"/; s/^XKBVARIANT=.*/XKBVARIANT=","/; s/^XKBOPTIONS=.*/XKBOPTIONS="grp:alt_shift_toggle"/' "$m/etc/default/keyboard"
ln -sf /usr/share/zoneinfo/Europe/Paris "$m/etc/localtime"; echo Europe/Paris > "$m/etc/timezone"
# From a USB disk, which may not be back in time after a resume. The installer allows it on the internal storage
in_root systemctl mask sleep.target suspend.target hibernate.target hybrid-sleep.target
mkdir -p "$m/etc/systemd/logind.conf.d"
printf '[Login]\nHandleLidSwitch=ignore\nHandleLidSwitchExternalPower=ignore\n' > "$m/etc/systemd/logind.conf.d/cm1406.conf"

in_root apt-get clean
rm -f "$m/boot/norebuild"
df -h "$m" | tail -1
close_image
mv "$img" "$WORK/cm1406-desktop.img"
echo "DESKTOP IMAGE OK"