# Read-only: is KWin on the GPU, what is slow, and the state of the hardware cursor plane.
export LC_ALL=C
uname -v; uptime; free -m | head -2
u() { sudo -u linux env XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus WAYLAND_DISPLAY=wayland-0 "$@"; }
loginctl list-sessions --no-legend; loginctl show-session $(loginctl list-sessions --no-legend | awk '$3=="linux"{print $1;exit}') -p Type -p Desktop
echo "### kwin"; u qdbus6 org.kde.KWin /KWin org.kde.KWin.supportInformation 2>/dev/null | grep -iE 'compositing|opengl|renderer|platform|refresh|scale|geometry|vendor|animation|driver|effects' | head -40
for p in $(pgrep -x kwin_wayland; pgrep -x plasmashell); do echo "$p $(cat /proc/$p/comm): $(ls -l /proc/$p/fd 2>/dev/null | grep -oE 'dri/[a-zA-Z0-9]+' | sort | uniq -c | tr '\n' ' ') llvmpipe=$(grep -c 'libLLVM' /proc/$p/maps)"; done
top -b -d 3 -n 2 | awk '/^top/{n++} n==2' | head -20
for g in /sys/class/devfreq/*; do echo "$g $(cat $g/cur_freq) $(cat $g/min_freq)-$(cat $g/max_freq) $(cat $g/governor)"; done
cat /sys/devices/system/cpu/cpufreq/policy*/{scaling_governor,scaling_cur_freq,scaling_max_freq} | paste -s; powerprofilesctl get
grep -h . /sys/class/thermal/thermal_zone*/temp | paste -s
echo "### planes"; cat /sys/kernel/debug/dri/*mediatek*/state 2>/dev/null | sed -n '/^plane/,/^crtc/p' | grep -vE 'color-|imported|layers|modifier|obj|vma|refcount' | head -80
echo "### regs"; which busybox devmem python3; zcat /proc/config.gz 2>/dev/null | grep DEVMEM || grep DEVMEM /boot/config-$(uname -r)
echo "### log"; journalctl -b --no-pager -o cat | grep -iE 'kwin|cursor|panfrost|mediatek-drm|cmdq|gce' | cut -c1-170 | sort | uniq -c | sort -rn | head -30
