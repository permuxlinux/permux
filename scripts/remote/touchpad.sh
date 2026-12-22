# Touchpad state, then a driver rebind (harmless), counting events before and after.
export LC_ALL=C
d=/sys/bus/i2c/devices/1-0015
grep -E 'CPU0|hid-over|04F3|i2c' /proc/interrupts
echo "runtime: $(cat $d/power/runtime_status) control=$(cat $d/power/control)"; ls -l $d/driver | grep -o '[^/]*$'
for p in $(pgrep -x kwin_wayland); do echo "kwin $p: $(ls -l /proc/$p/fd | grep -oE 'input/event[0-9]+' | paste -s)"; done
grep -A8 -iE 'touchpad|11f30000' /sys/kernel/debug/gpio 2>/dev/null | head -5
u() { sudo -u linux env XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus LC_ALL=C.UTF-8 "$@"; }
props() { for o in $(u qdbus6 org.kde.KWin | grep -E 'InputDevice/event'); do echo "$o $(u qdbus6 org.kde.KWin $o org.kde.KWin.InputDevice.name) touchpad=$(u qdbus6 org.kde.KWin $o org.kde.KWin.InputDevice.touchpad) enabled=$(u qdbus6 org.kde.KWin $o org.kde.KWin.InputDevice.enabled) tap=$(u qdbus6 org.kde.KWin $o org.kde.KWin.InputDevice.tapToClick)"; done; }
props
cat > /tmp/ev.py <<'EOF'
import glob,os,re,select,time,struct
fs=[os.open("/dev/input/"+os.path.basename(e),os.O_RDONLY|os.O_NONBLOCK) for e in glob.glob("/sys/class/input/event*") if "ouchpad" in open(e+"/device/name").read()]
n=0;t=time.time()
while time.time()-t<12:
    for f in select.select(fs,[],[],0.1)[0]:
        n+=len(os.read(f,4096))//24
print("events in 12 s:",n)
EOF
irq() { awk '/hid-over|04F3/{for(i=2;i<=9;i++)s+=$i}END{print s+0}' /proc/interrupts; }
echo "### before"; python3 /tmp/ev.py; echo "irq $(irq)"
echo 1-0015 > /sys/bus/i2c/drivers/i2c_hid_of/unbind; sleep 1; echo 1-0015 > /sys/bus/i2c/drivers/i2c_hid_of/bind; sleep 2
echo "### after rebind"; python3 /tmp/ev.py; echo "irq $(irq)"; props
journalctl -k --since -1min --no-pager -o cat | grep -iE 'hid|i2c|input' | tail; rm -f /tmp/ev.py
awk '/^plane\[55\]/{p=1} p{print} /^crtc/{exit}' /sys/kernel/debug/dri/*mediatek*/state | grep crtc-pos
