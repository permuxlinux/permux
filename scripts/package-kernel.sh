#!/bin/bash
# Makes the kernel packages from a finished build. Sourced by build-packages.sh, which provides pkg, script, st, out and WORK.
# No root needed. Needs the arm64 Debian of build-vaapi.sh for the headers.
kver=$(cat "$out/include/config/kernel.release"); krev=$(sed -n 's/.*-permux\([0-9]*\)+*$/\1/p' <<< "$kver")
[ "$krev" = "$(bash "$here/scripts/kernel-inputs.sh" number)" ] && [ "$(cat "$out/permux-inputs" 2>/dev/null)" = "$kinputs" ] \
  || { echo "The kernel in $out ($kver) is not built from the current sources: run tools/permux kernel."; exit 1; }
p=linux-image-$kver; p=${p,,}; p=${p//_/-}; d=$st/$p
base=$(sed -E 's/^([0-9.]+)(-rc[0-9]+)?.*/\1\2/; s/-rc/~rc/' <<< "$kver"); snap=$(grep -oE 'next-[0-9]{8}' <<< "$kver" | tr -d 'next-' || true)
kpv=$base${snap:++next$snap}-$krev
mkdir -p "$d/usr" "$d/boot/dtb-$kver"
make -s -C "$WORK/linux-next" ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- O="$out" INSTALL_MOD_PATH="$d/usr" INSTALL_MOD_STRIP=1 modules_install
rm -f "$d/usr/lib/modules/$kver"/{build,source}
install -m 644 "$out/arch/arm64/boot/Image" "$d/boot/Image-$kver"
install -m 644 "$out/.config" "$d/boot/config-$kver"; install -m 644 "$out/System.map" "$d/boot/System.map-$kver"
bash "$here/scripts/make-tarkin-dtbs.sh" full "$d/boot/dtb-$kver" > /dev/null
printf 'quiet splash loglevel=3 vt.global_cursor_default=0 cpuidle.governor=teo' > "$d/boot/cmdline-$kver"
chmod -R u=rwX,go=rX "$d"
{ echo "k=$kver"; cat <<'EOF'
[ "$1" = configure ] || exit 0
depmod "$k"
rm -f "/boot/vmlinux.kpart-initrd-$k"
mkdir -p /boot; touch /boot/norebuild
if [ -e "/boot/initrd.img-$k" ]; then update-initramfs -u -k "$k"; else update-initramfs -c -k "$k"; fi
rm -f /boot/norebuild "/boot/hash-$k"
# On a running Permux: one start from slot B, slot A keeps the current kernel. It becomes the normal one by itself once the
# desktop has been in use (permux-kernel-check.service). Never fatal: the current kernel goes on working
if [ -d /run/systemd/system ] && [ "$(uname -r)" != "$k" ] && [ -z "$PERMUX_NO_TRIAL" ]; then
  permux kernel update "$k" || echo "Kernel $k is installed but not used. To try it: sudo permux kernel try $k"
fi
EOF
} | script "$p" postinst
{ echo "k=$kver"; cat <<'EOF'
case "$1" in remove|purge) rm -f "/boot/initrd.img-$k" "/boot/vmlinux.kpart-initrd-$k" "/boot/vmlinux.kpart-initrd-$k.old" "/boot/hash-$k" ;; esac
EOF
} | script "$p" postrm
{ echo "k=$kver"; cat <<'EOF'
if [ "$1" = remove ] && [ "$(uname -r)" = "$k" ]; then echo "Kernel $k is running: it cannot be removed." >&2; exit 1; fi
EOF
} | script "$p" prerm
pkg "$p" arm64 "Linux $kver for MT8189 Chromebooks (ASUS CM14)" "Depends: initramfs-tools, kmod, btrfs-progs, permux-boot (>= 0.2)" "$kpv" "$kinputs"
pkg linux-image-permux all "Latest Permux kernel" "Depends: $p (= $kpv), permux-boot (>= 0.2)" "$kpv" "$kinputs"

