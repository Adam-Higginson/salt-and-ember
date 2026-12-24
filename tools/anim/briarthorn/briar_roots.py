"""The roots a briarthorn sends up under you at night, modelled and animated in Blender (#902).

    blender -b --python tools/anim/briarthorn/briar_roots.py -- assets/placeholder/briar/roots.glb

One clip, "burst", at 30 frames a second: up out of the ground by frame 3, swaying, and drawn
back down from frame 30 to 44.
"""
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Vector

out = os.path.abspath(sys.argv[sys.argv.index("--") + 1])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.scene.render.fps = 30
random.seed(902)
bark = bpy.data.materials.new("Bark")
bark.use_nodes = True
shade = bark.node_tree.nodes["Principled BSDF"]
paint = bark.node_tree.nodes.new("ShaderNodeVertexColor")
paint.layer_name = "Col"
bark.node_tree.links.new(paint.outputs["Color"], shade.inputs["Base Color"])
shade.inputs["Roughness"].default_value = 0.95


def tendril(name, height, thick, curl, twist):
    """A root that tapers to a point, bends in over the middle, and has thorns down its back."""
    mesh = bpy.data.meshes.new(name)
    b = bmesh.new()
    col = b.loops.layers.color.new("Col")
    rings, rows, sides, line = [], 13, 8, []
    for r in range(rows + 1):
        u = r / rows
        a = twist * u
        reach = curl * u ** 2.2
        line.append(Vector((math.cos(a) * reach, math.sin(a) * reach * .6, u * height - .5 * curl * u ** 5)))
    for r, at in enumerate(line):
        u = r / rows
        way = (line[min(r + 1, rows)] - line[max(r - 1, 0)]).normalized()
        side = way.cross(Vector((0, 1, 0))).normalized()
        front = way.cross(side)
        size = thick * (1 - u) ** .75 * (1 + .16 * math.sin(r * 2.1)) + .004
        rings.append([b.verts.new(at + (side * math.cos(k / sides * math.tau) + front * math.sin(k / sides * math.tau))
                                  * size * (1.25 if k % 2 else .86)) for k in range(sides)])
    def colour(face, u, thorn=False):
        low, high = Vector((.09, .045, .028)), Vector((.30, .17, .07))
        c = Vector((.62, .55, .22)) if thorn else low.lerp(high, u * .9 + random.random() * .18)
        if not thorn and u > .25 and random.random() < .2:
            c = Vector((.21, .27, .06))
        for loop in face.loops:
            loop[col] = (*c, 1)
    for r in range(rows):
        for k in range(sides):
            colour(b.faces.new((rings[r][k], rings[r][(k + 1) % sides], rings[r + 1][(k + 1) % sides], rings[r + 1][k])), r / rows)
    for r in range(2, rows - 1):
        k = random.randrange(sides)
        base = [rings[r][k], rings[r][(k + 1) % sides], rings[r + 1][k]]
        mid = sum((v.co for v in base), Vector()) / 3
        away = (mid - line[r]).normalized()
        tip = b.verts.new(mid + away * thick * 1.35 + Vector((0, 0, thick * .7)))
        for i in range(3):
            colour(b.faces.new((base[i], base[(i + 1) % 3], tip)), 1, True)
    bmesh.ops.recalc_face_normals(b, faces=b.faces)
    b.to_mesh(mesh)
    mesh.materials.append(bark)
    thing = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(thing)
    return thing


for i in range(7):
    a = i / 7 * math.tau + random.uniform(-.2, .2)
    middle = i == 0
    high = 1.75 if middle else random.uniform(.95, 1.5)
    root = tendril(f"Root{i}", high, .15 if middle else random.uniform(.085, .125),
                   .12 if middle else random.uniform(.35, .6), random.uniform(-.8, .8))
    far = 0 if middle else random.uniform(.42, .66)
    spot = Vector((math.cos(a) * far, math.sin(a) * far, 0))
    # Leaning out from the middle as they come, then closing over it.
    face = a + math.pi
    late = 0 if middle else random.choice((0, 1))
    keys = [(0, -high - .25, -.55, .7), (2 + late, high * .1, -.25, 1.12), (4 + late, .02, .1, .98), (7 + late, -.03, .05, 1),
            (16, -.02, .1, 1), (24, -.05, .02, 1), (30, 0, .08, 1), (36, -high * .35, .0, .94), (44, -high - .3, -.2, .8)]
    root.rotation_mode = "ZYX"
    for frame, z, lean, big in keys:
        root.location = spot + Vector((0, 0, z))
        root.rotation_euler = (0, lean, face)
        root.scale = (big, big, big)
        for what in ("location", "rotation_euler", "scale"):
            root.keyframe_insert(what, frame=frame)
    root.animation_data.action.name = f"burst_{i}"
    track = root.animation_data.nla_tracks.new()
    track.name = "burst"
    track.strips.new("burst", 0, root.animation_data.action)
    root.animation_data.action = None
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_animation_mode="NLA_TRACKS",
                          export_yup=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False)
print("ROOTS", out)
