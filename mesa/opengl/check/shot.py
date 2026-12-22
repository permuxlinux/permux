# shot.py file.png: picture of the whole desktop, inside sandbox.sh
import sys, os
from gi.repository import Gio, GLib
bus = Gio.bus_get_sync(Gio.BusType.SESSION); r, w = os.pipe(); l = Gio.UnixFDList.new(); l.append(w)
import threading
data = bytearray()
def read():
    while True:
        b = os.read(r, 1 << 20)
        if not b: break
        data.extend(b)
t = threading.Thread(target=read); t.start()
v, _ = bus.call_with_unix_fd_list_sync("org.kde.KWin", "/org/kde/KWin/ScreenShot2", "org.kde.KWin.ScreenShot2", "CaptureWorkspace", GLib.Variant("(a{sv}h)", ({}, 0)), None, 0, 20000, l, None)
os.close(w); l = None; import gc; gc.collect(); d = v.unpack()[0]; print(d)
t.join(10)
import zlib, struct
W, H, S = d["width"], d["height"], d["stride"]; rows = bytearray()
for y in range(H):
    p = data[y * S:y * S + W * 4]; o = bytearray(W * 3); o[0::3], o[1::3], o[2::3] = p[2::4], p[1::4], p[0::4]; rows += b"\0" + o
def ch(t, c): return struct.pack(">I", len(c)) + t + c + struct.pack(">I", zlib.crc32(t + c))
open(sys.argv[1], "wb").write(b"\x89PNG\r\n\x1a\n" + ch(b"IHDR", struct.pack(">IIBBBBB", W, H, 8, 2, 0, 0, 0)) + ch(b"IDAT", zlib.compress(bytes(rows), 6)) + ch(b"IEND", b""))
print("saved", len(data), "different bytes", len(set(data[::97])))