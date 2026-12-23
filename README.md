# Permux

**READ THE WIKI: https://github.com/permuxlinux/wiki BEFORE INSTALLING ANYTHING**

**Debian for CM14 (French Île-de-France school laptops), powered by a custom kernel and a lot of Claude-assisted development!**

[Lire en français](README.fr.md)

I've successfully managed to get several applications and desktop environments running on this device, including:

- **Steam:** Successfully running *The Binding of Isaac: Repentance*.
- **Minecraft:** Running with the Fabulously Optimized modpack.
- **KDE Plasma:** Fully operational as a desktop environment.

Most things are running surprisingly well, although Minecraft still suffers from relatively low FPS due to drivers issues.

## Installation & Compatibility

Installation instructions, supported features, and compatibility details are available on the project website:

https://permux.qd.je/

The full guide is also here, in French: [docs/guide.md](docs/guide.md). The installer offers KDE Plasma (Wayland) or XFCE (Xorg), and
installs only the one you choose.

| Part | State |
|---|---|
| Graphics | **OpenGL: stable. Vulkan: experimental**, see below |
| Video decoding by the hardware | H.264 and VP9, in Brave (KDE) and mpv |
| Screen, HDMI, keyboard, touchpad, Wi-Fi, Bluetooth | Work |
| Speakers, internal microphone | Work. Headphones: not tested yet |
| Suspend | New, only when installed on the internal storage |
| Android apps (Waydroid) | New, KDE only. Tried in a virtual machine so far, not with the real GPU |

## OpenGL and Vulkan

- **OpenGL works**, with our build of Panfrost, the driver of Mesa: OpenGL 3.3, and 4.3 for the programs that ask for it
  ([mesa/opengl/](mesa/opengl/README.md)). The desktop, the browser and most games use it. When a game lets you choose, choose OpenGL.
  A new version starts on trial, and the driver of Debian comes back by itself if the screen stays black. `permux opengl off` goes back to it.
- **Vulkan is experimental.** Mesa does not support this GPU (Mali-G57) officially: Permux ships a community port of its driver with
  our own fixes ([mesa/](mesa/README.md)). Our tests give exact results on a real CM14, but the driver is not certified and a game may
  look wrong or close. There are no geometry or tessellation shaders and no BC textures, so Windows games that need DXVK do not run.
  Only programs that ask for Vulkan use it. To remove it: `sudo apt remove permux-vulkan`.

## Updates

Everything comes from APT: Debian, Brave, the settings of Permux and its kernel, from `https://apt.permux.qd.je` (signed). Permux looks for
updates every two hours and offers them in a notification. In a terminal: `permux update`.

A new kernel starts once on trial. If it does not work, the previous one comes back at the next start, and Google's own kernel stays as a
fallback. The firmware of the Chromebook is never modified.

## Commands

`permux` lists them: `info`, `update`, `battery`, `power`, `desktop`, `trackpad`, `sound`, `kernel`, `report`.

## Building it

[docs/build.md](docs/build.md), then [docs/apt-repo.md](docs/apt-repo.md) for the repository. How it works:
[docs/architecture.md](docs/architecture.md). What is in the kernel and the drivers: [docs/kernel-and-drivers.md](docs/kernel-and-drivers.md).
AI agents start with [AGENTS.md](AGENTS.md), and read [UPDATE_THINGS.md](UPDATE_THINGS.md) before they update anything.

## Acknowledgements

Permux wouldn't have been possible without the work of these projects, which provided a solid foundation and valuable references:

- [Lenovo Slim 3 Chromebook Omarchy](https://github.com/zoan37/lenovo-slim3-chromebook-omarchy)
- [Velvet OS](https://velvet-os.github.io/)
- [postmarketOS on Google Tarkin / CM1406 (MT8189)](https://github.com/lino739815-ai/postmarketOS-sur-Google-Tarkin-CM1406-MT8189)
- [mesa-panvk-g57](https://github.com/ut-slayer/mesa-panvk-g57), the Vulkan port for the Mali-G57

Everyone else, with authors and licences: [ACKNOWLEDGEMENTS.md](ACKNOWLEDGEMENTS.md).
