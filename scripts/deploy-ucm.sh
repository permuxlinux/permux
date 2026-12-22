#!/bin/bash
# Installs the audio profile and the loading service on the Chromebook, then checks what PipeWire makes of them.
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
s=$(mktemp); trap 'rm -f "$s"' EXIT
{
echo 'export LC_ALL=C'
echo "base64 -d <<'B64' | tar -C / -xz --no-same-owner --no-overwrite-dir"
tar -C "$here/overlay" --mode='u=rwX,go=rX' -cz usr/share/alsa/ucm2/conf.d/mt8189_rt5650 etc/systemd/system/cm1406-audio.service | base64 -w 200
echo B64
cat <<'EOF'
ls -l /usr/share/alsa/ucm2/conf.d/mt8189_rt5650 /etc/systemd/system/cm1406-audio.service
start=$(date +%s)
systemctl daemon-reload; systemctl enable --now cm1406-audio.service; systemctl is-active cm1406-audio.service
echo "##### jack controls"; amixer -c mt8189rt5650 controls | grep -i jack
amixer -c mt8189rt5650 contents | grep -A2 -E "name='(Headphone|Headset Mic|Headset) Jack'" | grep -E 'name|: values'
echo "##### ucm"; alsaucm -c mt8189_rt5650 list _devices/HiFi
alsaucm -c mt8189_rt5650 reload 2>&1; alsactl init mt8189rt5650 2>&1 | tail -3
amixer -c mt8189rt5650 cget name='Speaker Playback Volume' | tail -2
echo "##### pipewire"
p() { sudo -u linux XDG_RUNTIME_DIR=/run/user/1000 LC_ALL=C "$@"; }
p wpctl set-volume @DEFAULT_AUDIO_SINK@ 0.3
p systemctl --user restart wireplumber pipewire pipewire-pulse; sleep 5
p wpctl status | sed -n '/Audio/,/Video/p'
p pactl list cards | grep -E 'Name:|Active Profile|^\s+(HiFi|pro-audio|output|\[Out\]|\[In\])' 
p pactl list sinks short; p pactl list sources short; p pactl get-sink-volume @DEFAULT_SINK@
echo "##### log"
journalctl --since "@$start" --no-pager -o cat | grep -iE 'ucm|alsa|asoc|spa|wireplumber' | cut -c1-200 | head -25
EOF
} > "$s"
bash "$here/scripts/cb.sh" "$s"
