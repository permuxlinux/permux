#!/bin/bash
# Builds the VA-API driver for the MT8189 decoder in a Debian 13 arm64 chroot. Run as root with WORK set.
# Result: $WORK/v4l2_request_drv_video.so
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd); WORK=${WORK:?set WORK}
c=$WORK/arm64-chroot; ver=1.3
# sofus13/libva-v4l2_request, since renamed: same tag, commit and content as quigon's 3670a171..., only the top folder
# of the archive changed (repacked with the old name, it gives that checksum again).
sha=97a49864a5e410e79505285bc3d0b46ba3ee7b4dc2171eecf4c4adae471c3dae
command -v debootstrap >/dev/null || { apt-get -q update; apt-get -q -y install debootstrap; }
if [ ! -f "$c/.ready" ]; then
  rm -rf "$c"
  k=/usr/share/keyrings/debian-archive-keyring.gpg
  [ -f $k ] || apt-get -q -y install debian-archive-keyring
  debootstrap --arch=arm64 --variant=minbase --keyring=$k trixie "$c" http://deb.debian.org/debian
  chroot "$c" /usr/bin/env PATH=/usr/sbin:/usr/bin:/sbin:/bin DEBIAN_FRONTEND=noninteractive \
    apt-get -q -y --no-install-recommends install build-essential meson pkgconf patch libdrm-dev libva-dev libegl-dev libgles-dev libgbm-dev libudev-dev linux-libc-dev
  touch "$c/.ready"
fi
[ -f "$WORK/libva-src.tar.gz" ] || curl -fsSL -o "$WORK/libva-src.tar.gz" "https://github.com/AsahiLinux/asahi-va-driver/archive/refs/tags/$ver.tar.gz"
echo "$sha  $WORK/libva-src.tar.gz" | sha256sum -c --quiet
rm -rf "$c/src"; mkdir "$c/src"
tar xzf "$WORK/libva-src.tar.gz" -C "$c/src" --strip-components=1
patch -d "$c/src" -p1 < "$here/refs/lenovo-slim3-chromebook-omarchy/port/quigon/patches/libva-v4l2-request-mtk-mm21.patch"
# Debian 13's libdrm predates the MediaTek tile modifiers; without them the driver silently drops MM21, the only
# format this decoder produces.
cp "$WORK/linux-next/include/uapi/drm/drm_fourcc.h" "$c/usr/include/libdrm/drm_fourcc.h"
grep -q DRM_FORMAT_MOD_MTK_16L_32S_TILE "$c/usr/include/libdrm/drm_fourcc.h"
chroot "$c" /usr/bin/env PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C sh -c \
  'cd /src && meson setup --buildtype=release build && meson compile -C build'
install -m 644 "$c/src/build/src/v4l2_request_drv_video.so" "$WORK/v4l2_request_drv_video.so"
aarch64-linux-gnu-objdump -p "$WORK/v4l2_request_drv_video.so" | grep NEEDED
aarch64-linux-gnu-nm -D "$WORK/v4l2_request_drv_video.so" | grep -i vaDriverInit
ls -l "$WORK/v4l2_request_drv_video.so"
