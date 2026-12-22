export LC_ALL=C
ls -la /var/lib/initramfs-tools; cat /etc/initramfs-tools/update-initramfs.conf | grep -v '^#'; file $(command -v update-initramfs); dpkg -S $(command -v update-initramfs); ls /usr/sbin/update-initramfs* /usr/local/sbin
sed -n '/^set_highest\|^get_sorted\|^update()/,/^}/p' $(command -v update-initramfs); grep -n 'all' $(command -v update-initramfs)
touch /boot/norebuild; bash -x $(command -v update-initramfs) -u -k all 2>&1 | tail -25; rm -f /boot/norebuild
