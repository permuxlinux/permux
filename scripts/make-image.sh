#!/bin/bash
# Builds and checks the installation image, then tries the installer twice on fake disks. Run as root with WORK set.
# REBASE=yes   also rebuild the desktop image (slow: downloads and installs KDE)
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd); s=$here/scripts
[ -f "$WORK/cm1406-desktop.img" ] && [ "${REBASE:-}" != yes ] || bash "$s/build-desktop-image.sh"
bash "$s/build-image.sh"
bash "$s/verify-image.sh"
bash "$here/installer/test-install.sh"
bash "$here/installer/test-gui.sh"
echo "IMAGE OK: $WORK/cm1406-permux.img"
