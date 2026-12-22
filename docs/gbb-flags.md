# Flags GBB du CM1406 : guide sans risque inutile

> **N'ouvre pas le Chromebook.** Il n'y a pas de vis de protection à chercher : sur les modèles à puce Ti50, tout se fait par
> commandes, depuis ChromeOS.

**Pas encore testé sur un CM1406.** Ce guide suit la documentation de Google et de MrChromebox (liens en bas).

## En as-tu besoin ?

Non, pas pour installer ou utiliser Permux. C'est un confort et une sécurité en plus.

| | Sans les flags | Avec les flags `0x19` |
|---|---|---|
| Démarrer Permux | Oui | Oui |
| Attente au démarrage | Environ 30 s, ou Ctrl+D / Ctrl+U | Environ 2 s |
| Quelqu'un appuie sur la mauvaise touche et quitte le mode développeur | Il faut le réactiver | Impossible |
| Risque pendant l'opération | Aucun | Faible, mais une erreur peut bloquer le Chromebook |

`0x19` = écran court (`0x1`) + mode développeur forcé (`0x8`) + démarrage USB forcé (`0x10`).

## Les 3 règles

1. **Fais-le avant d'installer Permux sur le stockage interne** : il faut ChromeOS pour ces commandes.
2. **Respecte l'ordre.** `AllowUnverifiedRo:always` passe avant toute écriture. Sinon la puce refuse de démarrer.
3. **N'écris jamais le firmware entier.** On ne change que les flags. N'utilise pas « Full ROM » ni un fichier trouvé sur internet.

## Avant de commencer

- Chargeur branché, batterie à plus de 50 %.
- Une clé de récupération ChromeOS prête (extension « Utilitaire de récupération Chromebook »).
- Une deuxième clé USB pour la sauvegarde du firmware.
- Tes fichiers de ChromeOS sauvegardés : **l'étape 2 les efface.**
- Un Chromebook personnel : s'il est géré par une école ou une entreprise, ça ne marchera pas.

## Étape 1 : vérifier la puce

Dans ChromeOS, ouvre `chrome://system` et cherche `tpm_version`.

- `GSC_VERSION_TI50` : continue.
- Autre chose : **arrête-toi**, ce guide ne convient pas.

## Étape 2 : ouvrir l'accès (CCD)

1. En mode développeur, à l'écran de connexion, appuie sur `Ctrl+Alt+F2` (la touche → ou ⟳ selon le clavier).
2. Connecte-toi avec `chronos`, sans mot de passe.
3. Lance :
   ```
   sudo gsctool -a -o
   ```
4. `Press PP button now!` : appuie **brièvement** sur le bouton d'alimentation.
   `Another press will be required!` : **n'appuie pas**, attends. Cela dure jusqu'à 5 minutes.
5. Le Chromebook redémarre et **quitte le mode développeur : c'est normal**. Réactive-le, puis reviens à l'étape 2.2.

## Étape 3 : désactiver la vérification, puis la protection

Dans cet ordre, en appuyant sur le bouton d'alimentation quand c'est demandé :

```
sudo gsctool -a -I AllowUnverifiedRo:always
sudo gsctool -a -I
```

Dans la liste affichée, `AllowUnverifiedRo` doit être sur `Always`. **Si ce n'est pas le cas, arrête-toi ici** : rien n'a été modifié
dans le firmware. Si c'est bon :

```
sudo gsctool -a -w disable
```

À partir d'ici, n'éteins pas le Chromebook avant la fin.

## Étape 4 : sauvegarder le firmware

```
cd /tmp
sudo flashrom -r bios.bin
sudo futility gbb --get --flags bios.bin
ls -l bios.bin
```

Copie `bios.bin` sur la clé USB et garde-le : il sert à réparer ce Chromebook, et seulement celui-ci.
Si la lecture affiche une erreur, arrête-toi.

## Étape 5 : écrire les flags

```
sudo futility gbb --set --flash --flags=0x19
sudo futility gbb --get --flash --flags
```

La deuxième commande doit afficher `0x00000019`.

- Une erreur de protection en écriture veut dire que rien n'a changé. Note le message et arrête-toi.
- Une autre erreur : **n'éteins pas**, note le message et demande de l'aide.

## Étape 6 : remettre la protection

```
sudo gsctool -a -w enable
sudo reboot
```

Laisse `AllowUnverifiedRo` sur `Always` : la vérification d'origine refuserait tes nouveaux flags.
L'écran de démarrage doit maintenant être bien plus court.

## S'il ne démarre plus

**Écran noir juste après l'opération** : la puce bloque sûrement le démarrage. Sans clé USB ni outil :

1. Maintiens le bouton d'alimentation.
2. Appuie deux fois sur ⟳ (Actualiser).
3. Relâche le bouton d'alimentation.
4. **Refais les étapes 1 à 3 une deuxième fois.**

La vérification est alors coupée pendant 15 minutes. Profites-en pour refaire l'étape 3.

**« ChromeOS est absent ou endommagé »** : le firmware va bien. Utilise la clé de récupération.

**Toujours rien** : le firmware est abîmé. Il faut un câble de débogage SuzyQ ou un programmateur externe, avec ton `bios.bin`.

## Sources

- [Google : Read-only firmware unlock on 2023+ devices](https://www.chromium.org/chromium-os/developer-library/guides/device/ro-firmware-unlock/)
- [MrChromebox : Disabling Firmware Write Protection](https://docs.mrchromebox.tech/docs/firmware/wp/disabling.html)
- Velvet OS : `setting_gbb_flags.md`
