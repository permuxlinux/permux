# Dépôts de https://github.com/permuxlinux

Tous publics. Le projet tient dans un seul dépôt, plus l'organisation et le site.

| Dépôt | Description | Contenu |
|---|---|---|
| `permux` | Debian 13 with a custom kernel and GPU drivers for the ASUS Chromebook CM14 / CM1406 (MediaTek MT8189) | le projet : kernel, pilotes, réglages, installateur, scripts, docs |
| `.github` | Organisation profile | `profile/README.md`, la page d'accueil de l'organisation |
| `releases` | Releases for the Permux Linux. | le README et les « Releases » : l'image de l'installateur (`permux-installer.img.xz`) à télécharger |
| `website` | The website for the Permux Linux Project | le site (l'utilisateur s'en occupe) |
| `wiki` | Documentation and notes | le wiki |

**Images et kernel** : l'image est jointe à la Release du dépôt `releases` (`v-1.0.0-publicbeta.1`, « Installer Beta 1.0.0 »), pas
versionnée dans un dépôt git : GitHub refuse les fichiers de plus de 100 Mo dans un dépôt, et accepte jusqu'à 2 Go par fichier joint à une Release.
`permux-installer.img.xz` fait 1,81 Go (1 941 383 076 octets) : il passe. L'image brute `permux-installer.img` fait 8,5 Go : ne pas la
mettre sur GitHub. Le kernel et les paquets sont servis par APT (`apt.permux.qd.je`).

**Ce qui n'est pas publié** (voir `.gitignore`) : `downloads/`, `images/`, `release/`, `repo/`, `refs/` (travail d'autres personnes), `utils/`
(image de récupération de Google), `tools/config.env` (réglages privés), les caches Python.

**Réglages privés** : copier `tools/config.env.example` en `tools/config.env`, puis y mettre l'adresse et le mot de passe du Chromebook (`CB`,
`CB_USER`, `CB_PASS`) et du serveur APT (`SERVER_HOST`, `SERVER_USER`, `SERVER_PASS`, `SERVER_FOLDER`). Ce fichier est ignoré par git et ne doit
jamais être envoyé.

**Avant de construire depuis un clone** : `refs/lenovo-slim3-chromebook-omarchy` n'est pas dans le dépôt ; cloner
`https://github.com/zoan37/lenovo-slim3-chromebook-omarchy` dedans, à la version utilisée.

**Licences** : GPL-2.0 pour `kernel/`, GPL-2.0 OR MIT pour `kernel/dts`, MIT pour `mesa/`, celles d'origine pour le code repris de Velvet et
Omarchy. Le firmware vidéo garde la licence de MediaTek, et son pilote est sous GPL-3.0 ou plus récente (`packaging/firmware/copyright`).
Pour nos propres outils, à choisir par l'utilisateur : GPL-3.0 (conseillée) ou MIT.
