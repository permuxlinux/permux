# Brave under the running KDE Wayland session: 1080p60 VP9 clip with and without the video decoder (throwaway profiles).
export LC_ALL=C
w=/tmp/vt; rm -rf $w; mkdir $w; cd $w
ffmpeg -loglevel error -f lavfi -i testsrc2=size=1920x1080:rate=60,format=yuv420p -t 30 -c:v libvpx-vp9 -b:v 6M -deadline realtime -cpu-used 8 -row-mt 1 -threads 8 -g 120 c.webm
echo '<body style="margin:0;background:#000"><video id=v src="c.webm" autoplay muted loop style="width:100%"></video><script>setInterval(()=>{let q=v.getVideoPlaybackQuality();console.log("FRAMES",q.totalVideoFrames,"DROPPED",q.droppedVideoFrames,"T",v.currentTime.toFixed(1))},4000)</script>' > p.html
chown -R linux:linux $w; ls /run/user/1000 | grep wayland
irq() { awk '/vcodec|vdec|16025000/{for(i=2;i<=9;i++)s+=$i}END{print s+0}' /proc/interrupts; }
cpu() { awk '/^cpu /{print $2+$3+$4+$7+$8}' /proc/stat; }
run() { n=$1; shift
  sudo -u linux env WAYLAND_DISPLAY=wayland-0 XDG_SESSION_TYPE=wayland XDG_CURRENT_DESKTOP=KDE XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus HOME=/home/linux \
    LIBVA_DRIVERS_PATH=/usr/local/lib/va LIBVA_DRIVER_NAME=v4l2_request /usr/bin/brave-browser-stable --ozone-platform=wayland "$@" \
    --user-data-dir=$w/prof-$n --no-first-run --no-default-browser-check --password-store=basic --enable-logging=stderr --vmodule='*vaapi*=2' file://$w/p.html > $n.log 2>&1 &
  sleep 18; a=$(cpu); i=$(irq); sleep 10
  echo "##### $n: $(( ($(cpu) - a) / 10 ))% of one core, $(( ($(irq) - i) / 10 )) decoder irq/s, gpu fds $(for p in $(pgrep -f type=gpu-process); do ls -l /proc/$p/fd; done 2>/dev/null | grep -c renderD128)"
  pkill -f "$w/prof-$n"; wait
  grep -oE 'FRAMES.*T [0-9.]+' $n.log | tail -1
  grep -vE 'dbus|gcm|registration|FRAMES|first_paint' $n.log | grep -iE 'vaapi|libva|gl_|egl|gbm|gpu|crash|shared_image' | sed 's/^\[[^:]*:[^:]*:[^:]*:/[/' | cut -c1-210 | sort | uniq -c | sort -rn | head -9
}
V=--enable-features=VaapiVideoDecoder,VaapiIgnoreDriverChecks,AcceleratedVideoDecodeLinuxGL,AcceleratedVideoDecodeLinuxZeroCopyGL
R=--render-node-override=/dev/dri/renderD128
run plain
run va-default $V $R --disable-features=UseChromeOSDirectVideoDecoder
run va-gles $V $R --disable-features=UseChromeOSDirectVideoDecoder --use-gl=angle --use-angle=gles
cd /; rm -rf $w
