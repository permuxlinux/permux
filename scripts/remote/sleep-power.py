#!/usr/bin/python3
"""Measures what the Chromebook uses while it sleeps, even plugged in. Run it as root on the Chromebook, in its own unit because
Wi-Fi goes away:

  systemd-run --collect --unit=permux-sleep-power -p StandardOutput=file:/var/log/permux-sleep-power.log /path/sleep-power.py [MINUTES]

The result is the average of the last minute, by the battery itself, read right after waking up. Its counter only helps on long
sleeps: it has steps of 1 mAh, and does not move at all near a full charge. Any key ends the measurement.
"""
import fcntl
import glob
import os
import signal
import struct
import subprocess
import sys
import time

CHARGE_CONTROL, NORMAL, DISCHARGE = 0x96, 0, 2


def charge(mode):
    data = struct.pack("<IBBbb", mode, 0, 0, -1, -1)
    with open("/dev/cros_ec", "r+b", buffering=0) as f:
        fcntl.ioctl(f, 0xC014EC00, bytearray(struct.pack("<5I", 2, CHARGE_CONTROL, 8, 8, 0xFF) + data), True)


def text(path):
    try:
        with open(path) as f:
            return f.read().strip()
    except OSError:
        return ""


def main():
    minutes = float(sys.argv[1]) if sys.argv[1:] else 10
    battery = next(p for p in glob.glob("/sys/class/power_supply/*") if text(f"{p}/type") == "Battery")
    masked = [u for u in ("sleep.target", "suspend.target") if text(f"/etc/systemd/system/{u}") == "" and os.path.islink(f"/etc/systemd/system/{u}")]
    subprocess.run(["systemctl", "unmask", *masked], capture_output=True) if masked else None
    slept = lambda: float(text("/sys/kernel/debug/suspend_stats").split("success:")[1].split()[0])
    signal.signal(signal.SIGTERM, lambda *_: sys.exit("stopped"))       # so that "systemctl stop" lets the battery charge again
    try:
        charge(DISCHARGE)
        time.sleep(30)
        if text(f"{battery}/status") != "Discharging":
            sys.exit("The battery is not discharging.")
        volts = int(text(f"{battery}/voltage_now")) / 1e6
        before, start, count = int(text(f"{battery}/charge_now")), time.time(), slept()
        for value in ("0", f"+{int(minutes * 60)}"):
            with open("/sys/class/rtc/rtc0/wakealarm", "w") as f:
                f.write(value)
        subprocess.run(["systemctl", "suspend"], check=True)
        limit = time.monotonic() + 20       # this clock stops during the sleep
        while slept() == count and time.monotonic() < limit:
            time.sleep(0.1)
        average = text(f"{battery}/current_avg")
        after, hours = int(text(f"{battery}/charge_now")), (time.time() - start) / 3600
        # Never back to sleep: whoever pressed a key wants to use it
        if hours * 60 < minutes - 0.2:
            print(f"woken before the end by interrupt {text('/sys/power/pm_wakeup_irq')}")
        counted = (before - after) / 1e6 * volts / hours
        print(f"asleep for {hours * 60:.1f} minutes. Counted: {(before - after) / 1000:.0f} mAh at {volts:.2f} V, {counted:.3f} W")
        used, full = abs(int(average)) / 1e6 * volts, int(text(f"{battery}/charge_full")) / 1e6 * volts
        print(f"average of the last minute: {used:.3f} W. A full battery ({full:.0f} Wh) lasts about {full / used / 24:.0f} days asleep")
    finally:
        charge(NORMAL)
        subprocess.run(["systemctl", "mask", *masked], capture_output=True) if masked else None


main()