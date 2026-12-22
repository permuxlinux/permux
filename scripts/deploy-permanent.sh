#!/bin/bash
# Makes the running Panfrost kernel the default (slot A) and keeps 6.6 as the spare (slot B), like the new images.
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd); s=$(mktemp); trap 'rm -f "$s"' EXIT
{
echo "base64 -d > /usr/local/sbin/kernel-secours <<'B64'"; base64 "$here/overlay/usr/local/sbin/kernel-secours"; echo B64
cat <<'EOF'
export LC_ALL=C
set -euo pipefail
chmod 755 /usr/local/sbin/kernel-secours
k=$(uname -r); spare=6.6.119-skw-150+
case $k in *-tarkin*) ;; *) echo "not on the Panfrost kernel"; exit 1 ;; esac
d=/dev/$(lsblk -no PKNAME "$(findmnt -no SOURCE /)" | head -1)
[ "$(lsblk -dno TRAN "$d")" = usb ] || { echo "$d is not the USB SSD"; exit 1; }
new=/boot/vmlinux.kpart-initrd-$k old=/boot/vmlinux.kpart-initrd-$spare
same() { cmp -n "$(stat -c %s "$1")" "$1" "$2"; }
# Slot B must hold the very kernel that is running now, and slot A the spare, before anything is written
same "$new" "${d}2"; same "$old" "${d}1"
[ "$(cat /proc/cmdline | grep -o 'KERNEL_HASH=[0-9a-f]*')" = "$(strings "$new" | grep -o 'KERNEL_HASH=[0-9a-f]*' | head -1)" ] && echo "running kernel = slot B"
cgpt add -i 2 -S 1 -T 2 -P 15 "$d"; sync
dd if="$new" of="${d}1" bs=1M conv=fsync status=none; echo 3 > /proc/sys/vm/drop_caches; same "$new" "${d}1"
cgpt add -i 1 -S 1 -T 2 -P 15 "$d"; sync
cgpt add -i 2 -S 1 -T 0 -P 5 "$d"
dd if="$old" of="${d}2" bs=1M conv=fsync status=none; echo 3 > /proc/sys/vm/drop_caches; same "$old" "${d}2"
cgpt add -i 1 -S 1 -T 2 -P 10 "$d"; sync
rm -f /boot/hash-* /etc/velvettools/testing
grep '^flash=' /etc/velvettools/config
echo "slot A = $k, slot B = $spare"; cgpt show "$d" | grep -A3 Kernel | grep -E 'Label|Attr'
EOF
} > "$s"
bash "$here/scripts/cb.sh" "$s"
