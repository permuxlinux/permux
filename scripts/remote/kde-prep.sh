# Read-only: kernel, disk layout, backlight and the size of a Plasma install.
export LC_ALL=C
uname -v; cat /proc/uptime; free -m | head -2
d=/dev/$(lsblk -no PKNAME "$(findmnt -no SOURCE /)" | head -1)
lsblk -o NAME,SIZE,FSTYPE,LABEL,TRAN,MOUNTPOINT "$d"; cgpt show "$d" 2>&1 | head -40; blockdev --getsz "$d"
which sgdisk parted sfdisk growpart gdisk partx; ls /usr/bin/vt* /usr/local/bin/vt* 2>/dev/null
echo "### backlight"; for b in /sys/class/backlight/*; do echo "$b type=$(cat $b/type) $(cat $b/brightness)/$(cat $b/max_brightness) bl_power=$(cat $b/bl_power)"; done
grep SWCursor /etc/X11/xorg.conf.d/11-modesetting.conf
journalctl -k -b --no-pager -o cat | grep -iE 'gce|cmdq|mboxes|suspend|s2idle|PM:|flip_done|vblank' | cut -c1-160 | head -20
journalctl -b --no-pager -o cat | grep -iE 'screensaver|suspend|light-locker|dpms|logind.*(sleep|lid|power key)' | cut -c1-160 | tail -12
ps -eo comm | grep -iE 'light-locker|screensaver|xfce4-power|xss' 
apt-get -q update 2>&1 | tail -1
for p in "kde-plasma-desktop" "--no-install-recommends kde-plasma-desktop plasma-workspace sddm plasma-nm plasma-pa bluedevil powerdevil kscreen konsole dolphin kate ark kde-config-sddm xdg-desktop-portal-kde plasma-systemmonitor"; do
  echo "### $p"; apt-get -s install $p 2>&1 | grep -E 'newly|^E:|REMOVED' ; apt-get --assume-no install $p 2>&1 | grep -iE 'space|download size|Need to get'; done
cat /etc/X11/default-display-manager; systemctl is-enabled lightdm
