import bpy, sys, math
from mathutils import Vector
args = sys.argv[sys.argv.index("--")+1:]
out = args[0]
if len(args) > 1:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=args[1])
sc = bpy.context.scene
sc.render.engine = "BLENDER_WORKBENCH"
sc.display.shading.light = "FLAT"; sc.display.shading.color_type = "TEXTURE"
sc.display.shading.show_backface_culling = True
sc.render.resolution_x = 600; sc.render.resolution_y = 600
sc.world = bpy.data.worlds.new("w"); sc.world.color = (0.55, 0.6, 0.65)
top = max((o.matrix_world @ v.co).z for o in bpy.data.objects if o.type == "MESH" and len(o.data.vertices) > 500 for v in o.data.vertices)
print("TOP", top)
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam
cam.data.type = "ORTHO"; cam.data.ortho_scale = 0.5
target = Vector((0, 0, top - 0.2))
for name, ang, tilt in (("front", 0, 0), ("three", 45, 10), ("side", 90, 0), ("above", 60, 40), ("back", 180, 10), ("low", 20, -30)):
    a = math.radians(ang); t = math.radians(tilt)
    cam.location = target + Vector((math.sin(a)*3*math.cos(t), -math.cos(a)*3*math.cos(t), 3*math.sin(t)))
    cam.rotation_euler = (math.radians(90) - t, 0, a)
    sc.render.filepath = f"{out}_{name}.png"
    bpy.ops.render.render(write_still=True)
