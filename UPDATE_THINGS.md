# Updating the kernel, the drivers and the rest: for AI agents

You were asked to update something in Permux. People use it on the only computer they have, and APT sends what you publish to all of them.
**"Nothing is worth updating, and here is why" is a good result. A new version that breaks the screen is not.**

## 1. Read before you touch anything

In this order, entirely, not from search results:

1. `AGENTS.md`: the rules. They win over this file.
2. `docs/architecture.md`, then `docs/kernel-and-drivers.md`: what exists, where each patch comes from, and why it is there.
3. `docs/pitfalls.md`: the mistakes already made. Much of what breaks during an update is already in it.
4. `docs/build.md` and `docs/device.md`: how to build, how to work on the real Chromebook.
5. `progress.md` and `plan.md`: what works today, what waits, what was decided.
6. The scripts that you are about to run, and every patch that you are about to move. The patch, not its title.

Then the sources, on the web, today:

- **What you know about versions is out of date.** Look up numbers, checksums, option names and addresses. Never write them from memory.
- Read what changed upstream between our version and the new one, in the files that our patches touch.
- In a conflict, read both sides, and the message of the commit that caused it.
- Look for our problem upstream before you keep our fix: it may have been solved, and better.

## 2. Is it worth it?

Write one sentence: "we update X to get Y". Good reasons: a security fix, a bug that our users have, official support that replaces patches of
ours. "It is newer" is not one. Tell the user what he gains and what he risks. He decides.

**One thing at a time.** Never the kernel and Mesa together: if the screen goes wrong, nobody could tell which one did it.

## 3. What we have, and where it is written

| Thing | Now | Written in | Look at |
|---|---|---|---|
| Kernel | `next-20261008` | `scripts/fetch-mainline.sh`, `scripts/patch-mainline.sh` (twice) | git.kernel.org, `linux-next` and stable versions |
| Posted series | patchwork 1158200 (v6), 1172898 (v3) | the same two scripts | patchwork.kernel.org, project linux-mediatek |
| quigon patches and configuration | copy in `refs/` | `kernel/patches/quigon.series` | github.com/zoan37/lenovo-slim3-chromebook-omarchy |
| Mesa | 26.3.3 | `ver=` and `sha=` in `scripts/build-vulkan.sh` **and** `scripts/build-opengl.sh` | docs.mesa3d.org, release notes |
| Vulkan port | branch `panvk-v9-26.3`, `211fd78b4235` | `mesa/0001-panvk-mali-g57.patch` | github.com/ut-slayer/mesa-panvk-g57 |
| Video driver | 1.3 | `ver=` and `sha=` in `scripts/build-vaapi.sh` | github.com/AsahiLinux/asahi-va-driver |
| SCP firmware | one file | `packaging/firmware/scp.img` | gitlab.com/kernel-firmware/linux-firmware |
| Debian, KDE, XFCE, Brave | APT | nowhere | nothing to do |

## 4. Keep a way back

- The project is not under git yet. Copy `kernel/`, `mesa/`, `scripts/`, `packaging/` and `overlay/` elsewhere first: you will need the
  difference, and maybe the originals.
- Keep the kernel tree: `git -C $WORK/linux-next branch keep-20261008 cm1406`. `patch-mainline.sh` resets the branch `cm1406` and deletes
  whatever is not committed.
- Build beside the published kernel: `export BUILD_DIR=$WORK/build-new`, for every command.
- Run the tests of chapter 8 **before** the update too. Many "new" problems are old ones.

## 5. The kernel

We use `linux-next` because the official kernel did not have the whole MT8189. **Check first whether that is still true.** Once a stable
version has what we need, moving to it is the best update there is: fewer patches, and security fixes. `patch-mainline.sh` and `make-release.sh`
expect a `next-` tag and will need a change.

1. Put the new tag in both scripts. Look for newer versions of the two series; if they were merged, take their numbers out.
2. `git -C $WORK/linux-next fetch --depth 1 origin tag next-YYYYMMDD` (`fetch-mainline.sh` only clones when there is no tree). The clone has
   no history: `git diff <old tag> <new tag> -- <path>` works, but the log must be read on git.kernel.org.
3. `scripts/patch-mainline.sh`. It stops at the first patch that does not apply. For each one:
   - it was merged: turn its line of `quigon.series` into a comment, with the reason;
   - the code moved: write the new version in `kernel/patches/`, with the name of the author, as `0002` does. Never edit `refs/`;
   - upstream did something else: stop and understand it. Two solutions to one problem are worse than none.
4. Our own patches: is the reason given in `docs/kernel-and-drivers.md` still true? Remove those that are not needed any more. `0004` was
   posted by MediaTek too, so it should go one day.
