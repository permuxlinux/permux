#!/bin/bash
# Builds the experimental Vulkan driver (see mesa/README.md) in a Debian 13 arm64 chroot. Run as root with WORK set, on this PC
# (emulated, about half an hour) or on any arm64 machine, the Chromebook included.   JOBS=n limits the load
# Result: $WORK/vulkan/{libvulkan_permux_g57.so,permux_g57_icd.json}
set -euo pipefail
export LC_ALL=C
here=$(cd "$(dirname "$0")/.." && pwd); WORK=${WORK:?set WORK}
ver=26.3.3 sha=36d5dd6f96244ceb3ab27e93cd20da63c8c57800151d032955d4d7adc81df025
# Newer than the one of Debian 13, and only XML files
proto=wayland-protocols_1.50-1_all.deb
c=$WORK/vulkan-chroot out=$WORK/vulkan; mkdir -p "$out"
in_chroot() {
  unshare --mount bash -c 'mount -t proc proc "$0/proc"; mount --rbind /dev "$0/dev"; exec chroot "$0" /usr/bin/env -i PATH=/usr/lib/llvm-19/bin:/usr/sbin:/usr/bin HOME=/tmp LC_ALL=C.UTF-8 DEBIAN_FRONTEND=noninteractive "$@"' "$c" "$@"
}
if [ ! -f "$c/.ready" ]; then
  rm -rf --one-file-system "$c"
  debootstrap --arch=arm64 --variant=minbase --keyring=/usr/share/keyrings/debian-archive-keyring.gpg trixie "$c" http://deb.debian.org/debian
  cp -L /etc/resolv.conf "$c/etc/resolv.conf"
  in_chroot apt-get -q -y --no-install-recommends install build-essential meson ninja-build pkgconf bison flex file \
    python3-mako python3-yaml python3-packaging python3-setuptools spirv-tools glslang-tools wayland-protocols \
    llvm-19-dev libclang-19-dev libclang-cpp19-dev libclang-common-19-dev libclc-19 libclc-19-dev libllvmspirvlib-19-dev \
    libdrm-dev libexpat1-dev zlib1g-dev libzstd-dev libelf-dev libudev-dev libdisplay-info-dev \
    libwayland-dev libwayland-bin libwayland-egl-backend-dev libx11-dev libx11-xcb-dev libxcb-dri2-0-dev libxcb-dri3-dev \
    libxcb-glx0-dev libxcb-present-dev libxcb-randr0-dev libxcb-shm0-dev libxcb-sync-dev libxcb-xfixes0-dev libxcb-keysyms1-dev \
    libxext-dev libxrandr-dev libxshmfence-dev libxxf86vm-dev
  curl -fsSL -o "$out/$proto" "https://deb.debian.org/debian/pool/main/w/wayland-protocols/$proto"
  dpkg-deb -x "$out/$proto" "$c"
  touch "$c/.ready"
fi
[ -f "$out/mesa-$ver.tar.xz" ] || curl -fsSL -o "$out/mesa-$ver.tar.xz" "https://archive.mesa3d.org/mesa-$ver.tar.xz"
echo "$sha  $out/mesa-$ver.tar.xz" | sha256sum -c --quiet
rm -rf "$c/src"; mkdir "$c/src"; tar -xJf "$out/mesa-$ver.tar.xz" -C "$c/src" --strip-components=1
for p in "$here"/mesa/*.patch; do patch -s -d "$c/src" -p1 < "$p"; done
in_chroot meson setup /src/b /src --prefix=/usr --libdir=lib/aarch64-linux-gnu -Dbuildtype=release -Db_ndebug=true \
  -Dvulkan-drivers=panfrost -Dgallium-drivers= -Dplatforms=wayland,x11 -Dpanfrost-rust=false \
  -Dopengl=false -Dglx=disabled -Degl=disabled -Dgbm=disabled --wrap-mode=nodownload
in_chroot nice -n 19 ninja -C /src/b -j "${JOBS:-$(nproc)}"
# Its own names: the driver of Debian (mesa-vulkan-drivers) may be installed too, and does not know this GPU
so=libvulkan_permux_g57.so
in_chroot strip --strip-unneeded -o /src/$so "$(cd "$c"; find src/b -name libvulkan_panfrost.so | sed 's,^,/,')"
in_chroot objdump -p /src/$so | awk '/NEEDED/{print $2}' | paste -sd' '
install -m 644 "$c/src/$so" "$out/$so"
sed -E 's,"library_path": *"[^"]*",'"\"library_path\": \"/usr/lib/aarch64-linux-gnu/$so\"," \
  "$(find "$c/src/b" -name 'panfrost_icd*.json' ! -name '*devenv*')" > "$out/permux_g57_icd.json"
cat "$out/permux_g57_icd.json"; ls -l "$out"
echo "VULKAN DRIVER OK"