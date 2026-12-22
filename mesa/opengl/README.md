# OpenGL for the Mali-G57

The Mesa of Debian 13 (25.0.7) gives this GPU OpenGL 3.1, and flushes far too often. `scripts/build-opengl.sh` builds Mesa 26.3.3 with
`0001-permux.patch`, for the `permux-opengl` package. It works for every program: the desktop, the browser, games, Blender.

- **OpenGL 4.3 for the programs that ask for it** (with `PAN_MESA_DEBUG=gl3`, set in the session). The others see 3.3 as before: some
  use whatever is announced. Added for it: base instance, 16 storage buffers per stage, compute.
- **Fewer flushes** (only on this generation, `arch 9`, the one we can test): buffers that are only read no longer close the drawing, a
  memory barrier only closes what writes to memory, compute no longer closes the drawing, and replacing a buffer no longer waits.
- **Every tile is written** (`arch 9`). Mesa skips the tiles whose checksum did not change. On this GPU, tiles of a single colour then kept
  an older content: half of the images that Blender adds up were lost there. Seen with Mesa 26.3.3; `nocrc` in `PAN_MESA_DEBUG` does the same.
- **What the GPU cannot do is an error, not a crash**: no geometry or tessellation shaders, 512 invocations per compute group (desktop
  OpenGL asks for 1024), one viewport.

Everything is in `/usr/lib/permux/gl/lib`; the files of Debian are untouched. `permux opengl` turns it on and off with a file in
`/etc/ld.so.conf.d`. A new version is on trial at the next start: without a minute of use, the start after that goes back to Debian.

`scripts/build-opengl.sh` needs the chroot of `build-vulkan.sh`. `mesa/test-opengl.c` checks exact pixels on the real GPU.
Licence: MIT, as Mesa.

## Comparing pictures

`check/` runs programs on the real Chromebook, in a desktop that nobody sees, with new packages as if they were installed. Nothing changes on
the system. Put there, in `/var/tmp/gltest`: the files of `check/`, and the new `permux-opengl` and `permux-desktop` in `deb/`. It needs Blender
4.5 or newer in `/opt/blender`. As root:

```
cd /var/tmp/gltest; b="blender --factory-startup --window-maximized --python $PWD/blender-ui.py --"
bash sandbox.sh gpu pkg "$b gpu EDIT,SOLID,WIREFRAME"
bash sandbox.sh cpu pkg "BLENDER_CPU=1 $b cpu EDIT,SOLID,WIREFRAME"
for m in EDIT SOLID WIREFRAME; do python3 blocks.py run/cpu-$m.png run/gpu-$m.png; done
bash sandbox.sh desktop pkg "(dolphin / &); sleep 10; python3 $PWD/shot.py $PWD/run/desktop.png"
```

`blocks.py` must count 0 wrong blocks. The speeds are in `run/gpu.log`. The last line takes a picture of KDE, to look at.
