
# State of the external displays and of what the new kernel could have broken. Read-only.
export LC_ALL=C
u=$(id -nu 1000)
echo "### $(uname -r), $(uptime -p)"; systemctl --failed --no-legend
echo "session: $(loginctl list-sessions --no-legend | grep seat0 | paste -s)"
echo "wifi: $(nmcli -t -f DEVICE,STATE device 2>/dev/null | paste -s -d' ')  keyd: $(systemctl is-active keyd)  render: $(basename "$(readlink -f /sys/class/drm/renderD128/device/driver)")"
echo "### outputs"
for c in /sys/class/drm/card*-*; do echo "${c##*/}: $(cat "$c/status"), $(cat "$c/enabled"), $(wc -l < "$c/modes") modes, best $(head -1 "$c/modes")"; done
grep -E '^(connector|crtc)|crtc=|active=|mode:' /sys/kernel/debug/dri/*mediatek*/state 2>/dev/null | grep -vE 'crtc=\(null\)' | cut -c1-150 | head -20
echo "### bridge"; ls -d /sys/bus/i2c/devices/*-0058/driver 2>/dev/null; cat /sys/bus/i2c/devices/*-0058/power/runtime_status 2>/dev/null
for r in vpa vio28 vcamio; do for f in /sys/class/regulator/*/name; do [ "$(cat "$f")" = $r ] && echo "$r: $(cat "${f%name}state" 2>/dev/null) $(( $(cat "${f%name}microvolts") / 1000 )) mV, $(cat "${f%name}num_users") user(s)"; done; done
echo "### kernel messages"
journalctl -k -b --no-pager -o short-monotonic | grep -iE 'it61620|mediatek-drm|mtk-dsi|mtk_dsi|dp_v2|DPTX|dvo|hdmi|cmdq|deferred|mipi' | cut -c1-170 | tail -30
echo "### problems"
journalctl -k -b --no-pager -o short-monotonic -p warning | grep -iE 'oops|BUG|panic|fault|timeout|fail|WARNING: CPU' | cut -c1-170 | head -15
echo "### sound"; aplay -l | grep ^card | cut -c1-90; for e in /proc/asound/card0/eld*; do [ -e "$e" ] && echo "$e: $(grep -E 'monitor_present|monitor_name' "$e" | tr -s '\t ' ' ' | paste -sd' ')"; done
sudo -u "$u" env XDG_RUNTIME_DIR=/run/user/1000 wpctl status 2>/dev/null | sed -n '/Audio/,/Video/p' | grep -A5 -E 'Devices|Sinks' | head -14
