#!/bin/bash
# Sends the finished repository (repo/) to the web server, which signs and publishes it: from then on "apt upgrade" offers it
# to everyone. Asks for the server, the user, the password and the folder. Enter keeps the value in brackets.
# Without questions:  SERVER_HOST=... SERVER_USER=... SERVER_PASS=... SERVER_FOLDER=... tools/upload_finish.sh --yes
set -euo pipefail
export LC_ALL=C
here=$(cd "$(dirname "$0")/.." && pwd); repo=$here/repo; yes=${1:-}
[ ! -f "$here/tools/config.env" ] || . "$here/tools/config.env"
url=${APT_URL:-https://apt.permux.qd.je} suite=trixie
die() { echo "$*" >&2; exit 1; }
[ -s "$repo/dists/$suite/Release" ] || die "repo/ is empty: run tools/permux release first."

ask() { # variable, question, default
  local v=
  [ "$yes" = --yes ] || read -rp "$2 [$3]: " v
  printf -v "$1" '%s' "${v:-$3}"
}
ask SERVER_HOST "Server" "${SERVER_HOST:-}"
ask SERVER_USER "User" "${SERVER_USER:-$(id -un)}"
if [ -z "${SERVER_PASS:-}" ] && [ "$yes" != --yes ]; then read -rsp "Password (empty: use the SSH key): " SERVER_PASS; echo; fi
ask SERVER_FOLDER "Folder" "${SERVER_FOLDER:-/home/$SERVER_USER/permux}"

tmp=$(mktemp -d); trap 'ssh -o ControlPath="$tmp/c" -O exit "$SERVER_HOST" 2>/dev/null; rm -rf "$tmp"' EXIT
# One connection for everything, so the password is used once. It is never written to a file.
opts=(-o ControlMaster=auto -o ControlPath="$tmp/c" -o ControlPersist=120 -o ConnectTimeout=10 -o StrictHostKeyChecking=accept-new)
if [ -n "${SERVER_PASS:-}" ]; then
  export SERVER_PASS SSH_ASKPASS=$tmp/ask SSH_ASKPASS_REQUIRE=force
  # shellcheck disable=SC2016
  printf '#!/bin/sh\necho "$SERVER_PASS"\n' > "$tmp/ask"; chmod 700 "$tmp/ask"
  opts+=(-o PubkeyAuthentication=no -o NumberOfPasswordPrompts=1)
fi
on() { ssh "${opts[@]}" "$SERVER_USER@$SERVER_HOST" "$@"; }
on "mkdir -p '$SERVER_FOLDER/incoming'" || die "Cannot connect to $SERVER_USER@$SERVER_HOST."
on "test -f '$SERVER_FOLDER/permux-sign.py'" || die "This server is not ready: see docs/apt-repo.md, first installation."

echo "Checking..."
(cd "$repo" && awk '/^Filename:/{f=$2} /^SHA256:/{print $2"  "f}' "dists/$suite/main/binary-arm64/Packages" | sha256sum --quiet -c) || die "repo/ does not match its index: run tools/permux release."
echo "Sending..."
# What is already published is copied on the server instead of being sent again
rsync -e "ssh ${opts[*]}" --recursive --links --times --chmod=D755,F644 --delete --info=progress2 --copy-dest="$SERVER_FOLDER/repo" \
  "$repo/" "$SERVER_USER@$SERVER_HOST:$SERVER_FOLDER/incoming/"
# It checks every file, refuses a published package that has changed without a new version, signs, and replaces the index last
on "python3 '$SERVER_FOLDER/permux-sign.py' publish"

want=$(on "sha256sum < '$SERVER_FOLDER/repo/dists/$suite/InRelease'")
port=$(on "sed -n 's/.*127.0.0.1:\([0-9]*\):80.*/\1/p' '$SERVER_FOLDER/docker-compose.yml' 2>/dev/null" || true)
[ -n "$port" ] && [ "$(on "curl -fsS -m 10 http://127.0.0.1:$port/dists/$suite/InRelease" | sha256sum)" = "$want" ] \
  && echo "OK   the web server has the new version" || echo "BAD  the web server does not answer: see docs/apt-repo.md, first installation"
[ "$(curl -fsS -m 15 "$url/dists/$suite/InRelease" 2>/dev/null | sha256sum)" = "$want" ] \
  && echo "OK   $url has the new version" || { echo "BAD  $url does not give the new version: check the tunnel"; exit 1; }