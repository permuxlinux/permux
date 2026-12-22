#!/usr/bin/python3
"""Types on a virtual keyboard, to test the login screen without anybody in front of it. Run as root on the Chromebook:

  type-keys.py TEXT [enter]      the layout must be the French one
"""
import fcntl
import os
import struct
import sys
import time

SET_EV, SET_KEY, SETUP, CREATE, DESTROY = 0x40045564, 0x40045565, 0x405C5503, 0x5501, 0x5502
ROWS = {2: "&1", 3: "é2", 4: '"3', 5: "'4", 6: "(5", 7: "-6", 8: "è7", 9: "_8", 10: "ç9", 11: "à0", 12: ")°", 13: "=+",
        16: "aA", 17: "zZ", 18: "eE", 19: "rR", 20: "tT", 21: "yY", 22: "uU", 23: "iI", 24: "oO", 25: "pP",
        30: "qQ", 31: "sS", 32: "dD", 33: "fF", 34: "gG", 35: "hH", 36: "jJ", 37: "kK", 38: "lL", 39: "mM", 40: "ù%",
        44: "wW", 45: "xX", 46: "cC", 47: "vV", 48: "bB", 49: "nN", 50: ",?", 51: ";.", 52: ":/", 53: "!§", 57: "  "}
KEYS = {c: (code, shift) for code, pair in ROWS.items() for shift, c in reversed(list(enumerate(pair)))}
SHIFT, ENTER = 42, 28

fd = os.open("/dev/uinput", os.O_WRONLY)
fcntl.ioctl(fd, SET_EV, 1)
for key in range(1, 120):
    fcntl.ioctl(fd, SET_KEY, key)
fcntl.ioctl(fd, SETUP, struct.pack("<4H80sI", 3, 0x1, 0x1, 1, b"permux test keyboard", 0))
fcntl.ioctl(fd, CREATE)
time.sleep(3)       # the desktop has to find it


def event(kind, code, value):
    os.write(fd, struct.pack("<qqHHi", 0, 0, kind, code, value))


def tap(code, shift=False):
    for key, value in ([(SHIFT, 1)] if shift else []) + [(code, 1), (code, 0)] + ([(SHIFT, 0)] if shift else []):
        event(1, key, value)
        event(0, 0, 0)
        time.sleep(0.03)


for char in sys.argv[1]:
    tap(*KEYS[char])
if sys.argv[2:] == ["enter"]:
    tap(ENTER)
time.sleep(1)
fcntl.ioctl(fd, DESTROY)