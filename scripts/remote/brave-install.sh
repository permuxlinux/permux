# Installs Brave from its official APT repository and shows how it is launched.
export LC_ALL=C DEBIAN_FRONTEND=noninteractive
set -e
curl -fsSLo /usr/share/keyrings/brave-browser-archive-keyring.gpg https://brave-browser-apt-release.s3.brave.com/brave-browser-archive-keyring.gpg
curl -fsSLo /etc/apt/sources.list.d/brave-browser-release.sources https://brave-browser-apt-release.s3.brave.com/brave-browser.sources
cat /etc/apt/sources.list.d/brave-browser-release.sources
gpg --show-keys --with-fingerprint /usr/share/keyrings/brave-browser-archive-keyring.gpg 2>/dev/null | head -12 || true
apt-get -q update 2>&1 | tail -4
apt-cache policy brave-browser | head -4
apt-get -q -y --no-install-recommends install brave-browser 2>&1 | tail -4
set +e
dpkg -l | awk '/brave|firefox/{print $1,$2,$3,$4}'; ls /etc/apt/sources.list.d
ls -l /usr/bin/brave*; cat /usr/bin/brave-browser-stable | head -60
ls /usr/share/applications | grep -iE 'brave|firefox'; grep -hE '^(Exec|Name=|StartupWMClass)' /usr/share/applications/*brave*.desktop
update-alternatives --display x-www-browser; update-alternatives --display gnome-www-browser | head -4
cat /etc/xdg/xfce4/helpers.rc /home/linux/.config/xfce4/helpers.rc 2>/dev/null; ls /usr/share/xfce4/helpers | grep -i brave
grep -rn firefox /home/linux/.config/xfce4 /home/linux/.config/mimeapps.list /etc/xdg 2>/dev/null | head
df -h / | tail -1
