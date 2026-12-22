# Read-only: cursor, compositor, sleep and Vulkan state.
export LC_ALL=C
echo "##### xorg"; cat /etc/X11/xorg.conf.d/*.conf | grep -vE '^\s*(#|$)'
grep -iE 'cursor|glamor|modeset|tearfree|pageflip|present|shadow' /var/log/Xorg.0.log | cut -c1-150 | head -30
u() { sudo -u linux env DISPLAY=:0 XAUTHORITY=/home/linux/.Xauthority XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus "$@"; }
echo "##### compositor"; u xfconf-query -c xfwm4 -l -v | grep -iE 'composit|vblank'
echo "##### planes"; awk '/^plane|crtc=|fb=|allocated by|format=|crtc-pos|src-pos|rotation|zpos/' /sys/kernel/debug/dri/*mediatek*/state /sys/kernel/debug/dri/1/state 2>/dev/null | head -60
echo "##### sleep"; cat /sys/power/state /sys/power/mem_sleep; systemctl is-enabled sleep.target suspend.target; cat /etc/systemd/logind.conf.d/*
u xfconf-query -c xfce4-power-manager -l -v 2>&1 | head -30; u xfconf-query -c xfce4-screensaver -l -v 2>&1 | head; u xset q | tail -8
journalctl -b --no-pager -o cat | grep -iE 'suspend|sleep|lid|dpms' | sort | uniq -c | head -20
echo "##### vulkan"; dpkg -l | awk '/vulkan/{print $1,$2,$3}'; ls /usr/share/vulkan/icd.d
which vulkaninfo && u vulkaninfo --summary 2>&1 | tail -30