5. Device trees: they rely on the labels, clocks and identifiers of `mt8189.dtsi`. Compare the compiled files, old and new
   (`dtc -I dtb -O dts`), and explain every difference. **A wrong voltage or clock can damage the hardware**: each value comes from a source
   that you can name (ChromeOS, MediaTek), never from a guess.
6. `tools/permux kernel`. "kernel/config not applied" means that an option was renamed or lost a dependency: find out which one, do not
   delete the line. Compare the new `.config` with the old one. The `Image` must stay under 33 MB, or the Chromebook does not start it.
7. `tools/permux release`. The number `-permuxN` goes up by itself. Check that APT will see it as newer:
   `dpkg --compare-versions <new> gt <old>`.

## 6. Mesa: OpenGL and Vulkan

1. Read the release notes of every version in between: "panfrost", "panvk", "valhall". Does Mesa support Vulkan on this chip now (Mali-G57,
   Valhall v9)? Then the port can go. If not, look for a newer branch of its author.
2. Change `ver=` and `sha=` in **both** scripts: they share the archive. Take the checksum from the release notes, not from the file that you
   have just downloaded.
3. Move the patches in a git tree whose first commit is the untouched Mesa: `git diff` then gives the new patch. Keep its title and the empty
   line after it.
4. Go through the list of `mesa/opengl/README.md`: does Mesa do it by itself now? What stays is limited to `arch 9`, the only one we can test.
5. As root, `scripts/build-vulkan.sh`, then `scripts/build-opengl.sh`, which uses its chroot.
6. Compare pictures by program, not by eye (chapter 8). A picture that looked right had 58 blocks of the wrong colour.

## 7. The others

- **Video driver**: then `scripts/remote/decode-check.sh`. It is under the GPL-3.0: the package keeps its `copyright` file, with an address
  where the sources really are.
- **SCP firmware**: only from `linux-firmware` (`mediatek/mt8189/scp.img`), never from ChromeOS.
- **`refs/`**: the patches and the configuration of quigon are used directly from there, so a `git pull` changes the next kernel. Fetch, read
  the difference, then decide.
- **Sound, touchpad, keys, power** (`overlay/`): a new kernel can rename a control or a device. Listen, touch, look.
- **Packages of the image**: `REBASE=yes` rebuilds its first stage with the Debian of the day.

## 8. Test on the real Chromebook

A build that succeeds proves nothing. Ask the user before you install, restart or suspend: he is using it. A new kernel starts once, from slot
B: if the screen stays black, holding the power button brings the old one back.

| After | Test |
|---|---|
| any update | `tools/permux check`, `tools/permux test-repo`, no new error in `dmesg` |
| kernel | `tools/permux send kernel`, then `uname -v`. Screen, pointer, HDMI, USB-C, touchpad, keyboard, Wi-Fi, Bluetooth, speakers, microphone, `decode-check.sh`, `headers-check.sh` |
| kernel: power | `sleep-loop.sh`, `alarm-check.sh`, `measure-power.py`, and turn it off for real: it must stay off |
| OpenGL | `mesa/test-opengl.c`, a whole desktop, the browser, then `mesa/opengl/check/`: **0 wrong blocks** |
| Vulkan | `scripts/test-vulkan.sh`: exact results |
| image | `tools/permux image`, then `tools/permux test-boot`, and look at the pictures |

The scripts without a folder are in `scripts/remote/`: `tools/permux device scripts/remote/<name>`. Only the user can say what the screen shows
and what the speakers play: ask him.

## 9. Do it cleanly

- Change what the update needs, and nothing else: no reformatting, no renaming, no improvement on the way.
- Never silence an error without knowing its cause: no `|| true`, no check removed, no option switched off to let a build finish.
- Keep the names. The author of a patch stays in it, and new people go in `ACKNOWLEDGEMENTS.md`.
- Two attempts at the same problem without learning anything: stop, write down what you know, ask the user.

## 10. Finish

1. Correct the versions in chapter 3, `docs/kernel-and-drivers.md`, `docs/architecture.md`, `mesa/README.md` and `mesa/opengl/README.md`.
2. `progress.md`: what changed, what was measured. `docs/pitfalls.md`: what surprised you. `plan.md`: what is left.
3. Tell the user, in French and in a few lines: what changed and why, what was tested on the real Chromebook, **what was not**, how to go back.
4. When he agrees, and only then: `tools/permux upload`. For an image: `tools/permux image`, then `tools/permux release-files`.

**A published version turns out to be bad?** APT does not go back by itself, and a published package never changes. Publish the old content again
under a higher number, and tell the user at once.
