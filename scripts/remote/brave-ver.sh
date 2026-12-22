export LC_ALL=C
/opt/brave.com/brave/brave --version
k=$(uname -r); f=/boot/vmlinux.kpart-initrd-$k
h=$(grep -o 'KERNEL_HASH=[0-9a-f]*' /proc/cmdline); grep -aqF "$h" "$f" && echo "running kernel = default kernel ($(uname -v))"
ls -l /dev/dri/by-path; for r in /sys/class/drm/renderD*; do echo "$r $(readlink -f $r/device/driver)"; done
b=/opt/brave.com/brave/brave
grep -aoE '[a-zA-Z-]*render-node[a-zA-Z-]*' $b | sort -u | head; grep -aoE '(Vaapi|AcceleratedVideoDecode)[A-Za-z0-9]{3,50}' $b | sort -u | head -40