# --- headers, to build other modules on the Chromebook (DKMS)
i=$p; p=${p/linux-image/linux-headers}; h=$st/$p/usr/src/linux-headers-$kver; mkdir -p "$h" "$st/$p/usr/lib/modules/$kver"
# CC=HOSTCC: only the copy. The rebuild of the tools for arm64 fails in this tree, and would need the libc of this PC.
make -s -C "$WORK/linux-next" ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- O="$out" run-command \
  KBUILD_RUN_COMMAND="+CC=none HOSTCC=none \$(srctree)/scripts/package/install-extmod-build $h"
for t in basic/fixdep mod/modpost asn1_compiler; do
  case $t in mod/modpost) c="modpost file2alias sumversion symsearch" ;; *) c=${t##*/} ;; esac
  # shellcheck disable=SC2046
  (cd "$h/scripts"; rm -f "$t"; aarch64-linux-gnu-gcc -O2 -w -static -s -Iinclude -I../include/uapi -I../include -I"$WORK/linux-next/include" \
    -o "$t" $(printf "$(dirname "$t")/%s.c " $c) 2>&1 | grep -E 'error' || true; [ -x "$t" ])
done
find "$h" -type f -perm -u+x -exec file {} + | sed -n 's/: *ELF.*x86-64.*//p' | xargs -r rm
# The configuration records what the compiler can do, and ours is newer than the one of Debian 13 on the Chromebook:
# ask that one again, in the arm64 Debian made by build-vaapi.sh
hc=$WORK/headers-config
if ! cmp -s "$out/.config" "$hc/kernel.config"; then
  [ -f "$WORK/arm64-chroot/.ready" ] || { echo "run scripts/build-vaapi.sh first (it makes the arm64 Debian)"; exit 1; }
  rm -rf "$hc"; mkdir -p "$hc/cc"; cp "$out/.config" "$hc/.config"
  cat > "$hc/cc/run" <<EOF
#!/bin/bash
exec unshare --map-root-user --mount bash -c 'for d in /tmp /dev /$(cut -d/ -f2 <<< "$WORK"); do mount --rbind \$d "\$0\$d"; done
  exec chroot "\$0" /usr/bin/env -C "\$PWD" "\$@"' "$WORK/arm64-chroot" "/usr/bin/\${0##*/}" "\$@"
EOF
  chmod 755 "$hc/cc/run"
  for t in gcc ld as nm ar objcopy objdump strip readelf; do ln -s run "$hc/cc/aarch64-linux-gnu-$t"; done
  make -s -C "$WORK/linux-next" ARCH=arm64 CROSS_COMPILE="$hc/cc/aarch64-linux-gnu-" O="$hc" olddefconfig syncconfig
  odd=$(diff "$out/.config" "$hc/.config" | sed -nE 's/^[<>] (# )?(CONFIG_[A-Z0-9_]+).*/\2/p' | sort -u | grep -vE '^CONFIG_((CC|GCC|AS|LD)_|ARM64_LSUI$)' || true)
  [ -z "$odd" ] || { echo "the compiler of Debian changes more than itself:"; echo "$odd"; exit 1; }
  cp "$out/.config" "$hc/kernel.config"
fi
for t in .config include/config/auto.conf include/generated/autoconf.h; do cp "$hc/$t" "$h/$t"; done
ln -s "/usr/src/linux-headers-$kver" "$st/$p/usr/lib/modules/$kver/build"
chmod -R u=rwX,go=rX "$st/$p/usr"
{ echo "k=$kver"; cat <<'EOF'
[ "$1" = configure ] || exit 0
# DKMS rebuilds its modules from there
[ ! -d /etc/kernel/header_postinst.d ] || run-parts --arg="$k" /etc/kernel/header_postinst.d || true
EOF
} | script "$p" postinst
pkg "$p" arm64 "Headers to build modules for Linux $kver" "Depends: gcc, make, libc6-dev
Provides: linux-headers, linux-headers-generic
Enhances: $i" "$kpv" "$kinputs"
pkg linux-headers-permux all "Headers of the latest Permux kernel" "Depends: $p (= $kpv)" "$kpv" "$kinputs"
