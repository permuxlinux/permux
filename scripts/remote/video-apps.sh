# Plays a local 1080p60 clip (muted) in mpv and Firefox (throwaway profile), with and without the decoder, and measures CPU.
export LC_ALL=C
w=/tmp/vt; rm -rf $w; mkdir $w; cd $w
ffmpeg -loglevel error -f lavfi -i testsrc2=size=1920x1080:rate=60,format=yuv420p -t 40 -c:v libvpx-vp9 -b:v 6M -deadline realtime -cpu-used 8 -row-mt 1 -threads 8 -g 120 c.webm
echo '<body style="margin:0;background:#000"><video src="c.webm" autoplay muted loop style="width:100%"></video>' > p.html
chown -R linux:linux $w
irq() { awk '/vcodec|vdec|16025000/{for(i=2;i<=9;i++)s+=$i}END{print s+0}' /proc/interrupts; }
cpu() { awk '/^cpu /{print $2+$3+$4+$7+$8}' /proc/stat; }
u() { sudo -u linux env DISPLAY=:0 XAUTHORITY=/home/linux/.Xauthority XDG_RUNTIME_DIR=/run/user/1000 HOME=/home/linux "$@"; }
VA="LIBVA_DRIVERS_PATH=/usr/local/lib/va LIBVA_DRIVER_NAME=v4l2_request"
measure() { # name, warmup
  sleep $2; a=$(cpu); i=$(irq); sleep 10; echo "$1: $(( ($(cpu) - a) / 10 ))% of one core (system total), $(( ($(irq) - i) / 10 )) decoder irq/s"; }
measure idle 3
u mpv --no-config --no-audio --hwdec=no --fs c.webm > m0.log 2>&1 & measure "mpv software" 5; pkill -x mpv; wait
u env $VA mpv --no-config --no-audio --hwdec=vaapi --gpu-context=x11egl --fs c.webm > m1.log 2>&1 & measure "mpv vaapi" 5; pkill -x mpv; wait
grep -aE 'hwdec|hardware|VO:|rror|Dropped' m1.log | tail -6
ff() { # name, extra env...
  n=$1; shift; rm -rf prof; u mkdir prof
  u tee prof/user.js >/dev/null <<'EOF'
user_pref("media.autoplay.default", 0);
user_pref("media.ffmpeg.vaapi.enabled", true);
user_pref("media.hardware-video-decoding.force-enabled", true);
user_pref("browser.shell.checkDefaultBrowser", false);
user_pref("browser.aboutwelcome.enabled", false);
user_pref("datareporting.policy.dataSubmissionEnabled", false);
EOF
  u env "$@" MOZ_LOG=PlatformDecoderModule:4,FFmpegVideo:4,Dmabuf:3 timeout -k 5 45 firefox-esr --no-remote --profile $w/prof file://$w/p.html > "ff-$n.log" 2>&1 &
  measure "firefox $n" 18
  pkill -f "$w/prof"; wait
  grep -aoiE '(VA-API|VAAPI|v4l2request|libva|sandbox)[^\r]{0,130}' "ff-$n.log" | sort | uniq -c | sort -rn | head -12
}
ff software NOTHING=1
ff vaapi $VA
ff vaapi-nosandbox $VA MOZ_DISABLE_RDD_SANDBOX=1
cd /; rm -rf $w
journalctl -k --since '-4min' --no-pager -o cat | cut -c1-160 | sort | uniq -c | head -12
