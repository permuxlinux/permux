#!/bin/bash
# Brave launcher and pointer switch; the hardware pointer is tried at the next start of Xorg.
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd); s=$(mktemp); trap 'rm -f "$s"' EXIT
{
for f in bin/brave-browser sbin/pointeur; do echo "base64 -d > /usr/local/$f <<'B64'"; base64 "$here/overlay/usr/local/$f"; echo "B64"; echo "chmod 755 /usr/local/$f"; done
cat <<'EOF'
pointeur materiel --plus-tard; grep SWCursor /etc/X11/xorg.conf.d/11-modesetting.conf
w=/tmp/vt; rm -rf $w; mkdir $w; chown linux:linux $w
sudo -u linux env DISPLAY=:0 XAUTHORITY=/home/linux/.Xauthority XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus HOME=/home/linux \
  brave-browser --user-data-dir=$w/p --no-first-run --password-store=basic --remote-debugging-port=9333 'https://example.com' > $w/log 2>&1 &
sleep 14; grep -ciE 'crashed|exited unexpectedly' $w/log
ls -l /proc/$(pgrep -f type=gpu-process | head -1)/fd | grep -c renderD128
pkill -f "$w/p"; wait; rm -rf $w
EOF
} > "$s"
bash "$here/scripts/cb.sh" "$s"
