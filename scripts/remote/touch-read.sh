export LC_ALL=C
cat /proc/uptime; wc -l < /run/touch-log; head -40 /run/touch-log; echo ...; tail -5 /run/touch-log
grep -E 'hid-over' /proc/interrupts
awk '/^plane\[55\]/{p=1} p{print} /^crtc/{exit}' /sys/kernel/debug/dri/*mediatek*/state | grep -E 'fb=|crtc-pos'
echo "L3 off $(busybox devmem 0x1400209c 32)"
journalctl -b --since -6min --no-pager -o short-monotonic | grep -iE 'kwin|libinput|i2c|hid|input' | cut -c1-170 | tail -12
grep -n -A12 'touchpad\|0x15' /dev/null; for f in /proc/device-tree/soc/i2c@11f30000/*; do [ -d $f ] && echo "$f $(tr '\0' ' ' < $f/compatible) $(tr '\0' ' ' < $f/status 2>/dev/null)"; done
