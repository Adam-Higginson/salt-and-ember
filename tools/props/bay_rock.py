"""Chisels the boulders of the woodland bay (#1154), as the painting draws them: flat slate faces,
pale worn edges and dark cracks.

    blender -b --python tools/props/bay_rock.py

Writes assets/placeholder/bay/boulder_<n>.glb, each about a metre across and standing on y = 0.
The colours are in the corners, so a boulder needs no texture.
"""
import math
import os
import random

import bmesh
import bpy
from mathutils import Vector, noise

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "placeholder", "bay")
SLATE = (0.118, 0.104, 0.112)
EDGE = (0.330, 0.275, 0.235)
DARK = (0.055, 0.045, 0.055)
COUNT = 4


def chisel(seed):
    """A dome cut flat from all round, its edges worn."""
    rng = random.Random(seed)
    shape = bmesh.new()
    bmesh.ops.create_icosphere(shape, subdivisions=4, radius=0.5)
    for vert in shape.verts:
        vert.co.z *= 0.95
    cuts = [(rng.uniform(0, math.tau), rng.uniform(-0.05, 0.45), rng.uniform(0.39, 0.47)) for _ in range(15)]
    cuts += [(rng.uniform(0, math.tau), rng.uniform(0.5, 1.1), rng.uniform(0.4, 0.465)) for _ in range(17)]
    cuts += [(rng.uniform(0, math.tau), rng.uniform(1.2, 1.5), rng.uniform(0.39, 0.43)) for _ in range(3)]
    cuts.append((0.0, -math.pi / 2, 0.08))
    for turn, lift, far in cuts:
        way = Vector((math.cos(turn) * math.cos(lift), math.sin(turn) * math.cos(lift), math.sin(lift)))
        cut = bmesh.ops.bisect_plane(shape, geom=shape.verts[:] + shape.edges[:] + shape.faces[:],
                                     plane_co=way * far, plane_no=way, clear_outer=True)
        rim = [e for e in cut["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
        if rim:
            bmesh.ops.contextual_create(shape, geom=rim)
    bmesh.ops.remove_doubles(shape, verts=shape.verts, dist=0.004)
    bmesh.ops.dissolve_limit(shape, angle_limit=0.16, verts=shape.verts, edges=shape.edges)
    bmesh.ops.recalc_face_normals(shape, faces=shape.faces)
    big = {tuple(round(c, 3) for c in f.normal) for f in shape.faces}
    bmesh.ops.bevel(shape, geom=shape.edges[:], offset=0.012, segments=1, affect="EDGES", clamp_overlap=True)
    worn = {f.index: f.calc_area() < 0.0045 or tuple(round(c, 3) for c in f.normal) not in big for f in shape.faces}
    mark = shape.faces.layers.int.new("worn")
    tone = shape.faces.layers.float.new("tone")
    shape.faces.index_update()
    for face in shape.faces:
        face[mark] = int(worn.get(face.index, False))
        face[tone] = rng.uniform(0.62, 1.3)
    bmesh.ops.triangulate(shape, faces=shape.faces)
    for _ in range(3):
        long = [e for e in shape.edges if e.calc_length() > 0.05]
        bmesh.ops.subdivide_edges(shape, edges=long, cuts=1)
        bmesh.ops.triangulate(shape, faces=[f for f in shape.faces if len(f.verts) > 3])
    return shape, mark, tone


def paint(at, face, mark, tone):
    if face[mark]:
        near = 0.5 + 0.7 * noise.noise(at * 4.0)
        colour = Vector(SLATE).lerp(Vector(EDGE), max(0.0, min(1.0, near)))
    else:
        colour = Vector(SLATE) * face[tone] * (1.0 + 0.55 * noise.noise(at * 5.0) + 0.45 * noise.noise(at * 14.0))
        # A crack or two runs down through every boulder.
        split = abs(noise.noise(Vector((at.x * 2.6, at.y * 2.6, at.z * 0.7)) + Vector((3, 7, 1))))
        colour = colour.lerp(Vector(DARK), 0.7 * max(0.0, 1.0 - split / 0.035))
    foot = max(0.0, 1.0 - (at.z + 0.08) / 0.12)
    return colour.lerp(Vector(DARK), 0.55 * foot)


def build(n):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    shape, mark, tone = chisel(40 + n * 7)
    hue = shape.loops.layers.float_color.new("Col")
    for face in shape.faces:
        face.smooth = False
        for loop in face.loops:
            loop[hue] = (*paint(loop.vert.co, face, mark, tone), 1.0)
    for vert in shape.verts:
        vert.co.z += 0.08
    mesh = bpy.data.meshes.new("Boulder")
    shape.to_mesh(mesh)
    stuff = bpy.data.materials.new("Slate")
    stuff.use_nodes = True
    shade = stuff.node_tree.nodes["Principled BSDF"]
    shade.inputs["Roughness"].default_value = 0.92
    tint = stuff.node_tree.nodes.new("ShaderNodeVertexColor")
    tint.layer_name = "Col"
    stuff.node_tree.links.new(tint.outputs["Color"], shade.inputs["Base Color"])
    mesh.materials.append(stuff)
    thing = bpy.data.objects.new("Boulder", mesh)
    bpy.context.collection.objects.link(thing)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "boulder_%d.glb" % n), export_format="GLB",
                              export_yup=True, export_vertex_color="MATERIAL")
    print("ROCK", n, "faces", len(mesh.polygons))


for each in range(COUNT):
    build(each)
