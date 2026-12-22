# Guide de Permux

Pour l'ASUS Chromebook CM14 (CM1406, puce MediaTek MT8189).

## Installer

**Installer Permux efface le disque choisi.** Sur le stockage interne, ChromeOS et tes fichiers disparaissent : sauvegarde-les, et
prépare une clé de récupération avec l'extension « Utilitaire de récupération Chromebook ».

Il faut une clé USB d'au moins 16 Go et l'image `permux-installer.img`.

1. **Écris l'image** sur la clé avec [balenaEtcher](https://etcher.balena.io), ou Rufus en mode « Image DD ».
2. **Passe en mode développeur** : Chromebook éteint, maintiens `Échap` + `⟳` et appuie sur le bouton d'alimentation, puis `Ctrl+D` et
   confirme. Cela efface les données de ChromeOS. Un Chromebook géré par une école ou une entreprise peut l'interdire.
3. **Autorise le démarrage USB.** Dans ChromeOS : `Ctrl+Alt+F2` (la touche `→` ou `⟳`), connecte-toi avec `chronos`, puis
   ```
   sudo crossystem dev_boot_usb=1
   ```
4. **Branche la clé, redémarre** et appuie sur `Ctrl+U` à l'écran de ChromeOS.
5. L'installateur s'ouvre tout seul. Choisis le disque, ton compte, puis **KDE Plasma** (complet) ou **XFCE** (léger).
   Seul le bureau choisi est installé.
6. À la fin, éteins, retire la clé, rallume.

## Démarrer

À l'écran de ChromeOS : `Ctrl+D` pour le stockage interne, `Ctrl+U` pour un disque USB, ou attends 30 secondes.

> **N'appuie ni sur Espace ni sur Entrée à cet écran** : cela quitte le mode développeur, et Permux ne démarre plus.

Cette attente peut être raccourcie, avec un petit risque : [flags GBB](gbb-flags.md).

**Pour éteindre** : le menu, puis « Éteindre », ou une pression brève sur le bouton d'alimentation. Dans la session, KDE demande alors quoi faire ; à
l'écran de connexion, le Chromebook s'éteint tout de suite. Ouvrir l'écran le rallume, comme sous ChromeOS.

## Mettre à jour

Permux cherche les mises à jour à l'ouverture de la session, puis toutes les 2 heures. S'il y en a, une notification apparaît :
clique sur **Update!**. Dans un terminal, c'est `permux update`.

Tout arrive par là : Debian, Brave, les réglages de Permux et le kernel. Un nouveau kernel est d'abord **à l'essai pour un
démarrage**. S'il marche, il est gardé au bout d'une minute d'utilisation. Sinon, redémarre : l'ancien revient tout seul.

Pour ne plus avoir de notification : réglages du système, démarrage automatique, décoche « Permux updates ».

## Les commandes

| Commande | Pour |
|---|---|
| `permux info` | résumé : kernel, graphismes, écran, batterie |
| `permux update` | tout mettre à jour |
| `permux battery` | charge, consommation, usure |
| `permux battery limit 80` | arrêter la charge à 80 %, pour user moins la batterie |
| `permux battery light 60` | éteindre la lumière du clavier après 60 secondes |
| `permux power saver`, `balanced`, `performance` | durer longtemps, équilibré, jeux |
| `permux desktop add xfce` | ajouter l'autre bureau |
| `permux trackpad` | réglages du pavé tactile |
| `permux sound` | sorties audio, test, relancer le son |
| `permux kernel` | kernels installés, essai, retour en arrière |
| `permux report` | écrire un rapport à joindre à une demande d'aide |

`permux <commande> help` donne les détails.

## Veille

Ferme l'écran, ou choisis « Mettre en veille » dans le menu. Pour réveiller : ouvre l'écran, ou appuie sur une touche ou sur le bouton
d'alimentation. Toucher le pavé tactile ne réveille pas, exprès : dans un sac, le Chromebook se rallumerait tout seul.

Avec KDE, le Chromebook s'endort aussi tout seul après 10 minutes sans rien toucher, 15 minutes s'il est branché. Une vidéo en cours l'en empêche. Pour
changer ce délai, par exemple pendant un long téléchargement : **Configuration du système**, puis **Gestion de l'énergie**.

