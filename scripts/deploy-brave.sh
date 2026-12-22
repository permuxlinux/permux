#!/bin/bash
# Installs the Brave launcher on the Chromebook, then plays a local 1080p60 clip with and without the decoder.
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd); s=$(mktemp); trap 'rm -f "$s"' EXIT
{
echo 'export LC_ALL=C'
for f in brave-browser setup-brave; do echo "base64 -d > /usr/local/bin/$f <<'B64'"; base64 "$here/overlay/usr/local/bin/$f"; echo B64; done
cat <<'EOF'
chmod 755 /usr/local/bin/brave-browser /usr/local/bin/setup-brave; setup-brave
readlink -f /usr/bin/x-www-browser; cat /etc/xdg/mimeapps.list; grep -h ^Exec /usr/local/share/applications/brave-browser.desktop
w=/tmp/vt; rm -rf $w; mkdir $w; cd $w
ffmpeg -loglevel error -f lavfi -i testsrc2=size=1920x1080:rate=60,format=yuv420p -t 30 -c:v libvpx-vp9 -b:v 6M -deadline realtime -cpu-used 8 -row-mt 1 -threads 8 -g 120 c.webm
echo '<body style="margin:0;background:#000"><video src="c.webm" autoplay muted loop style="width:100%"></video>' > p.html
chown -R linux:linux $w
irq() { awk '/vcodec|vdec|16025000/{for(i=2;i<=9;i++)s+=$i}END{print s+0}' /proc/interrupts; }
cpu() { awk '/^cpu /{print $2+$3+$4+$7+$8}' /proc/stat; }
run() { # name, command
  n=$1; shift
  sudo -u linux env DISPLAY=:0 XAUTHORITY=/home/linux/.Xauthority XDG_RUNTIME_DIR=/run/user/1000 HOME=/home/linux "$@" \
    --user-data-dir=$w/prof-$n --no-first-run --no-default-browser-check --password-store=basic --enable-logging=stderr --vmodule='*vaapi*=2,*video_decoder*=1' file://$w/p.html > $n.log 2>&1 &
  sleep 20; a=$(cpu); i=$(irq); sleep 10
  echo "brave $n: $(( ($(cpu) - a) / 10 ))% of one core, $(( ($(irq) - i) / 10 )) decoder irq/s"
  ps -eo args | grep -c '[-]-no-sandbox'
  pkill -f "$w/prof-$n"; wait
  grep -iE 'vaapi|libva|sandbox|error' $n.log | cut -c1-200 | sort | uniq -c | sort -rn | head -8
}
run software /usr/bin/brave-browser-stable
run decoder /usr/local/bin/brave-browser
cd /; rm -rf $w
EOF
} > "$s"
bash "$here/scripts/cb.sh" "$s"
