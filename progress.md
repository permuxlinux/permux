# Permux : progression

Mis à jour le 22/12/2026. Ce qui reste à faire est dans `plan.md`.

## État sur le vrai CM1406 (installé sur le stockage interne)

| Élément | État |
|---|---|
| Kernel 7.3-rc6 `-permux7`, 6.6 de ChromeOS en secours | OK. Mise à jour lancée par l'utilisateur, essai, puis gardé tout seul. Aucune nouvelle erreur |
| Options de Debian (`debian.config`) | OK : KVM (une machine virtuelle a tourné), `hidraw`, `ntsync`. VPN, Docker, NFS : présents, pas essayés |
| OpenGL (notre Mesa 26.3.3, paquet `permux-opengl`) | 3.3, et 4.3 pour les programmes qui le demandent. Fenêtres de KDE et Blender comparés pixel par pixel dans un bureau caché du vrai Chromebook. Essayé par l'utilisateur : pas encore |
| Vulkan (PanVK, paquet `permux-vulkan`) | Marche, **expérimental** : calculs et comptages exacts, `vkmark` 1021, aucune erreur du GPU. Pas de DXVK |
| Écran, luminosité, HDMI | OK |
| Écran par USB-C | Pas essayé |
| Pointeur matériel, pavé tactile, clavier AZERTY, F1 à F12 | OK |
| Wi-Fi, Bluetooth | OK. 5 GHz à 960 Mbit/s depuis la correction de la base des fréquences |
| Haut-parleurs, micro interne | OK, volume limité. Casque à tester |
| Vidéo H.264 et VP9 par le matériel | OK dans `mpv` et Brave (KDE). Identique au processeur sur 900 images |
| Animation de démarrage (triangle) | OK, vue par l'utilisateur |
| Mises à jour par `https://apt.permux.qd.je` | OK : dépôt signé, notification, fenêtre, service |
| En-têtes du kernel | OK : un module compilé et chargé |
| Veille | OK, activée. 19 de suite sans erreur, puis le vrai couvercle : endormi en 1 s, réveillé en 0,3 s à l'ouverture, Wi-Fi revenu en 4 s. 0,36 W (9 jours) |
| Blender 5.1 (`/opt/blender`) | Carte graphique : 26 images par seconde en 1574x1032, contre 3 avec le processeur. EEVEE plante |
| Blender 4.3 (Debian) | Dessiné par le processeur : il demande des « geometry shaders » |
| Waydroid 1.6.3 (Android 13) | Sur notre kernel `-permux6` en machine virtuelle : démarré en entier, Internet validé, en pause quand personne ne regarde. Pas encore essayé avec la vraie carte graphique |
| Minecraft 26.4.1 (Fabulously Optimized) | OK. Plein écran : 17 à 20 images par seconde, 60 avec le mod RenderScale à 60 % (`docs/guide.md`) |

## Bugs trouvés et corrigés

