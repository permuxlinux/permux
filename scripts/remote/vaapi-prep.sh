# Read-only: what is available on the device to build and use the VA-API driver.
export LC_ALL=C
df -h / /boot | cat; free -m | head -2
apt-cache policy libva-dev libva2 meson mpv chromium firefox-esr ffmpeg vainfo libdrm-dev | grep -E '^[a-z]|Installed|Candidate'
ls -l /dev/dma_heap /dev/dri; id linux
ls /usr/lib/aarch64-linux-gnu/dri 2>/dev/null | head
timeout 5 curl -sI https://github.com | head -1
