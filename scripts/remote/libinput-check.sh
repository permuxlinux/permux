# Touchpad axes and what libinput makes of them.
export LC_ALL=C DEBIAN_FRONTEND=noninteractive
apt-get -q -y --no-install-recommends install libinput-tools 2>&1 | tail -1
libinput --version
python3 - <<'EOF'
import fcntl,glob,os,struct
e=os.path.basename(glob.glob("/sys/bus/i2c/devices/1-0015/*/input/input*/event*")[0]); f=os.open("/dev/input/"+e,os.O_RDONLY)
N={0:"X",1:"Y",0x18:"PRESSURE",0x2f:"SLOT",0x30:"TOUCH_MAJOR",0x31:"TOUCH_MINOR",0x34:"ORIENT",0x35:"MT_X",0x36:"MT_Y",0x37:"TOOL_TYPE",0x39:"TRACKING",0x3a:"MT_PRESSURE",0x3b:"DISTANCE"}
b=bytearray(8); fcntl.ioctl(f,0x80084520+3,b); m=int.from_bytes(b,"little")
for c in range(64):
    if m>>c&1:
        a=bytearray(24); fcntl.ioctl(f,0x80184540+c,a); print(N.get(c,hex(c)),"val=%d min=%d max=%d fuzz=%d flat=%d res=%d"%struct.unpack("6i",a))
EOF
e=/dev/input/$(basename $(ls -d /sys/bus/i2c/devices/1-0015/*/input/input*/event*))
libinput quirks list $e; echo "--- quirks above"; ls /etc/libinput 2>/dev/null; cat /etc/libinput/*.quirks 2>/dev/null
timeout 3 libinput debug-events --verbose --device $e 2>&1 | grep -iE 'pressure|threshold|palm|thumb|touchpad|clickpad|bug|DEVICE' | head -20
udevadm info $e | grep -E 'ID_INPUT|PROP'
grep -rnE -B1 -A6 'Chromebook|Google|ELAN|Elan' /usr/share/libinput/*.quirks | grep -iE 'pressure|size|touchpad' | head
