#!/bin/bash
# sandbox.sh name old|pkg command: runs a command in a desktop that nobody sees, on the Chromebook, as root. Nothing changes on the system
#   pkg   with the packages of /var/tmp/gltest/deb, as if they were installed
#   old   with the driver of the system
# Results: /var/tmp/gltest/run/name*, erased when the same name is used again. MAX=seconds limits it (150)
export LC_ALL=C.UTF-8; T=/var/tmp/gltest R=/var/tmp/gltest/run; n=${1:?name} driver=${2:?old or pkg} u=$(id -nu 1000); shift 2; mark=$(dmesg | wc -l); mkdir -p $R; chown $u: $R
rm -rf $R/$n*; mkdir -p $R/$n-rt; chmod 700 $R/$n-rt; chown $u: $R/$n-rt
P=()
if [ $driver = pkg ]; then
  rm -rf $T/pkg; mkdir $T/pkg; for d in $T/deb/*.deb; do dpkg-deb -x $d $T/pkg; done; echo /usr/lib/permux/gl/lib > $T/gl.conf; printf '/usr/lib/permux/gl/lib\ninclude /etc/ld.so.conf\n' > $T/ld.conf
  B="$T/pkg/usr/lib/permux/gl:/usr/lib/permux/gl"
  systemd-run --quiet --wait --pipe --collect -p ProtectSystem=strict -p ReadWritePaths=$T -p BindReadOnlyPaths=$B ldconfig -X -f $T/ld.conf -C $T/ld.so.cache
  ldconfig -p -C $T/ld.so.cache | grep -E 'lib(EGL_mesa|gbm|GLX_mesa)\.so' | head -6
  P=(-p "BindReadOnlyPaths=$B $T/ld.so.cache:/etc/ld.so.cache $T/pkg/usr/local/bin/blender:/usr/local/bin/blender $T/pkg/usr/lib/permux/blender-start.py:/usr/lib/permux/blender-start.py $T/gl.conf:/etc/ld.so.conf.d/00-permux-opengl.conf")
fi
cat > $R/$n-app.sh <<EOF
#!/bin/bash
grep -oE '/[^ ]*(libgallium|libEGL_mesa|dri_gbm)[^ ]*' /proc/\$PPID/maps | sort -u
export PAN_MESA_DEBUG=gl3
$*
echo "exit \$?"
EOF
cat > $R/$n-run.sh <<EOF
#!/bin/bash
mkdir -m 1777 /tmp/.X11-unix
export HOME=$R/$n-rt XDG_RUNTIME_DIR=$R/$n-rt XDG_CONFIG_HOME=$R/$n-rt/c XDG_CACHE_HOME=$R/$n-rt/k KWIN_SCREENSHOT_NO_PERMISSION_CHECKS=1
exec kwin_wayland --virtual --width 1920 --height 1200 --no-lockscreen --no-global-shortcuts --socket wl-test --xwayland --exit-with-session $R/$n-app.sh
EOF
chmod 755 $R/$n-app.sh $R/$n-run.sh
systemd-run --quiet --wait --pipe --collect -p User=$u -p ProtectHome=yes -p ProtectSystem=strict -p PrivateNetwork=yes -p ReadWritePaths=$R -p TemporaryFileSystem=/tmp:mode=1777 -p NoNewPrivileges=yes \
  -p DevicePolicy=closed -p 'DeviceAllow=/dev/dri/renderD128 rw' -p InaccessiblePaths=/run/user -p MemoryMax=5G -p Nice=2 -p RuntimeMaxSec=${MAX:-150} -p LimitCORE=0 "${P[@]}" dbus-run-session -- $R/$n-run.sh > $R/$n.log 2>&1; echo "end $?"
echo "--- kernel"; dmesg | tail -n +$((mark+1)) | grep -vE 'Purging|callbacks suppressed' | tail -8 | cut -c1-200