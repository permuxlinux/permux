#!/usr/bin/python3
"""How often the Wi-Fi connects at the first try. Turns it off and on again, then reads what the kernel said.

usage (as root): systemd-run --unit=permux-wifi python3 -u wifi-connect.py CYCLES [DIRECTORY]
The network goes down meanwhile: read the result in /var/log/permux-wifi.log.
DIRECTORY: modules (.ko) of the Wi-Fi driver to try. They are only loaded, the installed ones always come back at the end.
"""
import collections
import glob
import os
import re
import subprocess
import sys
import time

CYCLES, FOLDER = int(sys.argv[1]), sys.argv[2] if len(sys.argv) > 2 else None
DEV, LOG = "wlan0", "/var/log/permux-wifi.log"
DRIVER = os.path.basename(os.readlink(f"/sys/class/net/{DEV}/device/driver"))
FAMILY = ("mt76", "mt76-connac-lib", "mt792x-lib", DRIVER.rstrip("e") + "-common", DRIVER)


def run(*command):
    return subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True).stdout


def say(text):
    with open(LOG, "a") as f:
        f.write(f"{time.strftime('%T')} {text}\n")


def connected(seconds):
    start = time.monotonic()
    while time.monotonic() - start < seconds:
        if run("nmcli", "-g", "GENERAL.STATE", "device", "show", DEV).startswith("100"):
            return round(time.monotonic() - start, 1)
        time.sleep(0.2)
    return None


def load(folder):
    run("modprobe", "-r", DRIVER)
    # modprobe leaves some of its dependencies, and old and new ones together do not share the same structures
    for name in reversed(FAMILY):
        run("rmmod", name)
    left = [n for n in FAMILY if os.path.exists("/sys/module/" + n.replace("-", "_"))]
    if folder and left:
        say(f"cannot be replaced: {left}")
        raise SystemExit(1)
    if folder:
        run("modprobe", "mac80211")
        for name in FAMILY:
            out = run("insmod", f"{folder}/{name}.ko")
            if out:
                say(f"insmod {name}: {out.strip()}")
                raise SystemExit(1)
    else:
        run("modprobe", DRIVER)
    say(f"{'modules to try' if folder else 'installed modules'} loaded, connected after {connected(60)} s")


def cycles(label):
    begin, times = time.time(), []
    for _ in range(CYCLES):
        run("nmcli", "radio", "wifi", "off"); time.sleep(1.5)
        run("nmcli", "radio", "wifi", "on"); times.append(connected(45)); time.sleep(1)
    lines = run("journalctl", "_TRANSPORT=kernel", "--no-pager", "-o", "cat", f"--since=@{int(begin)}").splitlines()
    bands = {b.lower(): "5 GHz" if int(f) > 4900 else "2.4 GHz" for b, f in re.findall(r"BSS ([0-9a-f:]{17}).*?freq: (\d+)", run("iw", "dev", DEV, "scan", "dump"), re.S)}
    count, now = collections.Counter(), None
    for line in lines:
        m = re.search(rf"{DEV}: (?:associated|(association|authentication) with ([0-9a-f:]{{17}}) timed out|authenticate with ([0-9a-f:]{{17}}))", line)
        if not m:
            continue
        if m[3]:
            now = m[3]
        elif m[1]:
            count[bands.get(m[2], m[2]), m[1] + " timed out"] += 1
        elif now:
            count[bands.get(now, now), "connected"] += 1
    ok = sorted(t for t in times if t is not None)
    say(f"{label}: {len(ok)} of {CYCLES} connected, median {ok[len(ok) // 2] if ok else '-'} s, longest {ok[-1] if ok else '-'} s; "
        + ", ".join(f"{band} {what} x{n}" for (band, what), n in sorted(count.items())))
    odd = [x for x in lines if re.search(r"mt79|WARNING|Call trace|BUG|Oops", x)]
    say(f"{label}: other messages of the driver: {collections.Counter(odd).most_common(6) if odd else 'none'}")


open(LOG, "w").close()
say(f"{os.uname().release}, {DRIVER}")
try:
    if FOLDER:
        assert all(glob.glob(f"{FOLDER}/{n}.ko") for n in FAMILY), f"modules missing in {FOLDER}"
        load(FOLDER)
        cycles("modules to try")
        load(None)
    cycles("installed modules")
finally:
    run("nmcli", "radio", "wifi", "on")
    if FOLDER and (sys.exc_info()[0] or connected(30) is None):
        load(None)
    say("end")