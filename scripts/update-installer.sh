#!/bin/bash
# Puts the current installer in the finished image, without building it again. Run as root with WORK set.
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd); export WORK=${WORK:?set WORK}
. "$here/scripts/image-lib.sh"
open_image "$WORK/cm1406-permux.img"
for f in permux-install permux-installer-gui; do install -Dm 755 "$here/installer/$f" "$m/usr/lib/permux/installer/$f"; done
close_image
bash "$here/scripts/verify-image.sh" | grep -v ^PASS
