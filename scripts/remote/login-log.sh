export LC_ALL=C
journalctl -b --no-pager -o short-monotonic | awk -F'[][]' '$2+0>23.5 && $2+0<27.5' | grep -vE 'audit|NetworkManager|Reading from' | cut -c1-165 | head -90
ls /etc/sddm.conf /etc/sddm.conf.d 2>&1; cat /etc/sddm.conf /etc/sddm.conf.d/* 2>/dev/null
u() { sudo -u linux env XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus LC_ALL=C.UTF-8 "$@"; }
echo "### t=761:"; journalctl -b --no-pager -o short-monotonic | awk -F'[][]' '$2+0>755 && $2+0<766' | cut -c1-160 | head
cat /sys/class/backlight/*/{brightness,actual_brightness,bl_power} | paste -s; cat /sys/class/drm/card*-eDP-1/{dpms,enabled}
