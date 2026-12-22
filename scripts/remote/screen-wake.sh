# Turns the screen off and on three times and times each step of the wake-up. The screen always ends up on.
export LC_ALL=C
u() { sudo -u linux env XDG_RUNTIME_DIR=/run/user/1000 WAYLAND_DISPLAY=wayland-0 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus LC_ALL=C.UTF-8 QT_QPA_PLATFORM=wayland "$@"; }
which kscreen-doctor || exit 1
trap 'u kscreen-doctor --dpms on >/dev/null 2>&1; echo nop > /sys/kernel/tracing/current_tracer; echo > /sys/kernel/tracing/set_ftrace_filter; echo > /sys/kernel/tracing/set_graph_function' EXIT
echo "### past errors"; journalctl -k -b --no-pager -o short-monotonic | grep -iE 'edp|AUX|dsi|panel|mtk_dp|flip_done|vblank|commit wait' | cut -c1-150 | tail -15
echo "### sleep attempts"; journalctl -b --no-pager -o short-monotonic | grep -iE 'suspend|PM: |Lid (closed|opened)|sleep\.target|kscreenlocker|lock' | grep -viE 'clock|block|deadlock|spinlock' | cut -c1-150 | tail -15
systemctl is-enabled suspend.target; cat /home/linux/.config/powerdevilrc /home/linux/.config/kscreenlockerrc 2>/dev/null
cd /sys/kernel/tracing; echo nop > current_tracer; echo > trace
: > set_ftrace_filter
for f in 'mtk_dp_*' 'panel_edp_*' 'drm_panel_*' 'mtk_crtc_atomic_*' 'mtk_crtc_ddp_hw_*' 'mtk_edp_*' 'drm_atomic_helper_commit_modeset_*' 'drm_atomic_helper_wait_for_*' 'pwm_backlight_*' 'drm_edid_read*' 'mtk_drm_crtc_*' 'phy_power_*' 'drm_dp_dpcd_*' 'backlight_*able'; do echo "$f" >> set_ftrace_filter 2>/dev/null; done
echo "functions traced: $(wc -l < set_ftrace_filter)"
echo 8192 > buffer_size_kb; echo 1 > options/funcgraph-abstime; echo 5000 > tracing_thresh; echo function_graph > current_tracer
b=$(ls -d /sys/class/backlight/* | head -1); d=$(ls -d /sys/class/drm/card*-eDP-1)
for off in 3 12 30; do
  u kscreen-doctor --dpms off >/dev/null 2>&1; sleep $off
  echo "after ${off}s off: dpms=$(cat $d/dpms) bl_power=$(cat $b/bl_power) brightness=$(cat $b/actual_brightness)"
  echo > trace; s=$(date +%s%N); u kscreen-doctor --dpms on >/dev/null 2>&1 & 
  until [ "$(cat $d/dpms)" = On ]; do sleep 0.02; [ $(( ($(date +%s%N)-s)/1000000 )) -gt 15000 ] && break; done
  echo "  DPMS on after $(( ($(date +%s%N)-s)/1000000 )) ms"; wait; sleep 4
  echo "  steps over 5 ms:"; grep -E 'us +\|' trace | cut -c1-120 | tail -40
done
echo "### new errors"; journalctl -k --since -2min --no-pager -o short-monotonic | cut -c1-150 | tail -15
