#!/bin/bash
# Runs a local script as root on the Chromebook over SSH.
# Usage: cb.sh <script> [arguments]        CB=address, CB_USER=login, CB_PASS=password
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
[ ! -f "$here/tools/config.env" ] || . "$here/tools/config.env"
CB=${CB:?Set CB in tools/config.env or the environment}
export CB_PASS=${CB_PASS:?Set CB_PASS in tools/config.env or the environment}
ask=$(mktemp); trap 'rm -f "$ask"' EXIT
printf '#!/bin/sh\necho "$CB_PASS"\n' > "$ask"; chmod 700 "$ask"
export SSH_ASKPASS=$ask SSH_ASKPASS_REQUIRE=force
args=; [ $# -lt 2 ] || args=$(printf ' %q' "${@:2}")
{ echo "$CB_PASS"; cat "$1"; } | ssh -o StrictHostKeyChecking=accept-new -o ConnectTimeout=10 -o PubkeyAuthentication=no \
  "${CB_USER:-linux}@$CB" "IFS= read -r p; t=\$(mktemp); cat > \"\$t\"; echo \"\$p\" | sudo -S -p '' bash \"\$t\"$args; r=\$?; rm -f \"\$t\"; exit \$r"