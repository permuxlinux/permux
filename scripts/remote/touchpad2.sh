# Why did the touchpad stop? Then rebinds its driver (runtime only, nothing is saved) and records events again.
export LC_ALL=C
echo "##### kernel log after 8 s"
journalctl -k -b --no-pager -o short-monotonic | awk -F'[][]' '$2+0>8' | cut -c1-170 | grep -vE 'wlan|UFW|audit' | head -60
echo "##### inhibit / power"
for f in /sys/class/input/input*/inhibited; do echo "$f $(cat "$f") $(cat "$(dirname "$f")/name")"; done
d=/sys/bus/i2c/devices/0-0015
cat $d/power/runtime_status $d/power/control
grep -E 'gpio-(125|3|131|7|146|145) |GPIO125|gpio125' /sys/kernel/debug/gpio
grep -rhE '^(pin )?125 |GPIO125' /sys/kernel/debug/pinctrl/*pinctrl*/pins /sys/kernel/debug/pinctrl/*/pinconf-pins 2>/dev/null | head
echo "##### regulators off"
for r in /sys/class/regulator/regulator.*; do echo "$(cat $r/name) $(cat $r/state 2>/dev/null) users=$(cat $r/num_users) $(cat $r/microvolts 2>/dev/null)"; done | sort | column -t
rec() { timeout 25 python3 -c '
import os,select,time,glob,sys
p=[e for e in glob.glob("/sys/class/input/event*") if "ouchpad" in open(e+"/device/name").read()]
fd=os.open("/dev/input/"+os.path.basename(p[0]),os.O_RDONLY|os.O_NONBLOCK); n=0; end=time.time()+int(sys.argv[1])
while time.time()<end:
    if select.select([fd],[],[],0.5)[0]: n+=len(os.read(fd,24*256))//24
print("events:",n)' "$1"; }
echo "##### before rebind"; grep hid-over /proc/interrupts; rec 12; grep hid-over /proc/interrupts
echo "##### rebind"
drv=/sys/bus/i2c/drivers/i2c_hid_of
echo 0-0015 > $drv/unbind; sleep 1; echo 0-0015 > $drv/bind; echo "bind: $?"; sleep 2
journalctl -k -b --no-pager -o short-monotonic | tail -8 | cut -c1-170
grep hid-over /proc/interrupts; rec 20; grep hid-over /proc/interrupts
