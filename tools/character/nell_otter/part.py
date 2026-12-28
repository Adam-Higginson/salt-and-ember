"""Builds one part of otter Nell: blender -b --factory-startup -P part.py -- PART FOLDER"""
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, "..", "nell")]
import bpy

part, folder = sys.argv[sys.argv.index("--") + 1:][:2]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.preferences.addon_enable(module="cycles")
began = time.time()
os.environ.setdefault("OTTER_OUT", folder)
import head
if part == "head":
    face, _ = head.build()
    # How far each point is in under the scarf, so the fur there can be pressed flat
    # (the second number is an arm's: none here, once glTF has turned it over).
    import numpy as np
    import scarf
    from shapes import points_of
    under = np.clip(scarf.inside(head.local(points_of(face))) / 80 + 0.5, 0, 1)
    layer = face.data.uv_layers.new(name="Under")
    for lp in face.data.loops:
        layer.data[lp.index].uv = (float(under[lp.vertex_index]), 1.0)
else:
    __import__(part).build()
for obj in bpy.context.scene.objects:
    if obj.type == "MESH":
        print("PART", part, obj.name, len(obj.data.vertices), "points", sum(len(f.vertices) - 2 for f in obj.data.polygons), "triangles", "%.0fs" % (time.time() - began))
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(folder, part + ".blend"), compress=False)
