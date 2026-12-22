# Installs Plasma (Wayland) next to XFCE, with SDDM as the login screen. Survives a dropped SSH connection.
cat > /root/kde-install.sh <<'EOF'
export LC_ALL=C DEBIAN_FRONTEND=noninteractive
echo 'sddm shared/default-x-display-manager select sddm' | debconf-set-selections
apt-get -q -y --no-install-recommends -o Dpkg::Options::=--force-confold install \
  kde-plasma-desktop plasma-workspace kwin-wayland xwayland sddm sddm-theme-breeze kde-config-sddm plasma-nm plasma-pa bluedevil powerdevil \
  kscreen konsole dolphin kate ark plasma-systemmonitor xdg-desktop-portal-kde qt6-wayland kwayland-integration \
  breeze-gtk-theme kde-config-gtk-style kde-spectacle gwenview polkit-kde-agent-1 power-profiles-daemon
echo "apt exit $?"
apt-get clean
EOF
systemd-run --quiet --wait --pipe --unit=kde-install bash /root/kde-install.sh 2>&1 | grep -vE '^(Get|Selecting|Preparing|Unpacking|Setting up|Processing)' | tail -25
echo /usr/bin/sddm > /etc/X11/default-display-manager; systemctl disable lightdm 2>/dev/null; systemctl enable sddm
readlink /etc/systemd/system/display-manager.service
mkdir -p /etc/sddm.conf.d /etc/xdg/plasma-workspace/env /var/lib/sddm
printf '[General]\nNumlock=none\n\n[Theme]\nCurrent=breeze\n' > /etc/sddm.conf.d/cm1406.conf
printf '[Last]\nSession=/usr/share/wayland-sessions/plasma.desktop\nUser=linux\n' > /var/lib/sddm/state.conf; chown -R sddm:sddm /var/lib/sddm
printf '[Layout]\nLayoutList=fr,us\nUse=true\nOptions=grp:alt_shift_toggle\nResetOldOptions=true\n' > /etc/xdg/kxkbrc
cp /etc/X11/Xsession.d/90cm1406-vaapi /etc/xdg/plasma-workspace/env/cm1406-vaapi.sh
ls /usr/share/wayland-sessions /usr/share/xsessions; dpkg --audit; dpkg -l | awk '/^ii  (plasma-desktop|kwin-wayland|sddm|xwayland) /{print $2,$3}'
dpkg -l | awk '/^ii/&&/lightdm|xfce4-session /{print $2}'; systemctl --failed --no-legend; df -h / | tail -1
echo '### arm the trial kernel again'; test-panfrost complet 2>&1 | grep -E 'copied|Pr.t|rror'; cgpt show /dev/sda | grep Attr
