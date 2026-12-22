# Architecture

## Boot

The ChromeOS firmware (depthcharge) reads a signed kernel from a raw partition. There is no GRUB and no `/boot` lookup:
**changing a file in `/boot` changes nothing until the slot is rewritten.**

| Partition | Content |
|---|---|
| 1 KernelA | normal Permux kernel, priority 10 |
| 2 KernelB | ChromeOS 6.6 as a fallback (priority 5), or a kernel on trial (priority 15, 1 try) |
| 3 | `/boot`, ext4: sources of the slots |
| 4 | `/`, btrfs, zstd |

- A slot holds kernel (lzma) + 8 device trees + initramfs + command line, signed with the public developer keys. `vtbuild` makes it.
- The firmware picks the tree by board name and SKU, so all CM1406 keyboard variants are in the same kernel.
- Command line of a kernel: `root=...`, then `/boot/cmdline-<version>`, then `/boot/cmdline-custom`. The logo options are in the first file, so the
  spare 6.6 kernel keeps its text messages.
- Limits: 128 MB per slot, about 33 MB for the uncompressed kernel Image.
- A kernel that hangs with `successful=1` is **not** skipped. Only the trial below is safe.

## Trial of a new kernel

1. `linux-image-permux` is updated: its script calls `permux kernel update`, which writes slot B with `tries=1 successful=0 priority=15`.
2. The firmware uses the try up, whatever happens. If the kernel hangs, the next start uses slot A again.
3. `permux-kernel-check.service` waits for one minute of an open session on the screen, then writes slot A, puts 6.6 back in slot B and
   removes the older Permux kernels.
4. Turned off before that minute? The kernel gets another try, three at most. **The old one shows up in between: this is expected.**

Only the slot matters for the boot animation too: it is in the initramfs. `permux kernel keep` rewrites the slot of the running kernel.

## Hardware

| Part | Driver | Note |
|---|---|---|
| CPU | 2 Cortex-A78 + 6 Cortex-A55 | schedutil, energy-aware scheduling off: `docs/power.md` |
| GPU Mali-G57 | panfrost (kernel and OpenGL) | OpenGL 3.3, 4.3 on request, ES 3.1, with our build of Mesa: `mesa/opengl/README.md`. Vulkan 1.3 with our build of PanVK, experimental: `mesa/README.md` |
| Screen | mediatek-drm, eDP, 1920x1200 | cursor on its own overlay (L3) |
| HDMI, USB-C display | ite-it61620, mtk-dp | built in: without them the internal screen stays black |
| Wi-Fi, Bluetooth | mt7925e, btusb | Bluetooth needs GPIO 145 |
| Sound | mt8189-nau8825 (RT5650) | loaded by `cm1406-audio.service`, crashes 6.6 |
| Video | mtk-vcodec-dec + SCP firmware | H.264, VP9. HEVC can crash the SCP. The firmware is the one of linux-firmware, in `permux-vaapi` |
| Touchpad | i2c-hid, 04F3:31C6 | needs our libinput quirk |
| Keyboard | cros_ec | top row sends ChromeOS keys, `keyd` gives F1-F12 |

## Updates

| Piece | Role |
|---|---|
| `permux-update-check.service` | root: `apt-get update`, then the list of what is new |
| `update-watch` | in the session: starts it at login and every 2 hours, shows the notification |
| `updater` | the window. Starts `permux-update.service` and reads its progress |
| `60-permux-update.rules` | polkit: whoever is in front of the screen may start these two services, and nothing else |

`permux update` does the same in a terminal. The services live on the root side because an update must finish even if the session closes.

## Power

| Piece | Role |
|---|---|
| `permux-power.service` | applies the power profile chosen in the desktop to this processor |
| `permux-battery-limit.service` | charge limit of the battery, off by default |
| `permux-keyboard-light.service` | light of the keyboard off after 30 seconds without a key or a touch, on again at the next one |

`docs/power.md` has the measurements behind them. The remaining time shown by the desktop needs `power_now`, from our patch 0005 of the kernel.

## One desktop

The image has KDE and XFCE. The installer copies both, then runs `permux desktop only kde` or `xfce` in the new system. It removes the
package of the other one with everything that only this one asks for. `permux desktop add` brings a desktop back.
KDE uses SDDM on KWin, so there is no Xorg at all (`permux-kde` says `Provides: xserver`, because sddm asks for one). XFCE alone uses LightDM on Xorg.
With both desktops SDDM runs on Xorg.

XFCE has no system-wide default for the lid and the power button that also looks at whether suspend is allowed: `first-login` sets them at the first
session of each user, once. Later choices of the user stay.

## Suspend

Masked in the live session and on USB disks, which may not be back in time after a resume. The installer allows it on the internal storage only.
The processor stays idle with everything else off (`s2idle`): it is back in less than a second, Wi-Fi in 3 to 5.

`/usr/lib/systemd/system-sleep/permux-wake` runs before each suspend: only the lid, the keyboard and the power button may end it. Without it the
touchpad and the charger do too, and a Chromebook in a bag would stay on. KDE also suspends again when the lid is still closed 10 seconds after a resume.
Left alone, KDE suspends after 10 minutes on battery and 15 plugged in: its own defaults, once logind says that suspend is possible.

## Turning off

Linux asks the firmware, which cuts the power. The embedded controller sees it, and 10 seconds later also cuts the supply of the power chip. After that only
the power button and the lid turn the Chromebook on. Until then the alarm of the clock does too, and the power chip remembers an alarm that has fired:
patch 0008 of the kernel clears it, otherwise every "turn off" after a single `rtcwake` becomes a restart.
Holding the button for 8 seconds always turns it off: the controller does that alone.

## Source tree

| Path | Content |
|---|---|
| `kernel/patches`, `kernel/dts`, `kernel/config` | our patches, device trees, config |
| `overlay/` | files installed on the system, same paths |
| `installer/` | `permux-install` (engine, root), `permux-installer-gui` (PyQt6), their tests |
| `packaging/` | lists of the desktops, public key, SCP firmware, `server/` (web server and signature) |
| `mesa/` | patches of the OpenGL and Vulkan drivers, and their tests |
| `scripts/` | builds and checks; `scripts/remote/` = what runs on the device |
| `branding/generate-logo.py` | draws the logo and the boot animation; change the shapes there, never the images |
| `tools/` | entry point, `upload_finish.sh` |
| `repo/` | generated APT repository |
| `release/` | what to publish: image, kernel |
| `refs/` | other people's work, read only |
| `$WORK` (`~/cm1406` in WSL) | kernel source, builds, images |

## Kernel

`linux-next` 20261008 + two posted MediaTek series + the "quigon" patches from the Omarchy port (`refs/lenovo-slim3-chromebook-omarchy`)
+ `kernel/patches`. Config: quigon's, then the additions in `build-mainline.sh`, then `kernel/config/debian.config` (what people expect from Debian) and
`permux.config` (what this Chromebook needs). Each patch and its reason: `docs/kernel-and-drivers.md`.