| Problème | Cause | Correctif |
|---|---|---|
| Pointeur matériel invisible | `mtk_iommu` ne configurait que le premier contrôleur mémoire de l'écran | `kernel/patches/0003-mtk-iommu-configure-every-larb.patch` |
| Pointeur immobile sous Wayland | libinput attend une pression de 30, le doigt fait environ 20 | `overlay/etc/libinput/local-overrides.quirks` |
| Bluetooth absent | GPIO 145 jamais activé | `kernel/dts/mt8189-tarkin.dtsi` |
| Plantage du pilote audio | Lecture d'un nom vide pour une sortie absente | `kernel/patches/0001-mt8189-nau8825-skip-undescribed-links.patch` |
| Pas de profil audio | Carte inconnue de Debian | `overlay/usr/share/alsa/ucm2/conf.d/mt8189_rt5650/` |
| Redémarrage possible pendant la veille | Chien de garde actif sans personne pour le nourrir | `kernel/patches/0002-mtk-wdt-stop-in-sleep.patch` |
| Pas de HDMI | Sortie non déclarée, cœur de la puce alimenté en 1,0 V sur le CM1406 | `kernel/dts/mt8189-tarkin-hdmi.dtsi` |
| Décodeur vidéo refusé par VA-API | En-têtes de Debian 13 trop anciens pour MM21 | `scripts/build-vaapi.sh` |
| Bureau sans écran au premier démarrage | Xorg choisissait le GPU au lieu de l'écran | `overlay/etc/X11/xorg.conf.d/10-mediatek-primary.conf` |
| Lumière du clavier à 100 % en permanence (2,35 W) | Réglage par défaut de KDE | `overlay/etc/xdg/powerdevilrc` : 20 % sur batterie, 40 % sur secteur |
| Processeur mal réparti entre petits et gros cœurs | Modèle d'énergie faux, fourni par le firmware | `permux power` : placement par énergie coupé, petits cœurs limités à 1,6 GHz |
| Bureau un peu lent au premier geste | Le compositeur démarrait sur un petit cœur au ralenti | priorité minimale pour KWin (`plasma-kwin_wayland.service.d`) |
| Comptage d'occlusion faux sous Vulkan | Un seul des deux cœurs du GPU était lu | `mesa/0002-permux.patch` |
| KDE annonçait 5 h d'autonomie au lieu de 15 | Le pilote de la batterie ne donnait pas la puissance, UPower la devinait (de 0 à 97 W) | `kernel/patches/0005-sbs-battery-report-the-power.patch` |
| Lumière du clavier allumée pendant un film | KDE ne l'éteint qu'avec l'écran | `permux-keyboard-light.service` : éteinte après 30 s, 1,4 W de moins à 60 % |
| Wi-Fi en « pays inconnu », souvent en 2,4 GHz | Base des fréquences signée par Debian, clé inconnue de notre kernel | `permux-hardware` choisit la version signée par les développeurs du kernel |
| Écran de connexion XFCE gris, qui demandait aussi le nom | Réglages de Velvet OS et de Debian | `overlay/usr/share/lightdm/lightdm.conf.d/60-permux.conf` |
| Fermer le capot ne faisait que verrouiller (XFCE) | Réglage par défaut de XFCE | `overlay/usr/lib/permux/first-login` |
| Blender lent, dessiné par le processeur | Le pilote de Debian n'a pas OpenGL 4.3, et interrompait le dessin à chaque tampon lu | `mesa/opengl/0001-permux.patch` |
| Carrés trop sombres dans Blender avec Mesa 26.3 | Le GPU sautait l'écriture de tuiles unies, sur la foi d'une somme de contrôle | Sommes de contrôle coupées dans le même correctif |
| Plus de son après un démarrage | L'écran de connexion et la session ouvraient la carte au même moment | `overlay/usr/lib/systemd/user/wireplumber.service.d/permux.conf` : pas de son pour l'écran de connexion |
| Se rallume tout seul juste après l'arrêt | La puce d'alimentation garde en mémoire l'alarme de l'horloge (ici, celle d'un test de veille) et y voit une demande de démarrage. Le kernel de ChromeOS l'efface, le kernel officiel non | `kernel/patches/0008-rtc-mt6397-forget-the-alarm-that-fired.patch`. Vérifié sur le vrai : alarme effacée à la main, deux arrêts de suite ont tenu ; avec `-permux7`, une alarme qui sonne est oubliée toute seule. **Pas entièrement réglé** : un arrêt sur trois l'a encore rallumé après 9 s, cause pas trouvée |

## Problèmes connus

- **Erreur GPU** au moment où l'écran de connexion se ferme quand il tourne sous Xorg : `Unhandled Page fault ... 0x0A001100`, avec un court blocage, environ
  un démarrage sur cinq. Les installations avec KDE seul n'utilisent plus Xorg à cet endroit : premier démarrage sans erreur, à surveiller.
- **Brave sous XFCE/Xorg** : décodage vidéo par le matériel impossible sous Xorg. Sous Wayland, ça marche.
- **Wi-Fi** : au démarrage ou au réveil, 5 connexions sur 26 échouent du premier coup en 5 GHz (« association timed out »), aucune sur 14 en 2,4 GHz. La connexion
  se fait alors en 2,4 GHz et y reste. Connaître le pays n'y change rien. En coupant et rallumant le Wi-Fi 40 fois de suite, il s'est toujours connecté, en
  5 secondes au plus. Correctifs de MediaTek pas encore essayés correctement : voir `plan.md`.
- Pas d'égaliseur pour les haut-parleurs : ne pas pousser le volume au-delà de la limite fixée.

## Mesures

- Consommation : `docs/power.md`. Bureau au repos, écran à 50 % : 3,2 W, soit environ 24 h avec les 78 Wh de la batterie. Écran éteint : 0,9 W.
  Réglages de l'utilisateur (écran à 80 %, clavier à 60 %) : 5,1 W, 15 h ; 3,6 W, 21 h quand la lumière du clavier est éteinte.
- Démarrage, une fois le kernel lancé : 6,5 s sur le stockage interne (15,7 s au tout début, sur le SSD USB).
- Vidéo 1080p60 VP9 dans `mpv` : 188 % d'un cœur sans décodeur, 70 % avec.
- Test de charge de 5 min (processeur, mémoire, SSD et GPU ensemble) : 0 erreur, 87 °C au maximum, glmark2 595.
- Mémoire LPDDR5 : 16 Go/s en lecture, 21 Go/s en écriture, donc déjà à pleine vitesse.
- Minecraft, même monde, même trajet, plein écran 1920×1200 : 17 images par seconde (médiane 20), GPU saturé. Avec RenderScale à 60 % et sans VSync :
  60 sur place, 59 puis 28 en marchant, où ce sont les huit cœurs qui préparent le terrain. En fenêtre 854×480 : 60. Environ 10,8 W et 72 °C.

## Installateur

- `installer/permux-install` : le moteur. `installer/permux-installer-gui` : la fenêtre (PyQt6).
- `scripts/test-boot.py` : démarre un système installé dans une machine virtuelle, ouvre la session et prend des photos.
- `installer/test-install.sh` : installation d'essai de XFCE sur un faux disque, puis vérifications. `installer/test-gui.sh` : la même chose avec
  KDE, par la vraie fenêtre, dans l'image.
- Un seul bureau reste après l'installation. XFCE seul utilise LightDM sous Xorg, KDE seul utilise SDDM sous Wayland et n'a pas Xorg.
- Première vraie installation faite sur le stockage interne du CM1406, avec l'image du 22/12 au matin (KDE et XFCE ensemble à ce moment-là).
- Image du 22/12 au soir (kernel `-permux7`, pilote OpenGL 0.2.11) : construite à 21:28, `verify-image.sh` passe, installation XFCE et KDE
  0 échec, démarrage en machine virtuelle KDE (session `elodie`) et XFCE (session `test`) OK. `release/permux-installer.img.xz` :
  1 941 383 076 octets (1,81 Go, sous la limite GitHub de 2 Go par fichier joint). Publiée dans la Release « Installer Beta 1.0.0 »
  (`v-1.0.0-publicbeta.1`) du dépôt `permuxlinux/releases` : l'empreinte SHA-256 de l'asset GitHub est celle du fichier testé
  (`20a0d69c…`).

## Dépôt APT

- Servi par le Raspberry Pi (Docker, port local 59417, tunnel Cloudflare). La clé `45D8D44D10F016CD5A6870151423DC427A7CB848` est restée dessus.
- `tools/upload_finish.sh` essayé pour de vrai : il demande serveur, utilisateur, mot de passe et dossier, envoie, fait signer, vérifie l'adresse publique.

## GitHub

- 22/12 : dépôt `https://github.com/permuxlinux/permux` créé avec tout le projet (347 fichiers, 1 commit, auteur
  `EletrixTime <71174682+eletrixtime@users.noreply.github.com>` pour ne pas publier l'adresse personnelle). `tools/config.env` est ignoré
  (modèle : `tools/config.env.example`), plus aucune adresse IP, aucun mot de passe ni chemin personnel dans les fichiers publiés.
- `https://github.com/permuxlinux/.github` : `profile/README.md` écrit (page d'accueil de l'organisation). `website` et `wiki` laissés à l'utilisateur.
- Image de l'installateur publiée par l'utilisateur dans `permuxlinux/releases` le 22/12 à 22:31 (Release `v-1.0.0-publicbeta.1`) : taille et SHA-256 vérifiés,
  c'est bien l'image testée.