# Pitfalls already met

## Kernel and boot

- **Editing `/boot` does nothing** until the slot is rewritten.
- **The old boot animation or kernel comes back after an update**: the Chromebook was turned off before one minute of session, so the trial
  was not kept. Expected, see `docs/architecture.md`. `sudo permux kernel keep` ends it.
- **`vtbuild` exits with 0 on errors.** Check that its output file exists and that its command line has the right root.
- **`update-initramfs -k all` does nothing here, silently**: it only finds kernels named `vmlinuz-*`, ours are `Image-*`. Name the version.
- **`update-initramfs` triggers `vtbuild`** through a hook. `/boot/norebuild` prevents it.
- The mainline audio driver crashes the 6.6 kernel: it stays blacklisted and a service loads it on 7.x only.
- **quigon's config is trimmed hard.** `EXFAT`, `UHID`, then `HIDRAW` (Steam, security keys), the VPN and Docker options were missing. `debian.config` brought
  800 options back: look there first when "Linux does not support X".
- **The structures of the embedded controller are not all packed.** With 6 bytes instead of 8 for `EC_CMD_MKBP_WAKE_MASK`, the value lands elsewhere and
  nothing complains. Read back what you wrote.
- **"loaded regulatory.db is malformed or signature is missing"**: Debian signs that file with its own key, our kernel only knows the one of the kernel
  developers. Wi-Fi then stays in country 00: slower, and on 2.4 GHz more often. `permux-hardware` selects `regulatory.db-upstream`.
- **"Device or resource busy" on a disk that is no longer mounted**: a service started in between has its own copy of the mounts. It happens in WSL, where
  mounts are private (the daily `apt` of Ubuntu starts one), not on the Chromebook, where systemd shares them. Removing the mount point ends every copy.
- `journalctl -k` only reads the current boot, whatever `--since` says. For all of them: `journalctl _TRANSPORT=kernel`.
- With WPA3, two "authenticate with" in a row are normal (commit, then confirm): it is not a first try that failed.
- **"rejected association temporarily" (status 30)**: the access point still believes that we are connected, and checks before it accepts us again. It happens
  after a restart or a quick reconnection, and is not an error by itself.
- **`modprobe -r` leaves some of the modules that a driver uses.** Trying a patched `mt7925e` that way mixed new and old modules with different structures, and the
  result meant nothing. `scripts/remote/wifi-connect.py` now checks that all of them are gone.
- ftrace and kprobes are off. Use `/sys/module/drm/parameters/debug` or dynamic debug.
- **mediatek-drm waits for every display block of the device tree.** If the driver of the HDMI bridge or of the USB-C output is a module
  or fails to probe, the internal panel stays black too: they are built in (`permux.config`).
- **Regulators differ between boards with the same chip**: VPA gives 1.0 V to the HDMI bridge on tarkin and 3.0 V to the SD card on
  quigon. `scripts/compare-dt.py` compares our external display wiring with ChromeOS's. Run it after changing those nodes.
- **An empty `/etc/machine-id` is not the same as `uninitialized`**: that word makes systemd treat the boot as the first one and enable
  every service again, SSH included. Images and installed disks get an empty file.

## Display and input

- **Invisible cursor**: `mtk_iommu` only configured the first memory controller (patch 0003). Not a desktop bug.
- **Cursor not moving under Wayland**: libinput wants a pressure of 30, a finger here gives 20 (`local-overrides.quirks`). Xorg used synaptics and hid it.
- **Alt+F4**: the top row never sends F keys. `keyd` translates. Debian calls the program `keyd.rvaiya`.
- Xorg needs `10-mediatek-primary.conf`: it otherwise picks the GPU, which has no screen.
- Turning the screen off and on takes 0.3 s. If it feels slow, look at the CPU load first.
- With the session locked and the screen off, only `kscreen-doctor --dpms on` lights it again. A simulated activity does not.

## Video and GPU

