export LC_ALL=C
b=$(command -v blender); echo "blender: $b"; dpkg -l | awk '/blender/{print $2,$3}'; ls /var/lib/flatpak/app 2>/dev/null; apt-cache policy blender | head -3
[ -n "$b" ] || exit 0
u() { sudo -u linux env DISPLAY=:0 XAUTHORITY=/home/linux/.Xauthority XDG_RUNTIME_DIR=/run/user/1000 HOME=/home/linux "$@"; }
echo 'import bpy,gpu
def f():
    print("GL:", gpu.platform.renderer_get(), "|", gpu.platform.version_get(), flush=True); bpy.ops.wm.quit_blender()
bpy.app.timers.register(f, first_interval=2)' > /tmp/b.py; chmod 644 /tmp/b.py
echo "### normal"; u timeout 30 blender --factory-startup --python /tmp/b.py 2>&1 | tail -12; echo "exit ${PIPESTATUS[0]}"
echo "### software GL"; u LIBGL_ALWAYS_SOFTWARE=1 timeout 60 blender --factory-startup --python /tmp/b.py 2>&1 | tail -8; echo "exit ${PIPESTATUS[0]}"
rm -f /tmp/b.py
u LIBGL_ALWAYS_SOFTWARE=1 glxinfo -B | grep -E 'renderer string|core profile version'
