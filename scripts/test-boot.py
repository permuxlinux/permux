#!/usr/bin/env python3
"""Starts a system that the installer has just made in a virtual arm64 machine, opens the session and takes pictures.

  test-boot.py DISK.img PASSWORD OUTPUT      as root. DISK.img is what the installer tests keep with KEEP=file

Our kernel only knows the Chromebook, so the machine uses the one of Debian: this checks the login screen, the session and the
services, not the hardware. Everything is emulated, so it takes minutes. DISK.img is modified. Needs qemu-system-arm.
"""
import glob
import json
import os
import re
import shutil
import socket
import subprocess
import sys
import tempfile
import time

# French keyboard: character -> key of a US keyboard, with Shift or not
KEYS = {**{c: (c, 0) for c in "bcdefghijklnoprstuvxy"}, "a": ("q", 0), "q": ("a", 0), "z": ("w", 0), "w": ("z", 0), "m": ("semicolon", 0),
        ":": ("dot", 0), " ": ("spc", 0), "é": ("2", 0), **{str(n): (str(n), 1) for n in range(10)}}


def run(*command, **options):
    return subprocess.run([str(c) for c in command], check=True, text=True, capture_output=True, **options).stdout


class Mounted:
    def __init__(self, disk, write):
        self.disk, self.write = disk, write

    def __enter__(self):
        self.loop, self.at = run("losetup", "-Pf", "--show", self.disk).strip(), tempfile.mkdtemp()
        time.sleep(1)
        mode = "rw" if self.write else "ro"
        run("mount", "-o", mode, self.loop + "p4", self.at)
        if self.write:
            for kind in ("dev", "proc", "sys"):
                run("mount", "--bind", "/" + kind, f"{self.at}/{kind}")
        return self.at

    def __exit__(self, *_):
        run("umount", "-R", self.at)
        run("losetup", "-d", self.loop)
        os.rmdir(self.at)


def add_kernel(disk, folder):
    """The kernel of Debian, beside ours and without telling the package system"""
    with Mounted(disk, True) as root:
        def inside(*command):
            return run("chroot", root, "/usr/bin/env", "PATH=/usr/sbin:/usr/bin:/sbin:/bin", "LC_ALL=C", *command)
        resolv = f"{root}/etc/resolv.conf"
        os.rename(resolv, resolv + ".kept") if os.path.lexists(resolv) else None
        shutil.copy("/etc/resolv.conf", resolv)
        inside("apt-get", "-q", "update")
        name = re.search(r"linux-image-\S+-arm64", inside("apt-cache", "depends", "linux-image-arm64"))[0]
        inside("sh", "-c", f"cd /tmp && apt-get -q download {name} && dpkg-deb -x {name}_*.deb /tmp/k && rm {name}_*.deb")
        version = name.removeprefix("linux-image-")
        modules = glob.glob(f"{root}/tmp/k/**/modules/{version}", recursive=True)[0]
        shutil.copytree(modules, f"{root}/usr/lib/modules/{version}", symlinks=True)
        inside("depmod", version)
        inside("mkinitramfs", "-o", "/tmp/initrd", version)
        shutil.copy(f"{root}/tmp/k/boot/vmlinuz-{version}", f"{folder}/vmlinuz")
        shutil.copy(f"{root}/tmp/initrd", f"{folder}/initrd")
        shutil.rmtree(f"{root}/tmp/k")
        os.unlink(f"{root}/tmp/initrd")
        os.unlink(resolv)
        os.rename(resolv + ".kept", resolv) if os.path.lexists(resolv + ".kept") else None
        return version, re.search(r"UUID=(\S+) / ", open(f"{root}/etc/fstab").read())[1]


