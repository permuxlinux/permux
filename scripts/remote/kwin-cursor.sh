# Moves a virtual mouse and compares KWin's own cursor position with the plane; traces KWin's display commits meanwhile.
export LC_ALL=C
systemctl stop touch-log 2>/dev/null
u() { sudo -u linux env XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus LC_ALL=C.UTF-8 "$@"; }
k=$(pgrep -x kwin_wayland | head -1); modprobe uinput; ls -l /dev/uinput
cat > /tmp/pos.js <<'EOF'
print("CURSORPOS " + workspace.cursorPos.x + "," + workspace.cursorPos.y);
EOF
chmod 644 /tmp/pos.js
kpos() { id=$(u qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript /tmp/pos.js "p$RANDOM"); u qdbus6 org.kde.KWin /Scripting/Script$id org.kde.kwin.Script.run; sleep 0.4; journalctl -b --no-pager -o cat | grep CURSORPOS | tail -1; }
plane() { awk '/^plane\[55\]/{p=1} p{print} /^crtc/{exit}' /sys/kernel/debug/dri/*mediatek*/state | grep crtc-pos; }
cat > /tmp/mouse.py <<'EOF'
import fcntl,os,struct,time
f=os.open("/dev/uinput",os.O_WRONLY)
for r,v in ((0x40045564,1),(0x40045564,2),(0x40045565,0x110),(0x40045566,0),(0x40045566,1)): fcntl.ioctl(f,r,v)
fcntl.ioctl(f,0x405c5503,struct.pack("HHHH80sI",3,1,1,1,b"test mouse",0)); fcntl.ioctl(f,0x5501); time.sleep(2)
def ev(t,c,v): os.write(f,struct.pack("qqHHi",0,0,t,c,v))
for i in range(120): ev(2,0,-3); ev(2,1,-2); ev(0,0,0); time.sleep(0.016)
time.sleep(0.5)
EOF
echo "before: $(kpos) $(plane)"
timeout 5 strace -f -p $k -e trace=ioctl -o /tmp/k.st 2>/dev/null & python3 /tmp/mouse.py & sleep 4.2; echo "during: $(plane)"; wait
echo "after: $(kpos) $(plane)"
grep -oE 'DRM_IOCTL_[A-Z_]+[^=]*= .*' /tmp/k.st | sed -E 's/\{.*\}//; s/0x[0-9a-f]+/X/g' | sort | uniq -c | sort -rn | head -12
grep -E 'ATOMIC|CURSOR' /tmp/k.st | head -4 | cut -c1-300
echo "### vars"; tr '\0' '\n' < /proc/$k/environ | grep -E 'KWIN|QT_|LIBVA|XCURSOR'
journalctl -b --no-pager -o cat | grep -iE 'kwin_core|kwin_wayland_drm|atomic|cursor' | grep -v CURSORPOS | sort | uniq -c | tail -10
rm -f /tmp/pos.js /tmp/mouse.py /tmp/k.st
