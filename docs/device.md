# Working on the Chromebook

SSH on `$CB` (the Chromebook's address, in `tools/config.env` or `CB=`), with `CB_USER` and `CB_PASS` (also in `tools/config.env`, never in this
repository). SSH is off on an installed system unless it was ticked in the installer. Check with `tools/permux status`.

Write a script in `scripts/remote/`, then `tools/permux device scripts/remote/name.sh`. It runs as root and stops with the connection.
For anything that must survive a disconnection use `systemd-run`.

## Kernels

```
permux kernel                      # installed kernels, which one starts
sudo permux kernel try <version>   # slot B, one start
sudo permux kernel keep            # from the new kernel, once the user says it works
sudo permux kernel fallback        # ChromeOS 6.6, one start
```

An update does the first two by itself: `linux-image-permux` puts the new kernel on trial, and `permux-kernel-check.service` keeps it
after a minute of desktop use. Only two kernels stay: that one and 6.6.

`uname -r` alone is not enough to know what runs when testing local builds: `uname -v` has the build number and date.

If the screen stays black for 2 minutes: hold the power button and start again. Slot A comes back.

## Starting

At the ChromeOS screen: **Ctrl+D** for the internal storage, **Ctrl+U** for a USB disk. Never Space or Enter: they leave developer mode.

## Acting as the desktop user

```
sudo -u <user> env XDG_RUNTIME_DIR=/run/user/1000 WAYLAND_DISPLAY=wayland-0 \
  DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus <command>
```

A window can be tried without disturbing anybody in a KWin of its own: `kwin_wayland --virtual --socket wayland-9 --exit-with-session <script>`
inside `dbus-run-session`, with its own `HOME`. `spectacle -b -n -f -o file.png` takes the picture.

## After an installation on the internal storage

`scripts/remote/check-installed.sh` checks the slots, the mounts, the services and what the live session must not leave behind.

## Etiquette

- Warn before closing the session, blanking the screen, loading the CPU or rebooting: the user is using the machine.
- **Warn before each suspend test, and say when it is over.** To the user, a Chromebook that goes back to sleep when it is woken looks broken.
- Ask what the user sees. Registers and logs do not show whether an image is really visible.
- Remove the files you leave in `/run`, `/tmp` and `/var/tmp`.

## Useful reads

| Question | Where |
|---|---|
| Summary, or a report to send | `permux info`, `permux report` |
| Display planes, cursor position | `/sys/kernel/debug/dri/*mediatek*/state` |
| Is the video decoder working | `video-codec` in `/proc/interrupts`, `scripts/remote/decode-check.sh` |
| GPU errors | `journalctl -k -b \| grep panfrost` |
| Consumption | `scripts/remote/measure-power.py`, `permux battery watch` |
| What limits a game: CPU, GPU or memory | `scripts/remote/game-watch.py <program>` while it runs, `scripts/remote/memory-speed.c` |
| Minecraft, played alone and measured | `scripts/remote/minecraft-test.py`, on a copy of the instance: `prepare`, `play`, `clean` |
| How often the Wi-Fi connects at the first try | `scripts/remote/wifi-connect.py`, also with other modules. It cuts the network for some minutes: warn before |
| Previous crash | `/var/lib/systemd/pstore` |