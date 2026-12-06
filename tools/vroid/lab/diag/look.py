import bpy, sys, math
from mathutils import Vector
out = sys.argv[sys.argv.index("--")+1]
sc = bpy.context.scene
sc.render.engine = "BLENDER_WORKBENCH"
sc.display.shading.light = "STUDIO"; sc.display.shading.color_type = "OBJECT"
sc.render.resolution_x = 900; sc.render.resolution_y = 900
cols = {"Face": (1,0.6,0.5,1), "VroidNeck": (0.3,0.9,0.3,1)}
for o in bpy.data.objects:
    if o.type == "MESH":
        o.color = cols.get(o.name, (0.25,0.3,0.9,1))
        print(o.name, len(o.data.polygons))
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam
cam.data.type = "ORTHO"; cam.data.ortho_scale = 0.42
target = Vector((0, 0, 1.33))
for name, ang in (("side", 90), ("three", 50), ("front", 0), ("back", 180)):
    for hide in (False, True):
        for o in bpy.data.objects:
            if o.type == "MESH" and o.name not in cols: o.hide_render = hide
        a = math.radians(ang)
        cam.location = target + Vector((math.sin(a)*2, -math.cos(a)*2, 0))
        cam.rotation_euler = (math.radians(90), 0, a)
        sc.render.filepath = f"{out}/{name}{'_nohair' if hide else ''}.png"
        bpy.ops.render.render(write_still=True)
