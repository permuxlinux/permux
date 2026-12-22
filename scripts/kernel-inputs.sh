#!/bin/bash
# Fingerprint of everything that makes the kernel packages, and the number (-permuxN) that goes with it.
#   kernel-inputs.sh          prints the fingerprint
#   kernel-inputs.sh number   the number of the newest kernel in repo/ when it has this fingerprint, else the next one
# A kernel that has left this PC never changes: two kernels with one name would share their modules.
set -euo pipefail
export LC_ALL=C
here=$(cd "$(dirname "$0")/.." && pwd); WORK=${WORK:-$HOME/cm1406}; pool=${REPO_DIR:-$here/repo}/pool/main
cd "$here"
inputs=$( { git -C "$WORK/linux-next" rev-parse "HEAD^{tree}"
  sha256sum refs/lenovo-slim3-chromebook-omarchy/scripts/mainline-config.sh scripts/{build-mainline,package-kernel,make-tarkin-dtbs}.sh
  find kernel -type f ! -name '*.md' | sort | xargs -d '\n' sha256sum; } | sha256sum | cut -c1-16)
[ "${1:-}" = number ] || { echo "$inputs"; exit; }
last=$({ ls "$pool"/linux-image-permux_*.deb 2>/dev/null || true; } | sort -V | tail -1)
[ -n "$last" ] || { echo 1; exit; }
n=$(sed 's/.*-\([0-9]*\)_all\.deb$/\1/' <<< "$last")
[ "$(dpkg-deb -f "$last" Permux-Content)" = "$inputs" ] && echo "$n" || echo $((n + 1))
