#!/bin/bash
# Runs the real Plymouth with the Permux theme on a virtual 1920x1200 screen, in a small Debian of the same architecture as
# this computer (it hangs under qemu-user). Writes a sheet of screenshots to $1. Run as root with WORK set.
set -uo pipefail
here=$(cd "$(dirname "$0")/.." && pwd); c=$WORK/splash-$(dpkg --print-architecture); o=${1:?output directory}
if [ ! -f "$c/.ready" ]; then
  rm -rf --one-file-system "$c"
  { debootstrap --variant=minbase --keyring=/usr/share/keyrings/debian-archive-keyring.gpg trixie "$c" http://deb.debian.org/debian \
    && unshare --mount --pid --fork chroot "$c" /usr/bin/env PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C DEBIAN_FRONTEND=noninteractive sh -c \
      'mount -t proc proc /proc && apt-get -y --no-install-recommends install plymouth plymouth-x11 xvfb x11-apps python3-pil'
  } > "$c.log" 2>&1 || { tail -15 "$c.log"; exit 1; }
  touch "$c/.ready"
fi
rm -rf "$c/usr/share/plymouth/themes/permux" "$c"/*.xwd "$c"/*.log
cp -r "$here/overlay/usr/share/plymouth/themes/permux" "$c/usr/share/plymouth/themes/"
cat > "$c/run.sh" <<'EOF'
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C DISPLAY=:7
mount -t proc proc /proc; mount -t tmpfs tmpfs /run; mount -t tmpfs tmpfs /tmp; mount -t tmpfs tmpfs /dev
mknod -m 666 /dev/null c 1 3; mknod -m 666 /dev/zero c 1 5; mknod -m 666 /dev/urandom c 1 9; mknod -m 666 /dev/random c 1 8; mknod -m 666 /dev/tty c 5 0
mkdir /dev/pts /dev/shm /tmp/.X11-unix /run/plymouth; mount -t devpts -o newinstance,ptmxmode=666 devpts /dev/pts; ln -s pts/ptmx /dev/ptmx
chmod 1777 /tmp /tmp/.X11-unix
plymouth-set-default-theme permux
Xvfb :7 -screen 0 1920x1200x24 -nolisten tcp > /xvfb.log 2>&1 & sleep 2
script -qfc "plymouthd --no-daemon --mode=boot --debug --debug-file=/plymouth.log --tty=\$(tty) --kernel-command-line='quiet splash plymouth.ignore-udev plymouth.ignore-serial-consoles plymouth.force-splash'" /dev/null > /plymouthd.out 2>&1 &
sleep 2; timeout 5 plymouth --ping && echo "daemon answers"
timeout 5 plymouth show-splash
for n in 0 1 2 3 4 5 6 7 8 9 10 11; do xwd -root -silent -out /$n.xwd; sleep 0.18; done
timeout 5 plymouth quit
EOF
timeout -k 5 60 unshare --mount --pid --fork --kill-child chroot "$c" bash /run.sh
grep -iE 'error|failed|could not|parse|script|renderer' "$c/plymouth.log" | cut -c1-170 | tail -20
cat > "$c/look.py" <<'EOF'
import struct
from PIL import Image
shots = []
for n in range(12):
    d = open(f"/{n}.xwd", "rb").read(); h = struct.unpack(">25I", d[:100])
    w, ht, line, at = h[4], h[5], h[12], h[0] + h[19] * 12
    shots.append(Image.frombuffer("RGB", (w, ht), d[at:at + line * ht], "raw", "BGRX", line, 1).crop((560, 300, 1360, 920)))
sheet = Image.new("RGB", (1600, 930))
for i, s in enumerate(shots): sheet.paste(s.resize((400, 310)), (i % 4 * 400, i // 4 * 310))
sheet.save("/splash.png")
name = [s.crop((220, 495, 580, 580)) for s in shots]; triangle = [s.crop((222, 38, 578, 400)) for s in shots]
light = lambda im: max(im.convert("L").getextrema())
colours = {max(range(3), key=p.__getitem__) for p in triangle[-1].getdata() if max(p) > 150}
ok = [("black background", all(s.crop((0, 0, 200, 620)).getextrema() == ((0, 0),) * 3 for s in shots)), ("name not there at the start", light(name[0]) == 0),
      ("name there at the end", light(name[-1]) == 255), ("green and blue sides", colours >= {1, 2}),
      ("the triangle moves", len({t.tobytes() for t in triangle}) >= 11)]
for text, good in ok: print("PASS" if good else "FAIL", text)
raise SystemExit(not all(g for _, g in ok))
EOF
chroot "$c" /usr/bin/python3 /look.py; r=$?
cp "$c/splash.png" "$o/splash.png"; exit $r