export LC_ALL=C
grep -nE 'splash|initramfs|plymouth|vtbuild|Processing trig' /var/log/permux-install.log | tail -20
ls -la --time-sync 2>/dev/null; ls -la --time-style=full-iso /boot/initrd* /boot/vmlinux.kpart-initrd* | awk '{print $5,$7,$9}'
cat /etc/plymouth/plymouthd.conf; plymouth-set-default-theme; cat /var/lib/dpkg/info/permux-splash.postinst
for k in permux tarkin; do lsinitramfs /boot/initrd.img-7*$k+ > /tmp/i; echo "$k: $(grep -cE 'plymouth' /tmp/i) plymouth files, $(grep -c themes/permux /tmp/i) theme files"; done
/usr/bin/keyd.rvaiya check x >/dev/null 2>&1; echo "keyd check exit $?"
/usr/bin/keyd.rvaiya list-keys > /tmp/k; for n in $(sed -n 's/ = .*//p' /etc/keyd/default.conf | sort -u); do grep -qx "$n" /tmp/k || echo "unknown key $n"; done; rm /tmp/i /tmp/k
