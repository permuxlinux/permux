# Acknowledgements

Permux is mostly the work of other people. We put their pieces together for one computer, the ASUS Chromebook CM14 / CM1406, and repaired
what was missing. Thank you to every one of them.

**A problem with Permux? Tell us, not them.** They did not choose what we mix, nor what we change.

## Without them, no Permux

- **[Lenovo Slim 3 Chromebook Omarchy](https://github.com/zoan37/lenovo-slim3-chromebook-omarchy)**, by zoan37. Our kernel uses 24 of its
  patches, its device trees and its configuration, written for a Lenovo ("quigon") with the same processor: graphics, screen, HDMI, USB-C,
  sound, video decoding, suspend, temperature. MIT, Copyright (c) 2026 zoan37.
- **[Velvet OS](https://velvet-os.github.io/)**, by hexdump and luk. Our image started from their Debian for Chromebooks, and their
  `velvet-tools` still prepare each of our kernels for the boot loader of ChromeOS. GPL-3.0 (image builder) and MIT (tools).
- **[mesa-panvk-g57](https://github.com/ut-slayer/mesa-panvk-g57)**, by Juan Manuel López Carrillo. The reason why this graphics chip has
  Vulkan at all. MIT, as Mesa.

## The kernel

| Who | What |
|---|---|
| [Linux](https://kernel.org) and linux-next | The kernel itself, GPL-2.0. We use the tree of 8 October 2026, put together by Mark Brown |
| Collabora | Louis-Alexis Eyraud, with AngeloGioacchino Del Regno, and Irving-CH Lin of MediaTek: the two series that bring the MT8189 (31 commits) |
| MediaTek | The drivers of this processor: Darren Ye, Cyril Chao, Qiqi Wang, Irving-CH Lin, Lei Xue, Cathy Xu, Zhengnan Chen, Jitao Shi, Bo-Chen Chen, Jie Qiu, Tiffany Lin and their colleagues |
| Google and MediaTek, for ChromeOS | Their 6.6 kernel: the origin of much of what the quigon patches port, and the wiring of our exact board ("tarkin") |
| ITE Tech | The driver of the HDMI chip: Pet Weng, Hermes Wu |
| BayLibre | The DisplayPort driver: Markus Schneider-Pargmann, with MediaTek |
| Panfrost, in the kernel | Marty E. Plummer, Rob Herring (Linaro), Collabora |
| [mt76](https://github.com/openwrt/mt76), the Wi-Fi driver | Felix Fietkau, Lorenzo Bianconi, Sean Wang, Deren Wu. And Mark Anthony Agarro, james-ly huang, allen.chien and Devin Wittmayer, for fixes that still wait for our test |

## Graphics, video, sound

| Who | What |
|---|---|
| [Mesa](https://mesa3d.org) | OpenGL (Panfrost) and Vulkan (PanVK), MIT. Collabora, Alyssa Rosenzweig, Arm, Bas Nieuwenhuizen, Ryan Houdek, Lyude Paul, Connor Abbott and many others |
| [libva-v4l2_request](https://github.com/AsahiLinux/asahi-va-driver) | Video decoding by the hardware, in the browser and the players. By Ondrej Jirman, hosted by Asahi Linux, GPL-3.0 or later. zoan37 added the picture format of MediaTek |
| [linux-firmware](https://gitlab.com/kernel-firmware/linux-firmware) and MediaTek | The firmware of the video decoder, under a licence that lets us share it |
| ChromeOS | The sound profile of this board |

## The system

Debian 13 and its maintainers, KDE Plasma, XFCE, PipeWire, WirePlumber, keyd, Plymouth, Waydroid and Brave: used as they are, with our
settings.

## Read for reference

- [NURAOS-CM1406](https://github.com/lino739815-ai/NURAOS-CM1406), before "postmarketOS on Google Tarkin", by lino739815-ai: another port to
  the same Chromebook.
- [Arch Linux on the CM1406](https://github.com/codebutnotnerd/boot-arch-linux-on-CM1406-asus-without-using-ssh), by codebutnotnerd.
- [MrChromebox](https://docs.mrchromebox.tech/docs/firmware) and the
  [documentation of ChromiumOS](https://www.chromium.org/chromium-os/developer-library/): how the firmware of a Chromebook works.

## Licences

| Part | Licence | Sources |
|---|---|---|
| Kernel | GPL-2.0 | everything that differs from the official tree is in one patch, next to the packages of each release |
| Device trees | GPL-2.0 or MIT | `kernel/dts` |
| OpenGL and Vulkan drivers | MIT | `mesa/`, text in `mesa/copyright` |
| Video driver | GPL-3.0 or later | the project above, and the patch named in `packaging/firmware/copyright` |
| Firmware of the video decoder | MediaTek | `packaging/firmware/LICENCE.mediatek` |

The names come from the sources: authors written in the files, and history of the projects. Someone is missing? Open an issue, we will add them.

Permux itself was written with a lot of help from Claude, an AI by Anthropic. The mistakes in what we changed are ours.
