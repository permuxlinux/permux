# Read-only health check of the running system: GPU, touchpad, sensors, network, errors.
export LC_ALL=C
u() { sudo -u linux env DISPLAY=:0 XAUTHORITY=/home/linux/.Xauthority LC_ALL=C "$@"; }
uname -r; uptime
echo "##### GPU"
u timeout 20 glxinfo -B 2>&1 | grep -iE 'renderer|accelerated|version string|vendor string|Error'
ls -l /dev/dri
cat /sys/class/devfreq/*/{cur_freq,max_freq,governor} 2>/dev/null
echo "##### touchpad"
grep -E '^N:|^H:' /proc/bus/input/devices | paste - - 
for d in /sys/bus/i2c/devices/*; do
  [ -e "$d/of_node/compatible" ] && echo "$(basename "$d") $(tr '\0' ' ' < "$d/of_node/compatible") status=$(tr -d '\0' < "$d/of_node/status" 2>/dev/null) driver=$(basename "$(readlink "$d/driver" 2>/dev/null)")"
done
for n in /proc/device-tree/soc/i2c@11f30000/trackpad@*; do echo "$n $(tr -d '\0' < "$n/status")"; done
journalctl -k -b --no-pager -o short-monotonic | grep -iE 'elan|trackpad|touchpad|i2c_hid|i2c-hid|hw_prober|0-0015|0-002c|11f30000|i2c-mt65|deferred' | head -30
cat /sys/kernel/debug/devices_deferred
grep -iE 'elan|i2c|trackpad|hid|cros|spi' /proc/interrupts
u xinput list 2>&1
for id in $(u xinput list --id-only 2>/dev/null); do u xinput list-props "$id" 2>/dev/null | grep -iE "^Device|Device Enabled|Touchpad Off|Disable While"; done
pgrep -af syndaemon
grep -iE 'elan|touchpad|synaptics|trackpad' /var/log/Xorg.0.log | head -25
echo "##### temperatures"
for z in /sys/class/thermal/thermal_zone*; do printf '%s=%s ' "$(cat "$z/type")" "$(cat "$z/temp" 2>&1)"; done; echo
echo "##### battery / network / storage"
grep -E 'STATUS|CAPACITY=|TECHN' /sys/class/power_supply/*/uevent
ip -br addr; iw dev 2>/dev/null | grep -E 'Interface|ssid' | sed 's/ssid.*/ssid (connected)/'; lspci -nn 2>/dev/null
lsblk -o NAME,SIZE,TYPE,MOUNTPOINTS
rfkill 2>/dev/null
free -h
echo "##### errors"
journalctl -k -b -p err --no-pager -o short-monotonic | head -40
systemctl --failed --no-pager --no-legend
journalctl -k -b --no-pager | grep -iE 'panfrost.*(fault|timeout|error)|gpu sched' | head
