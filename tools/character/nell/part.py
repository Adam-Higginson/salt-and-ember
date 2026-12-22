"""Builds one part of Nell into a .blend of its own, so parts can be made side by side.

    blender -b --factory-startup -P part.py -- PART FOLDER"""
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy

part, folder = sys.argv[sys.argv.index("--") + 1:][:2]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.preferences.addon_enable(module="cycles")
began = time.time()
if part == "head":
    import head
    head.build()
elif part == "hair":
    import hair
    hair.build()
elif part == "body":
    import body
    body.build()
else:
    import wardrobe
    {"cardigan": wardrobe.cardigan_top, "kitchen": wardrobe.apron_top, "raincoat": wardrobe.raincoat_top, "trousers": wardrobe.trouser_legs,
     "boots": wardrobe.boots_feet}[part]()
for obj in bpy.context.scene.objects:
    if obj.type == "MESH":
        print("PART", part, obj.name, len(obj.data.vertices), "points",
              sum(len(f.vertices) - 2 for f in obj.data.polygons), "triangles", "%.0fs" % (time.time() - began))
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(folder, part + ".blend"), compress=False)
