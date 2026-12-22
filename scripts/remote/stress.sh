# Five minutes of CPU, memory, disk and GPU load together. Writes one 1 GB file, then deletes it.
export LC_ALL=C DEBIAN_FRONTEND=noninteractive
apt-get -q -y --no-install-recommends install stress-ng glmark2-es2-wayland 2>&1 | tail -1
echo "nvram storage: $(tr '\0' ' ' < /proc/device-tree/firmware/chromeos/nonvolatile-context-storage)"
echo "mem $(free -m | awk '/Mem/{print $2" total "$7" free"}')"; uname -v
temps() { for z in /sys/class/thermal/thermal_zone*; do echo "$(cat $z/type)=$(( $(cat $z/temp 2>/dev/null || echo 0) / 1000 ))"; done | sort -t= -k2 -rn | head -4 | paste -s -d' '; }
mark=$(date '+%F %T'); echo "idle: $(temps)"
d=/var/tmp/st; mkdir -p $d
stress-ng --cpu 6 --cpu-method all --vm 2 --vm-bytes 35% --hdd 1 --hdd-bytes 1G --temp-path $d --verify --timeout 300 --metrics-brief > /tmp/stress.log 2>&1 & s=$!
sudo -u linux env WAYLAND_DISPLAY=wayland-0 XDG_RUNTIME_DIR=/run/user/1000 timeout 300 glmark2-es2-wayland -s 1280x720 > /tmp/glmark.log 2>&1 & g=$!
for i in 1 2 3 4 5; do sleep 57; echo "min $i: $(temps) load=$(cut -d' ' -f1 /proc/loadavg) cpu0=$(( $(cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_cur_freq)/1000 )) cpu7=$(( $(cat /sys/devices/system/cpu/cpu7/cpufreq/scaling_cur_freq)/1000 ))"; done
wait $s; echo "stress-ng exit $?"; wait $g; echo "glmark exit $?"
grep -iE 'fail|passed|untrust|completed' /tmp/stress.log; grep -E 'RENDERER|Score|rror' /tmp/glmark.log; grep -c FPS /tmp/glmark.log
rm -rf $d
echo "### kernel messages during the test"; journalctl -k --since "$mark" --no-pager -o short-monotonic | cut -c1-170 | tail -25
echo "### GPU faults this boot"; journalctl -k -b --no-pager -o short-monotonic | grep -iE -A12 'Unhandled Page fault|js fault|sched timeout' | cut -c1-150 | head -40
echo "### session start"; journalctl -b --no-pager -o short-monotonic | grep -iE 'sddm.*(session|greeter)|kwin_wayland|Xorg|New session' | cut -c1-150 | head -20
btrfs device stats /; systemctl --failed --no-legend; df -h / | tail -1
