# Building

Needs Linux or WSL, about 60 GB free and 16 GB of memory. Work goes to `$WORK` (default `~/cm1406`), never to `/mnt/d`: it is too slow.

```
tools/permux setup           # once, root
tools/permux fetch           # once: source and patches
tools/permux release         # kernel if it changed + packages + repo/
tools/permux test-repo       # root
tools/permux image           # root
```

**One heavy job at a time, and leave some cores free** (`JOBS=6`): with every core busy, WSL can freeze and only a restart of Windows
brings it back.

Two inputs cannot be rebuilt from the internet by these scripts alone:

- `$WORK/recovery/merged/*.dtb` comes from the ChromeOS recovery image: `scripts/extract-recovery.sh`.
- `$WORK/velvet-orig.img` is the Velvet OS image everything starts from; `scripts/build-rescue-image.sh` turns it into `cm1406-rescue.img`.

A clone of this repository also needs `refs/lenovo-slim3-chromebook-omarchy` (not tracked here): clone
`https://github.com/zoan37/lenovo-slim3-chromebook-omarchy` into `refs/lenovo-slim3-chromebook-omarchy`. For the Chromebook and the APT server,
copy `tools/config.env.example` to `tools/config.env` and fill in the private settings; that file is ignored by git.

Built once, then reused: `scripts/build-vaapi.sh` (video driver, and the arm64 Debian that `test-repo` uses) and
`scripts/build-vulkan.sh` (Vulkan driver, see `mesa/README.md`), then `scripts/build-opengl.sh` (OpenGL driver, `mesa/opengl/README.md`).
All as root.

## Versions

Nothing to type. Each package remembers a fingerprint of its content:

- a settings package that changed gets the next `0.2.N`; one that did not keeps its file, and nobody downloads it again;
- the kernel becomes `-permuxN+1` when `kernel/`, `build-mainline.sh`, `package-kernel.sh` or `make-tarkin-dtbs.sh` changed;
- `repo/` keeps the last two versions of each package.

A build that was only installed for a test has used its number. Before publishing, take it out of `repo/pool/main` and start above it:
`VERSION=0.2.N tools/permux release`.

## Image

Built in two stages, so that changing a package or the installer does not download KDE again:

| Stage | Script | Result |
|---|---|---|
| 1, slow | `build-desktop-image.sh` | `cm1406-desktop.img`: Debian, KDE, XFCE, Brave, French. Reused until `REBASE=yes` |
| 2, fast | `build-image.sh` | `cm1406-permux.img`: stage 1 + packages of `repo/` + signed kernels + live session |

Then `verify-image.sh` checks the image without changing it, and the installer is tried on fake disks: `test-install.sh` runs the engine
(XFCE), `test-gui.sh` does it like a user (KDE), inside the image, through the window and `sudo`.

The image has both desktops, the installed system only the chosen one: `permux desktop only` removes the other. It works because
nothing of a desktop is marked "manually installed" except `permux-kde` and `permux-xfce`.

To put a change in the image: `tools/permux release`, then `tools/permux image`.
Writing it to a USB disk from Windows (as administrator, only accepts our WD 120 GB test disk): `scripts/flash-wd120.ps1`.

## Kernel

- Options go in `kernel/config/permux.config`; `debian.config` beside it has what people expect from Debian (gamepads, VPN, Docker, file systems, USB
  devices, KVM). The build stops when a line does not survive `olddefconfig`, which means a missing dependency.
- A patch goes in `kernel/patches/000N-name.patch`, against `linux-next` branch `cm1406`. It is applied when not already there.
  `kernel-next/` keeps those that still wait for a test on the device: nothing builds them.
- Patches taken from quigon are listed in `kernel/patches/quigon.series`. After adding one: `scripts/patch-mainline.sh --add`.
- A newer kernel, Mesa or driver: `UPDATE_THINGS.md`.
- Another output directory: `BUILD_DIR=~/cm1406/other`. Never build in the source tree itself.
- Rust is on, for the binder driver of Waydroid: `rustc`, `rust-src`, `bindgen` and `libclang` are needed (`tools/permux setup`). Check them with
  `make ARCH=arm64 O=~/cm1406/build-permux rustavailable` in the source tree. bindgen reads the C headers with clang, which refuses some options of gcc: patch 0007.

## Packages

| Package | Content |
|---|---|
| `permux` | pulls in everything below except the installer and the desktops |
| `linux-image-permux`, `linux-headers-permux` | latest kernel, and its headers for modules |
| `permux-tools` | the `permux` command |
| `permux-boot` | `permux kernel`: try, keep, fall back; trial of each new kernel |
| `permux-hardware` | sound, touchpad, F keys, display, power |
| `permux-vaapi` | video decoding: the driver, and the SCP firmware of MediaTek |
| `permux-vulkan` | experimental Vulkan driver |
| `permux-opengl` | OpenGL driver, on trial at the next start; `permux opengl on` or `off` |
| `permux-desktop` | updates (notification and window), launchers and defaults, icon |
| `permux-kde`, `permux-xfce` | one desktop each |
| `permux-splash` | boot animation (Plymouth), drawn by `branding/generate-logo.py` |
| `permux-archive` | the APT source and its key |
| `permux-installer` | installer, for the live image |

Publishing: `docs/apt-repo.md`.

## Checks

| Change | Minimum check |
|---|---|
| any script | `tools/permux check` |
| installer | `tools/permux test-installer` |
| login screen, session of an installed system | `KEEP=~/disk.img installer/test-gui.sh`, then `tools/permux test-boot ~/disk.img motdepasse <dir>`: a virtual machine, and pictures to look at |
| package | `tools/permux test-repo` |
| kernel | one trial boot on the device |
| boot animation | `scripts/test-splash.sh <output dir>` (root): the real Plymouth on a virtual screen |
| Vulkan driver | `scripts/test-vulkan.sh` on the Chromebook: exact results, no GPU error |
| OpenGL driver | `mesa/test-opengl.c` on the Chromebook, then a whole desktop, before it is published |
| video driver, SCP firmware | `scripts/remote/decode-check.sh`: the same pictures as the CPU |
| kernel headers | `scripts/remote/headers-check.sh`: builds and loads a module |
| consumption | `scripts/remote/measure-power.py` on the Chromebook, even plugged in |
| suspend | `scripts/remote/sleep-loop.sh` on the Chromebook, `scripts/remote/sleep-power.py` for its consumption |
| clock, turning off | `scripts/remote/alarm-check.sh`, then turn it off for real: it must stay off |
| virtual machines | `scripts/remote/kvm-check.c` on the Chromebook |