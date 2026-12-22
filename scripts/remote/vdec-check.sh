# Read-only: state after booting the kernel with the video decoder.
export LC_ALL=C
uname -rv; uptime
for v in /sys/class/video4linux/*; do echo "$(basename "$v") $(cat "$v/name")"; done
ls -l /dev/media* /dev/dma_heap/system
cat /sys/class/remoteproc/*/state /sys/class/remoteproc/*/firmware
lsmod | grep -iE 'vcodec|scp'
echo "##### deferred"; cat /sys/kernel/debug/devices_deferred
echo "##### log"; journalctl -k -b --no-pager -o short-monotonic | grep -iE 'scp|vcodec|vdec|cmdq|gce|larb|iommu|genpd|power-controller' | cut -c1-190 | head -50
echo "##### errors"; journalctl -k -b -p err --no-pager -o cat | cut -c1-190 | sort | uniq -c | sort -rn | head -25
echo "##### rest"; sudo -u linux DISPLAY=:0 XAUTHORITY=/home/linux/.Xauthority glxinfo -B 2>&1 | grep -E 'renderer|Accel'
sudo -u linux XDG_RUNTIME_DIR=/run/user/1000 wpctl status | grep -A3 Sinks
bluetoothctl list; systemctl --failed --no-legend
