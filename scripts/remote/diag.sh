# Read-only: which kernels booted, and how far the mainline one got.
export LC_ALL=C
uname -r; cat /proc/device-tree/compatible | tr '\0' ' '; echo
journalctl --list-boots --no-pager | tail -8
echo "##### boots by kernel"
for b in $(journalctl --list-boots --no-pager | awk '$1 ~ /^-?[0-9]+$/{print $1}' | tail -8); do
  echo "$b $(journalctl -k -b "$b" --no-pager -o cat | grep -m1 'Linux version' | cut -c1-70)"
done
main=$(for b in $(journalctl --list-boots --no-pager | awk '$1 ~ /^-?[0-9]+$/{print $1}'); do
  journalctl -k -b "$b" --no-pager -o cat | grep -m1 -q 'Linux version 7\.3' && echo "$b"; done | tail -1)
echo "mainline boot: ${main:-none}"
if [ -n "$main" ]; then
  echo "##### gpu / display"
  journalctl -k -b "$main" --no-pager -o short-monotonic | grep -iE 'panfrost|mali|mediatek-d|mtk[-_]d|edp|panel|\[drm|fbcon|simpledrm|backlight|iommu|smi' | head -70
  echo "##### kernel errors"
  journalctl -k -b "$main" -p warning --no-pager -o short-monotonic | head -90
  echo "##### lightdm / failed units"
  journalctl -b "$main" --no-pager -o short-monotonic | grep -iE 'lightdm|Xorg|Failed|graphical|multi-user' | head -40
  echo "##### last lines"
  journalctl -b "$main" --no-pager -o short-monotonic | tail -15
fi
echo "##### Xorg logs"
ls -l --time-sort=yes /var/log/Xorg* /var/log/lightdm /sys/fs/pstore 2>/dev/null || ls -lt /var/log/Xorg* /var/log/lightdm /sys/fs/pstore
for f in /var/log/Xorg.0.log /var/log/Xorg.0.log.old; do echo "== $f"; grep -m1 'Linux' "$f"; grep -E '\(EE\)|no screens|/dev/dri|Fatal' "$f" | head -25; done
echo "##### slots"
cgpt show /dev/"$(lsblk -no PKNAME "$(findmnt -no SOURCE /)" | head -1)" | grep -A3 Kernel
