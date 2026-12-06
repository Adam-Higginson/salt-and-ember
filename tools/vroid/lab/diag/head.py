import bpy, sys, math
from mathutils import Vector
out = sys.argv[sys.argv.index("--")+1]
sc = bpy.context.scene
sc.render.engine = "BLENDER_WORKBENCH"
sc.display.shading.light = "FLAT"; sc.display.shading.color_type = "TEXTURE"
sc.display.shading.show_backface_culling = True
sc.render.resolution_x = 600; sc.render.resolution_y = 600
sc.world = bpy.data.worlds.new("w"); sc.world.color = (0.6, 0.65, 0.7)
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam
cam.data.type = "ORTHO"; cam.data.ortho_scale = 0.36
target = Vector((0, 0, 1.29))
for name, ang, tilt in (("front", 0, 0), ("three", 45, 10), ("side", 90, 0), ("above", 60, 40), ("aboveL", -70, 45), ("back", 180, 15)):
    a = math.radians(ang); t = math.radians(tilt)
    cam.location = target + Vector((math.sin(a)*2*math.cos(t), -math.cos(a)*2*math.cos(t), 2*math.sin(t)))
    cam.rotation_euler = (math.radians(90) - t, 0, a)
    sc.render.filepath = f"{out}_{name}.png"
    bpy.ops.render.render(write_still=True)
