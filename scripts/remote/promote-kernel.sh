# Makes the kernel last sent by deploy-kernel.sh (kept in /boot) the default in slot A, and 6.6 the spare in slot B.
# Run it only after that kernel has booted once.
export LC_ALL=C
set -euo pipefail
echo "running: $(uname -v)"
k=$(cat /etc/velvettools/panfrost-kver); spare=6.6.119-skw-150+
d=/dev/$(lsblk -no PKNAME "$(findmnt -no SOURCE /)" | head -1)
[ "$(lsblk -dno TRAN "$d")" = usb ]
new=/boot/vmlinux.kpart-initrd-$k old=/boot/vmlinux.kpart-initrd-$spare
echo "to install: $(grep -aoE -m1 '#[0-9]+ SMP PREEMPT_DYNAMIC [A-Za-z]{3} [A-Za-z]{3} [0-9: ]+' "/boot/Image-$k" | head -1)"
same() { cmp -n "$(stat -c %s "$1")" "$1" "$2"; }
put() { dd if="$1" of="$2" bs=1M conv=fsync status=none; echo 3 > /proc/sys/vm/drop_caches; same "$1" "$2"; }
# The new kernel goes to slot B first, so one good Panfrost kernel exists at every moment
put "$new" "${d}2"; cgpt add -i 2 -S 1 -T 2 -P 15 "$d"; sync
put "$new" "${d}1"; cgpt add -i 1 -S 1 -T 2 -P 15 "$d"; sync
cgpt add -i 2 -S 1 -T 0 -P 5 "$d"; put "$old" "${d}2"
cgpt add -i 1 -S 1 -T 2 -P 10 "$d"; sync
rm -f /boot/hash-* /etc/velvettools/testing
echo "slot A = new kernel, slot B = 6.6"; cgpt show "$d" | grep -E 'Kernel[AB]|priority'
systemctl disable NetworkManager-wait-online.service exim4.service 2>&1 | grep -i removed
for s in /sys/bus/usb/devices/*; do [ -f $s/product ] && grep -q RTL9201 $s/product && echo "SSD link: $(cat $s/speed)M"; done
dd if=$d of=/dev/null bs=4M count=50 skip=6000 iflag=direct 2>&1 | tail -1
