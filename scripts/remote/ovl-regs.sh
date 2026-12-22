# Read-only: overlay registers of the active display while the cursor plane is on, and the time of the GPU fault.
export LC_ALL=C
r() { busybox devmem $(printf '0x%x' $((0x14002000 + $1))) 32; }
for o in 0x000:STA 0x004:INTEN 0x008:INTSTA 0x00c:EN 0x020:ROI 0x024:DATAPATH 0x028:BGCLR 0x02c:SRC_CON 0x2d0:CLRFMT_EXT 0x1f4:FLOW 0x240:ADDCON 0x244:OUTCON; do echo "${o#*:} $(r ${o%:*})"; done
for l in 0 3; do echo "L$l con=$(r $((0x30+0x20*l))) size=$(r $((0x38+0x20*l))) off=$(r $((0x3c+0x20*l))) pitch=$(r $((0x44+0x20*l))) pmsb=$(r $((0x2f0+0x4*l))) rdma=$(r $((0xc0+0x20*l))) gmc=$(r $((0xc8+0x20*l))) addr=$(r $((0xf40+0x20*l))) dbg=$(r $((0x24c+0x4*l)))"; done
sleep 0.5; echo "INTSTA $(r 0x008) L3 off=$(r $((0x3c+0x60)))"
echo "### atomic"; awk '/^plane\[55\]/{p=1} p{print} /^crtc/{exit}' /sys/kernel/debug/dri/*mediatek*/state | grep -E 'fb=|format|modifier|dma_addr|crtc-pos|pitch|blend|alpha|zpos'
grep -E 'gce|mailbox|ovl|rdma|dvo|mtk-iommu|iommu' /proc/interrupts | awk '{s=0;for(i=2;i<=9;i++)s+=$i;print s,$(NF-1),$NF}'
echo "### gpu"; journalctl -k -b --no-pager -o short-monotonic | grep -iE 'fault|sched timeout' | cut -c1-200
journalctl -b --no-pager -o short-monotonic | grep -iE 'plasmashell.*(start|error)|Started plasma|Reached target plasma' | cut -c1-140 | head
u() { sudo -u linux env XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus HOME=/home/linux "$@"; }
u qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.loadedEffects | paste -s; cat /home/linux/.config/kwinrc /home/linux/.config/kdeglobals 2>/dev/null | head -40
