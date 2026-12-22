
# Installs the newest Permux kernel and settings sent by send-packages.sh, and tries that kernel once from slot 2.
# Slot 1 is not written. On the installation disk it also updates the installer. The user still has to reboot.
export LC_ALL=C DEBIAN_FRONTEND=noninteractive
cd /var/tmp/permux-debs || exit 1
d=/dev/$(lsblk -no PKNAME "$(findmnt -nvo SOURCE /)" | head -1); case $d in *[0-9]) p=${d}p ;; *) p=$d ;; esac
echo "### $(uname -r) on $d, $(uptime -p)"
pgrep -f 'permux-install --config' > /dev/null && { echo "an installation is running"; exit 1; }
newest() { ls "${1}"_*.deb | sort -V | tail -1; }
meta=$(newest linux-image-permux); kpkg=$(dpkg-deb -f "$meta" Depends | grep -oE 'linux-image-[^ ,]+' | head -1)
k=$(dpkg-deb -c "$(newest "$kpkg")" | sed -n 's,.* \./boot/Image-,,p'); a=$(head -c 60000000 "${p}1" | sha256sum)
echo "new kernel: $k"

if [ -d /usr/lib/permux/installer ]; then
  t=$(mktemp -d); dpkg-deb -x "$(newest permux-installer)" "$t"
  for f in permux-install permux-installer-gui; do install -m 755 "$t/usr/lib/permux/installer/$f" "/usr/lib/permux/installer/$f"; done
  rm -rf "$t"; echo "installer updated"
fi

# In its own unit: it goes on if the connection drops
systemd-run --quiet --wait --pipe --unit=permux-update --setenv=DEBIAN_FRONTEND=noninteractive --setenv=LC_ALL=C --working-directory="$PWD" \
  apt-get -q -y --no-install-recommends -o Dpkg::Options::=--force-confnew install "./$(newest permux-hardware)" "./$meta" "./$(newest "$kpkg")" \
  > /var/log/permux-update.log 2>&1; r=$?
grep -E '^(Setting|E:)|rror' /var/log/permux-update.log; [ $r = 0 ] || { tail -15 /var/log/permux-update.log; exit 1; }
[ -z "$(dpkg --audit)" ] && echo "packages ok"
[ "$(uname -r)" != "$k" ] || { echo "this kernel is already running"; exit 0; }
systemd-run --quiet --wait --pipe --unit=permux-try permux-kernel essai "$k" || { tail -15 /var/log/permux-kernel.log; exit 1; }

echo "### what the firmware will read"
root=$(futility vbutil_kernel --verify "${p}2" --verbose | grep -oE 'root=[^ ]+' | head -1); echo "$root"
if ! grep -qwF "$root" /proc/cmdline; then
  cgpt add -i 2 -S 0 -T 0 -P 0 "$d"; echo "WRONG ROOT: slot 2 switched off, the normal kernel will start"; exit 1
fi
[ "$a" = "$(head -c 60000000 "${p}1" | sha256sum)" ] && echo "slot 1 unchanged"
cgpt show "$d" | grep -A1 -E 'Kernel[AB]' | grep -E 'Kernel|priority'; df -h / /boot | tail -2; permux-kernel liste
