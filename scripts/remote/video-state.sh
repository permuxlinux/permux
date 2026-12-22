# Read-only: PipeWire state, video devices, codec driver, firmware and players available.
export LC_ALL=C
p() { sudo -u linux XDG_RUNTIME_DIR=/run/user/1000 LC_ALL=C "$@"; }
p systemctl --user is-active pipewire pipewire-pulse wireplumber
p pactl info | grep -E 'Server Name|Default S'
p pactl list sinks short; p pactl list sink-inputs | grep -E 'application.name|Mute|Volume' 
echo "##### video"
uname -r; ls -l /dev/video* /dev/media* 2>/dev/null
for v in /dev/video*; do cat /sys/class/video4linux/$(basename $v)/name; done
lsmod | grep -iE 'vcodec|mtk_scp|v4l2|rpmsg'
k=$(uname -r); find /lib/modules/$k -name '*vcodec*' -o -name 'mtk_scp*' -o -name 'mtk-mdp*'
ls /lib/firmware/mediatek/mt8189 /lib/firmware/mediatek/mt8188 2>&1
dpkg -l | awk '/^ii/ && $2 ~ /^(ffmpeg|mpv|vlc|gstreamer1.0-plugins-(bad|good)|gstreamer1.0-libav|chromium|firefox-esr|libva2|libavcodec61|v4l-utils|celluloid|parole)(:|$)/{print $2,$3}'
