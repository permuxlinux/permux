# Read-only: where boot and login time goes, SSD link and speed, GPU faults, cursor plane.
export LC_ALL=C
uname -v; cat /proc/uptime
systemd-analyze; systemd-analyze blame | head -14; systemd-analyze critical-chain graphical.target | head -16
echo "### user"; sudo -u linux env XDG_RUNTIME_DIR=/run/user/1000 systemd-analyze --user blame | head -12
journalctl -b --no-pager -o short-monotonic | grep -iE 'sddm.*(start|greeter|auth|session)|kwin_wayland.*Started|Started.*(sddm|kwin_wayland|plasmashell)|session opened for user (linux|sddm)|ksplash|Reached target (graphical|plasma)' | cut -c1-150 | head -30
echo "### ssd"; lsusb -t; for d in /sys/bus/usb/devices/*; do [ -f $d/speed ] && [ -f $d/product ] && echo "$(cat $d/speed)M $(cat $d/product)"; done
dd if=/dev/sda of=/dev/null bs=4M count=100 skip=5000 iflag=direct 2>&1 | tail -1
python3 - <<'EOF'
import os,random,time,mmap
f=os.open("/dev/sda",os.O_RDONLY|os.O_DIRECT); b=mmap.mmap(-1,4096); t=time.time(); n=0
while time.time()-t<3: os.preadv(f,[b],random.randrange(2**21)*4096); n+=1
print("random 4k: %d reads/s"%(n/3))
EOF
echo "### gpu"; journalctl -k -b --no-pager -o short-monotonic | grep -iE 'panfrost.*(fault|timeout)|js fault' | cut -c1-170
echo "### cursor"; awk '/^plane\[55\]/{p=1} p{print} /^crtc/{exit}' /sys/kernel/debug/dri/*mediatek*/state | grep -E 'fb=|crtc-pos'; grep -c . /home/linux/.config/kwinrc
journalctl -b --no-pager -o cat | grep -ciE 'KWIN_FORCE_SW'; systemctl list-unit-files --state=enabled --type=service --no-legend | awk '{print $1}' | paste -s
