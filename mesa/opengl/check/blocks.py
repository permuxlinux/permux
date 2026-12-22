# blocks.py reference picture...: 16x16 blocks of the 3D view where every pixel is off by more than 2, against the reference
import sys, gi
gi.require_version("GdkPixbuf", "2.0")
from gi.repository import GdkPixbuf
def load(f): p = GdkPixbuf.Pixbuf.new_from_file(f); return p.get_pixels(), p.get_rowstride(), p.get_n_channels()
a, s, n = load(sys.argv[1])
for f in sys.argv[2:]:
    try: b, t, m = load(f)
    except Exception: print(f, "missing"); continue
    bad = worst = 0
    for y in range(130, 1040, 16):
        for x in range(60, 1560, 16):
            d = min(max(abs(a[(y + j) * s + (x + i) * n + c] - b[(y + j) * t + (x + i) * m + c]) for c in range(3)) for j in (1, 5, 9, 13) for i in (1, 5, 9, 13))
            bad += d > 2; worst = max(worst, d)
    print(f.rsplit("/", 1)[1], "wrong blocks:", bad, "worst:", worst)
