# blender --factory-startup --window-maximized --python blender-ui.py -- name EDIT,SOLID,WIREFRAME,SOLID:60
# Speed and a picture (/var/tmp/gltest/run/name-MODE.png) of the interface in each mode; SOLID:60 adds 60 objects
import bpy, sys, time, os
bpy.context.preferences.view.show_splash = False
name, modes = sys.argv[-2], sys.argv[-1].split(",")
out = f"/var/tmp/gltest/run/{name}"
def use():
    s = open("/proc/self/stat").read().rsplit(")", 1)[1].split(); g = {"fragment": 0, "vertex-tiler": 0}; seen = set()
    for f in os.listdir("/proc/self/fdinfo"):
        try: d = dict(l.split(":\t", 1) for l in open("/proc/self/fdinfo/" + f).read().splitlines() if ":\t" in l)
        except OSError: continue
        c = d.get("drm-client-id")
        if c is None or c in seen: continue
        seen.add(c)
        for k in g: g[k] += int(d.get("drm-engine-" + k, "0").split()[0])
    return [int(s[11]) / 100, int(s[12]) / 100, g["fragment"] / 1e9, g["vertex-tiler"] / 1e9]
def log(*a): print("RESULT", name, *a, flush=True)
def go():
    try:
        import gpu
        log(gpu.platform.renderer_get(), "|", gpu.platform.version_get())
        win = bpy.context.window_manager.windows[0]
        area = max((a for a in win.screen.areas if a.type == "VIEW_3D"), key=lambda a: a.width * a.height)
        region = next(r for r in area.regions if r.type == "WINDOW"); space = area.spaces.active
        log("window", win.width, "x", win.height, "view", region.width, "x", region.height)
        for m in modes:
            m, _, objects = m.partition(":")
            if objects:
                import random
                random.seed(1)
                for i in range(int(objects)):
                    bpy.ops.mesh.primitive_monkey_add(location=[random.uniform(-6, 6) for _ in range(3)])
            edit = m == "EDIT"
            space.shading.type = "SOLID" if edit else m
            with bpy.context.temp_override(window=win, area=area, region=region):
                if edit: bpy.ops.object.mode_set(mode="EDIT")
                bpy.ops.wm.redraw_timer(type="DRAW_WIN_SWAP", iterations=5)
                t = time.time(); k = 0; u0 = use()
                while time.time() - t < 4 and k < int(os.environ.get('ROUNDS', '200')): bpy.ops.wm.redraw_timer(type="DRAW_WIN_SWAP", iterations=5); k += 5
                d = (time.time() - t) / k; u1 = use()
                log("   of which, in ms: program %.1f, kernel %.1f, GPU pixels %.1f, GPU vertices and compute %.1f" % tuple((y - x) * 1000 / k for x, y in zip(u0, u1)))
                log(f"{m}{' ' + objects + ' objects more' if objects else ''}: {d * 1000:.1f} ms per image, {1 / d:.1f} images per second")
                bpy.ops.screen.screenshot(filepath=f"{out}-{m}{objects}.png")
                if edit: bpy.ops.object.mode_set(mode="OBJECT")
    except Exception as e:
        import traceback; traceback.print_exc(); log("error", e)
    os._exit(0)
bpy.app.timers.register(go, first_interval=3.0)
