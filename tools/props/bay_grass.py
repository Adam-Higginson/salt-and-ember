"""Grows the woodland bay's grass and leafy clumps (#1154), as the painting draws them: broad
curved blades, dark at the root and gold at the tip.

    blender -b --python tools/props/bay_grass.py

Writes assets/placeholder/bay/tuft_<n>.glb and leafy_<n>.glb, each a metre tall and standing on
y = 0. The colours are in the corners, which the island's leaf shader paints from when a plant has
no picture.
"""
import math
import os
import random

import bpy
from mathutils import Vector

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "placeholder", "bay")
# Root to tip, as the eye sees them.
GRASS = [(0.0, (38, 50, 16)), (0.35, (84, 98, 22)), (0.7, (150, 146, 34)), (1.0, (222, 188, 62))]
LEAF = [(0.0, (24, 36, 18)), (0.4, (46, 66, 28)), (0.8, (80, 98, 36)), (1.0, (128, 130, 48))]
PETAL = (226, 178, 48)


def shade(ramp, at, light):
    for (low, a), (high, b) in zip(ramp, ramp[1:]):
        if at <= high:
            part = (at - low) / (high - low)
            return tuple(min(1.0, (x + (y - x) * part) / 255.0 * light) for x, y in zip(a, b))
    return tuple(c / 255.0 * light for c in ramp[-1][1])


def blade(made, foot, turn, tall, out, wide, ramp, rng, steps=5, belly=0.3):
    """One blade, from its foot up and over: `out` is how far its tip leans away."""
    verts, faces, tones, ways = made
    first = len(verts)
    away = Vector((math.cos(turn), math.sin(turn), 0))
    side = Vector((-away.y, away.x, 0))
    light = rng.uniform(0.78, 1.16)
    for i in range(steps + 1):
        t = i / steps
        mid = foot + away * out * t ** 1.8 + Vector((0, 0, tall * (t - 0.22 * out / tall * t ** 3)))
        broad = wide * min(1.0, 0.45 + t / belly * 0.55) * (1.0 - max(0.0, t - belly) / (1.0 - belly)) ** 0.75
        tone = shade(ramp, min(1.0, t * tall * 1.05), light)
        if i == steps:
            verts.append(mid)
            tones.append(tone)
            ways.append((away * 0.3 + Vector((0, 0, 1))).normalized())
            faces.append((first + i * 2 - 2, first + i * 2 - 1, first + i * 2))
            break
        for way in (-1, 1):
            verts.append(mid + side * broad * 0.5 * way)
            tones.append(tuple(c * (0.86 if way < 0 else 1.1) for c in tone))
            ways.append((away * 0.55 + side * way * 0.35 + Vector((0, 0, 0.8))).normalized())
        if i:
            a = first + i * 2
            faces.append((a - 2, a - 1, a + 1, a))


def tuft(rng):
    made = ([], [], [], [])
    for i in range(17):
        inner = i / 17.0
        turn = i * 2.4 + rng.uniform(-0.4, 0.4)
        foot = Vector((math.cos(turn), math.sin(turn), 0)) * (0.03 + 0.15 * inner)
        tall = rng.uniform(0.72, 1.0) * (1.0 - 0.45 * inner)
        blade(made, foot, turn + rng.uniform(-0.5, 0.5), tall, tall * rng.uniform(0.18, 0.75), rng.uniform(0.07, 0.115),
              GRASS, rng)
    return made


def leafy(rng):
    made = ([], [], [], [])
    for i in range(26):
        inner = i / 26.0
        turn = i * 2.4 + rng.uniform(-0.3, 0.3)
        foot = Vector((math.cos(turn), math.sin(turn), 0)) * (0.04 + 0.26 * inner)
        tall = rng.uniform(0.7, 0.95) * (1.0 - 0.5 * inner)
        blade(made, foot, turn, tall, tall * rng.uniform(0.5, 1.0), rng.uniform(0.16, 0.26), LEAF, rng, 5, 0.55)
    for _ in range(4):
        turn = rng.uniform(0, math.tau)
        at = Vector((math.cos(turn) * 0.35, math.sin(turn) * 0.35, rng.uniform(0.75, 0.95)))
        for petal in range(5):
            verts, faces, tones, ways = made
            way = petal * math.tau / 5
            first = len(verts)
            for off, up in ((0, 0), (way - 0.5, 0.05), (way + 0.5, 0.05)):
                far = 0.0 if up == 0 else 0.06
                verts.append(at + Vector((math.cos(off) * far, math.sin(off) * far, up)))
                tones.append(tuple(c / 255.0 for c in PETAL))
                ways.append(Vector((0, 0, 1)))
            faces.append((first, first + 1, first + 2))
    return made


def build(name, made):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    verts, faces, tones, ways = made
    top = max(v.z for v in verts)
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([v / top for v in verts], [], faces)
    hue = mesh.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    for i, tone in enumerate(tones):
        hue.data[i].color = (*tone, 1.0)
    for face in mesh.polygons:
        face.use_smooth = True
    mesh.normals_split_custom_set_from_vertices(ways)
    stuff = bpy.data.materials.new("Painted")
    stuff.use_nodes = True
    stuff.use_backface_culling = False
    tint = stuff.node_tree.nodes.new("ShaderNodeVertexColor")
    tint.layer_name = "Col"
    stuff.node_tree.links.new(tint.outputs["Color"], stuff.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
    mesh.materials.append(stuff)
    bpy.context.collection.objects.link(bpy.data.objects.new(name, mesh))
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_yup=True,
                              export_vertex_color="MATERIAL")
    print("GRASS", name, "faces", len(mesh.polygons))


for n in range(3):
    build("tuft_%d" % n, tuft(random.Random(11 + n)))
for n in range(2):
    build("leafy_%d" % n, leafy(random.Random(31 + n)))
