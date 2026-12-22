#!/bin/bash
# Independent read-only checks of the finished rescue image. Run as root with WORK set.
set -uo pipefail
img=${WORK:?set WORK}/${1:-cm1406-rescue.img}
fail=0
check() { local what=$1; shift; if "$@" >/dev/null 2>&1; then echo "PASS $what"; else echo "FAIL $what"; fail=1; fi; }

loop=$(losetup -rPf --show "$img"); t=$(mktemp -d)
trap 'umount -R "$t/m" 2>/dev/null; losetup -d "$loop"; rm -rf "$t"' EXIT
sleep 1
check "btrfs root" btrfs check --readonly "${loop}p4"
check "ext4 boot" e2fsck -fn "${loop}p3"
for p in 1 2; do check "kernel slot $p signature" futility vbutil_kernel --verify "${loop}p$p"; done
[ "${1:-}" = cm1406-permux.img ] || check "slots identical" cmp "${loop}p1" "${loop}p2"
futility vbutil_kernel --get-vmlinuz "${loop}p1" --vmlinuz-out "$t/k.itb" >/dev/null
for c in $(fdtget -l "$t/k.itb" /configurations); do
  n=$(fdtget "$t/k.itb" "/configurations/$c" fdt)
  i=$(( ${n#fdt-} ))
  # image order in the auto-generated FIT: kernel, fdt-1..n, ramdisk
  dumpimage -T flat_dt -p "$i" -o "$t/$n.dtb" "$t/k.itb" >/dev/null
  echo "$c: $(fdtget "$t/$n.dtb" / compatible)"
  check "$c keymap" fdtget "$t/$n.dtb" /soc/spi@11010800/ec@0/keyboard-controller linux,keymap
done
mkdir "$t/m"; mount -o ro "${loop}p4" "$t/m"; mount -o ro,noload "${loop}p3" "$t/m/boot"
cat "$t/m/etc/velvettools/dtbs" "$t/m/etc/default/keyboard"
slot() { cmp -n "$(stat -c %s "$t/m/boot/vmlinux.kpart-initrd-$1")" "$t/m/boot/vmlinux.kpart-initrd-$1" "${loop}p$2"; }
if [ -x "$t/m/usr/local/sbin/kernel-secours" ]; then
  k=$(ls "$t/m/lib/modules" | grep -- -tarkin)
  check "slot 1 is Panfrost ($k)" slot "$k" 1
  check "slot 2 is 6.6" slot 6.6.119-skw-150+ 2
  check "panfrost built in" grep -qx CONFIG_DRM_PANFROST=y "$t/m/boot/config-$k"
  check "no kernel auto-installed" test -z "$(ls "$t"/m/boot/hash-* "$t/m/etc/velvettools/testing" 2>/dev/null)"
  check "Bluetooth, audio and Wi-Fi in slot 1 trees" sh -c "fdtget $t/fdt-1.dtb /soc/pinctrl@10005000/bt-pins/pins-bt-kill pinmux && fdtget $t/fdt-1.dtb /sound compatible && test \$(fdtget $t/fdt-1.dtb /soc/pcie@112f0000 status) = okay"
  check "Xorg display fix" test -f "$t/m/etc/X11/xorg.conf.d/10-mediatek-primary.conf"
  check "audio profile" test -f "$t/m/usr/share/alsa/ucm2/conf.d/mt8189_rt5650/HiFi.conf"
  check "audio service enabled" test -L "$t/m/etc/systemd/system/multi-user.target.wants/cm1406-audio.service"
  check "fixed audio driver" cmp "$WORK/modroot/lib/modules/$k/kernel/sound/soc/mediatek/mt8189/mt8189-nau8825.ko" "$t/m/lib/modules/$k/kernel/sound/soc/mediatek/mt8189/mt8189-nau8825.ko"
  check "driver newer than its fix" test "$WORK/build/sound/soc/mediatek/mt8189/mt8189-nau8825.ko" -nt "$WORK/linux-next/sound/soc/mediatek/mt8189/mt8189-nau8825.c"
  check "video decoder in slot 1 tree" fdtget "$t/fdt-1.dtb" /soc/video-decoder@16000000 compatible
  check "decoder firmware" cmp "$WORK/scp.img" "$t/m/usr/lib/firmware/mediatek/mt8189/scp.img"
  check "VA-API driver" cmp "$WORK/v4l2_request_drv_video.so" "$t/m/usr/local/lib/va/v4l2_request_drv_video.so"
  check "mpv uses it" grep -qx hwdec=vaapi "$t/m/etc/mpv/mpv.conf"
  check "Brave installed" test -x "$t/m/opt/brave.com/brave/brave"
  check "Brave launcher" grep -q '^Exec=/usr/local/bin/brave-browser' "$t/m/usr/local/share/applications/brave-browser.desktop"
  check "no Firefox" test ! -e "$t/m/usr/bin/firefox-esr"
  check "hardware pointer" sh -c "! grep -q '^[[:space:]]*Option.*SWCursor.*true' $t/m/etc/X11/xorg.conf.d/11-modesetting.conf"
  check "pointer fix in the kernel" test "$WORK/build/arch/arm64/boot/Image" -nt "$WORK/linux-next/drivers/iommu/mtk_iommu.c"
  check "KDE Wayland" test -f "$t/m/usr/share/wayland-sessions/plasma.desktop" -a -x "$t/m/usr/bin/kwin_wayland"
  check "XFCE" test -f "$t/m/usr/share/xsessions/xfce.desktop"
  check "SDDM is the login screen" sh -c "readlink $t/m/etc/systemd/system/display-manager.service | grep -q sddm"
  check "keyd enabled" test -L "$t/m/etc/systemd/system/multi-user.target.wants/keyd.service"
  check "Alt+F4" grep -qx "scale = A-f4" "$t/m/etc/keyd/default.conf"
  check "touchpad pressure" grep -qx "AttrPressureRange=8:5" "$t/m/etc/libinput/local-overrides.quirks"
  check "installer" test -x "$t/m/usr/lib/permux/installer/permux-install" -a -f "$t/m/etc/xdg/autostart/permux-installer.desktop"
  check "boot logo in the initramfs" sh -c "lsinitramfs $t/m/boot/initrd.img-$k | grep -q themes/permux/permux.script"
  check "slot 1 starts with the logo" sh -c "futility vbutil_kernel --verify ${loop}p1 --verbose | grep -q 'root=LABEL=rootpart quiet splash'"
  check "slot 2 shows its messages" sh -c "futility vbutil_kernel --verify ${loop}p2 --verbose | grep -q 'root=LABEL=rootpart loglevel=6'"
  check "PyQt6" sh -c "ls $t/m/usr/lib/python3/dist-packages/PyQt6/QtWidgets*.so"
  check "resolv.conf restored" test -e "$t/m/etc/resolv.conf" -o -L "$t/m/etc/resolv.conf"
  df -h "$t/m" | tail -1
fi
if [ -f "$t/m/etc/velvettools/panfrost-kver" ]; then
  k=$(cat "$t/m/etc/velvettools/panfrost-kver")
  check "mainline kpart signature" futility vbutil_kernel --verify "$t/m/boot/vmlinux.kpart-initrd-$k"
  check "mainline not auto-installed" test ! -e "$t/m/boot/hash-$k"
  check "no kernel marked for testing" test ! -e "$t/m/etc/velvettools/testing"
  check "manual flashing" grep -qx flash=manual "$t/m/etc/velvettools/config"
  check "slot 1 is 6.6" cmp -n "$(stat -c %s "$t/m/boot/vmlinux.kpart-initrd-6.6.119-skw-150+")" "$t/m/boot/vmlinux.kpart-initrd-6.6.119-skw-150+" "${loop}p1"
  check "test-panfrost" test -x "$t/m/usr/local/sbin/test-panfrost"
  check "8 + 8 mainline trees" test "$(ls "$t/m/usr/local/share/panfrost-dtb/"{base,complet}/*.dtb | wc -l)" = 16
  check "resolv.conf restored" test -e "$t/m/etc/resolv.conf" -o -L "$t/m/etc/resolv.conf"
  cat "$t/m/etc/default/locale"
fi
exit $fail
