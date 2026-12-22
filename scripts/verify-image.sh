#!/bin/bash
# Independent read-only checks of the finished installation image. Run as root with WORK set.
set -uo pipefail
here=$(cd "$(dirname "$0")/.." && pwd); img=${WORK:?set WORK}/${1:-cm1406-permux.img} pool=${REPO_DIR:-$here/repo}/pool/main
fail=0
check() { local what=$1; shift; if "$@" >/dev/null 2>&1; then echo "PASS $what"; else echo "FAIL $what"; fail=1; fi; }

loop=$(losetup -rPf --show "$img"); t=$(mktemp -d); mkdir "$t/m"; m=$t/m
trap 'umount -R "$m" 2>/dev/null; losetup -d "$loop"; rm -rf --one-file-system "$t"' EXIT
sleep 1
check "partition table" cgpt show "$loop"
check "btrfs root" btrfs check --readonly "${loop}p4"
check "ext4 boot" e2fsck -fn "${loop}p3"
mount -o ro "${loop}p4" "$m"; mount -o ro,noload "${loop}p3" "$m/boot"
k=$(ls "$m/boot" | sed -n 's/^Image-\(7.*\)/\1/p')
echo "kernel: $k"

echo "### boot slots"
check "one kernel and its spare" test "$(ls "$m"/boot/Image-* | wc -l) $(ls "$m/lib/modules" | wc -l)" = "2 2"
for p in 1 2; do check "slot $p signature" futility vbutil_kernel --verify "${loop}p$p"; futility vbutil_kernel --verify "${loop}p$p" --verbose > "$t/slot$p"; done
slot() { cmp -n "$(stat -c %s "$m/boot/vmlinux.kpart-initrd-$1")" "$m/boot/vmlinux.kpart-initrd-$1" "${loop}p$2"; }
check "slot 1 is $k" slot "$k" 1
check "slot 2 is 6.6" slot 6.6.119-skw-150+ 2
check "slot 1 boots first" sh -c "cgpt show -i 1 -P $loop | grep -qx 10 && cgpt show -i 1 -S $loop | grep -qx 1"
check "slot 1: right root, with the logo" grep -q 'root=LABEL=rootpart quiet splash' "$t/slot1"
check "slot 2: right root, with its messages" grep -q 'root=LABEL=rootpart loglevel=6' "$t/slot2"
check "the root has that label" test "$(blkid -p -s LABEL -o value "${loop}p4")" = rootpart
check "no kernel installs itself" test -z "$(ls "$m"/boot/hash-* "$m/etc/velvettools/testing" 2>/dev/null)" -a "$(grep -cx flash=manual "$m/etc/velvettools/config")" = 1
futility vbutil_kernel --get-vmlinuz "${loop}p1" --vmlinuz-out "$t/k.itb" > /dev/null
n=0
for c in $(fdtget -l "$t/k.itb" /configurations); do
  f=$(fdtget "$t/k.itb" "/configurations/$c" fdt); n=$((n + 1))
  # image order in the auto-generated FIT: kernel, fdt-1..n, ramdisk
  dumpimage -T flat_dt -p "${f#fdt-}" -o "$t/$f.dtb" "$t/k.itb" > /dev/null
  check "$c $(fdtget "$t/$f.dtb" / compatible | cut -d' ' -f1): keyboard, Bluetooth, sound, Wi-Fi, video, eMMC, HDMI" sh -c "
    fdtget $t/$f.dtb /soc/spi@11010800/ec@0/keyboard-controller linux,keymap && fdtget $t/$f.dtb /soc/pinctrl@10005000/bt-pins/pins-bt-kill pinmux &&
    fdtget $t/$f.dtb /sound compatible && test \$(fdtget $t/$f.dtb /soc/pcie@112f0000 status) = okay &&
    fdtget $t/$f.dtb /soc/video-decoder@16000000 compatible && fdtget $t/$f.dtb /soc/i2c@11d73000/hdmi-bridge@58 ivdd-supply && test \$(fdtget $t/$f.dtb /soc/mmc@11230000 status) = okay"
done
check "8 device trees" test "$n" = 8
lsinitramfs "$m/boot/initrd.img-$k" > "$t/initrd" 2>/dev/null
check "logo in the initramfs" grep -q themes/permux/permux.script "$t/initrd"
for o in DRM_PANFROST=y BTRFS_FS=y MMC_MTK=y EXFAT_FS=m UHID=m DRM_ITE_IT61620=y DRM_MEDIATEK_DP_V2=y GPIO_CROS_EC=y; do check "kernel has $o" grep -qx "CONFIG_$o" "$m/boot/config-$k"; done

echo "### system"
check "packages all configured" test -z "$(awk '/^Status:/ && !/ok (installed|config-files)$/' "$m/var/lib/dpkg/status")"
for p in permux permux-{archive,tools,hardware,vaapi,vulkan,opengl,desktop,boot,splash,kde,xfce,installer} linux-image-permux; do
  check "$p, newest version" test "$(awk -v p="$p" '$1=="Package:"{k=$2} $1=="Version:"&&k==p{print $2}' "$m/var/lib/dpkg/status")" = "$(dpkg-deb -f "$(ls "$pool/${p}"_*.deb | sort -V | tail -1)" Version)"