class Machine:
    def __init__(self, disk, folder, root):
        self.path = f"{folder}/qmp"
        self.process = subprocess.Popen(
            ["qemu-system-aarch64", "-machine", "virt", "-cpu", "max", "-accel", "tcg,thread=multi", "-smp", "8", "-m", "4G", "-display", "none",
             "-kernel", f"{folder}/vmlinuz", "-initrd", f"{folder}/initrd", "-append", f"root=UUID={root} rw quiet splash console=ttyAMA0 console=tty1",
             "-drive", f"if=none,id=d,file={disk},format=raw,cache=unsafe", "-device", "virtio-blk-pci,drive=d", "-device", "virtio-gpu-pci,xres=1280,yres=800",
             "-device", "virtio-keyboard-pci", "-device", "virtio-tablet-pci", "-serial", f"file:{folder}/serial.log", "-qmp", f"unix:{self.path},server,nowait"])
        for _ in range(50):
            if os.path.exists(self.path):
                break
            time.sleep(0.2)
        self.socket = socket.socket(socket.AF_UNIX)
        self.socket.connect(self.path)
        self.lines = self.socket.makefile()
        self.lines.readline()
        self.do("qmp_capabilities")

    def do(self, command, **arguments):
        self.socket.sendall((json.dumps({"execute": command, "arguments": arguments}) + "\n").encode())
        while True:
            answer = json.loads(self.lines.readline())
            if "return" in answer or "error" in answer:
                return answer

    def picture(self, path):
        """Saves a PNG to look at, and returns one pixel out of eleven"""
        self.do("screendump", filename=path, format="png")
        self.do("screendump", filename=path + ".ppm")
        with open(path + ".ppm", "rb") as f:
            data = f.read().split(b"\n", 3)[3]
        os.unlink(path + ".ppm")
        return [data[i:i + 3] for i in range(0, len(data) - 2, 33)]

    def press(self, *keys):
        self.do("send-key", keys=[{"type": "qcode", "data": k} for k in keys], **{"hold-time": 60})
        time.sleep(0.4)

    def wait_for_picture(self, path, seconds, last=()):
        """Neither text nor the boot animation (few colours, or mostly black), nor the last screen, and nothing moves any more"""
        start, before = time.time(), []
        while time.time() - start < seconds:
            time.sleep(15)
            now = self.picture(path)
            colours, black = len(set(now)), now.count(b"\0\0\0") / len(now)
            moved = sum(a != b for a, b in zip(now, before)) / len(now) if len(now) == len(before) else 1
            new = not last or sum(a != b for a, b in zip(now, last)) > len(now) / 3
            print(f"  {time.time() - start:4.0f} s  {colours} colours, {black:.0%} black, {moved:.1%} moved", flush=True)
            if colours > 100 and black < 0.5 and moved < 0.01 and new:
                return now
            before = now
        return None


def main():
    disk, password, out = sys.argv[1:]
    os.makedirs(out, exist_ok=True)
    folder = tempfile.mkdtemp()
    version, root = add_kernel(disk, folder)
    print(f"starting with Linux {version}", flush=True)
    machine, good, seen = Machine(disk, folder, root), True, None
    try:
        for name, seconds in (("login", 420), ("desktop", 900)):
            seen = machine.wait_for_picture(f"{out}/{name}.png", seconds, seen or ())
            print(f"{'PASS' if seen else 'FAIL'} {name}", flush=True)
            good &= bool(seen)
            if name == "login":
                for c in password:
                    key, shift = KEYS[c]
                    machine.press(*["shift"] * shift, key)
                machine.picture(f"{out}/typed.png")
                machine.press("ret")
        time.sleep(90)      # the splash screen of KDE can look like a desktop
        machine.picture(f"{out}/desktop.png")
        machine.do("system_powerdown")
        machine.process.wait(120)
    except subprocess.TimeoutExpired:
        machine.do("quit")
    finally:
        if machine.process.poll() is None:
            machine.process.kill()
        shutil.copy(f"{folder}/serial.log", f"{out}/serial.log")
        shutil.rmtree(folder)
    with Mounted(disk, False) as root:
        journal = run("journalctl", "-D", f"{root}/var/log/journal", "--no-pager", "-o", "short-monotonic")
        xfce = os.path.exists(f"{root}/usr/share/xsessions/xfce.desktop")
        first = glob.glob(f"{root}/home/*/.config/permux-first-login-xfce")
        power = "".join(open(p).read() for p in glob.glob(f"{root}/home/*/.config/xfce4/xfconf/xfce-perchannel-xml/xfce4-power-manager.xml"))
    open(f"{out}/journal.log", "w").write(journal)
    opened = re.findall(r"session opened for user (\w+)\(uid=1000\)", journal)
    print(f"{'PASS' if opened else 'FAIL'} session opened: {', '.join(sorted(set(opened))) or 'none'}")
    if xfce:        # the lid is left alone here: suspend is masked on this kind of disk
        settings = bool(first) and "power-button-action" in power and "lid-action" not in power
        print(f"{'PASS' if settings else 'FAIL'} settings of the first login")
        good &= settings
    failed = sorted(set(re.findall(r"systemd\[1\]: (\S+): Failed with result", journal)))
    print("services that failed (some only make sense on the Chromebook):", ", ".join(failed) or "none")
    sys.exit(not (good and opened))


main()