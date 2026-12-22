# F1 to F12 with Alt or Ctrl.
set -e; export LC_ALL=C DEBIAN_FRONTEND=noninteractive
apt-get -q -y --no-install-recommends install keyd | tail -1
mkdir -p /etc/keyd; cat > /etc/keyd/default.conf <<'EOF'
# The top row sends ChromeOS keys. Held with Alt or Ctrl it sends F1 to F12 instead, alone it is unchanged.
[ids]
*

[alt]
back = A-f1
refresh = A-f2
zoom = A-f3
scale = A-f4
sysrq = A-f5
brightnessdown = A-f6
brightnessup = A-f7
kbdillumtoggle = A-f8
micmute = A-f9
mute = A-f10
volumedown = A-f11
volumeup = A-f12

[control]
back = C-f1
refresh = C-f2
zoom = C-f3
scale = C-f4
sysrq = C-f5
brightnessdown = C-f6
brightnessup = C-f7
kbdillumtoggle = C-f8
micmute = C-f9
mute = C-f10
volumedown = C-f11
volumeup = C-f12

[control+alt]
back = C-A-f1
refresh = C-A-f2
zoom = C-A-f3
scale = C-A-f4
sysrq = C-A-f5
brightnessdown = C-A-f6
brightnessup = C-A-f7
kbdillumtoggle = C-A-f8
micmute = C-A-f9
mute = C-A-f10
volumedown = C-A-f11
volumeup = C-A-f12
EOF
cat > /etc/libinput/local-overrides.quirks <<'EOF'
# ASUS CM1406 touchpad: a normal finger reads about 20 of 255, below libinput's default threshold (30)
[ASUS CM1406 Touchpad]
MatchUdevType=touchpad
MatchBus=i2c
MatchVendor=0x04F3
MatchProduct=0x31C6
AttrPressureRange=8:5

# keyd replaces the built-in keyboard: keep ignoring the touchpad while typing
[keyd virtual keyboard]
MatchUdevType=keyboard
MatchName=keyd virtual keyboard
AttrKeyboardIntegration=internal
EOF
libinput quirks validate
systemctl enable keyd; systemctl restart keyd; sleep 2; systemctl is-active keyd; journalctl -u keyd -n 15 --no-pager -o cat
