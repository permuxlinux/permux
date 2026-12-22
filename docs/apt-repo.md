# APT repository

`https://apt.permux.qd.je`: static files, served by NGINX in Docker on the Raspberry Pi, through a Cloudflare tunnel.
Every installed Permux has it (`permux-archive`), next to the repositories of Debian and Brave.

## Publishing an update

```
tools/permux release        # kernel when it changed + packages + repo/. Version numbers go up by themselves
tools/permux send kernel    # try it on a real Chromebook first
tools/permux upload         # asks for host, user, password and folder; Enter keeps the proposed value
```

`upload` (`tools/upload_finish.sh`) sends `repo/` to `incoming/` on the server, then runs `permux-sign.py publish` there, which:

1. checks every file against the index;
2. refuses a package that is already published with another content (machines and proxies may have the old one: raise the version);
3. signs the index, checks the signature with the program apt uses, then replaces the published files, index last.

An update reaches the Chromebooks within two hours: a notification offers it, or `permux update`.
A new kernel starts once on trial and is kept by itself after a minute of use, otherwise the previous one comes back.

## The key

- Only the server has the private key and its password, in a private folder outside this repository. Never copy them here.
- Public key: `packaging/permux-archive-keyring.asc`, CRYPTDEV <me@eletrix.fr>, installed by `permux-archive`.
- **Installed machines accept this key only.** If the server dies without a copy of the key, every machine has to be given a new one by
  hand. `permux-sign.py backup` writes a copy to move elsewhere, with the password.

## The server

`$SERVER_FOLDER` on the server (for example `/home/$SERVER_USER/permux/`), from `packaging/server/`:

| File | For |
|---|---|
| `docker-compose.yml`, `nginx.conf` | web server on `127.0.0.1:59417`, which the tunnel forwards |
| `permux-sign.py` | `key`, `publish`, `check`, `backup` |
| `repo/` | what is published |
| `incoming/` | what `upload` has just sent; gone after publishing |

First installation, on another server:

```
mkdir -p "$SERVER_FOLDER/repo" && cd "$SERVER_FOLDER"     # copy the three files here
sudo docker compose up -d
python3 permux-sign.py key          # needs gpg. Put the public key it prints in packaging/permux-archive-keyring.asc
```

Then add `apt.permux.qd.je` → `http://localhost:59417` to the tunnel.

## Checks

```
tools/permux test-repo              # repo/, before publishing, in a throwaway Debian
tools/permux test-repo online       # the published one, with its signature
python3 permux-sign.py check        # on the server
```

A proxy must not keep `dists/`: NGINX says so (`no-cache`), and `Acquire-By-Hash` makes apt ask for each index by its checksum.

The page of https://apt.permux.qd.je is `repo/index.html`. The user made it: builds keep it, and `tools/permux upload` publishes it. Never replace it.
