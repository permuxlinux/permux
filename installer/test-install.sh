#!/bin/bash
# Installs the built image, with XFCE, onto a 20 GB image file laid out as ChromeOS does, and checks the result. Touches no real disk.
# Run as root with WORK set.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
src=$WORK/cm1406-permux.img img=$WORK/install-test.img
s=$(mktemp -d) t=$(mktemp -d) sl='' tl=''
cleanup() {
  umount -R "$t" 2>/dev/null || true; umount -R "$s" 2>/dev/null || true; dmsetup remove permux-test 2>/dev/null || true
  for l in $sl $tl; do losetup -d "$l" || true; done
  if [ -n "${KEEP:-}" ] && [ -f "$img" ]; then mv "$img" "$KEEP"; fi       # for scripts/test-boot.py
  rm -f "$img"; rmdir "$s" "$t" 2>/dev/null || true
}
trap cleanup EXIT
rm -f "$img"; truncate -s 20G "$img"
sl=$(losetup -Pf --show "$src"); tl=$(losetup -Pf --show "$img"); sleep 1
mount -o ro "${sl}p4" "$s"; mount -o ro,noload "${sl}p3" "$s/boot"
conf() { printf '{"disk":"%s","user":"%s","fullname":"Test Permux","password":"pa:ss é1","hostname":"permux-test","desktop":"xfce","keyboard":"fr,us","timezone":"Europe/Paris","ssh":%s}' "$1" "$2" "${3:-false}"; }
go() { python3 "$here/permux-install" --config - --source "$s" --allow-loop "$@"; }
fails=0
ok() { if eval "$2"; then echo "PASS $1"; else echo "FAIL $1"; fails=$((fails + 1)); fi; }

echo "##### refusals"
system=$(lsblk -nrspo NAME,TYPE "$(findmnt -nvo SOURCE /)" 2>/dev/null | awk '$2=="disk"{print $1}') || true
[ -z "$system" ] || ok "refuses the running system's disk" "! conf $system test | go --dry-run >/dev/null"
ok "refuses the source disk" "! conf $sl test | go --dry-run >/dev/null"
ok "refuses a system user name" "! conf $tl daemon | go --dry-run >/dev/null"
ok "dry run writes nothing" "conf $tl test | go --dry-run >/dev/null && cmp -s -n 100000000 $img /dev/zero"

