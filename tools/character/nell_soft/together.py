"""Puts soft Nell together: the head, hair and hoops mould.py made, her glasses, and ../nell's
body and bones. Her clothes are ../nell's models, so only she herself is written out.

    blender -b --factory-startup -P together.py -- MOULDED_FOLDER OUT_FOLDER SOURCE_FOLDER"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "nell"))
import bpy
import numpy as np
from mathutils.bvhtree import BVHTree

import head

# Her eyes are a little closer together than ../nell's, and the bones that turn them go with them.
head.EYE = (33.0, 47.0, 0.0)
import assemble
from cloth import join
from shapes import points_of, smooth


def tuck(face, body):
    """Lifts any of the neck that lies inside her chest, and dips the top edge of the chest under the neck."""
    tree = BVHTree.FromObject(body, bpy.context.evaluated_depsgraph_get())
    p = points_of(face).astype(float)
    push = np.zeros_like(p)
    for i in np.nonzero(p[:, 2] < 1.300)[0]:
        at, way, _, _ = tree.find_nearest(p[i].tolist())
        gap = float(np.dot(p[i] - np.array(at), np.array(way))) if at else 1.0
        if -0.02 < gap < 0.0015:
            push[i] = np.array(way) * (0.0018 - gap)
    for key in face.data.shape_keys.key_blocks:
        co = np.empty(p.size, dtype=np.float32)
        key.data.foreach_get("co", co)
        key.data.foreach_set("co", (co.reshape(-1, 3) + push).astype(np.float32).ravel())
    face.data.vertices.foreach_set("co", (p + push).astype(np.float32).ravel())
    q = points_of(body).astype(float)
    out = (q - [0, 0.012, 0]) * [1, 1, 0]
    far = np.linalg.norm(out, axis=1)
    edge = smooth(1.266, 1.276, q[:, 2]) * (far < 0.09)
    q -= out / np.maximum(far, 1e-6)[:, None] * (0.007 * edge)[:, None]
    body.data.vertices.foreach_set("co", q.astype(np.float32).ravel())
    body.data.update()


bpy.ops.wm.read_factory_settings(use_empty=True)
os.makedirs(assemble.OUT, exist_ok=True)
rig, order = assemble.skeleton()
got = {}
source = sys.argv[sys.argv.index("--") + 3]
for part, folder in (("head", assemble.PARTS), ("hair", assemble.PARTS), ("body", source), ("glasses", source)):
    with bpy.data.libraries.load(os.path.join(folder, part + ".blend")) as (there, here):
        here.objects = there.objects
    got[part] = [o for o in here.objects if o and o.type == "MESH"]
    for piece in got[part]:
        bpy.context.scene.collection.objects.link(piece)
face = next(o for o in got["head"] if o.data.shape_keys)
eyes = join([o for o in got["head"] if not o.data.shape_keys], "Eyes")
body, glasses = got["body"][0], got["glasses"][0]
hair, hoops = (next(o for o in got["hair"] if o.name.startswith(name)) for name in ("Hair", "Hoops"))
bpy.context.view_layer.update()
assemble.close_neck(face, body)
tuck(face, body)
for piece, kind in ((face, "face"), (eyes, "eyes"), (hair, "hair"), (body, "body"), (glasses, "hair"), (hoops, "hair")):
    assemble.hang(piece, rig, order, kind)
assemble.export(rig, [face, eyes, hair, body, glasses, hoops], "nell", order)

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
