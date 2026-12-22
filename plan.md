# Permux : décisions et suite

Mis à jour le 22/12/2026. Ce qui marche déjà est dans `progress.md`. L'ancien plan (premiers démarrages, extraction de l'image de récupération) est
terminé et a été retiré.

## Décisions

**Système**
- Debian 13 (trixie) ARM64, à partir de Velvet OS. Kernel `linux-next` avec Panfrost, à partir du travail Omarchy/quigon.
- Bureau au choix **dans l'installateur**, un seul installé : KDE Plasma sous Wayland (par défaut) ou XFCE sous Xorg. Avec KDE il n'y a pas de Xorg du
  tout, l'écran de connexion tourne aussi sous Wayland.
- Navigateur : Brave, depuis son dépôt officiel. Pas Firefox, qui n'accède au décodeur qu'avec sa sandbox vidéo désactivée.
- La commande `permux` est en anglais.

**Démarrage**
- On garde le firmware de Google. Jamais de réécriture, les flags GBB sont pour l'utilisateur (`docs/gbb-flags.md`).
- Deux kernels seulement : celui de Permux et celui de ChromeOS (6.6) en secours. Un nouveau kernel est à l'essai pour un démarrage, puis gardé après une
  minute de session.
- Animation : triangle en 3D sur fond noir, qualité moyenne.

**Kernel**
- Les options de Debian sont reprises par familles dans `kernel/config/debian.config`, presque toutes en modules. Laissées de côté pour la vitesse :
  `INIT_ON_ALLOC`, traces.
- Waydroid : ce kernel n'a le pilote « binder » qu'en Rust, donc Rust est activé. Il est dans le kernel (ce ne peut pas être un module) et ne sert à rien
  tant que Waydroid n'est pas installé. PSI est activé aussi : Android s'en sert pour savoir quand la mémoire manque. Waydroid lui-même vient de
  `trixie-backports`, déjà dans les sources de Permux : pas de paquet à nous.

**Graphismes**
- OpenGL est la voie normale, avec notre version de Mesa (`permux-opengl`) pour tout le système. OpenGL 4.3 seulement pour les programmes qui le
  demandent. À l'essai au démarrage suivant, retour tout seul à celui de Debian : un pilote cassé, c'est un écran noir. Vulkan est un paquet séparé (`permux-vulkan`), recommandé mais expérimental : ce n'est pas une partie du kernel, et on peut
  l'enlever. GTK reste sur OpenGL.
- `libmali` de ChromeOS : non. Il ne va pas avec Panfrost et ne peut pas être redistribué.

- À faire si on y revient : EEVEE (groupes de calcul de 1024, plusieurs « viewports ») et la grille de Blender (couper les longues lignes).

**Batterie** (`docs/power.md`)
- Placement des tâches par énergie coupé, petits cœurs limités à 1,6 GHz sauf en `performance`. Lumière du clavier : 20 % sur batterie, 40 % sur secteur.
- Sous-états PCIe L1 : non, le gain est dans le bruit de mesure et L1.2 est risqué pendant la veille.
- Lumière du clavier éteinte après 30 secondes sans y toucher, comme ChromeOS. Seuls le couvercle, le clavier et le bouton réveillent le Chromebook.

**Distribution**
- Dépôt `https://apt.permux.qd.je`, signé par le Raspberry Pi, seule machine qui a la clé. Construction sur le PC, jamais sur le Raspberry.
- Les numéros de version montent tout seuls, une version publiée ne change plus jamais.
- Firmware vidéo : celui de `linux-firmware`, redistribuable, dans `permux-vaapi`. Rien de ChromeOS dans l'image publiée.

**Sur le Chromebook de l'utilisateur** : ne pas toucher à son bureau, pas de `permux-kde` ni `permux-xfce`. TLP est son choix.

## À faire