done
on() { test -L "$m/etc/systemd/system/$1"; }
check "SDDM is the login screen" sh -c "readlink $m/etc/systemd/system/display-manager.service | grep -q sddm"
check "keyd, sound and Wi-Fi start" test -L "$m/etc/systemd/system/multi-user.target.wants/keyd.service" -a -L "$m/etc/systemd/system/multi-user.target.wants/cm1406-audio.service" -a -L "$m/etc/systemd/system/multi-user.target.wants/NetworkManager.service"
check "only the lid and the keyboard end a suspend" test -x "$m/usr/lib/systemd/system-sleep/permux-wake"
check "suspend is masked" test "$(readlink "$m/etc/systemd/system/suspend.target")" = /dev/null
check "KDE Wayland" test -f "$m/usr/share/wayland-sessions/plasma.desktop" -a -x "$m/usr/bin/kwin_wayland"
check "XFCE, its login screen shows the accounts" test -f "$m/usr/share/xsessions/xfce.desktop" -a -f "$m/usr/share/lightdm/lightdm.conf.d/60-permux.conf" -a ! -e "$m/etc/lightdm/slick-greeter.conf"
check "XFCE panel: valid, every plugin installed, nobody's home" python3 - "$m" <<'EOF'
import glob, os, sys, xml.etree.ElementTree as xml
root = sys.argv[1]
files = [root + "/etc/xdg/xfce4/panel/default.xml"] + glob.glob(root + "/etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfce4-panel.xml")
for file in files:
    names = [p.get("name") for p in xml.parse(file).getroot().iter("property")]
    plugins = [p.get("value") for p in xml.parse(file).getroot().iter("property") if p.get("name")[7:].isdigit()]
    assert "panel-1" in names and "launcher" in plugins
    assert all(os.path.exists(f"{root}/usr/share/xfce4/panel/plugins/{name}.desktop") for name in plugins)
    assert "/home/" not in open(file).read()
EOF
check "Alt+F4" grep -qx "scale = A-f4" "$m/etc/keyd/default.conf"
check "touchpad pressure" grep -qx "AttrPressureRange=8:5" "$m/etc/libinput/local-overrides.quirks"
check "hardware pointer" sh -c "! grep -q '^[[:space:]]*Option.*SWCursor.*true' $m/etc/X11/xorg.conf.d/11-modesetting.conf"
check "decoder driver, and firmware that may be published" test -s "$m/usr/local/lib/va/v4l2_request_drv_video.so" -a ! -e "$m/usr/lib/firmware/mediatek/mt8189/scp.img"
check "decoder firmware" cmp "$here/packaging/firmware/scp.img" "$m/usr/lib/firmware/updates/mediatek/mt8189/scp.img"
check "OpenGL driver, on trial at the first start" test -s "$m/usr/lib/permux/gl/lib/libEGL_mesa.so.0" -a -s "$m/var/lib/permux/opengl-trial" -a ! -e "$m/etc/ld.so.conf.d/00-permux-opengl.conf"
check "Vulkan driver" test -s "$m/usr/lib/aarch64-linux-gnu/libvulkan_permux_g57.so" -a -s "$m/usr/share/vulkan/icd.d/permux_g57_icd.json"
check "repository, with its key" sh -c "grep -qx 'URIs: https://apt.permux.qd.je' $m/etc/apt/sources.list.d/permux.sources && cmp '$here/packaging/permux-archive-keyring.asc' $m/usr/share/keyrings/permux-archive-keyring.asc"
check "Debian and Brave repositories" sh -c "grep -rq trixie-security $m/etc/apt/sources.list* && test -s $m/etc/apt/sources.list.d/brave-browser-release.sources"
check "looks for updates" test -x "$m/usr/lib/permux/updater" -a -f "$m/etc/xdg/autostart/permux-update.desktop"
check "Wi-Fi firmware" test -n "$(ls "$m/usr/lib/firmware/mediatek/mt7925")"
check "Brave" test -x "$m/opt/brave.com/brave/brave"
check "Brave menu entry" grep -q '^Exec=/usr/local/bin/brave-browser' "$m/usr/local/share/applications/brave-browser.desktop"
check "no Firefox" test ! -e "$m/usr/bin/firefox-esr"
check "French" grep -qx LANG=fr_FR.UTF-8 "$m/etc/default/locale"
check "not a first boot for systemd" test -f "$m/etc/machine-id" -a ! -s "$m/etc/machine-id"
check "nothing left of the build" test ! -e "$m/usr/sbin/policy-rc.d" -a ! -e "$m/etc/resolv.conf.orig" -a ! -e "$m/boot/norebuild"

echo "### live session"
check "installer is the one of the sources" sh -c "cmp '$here/installer/permux-install' $m/usr/lib/permux/installer/permux-install && cmp '$here/installer/permux-installer-gui' $m/usr/lib/permux/installer/permux-installer-gui"
check "installer opens by itself" test -f "$m/etc/xdg/autostart/permux-installer.desktop"
check "automatic login" grep -qx User=linux "$m/etc/sddm.conf.d/permux-live.conf"
check "PyQt6 on Wayland" sh -c "ls $m/usr/lib/python3/dist-packages/PyQt6/QtWidgets*.so && find $m/usr/lib -name 'libqwayland-generic.so' | grep -q ."
df -h "$m" "$m/boot" | tail -2
exit $fail
