export LC_ALL=C
cd /usr/share/alsa/ucm2
ls conf.d | grep -iE 'mt81|rt5650|mtk'
find . -iname '*rt5650*' -o -iname '*mt8186*' | head -20
for f in MediaTek/mtk-rt5650/*.conf conf.d/mt8195*/*.conf; do [ -f "$f" ] && { echo "== $f"; cat "$f"; }; done
cat /etc/modprobe.d/*nau* /etc/modprobe.d/*black* 2>/dev/null; grep -rl nau8825 /etc/modprobe.d
cat /etc/X11/xorg.conf.d/11-modesetting.conf
