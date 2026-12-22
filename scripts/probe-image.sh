#!/bin/bash
# Read-only look at the built image: what an installer has to change.
set -u
cd "$WORK"; ls -la --block-size=M *.img; df -h . | tail -1
l=$(losetup -Prf --show cm1406-panfrost.img); m=$(mktemp -d); sleep 1
mount -o ro "${l}p4" $m && mount -o ro,noload "${l}p3" $m/boot
grep -E ':(1000|1001):' $m/etc/passwd; grep -E 'linux' $m/etc/group | cut -d: -f1 | paste -s
cat $m/etc/fstab $m/etc/hostname $m/etc/hosts; ls -la $m/swap $m/boot | head -40; cat $m/boot/cmdline-custom
cat $m/etc/systemd/system/regenerate-ssh-host-keys.service; ls $m/etc/systemd/system/*.wants | head -70
grep -rl linux $m/etc/sudoers* $m/etc/lightdm $m/etc/sddm* 2>/dev/null; du -shx $m $m/boot
ls $m/usr/sbin/{cgpt,sgdisk,mkfs.btrfs,mkfs.ext4,partprobe,sfdisk} $m/usr/bin/{cgpt,rsync,vtbuild,futility,btrfs} 2>&1
ls -la $m/home; which qemu-aarch64-static; ls /proc/sys/fs/binfmt_misc | grep aarch
umount -R $m; losetup -d $l; rmdir $m
