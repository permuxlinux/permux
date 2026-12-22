#!/bin/bash
# Builds the Permux packages and puts them in the APT repository, repo/ (static files, any web server can serve them).
# A package whose content did not change keeps its file and its version, so an update only downloads what is new.
# The kernel comes from BUILD_DIR, and only when the sources of the published one have changed. No root needed.
# Needs what build-vaapi.sh, build-vulkan.sh and build-opengl.sh make: $WORK/v4l2_request_drv_video.so, $WORK/arm64-chroot (for the
# kernel), $WORK/vulkan and $WORK/opengl. The signature comes later, from the web server: see tools/upload_finish.sh.
# REPO_DIR=dir   another repository, for tests
# KERNEL=no      leave the kernel packages alone
# VERSION=0.2.N  a higher number than the next one, when a test build that was never published is installed somewhere
set -euo pipefail
export LC_ALL=C
here=$(cd "$(dirname "$0")/.." && pwd)
WORK=${WORK:-$HOME/cm1406}; out=${BUILD_DIR:-$WORK/build-permux}; export WORK BUILD_DIR=$out
repo=${REPO_DIR:-$here/repo}; pool=$repo/pool/main; export REPO_DIR=$repo
url=${APT_URL:-https://apt.permux.qd.je} suite=trixie series=0.2 keep=2
who='Permux <permux@localhost>'
st=$WORK/packages; rm -rf "$st"; mkdir -p "$st/deb" "$pool"
newest() { { ls "$pool/$1"_*.deb 2>/dev/null || true; } | sort -V | tail -1; }
# Every settings package that changed gets the same new number, above all the published ones
n=$(ls "$pool" | sed -n "s/^permux.*_$series\.\([0-9]*\)_.*/\1/p" | sort -n | tail -1); ver=${VERSION:-$series.$(( ${n:-0} + 1 ))}
[ "${ver##*.}" -gt "${n:-0}" ] || { echo "$ver is not above $series.$n"; exit 1; }

pkg() { # name, arch, description, [extra control lines], [version], [fingerprint]
  local d=$st/$1 old v=${5:-$ver} content=${6:-}
  mkdir -p "$d/DEBIAN"
  (cd "$d"; [ ! -d etc ] || find etc -type f | sed 's,^,/,' | sort) > "$d/DEBIAN/conffiles"
  [ -s "$d/DEBIAN/conffiles" ] || rm "$d/DEBIAN/conffiles"
  [ -n "$content" ] || content=$( { echo "$2|$3|${4:-}"; cd "$d"; find . ! -type d -printf '%P %m %l\n' | sort; find . -type f -print0 | sort -z | xargs -0r sha256sum; } | sha256sum | cut -c1-16)
  old=$(newest "$1")
  if [ -n "$old" ] && [ "$(dpkg-deb -f "$old" Permux-Content)" = "$content" ]; then echo "   $1 $(dpkg-deb -f "$old" Version)"; return; fi
  { echo "Package: $1"; echo "Version: $v"; echo "Architecture: $2"; echo "Maintainer: $who"
    echo "Installed-Size: $(du -sk --exclude=DEBIAN "$d" | cut -f1)"; echo "Section: misc"; echo "Priority: optional"
    [ -z "${4:-}" ] || printf '%s\n' "$4"
    echo "Permux-Content: $content"; echo "Description: $3"; } > "$d/DEBIAN/control"
  dpkg-deb --root-owner-group -Zxz --build "$d" "$st/deb" 2>&1 >/dev/null | grep -vE 'Permux-Content|warnings? about the control file' >&2 || true
  [ -f "$st/deb/$1_${v}_$2.deb" ] || { echo "$1 was not built"; exit 1; }
  echo "+  $1 $v"
}
add() { # package, mode, file under overlay/, [other path]
  install -Dm "$2" "$here/overlay/$3" "$st/$1/${4:-$3}"
}
script() { # package, script name; body on stdin
  mkdir -p "$st/$1/DEBIAN"; { echo '#!/bin/sh'; echo 'set -e'; cat; } > "$st/$1/DEBIAN/$2"; chmod 755 "$st/$1/DEBIAN/$2"
}
# The services of a package: enabled at the first installation, restarted by an update. Not in a chroot
units() { # package, unit...
  local p=$1 l; shift
  for l in "$@"; do add "$p" 644 "usr/lib/systemd/system/$l"; done
  { echo "units='$*'"; cat <<'EOF'
[ "$1" = configure ] || exit 0
for u in $units; do
  deb-systemd-helper unmask "$u" > /dev/null || true
  # True at the first installation, and as long as nobody has disabled it
  if deb-systemd-helper --quiet was-enabled "$u"; then deb-systemd-helper enable "$u" > /dev/null || true; else deb-systemd-helper update-state "$u" > /dev/null || true; fi
done
if [ -d /run/systemd/system ]; then
  systemctl daemon-reload || true
  for u in $units; do deb-systemd-invoke restart "$u" > /dev/null || true; done
fi
EOF
    cat; } | script "$p" postinst
  { echo "units='$*'"; cat <<'EOF'
if [ "$1" = remove ] && [ -d /run/systemd/system ]; then for u in $units; do systemctl stop "$u" || true; done; fi
EOF
  } | script "$p" prerm
  { echo "units='$*'"; cat <<'EOF'
if [ "$1" = purge ]; then for u in $units; do deb-systemd-helper purge "$u" > /dev/null || true; done; fi
EOF
  } | script "$p" postrm
}

p=permux-archive
install -Dm 644 "$here/packaging/permux-archive-keyring.asc" "$st/$p/usr/share/keyrings/permux-archive-keyring.asc"
mkdir -p "$st/$p/etc/apt/sources.list.d"
cat > "$st/$p/etc/apt/sources.list.d/permux.sources" <<EOF
Types: deb
URIs: $url
Suites: $suite
Components: main
Architectures: arm64
Signed-By: /usr/share/keyrings/permux-archive-keyring.asc
EOF
pkg $p all "Permux APT repository and its key"

p=permux-tools
add $p 755 usr/bin/permux
add $p 644 usr/lib/permux/lib.sh
add $p 644 usr/share/bash-completion/completions/permux
for f in info update desktop sound trackpad report; do add $p 755 "usr/lib/permux/commands/$f"; done
pkg $p all "The permux command" "Depends: bash, python3, libinput-tools, iw, mesa-utils-bin, vainfo, sudo"

p=permux-boot
add $p 755 usr/lib/permux/commands/kernel
add $p 755 usr/sbin/permux-kernel
units $p permux-kernel-check.service < /dev/null
# It waits for a minute of use, and an update of this very package must not stop it while it writes a slot
sed -i 's/^  for u in \$units; do deb-systemd-invoke restart.*/  :/' "$st/$p/DEBIAN/postinst"; rm "$st/$p/DEBIAN/prerm"
pkg $p all "Tries, keeps and rescues Permux kernels" "Depends: permux-tools, cgpt, vboot-kernel-utils, initramfs-tools"

p=permux-hardware
for f in etc/libinput/local-overrides.quirks etc/udev/rules.d/70-{cm1406-dma-heap,permux-keyboard-light}.rules etc/X11/xorg.conf.d/10-mediatek-primary.conf \
  etc/xdg/powerdevilrc \
  etc/systemd/system/cm1406-audio.service etc/keyd/default.conf usr/share/alsa/ucm2/conf.d/mt8189_rt5650/{HiFi,mt8189_rt5650}.conf \
  etc/X11/Xsession.d/90permux-opengl etc/systemd/zram-generator.conf usr/lib/sysctl.d/60-permux-zram.conf \
  usr/lib/systemd/user/{plasma-kwin_wayland,wireplumber}.service.d/permux.conf usr/lib/systemd/system/waydroid-container.service.d/permux.conf; do
  add $p 644 "$f"
done
add $p 755 etc/X11/Xsession.d/90permux-opengl etc/xdg/plasma-workspace/env/permux-opengl.sh
for f in commands/battery commands/power; do add $p 755 "usr/lib/permux/$f"; done
add $p 755 usr/lib/permux/keyboard-light
add $p 755 usr/lib/systemd/system-sleep/permux-wake
units $p permux-power.service permux-battery-limit.service permux-keyboard-light.service <<'EOF'
systemctl enable cm1406-audio.service keyd.service || true
# Debian signs the frequencies that each country allows with its own key, which only its kernel knows. With that file Wi-Fi stays
# in "unknown country": slower, and sometimes without 5 GHz
db=$(update-alternatives --list regulatory.db 2> /dev/null | grep -- '-upstream$' || true)
[ -z "$db" ] || update-alternatives --set regulatory.db "$db" > /dev/null || true
if [ -d /run/systemd/system ]; then
  iw reg reload || true
  udevadm control --reload || true
  systemctl restart keyd.service || true
fi
EOF
pkg $p all "ASUS CM14 settings: sound, touchpad, F keys, display, power" "Depends: permux-tools, keyd, alsa-ucm-conf, libinput-bin, python3, systemd-zram-generator, libglib2.0-bin, iw, wireless-regdb, util-linux
Recommends: power-profiles-daemon | tlp"

p=permux-vaapi
install -Dm 644 "$WORK/v4l2_request_drv_video.so" "$st/$p/usr/local/lib/va/v4l2_request_drv_video.so"
# The program of the video processor, from linux-firmware. The kernel looks in "updates" first, and Debian never writes there
install -Dm 644 "$here/packaging/firmware/scp.img" "$st/$p/usr/lib/firmware/updates/mediatek/mt8189/scp.img"
for f in LICENCE.mediatek copyright; do install -Dm 644 "$here/packaging/firmware/$f" "$st/$p/usr/share/doc/$p/$f"; done
add $p 644 etc/X11/Xsession.d/90cm1406-vaapi
add $p 644 etc/mpv/mpv.conf
add $p 755 etc/X11/Xsession.d/90cm1406-vaapi etc/xdg/plasma-workspace/env/cm1406-vaapi.sh
pkg $p arm64 "Hardware video decoding (H.264, VP9) for the MT8189" "Depends: libva2, libva-drm2, libdrm2, libegl1, libgles2, libgbm1"

p=permux-vulkan
install -Dm 644 "$WORK/vulkan/libvulkan_permux_g57.so" "$st/$p/usr/lib/aarch64-linux-gnu/libvulkan_permux_g57.so"
install -Dm 644 "$WORK/vulkan/permux_g57_icd.json" "$st/$p/usr/share/vulkan/icd.d/permux_g57_icd.json"
for f in README.md copyright; do install -Dm 644 "$here/mesa/$f" "$st/$p/usr/share/doc/$p/$f"; done
pkg $p arm64 "Experimental Vulkan driver for the Mali-G57" "Depends: libvulkan1, libc6, libdisplay-info2, libdrm2, libexpat1, libgcc-s1, libstdc++6, libudev1, libwayland-client0, libx11-xcb1, libxcb1, libxcb-dri3-0, libxcb-keysyms1, libxcb-present0, libxcb-randr0, libxcb-shm0, libxcb-sync1, libxcb-xfixes0, libxshmfence1, libzstd1, zlib1g"

p=permux-opengl
mkdir -p "$st/$p/usr/lib/permux/gl"; cp -r --preserve=mode,links "$WORK/opengl/lib" "$st/$p/usr/lib/permux/gl/lib"; [ -s "$st/$p/usr/lib/permux/gl/lib/libEGL_mesa.so.0" ]
add $p 755 usr/lib/permux/commands/opengl
add $p 644 usr/lib/systemd/system/permux-opengl.service
mkdir -p "$st/$p/usr/lib/systemd/system/graphical.target.wants"; ln -s ../permux-opengl.service "$st/$p/usr/lib/systemd/system/graphical.target.wants/"
install -Dm 644 "$here/mesa/copyright" "$st/$p/usr/share/doc/$p/copyright"
# On trial at the next start, never at once: the desktop that runs now still has the old one, and would prove nothing
script $p postinst <<'EOF'
[ "$1" = configure ] || exit 0
mkdir -p /var/lib/permux
[ -e /var/lib/permux/opengl-off ] || echo 0 > /var/lib/permux/opengl-trial
[ ! -d /run/systemd/system ] || systemctl daemon-reload || true
EOF
script $p prerm <<'EOF'
[ "$1" != remove ] || { rm -f /etc/ld.so.conf.d/00-permux-opengl.conf /var/lib/permux/opengl-trial; ldconfig; }
EOF
script $p postrm <<'EOF'
[ "$1" != purge ] || rm -f /var/lib/permux/opengl-off
EOF
pkg $p arm64 "OpenGL driver for the Mali-G57: OpenGL 4.3, and faster" "Depends: permux-tools, libegl-mesa0, libglx-mesa0, libgbm1, libllvm19, libc6, libdrm2, libexpat1, libgcc-s1, libstdc++6, libwayland-client0, libx11-6, libx11-xcb1, libxcb1, libxcb-dri3-0, libxcb-glx0, libxcb-present0, libxcb-randr0, libxcb-shm0, libxcb-sync1, libxcb-xfixes0, libxext6, libxshmfence1, libxxf86vm1, libzstd1, zlib1g"

p=permux-desktop
add $p 644 usr/lib/permux/blender-start.py
for f in brave-browser setup-brave blender; do add $p 755 "usr/local/bin/$f"; done
for f in first-login update-watch updater; do add $p 755 "usr/lib/permux/$f"; done
for f in etc/xdg/autostart/permux-{first-login,update}.desktop usr/lib/systemd/system/permux-update{,-check}.service \
  usr/share/polkit-1/rules.d/60-permux-update.rules usr/share/applications/permux-updater.desktop \
  usr/share/icons/hicolor/{48x48,64x64,128x128,256x256}/apps/permux.png; do add $p 644 "$f"; done
script $p postinst <<'EOF'
[ "$1" = configure ] || exit 0
[ ! -e /usr/share/applications/brave-browser.desktop ] || /usr/local/bin/setup-brave
[ ! -d /run/systemd/system ] || systemctl daemon-reload || true
EOF
pkg $p all "Permux updates, launchers and defaults of the desktop" "Depends: permux-tools, python3-gi, gir1.2-gtk-3.0, polkitd, systemd
Recommends: brave-browser"

# One of these two is on an installed system: the installer removes the other, "permux desktop add" brings it back
list() { grep -v '^#' "$here/packaging/$1" | paste -sd, | sed 's/,/, /g'; }
p=permux-kde
add $p 644 etc/skel/.config/powerdevilrc
add $p 644 usr/lib/sddm/sddm.conf.d/permux.conf
# sddm asks for an X server for its login screen, which runs on KWin here
pkg $p all "KDE Plasma as set up by Permux" "Depends: permux-desktop, $(list desktop-kde)
Recommends: $(list desktop-common)
Provides: xserver"
add permux-xfce 644 usr/share/lightdm/lightdm.conf.d/60-permux.conf
pkg permux-xfce all "XFCE as set up by Permux" "Depends: permux-desktop, $(list desktop-xfce)
Recommends: $(list desktop-common)"

p=permux-splash
for f in "$here"/overlay/usr/share/plymouth/themes/permux/*; do add $p 644 "usr/share/plymouth/themes/permux/$(basename "$f")"; done
script $p postinst <<'EOF'
[ "$1" = configure ] || exit 0
plymouth-set-default-theme permux
# This option would show the kernel messages over the logo; the spare kernel keeps it
c=/boot/cmdline-custom s=6.6.119-skw-150+
if [ -f $c ] && grep -q ' loglevel=6' $c; then
  sed -i 's/ loglevel=6//' $c
  [ ! -f "/boot/Image-$s" ] || printf 'loglevel=6' > "/boot/cmdline-$s"
fi
# Not "-k all": it only knows kernels named vmlinuz-*
for i in /boot/cmdline-*; do
  k=${i#/boot/cmdline-}
  grep -qw splash "$i" 2>/dev/null && [ -e "/boot/initrd.img-$k" ] || continue
  touch /boot/norebuild
  update-initramfs -u -k "$k"
  rm -f /boot/norebuild "/boot/hash-$k" "/boot/vmlinux.kpart-initrd-$k"
  [ "$(uname -r)" != "$k" ] || echo "To see the new logo at the next start: sudo permux kernel keep"
done
EOF
script $p prerm <<'EOF'
[ "$1" != remove ] || plymouth-set-default-theme --reset || true
EOF
pkg $p all "Permux boot animation" "Depends: plymouth, initramfs-tools"

p=permux-installer
for f in permux-install permux-installer-gui; do install -Dm 755 "$here/installer/$f" "$st/$p/usr/lib/permux/installer/$f"; done
install -Dm 644 "$here/installer/permux-installer.desktop" "$st/$p/usr/share/applications/permux-installer.desktop"
pkg $p all "Graphical installer, for the installation image" \
  "Depends: permux-tools, permux-desktop, python3, python3-pyqt6, rsync, gdisk, parted, btrfs-progs, e2fsprogs, cgpt, vboot-kernel-utils, sudo"

pkg permux all "Everything Permux adds to Debian" \
  "Depends: permux-archive, permux-tools, permux-hardware, permux-vaapi, permux-opengl, permux-desktop, permux-boot, permux-splash, linux-image-permux
Recommends: permux-vulkan
Suggests: permux-kde, permux-xfce"

if [ "${KERNEL:-}" = no ]; then echo "   kernel left alone"
else
  kinputs=$(bash "$here/scripts/kernel-inputs.sh"); k=$(newest linux-image-permux)
  if [ -n "$k" ] && [ "$(dpkg-deb -f "$k" Permux-Content)" = "$kinputs" ]; then echo "   kernel $(dpkg-deb -f "$k" Version)"
  else . "$here/scripts/package-kernel.sh"; fi
fi

# --- repository. The new packages, and for each name the previous ones, to be able to go back
new=$st/repo; mkdir -p "$new/pool/main" "$new/dists/$suite/main/binary-arm64"
cp -p "$pool"/*.deb "$new/pool/main/" 2>/dev/null || true
cp "$st"/deb/*.deb "$new/pool/main/" 2>/dev/null || true
(cd "$new/pool/main"
  for p in $(ls | sed 's/_.*//' | sort -u); do ls "${p}"_*.deb | sort -V | head -n -$keep; done
  # Each kernel is a package of its own
  for p in linux-image linux-headers; do ls | grep -E "^$p-[0-9].*-permux[0-9]*\+" | sort -t_ -k2 -V | head -n -$keep || true; done) | sort -u | sed "s,^,$new/pool/main/," | xargs -r rm -v | sed 's,.*/pool/main/,-  ,; s/.$//'
