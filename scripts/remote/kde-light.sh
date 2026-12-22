# Lighter Plasma for the user session: 100 % scale, no blur/contrast, shorter animations. Undo in System Settings.
export LC_ALL=C.UTF-8
u() { sudo -u linux env XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus WAYLAND_DISPLAY=wayland-0 HOME=/home/linux LC_ALL=C.UTF-8 "$@"; }
u kwriteconfig6 --file kwinrc --group Plugins --key blurEnabled false
u kwriteconfig6 --file kwinrc --group Plugins --key contrastEnabled false
u kwriteconfig6 --file kdeglobals --group KDE --key AnimationDurationFactor 0.5
u qdbus6 org.kde.KWin /KWin reconfigure
out=$(u kscreen-doctor -o 2>/dev/null | sed 's/\x1b\[[0-9;]*m//g' | grep -oE 'Output: *[0-9]+ [^ ]+' | awk '{print $3}'); echo "output $out"
u kscreen-doctor "output.$out.scale.1"; u kscreen-doctor -o | sed 's/\x1b\[[0-9;]*m//g' | grep -i scale
u qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.loadedEffects | paste -s
ls /usr/bin/labwc /usr/bin/startxfce4 /usr/bin/cinnamon-session 2>&1; cat /usr/share/wayland-sessions/xfce-wayland.desktop | grep Exec; apt-cache policy cinnamon labwc | grep -E '^[a-z]|Candidate'
