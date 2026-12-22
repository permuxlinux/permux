mkdir -p /etc/mpv; [ -f /etc/mpv/mpv.conf ] && cp -n /etc/mpv/mpv.conf /etc/mpv/mpv.conf.orig
cat > /etc/mpv/mpv.conf <<'EOF'
# Hardware decoding on the MT8189 (falls back to software for the other formats)
hwdec=vaapi
gpu-context=x11egl
EOF
cat /etc/mpv/mpv.conf; ls -l /etc/X11/Xsession.d/90cm1406-vaapi; uname -r; cat /proc/uptime
