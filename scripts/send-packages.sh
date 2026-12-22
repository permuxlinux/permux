#!/bin/bash
# Copies the newest .deb files of repo/ (or REPO_DIR) to /var/tmp/permux-debs on the Chromebook, for tests before publishing.
set -euo pipefail
export LC_ALL=C
here=$(cd "$(dirname "$0")/.." && pwd)
[ ! -f "$here/tools/config.env" ] || . "$here/tools/config.env"
CB=${CB:?Set CB in tools/config.env or the environment}
export CB_PASS=${CB_PASS:?Set CB_PASS in tools/config.env or the environment} SSH_ASKPASS_REQUIRE=force
ask=$(mktemp); trap 'rm -f "$ask"' EXIT; printf '#!/bin/sh\necho "$CB_PASS"\n' > "$ask"; chmod 700 "$ask"; export SSH_ASKPASS=$ask
pool=${REPO_DIR:-$here/repo}/pool/main; cd "$pool"
# Each kernel is a package of its own: only the one that the newest linux-image-permux asks for
k=$(dpkg-deb -f "$(ls linux-image-permux_*.deb | sort -V | tail -1)" Depends | grep -oE 'linux-image-[^ ,]+' | head -1); k=${k#linux-image-}
mapfile -t debs < <(ls ./*.deb | grep -vE '^\./linux-(image|headers)-[0-9]' | sort -V | awk -F_ '{last[$1]=$0} END {for (p in last) print last[p]}' | sort; ls ./linux-{image,headers}-"$k"_*.deb)
tar -cf - "${debs[@]}" | ssh -o StrictHostKeyChecking=accept-new -o ConnectTimeout=10 -o PubkeyAuthentication=no "${CB_USER:-linux}@$CB" \
  'rm -rf /var/tmp/permux-debs; mkdir /var/tmp/permux-debs; export LC_ALL=C; tar -C /var/tmp/permux-debs -xf -; cd /var/tmp/permux-debs; sha256sum *.deb' > /tmp/sent.sum
(sha256sum "${debs[@]#./}" | sort -k2) | diff - <(sort -k2 /tmp/sent.sum) && echo "sent and verified: ${#debs[@]} packages"
