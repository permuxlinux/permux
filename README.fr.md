# Permux

**Debian pour le CM14 (l'ordinateur des lycées d'Île-de-France), avec notre propre kernel et beaucoup d'aide de Claude !**

[Read in English](README.md)

Ce qui tourne déjà sur cette machine, entre autres :

- **Steam :** *The Binding of Isaac: Repentance* fonctionne.
- **Minecraft :** avec le modpack Fabulously Optimized.
- **KDE Plasma :** le bureau est complet.

Presque tout marche étonnamment bien. Minecraft manque encore de fluidité, à cause des pilotes graphiques.

## Installer

Tout est expliqué dans le [guide](docs/guide.md) et sur le site : https://permux.qd.je/

L'installateur propose KDE Plasma (Wayland) ou XFCE (Xorg), et installe seulement celui que tu choisis.

| Élément | État |
|---|---|
| Graphismes | **OpenGL : stable. Vulkan : expérimental**, voir plus bas |
| Vidéo décodée par le matériel | H.264 et VP9, dans Brave (KDE) et mpv |
| Écran, HDMI, clavier, pavé tactile, Wi-Fi, Bluetooth | Marchent |
| Haut-parleurs, micro interne | Marchent. Casque : pas encore testé |
| Veille | Nouvelle, seulement avec une installation sur le stockage interne |
| Applications Android (Waydroid) | Nouveau, avec KDE seulement. Essayé en machine virtuelle, pas encore avec la vraie carte graphique |

## OpenGL et Vulkan

- **OpenGL marche**, avec notre version de Panfrost, le pilote de Mesa : OpenGL 3.3, et 4.3 pour les programmes qui le demandent
  ([mesa/opengl/](mesa/opengl/README.md)). Le bureau, le navigateur et la plupart des jeux l'utilisent. Si un jeu te laisse le choix, prends
  OpenGL. Une nouvelle version démarre à l'essai, et le pilote de Debian revient tout seul si l'écran reste noir. `permux opengl off` y revient.
- **Vulkan est expérimental.** Mesa ne gère pas officiellement cette puce (Mali-G57). Permux fournit un portage de la communauté, avec
  nos corrections ([mesa/](mesa/README.md)). Nos essais donnent des résultats exacts sur un vrai CM14, mais le pilote n'est pas
  certifié : un jeu peut mal s'afficher ou se fermer. Il n'y a ni « geometry shaders », ni tessellation, ni textures BC : les jeux
  Windows qui ont besoin de DXVK ne marchent pas. Seuls les programmes qui demandent Vulkan s'en servent.
  Pour l'enlever : `sudo apt remove permux-vulkan`.

## Mises à jour

Tout passe par APT : Debian, Brave, les réglages de Permux et son kernel, depuis `https://apt.permux.qd.je` (dépôt signé). Permux cherche
les mises à jour toutes les deux heures et les propose dans une notification. Dans un terminal : `permux update`.

Un nouveau kernel démarre d'abord une fois à l'essai. S'il ne marche pas, l'ancien revient au démarrage suivant, et le kernel de Google
reste en secours. Le firmware du Chromebook n'est jamais modifié.

## Construire, participer

[docs/build.md](docs/build.md) et [docs/apt-repo.md](docs/apt-repo.md), en anglais. Ce que contiennent le kernel et les pilotes :
[docs/kernel-and-drivers.md](docs/kernel-and-drivers.md). Merci à tous ceux dont Permux utilise le travail : [ACKNOWLEDGEMENTS.md](ACKNOWLEDGEMENTS.md).