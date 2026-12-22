# Read-only: pointer/cursor plane, Bluetooth and audio state on mainline, compared with the 6.6 boot.
export LC_ALL=C
uname -r
u() { sudo -u linux env DISPLAY=:0 XAUTHORITY=/home/linux/.Xauthority LC_ALL=C "$@"; }
echo "##### pointer, 30 s"
for i in $(seq 10); do
  echo "$(u xinput query-state 'Virtual core pointer' 2>&1 | grep -oE 'valuator\[[01]\]=[0-9]+' | tr '\n' ' ') irq=$(awk '/hid-over/{print $2}' /proc/interrupts)"; sleep 3
done
echo "##### DRM state"
for d in /sys/kernel/debug/dri/*; do [ -f "$d/state" ] && { echo "== $d $(cat "$d/name")"; grep -vE '^\s*(color|rotation|normalized|solid|scaling)' "$d/state" | head -90; break; }; done
grep -iE 'cursor|modeset\(0\)|glamor|atomic' /var/log/Xorg.0.log | cut -c1-140 | head -40
echo "##### Bluetooth: mainline"
lsusb -t; lsusb
grep -E 'gpio-(145|146) ' /sys/kernel/debug/gpio
grep -hE '^pin (145|146) ' /sys/kernel/debug/pinctrl/*/pins /sys/kernel/debug/pinctrl/*/pinconf-pins 2>/dev/null
grep -hE '^(145|146) ' /sys/kernel/debug/pinctrl/*/pinmux-pins 2>/dev/null
journalctl -k -b --no-pager -o short-monotonic | grep -iE 'usb 7|11270000|usb7|bluetooth|btusb|xsphy' | cut -c1-160 | head -30
echo "##### Bluetooth: 6.6"
b=$(for b in $(journalctl --list-boots --no-pager | awk '$1 ~ /^-[0-9]+$/{print $1}'); do journalctl -k -b "$b" -o cat --no-pager | grep -q 'Linux version 6.6' && echo "$b"; done | tail -1)
journalctl -k -b "$b" --no-pager -o short-monotonic | grep -iE 'bluetooth|btusb|btmtk|13d3|0e8d|New USB device found' | cut -c1-170 | head -30
echo "##### audio: 6.6"
journalctl -k -b "$b" --no-pager -o short-monotonic | grep -iE 'snd|asoc|rt56|afe|audio|sound|1a:|codec' | cut -c1-170 | head -30
find /lib/modules -name '*mt8189*' -o -name '*rt5645*' | sort
modinfo -k 6.6.119-skw-150+ mt8189-nau8825 2>/dev/null | head -30
aplay -l 2>&1 | head
ls /lib/firmware/mediatek/mt7925
