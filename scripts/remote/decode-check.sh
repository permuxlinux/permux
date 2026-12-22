#!/bin/bash
# Compares each picture that the video processor decodes with the one of the CPU, in H.264 and VP9. Run it after a change of kernel,
# of driver or of SCP firmware. As root on the Chromebook; needs the internet the first time (two films of 10 seconds).
export LC_ALL=C; d=/var/tmp/permux-films; mkdir -p "$d"; bad=0
base=https://test-videos.co.uk/vids/bigbuckbunny
[ -s "$d/h264.mp4" ] || curl -fsSL -o "$d/h264.mp4" "$base/mp4/h264/1080/Big_Buck_Bunny_1080_10s_5MB.mp4"
[ -s "$d/vp9.webm" ] || curl -fsSL -o "$d/vp9.webm" "$base/webm/vp9/1080/Big_Buck_Bunny_1080_10s_5MB.webm"
chmod 777 "$d"; user=$(id -un 1000)
echo "firmware: $(dmesg | grep -oE 'SCP is ready.*' | tail -1)"
interrupts() { awk '/video-codec/{for(i=2;i<=9;i++) s+=$i} END{print s+0}' /proc/interrupts; }
frames() { # film, hwdec: the checksum of each picture
  rm -f "$d/out"
  nice -n 19 setpriv --reuid=1000 --regid="$(id -g "$user")" --init-groups env HOME=/tmp LIBVA_DRIVERS_PATH=/usr/local/lib/va LIBVA_DRIVER_NAME=v4l2_request \
    mpv --no-config --no-audio --hwdec="$2" --vf=format=yuv420p --ovc=rawvideo --of=framemd5 --o="$d/out" "$1" > "$d/$2.log" 2>&1
  grep -v '^#' "$d/out" | awk '{print $NF}'
}
for f in "$d"/h264.mp4 "$d"/vp9.webm; do
  frames "$f" no > "$d/cpu"; a=$(interrupts); frames "$f" vaapi-copy > "$d/hw"; b=$(interrupts)
  n=$(wc -l < "$d/cpu")
  if [ "$n" -gt 100 ] && [ $((b - a)) -ge "$n" ] && cmp -s "$d/cpu" "$d/hw"; then echo "PASS ${f##*/}: $n pictures, all the same, $((b - a)) interrupts of the decoder"
  else echo "FAIL ${f##*/}: $n pictures, $(diff "$d/cpu" "$d/hw" | grep -c '^>') differ, $((b - a)) interrupts of the decoder"; tail -5 "$d/vaapi-copy.log"; bad=1; fi
done
dmesg | grep -iE 'scp|vcodec' | grep -iE 'err|fail|timeout|crash|watchdog' | tail -5
exit $bad