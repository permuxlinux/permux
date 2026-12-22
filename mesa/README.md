# Vulkan for the Mali-G57 (experimental)

Mesa has no official Vulkan support for this GPU. `scripts/build-vulkan.sh` builds Mesa 26.3.3 with these patches, and only
its Vulkan driver is packaged (`permux-vulkan`). OpenGL is another build, without these patches: `opengl/README.md`.

| Patch | From |
|---|---|
| `0001-panvk-mali-g57.patch` | https://github.com/ut-slayer/mesa-panvk-g57, branch `panvk-v9-26.3`, commit `211fd78b4235`, by Juan Manuel López Carrillo, moved from 26.3.0-rc3 to 26.3.3. Written with an AI and not submitted to Mesa, so do not report its bugs to Mesa. The report of the author is `PANVK-G57-REPORT.md` in that repository |
| `0002-permux.patch` | Ours: one occlusion counter per GPU core (the G57 of the MT8189 has two, the original port was only tried on one), no merging of compute workgroups, and no variable needed to enable the driver |

Reviewed on 2026-12-22: only the shader compiler and `src/panfrost/vulkan` change; no file, network or process access.
Licence: MIT, as Mesa.