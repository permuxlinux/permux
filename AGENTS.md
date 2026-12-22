# Permux: guide for AI agents

Permux is Debian 13 (arm64) with our own kernel for the ASUS Chromebook CM14 / CM1406 (MediaTek MT8189, board
`google,tarkin`): Panfrost GPU, KDE Plasma on Wayland by default, XFCE on Xorg as the other choice.

**Talk to the user in French, with short and simple steps.** The code and its comments are in English, the `permux` command too. The
installer and the guide are in French, the update window follows the language of the session.

## Read first

| File | For |
|---|---|
| `docs/architecture.md` | How it boots, updates, suspends; where everything lives |
| `docs/build.md` | Building kernel, packages, repository, image |
| `docs/device.md` | Working on the real Chromebook without breaking it |
| `docs/pitfalls.md` | Mistakes already made. Read it before debugging |
| `docs/apt-repo.md` | APT repository, signature and web server |
| `docs/power.md` | What uses the battery, how to measure it |
| `docs/kernel-and-drivers.md` | What is in the kernel and the drivers, where each patch comes from |
| `UPDATE_THINGS.md` | **Before you update the kernel, Mesa or a driver** |
| `docs/guide.md` | What we tell the users, in French |
| `progress.md` | What works, bugs fixed, measurements |
| `plan.md` | Decisions and what is left |

## Commands

From Windows `.\tools\permux.ps1 <command>`, from Linux or WSL `tools/permux <command>`.

```
check            after every edit
status           what is built, is the device on
release          kernel (when it changed) + packages + repo/
test-repo        install repo/ in a throwaway Debian
send [kernel]    install it on the Chromebook
upload           publish: the server signs, everyone gets it
image            build + check the image + test the installer
device <script>  run a script as root on the Chromebook
```

## Rules

1. **Never write to `/dev/mmcblk0`** (internal storage) without the user's explicit agreement. Permux itself now runs there on his Chromebook.
2. **Never write the firmware**: no `flashrom -w`, no GBB flags. `docs/gbb-flags.md` is for the user.
3. **New kernels start in slot B, for one boot.** Slot A changes only after that kernel has booted and the user confirmed, or was in use for a minute.
4. Keep `flash=manual`, and no `/boot/hash-*` or `/etc/velvettools/testing`: otherwise `vtcheck` flashes a kernel by itself.
5. Suspend stays masked on USB disks and in the live session. After any change around it, run `scripts/remote/sleep-loop.sh` on the device.
6. Do not edit a shell script while it runs: bash reads it as it goes.
7. Do not send patches upstream, publish or push without the user's agreement.
8. Never publish `libmali`, anything taken from ChromeOS (`recovery/`, `$WORK/scp.img`), firmware backups or `refs/`.
9. Say what was tested on the real device and what was not. A build that succeeds proves nothing about the screen.
10. Write what you learn in `progress.md` or `docs/pitfalls.md`, decisions in `plan.md`, and thank in `ACKNOWLEDGEMENTS.md` whoever wrote what you take.
11. **The private key of the repository never leaves the server.** A published package never changes without a new version.
12. **Build on the PC of the user, not on his Raspberry Pi, and leave it usable**: one heavy job at a time, 8 threads at most, lowest priority
    (`taskset -c 0-7 nice -n 19`). Without this WSL froze, and only a restart of Windows brought it back.
13. On his Chromebook, do not touch the desktop he has set up, nor install `permux-kde` or `permux-xfce`.