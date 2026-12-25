"""Gives the oar a handle a child's hand closes round (#989): thins the last 40 cm of the
Meshy oar to a grip 3.4 cm across with a small knob, keeping its painted skin.

    blender -b --factory-startup --python tools/anim/slim_oar.py -- OAR.glb OUT.glb

OAR.glb is assets/third_party/meshy/oar/model/model.glb, and OUT.glb is what
rowboat.tscn draws: assets/third_party/meshy/oar_slim/model/model.glb. Prints where the
grip's middle line comes in OarPort, for its Grip mark (the starboard oar's is mirrored).
"""

import math
import sys

import bpy

# The model's handle lies along +X, and the scene draws it this much bigger.
SCALE = 2.93
# Along the model, the radius wanted there, both in the model's own units: the shaft as
# it is, the taper down to the grip, the grip, and the knob that stops the hand.
PROFILE = [(0.345, 0.0118), (0.385, 0.0060), (0.395, 0.0058), (0.455, 0.0058),
           (0.464, 0.0088), (0.474, 0.0088), (0.480, 0.0070)]
# The middle of the hand's place on the grip.
HELD = 0.423
BIN = 0.008


def wanted(x):
    for (a, r), (b, s) in zip(PROFILE, PROFILE[1:]):
        if a <= x <= b:
            return r + (s - r) * (x - a) / (b - a)
    return PROFILE[-1][1]


def main():
    source, out = sys.argv[sys.argv.index("--") + 1:][:2]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=source)
    mesh = next(o for o in bpy.data.objects if o.type == "MESH")
    mesh.data.transform(mesh.matrix_world)
    mesh.matrix_world.identity()
    verts = mesh.data.vertices
    # The shaft's middle line, from the straight stretch before the handle.
    plain = [v.co for v in verts if 0.15 <= v.co.x <= 0.40]
    cy = (max(p.y for p in plain) + min(p.y for p in plain)) / 2.0
    cz = (max(p.z for p in plain) + min(p.z for p in plain)) / 2.0

    def radius(p):
        return math.hypot(p.y - cy, p.z - cz)

    # How thick it is now, along its length.
    thick = {}
    for v in verts:
        k = round(v.co.x / BIN)
        thick[k] = max(thick.get(k, 0.0), radius(v.co))
    for v in verts:
        if v.co.x <= PROFILE[0][0]:
            continue
        now = thick[round(v.co.x / BIN)]
        by = wanted(v.co.x) / now if now > 0.0 else 1.0
        v.co.y = cy + (v.co.y - cy) * by
        v.co.z = cz + (v.co.z - cz) * by
    mesh.data.update()
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB")
    lowest = min(v.co.z for v in verts)
    middle = (max(v.co.y for v in verts) + min(v.co.y for v in verts)) / 2.0
    # As ThirdPartyModel stands it: its lowest point on the OarModel node, centred across.
    print("GRIP x %.4f y %.4f z %.4f" % (HELD * SCALE - 0.83, (cz - lowest) * SCALE - 0.137,
                                         -(cy - middle) * SCALE))


main()
