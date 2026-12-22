# Read-only: for 15 s, compares touchpad events, the cursor position in the driver and in the display registers.
export LC_ALL=C
uname -v; cat /proc/uptime
grep -E '^N:|^H:' /proc/bus/input/devices | paste - - | cut -c1-140
python3 - <<'EOF'
import glob,os,re,struct,subprocess,time,select
devs={}
for e in glob.glob("/sys/class/input/event*"):
    n=open(e+"/device/name").read().strip()
    if re.search("touchpad|04F3|mouse|hid-over|elan",n,re.I): devs[os.open("/dev/input/"+os.path.basename(e),os.O_RDONLY|os.O_NONBLOCK)]=n
st=glob.glob("/sys/kernel/debug/dri/*mediatek*/state")[0]
def plane():
    s=open(st).read(); s=s[s.index("plane[55]"):]; return re.search(r"crtc-pos=(\S+)",s).group(1)
def reg(a): return subprocess.run(["busybox","devmem",hex(a),"32"],capture_output=True,text=True).stdout.strip()
def irq():
    return {l.split()[-1]:sum(int(x) for x in l.split()[1:9]) for l in open("/proc/interrupts") if re.search("ovl|mailbox|hid|i2c.*(04F3|touch)|1e98",l)}
cnt={n:0 for n in devs.values()}; seen=[]; i0=irq(); t=time.time(); nxt=0
while time.time()-t<15:
    for f in select.select(list(devs),[],[],0.05)[0]:
        try: cnt[devs[f]]+=len(os.read(f,24*256))//24
        except OSError: pass
    if time.time()>nxt:
        nxt=time.time()+1; seen.append((plane(),reg(0x1400209c),reg(0x1400202c)))
i1=irq()
print("events",cnt); [print(*s) for s in seen]
print("irq",{k:i1[k]-i0.get(k,0) for k in i1})
EOF
echo "### kernel"; journalctl -k -b --no-pager -o short-monotonic | grep -iE 'cmdq|mbox|flip_done|vblank|iommu.*fault|ovl|panfrost.*fault|js fault|i2c_hid|04F3|i2c.*(error|timeout)|WARN|Call trace' | cut -c1-170 | tail -25
echo "### kwin"; journalctl -b --no-pager -o short-monotonic | grep -iE 'kwin|libinput' | cut -c1-190 | tail -20