# A volume that the system opened by itself on the first partition, which is what LVM does with the data of ChromeOS
cgpt create "$tl"; cgpt boot -p "$tl" > /dev/null; cgpt add -i 1 -t data -b 204800 -s 2097152 -l STATE "$tl"
cgpt add -i 2 -t kernel -b 64 -s 65536 -l KERN-A "$tl"; cgpt add -i 3 -t rootfs -b 2400256 -s 2097152 -l ROOT-A "$tl"
partprobe "$tl"; dmsetup create permux-test --table "0 2048 linear ${tl}p1 0"
ok "sees ChromeOS and the open volume" "python3 '$here/permux-install' --list --source $s --allow-loop | python3 -c 'import json, sys
d = next(d for d in json.load(sys.stdin) if d[\"path\"] == \"$tl\"); assert d[\"chromeos\"] and d[\"volumes\"] == [\"/dev/mapper/permux-test\"], d'"
mkfs.ext4 -q "${tl}p3"; mount "${tl}p3" "$t"
ok "refuses a disk in use, without touching it" "! conf $tl test | go > $img.log && grep -q '^!! .*en cours d.utilisation' $img.log && [ \$(cgpt show -i 1 -l $tl) = STATE ]"
umount "$t"; rm -f "$img.log"

echo "##### install"
time conf "$tl" test | go
echo "##### result"
cgpt show "$tl" | grep -E 'Label|priority'
mount -o ro "${tl}p4" "$t"; mount -o ro,noload "${tl}p3" "$t/boot"
uuid=$(blkid -p -s UUID -o value "${tl}p4")
for n in 1 2; do ok "slot $n is signed and boots the new root" "futility vbutil_kernel --verify ${tl}p$n --verbose | grep -q root=UUID=$uuid"; done
ok "slot A holds the Permux kernel" "cmp -s -n \$(stat -c %s $t/boot/vmlinux.kpart-initrd-7*+) $t/boot/vmlinux.kpart-initrd-7*+ ${tl}p1"
ok "the open volume was closed" "[ ! -e /dev/mapper/permux-test ]"
ok "fstab uses the new disk" "grep -q $uuid $t/etc/fstab && ! grep -q rootpart $t/etc/fstab"
ok "live user is gone" "! grep -q '^linux:' $t/etc/passwd && [ ! -e $t/home/linux ]"
ok "new user owns its home" "[ \$(stat -c %u $t/home/test) = 1000 ] && grep -qE '^sudo:.*test' $t/etc/group"
hash=$(awk -F: '$1=="test"{print $2}' "$t/etc/shadow")
ok "password is the one typed" "[ \"\$(printf 'pa:ss é1' | chroot $t /usr/bin/perl -e 'print crypt(<STDIN>, \$ARGV[0])' '$hash')\" = '$hash' ]"
ok "root is locked" "grep -q '^root:!' $t/etc/shadow"
ok "no SSH host keys, SSH off" "! ls $t/etc/ssh/ssh_host_* 2>/dev/null && [ ! -e $t/etc/systemd/system/multi-user.target.wants/ssh.service ]"
ok "new machine-id, without a systemd first boot" "[ -f $t/etc/machine-id ] && [ ! -s $t/etc/machine-id ]"
ok "nothing of the live session left" "[ ! -e $t/etc/sudoers.d/permux-live ] && [ ! -e $t/etc/sddm.conf.d/permux-live.conf ] && [ ! -e $t/usr/lib/permux/installer ] && [ ! -e $t/etc/xdg/autostart/permux-installer.desktop ]"
ok "F-key fix installed" "[ -e $t/etc/keyd/default.conf ] && [ -L $t/etc/systemd/system/multi-user.target.wants/keyd.service ]"
ok "XFCE alone, with its own login screen" "[ -e $t/usr/share/xsessions/xfce.desktop ] && [ ! -e $t/usr/share/wayland-sessions/plasma.desktop ] && [ ! -e $t/usr/bin/kwin_wayland ] && [ ! -e $t/usr/bin/sddm ] && [ \$(basename \$(readlink $t/etc/systemd/system/display-manager.service)) = lightdm.service ]"
ok "what both desktops use is still there" "[ -x $t/opt/brave.com/brave/brave ] && [ -x $t/usr/bin/mpv ] && [ -x $t/usr/lib/permux/updater ] && [ -e $t/usr/lib/aarch64-linux-gnu/libvulkan_permux_g57.so ] && [ -x $t/usr/sbin/cupsd ]"
ok "OpenGL driver there, and on trial at the first start" "[ -s $t/usr/lib/permux/gl/lib/libEGL_mesa.so.0 ] && [ \"\$(cat $t/var/lib/permux/opengl-trial)\" = 0 ]"
ok "packages are all configured" "[ -z \"\$(chroot $t dpkg --audit)\" ] && chroot $t dpkg-query -W permux permux-xfce > /dev/null && ! chroot $t dpkg-query -W permux-kde permux-installer > /dev/null 2>&1"
ok "suspend stays off on a disk that is not the internal one" "[ \$(readlink $t/etc/systemd/system/suspend.target) = /dev/null ]"
d=$(mktemp -d); mkdir -p "$d"/etc/systemd/{system,logind.conf.d}; for u in sleep suspend hibernate; do ln -s /dev/null "$d/etc/systemd/system/$u.target"; done; touch "$d/etc/systemd/logind.conf.d/cm1406.conf"
python3 -c "exec(open('$here/permux-install', encoding='utf-8').read().split('if __name__')[0]); allow_suspend('$d')"
ok "and is allowed on the internal one" "[ \"\$(cd $d/etc/systemd && find . ! -type d)\" = ./system/hibernate.target ]"; rm -rf "$d"
ok "swap file" "[ \$(stat -c %s $t/swap/file.0) = 2147483648 ]"
changed() { chroot "$1" dpkg --verify 2>/dev/null | grep -v ' c ' | sort || true; }
bad=$(comm -13 <(changed "$s") <(changed "$t")); echo "$bad" | head -5
ok "every file of every package is intact" "[ -z '$bad' ]"
df -h "$t" "$t/boot"
echo "##### $fails failure(s)"; [ "$fails" = 0 ]
