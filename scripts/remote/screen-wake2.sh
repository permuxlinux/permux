# Times the wake-up until the backlight is really on, with the kernel's own display trace for the slowest steps.
export LC_ALL=C
u() { sudo -u linux env XDG_RUNTIME_DIR=/run/user/1000 WAYLAND_DISPLAY=wayland-0 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus LC_ALL=C.UTF-8 "$@"; }
p=/sys/module/drm/parameters/debug; trap 'echo 0 > $p; u kscreen-doctor --dpms on >/dev/null 2>&1' EXIT
b=$(ls -d /sys/class/backlight/* | head -1)
cat > /tmp/w.py <<'EOF'
import sys,time,subprocess
b=sys.argv[1]; t=time.time()
p=subprocess.Popen(sys.argv[2:],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
while open(b+"/bl_power").read().strip()!="0" and time.time()-t<15: time.sleep(0.005)
print("  backlight on after %d ms"%((time.time()-t)*1000)); p.wait(); print("  command returned after %d ms"%((time.time()-t)*1000))
EOF
for off in 2 10 40; do
  u kscreen-doctor --dpms off >/dev/null 2>&1; sleep $off; echo "after ${off}s off:"
  [ $off = 40 ] && echo 0x116 > $p; m=$(cut -d' ' -f1 /proc/uptime)
  python3 /tmp/w.py $b sudo -u linux env XDG_RUNTIME_DIR=/run/user/1000 WAYLAND_DISPLAY=wayland-0 kscreen-doctor --dpms on; sleep 3
done; echo 0 > $p
dmesg | tr -d '[]' | awk -v m=$m '$1+0>=m{ if(l && $1-l>0.008) printf "%.0f ms before: %s\n",($1-l)*1000,substr($0,1,150); l=$1 }' | head -40
rm -f /tmp/w.py
