# Read-only firmware and storage facts. Writes nothing.
export LC_ALL=C
which crossystem futility gsctool flashrom vbutil_kernel cgpt rsync mkfs.btrfs python3 calamares
for v in hwid ro_fwid fwid wpsw_cur wpsw_boot devsw_boot mainfw_type dev_boot_usb dev_default_boot dev_boot_signed_only dev_enable_udc fw_vboot2 recoverysw_boot gbb_flags; do echo "$v=$(crossystem $v 2>&1 | head -1)"; done
ls /proc/device-tree/firmware /proc/device-tree/firmware/chromeos 2>/dev/null | paste -s; cat /proc/mtd; ls /dev/mtd* /dev/tpm* /dev/cros_ec 2>&1 | paste -s
grep -riE 'spi.*nor|SPI_MTK_NOR|TCG_TIS' /boot/config-$(uname -r) | grep =
lsblk -o NAME,SIZE,MODEL,TRAN,RO,MOUNTPOINT; cgpt show /dev/mmcblk0 2>/dev/null | grep -E '^ +[0-9]+ +[0-9]+ +[0-9]+ ' | head -14
cat /sys/block/mmcblk0/device/{name,life_time,pre_eol_info}; python3 --version; python3 -c 'import PyQt6' 2>&1; apt-cache policy python3-pyqt6 python3-pyside6.qtwidgets | grep -E '^p|Cand'
sed -n 1,20p /etc/fstab; cat /etc/velvettools/config; ls /etc/systemd/system/regenerate* /usr/lib/systemd/system/regenerate* 2>&1; du -shx / 2>/dev/null
