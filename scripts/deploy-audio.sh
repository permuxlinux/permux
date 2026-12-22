#!/bin/bash
# Installs the fixed machine driver on the Chromebook (still blacklisted at boot) and arms mainline for one boot.
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd); W=${WORK:-$HOME/cm1406}
s=$(mktemp); trap 'rm -f "$s"' EXIT
{
cat <<'EOF'
export LC_ALL=C
set -e
k=$(cat /etc/velvettools/panfrost-kver)
f=/lib/modules/$k/kernel/sound/soc/mediatek/mt8189/mt8189-nau8825.ko
[ -f "/root/mt8189-nau8825.ko.orig" ] || cp "$f" /root/mt8189-nau8825.ko.orig
base64 -d > "$f" <<'B64'
EOF
fold -w 200 "$W/mt8189-nau8825.b64"; echo
cat <<'EOF'
B64
md5sum "$f"; depmod "$k"
grep -r nau8825 /etc/modprobe.d
test-panfrost complet 2>&1 | grep -E 'copied|Prêt|rror'
d=/dev/$(lsblk -no PKNAME "$(findmnt -no SOURCE /)" | head -1)
i=/boot/vmlinux.kpart-initrd-$k; cmp -n "$(stat -c %s "$i")" "$i" "${d}2" && echo "slot B = mainline"
cgpt show "$d" | grep -A3 Kernel | grep Attr
ls /boot/hash-7* 2>&1 || true
sync
EOF
} > "$s"
bash "$here/scripts/cb.sh" "$s"
md5sum "$W/mt8189-nau8825.ko"
