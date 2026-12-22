#!/bin/bash
# Sourced by the image scripts. Works on image files only, never on a real disk.
spare=6.6.119-skw-150+

open_image() { # image file: mounts it on $m, ready for in_root and apt
  [ -f "$1" ] || { echo "$1 is not an image file"; exit 1; }
  loop=$(losetup -Pf --show "$1"); m=$(mktemp -d); trap close_image EXIT; sleep 1
  mount -o compress-force=zstd,noatime "${loop}p4" "$m"
  mount "${loop}p3" "$m/boot"
  mount --bind /dev "$m/dev"; mount --bind /dev/pts "$m/dev/pts"
  mount -t proc proc "$m/proc"; mount -t sysfs sys "$m/sys"; mount -t tmpfs tmpfs "$m/tmp"
  mv "$m/etc/resolv.conf" "$m/etc/resolv.conf.orig" 2>/dev/null || true
  cat /etc/resolv.conf > "$m/etc/resolv.conf"
  printf '#!/bin/sh\nexit 101\n' > "$m/usr/sbin/policy-rc.d"; chmod 755 "$m/usr/sbin/policy-rc.d"
}

close_image() {
  [ -n "${loop:-}" ] || return 0
  if mountpoint -q "$m"; then
    rm -f "$m/usr/sbin/policy-rc.d" "$m/etc/resolv.conf"
    mv "$m/etc/resolv.conf.orig" "$m/etc/resolv.conf" 2>/dev/null || true
    sync; umount -R "$m"
  fi
  losetup -d "$loop"; rmdir "$m"; loop=
}

# The base image sets the panel up with a plugin that is not installed, an error message at every login, and with the home of its own user
fix_xfce_panel() {
  sed -i '/<value type="int" value="23"\/>/d; /"plugin-23".*\/>/d; /"plugin-23"/,/^    <\/property>/d; /"base-directory"/d' \
    "$m"/etc/xdg/xfce4/{panel/default.xml,xfconf/xfce-perchannel-xml/xfce4-panel.xml}
}

# What was deleted is still in the free space of the image: megabytes for nothing, and files that may not be published
forget_deleted() { sync; fstrim -v "$m"; fstrim -v "$m/boot"; }

in_root() { chroot "$m" /usr/bin/env PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin "$@"; }
apt_in() { in_root DEBIAN_FRONTEND=noninteractive APT_LISTCHANGES_FRONTEND=none apt-get -q -y --no-install-recommends "$@"; }
