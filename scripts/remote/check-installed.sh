
# Checks a Permux installed on the internal storage, after its first boot. Read-only.
export LC_ALL=C
fails=0
ok() { if eval "$2" > /dev/null 2>&1; then echo "PASS $1"; else echo "FAIL $1"; fails=$((fails + 1)); fi; }
root=$(findmnt -nvo SOURCE /); d=/dev/$(lsblk -no PKNAME "$root" | head -1); user=$(id -nu 1000)
p() { case $d in *[0-9]) echo "${d}p$1" ;; *) echo "$d$1" ;; esac; }
none() { for f in "$@"; do [ ! -e "$f" ] || return 1; done; }
slot() { cmp -n "$(stat -c %s "$1")" "$1" "$(p "$2")"; }
session=$(loginctl list-sessions --no-legend | awk '/seat0/{print $1;exit}')
echo "### $(hostname), $user, $(uname -r), $(uptime -p), on $d"

ok "runs from the internal storage" "[ $d = /dev/mmcblk0 ]"
ok "the kernel was given this root" "grep -q root=UUID=\$(blkid -s UUID -o value $root) /proc/cmdline"
ok "/boot is on the same disk" "[ \$(findmnt -nvo SOURCE /boot) = $(p 3) ]"
ok "slot 1 is the running kernel" "slot /boot/vmlinux.kpart-initrd-$(uname -r) 1"
ok "slot 2 is the 6.6 spare" "slot /boot/vmlinux.kpart-initrd-6.6.* 2"
ok "slot 1 boots first, slot 2 after it" "[ \$(cgpt show -i 1 -P $d)\$(cgpt show -i 1 -S $d)\$(cgpt show -i 2 -P $d) = 1015 ]"
ok "no kernel installs itself" "grep -qx flash=manual /etc/velvettools/config && none /boot/hash-* /etc/velvettools/testing"
ok "swap" "swapon --show --noheadings | grep -q /swap/file.0"
ok "nothing of the live session" "none /etc/sudoers.d/permux-live /etc/sddm.conf.d/permux-live.conf /etc/xdg/autostart/permux-installer.desktop /usr/lib/permux/installer"
ok "own machine-id and SSH keys" "grep -qE '^[0-9a-f]{32}$' /etc/machine-id && ls /etc/ssh/ssh_host_ed25519_key"
ok "root is locked" "passwd -S root | grep -q ' L '"
ok "packages" "[ -z \"\$(dpkg --audit)\" ] && apt-get check"
ok "suspend is masked" "[ \$(systemctl is-enabled suspend.target) = masked ]"
for s in sddm keyd NetworkManager bluetooth; do ok "$s runs" "systemctl is-active $s"; done
ok "no failed service" "[ -z \"\$(systemctl --failed --no-legend)\" ]"
ok "GPU driver" "ls -d /sys/bus/platform/drivers/panfrost/*.gpu"
ok "no GPU fault" "! journalctl -k -b -o cat | grep -iE 'panfrost.*(fault|timeout)'"
ok "no kernel bug" "! journalctl -k -b -o cat | grep -E 'Oops|BUG:|WARNING: CPU'"
ok "video decoder" "ls /dev/video* && [ -s /usr/local/lib/va/v4l2_request_drv_video.so ]"
ok "sound card" "aplay -l | grep -q ^card"
systemctl --failed --no-legend

echo "### session"; loginctl show-session "$session" -p Name -p Type -p Desktop | paste -sd' '
systemd-analyze | head -1; journalctl -b --no-pager -o short-monotonic -u plymouth-start -u plymouth-quit | cut -c1-110 | tail -4
echo "### disk"; df -h / /boot | tail -2; free -m | sed -n 2,3p
grep -H . /sys/block/mmcblk0/device/{name,life_time,pre_eol_info} 2>/dev/null
dd if="$(p 4)" of=/dev/null bs=4M count=150 iflag=direct 2>&1 | tail -1
echo "### network"; ip -br a | grep -v '^lo'; nmcli -t -f NAME,TYPE,DEVICE connection show --active
echo "### screens"; for c in /sys/class/drm/card*-*; do echo "${c##*/} $(cat "$c/status")"; done; ls /sys/class/typec 2>/dev/null
echo "### errors"; journalctl -b -p 3 --no-pager -o cat | cut -c1-150 | sort | uniq -c | sort -rn | head -15
echo "##### $fails failure(s)"
