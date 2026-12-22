#!/bin/bash
# Fills release/ with what is published by hand: the installation image and the kernel. Run as root with WORK set, after make-image.sh.
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd); out=$here/release pool=$here/repo/pool/main img=${WORK:?set WORK}/cm1406-permux.img
meta=$(ls "$pool"/linux-image-permux_*.deb | sort -V | tail -1); v=$(dpkg-deb -f "$meta" Version)
rm -rf "$out/kernel"; mkdir -p "$out/kernel"
cp "$pool"/linux-*_"${v}"_*.deb "$out/kernel/"
deb=$(ls "$out"/kernel/linux-image-*-permux*_arm64.deb)
dpkg-deb --fsys-tarfile "$deb" | tar -x -C "$out/kernel" --strip-components=2 --wildcards './boot/config-*' './boot/dtb-*'
# the sources, as the GPL asks: everything that differs from the official tree, in one patch
src=$WORK/linux-next; base=$(cat "$src/localversion-next"); base=${base#-} full=$out/kernel/linux-$base-permux${v##*-}.patch
g() { runuser -u "$(stat -c %U "$src")" -- git -C "$src" "$@"; }
{ g diff "$base"; g ls-files -o --exclude-standard | while IFS= read -r f; do g diff --no-index /dev/null "$f" || true; done; } > "$full"
g apply --reverse --check --whitespace=nowarn - < "$full"
echo "##### image"
rm -f "$out"/permux-installer.img*
cp "$img" "$out/permux-installer.img"
xz -T"${JOBS:-8}" -2 -c "$img" > "$out/permux-installer.img.xz"
echo "##### checksums"
want=$(sha256sum < "$img" | cut -d' ' -f1)
[ "$(xz -dc "$out/permux-installer.img.xz" | sha256sum | cut -d' ' -f1)" = "$want" ] || { echo "the compressed image is damaged"; exit 1; }
(cd "$out"; echo "$want  permux-installer.img"; sha256sum permux-installer.img.xz; find kernel -type f | sort | xargs -d '\n' sha256sum) > "$out/SHA256SUMS"
ls -la "$out" "$out/kernel"