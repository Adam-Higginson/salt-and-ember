"""The broken-off trunk the owl comes to beside the listening seat (#1238).

    blender -b --factory-startup --python snag.py -- <old_stump_1.glb> <out.glb>

It wears the bark and the cut wood of the wood's own stumps, so those pictures stay private and so
does what this makes. Splinters stand up at the back (-X here, -Z in Godot) and the front is broken
low, which is where the owl sits.
"""
import math
import random
import sys

import bpy
from mathutils import Vector

SRC, OUT = sys.argv[sys.argv.index("--") + 1:][:2]
TALL, AROUND, UP = 2.05, 22, 18
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
stump = next(o for o in bpy.context.scene.objects if o.type == "MESH")
bark, cut = [next(m for m in stump.data.materials if k in m.name) for k in ("Bark", "Cut")]
for o in list(bpy.context.scene.objects):
    bpy.data.objects.remove(o)
rnd = random.Random(7)
verts, faces, uvs, mats = [], [], [], []


def quad(ids, uv, mat):
    faces.append(ids); uvs.append(uv); mats.append(mat)


def tube(path, radii, around, lobes, ragged, wraps):
    """A bark tube along path. ragged(angle) is how far past its end each strand has torn."""
    rings = []
    run = 0.0
    along = []
    for i, p in enumerate(path):
        run += (p - path[i - 1]).length if i else 0.0
        along.append(run)
        ahead = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        side = ahead.cross(Vector((0, 1, 0)) if abs(ahead.y) < .8 else Vector((1, 0, 0))).normalized()
        other = ahead.cross(side)
        ring = []
        for k in range(around):
            a = math.tau * k / around
            r = radii[i] * (1 + lobes(a, i / (len(path) - 1)))
            q = p + (side * math.cos(a) + other * math.sin(a)) * r
            if i == len(path) - 1:
                q += ahead * ragged(a) - (side * math.cos(a) + other * math.sin(a)) * r * .25 * min(1, ragged(a) * 4)
            ring.append(len(verts)); verts.append(q)
        rings.append(ring)
    for i in range(len(rings) - 1):
        for k in range(around):
            n = (k + 1) % around
            u0, u1, v0, v1 = wraps * k / around, wraps * (k + 1) / around, along[i] * .55, along[i + 1] * .55
            quad((rings[i][k], rings[i][n], rings[i + 1][n], rings[i + 1][k]), ((u0, v0), (u1, v0), (u1, v1), (u0, v1)), 0)
    # Torn pale wood inside the break, dished.
    ahead = (path[-1] - path[-2]).normalized()
    low = len(verts); verts.append(path[-1] - ahead * radii[-1] * .15)
    inner = []
    for k in range(around):
        inner.append(len(verts)); verts.append(path[-1].lerp(verts[rings[-1][k]], .62) - ahead * .01)
    for k in range(around):
        n = (k + 1) % around
        a, b = math.tau * k / around, math.tau * n / around
        rim = [(.5 + .46 * math.cos(t), .5 + .46 * math.sin(t)) for t in (a, b)]
        mid = [(.5 + .28 * math.cos(t), .5 + .28 * math.sin(t)) for t in (a, b)]
        quad((rings[-1][k], rings[-1][n], inner[n], inner[k]), (rim[0], rim[1], mid[1], mid[0]), 1)
        quad((inner[k], inner[n], low), (mid[0], mid[1], (.5, .5)), 1)


def trunk_at(t):
    return Vector((.05 * math.sin(2.6 * t), .07 * t * t - .03 * math.sin(4 * t), TALL * t))


shapes = [(rnd.uniform(0, math.tau), n, s) for n, s in ((3, .07), (5, .05), (9, .03))]


def grain(a, t):
    roots = .55 * max(0, 1 - t * 6) * max(0, math.cos(2.5 * a + .6)) ** 2
    return roots + sum(s * math.sin(n * a + p + 1.4 * t) for p, n, s in shapes)


teeth = [rnd.uniform(.0, 1) for _ in range(AROUND)]


def splinter(a):
    # Which way this strand faces: the back stands, the front tore low.
    k = round(a / math.tau * AROUND) % AROUND
    q = Vector((math.cos(a), math.sin(a)))
    back = max(0, q.dot(BACK))
    return .03 * teeth[k] + back ** 2 * (.10 + .26 * teeth[k])


path = [trunk_at(i / UP) for i in range(UP + 1)]
first = (path[1] - path[0]).normalized()
side = (path[-1] - path[-2]).normalized().cross(Vector((0, 1, 0))).normalized()
other = (path[-1] - path[-2]).normalized().cross(side)
BACK = Vector((side.dot(Vector((-1, 0, 0))), other.dot(Vector((-1, 0, 0)))))
radii = [.15 + .05 * (1 - i / UP) + .09 * math.exp(-i / 1.6) for i in range(UP + 1)]
path[0].z -= .12
tube(path, radii, AROUND, grain, splinter, 2)
for height, to, size in ((.62, [(0, 0, 0), (.02, .20, .07), (.00, .37, .20), (-.03, .47, .38)], .062), (.79, [(0, 0, 0), (-.04, -.16, .05), (-.05, -.28, .13)], .046)):
    at = trunk_at(height)
    bits = [at + Vector(p) for p in to]
    fine = [bits[0]] + [a.lerp(b, f) for a, b in zip(bits, bits[1:]) for f in (.5, 1)]
    tube(fine, [size * (1.25 - .6 * i / (len(fine) - 1)) for i in range(len(fine))], 9,
         lambda a, t: .10 * math.sin(3 * a + 2 * t), lambda a: .05 * max(0, math.sin(a * 2 + 1)), 1)

mesh = bpy.data.meshes.new("OldSnag")
mesh.from_pydata([tuple(v) for v in verts], [], faces)
mesh.materials.append(bark); mesh.materials.append(cut)
layer = mesh.uv_layers.new(name="UVMap")
for poly, uv, mat in zip(mesh.polygons, uvs, mats):
    poly.material_index = mat; poly.use_smooth = mat == 0
    for loop, at in zip(poly.loop_indices, uv):
        layer.data[loop].uv = at
ob = bpy.data.objects.new("OldSnag", mesh)
bpy.context.scene.collection.objects.link(ob)
bpy.context.view_layer.objects.active = ob; ob.select_set(True)
bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode="OBJECT")
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, export_image_format="JPEG")
print("SNAG tris", sum(len(p.vertices) - 2 for p in mesh.polygons))
