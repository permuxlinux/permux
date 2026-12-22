export LC_ALL=C
mkdir -p /etc/libinput; cat > /etc/libinput/local-overrides.quirks <<'EOF'
# ASUS CM1406 touchpad: a normal finger reads about 20 of 255, below libinput's default threshold (30)
[ASUS CM1406 Touchpad]
MatchUdevType=touchpad
MatchBus=i2c
MatchVendor=0x04F3
MatchProduct=0x31C6
AttrPressureRange=8:5
EOF
chmod 644 /etc/libinput/local-overrides.quirks; libinput quirks validate && echo valid
echo 1-0015 > /sys/bus/i2c/drivers/i2c_hid_of/unbind; sleep 1; echo 1-0015 > /sys/bus/i2c/drivers/i2c_hid_of/bind; sleep 2
e=/dev/input/$(basename $(ls -d /sys/bus/i2c/devices/1-0015/*/input/input*/event*))
libinput quirks list $e; timeout 2 libinput debug-events --verbose --device $e 2>&1 | grep -i 'touch detection'
ls -l /proc/$(pgrep -x kwin_wayland | head -1)/fd | grep -oE 'input/event[0-9]+' | paste -s
systemd-run --quiet --collect --unit=touch-log python3 /usr/local/sbin/touch-log.py
