# Run by /usr/local/bin/blender. The long lines of the floor grid take three quarters of the time of each image on this GPU, so a
# new file starts without them. To see it: Overlays > Floor. The files that were saved keep their own setting.
import bpy
from bpy.app.handlers import persistent


@persistent
def hide_floor(*_):
    if bpy.data.filepath:
        return
    for screen in bpy.data.screens:
        for area in screen.areas:
            for space in area.spaces:
                if space.type == "VIEW_3D":
                    space.overlay.show_floor = False


hide_floor()
bpy.app.handlers.load_post.append(hide_floor)
