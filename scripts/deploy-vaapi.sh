#!/bin/bash
# Installs the VA-API driver on the Chromebook and compares hardware and software decoding frame by frame.
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd); W=${WORK:-$HOME/cm1406}
s=$(mktemp); trap 'rm -f "$s"' EXIT
t=refs/lenovo-slim3-chromebook-omarchy/port/quigon/root/usr/local/bin/quigon-test-video-decode
{
echo 'export LC_ALL=C; mkdir -p /usr/local/lib/va'
echo "base64 -d > /usr/local/lib/va/v4l2_request_drv_video.so <<'B64'"; base64 -w 200 "$W/v4l2_request_drv_video.so"; echo B64
echo "base64 -d > /etc/X11/Xsession.d/90cm1406-vaapi <<'B64'"; base64 "$here/overlay/etc/X11/Xsession.d/90cm1406-vaapi"; echo B64
echo "base64 -d > /usr/local/bin/test-video <<'B64'"; tr -d '\r' < "$here/$t" | sed 's,/opt/quigon-gpu/va,/usr/local/lib/va,g' | base64; echo B64
cat <<'EOF'
chmod 755 /usr/local/bin/test-video; chmod 644 /etc/X11/Xsession.d/90cm1406-vaapi /usr/local/lib/va/*.so
start=$(date +%s)
irq() { awk '/vcodec|vdec|16025000/{for(i=2;i<=9;i++)s+=$i}END{print s+0}' /proc/interrupts; }
sudo -u linux LIBVA_DRIVERS_PATH=/usr/local/lib/va LIBVA_DRIVER_NAME=v4l2_request vainfo --display drm --device /dev/dri/renderD128 2>&1 | tail -15
a=$(irq); sudo -u linux timeout 240 test-video; echo "test: $?"; echo "decoder interrupts: $(($(irq) - a))"
journalctl -k --since "@$start" --no-pager -o cat | cut -c1-180 | sort | uniq -c | head -20
cat /sys/class/remoteproc/*/state; cat /sys/class/thermal/thermal_zone0/temp
EOF
} > "$s"
bash "$here/scripts/cb.sh" "$s"
