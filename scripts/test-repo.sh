#!/bin/bash
# Installs everything from the repository in a throwaway Debian 13 arm64 system. Run as root with WORK set.
#   test-repo.sh          repo/, served on localhost, before it is published (so before it is signed)
#   test-repo.sh online   the published one, with its real address and its signature
set -uo pipefail
here=$(cd "$(dirname "$0")/.." && pwd); port=8931; c=$WORK/repo-test online=${1:-}
[ -f "$WORK/arm64-chroot/.ready" ] || { echo "run scripts/build-vaapi.sh first (it makes the arm64 Debian)"; exit 1; }
cleanup() { umount "$c/proc" "$c/dev" 2>/dev/null; kill "$srv" 2>/dev/null; rm -rf --one-file-system "$c"; }
rm -rf --one-file-system "$c"; cp -a "$WORK/arm64-chroot" "$c"; rm -rf "$c/src"
(cd "$here/repo" && exec python3 -m http.server $port --bind 127.0.0.1 > /dev/null 2>&1) & srv=$!
trap cleanup EXIT
mount -t proc proc "$c/proc"; mount --bind /dev "$c/dev"; cp /etc/resolv.conf "$c/etc/resolv.conf"
printf '#!/bin/sh\nexit 101\n' > "$c/usr/sbin/policy-rc.d"; chmod 755 "$c/usr/sbin/policy-rc.d"
in_c() { chroot "$c" /usr/bin/env PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C DEBIAN_FRONTEND=noninteractive "$@"; }
fails=0; ok() { if eval "$2"; then echo "PASS $1"; else echo "FAIL $1"; fails=$((fails + 1)); fi; }
archive=$(ls "$here"/repo/pool/main/permux-archive_*.deb | sort -V | tail -1)
if [ "$online" = online ]; then dpkg-deb -x "$archive" "$c"; from=permux
else dpkg-deb --fsys-tarfile "$archive" | tar -xO ./etc/apt/sources.list.d/permux.sources | sed "s,^URIs:.*,URIs: http://127.0.0.1:$port,; s,^Signed-By:.*,Trusted: yes," > "$c/etc/apt/sources.list.d/test.sources"; from=127.0.0.1; fi
in_c apt-get -q update 2>&1 | tail -4
ok "apt reads the repository" "[ \$(in_c apt-cache policy permux | grep -c $from) -gt 0 ]"
in_c apt-get -q -y --no-install-recommends install permux permux-vulkan permux-installer > "$WORK/repo-test.log" 2>&1; e=$?
ok "everything installs" "[ $e = 0 ]"; [ $e = 0 ] || tail -25 "$WORK/repo-test.log"
ok "nothing half-configured" "[ -z \"\$(in_c dpkg --audit)\" ]"
k=$(ls "$c/boot" | sed -n 's/^Image-//p')
ok "kernel, modules, trees, initramfs ($k)" "[ -s $c/boot/Image-$k ] && [ -s $c/usr/lib/modules/$k/modules.dep ] && [ \$(ls $c/boot/dtb-$k | wc -l) = 8 ] && [ -s $c/boot/initrd.img-$k ]"
ok "services enabled" "[ -L $c/etc/systemd/system/multi-user.target.wants/keyd.service ] && [ -L $c/etc/systemd/system/multi-user.target.wants/cm1406-audio.service ]"
in_c lsinitramfs "/boot/initrd.img-$k" > "$WORK/repo-test.initrd" 2>&1
ok "boot logo in the initramfs" "grep -q themes/permux/permux.script $WORK/repo-test.initrd && grep -q themes/permux/t0.png $WORK/repo-test.initrd && grep -q plymouth/script.so $WORK/repo-test.initrd"
touch -d '1 hour ago' "$c/boot/initrd.img-$k"; in_c apt-get -q -y --reinstall install permux-splash > /dev/null 2>&1
ok "installing the logo later updates the initramfs" "[ -n \"\$(find $c/boot/initrd.img-$k -mmin -10)\" ]"
ok "installer starts" "in_c /usr/lib/permux/installer/permux-install --help > /dev/null"
ok "permux source is HTTPS, and signed" "grep -q '^URIs: https://' $c/etc/apt/sources.list.d/permux.sources && grep -q '^Signed-By:' $c/etc/apt/sources.list.d/permux.sources"
in_c ldd /usr/lib/aarch64-linux-gnu/libvulkan_permux_g57.so > "$WORK/repo-test.ldd" 2>&1
ok "Vulkan driver installed, all its libraries found" "grep -q libvulkan_permux_g57 $c/usr/share/vulkan/icd.d/permux_g57_icd.json && [ \$(grep -c ' => /' $WORK/repo-test.ldd) -gt 10 ] && ! grep -q 'not found' $WORK/repo-test.ldd"
in_c sh -c 'echo /usr/lib/permux/gl/lib > /etc/ld.so.conf.d/00-permux-opengl.conf; ldconfig; ldconfig -p | grep -E "lib(EGL_mesa|GLX_mesa|gbm)\.so\.[0-9] "; for f in /usr/lib/permux/gl/lib/*.so* /usr/lib/permux/gl/lib/gbm/*.so; do ldd $f; done' > "$WORK/repo-test.gl" 2>&1
ok "OpenGL driver: found before the one of Debian, all its libraries found, on trial" "[ \$(grep -m1 libEGL_mesa $WORK/repo-test.gl | grep -c permux) = 1 ] && [ \$(grep -m1 libgbm $WORK/repo-test.gl | grep -c permux) = 1 ] && [ \$(grep -m1 libGLX_mesa $WORK/repo-test.gl | grep -c permux) = 1 ] && ! grep -q 'not found' $WORK/repo-test.gl && [ \$(cat $c/var/lib/permux/opengl-trial) = 0 ] && in_c permux opengl"
[ "$online" = online ] || rm -f "$c/etc/apt/sources.list.d/permux.sources"
ok "reinstall works" "in_c apt-get -q -y --reinstall install linux-image-permux permux-hardware > /dev/null 2>&1"
ok "removal works" "in_c apt-get -q -y purge permux 'linux-image-*' 'permux-*' > /dev/null 2>&1"
ok "removal leaves no kernel" "[ -z \"\$(ls $c/boot | grep -E 'Image|initrd|kpart')\" ]"
echo "##### $fails failure(s)"; [ $fails = 0 ]