**Veille, le plus gros gain qui reste**
- [x] 15 mises en veille de suite sans erreur (`scripts/remote/sleep-loop.sh 15 20`), puis 4 avec les sources de réveil limitées
- [x] Consommation en veille : 0,36 W, environ 9 jours
- [x] Réveil par le couvercle et par le clavier, sur le vrai Chromebook
- [x] Activée chez l'utilisateur. KDE endort aussi l'ordinateur après 10 minutes sans rien toucher (15 sur secteur), ce sont ses réglages normaux

**Wi-Fi : première connexion parfois ratée en 5 GHz.** Gênant mais pas grave : 40 connexions sur 40 réussies en 5 secondes au plus, sur l'autre bande s'il le faut
- [x] Correctifs du pilote `mt7925` (dépôt `openwrt/mt76`), postérieurs à notre `next-20261008`, réunis dans `kernel-next/0006-mt76-keep-the-channel-while-joining.patch`
- [ ] Les essayer pour de bon, avec `scripts/remote/wifi-connect.py`, quand l'utilisateur n'a pas besoin du réseau. Le premier essai (8 ratés sur 20, contre 6 sans)
  ne compte pas : trois modules sur cinq étaient restés les anciens. `~/cm1406/permux6-wifi` (WSL) a le kernel `-permux6` complet avec ces correctifs
- [ ] S'ils aident : déplacer le fichier dans `kernel/patches/`. Sinon, l'effacer

**Avant d'annoncer le projet**
- [ ] Installer la nouvelle image depuis une clé, sur un vrai CM1406, avec KDE puis avec XFCE
- [ ] Un essai complet par une autre personne
- [ ] Copie de la clé de signature hors du Raspberry (`permux-sign.py backup`)
- [x] Dépôts GitHub : `docs/github-repos.md`. Historique propre, sans mot de passe, adresse IP ni nom d'utilisateur (fait le 22/12)
- [ ] Vérifier que le nom Permux est libre

**Matériel**
- [ ] Casque et son micro, écran par USB-C, webcam, variantes tactiles du CM1406
- [ ] Waydroid avec la vraie carte graphique (en machine virtuelle, Android dessine avec le processeur)
- [ ] Égaliseur ou limiteur pour les haut-parleurs

**Plus tard**
- [ ] Vraies valeurs d'énergie dans le modèle du kernel, puis nouvelle mesure du placement par énergie
- [ ] Kernel stable au lieu de `rc6-next`, avec nos patchs reportés
- [x] Envoyer le projet sur https://github.com/permuxlinux : un seul dépôt `permux`, `.github`, `website`, `wiki` (`docs/github-repos.md`). Fait le 22/12 : `permux` et `.github` (profil) poussés ; réglages privés retirés, `tools/config.env` ignoré. Image publiée par l'utilisateur dans `permuxlinux/releases` (Release `v-1.0.0-publicbeta.1`), SHA-256 vérifiée. Reste : licence de nos outils
- [ ] Installateur en anglais
- [ ] Ajouter un fichier `copyright` (GPL-2.0, lien vers les sources) aux paquets du kernel, à la prochaine version
- [ ] XFCE et Cinnamon sous Wayland, s'ils deviennent stables
- [ ] Proposer les correctifs aux développeurs Linux (IOMMU, audio et alarme de l'horloge en premier), seulement avec l'accord de l'utilisateur

## Sources

- Velvet OS skywalker : https://github.com/velvet-os/imagebuilder/tree/main/systems/chromebook_skywalker, ticket 448
- Omarchy sur Lenovo Slim 3 : https://github.com/zoan37/lenovo-slim3-chromebook-omarchy
- Arch, testé sur CM1406 : https://github.com/codebutnotnerd/boot-arch-linux-on-CM1406-asus-without-using-ssh
- postmarketOS CM1406 : https://github.com/lino739815-ai/postmarketOS-sur-Google-Tarkin-CM1406-MT8189
- Vulkan pour le Mali-G57 : https://github.com/ut-slayer/mesa-panvk-g57