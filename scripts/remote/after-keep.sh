export LC_ALL=C
bluetoothctl show 2>/dev/null | grep -E 'Controller|Powered'; journalctl -k -b --no-pager -o cat | grep -iE 'btusb|btmtk|Bluetooth: hci0' | cut -c1-120 | tail -6
journalctl -k -b -1 --no-pager -o cat 2>/dev/null | grep -c 'failed to enumerate endpoints'
systemd-analyze | head -1; journalctl -k -b --no-pager -o cat | grep -ciE 'panfrost.*(page fault|sched timeout)'
u() { sudo -u linux env XDG_RUNTIME_DIR=/run/user/1000 "$@"; }; u wpctl status 2>/dev/null | sed -n '/Sinks/,/Sources/p' | head -5
journalctl -b --no-pager -o short-monotonic | grep -iE 'plymouth' | cut -c1-130 | head -8
modprobe -n exfat && modprobe -n ntfs3 && modprobe -n uhid && echo "exfat ntfs uhid ok"; aa-enabled 2>/dev/null; cat /sys/module/apparmor/parameters/enabled
