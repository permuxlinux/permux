#!/usr/bin/python3
"""Measures what the Chromebook uses with several settings, even plugged in. Run as root on the Chromebook:

  measure-power.py SECONDS "name|shell command" ["name|shell command"]...

The embedded controller feeds the computer from the battery during the measurement; charging comes back at the end, when it
is stopped, and in any case after 90 minutes. Each command changes one setting; "name|" measures without changing anything.
Nothing else should run: start it with systemd-run and read the result later.
"""
import fcntl
import glob
import signal
import statistics
import struct
import subprocess
import sys
import time

CHARGE_CONTROL, NORMAL, DISCHARGE = 0x96, 0, 2


def charge(mode):
    data = struct.pack("<IBBbb", mode, 0, 0, -1, -1)
    with open("/dev/cros_ec", "r+b", buffering=0) as f:
        fcntl.ioctl(f, 0xC014EC00, bytearray(struct.pack("<5I", 2, CHARGE_CONTROL, 8, 8, 0xFF) + data), True)


def number(path):
    with open(path) as f:
        return int(f.read())


def main():
    if sys.argv[1:] == ["normal"]:
        charge(NORMAL)
        return
    seconds, phases = int(sys.argv[1]), [p.split("|", 1) for p in sys.argv[2:]]
    battery = next(p for p in glob.glob("/sys/class/power_supply/*") if open(f"{p}/type").read().strip() == "Battery")
    subprocess.run(["systemctl", "stop", "permux-charge-normal.timer"], capture_output=True)
    subprocess.run(["systemd-run", "--quiet", "--collect", "--unit=permux-charge-normal", "--on-active=90min", sys.argv[0], "normal"], check=True)
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(1))
    try:
        charge(DISCHARGE)
        time.sleep(20)
        if open(f"{battery}/status").read().strip() != "Discharging":
            sys.exit("The battery is not discharging.")
        for name, command in phases:
            if command:
                subprocess.run(command, shell=True, check=False)
            time.sleep(8)
            samples = []
            for _ in range(seconds):
                samples.append(abs(number(f"{battery}/current_now")) * number(f"{battery}/voltage_now") / 1e12)
                time.sleep(1)
            print(f"{name:34} {statistics.mean(samples):6.3f} W   median {statistics.median(samples):6.3f}   "
                  f"+/- {statistics.stdev(samples) / len(samples) ** 0.5:5.3f}   {time.strftime('%H:%M:%S')}", flush=True)
    finally:
        charge(NORMAL)
        subprocess.run(["systemctl", "stop", "permux-charge-normal.timer"], capture_output=True)


main()