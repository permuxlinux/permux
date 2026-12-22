# Installs the packages sent by send-packages.sh, even when their version is the one already there.
#   install-packages.sh          the settings only
#   install-packages.sh kernel   the kernel too: on trial for the next start, as an update from the repository would do
export LC_ALL=C
cd /var/tmp/permux-debs || exit 1
# Not the desktop of this machine, nor the installer; the repository only once it is online
l=; for f in $(ls ./*.deb); do
  case $(dpkg-deb -f "$f" Package) in permux-archive|permux-installer|permux-kde|permux-xfce|permux) continue ;; linux-*) [ "$1" = kernel ] || continue ;; esac; l="$l $f"
done
# In its own unit: it goes on if the connection drops
systemd-run --quiet --wait --pipe --unit=permux-install --setenv=DEBIAN_FRONTEND=noninteractive --setenv=LC_ALL=C --working-directory="$PWD" \
  apt-get -q -y --no-install-recommends --reinstall --allow-downgrades -o Dpkg::Options::=--force-confnew install $l > /var/log/permux-install.log 2>&1; r=$?
grep -E '^(Setting up|E:|Ready:|Kernel )|rror|arning' /var/log/permux-install.log; [ $r = 0 ] || { tail -15 /var/log/permux-install.log; exit 1; }
[ -z "$(dpkg --audit)" ] && echo "packages ok"
systemctl --no-legend list-units 'permux-*' 'keyd*' 'cm1406*' --all
permux kernel