# Current state; also lets XFCE (Xorg) use the hardware pointer again, at its next start.
export LC_ALL=C
uname -rv; uptime -p; d=/dev/$(lsblk -no PKNAME "$(findmnt -no SOURCE /)" | head -1)
cgpt show "$d" | grep -E 'Kernel[AB]|priority'; ls /boot /lib/modules; dpkg -l | awk '/^ii  linux-image/{print $2,$3}'
for i in 1 2; do for f in /boot/vmlinux.kpart-initrd-*; do cmp -s -n "$(stat -c %s "$f")" "$f" "${d}$i" && echo "slot $i = $(basename "$f")"; done; done
for s in /sys/bus/usb/devices/*; do [ -f $s/product ] && grep -q RTL9201 $s/product && echo "SSD link: $(cat $s/speed)M"; done
dd if=$d of=/dev/null bs=4M count=50 skip=7000 iflag=direct 2>&1 | tail -1
systemd-analyze | head -1; systemctl --failed --no-legend
pointeur materiel --plus-tard; grep SWCursor /etc/X11/xorg.conf.d/11-modesetting.conf
journalctl -k -b --no-pager -o cat | grep -iE 'fault|sched timeout|Oops|BUG' | cut -c1-140 | grep -v default | head
loginctl show-session $(loginctl list-sessions --no-legend | awk '$3=="linux"&&/seat0/{print $1;exit}') -p Type -p Desktop; free -m | sed -n 2p; df -h / | tail -1
