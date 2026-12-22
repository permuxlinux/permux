#!/usr/bin/python3
"""Plays Minecraft alone on the Chromebook, to measure it: on a copy of the instance and of its world, so nothing of the user changes.

usage (as root, session open): minecraft-test.py USER INSTANCE WORLD [prepare|play|clean] [KEY=VALUE for options.txt ...] [ENV:NAME=VALUE ...] [ONLY:label]
ONLY: one scene, once the Java compiler has calmed down, instead of the three sizes of the window. Full screen when its name starts with "full".
The pictures that the game takes, with its F3 screen, end in /var/tmp/mc-test.
"""
import fcntl
import glob
import os
import re
import shutil
import struct
import subprocess
import sys
import time

USER, NAME, WORLD, WHAT = sys.argv[1:5]
CHANGES = [a for a in sys.argv[5:] if not a.startswith(("ENV:", "ONLY:"))]
ONLY = [a[5:] for a in sys.argv[5:] if a.startswith("ONLY:")]
ENV = [a[4:] for a in sys.argv[5:] if a.startswith("ENV:")]
APP = "org.prismlauncher.PrismLauncher"
ROOT = f"/home/{USER}/.var/app/{APP}/data/PrismLauncher/instances"
COPY, OUT = f"{ROOT}/permux-test", "/var/tmp/mc-test"
W, SPACE, F2, F3, F11, META, PAGEUP = 17, 57, 60, 61, 87, 125, 104


class Device:
    """A keyboard or a mouse made for the test"""
    def __init__(self, name, keys, mouse=False):
        self.fd = os.open("/dev/uinput", os.O_WRONLY)
        fcntl.ioctl(self.fd, 0x40045564, 1)
        for k in keys:
            fcntl.ioctl(self.fd, 0x40045565, k)
        if mouse:
            fcntl.ioctl(self.fd, 0x40045564, 2)
            for axis in (0, 1, 8):
                fcntl.ioctl(self.fd, 0x40045566, axis)
        fcntl.ioctl(self.fd, 0x405C5503, struct.pack("<4H80sI", 3, 1, 1 + mouse, 1, name.encode(), 0))
        fcntl.ioctl(self.fd, 0x5501)

    def send(self, *events):
        for kind, code, value in events + ((0, 0, 0),):
            os.write(self.fd, struct.pack("<qqHHi", 0, 0, kind, code, value))

    def tap(self, *keys):
        for k in keys:
            self.send((1, k, 1)); time.sleep(0.06)
        for k in reversed(keys):
            self.send((1, k, 0)); time.sleep(0.06)


def as_user(*cmd, wait=True):
    return subprocess.run(["systemd-run", "--user", "-M", f"{USER}@", "--quiet", "--collect"] + (["--wait", "--pipe"] if wait else []) + list(cmd),
                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True).stdout


def log():
    try:
        return open(f"{COPY}/minecraft/logs/latest.log", errors="replace").read()
    except OSError:
        return ""


def wait_for(pattern, seconds):
    end = time.monotonic() + seconds
    while time.monotonic() < end:
        if re.search(pattern, log()):
            return True
        time.sleep(1)
    return False


def say(text):
    print(f"{time.strftime('%T')} {text}", flush=True)


def prepare():
    clean()
    as_user("cp", "-a", "--reflink=auto", f"{ROOT}/{NAME}", COPY)
    shutil.rmtree(f"{COPY}/minecraft/screenshots", ignore_errors=True)
    path = f"{COPY}/instance.cfg"
    cfg = re.sub(r"(?m)^name=.*", "name=permux-test", open(path).read())
    open(path, "w").write(re.sub(r"(?m)^ManagedPack=.*", "ManagedPack=false", cfg))


def options(changes):
    path = f"{COPY}/minecraft/options.txt"
    text = open(path).read()
    for change in ["pauseOnLostFocus=false", "autoJump=true"] + changes:
        k, v = change.split("=", 1)
        text = re.sub(rf"(?m)^{re.escape(k)}:.*", f"{k}:{v}", text) if re.search(rf"(?m)^{re.escape(k)}:", text) else text + f"{k}:{v}\n"
    open(path, "w").write(text)


def stop():
    """The launcher and the game, then what mods opened when it ended (Crash Assistant thinks that it crashed)"""
    subprocess.run(["pkill", "-TERM", "-u", USER, "-f", "permux-test"]); time.sleep(4)
    for p in filter(str.isdigit, os.listdir("/proc")):
        try:
            if os.readlink(f"/proc/{p}/cwd").startswith(COPY):
                os.kill(int(p), 15)
        except OSError:
            pass


def clean():
    stop()
    shutil.rmtree(COPY, ignore_errors=True)


def play():
    # the same place each time
    shutil.rmtree(f"{COPY}/minecraft/saves/{WORLD}", ignore_errors=True)
    as_user("cp", "-a", "--reflink=auto", f"{ROOT}/{NAME}/minecraft/saves/{WORLD}", f"{COPY}/minecraft/saves/")
    options(CHANGES)
    os.makedirs(OUT, exist_ok=True)
    keyboard, mouse = Device("permux test keyboard", range(1, 128)), Device("permux test mouse", (272, 273, 274), True)
    with open(f"{COPY}/minecraft/logs/latest.log", "w"):
        pass
    say("start " + " ".join(sys.argv[5:]))
    as_user("flatpak", "run", *[f"--env={e}" for e in ENV], APP, "--launch", "permux-test", "--world", WORLD, wait=False)
    if not wait_for("joined the game", 240):
        say("the world did not open"); print(log()[-1500:]); return
    say("in the world")
    time.sleep(15)
    mouse.send((2, 0, -4000), (2, 1, -4000)); time.sleep(0.2)
    for _ in range(30):         # to the middle of the screen, where the window is
        mouse.send((2, 0, 30), (2, 1, 19)); time.sleep(0.01)
    mouse.send((1, 272, 1)); time.sleep(0.05); mouse.send((1, 272, 0)); time.sleep(1)
    keyboard.tap(F3); time.sleep(6)

    def picture():
        before = set(glob.glob(f"{COPY}/minecraft/screenshots/*.png"))
        keyboard.tap(F2); time.sleep(2.5)
        for p in set(glob.glob(f"{COPY}/minecraft/screenshots/*.png")) - before:
            shutil.copy(p, f"{OUT}/{picture.label}-{len(glob.glob(f'{OUT}/{picture.label}-*'))}.png")

    def scene(label, seconds=36):
        picture.label = label
        say(f"{label}: still"); time.sleep(8); picture()
        say(f"{label}: walking"); keyboard.send((1, W, 1)); end, n = time.monotonic() + seconds, 0
        while time.monotonic() < end:
            mouse.send((2, 0, 2 if (n // 400) % 2 else -2)); time.sleep(0.016); n += 1
            if n in (700, 1500):
                picture()
        keyboard.send((1, W, 0)); time.sleep(1)

    if ONLY:
        if ONLY[0].startswith("full"):
            keyboard.tap(F11)
        time.sleep(60); scene(ONLY[0])
    else:
        scene("window")
        keyboard.tap(META, PAGEUP); time.sleep(5); scene("maximized")
        keyboard.tap(F11); time.sleep(6); scene("full")
    say("end")
    for d in (keyboard, mouse):
        fcntl.ioctl(d.fd, 0x5502)
    stop()


{"prepare": prepare, "play": play, "clean": clean}[WHAT]()
