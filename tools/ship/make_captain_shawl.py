"""The blanket from the captain's bunk, laid round his shoulders as he sleeps in his chair.

    "C:/Program Files/Blender Foundation/Blender 4.4/blender.exe" -b -P tools/ship/make_captain_shawl.py

Writes assets/placeholder/ship/captain_shawl.glb, standing where captain_asleep.tscn does:
metres, y up, facing -z. The scene paints it with paints/wool.tres.
"""
import os
from math import cos, exp, pi, sin

import bpy

OUT = os.path.join(os.path.dirname(__file__), "../../assets/placeholder/ship/captain_shawl.glb")
ROUND, DOWN = 84, 26
OPEN = .42  # half the gap at the front, in radians


def spot(u, v):
    """u: 0 to 1 round him from one front edge to the other. v: 0 at the collar, 1 at the hem."""
    a = pi / 2 + OPEN + u * (2 * pi - 2 * OPEN)  # from the front, all the way round
    slope = 1 - exp(-3.6 * v)  # out over the shoulders, then down
    wide, deep = .11 + .25 * slope, .1 + .19 * slope
    folds = sin(a * 9 + 1.3 * sin(a * 2)) * .5 + sin(a * 17 + v * 2.2) * .25
    out = 1 + folds * .13 * v ** 1.3
    hem = .035 * sin(a * 5 + .6) + .05 * cos(a * 2)
    x, z = cos(a) * wide * out, -sin(a) * deep * out
    y = 1.2 - .1 * slope - (.47 + hem) * v ** 1.35
    if z > .12:  # held in by the chair's back
        z = .12 + (z - .12) * .35
    return x, y, z


bpy.ops.wm.read_factory_settings(use_empty=True)
verts, faces, uvs = [], [], []
for side in (0, 1):  # a woven thickness: outside, then inside
    for j in range(DOWN + 1):
        for i in range(ROUND + 1):
            x, y, z = spot(i / ROUND, j / DOWN)
            thin = 1 - side * .055
            verts.append((x * thin, -(z * thin), y - side * .012))
            uvs.append((i / ROUND * 1.9, 1 - j / DOWN * .62))
row, layer = ROUND + 1, (ROUND + 1) * (DOWN + 1)
for j in range(DOWN):
    for i in range(ROUND):
        a, b = j * row + i, j * row + i + 1
        faces.append((a, b, b + row, a + row))
        faces.append(tuple(layer + k for k in (a + row, b + row, b, a)))
edge = [j * row for j in range(DOWN + 1)] + [DOWN * row + i for i in range(1, row)] \
    + [j * row + ROUND for j in range(DOWN - 1, -1, -1)] + [i for i in range(ROUND - 1, 0, -1)]
for a, b in zip(edge, edge[1:] + edge[:1]):
    faces.append((a, a + layer, b + layer, b))
mesh = bpy.data.meshes.new("CaptainShawl")
mesh.from_pydata(verts, [], faces)
layer_uv = mesh.uv_layers.new(name="UVMap")
for loop in mesh.loops:
    layer_uv.data[loop.index].uv = uvs[loop.vertex_index]
tint = mesh.color_attributes.new("Color", "BYTE_COLOR", "POINT")
for value in tint.data:
    value.color = (1, 1, 1, 1)
for face in mesh.polygons:
    face.use_smooth = True
mesh.materials.append(bpy.data.materials.new("Wool"))
thing = bpy.data.objects.new("CaptainShawl", mesh)
bpy.context.scene.collection.objects.link(thing)
bpy.context.view_layer.objects.active = thing
thing.select_set(True)
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.mesh.normals_make_consistent(inside=False)
bpy.ops.object.mode_set(mode="OBJECT")
bpy.ops.export_scene.gltf(filepath=os.path.abspath(OUT), export_format="GLB", export_vertex_color="ACTIVE", export_all_vertex_colors=True)
