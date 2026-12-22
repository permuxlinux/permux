# Read-only, 45 s: raw touchpad events next to the X pointer position.
export LC_ALL=C
cat > /tmp/tp.py <<'EOF'
import os, select, time, glob, struct, subprocess, collections
env = dict(os.environ, DISPLAY=":0", XAUTHORITY="/home/linux/.Xauthority")
def pos():
    r = subprocess.run(["xinput", "query-state", "Virtual core pointer"], env=env, capture_output=True, text=True).stdout
    return tuple(l.split("=")[1].split(".")[0] for l in r.splitlines() if "valuator[0]" in l or "valuator[1]" in l)
p = [e for e in glob.glob("/sys/class/input/event*") if "ouchpad" in open(e + "/device/name").read()][0]
fd = os.open("/dev/input/" + os.path.basename(p), os.O_RDONLY | os.O_NONBLOCK)
names = {(3,0):"X",(3,1):"Y",(3,24):"PRESSURE",(3,57):"TRACKING",(3,58):"MT_PRESSURE",(3,55):"TOOL_TYPE",(1,272):"CLICK",(1,325):"FINGER",(1,330):"TOUCH"}
start = time.time()
while time.time() - start < 45:
    n = 0; rng = {}; end = time.time() + 3
    while time.time() < end:
        if not select.select([fd], [], [], 0.2)[0]: continue
        d = os.read(fd, 24 * 256)
        for o in range(0, len(d), 24):
            _, _, t, c, v = struct.unpack_from("llHHi", d, o)
            if t == 0: continue
            n += 1; k = names.get((t, c))
            if k: a, b = rng.get(k, (v, v)); rng[k] = (min(a, v), max(b, v))
    print("%2ds events=%d pointer=%s %s" % (time.time() - start, n, pos(), rng), flush=True)
EOF
python3 /tmp/tp.py; rm -f /tmp/tp.py
grep hid-over /proc/interrupts
tail -5 /var/log/Xorg.0.log
