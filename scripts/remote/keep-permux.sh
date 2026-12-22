# Makes the running Permux kernel permanent, only if it is really the one running and the basics work.
export LC_ALL=C
uname -rv; uptime -p
echo "session: $(loginctl list-sessions --no-legend | grep seat0 | paste -s)"
echo "wifi: $(nmcli -t -f DEVICE,STATE device 2>/dev/null | paste -s -d' ')  sound: $(grep -c . /proc/asound/cards)  render: $(basename "$(readlink -f /sys/class/drm/renderD128/device/driver)")"
systemctl --failed --no-legend; systemctl is-active keyd
journalctl -k -b --no-pager -o short-monotonic -p warning | grep -iE 'oops|BUG|panic|fault|timeout|fail' | cut -c1-150 | head -15
case $(uname -r) in *permux*) ;; *) echo "NOT RUNNING THE PERMUX KERNEL"; permux-kernel liste; cgpt show /dev/sda | grep Attr; exit 0 ;; esac
systemd-run --quiet --wait --pipe --unit=permux-keep permux-kernel garder; echo "exit $?"
d=/dev/$(lsblk -no PKNAME "$(findmnt -nvo SOURCE /)" | head -1)
cgpt show "$d" | grep -E 'Kernel|priority'; for n in 1 2; do futility vbutil_kernel --verify ${d}$n > /dev/null && echo "slot $n signature ok"; done
permux-kernel liste
