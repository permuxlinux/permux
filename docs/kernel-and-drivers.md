# The kernel and the drivers

What they are made of, what each patch repairs, and where it comes from. The people: `ACKNOWLEDGEMENTS.md`. Moving to a newer version:
`UPDATE_THINGS.md`.

| Part | Base | What is added | Package |
|---|---|---|---|
| Kernel | `linux-next` 20261008 (7.3-rc6) | 2 posted series, 24 quigon patches, 7 of ours | `linux-image-permux` |
| OpenGL | Mesa 26.3.3, Panfrost | 1 patch of ours | `permux-opengl` |
| Vulkan | Mesa 26.3.3, PanVK | port to the Mali-G57, 1 patch of ours | `permux-vulkan` |
| Video decoding | libva-v4l2_request 1.3 | 1 quigon patch, SCP firmware of `linux-firmware` | `permux-vaapi` |
| Sound | driver of the kernel | profile of ChromeOS, corrected for PipeWire | `permux-hardware` |

"quigon" is the Lenovo Slim 3 Chromebook, "tarkin" the CM1406. Both come from the same Google board, "skywalker": that is why the patches of
one work on the other.

## Kernel, in the order it is put together

1. **`linux-next`**, tag `next-20261008`. The official kernel did not have the whole MT8189 yet.
2. **Two series posted for the MT8189** (31 commits): clocks (patchwork 1158200) and the first device tree (1172898).
3. **quigon patches** (`kernel/patches/quigon.series`), one commit each.
4. **Device trees**: those of quigon, then ours (`kernel/dts`), which change what differs on our board. The values come from the device tree
   that ChromeOS uses for it.
5. **Our patches** (`kernel/patches`), applied by `scripts/build-mainline.sh`.
6. **Configuration**: the one of quigon, additions of `build-mainline.sh`, then `kernel/config/debian.config` and `permux.config`.

### quigon patches

| Subject | Patches |
|---|---|
| Graphics chip | `mt8189-gpu`, `panfrost-mt8189-suspend`, `mt8189-gpu-ref-mux-mainpll` |
| Internal screen | `mt8189-display`, `mtk-crtc-route-priv`, `mt8189-rdma-golden` |
| HDMI | `mt8189-hdmi`, `it61620-audio-s24`, `it61620-eld`, `mt8189-hdmi-audio-be-s24` |
| Screen over USB-C | `mt8189-usbc-dp`, `mt8189-dp-review-fixes` |
| Video decoding | `mt8189-vcodec`, `mt8189-vcodec-wip`, `mt8189-vdec-gce-fixes`, `mt8189-vdec-working` |
| Sound | `mt8189-audio` |
| Suspend, clock, watchdog | `mt8189-suspend`, `mt6359-rtc-year-1968`, `mtk-wdt-arm-at-boot` |
| Temperature | `mt8189-thermal` |
| Memory, PCIe | `mt8189-smi-bus-sel`, `pcie-gen3-chromeos-init` |
| Bug of Linux itself | `mm-vma-mmap-error-unlink` |

### Our patches

| Patch | What was wrong |
|---|---|
| `0001` audio | The driver crashed on an output that the device tree does not describe |
| `0002` watchdog | It could restart the computer during suspend: nobody feeds it then. Replaces the quigon patch of the same name, which does not apply here |
| `0003` memory of the screen | The hardware pointer was invisible: only the first memory controller of the screen was set up |
| `0004` memory bandwidth | The video decoder ran with reset values: the table was numbered by name, and read by identifier. MediaTek posted the same fix |
| `0005` battery | It did not report the power, so KDE announced 5 hours left instead of 15 |
| `0007` Rust | A tuning option that clang does not know stopped the build |
| `0008` clock | An alarm that had fired turned the computer on again after it was turned off. ChromeOS clears it too. **Not entirely solved**: see `progress.md` |

`0006` (Wi-Fi: one connection in five failed on 5 GHz) is in `kernel-next/`. It waits for a test and is not in the published kernel.

## OpenGL

Our Mesa replaces the one of Debian for every program installed by APT; those of Flatpak bring their own. What we changed, and why:
`mesa/opengl/README.md`. No code comes from the Mesa patches of the Omarchy port.

Interface of Blender 5.1 at 1574x1032, on the real Chromebook, compared with the picture made by the processor:

| | Processor | Graphics chip | Wrong blocks |
|---|---|---|---|
| Edit mode | 3.0 images/s | 24.0 | 0 |
| Solid | 3.0 | 25.3 | 0 |
| Wireframe | 3.0 | 26.9 | 0 |
| Solid, 60 more objects | 2.9 | 24.5 | 0 |

Limits of the chip: no geometry or tessellation shaders, 512 invocations per compute group, one viewport. EEVEE closes Blender.

## Vulkan

Experimental: Mesa does not support this chip officially. Patches and their origin: `mesa/README.md`.

## Video decoding

The kernel driver (`mtk-vcodec-dec`) drives the decoder, the SCP firmware runs it, and the VA-API driver gives it to Brave and mpv. H.264 and
VP9; HEVC can crash the firmware. The firmware is the one of `linux-firmware`: the one of ChromeOS must not be published.
