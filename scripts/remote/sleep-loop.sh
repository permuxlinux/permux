#!/bin/bash
# Suspends the Chromebook many times as the desktop does, wakes it with the clock, and checks what comes back.
#   sleep-loop.sh [count] [seconds asleep]     result: /var/log/permux-sleep-loop.log
# Wi-Fi drops each time, so it runs in its own unit.
export LC_ALL=C
if [ -z "$INVOCATION_ID" ]; then
  systemctl unmask sleep.target suspend.target 2>/dev/null
  install -m755 "$0" /usr/local/sbin/permux-sleep-loop; rm -f /var/log/permux-sleep-loop.log
  exec systemd-run --collect --unit=permux-sleep-loop -p StandardOutput=file:/var/log/permux-sleep-loop.log -p StandardError=inherit /usr/local/sbin/permux-sleep-loop "${1:-10}" "${2:-15}"
fi
stat() { cat "/sys/power/suspend_stats/$1"; }
user=$(loginctl list-sessions --no-legend | awk '$4=="seat0" && $6=="user"{print $3; exit}')
in_session() { sudo -u "$user" env XDG_RUNTIME_DIR="/run/user/$(id -u "$user")" DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$(id -u "$user")/bus" WAYLAND_DISPLAY=wayland-0 "$@"; }
state() { # what must be the same before and after
  echo "usb $(ls -d /sys/bus/usb/devices/*/product 2>/dev/null | wc -l), inputs $(ls -d /sys/class/input/event* | wc -l), sound $(grep -c '^ *[0-9]' /proc/asound/cards), battery $(cat /sys/class/power_supply/sbs-3-000f/present), cpus $(nproc), kwin $(pgrep -cx kwin_wayland), gpu $(eglinfo -B -p surfaceless 2>/dev/null | grep -c 'renderer: Mali'), bluetooth $(ls /sys/class/bluetooth | wc -l)"
}
before=$(state); echo "before: $before"; bad=0; online() { ping -c1 -W1 1.1.1.1 > /dev/null 2>&1; }       # not the router: some never answer
online || echo "no network before the test: the times below mean nothing"
for n in $(seq "$1"); do
  dmesg -C; ok=$(stat success)
  echo 0 > /sys/class/rtc/rtc0/wakealarm; echo "+$2" > /sys/class/rtc/rtc0/wakealarm
  t=$(date +%s); systemctl suspend || { echo "suspend refused"; exit 1; }
  # The clock of the sleep itself: systemctl returns before it starts
  for _ in $(seq 60); do [ "$(stat success)$(stat fail)" != "${ok}$(stat fail)" ] && break; sleep 1; done
  slept=$(( $(date +%s) - t )); w=$(date +%s%N)
  until online || [ $(( $(date +%s%N) - w )) -gt 30000000000 ]; do :; done
  wifi=$(( ($(date +%s%N) - w) / 100000000 )); sleep 4
  after=$(state); in_session kscreen-doctor --dpms on > /dev/null 2>&1; sleep 1
  screen=$(cat /sys/class/drm/card*-eDP-1/dpms)
  errors=$(dmesg | grep -iE 'error|fail|timed? ?out|fault|BUG|WARN|hung' | grep -vE 'correctable|error -121|no error' | cut -c1-150)
  verdict=ok; { [ "$(stat success)" = $((ok + 1)) ] && [ "$after" = "$before" ] && [ "$screen" = On ] && [ $wifi -lt 300 ]; } || { verdict=BAD; bad=$((bad + 1)); }
  irq=$(cat /sys/power/pm_wakeup_irq 2>/dev/null)       # mt6358-irq: the clock. chromeos-ec: a key, the lid, the power button
  printf '%2d %s  away %d s, woken by %s, network after %d.%d s, screen %s\n' "$n" "$verdict" "$slept" "$(awk -v i="$irq:" '$1==i{print $NF}' /proc/interrupts)" $((wifi / 10)) $((wifi % 10)) "$screen"
  [ "$after" = "$before" ] || echo "   $after"
  [ -z "$errors" ] || sed 's/^/   /' <<< "$errors" | sort | uniq -c | sort -rn | head -6
  sync; sleep 3
done
in_session kscreen-doctor --dpms off > /dev/null 2>&1
echo "##### $bad bad cycle(s) of $1, failures: $(stat fail) ($(stat last_failed_dev))"