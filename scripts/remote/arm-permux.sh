# Arms the Permux kernel for one boot and checks what the firmware will read.
export LC_ALL=C
k=$(ls /boot | sed -n 's/^Image-\(.*permux.*\)/\1/p'); d=/dev/$(lsblk -no PKNAME "$(findmnt -nvo SOURCE /)" | head -1); a=$(head -c 40000000 ${d}1 | sha256sum)
systemd-run --quiet --wait --pipe --unit=permux-arm permux-kernel essai "$k"; echo "exit $?"
[ "$a" = "$(head -c 40000000 ${d}1 | sha256sum)" ] && echo "slot A unchanged"
cgpt show "$d" | grep -E 'Kernel|priority'
futility vbutil_kernel --verify ${d}2 --verbose | grep -A3 -iE 'config|root='
futility vbutil_kernel --get-vmlinuz ${d}2 --vmlinuz-out /tmp/k.itb > /dev/null; dumpimage -l /tmp/k.itb | grep -E 'Data Size|FDT' | head -12; ls -l /tmp/k.itb; rm -f /tmp/k.itb
ls /boot/hash-* /etc/velvettools/testing 2>&1 | grep -v 'No such'; tail -3 /var/log/permux-kernel.log; permux-kernel liste
rm -rf /usr/local/sbin/touch-log.py; sync