La veille n'existe que sur le stockage interne : un disque USB peut ne pas être revenu à temps au réveil.

## Batterie

- Laisse le profil sur `balanced`. `saver` fait durer plus longtemps, `performance` sert pour les jeux.
- L'écran consomme plus que tout le reste : baisser la luminosité est ce qui aide le plus.
- La lumière du clavier s'éteint après 30 secondes sans y toucher, et revient dès que tu touches une touche ou le pavé. Pour changer ce délai :
  `permux battery light 60`, ou `permux battery light always` pour la laisser allumée.
- Toujours branché ? `permux battery limit 80`.

## Jeux : OpenGL et Vulkan

- **OpenGL marche.** Choisis-le quand un jeu propose les deux. Écran noir après une mise à jour ? Éteins en gardant le bouton appuyé et
  rallume : le pilote de Debian revient tout seul. Pour y revenir toi-même : `permux opengl off`.
- **Vulkan est expérimental.** Il marche dans nos essais, mais un jeu peut mal s'afficher ou se fermer. Les jeux Windows qui ont
  besoin de DXVK ne marchent pas avec cette puce. Pour l'enlever : `sudo apt remove permux-vulkan`.

### Blender

Prends Blender 4.5 ou plus récent, dans `/opt/blender` : la carte graphique le dessine. Le 4.3 de Debian est dessiné par le processeur, donc lent.

- La grille du sol est cachée au départ : ses longues lignes divisent la vitesse par quatre. Pour la voir : **Overlays**, **Floor**.
- N'utilise pas **EEVEE** ni l'aperçu des matériaux : Blender se ferme. Reste sur **Solid** et sur **Cycles**, ou lance `BLENDER_CPU=1 blender`.

### Minecraft

En plein écran, la puce graphique n'a pas la force de dessiner tous les pixels : 17 à 20 images par seconde. Le mod **RenderScale** dessine
le jeu plus petit puis l'agrandit, et les menus restent nets : 60 images par seconde sur place, 28 à 59 pendant que du terrain nouveau se charge.

1. Dans Prism Launcher : clic droit sur l'instance, **Modifier**, **Mods**, **Télécharger des mods**, cherche `RenderScale` et installe-le.
2. Dans le jeu, options graphiques, page **RenderScale** : **Scale factor** à 60 %.
3. Au même endroit : **VSync** désactivée, et 60 images par seconde au maximum.

Reste sur le rendu **OpenGL** : Minecraft demande à Vulkan deux fonctions que notre pilote n'a pas.

## Applications Android (Waydroid)

Android tourne dans une fenêtre du bureau. Il faut **KDE** : XFCE n'est pas sous Wayland. Le kernel doit être `-permux6` ou plus récent (`permux info`).

1. Dans un terminal : `sudo apt install -t trixie-backports waydroid`
2. Ouvre **Waydroid** dans le menu. À **Android Type**, choisis « Android with Google Apps » pour avoir le Play Store, sinon « Minimal Android ».
   Clique sur **Download** : 1 à 1,5 Go.
3. Quand c'est fini, clique sur **Done** : Android s'ouvre. Le premier démarrage est le plus long.

- Le Play Store demande d'abord de déclarer l'appareil à Google : [les étapes](https://docs.waydro.id/faq/google-play-certification).
- Pour l'arrêter : clic droit sur Waydroid dans le menu, **Stop Waydroid**.
- Un jeu peut refuser de se lancer parce qu'il reconnaît Waydroid. On ne peut rien promettre pour Roblox.

## En cas de problème

| Problème | Solution |
|---|---|
| Écran noir après une mise à jour | Maintiens le bouton d'alimentation, rallume : l'ancien kernel revient |
| Permux démarre mal | `sudo permux kernel fallback`, puis redémarre : kernel de ChromeOS, sans carte graphique ni son, pour réparer |
| Plus de son | `permux sound restart` |
| Le pavé tactile ne répond plus | `permux trackpad restart` |
| Autre chose | `permux report`, puis ouvre un ticket avec le fichier |

**Revenir à ChromeOS** : démarre avec la clé de récupération (`Échap` + `⟳` + bouton d'alimentation) et suis les étapes. Tout est effacé.