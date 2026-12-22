#!/bin/bash
# Builds the OpenGL driver of the permux-opengl package: Mesa with mesa/opengl/*.patch. Run as root with WORK set, after
# build-vulkan.sh, whose chroot it uses. About five minutes on this PC, with its own compiler.   JOBS=n limits the load
# Result: $WORK/opengl/lib, for /usr/lib/permux/gl/lib
set -euo pipefail
export LC_ALL=C
here=$(cd "$(dirname "$0")/.." && pwd); WORK=${WORK:?set WORK}
ver=26.3.3 sha=36d5dd6f96244ceb3ab27e93cd20da63c8c57800151d032955d4d7adc81df025
c=$WORK/vulkan-chroot out=$WORK/opengl tar=$WORK/vulkan/mesa-$ver.tar.xz
[ -f "$c/.ready" ] && [ -f "$tar" ] || { echo "Run build-vulkan.sh first."; exit 1; }
echo "$sha  $tar" | sha256sum -c --quiet
in_chroot() {
  unshare --mount bash -c 'mount -t proc proc "$0/proc"; mount --rbind /dev "$0/dev"; exec chroot "$0" /usr/bin/env -i PATH=/usr/lib/llvm-19/bin:/usr/sbin:/usr/bin HOME=/tmp LC_ALL=C.UTF-8 DEBIAN_FRONTEND=noninteractive "$@"' "$c" "$@"
}
cc=()
if [ "$(uname -m)" = x86_64 ]; then
  # The same clang, for this PC: the one of the chroot is emulated, and ten times slower
  p=/opt/x86/bin/aarch64-linux-gnu- l=/opt/x86/usr/lib/llvm-19
  if ! in_chroot ${p}clang --version > /dev/null 2>&1; then
    in_chroot dpkg --add-architecture amd64; in_chroot apt-get -q update
    # Not libclang-cpp19:amd64, which would remove the arm64 one: a copy of the library is enough
    in_chroot apt-get -q -y --no-install-recommends install libc6:amd64 libstdc++6:amd64 libllvm19:amd64 zlib1g:amd64 libzstd1:amd64 libxml2:amd64
    rm -rf "$c/opt/x86" "$c/tmp/x86"; mkdir -p "$c/opt/x86/bin"; install -d -m 777 "$c/tmp/x86"
    # shellcheck disable=SC2016
    in_chroot sh -c 'cd /tmp/x86 && apt-get -q download clang-19:amd64 lld-19:amd64 libclang-cpp19:amd64 && for d in *.deb; do dpkg -x $d /opt/x86; done'
    cp -a "$c"/opt/x86/usr/lib/x86_64-linux-gnu/libclang-cpp.so.19* "$c/usr/lib/x86_64-linux-gnu/"
    rm -rf "$c$l/lib/clang"; mkdir -p "$c$l/lib"; ln -s /usr/lib/llvm-19/lib/clang "$c$l/lib/clang"
    for n in clang clang++; do ln -sf $l/bin/clang "$c$p$n"; done
  fi
  cc=(CC=${p}clang CXX=${p}clang++ CC_LD=$l/bin/ld.lld CXX_LD=$l/bin/ld.lld)
fi
rm -rf "$c/opengl"; mkdir "$c/opengl"; tar -xJf "$tar" -C "$c/opengl" --strip-components=1
for f in "$here"/mesa/opengl/*.patch; do patch -s -d "$c/opengl" -p1 < "$f"; done
in_chroot "${cc[@]}" meson setup /opengl/b /opengl --prefix=/usr/lib/permux/gl --libdir=lib -Dbuildtype=release -Db_ndebug=true \
  -Dgallium-drivers=panfrost,llvmpipe,softpipe -Dvulkan-drivers= -Dplatforms=wayland,x11 -Dpanfrost-rust=false -Dgallium-va=disabled \
  -Dopengl=true -Dgles1=enabled -Dgles2=enabled -Dglx=dri -Degl=enabled -Dgbm=enabled -Dglvnd=enabled -Dlmsensors=disabled \
  --wrap-mode=nodownload
in_chroot nice -n 19 ninja -C /opengl/b -j "${JOBS:-$(nproc)}"
in_chroot DESTDIR=/opengl/out ninja -C /opengl/b install > /dev/null
rm -rf "$out/lib"; mkdir -p "$out"; cp -a "$c/opengl/out/usr/lib/permux/gl/lib" "$out/lib"
# Only what a program loads. The headers, the names for the linker and the drivers of the old X server stay with Debian
rm -rf "$out/lib/pkgconfig" "$out/lib/dri" "$out"/lib/lib{EGL_mesa,GLX_mesa,gbm}.so
find "$out/lib" -name '*.so*' -type f | while read -r f; do
  in_chroot llvm-strip --strip-unneeded -o /tmp/s.so "/opengl/out/usr/lib/permux/gl/lib${f#"$out/lib"}"; cat "$c/tmp/s.so" > "$f"
done
(cd "$out"; find lib ! -type d -printf '%s %P %l\n')
for f in libgallium-$ver.so libEGL_mesa.so.0 libGLX_mesa.so.0 libgbm.so.1 gbm/dri_gbm.so; do [ -s "$out/lib/$f" ] || { echo "$f is missing"; exit 1; }; done
in_chroot sh -c 'llvm-readelf -d /opengl/out/usr/lib/permux/gl/lib/*.so* /opengl/out/usr/lib/permux/gl/lib/gbm/*.so' | sed -n 's/.*(NEEDED).*\[\(.*\)\]/\1/p; s/.*(RUNPATH).*/a RUNPATH was left/p' | sort -u | paste -sd' '
echo "OPENGL DRIVER OK"
