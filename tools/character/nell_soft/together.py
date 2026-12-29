"""Puts soft Nell together: her own head, with ../nell's hair, body and bones. Her
clothes are ../nell's models, so only she herself is written out.

    blender -b --factory-startup -P together.py -- PARTS_FOLDER OUT_FOLDER"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "nell"))
import bpy

import assemble
from cloth import join

bpy.ops.wm.read_factory_settings(use_empty=True)
os.makedirs(assemble.OUT, exist_ok=True)
rig, order = assemble.skeleton()
got = {}
for part in ("head", "hair", "body"):
    with bpy.data.libraries.load(os.path.join(assemble.PARTS, part + ".blend")) as (there, here):
        here.objects = there.objects
    got[part] = [o for o in here.objects if o and o.type == "MESH"]
    for piece in got[part]:
        bpy.context.scene.collection.objects.link(piece)
face = next(o for o in got["head"] if o.data.shape_keys)
eyes = join([o for o in got["head"] if not o.data.shape_keys], "Eyes")
hair, body = got["hair"][0], got["body"][0]
bpy.context.view_layer.update()
assemble.close_neck(face, body)
for piece, kind in ((face, "face"), (eyes, "eyes"), (hair, "hair"), (body, "body")):
    assemble.hang(piece, rig, order, kind)
assemble.export(rig, [face, eyes, hair, body], "nell", order)
