# Installs the player and test tools for hardware video decoding.
export LC_ALL=C DEBIAN_FRONTEND=noninteractive
apt-get -q update | tail -1
apt-get -q -y --no-install-recommends install mpv ffmpeg vainfo libgles2 2>&1 | tail -4
dpkg -l mpv ffmpeg vainfo libgles2 | awk '/^ii/{print $2,$3}'
df -h / | tail -1
