#!/bin/bash
# Fetches the kernel tree and posted series the quigon port is based on (see plan.md).
set -euo pipefail

WORK=${WORK:-$HOME/cm1406}
mkdir -p "$WORK/series"
cd "$WORK"

if [ ! -d linux-next/.git ]; then
  git clone --depth 1 --branch next-20261008 \
    https://git.kernel.org/pub/scm/linux/kernel/git/next/linux-next.git linux-next
fi
git -C linux-next log -1 --format='%H %s'

# 1158200: MT8189 clocks v6, 1172898: Genio 520/720 EVK v3 (brings mt8189.dtsi)
for id in 1158200 1172898; do
  curl -sSfL --retry 3 -o "series/$id.mbox" "https://patchwork.kernel.org/series/$id/mbox/"
  echo "series $id: $(grep -c '^Subject:' "series/$id.mbox") patches"
  grep -A1 '^Subject:' "series/$id.mbox" | grep -v '^--' | head -8
done