- "Dummy Output" at the start: two sound servers (login screen, and a user with "linger") probed the card within 0.1 s, and one lost the UCM
  profile. The login screen has none any more (`wireplumber.service.d/permux.conf`). In the moment: `permux sound restart`.
- Brave decodes video under Wayland only. Under X11 its GPU process crashes on import.
- Chromium only auto-selects PCI GPUs for VA-API; under X11 tests need `--render-node-override=/dev/dri/renderD128`.
- Debian 13's libdrm header lacks the MediaTek tile format: `build-vaapi.sh` uses the kernel's.
- **The SCP firmware of ChromeOS may not be redistributed.** Ours comes from linux-firmware (`packaging/firmware`), in `/usr/lib/firmware/updates`:
  the kernel looks there first, and the `firmware-mediatek` of a later Debian does not collide with it.
- Blender 4.3 needs geometry shaders, which this GPU does not have: the processor draws it. 4.5 and later draw with the GPU (`permux-opengl`),
  except EEVEE, which crashes: compute groups of 1024 and several viewports.
- **A long diagonal line costs as much as a full-screen rectangle**: the tiler of Mali puts it in every tile of its bounding box. The floor
  grid of Blender (about 1100 lines) takes 100 of the 137 ms of an image, even with a shader that draws nothing. The launcher hides it.
- **A picture that looks right may be wrong**: with the new driver, 58 blocks of 16x16 pixels of the cube of Blender were too dark, and nobody
  would have complained. Compare with the picture of the processor (`BLENDER_CPU=1`), block by block. Cause: the checksums of tiles.
- A package with somebody's program needs its licence and the address of its sources. `permux-vaapi` had neither, for a driver under the GPL-3.0.
- Installing an amd64 library next to its arm64 one in the build chroot can remove packages of the other: `build-opengl.sh` copies
  `libclang-cpp.so.19` instead.
- Reading `/sys/kernel/debug/cros_ec/console_log` empties it, and `tail` on it never ends.
- One GPU page fault when the SDDM login screen closes, about one start in five, when it runs on Xorg. On KWin (KDE alone) not seen so far.
- Vulkan on this GPU has two cores to add up: occlusion queries were wrong until our second patch. `scripts/test-vulkan.sh` checks exact numbers.
- GTK 4 picks Vulkan as soon as a driver is there. `GDK_DISABLE=vulkan` in the session keeps it on OpenGL.
- **A slow game is usually short of pixels, not of a driver.** Minecraft 26.4: 17 images a second at 1920x1200 and 60 at 854x480, with the GPU at 1100 MHz
  and the memory at full speed (21 GB/s written) in both cases. Its `fullscreenResolution` does nothing under Wayland; the mod RenderScale does it.
  `mesa_glthread` brings nothing. Its Vulkan renderer refuses PanVK: no `multiDrawIndirect`, no `vertexPipelineStoresAndAtomics`.
- With VSync, a game that misses 60 images a second falls to 30, 20 or 15. Without it, KWin still shows whole images.

## Power

- **A wrong remaining time does not mean a high consumption.** Compare `permux battery` with `upower -d` first: see `docs/power.md`.
- keyd keeps the real keyboard for itself: read the keys from "keyd virtual keyboard". A test keyboard made with uinput needs all the letters, or keyd
  leaves it alone.
- A second `systemctl suspend` right after a resume is refused ("already in progress"): wait for `systemd-suspend.service` to end.
- **The light of the keyboard hides everything else** in a measurement: 2.35 W at 100 %, and KDE lights it at each simulated activity.
- **The energy model of the kernel is wrong** (it comes from the firmware): energy-aware scheduling costs more than it saves. `docs/power.md`.
- An SSH session is visible in the result. Start the measurement with `systemd-run` and come back when it is over.
- Check that the load really runs: identical numbers for every setting meant that it had failed to start.
- **What turned the Chromebook on or off is in the log of the embedded controller**, which survives a power cut: `/sys/kernel/debug/cros_ec/console_log`. The
  first read after a start still shows the end of the previous one: button, lid, charger, "power state". Read it before guessing.
