# Shows KWin's view of the touchpad, then records touchpad activity and pointer position for 10 minutes.
export LC_ALL=C
u() { sudo -u linux env XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus "$@"; }
e=$(basename $(ls -d /sys/bus/i2c/devices/1-0015/*/input/input*/event*)); echo "touchpad = $e"
k=$(pgrep -x kwin_wayland | head -1); ls -l /proc/$k/fd | grep -oE 'input/event[0-9]+.*' | paste -s
u busctl --user introspect org.kde.KWin /org/kde/KWin/InputDevice/$e 2>&1 | grep -E '\.(name|enabled|touchpad|pointer|tapToClick|supportsDisableEvents|sysName) ' | awk '{print $1,$4,$5,$6,$7}'
cat /home/linux/.config/kcminputrc /home/linux/.config/touchpadxlibinputrc 2>/dev/null
cat > /usr/local/sbin/touch-log.py <<'EOF'
import glob,os,re,select,time,struct
e=os.path.basename(glob.glob("/sys/bus/i2c/devices/1-0015/*/input/input*/event*")[0])
f=os.open("/dev/input/"+e,os.O_RDONLY|os.O_NONBLOCK)
st=glob.glob("/sys/kernel/debug/dri/*mediatek*/state")[0]
def pos():
    s=open(st).read(); return re.search(r"crtc-pos=(\S+)",s[s.index("plane[55]"):]).group(1)
def irq(): return sum(sum(map(int,l.split()[1:9])) for l in open("/proc/interrupts") if "hid-over" in l)
out=open("/run/touch-log","w",buffering=1); t=time.time(); n=0; last=None; x=y=None; tick=t+1; i=irq()
while time.time()-t<600:
    if select.select([f],[],[],0.2)[0]:
        b=os.read(f,24*256)
        for o in range(0,len(b),24):
            ty,c,v=struct.unpack("HHi",b[o+16:o+24]); n+=1
            if ty==3 and c==0: x=v
            if ty==3 and c==1: y=v
    if time.time()>tick:
        tick=time.time()+1; p=pos(); j=irq()
        if n or j!=i or p!=last: out.write("%.0f irq+%d events=%d finger=%s,%s pointer=%s\n"%(time.time()-t,j-i,n,x,y,p))
        n=0; last=p; i=j
out.write("end\n")
EOF
systemctl stop touch-log 2>/dev/null; systemd-run --quiet --collect --unit=touch-log python3 /usr/local/sbin/touch-log.py; sleep 3; systemctl is-active touch-log; cat /run/touch-log
