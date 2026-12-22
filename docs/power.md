# Consumption

Measured on a real CM14 on 2026-12-22, kernel `-permux3`, on the battery itself, with `scripts/remote/measure-power.py`. The battery holds 78 Wh.

## What uses it

| What | Watts |
|---|---|
| **Asleep** (`-permux3`, average of the last of 10 minutes) | **0.36**, so about 9 days |
| Everything with the screen off, Steam open and idle | 0.9 |
| Screen on, at its lowest | + 1.0 |
| Screen at 25, 50, 80, 100 % | + 1.6, 2.3, 3.0, 3.6 |
| **Light of the keyboard at 20, 50, 100 %** | **+ 0.4, 1.2, 2.35** |
| Film in H.264 1080p, decoded by the hardware | + 0.35 |
| Film in AV1 1080p, decoded by the processor | + 0.65 |

The keyboard light was the big waste: KDE put it back to 100 % at each key press, 2.35 of the 6.2 W of an idle desktop. It now starts at 20 %
on battery and 40 % plugged in (`/etc/xdg/powerdevilrc`), and `permux battery` says what it uses.

`permux-keyboard-light.service` also turns it off after 30 seconds without a key or a touch, and on again within 0.05 s, as ChromeOS does. KDE only
does it when it dims the screen, so never during a film. With the light at 60 % and the screen at 80 %: from 5.1 to 3.6 W. `permux battery light` changes
the delay.

## The remaining time that KDE shows

KDE asks UPower, which wants `power_now` from the driver of the battery. `sbs-battery` did not have it, so UPower guessed the power from the changes of the
energy, which moves in steps: 0, 2.4, 4.8, 11.9 and 97 W within two minutes for a steady 5.1 W, and "5 hours" instead of 15. Patch 0005 of the kernel
gives the power. When a remaining time looks wrong, compare `permux battery` (the gauge itself) with `upower -d`.

## Processor

Energy of the same work, on 4 small cores or 2 big ones (above what an idle system uses; the work misses the first cache a lot, which the
small cores like less than most programs do):

| Small cores | mJ | Big cores | mJ |
|---|---|---|---|
| 0.65 GHz | 1.4 | 0.65 GHz | 1.0 |
| 1.0 GHz | 1.3 | 1.25 GHz | 1.1 |
| 1.6 GHz | 1.6 | 1.75 GHz | 1.3 |
| 2.0 GHz | **3.7** | 2.2 GHz | 2.1 |
| | | 2.6 GHz | 2.8 |

The energy model of the kernel comes from the firmware (`mediatek-cpufreq-hw`). It says that a small core at 2.0 GHz costs less than a big
one at 1.25 GHz. That is wrong by a factor of two or three, so energy-aware scheduling (EAS) sends the work to the wrong place:

| Load | EAS | EAS off | EAS, small cores up to 1.6 GHz | **EAS off, small cores up to 1.6 GHz** |
|---|---|---|---|---|
| Film in AV1 | 1.64 W | 1.55 | 1.54 | **1.52** |
| 8 small tasks, 60 times a second | 1.21 | 1.13 | 1.18 | **1.11** |
| 1 task that needs a big core | 1.17 | 1.17 | 1.15 | **1.15** |
| 4 medium tasks | 1.54 | 1.41 | 1.41 | **1.34** |

`permux power` uses the last column for `saver` and `balanced`. `performance` lets the small cores go to 2.0 GHz.

To do: put the measured values in the energy model of the kernel, then measure EAS again.

## Tried, not kept

- PCIe L1 substates for the Wi-Fi: 15 mW at most, within the noise, and L1.2 hangs the chip during suspend.
- Deeper idle states: ChromeOS has the same two as we do.
- USB: everything already sleeps when it is not used.

## Measuring

```
measure-power.py 25 "name|command that changes one thing" "name|command that puts it back" ...
```

- The embedded controller feeds the Chromebook from its battery even when it is plugged in (`CHARGE_CONTROL`, mode 2 on `/dev/cros_ec`).
- Turn the light of the keyboard off first, and again after each simulated activity: KDE lights it up. It hides everything else.
- Run it with `systemd-run` and stay away until the end: an SSH session is visible in the result.
- `scripts/remote/duty.c` gives loads that do the same work whatever the settings.
- Measure each setting twice, in turn. Differences below 20 mW mean nothing.
- Asleep: `scripts/remote/sleep-power.py`. The counter of the battery did not move in 10 minutes near a full charge, only its average is usable.