b=dists/$suite/main/binary-arm64
(cd "$new" && dpkg-scanpackages --multiversion -a arm64 pool/main > "$b/Packages" 2> "$st/scan.log")
gzip -9nk "$new/$b/Packages"; xz -9k "$new/$b/Packages"
# apt then asks for an index by its checksum: a proxy cannot mix an old one with a new one
mkdir -p "$new/$b/by-hash/SHA256"; for f in "$new/$b"/Packages*; do cp "$f" "$new/$b/by-hash/SHA256/$(sha256sum < "$f" | cut -d' ' -f1)"; done
{ echo "Origin: Permux"; echo "Label: Permux"; echo "Suite: $suite"; echo "Codename: $suite"; echo "Architectures: arm64"; echo "Components: main"
  echo "Acquire-By-Hash: yes"; echo "Date: $(date -Ru)"; echo "SHA256:"
  (cd "$new/dists/$suite" && for f in main/binary-arm64/Packages*; do echo " $(sha256sum < "$f" | cut -d' ' -f1) $(stat -c %s "$f") $f"; done); } > "$new/dists/$suite/Release"
key=$(gpg --show-keys --with-colons "$here/packaging/permux-archive-keyring.asc" 2>/dev/null | awk -F: '/^fpr/{print $10; exit}')
# The user has made his own page in repo/: it stays. The one of packaging/ is only for a new repository
if [ -f "$repo/index.html" ]; then cp -p "$repo/index.html" "$new/index.html"
else sed "s,@URL@,$url,g; s,@SUITE@,$suite,g; s,@KEY@,$key,g" "$here/packaging/index.html" > "$new/index.html"; fi
if cmp -s "$new/$b/Packages" "$repo/$b/Packages" && cmp -s "$new/index.html" "$repo/index.html"; then echo "repo/ was already up to date"; exit; fi
rm -rf "$repo/dists" "$repo/pool"; cp -r "$new/." "$repo/"
echo "repository: $repo, $(grep -c ^Package: "$repo/$b/Packages") packages, $(du -sh "$repo" | cut -f1)"