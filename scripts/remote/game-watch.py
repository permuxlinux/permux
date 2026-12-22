#!/usr/bin/python3
"""What holds a game back: the processor, one thread of it, or the GPU? Waits for the program, then writes a line every 2 seconds.

usage (as root): game-watch.py [java] [seconds of play]
"""
import glob
import os
import sys
import time

NAME, PLAY = (sys.argv[1:] + ["java", "600"][len(sys.argv) - 1:])[:2]
GPU, BATTERY = "/sys/class/devfreq/13000000.gpu", glob.glob("/sys/class/power_supply/sbs-*")[0]
PROFILING = glob.glob("/sys/bus/platform/drivers/panfrost/*.gpu/profiling")
TICK = os.sysconf("SC_CLK_TCK")


def read(path):
    try:
        with open(path) as f:
            return f.read().strip()
    except OSError:
        return ""


def biggest(name):
    found = [(int(read(f"/proc/{p}/statm").split()[1]), p) for p in os.listdir("/proc")
             if p.isdigit() and read(f"/proc/{p}/comm").startswith(name) and read(f"/proc/{p}/statm")]
    return max(found)[1] if found and max(found)[0] > 10000 else None     # not the small ones that a launcher starts first


def threads(pid):
    out = {}
    for t in os.listdir(f"/proc/{pid}/task"):
        s = read(f"/proc/{pid}/task/{t}/stat")
        if s:
            f = s.rsplit(") ", 1)[1].split()
            out[t] = (s.split("(", 1)[1].rsplit(")", 1)[0], int(f[11]) + int(f[12]), f[36])
    return out


def gpu(pid):
    """Nanoseconds of the GPU used by a program, counted once for each of its clients"""
    seen = {}
    for n in glob.glob(f"/proc/{pid}/fdinfo/*"):
        text = read(n)
        if "drm-driver:\tpanfrost" in text:
            v = dict(line.split(":", 1) for line in text.splitlines() if ":" in line)
            seen[v.get("drm-client-id")] = {k[11:]: int(x.split()[0]) for k, x in v.items() if k.startswith("drm-engine-")}
    total = {}
    for engines in seen.values():
        for k, x in engines.items():
            total[k] = total.get(k, 0) + x
    return total


def interrupts():
    return sum(int(x) for line in read("/proc/interrupts").splitlines() if "panfrost" in line and "job" in line for x in line.split()[1:9])


def watch(pid):
    kwin = biggest("kwin_wayland")
    before, then, end = (threads(pid), gpu(pid), gpu(kwin), interrupts()), time.monotonic(), time.monotonic() + float(PLAY)
    while time.monotonic() < end and biggest(NAME) == pid:
        time.sleep(2)
        after, now = (threads(pid), gpu(pid), gpu(kwin), interrupts()), time.monotonic()
        dt = now - then
        busy = sorted(((100 * (c - before[0].get(t, (n, c, 0))[1]) / TICK / dt, n, cpu) for t, (n, c, cpu) in after[0].items()), reverse=True)
        share = lambda i: " ".join(f"{k} {100 * (x - before[i].get(k, x)) / 1e9 / dt:.0f}%" for k, x in after[i].items())
        speed = "/".join(str(int(read(f"/sys/devices/system/cpu/cpufreq/{p}/scaling_cur_freq") or 0) // 1000) for p in ("policy0", "policy6"))
        print(f"{time.strftime('%T')} cpu {sum(b[0] for b in busy):.0f}% at {speed} | " + ", ".join(f"{n} {p:.0f}%@{c}" for p, n, c in busy[:4]) +
              f" | gpu {int(read(GPU + '/cur_freq')) // 10**6} MHz, game {share(1)}, kwin {share(2)}, {(after[3] - before[3]) / dt:.0f} irq/s"
              f" | {int(read(BATTERY + '/power_now') or 0) / 1e6:.1f} W, {int(read('/sys/class/thermal/thermal_zone0/temp') or 0) // 1000} C", flush=True)
        before, then = after, now


def profile(on):
    for p in PROFILING:
        with open(p, "w") as f:
            f.write(on)


pid, limit = None, time.monotonic() + 3 * 3600
while not pid and time.monotonic() < limit:
    pid = biggest(NAME)
    pid or time.sleep(5)
if pid:
    profile("1")
    try:
        while pid:
            watch(pid)
            time.sleep(3)
            pid = biggest(NAME)
    finally:
        profile("0")
