#!/bin/bash
# Applies the posted MT8189 series and quigon's patches (kernel/patches/quigon.series) to linux-next, one commit each.
# patch-mainline.sh          on a fresh tree; stops at the first patch that does not apply and names it
# patch-mainline.sh --add    only the patches that the current tree lacks; all or nothing
set -euo pipefail

here=$(cd "$(dirname "$0")/.." && pwd)
WORK=${WORK:-$HOME/cm1406}
P=$here/refs/lenovo-slim3-chromebook-omarchy/port/quigon
export GIT_AUTHOR_NAME=cm1406 GIT_AUTHOR_EMAIL=cm1406@localhost GIT_COMMITTER_NAME=cm1406 GIT_COMMITTER_EMAIL=cm1406@localhost
cd "$WORK/linux-next"
git config core.fileMode true

if [ "${1:-}" = --add ]; then
  # Our own patches are not committed: build-mainline.sh puts them back
  git checkout -q -- .
  start=$(git rev-parse HEAD)
else
  git am --abort 2>/dev/null || true
  git checkout -qf -B cm1406 next-20261008
  git clean -fdq
  for id in 1158200 1172898; do
    git am -q --3way "$WORK/series/$id.mbox" || { echo "FAILED series $id"; git am --show-current-patch=diff | head -20; exit 1; }
    echo "ok series $id"
  done
  cp "$P"/mainline/*.dts "$P"/mainline/*.dtsi "$P"/mainline/mt8189-pinfunc.h arch/arm64/boot/dts/mediatek/
  git add -A; git commit -qm 'quigon device trees'
  start=
fi

git log --format=%s next-20261008..HEAD > "$WORK/applied.txt"
while read -r p; do
  case $p in ''|\#*) continue ;; esac
  if grep -qxF "$p" "$WORK/applied.txt"; then echo "already $p"; continue; fi
  # The board files were copied in their final state above.
  if git apply --index --whitespace=nowarn --exclude='arch/arm64/boot/dts/mediatek/mt8189-quigon*' "$P/patches/$p" 2> "$WORK/apply.log"; then
    git commit -q --allow-empty -m "$p"; echo "ok $p"
  else
    echo "FAILED $p"; head -30 "$WORK/apply.log"; [ -z "$start" ] || git reset -q --hard "$start"; exit 1
  fi
done < "$here/kernel/patches/quigon.series"
