#!/bin/bash
# Sends the full device trees to the Chromebook, switches the pointer to software and arms mainline for one boot.
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd); W=${WORK:-$HOME/cm1406}
s=$(mktemp); trap 'rm -f "$s"' EXIT
{
cat <<'EOF'
export LC_ALL=C
set -e
share=/usr/local/share/panfrost-dtb/complet
[ -d "$share.orig" ] || cp -a "$share" "$share.orig"
base64 -d <<'B64' | tar -C "$share" -xz --no-same-owner
EOF
fold -w 200 "$W/dtbs-full.b64"; echo
cat <<'EOF'
B64
# The hardware cursor plane shows nothing on this display controller under mainline
sed -i 's/^#\s*Option\s*"SWCursor" "true"/\tOption\t\t"SWCursor" "true"/' /etc/X11/xorg.conf.d/11-modesetting.conf
grep SWCursor /etc/X11/xorg.conf.d/11-modesetting.conf
k=$(cat /etc/velvettools/panfrost-kver)
rm -f "/boot/vmlinux.kpart-initrd-$k"
test-panfrost complet 2>&1 | tail -6
cmp "$share/mt8189-skywalker-tarkin-kb-cm1406-backlight.dtb" "/boot/dtb-$k/mt8189-skywalker-tarkin-kb-cm1406-backlight.dtb" && echo "dtb ok"
md5sum "$share/mt8189-skywalker-tarkin-kb-cm1406-backlight.dtb" | cut -c1-12
d=/dev/$(lsblk -no PKNAME "$(findmnt -no SOURCE /)" | head -1)
f=/boot/vmlinux.kpart-initrd-$k; cmp -n "$(stat -c %s "$f")" "$f" "${d}2" && echo "slot B = mainline"
f=/boot/vmlinux.kpart-initrd-6.6.119-skw-150+; cmp -n "$(stat -c %s "$f")" "$f" "${d}1" && echo "slot A = 6.6"
ls /boot/hash-7* /etc/velvettools/testing 2>&1 || true
cgpt show "$d" | grep -A3 Kernel | grep Attr
sync
EOF
} > "$s"
bash "$here/scripts/cb.sh" "$s"
echo "local $(md5sum "$W/dtbs-full/mt8189-skywalker-tarkin-kb-cm1406-backlight.dtb" | cut -c1-12)"
