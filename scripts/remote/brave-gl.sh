# Tries Brave's graphics back ends with the decoder flags on a local clip (throwaway profiles).
export LC_ALL=C
w=/tmp/vt; rm -rf $w; mkdir $w; cd $w
ffmpeg -loglevel error -f lavfi -i testsrc2=size=1920x1080:rate=60,format=yuv420p -t 30 -c:v libvpx-vp9 -b:v 6M -deadline realtime -cpu-used 8 -row-mt 1 -threads 8 -g 120 c.webm
echo '<body style="margin:0;background:#000"><video src="c.webm" autoplay muted loop style="width:100%"></video>' > p.html
chown -R linux:linux $w
irq() { awk '/vcodec|vdec|16025000/{for(i=2;i<=9;i++)s+=$i}END{print s+0}' /proc/interrupts; }
cpu() { awk '/^cpu /{print $2+$3+$4+$7+$8}' /proc/stat; }
run() { n=$1; shift
  sudo -u linux env DISPLAY=:0 XAUTHORITY=/home/linux/.Xauthority XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus HOME=/home/linux /usr/local/bin/brave-browser "$@" \
    --user-data-dir=$w/prof-$n --no-first-run --no-default-browser-check --password-store=basic --enable-logging=stderr --vmodule='*vaapi*=2,*decoder_selector*=2' file://$w/p.html > $n.log 2>&1 &
  sleep 17; a=$(cpu); i=$(irq); sleep 8
  echo "##### $n: $(( ($(cpu) - a) / 8 ))% of one core, $(( ($(irq) - i) / 8 )) decoder irq/s, dri fds: $(for p in $(pgrep -f type=gpu-process); do ls -l /proc/$p/fd; done 2>/dev/null | grep -c renderD128)"
  pkill -f "$w/prof-$n"; wait
  grep -vE 'dbus|gcm|registration' $n.log | grep -iE 'vaapi|libva|gl_|egl|angle|gbm|gpu|error' | sed 's/^\[[^:]*:[^:]*:[^:]*:/[/' | cut -c1-230 | sort | uniq -c | sort -rn | head -16
}
R=--render-node-override=/dev/dri/renderD128
run gl-egl --use-gl=angle --use-angle=gl-egl $R
# A later --enable-features replaces the launcher's list: no zero copy
run gles-egl-copy --use-gl=angle --use-angle=gles-egl $R --enable-features=VaapiVideoDecoder,VaapiIgnoreDriverChecks,AcceleratedVideoDecodeLinuxGL
run gl-egl-copy --use-gl=angle --use-angle=gl-egl $R --enable-features=VaapiVideoDecoder,VaapiIgnoreDriverChecks,AcceleratedVideoDecodeLinuxGL
journalctl --since -3min --no-pager -o cat | grep -iE 'segfault|brave.*(signal|trap|dump)|audit.*brave' | cut -c1-200 | tail -5
cd /; rm -rf $w
sudo -u linux env DISPLAY=:0 XAUTHORITY=/home/linux/.Xauthority glxinfo -B | grep -E 'version|profile'