- **It starts again 0.3 s after it was turned off**: the alarm of the clock. One `rtcwake` was enough, the power chip remembers it until somebody clears it
  (kernel patch 0008, check it with `scripts/remote/alarm-check.sh`). The power chip says why it started in its register 0x0c: 1 the button or the lid, 2 the
  alarm. The log above also showed a held button, and that was not the cause: the user was forcing it off because the normal way did not work. Ask first.

## Android (Waydroid)

- `binder` only exists in Rust here (`CONFIG_ANDROID_BINDER_IPC_RUST`). Waydroid does not see the difference: it makes its devices in binderfs.
- **A container cannot load modules.** Android wants the old iptables, Debian only loads nftables: without `ip6_tables`, `netd` fills its log with "unable to
  initialize table 'filter'". `waydroid-container.service.d/permux.conf` (`permux-hardware`) loads both.
- In an emulated machine without a GPU, Android draws its boot animation with the processor and its watchdog then restarts everything, forever.
  `debug.sf.nobootanimation=1`, a small screen (`persist.waydroid.width`, `.height`) and `ro.hw_timeout_multiplier=30` in `/var/lib/waydroid/waydroid_base.prop`:
  ready in 16 minutes. `waydroid status` says FROZEN when nobody looks at it: `lxc-attach` then waits forever.

## Building on Windows

- **CRLF breaks everything**: write scripts with LF. `tools/permux check` finds the others.
- PowerShell 5 reads UTF-8 without BOM as ANSI: garbled accents in its output do not mean a broken file.
- `$` and quotes get lost between PowerShell, WSL and bash. Put anything longer than one line in a script file.
- The project path has a space. `merge_config.sh` cannot take one.
- Reading a whole image back from `/mnt/d` can fail with "Cannot allocate memory". Use `Get-FileHash` from Windows.
- Files made as root in `$WORK` block the next normal build.
- **WSL freezes when a build takes every core**, an emulated one above all, and then `vmcompute` stays in "StartPending". Killing its
  processes as administrator is not enough: Windows has to be restarted. Use `taskset -c 0-7 nice -n 19`.
- When WSL is frozen, `bash` hangs in PowerShell too: it is the one of WSL.
- WSL stops as soon as no `wsl.exe` is open, even with a service still running inside.
- **A virtual power button (uinput) turns WSL off**, with everything that runs in it: its logind takes it for a real one. Use another key for such a test.

## Building in a container

- `lsblk` shows no partition label without `/run/udev` of the host.
- `dmsetup create` waits forever for udev without `--ipc=host`.

## Packages and repository

- **Two different packages with the same version**: apt never replaces one with the other. An image made from a test repository (`REPO_DIR`) is for
  tests only; build the final one from the published `repo/`.
- `sqv --output` refuses a file that exists, `/dev/null` and a second run included.

## Tests that lie

- A measurement that puts the Chromebook back to sleep when it wakes up looks exactly like a broken suspend to its user. A key press ends the test, always.
- Some routers never answer `ping`: every resume looked 30 seconds long.
- **A tuning in `ExecStart=` can stop the whole desktop.** `uclampset` fails on a kernel without it, and KDE did not start. No test on the Chromebook could show
  that; `test-boot`, which uses another kernel, did.
- With `pipefail`, `command | grep -q x` fails when grep stops early and the command gets SIGPIPE. Write to a file first.
- qemu-user ignores setuid programs such as `sudo` unless binfmt has the `C` flag. `test-gui.sh` registers its own.
- plymouthd hangs under qemu-user: test it in a native system (`test-splash.sh` does).
- `cgpt create` writes no protective MBR: without `cgpt boot -p` neither the kernel nor `partprobe` sees the partitions.
- In a chroot, `lsblk` does not show that the disks of the host are mounted: a tool that looks for free disks offers them all.
  `test-gui.sh` only lets the installer see loop devices.
- A "refuses X" test also passes when the program fails for another reason. Check the reason.
- "0 events" from a touchpad may mean that nobody was touching it. Ask.