#!/bin/bash
# Read-only: what the current kernel tree, config and ChromeOS root offer for hardware video decoding.
W=${WORK:-$HOME/cm1406}; cd "$W/linux-next"
echo "##### config"; grep -E 'VCODEC|MTK_SCP|RPMSG|MTK_CMDQ|MTK_MDP|MT8189.*(VDEC|VCODEC|VENC)|MTK_IOMMU|REMOTEPROC' "$W/build/.config"
echo "##### mt8189 in code"; grep -rlE 'mt8189' drivers/media drivers/remoteproc drivers/mailbox drivers/clk/mediatek drivers/iommu drivers/memory
echo "##### dts includes"; cat arch/arm64/boot/dts/mediatek/mt8189-tarkin.dtsi | grep -n include
echo "##### git"; git log --oneline | head -40; git status --short | head -30
echo "##### firmware in ChromeOS"; ls -l "$W/recovery" | head -40
debugfs -R 'ls -l /lib/firmware/mediatek/mt8189' "$W/recovery/root-a.img" 2>&1 | head
