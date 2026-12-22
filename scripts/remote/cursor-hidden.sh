# Read-only: cursor plane, registers, content of the cursor image and memory faults.
export LC_ALL=C
st=$(ls /sys/kernel/debug/dri/*mediatek*/state | head -1)
awk '/^plane\[55\]/{p=1} p{print} /^crtc/{exit}' $st | grep -E 'crtc=|fb=|format|modifier|dma_addr|pitch|crtc-pos|src-pos|size='
r() { busybox devmem $(printf '0x%x' $((0x14002000 + $1))) 32; }
echo "SRC_CON=$(r 0x2c) CLRFMT=$(r 0x2d0) STA=$(r 0) INTSTA=$(r 8)"
for l in 0 3; do echo "L$l con=$(r $((0x30+0x20*l))) size=$(r $((0x38+0x20*l))) off=$(r $((0x3c+0x20*l))) pitch=$(r $((0x44+0x20*l))) rdma=$(r $((0xc0+0x20*l))) addr=$(r $((0xf40+0x20*l))) dbg=$(r $((0x24c+0x4*l)))"; done
cat /run/touch-log | tail -8
journalctl -k -b --no-pager -o short-monotonic | grep -iE 'iommu|fault|cmdq|mbox|larb|ovl' | cut -c1-170 | tail -12
grep -E 'iommu|ovl|1e98' /proc/interrupts
u() { sudo -u linux env XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus LC_ALL=C.UTF-8 "$@"; }
u qdbus6 org.kde.KWin /org/kde/KWin org.kde.KWin.TabletModeManager.tabletMode; u qdbus6 org.kde.KWin /org/kde/KWin org.kde.KWin.TabletModeManager.tabletModeAvailable
u qdbus6 org.kde.KWin /KWin org.kde.KWin.supportInformation | grep -iE 'cursor|tablet|theme' | head
cat /home/linux/.config/kcminputrc 2>/dev/null; ls /usr/share/icons | paste -s
u qdbus6 org.kde.KWin /Effects org.freedesktop.DBus.Properties.Get org.kde.kwin.Effects activeEffects | paste -s
