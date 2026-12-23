"""Builds one part of Jo into a .blend of its own, so parts can be made side by side.

    blender -b --factory-startup -P part.py -- PART FOLDER

PART is head, hair, body, apron, trousers or shoes. NELL_DRAFT=1 gives a fast draft."""
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import borrow
borrow.paths()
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
    import clothes
    {"apron": clothes.apron_top, "trousers": clothes.trouser_legs, "shoes": clothes.shoes_feet}[part]()
for obj in bpy.context.scene.objects:
    if obj.type == "MESH":
        print("PART", part, obj.name, len(obj.data.vertices), "points",
              sum(len(f.vertices) - 2 for f in obj.data.polygons), "triangles", "%.0fs" % (time.time() - began))
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(folder, part + ".blend"), compress=False)
