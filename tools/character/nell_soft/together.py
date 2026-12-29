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

# Godot has to be told which bone is which, or her clothes and clips don't fit. The
# answer is the same as for the Nell beside her: lent on the first build, and Godot adds its own id.
settings = os.path.join(assemble.OUT, "nell.glb.import")
theirs = os.path.join(assemble.OUT, "..", "nell_rebuilt", "nell.glb.import")
if not os.path.exists(settings) and os.path.exists(theirs):
    with open(theirs, encoding="utf-8") as f:
        text = f.read()
    kept = text[text.index("[params]"):]
    with open(settings, "w", encoding="utf-8", newline="\n") as f:
        f.write('[remap]\n\nimporter="scene"\nimporter_version=1\ntype="PackedScene"\n\n' + kept)
