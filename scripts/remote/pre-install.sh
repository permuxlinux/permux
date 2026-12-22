# Read-only: state before installing the Permux packages.
export LC_ALL=C
uname -rv; uptime -p; who; d=/dev/$(lsblk -no PKNAME "$(findmnt -nvo SOURCE /)" | head -1); echo "disk $d"; cgpt show "$d" | grep -E 'Kernel|priority'
df -h / /boot | tail -2; ls -la /boot; cat /boot/cmdline-custom; echo; cat /etc/velvettools/dtbs /etc/velvettools/panfrost-kver; grep -E '^(flash|init_gen)' /etc/velvettools/config
for s in /sys/bus/usb/devices/*; do [ -f $s/product ] && grep -q RTL9201 $s/product && echo "SSD $(cat $s/speed)M"; done
find /etc -name '*.quirks' -path '*libinput*' -o -path '/etc/keyd/*' -o -name '70-cm1406*' -o -name '90cm1406*' -o -name '10-mediatek*' | xargs ls -l; dpkg -l plymouth keyd 2>/dev/null | grep ^ii
curl -sI -m 8 https://apt.permux.qd.je/dists/trixie/Release | head -1; cat /sys/class/power_supply/*/capacity 2>/dev/null | head -2
journalctl -k -b --no-pager -o short-monotonic | grep -iE 'panfrost.*fault' | cut -c1-120
grep -n -B3 -A12 vtbuild /etc/initramfs/post-update.d/* /etc/kernel/*/* 2>/dev/null | head -40
