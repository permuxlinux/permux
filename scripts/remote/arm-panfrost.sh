export LC_ALL=C
set -e
uname -r
cat > /etc/X11/xorg.conf.d/10-mediatek-primary.conf <<'EOF'
# Under mainline the GPU (panfrost) is card0 and has no outputs: the display controller has to be the primary device.
Section "OutputClass"
	Identifier	"mediatek display"
	MatchDriver	"mediatek"
	Driver		"modesetting"
	Option		"PrimaryGPU" "true"
EndSection

EOF
grep -h DRIVER /sys/class/drm/card*/device/uevent
test-panfrost complet 2>&1 | grep -vE '^ *[0-9.]+ %|^Image' | tail -45
echo "##### state"
cat /etc/velvettools/panfrost-mode
ls /boot/hash-7* /etc/velvettools/testing 2>&1 || true
k=$(cat /etc/velvettools/panfrost-kver)
d=/dev/$(lsblk -no PKNAME "$(findmnt -no SOURCE /)" | head -1)
cmp -n $(stat -c %s "/boot/vmlinux.kpart-initrd-$k") "/boot/vmlinux.kpart-initrd-$k" "${d}2" && echo "slot B = mainline"
cmp -n $(stat -c %s /boot/vmlinux.kpart-initrd-6.6.119-skw-150+) /boot/vmlinux.kpart-initrd-6.6.119-skw-150+ "${d}1" && echo "slot A = 6.6"
cgpt show "$d" | grep -A3 Kernel | grep -E 'Label|Attr'
