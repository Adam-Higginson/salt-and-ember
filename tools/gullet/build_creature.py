"""Builds the Gullet (#1180): cuts up the sculpt, gives it a throat, eyes, lids and eight feelers,
rigs it and animates it. One command, from the sculpt to the file the game loads:

    blender -b -P tools/gullet/build_creature.py -- [--tris 150000]

Reads  assets/third_party/tripo/gullet/source/body_frontrear.glb (tools/gullet/decode.mjs)
Writes assets/third_party/tripo/gullet/gullet.glb, and source/gullet.blend to open and look at.

Blender's -Y is the way it faces (+Z in Godot), in metres, with the keel of its chin at z = 0.
Every bone is drawn along +Y with no roll, so a pose's X, Y and Z are always the creature's own.
"""
import math
import os
import sys
from collections import deque

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from stones import Stones  # noqa: E402

ART = os.path.join(HERE, "..", "..", "assets", "third_party", "tripo", "gullet")
SCALE = 48.5
FPS = 30
TAU = math.tau
# x, z, half width, and how wide it opens. Uneven, as in the painting.
EYES = [(-3.2, 12.72, 0.98, 0.5), (3.2, 12.72, 0.98, 0.34), (-5.1, 11.15, 0.66, 0.44), (5.05, 11.15, 0.66, 0.3)]
# How far back in its socket each eye sits, in half widths.
DEEP = 0.95
# Where each feeler goes, as points to run a curve through, for the right side. Mirrored for the left.
FEELERS = [
    [(2.9, -4.6, 5.0), (2.7, -7.2, 4.5), (3.6, -9.4, 3.3), (6.0, -10.6, 2.9), (8.6, -11.2, 3.3), (11.2, -11.9, 4.5), (13.0, -12.2, 6.3), (12.3, -12.4, 7.6), (11.0, -12.3, 7.3)],
    [(4.0, -5.6, 5.6), (4.4, -7.8, 4.7), (6.0, -9.0, 3.4), (8.8, -9.2, 3.1), (11.8, -9.0, 4.0), (14.6, -9.4, 5.6), (17.0, -10.4, 6.2), (19.0, -11.6, 5.0), (20.0, -12.4, 3.6)],
    [(1.6, -3.8, 4.4), (1.3, -6.6, 3.9), (1.9, -8.9, 3.0), (3.6, -10.3, 2.9), (5.0, -11.4, 3.5), (5.9, -12.1, 4.7), (5.4, -12.5, 5.7), (4.5, -12.3, 5.4)],
    [(12.0, -2.0, 0.0), (13.0, -4.6, 4.6), (14.6, -6.8, 8.0), (16.8, -8.8, 8.9), (19.0, -10.8, 7.2), (19.8, -12.6, 4.6), (19.0, -14.0, 3.3), (17.7, -14.2, 3.6)],
]
THICK = [0.62, 0.7, 0.46, 0.72]
JOINTS = 14


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def option(name, default):
    return type(default)(sys.argv[sys.argv.index(name) + 1]) if name in sys.argv else default


def load():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(ART, "source", "body_frontrear.glb"))
    body = next(o for o in bpy.context.scene.objects if o.type == "MESH")
    body.parent = None
    body.data.transform(Matrix.Translation((0, 0, 5.6 - 0.244 * SCALE)) @ Matrix.Rotation(-math.pi / 2, 4, "Z")
                        @ Matrix.Scale(SCALE, 4) @ body.matrix_world)
    body.matrix_world = Matrix()
    body.name = "Body"
    for o in list(bpy.context.scene.objects):
        if o != body:
            bpy.data.objects.remove(o)
    bpy.context.view_layer.objects.active = body
    body.select_set(True)
    return body


def thin(body, tris):
    bm = bmesh.new()
    bm.from_mesh(body.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=2e-4)
    bm.to_mesh(body.data)
    bm.free()
    less = body.modifiers.new("less", "DECIMATE")
    less.ratio = tris / len(body.data.polygons)
    bpy.ops.object.modifier_apply(modifier="less")


def face_colours(mesh):
    image = next(n.image for n in mesh.materials[0].node_tree.nodes
                 if n.type == "TEX_IMAGE" and n.image.colorspace_settings.name == "sRGB")
    w, h = image.size
    px = np.empty(w * h * 4, np.float32)
    image.pixels.foreach_get(px)
    px = px.reshape(h, w, 4)
    uv = np.empty(len(mesh.loops) * 2, np.float32)
    mesh.uv_layers[0].data.foreach_get("uv", uv)
    at = uv.reshape(-1, 2).reshape(-1, 3, 2).mean(1)
    return px[(at[:, 1] * h).astype(int) % h, (at[:, 0] * w).astype(int) % w, :3]


def cut(body):
    """Takes off the old feelers, rings and eyes, and opens the back of the throat."""
    tint = face_colours(body.data)
    bm = bmesh.new()
    bm.from_mesh(body.data)
    bm.faces.ensure_lookup_table()
    c = np.array([f.calc_center_median() for f in bm.faces])
    gone = np.zeros(len(c), bool)
    # The feelers touch nothing below three metres, so a flood from their ends finds them all.
    queue = deque(np.nonzero(c[:, 2] < -0.6)[0].tolist())
    gone[list(queue)] = True
    while queue:
        for e in bm.faces[queue.popleft()].edges:
            for g in e.link_faces:
                if not gone[g.index] and c[g.index, 2] < 3.0:
                    gone[g.index] = True
                    queue.append(g.index)
    brass = (tint[:, 0] > tint[:, 2] * 1.1) & (tint[:, 0] > 0.06)
    for s in (-1, 1):
        x = c[:, 0] * s
        ring = (x > 6.6) & (x < 9.4) & (c[:, 2] > 4.6) & (c[:, 2] < 9.0) & (c[:, 1] < -7.2)
        gone |= ring & (brass | (c[:, 1] < -7.75))
    white = tint.min(1) > 0.4
    fronts = []
    for x, z, half, _ in EYES:
        on = (((c[:, 0] - x) / (half * 1.12)) ** 2 + ((c[:, 2] - z) / (half * 0.62)) ** 2 < 1) & (c[:, 1] < -7.5) & white
        fronts.append(float(np.percentile(c[on, 1], 20)))
        gone |= on
    # It was modelled with stubs of arms. It gets a pair of coils instead (see scales).
    gone |= (abs(c[:, 0]) > 12.9) & (c[:, 2] < 10.5) & (c[:, 1] < 6.0)
    throat = (np.hypot(c[:, 0], c[:, 2] - 4.9) < 3.4) & (c[:, 1] > -0.4) & (c[:, 1] < 6.0)
    gone |= throat
    bmesh.ops.delete(bm, geom=[bm.faces[i] for i in np.nonzero(gone)[0]], context="FACES")
    # Loose crumbs the cuts left.
    bm.verts.ensure_lookup_table()
    seen = set()
    for v in bm.verts:
        if v.index in seen:
            continue
        seen.add(v.index)
        bit, stack = [v], [v]
        while stack:
            for e in stack.pop().link_edges:
                for w in e.verts:
                    if w.index not in seen:
                        seen.add(w.index)
                        bit.append(w)
                        stack.append(w)
        if len(bit) < 400:
            for w in bit:
                w.tag = True
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.tag], context="VERTS")
    # Close the small holes: the feelers' roots and the rings' pegs. Eyes and throat have their own.
    holes = []
    for e in bm.edges:
        if e.is_boundary:
            p = (e.verts[0].co + e.verts[1].co) / 2
            if p.y < -4 and p.z < 10.6 and (p.z < 3.4 or abs(p.x) > 6.3):
                holes.append(e)
    bmesh.ops.holes_fill(bm, edges=holes, sides=0)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])
    bm.to_mesh(body.data)
    bm.free()
    return fronts


def material(name, colour, rough=0.6):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*colour, 1)
    b.inputs["Roughness"].default_value = rough
    return m


def mesh_object(name, verts, faces, uvs, mat):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([tuple(v) for v in verts], [], faces)
    layer = mesh.uv_layers.new(name="UVMap")
    for p in mesh.polygons:
        p.use_smooth = True
        for k, loop in enumerate(p.loop_indices):
            layer.data[loop].uv = uvs(p.index, k)
    mesh.materials.append(mat)
    o = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(o)
    return o


def tube(name, path, radii, sides, mat, inside=False, squash=1.0):
    """A tube through [path]. UVs: u round it, v along it in metres."""
    path = [Vector(p) for p in path]
    n = len(path)
    side = Vector((1, 0, 0))
    verts, along = [], [0.0]
    for i, p in enumerate(path):
        way = (path[min(i + 1, n - 1)] - path[max(i - 1, 0)]).normalized()
        side = (side - way * side.dot(way)).normalized()
        up = way.cross(side)
        for k in range(sides):
            a = TAU * k / sides
            verts.append(p + (side * math.cos(a) + up * math.sin(a) * squash) * radii[i])
        if i:
            along.append(along[-1] + (p - path[i - 1]).length)
    faces = []
    for i in range(n - 1):
        for k in range(sides):
            f = (i * sides + k, i * sides + (k + 1) % sides, (i + 1) * sides + (k + 1) % sides, (i + 1) * sides + k)
            faces.append(f[::-1] if inside else f)

    def uvs(f, k):
        i, s = divmod(f, sides)
        pair = [(s, i), (s + 1, i), (s + 1, i + 1), (s, i + 1)]
        u, j = (pair[::-1] if inside else pair)[k]
        return u / sides, along[j]
    return mesh_object(name, verts, faces, uvs, mat)


def curve(points, count):
    """Catmull-Rom through [points], evenly spaced."""
    p = [Vector(q) for q in points]
    p = [p[0] * 2 - p[1]] + p + [p[-1] * 2 - p[-2]]
    fine = []
    for i in range(1, len(p) - 2):
        for s in range(40):
            t = s / 40
            fine.append(0.5 * ((2 * p[i]) + (p[i + 1] - p[i - 1]) * t + (2 * p[i - 1] - 5 * p[i] + 4 * p[i + 1] - p[i + 2]) * t * t
                               + (3 * p[i] - p[i - 1] - 3 * p[i + 1] + p[i + 2]) * t ** 3))
    fine.append(p[-2])
    run = [0.0]
    for a, b in zip(fine, fine[1:]):
        run.append(run[-1] + (b - a).length)
    out, j = [], 0
    for i in range(count):
        want = run[-1] * i / (count - 1)
        while j < len(run) - 2 and run[j + 1] < want:
            j += 1
        out.append(fine[j].lerp(fine[j + 1], min(1, (want - run[j]) / max(1e-6, run[j + 1] - run[j]))))
    return out


def lid(name, half, top, mat):
    """Half a stone shell over an eye, hinged along X at its centre."""
    r, rows, cols = half * 1.07, 7, 20
    verts, faces = [], []
    for layer in (1.0, 0.9):
        for i in range(rows + 1):
            up = (math.pi * 0.56) * i / rows - 0.06
            for k in range(cols + 1):
                a = math.pi * k / cols
                v = Vector((-math.cos(a), -math.sin(a) * math.cos(up), math.sin(a) * math.sin(up))) * r * layer
                verts.append(v if top else Vector((v.x, v.y, -v.z)))
    step = cols + 1
    off = (rows + 1) * step
    for i in range(rows):
        for k in range(cols):
            f = (i * step + k, i * step + k + 1, (i + 1) * step + k + 1, (i + 1) * step + k)
            faces.append(f if top else f[::-1])
            b = tuple(q + off for q in f)
            faces.append(b[::-1] if top else b)
    for k in range(cols):
        f = (k, k + off, k + 1 + off, k + 1)
        faces.append(f if top else f[::-1])
    return mesh_object(name, verts, faces, lambda f, k: (0.5, 0.5), mat)


def rig(fronts):
    data = bpy.data.armatures.new("Rig")
    arm = bpy.data.objects.new("Rig", data)
    bpy.context.scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")

    def bone(name, at, parent=None):
        b = data.edit_bones.new(name)
        b.head = at
        b.tail = Vector(at) + Vector((0, 0.5, 0))
        b.roll = 0
        b.parent = data.edit_bones[parent] if parent else None
    bone("root", (0, 0, 0))
    bone("body", (0, 2, 4), "root")
    bone("brow", (0, 3.0, 7.6), "body")
    bone("chin", (0, 1.0, 4.0), "body")
    for s, side in ((-1, "l"), (1, "r")):
        bone("arm_" + side, (11.0 * s, 0.5, 7.0), "body")
        bone("fore_" + side, (15.2 * s, 0.5, 7.2), "arm_" + side)
        bone("hand_" + side, (19.2 * s, 0.5, 6.9), "fore_" + side)
    for s, side in ((-1, "l"), (1, "r")):
        last = "root"
        for j, (x, h, z) in enumerate((COIL[0][0], COIL[2][0], COIL[4][0])):
            bone(f"coil_{side}_{j}", (x * s, -z - 7.55, h + WATER_AT), last)
            last = f"coil_{side}_{j}"
    for i, (x, z, half, _) in enumerate(EYES):
        at = (x, fronts[i] + half * DEEP, z)
        for part in ("eye", "lid_top", "lid_low"):
            bone(f"{part}_{i}", at, "brow" if part == "eye" else f"eye_{i}")
    for k, points in enumerate(FEELERS):
        for s, side in ((-1, "l"), (1, "r")):
            path = curve([(p[0] * s, p[1], p[2]) for p in points], JOINTS + 1)
            for j in range(JOINTS):
                bone(f"feel_{k}{side}_{j:02d}", path[j], f"feel_{k}{side}_{j - 1:02d}" if j else ("body" if k == 3 else "chin"))
    bpy.ops.object.mode_set(mode="OBJECT")
    for b in arm.pose.bones:
        b.rotation_mode = "XYZ"
    return arm


def bind(o, arm, weights):
    """[weights]: bone name -> one weight for each vertex."""
    for name, w in weights.items():
        group = o.vertex_groups.new(name=name)
        for i in np.nonzero(w > 0.002)[0]:
            group.add([int(i)], float(w[i]), "REPLACE")
    o.parent = arm
    o.modifiers.new("rig", "ARMATURE").object = arm


def points_of(o):
    v = np.empty(len(o.data.vertices) * 3)
    o.data.vertices.foreach_get("co", v)
    return v.reshape(-1, 3)


def rest_uv(o):
    v = points_of(o)
    # Where each point is at rest, for the shader's own stone to stay put on it as it moves.
    still = o.data.uv_layers.new(name="Rest").data
    for loop in o.data.loops:
        p = v[loop.vertex_index]
        still[loop.index].uv = (p[0] + p[1] * 0.6, p[2] - p[1] * 0.25)


def holds(v):
    """How much each bone has of each point of the shell."""
    x, y, z = abs(v[:, 0]), v[:, 1], v[:, 2]
    w = {}
    # The stumps of the arms it was modelled with belong to the rest of it.
    arms = np.zeros(len(v))
    fore, hand = smooth(13.8, 16.4, x), smooth(18.0, 20.2, x)
    front = smooth(4.0, -3.0, y)
    # The arch and brow lift together, like an upper jaw. The chin drops.
    arch = front * np.maximum(smooth(5.6, 7.6, z), smooth(-8.0, -8.8, y) * smooth(3.2, 4.4, z))
    chin = front * smooth(4.6, 3.0, z) * smooth(8.5, 6.5, x) * (1 - arch)
    rest = 1 - arms
    w["brow"] = arch * rest
    w["chin"] = chin * rest
    w["body"] = rest * (1 - arch - chin)
    for s, side in ((-1, "l"), (1, "r")):
        here = arms * (v[:, 0] * s > 0)
        w["arm_" + side] = here * (1 - fore)
        w["fore_" + side] = here * fore * (1 - hand)
        w["hand_" + side] = here * hand
    return w


def masonry(arm):
    """The cut stone it wears: the blocks of the arch round its jaw, and the stepped temple on its
    back. Every block is rigid, so the courses open a little as it moves."""
    grey = material("Masonry", (0.1, 0.12, 0.14), 0.7)
    arch, home = Stones(11), (0.0, 4.9)
    for inner, outer, count, proud in ((5.65, 6.95, 13, 0.0),):
        cuts = [math.radians(-16 + 212 * (i + arch.rng.uniform(-0.12, 0.12) * (0 < i < count)) / count) for i in range(count + 1)]
        for a0, a1 in zip(cuts, cuts[1:]):
            r1 = outer + arch.rng.uniform(-0.12, 0.16)
            shape = []
            for r, way in ((r1, 1), (inner, -1)):
                edge = [a0 + 0.008 + (a1 - a0 - 0.016) * i / 4 for i in range(5)][::way]
                shape += [(home[0] + math.cos(a) * r * 1.05, home[1] + math.sin(a) * r) for a in edge]
            front = 8.7 + 2.0 * max(0.0, math.sin((a0 + a1) / 2)) + proud + arch.rng.uniform(-0.1, 0.1)
            arch.block(shape, front, front - 2.0, bevel=0.16, rough=0.09, tilt=0.03)
    ring = arch.finish("Arch", grey)
    # It was laid flat, facing up. Stand it up to face the way the creature does.
    ring.data.transform(Matrix.Rotation(math.pi / 2, 4, "X"))
    v = points_of(ring)
    whole = np.array(v)
    for first, past in arch.each:
        whole[first:past] = v[first:past].mean(0)
    rest_uv(ring)
    bind(ring, arm, holds(whole))

    back = Stones(12)
    # Floor of each step, half its width, and how far forward its middle comes.
    steps = [(2.5, 21.5, -2.4), (6.2, 20.0, -2.2), (9.4, 18.0, -2.4), (12.3, 15.8, -2.6), (14.9, 13.4, -1.8),
             (17.3, 11.0, -0.8), (19.5, 8.6, 0.4), (21.5, 6.2, 1.6), (23.3, 3.8, 2.8)]
    for k, (floor, half, front) in enumerate(steps):
        roof = steps[k + 1][0] if k + 1 < len(steps) else floor + 1.5
        deep = 8.0 - front
        for low, high, out, size in ((floor - 0.3, roof - 0.55, 0.0, 1.9), (roof - 0.55, roof, 0.4, 2.7)):
            count = max(5, round(math.pi * half * 0.82 / size))
            cuts = [math.pi * (i + back.rng.uniform(-0.2, 0.2) * (0 < i < count)) / count for i in range(count + 1)]
            for a0, a1 in zip(cuts, cuts[1:]):
                worn = back.rng.random()
                # The throat goes back through here.
                if low < 11.0 and abs(math.cos((a0 + a1) / 2)) * half < 7.4:
                    continue
                # Some have gone, and some have slipped.
                if worn < 0.045:
                    continue
                push = out + back.rng.uniform(-0.14, 0.14) - (0.35 if worn < 0.12 else 0.0)
                shape = []
                for more, way in ((push, 1), (-2.8, -1)):
                    for a in [a0 + 0.003 + (a1 - a0 - 0.006) * i / 3 for i in range(4)][::way]:
                        shape.append((math.cos(a) * (half + more), 8.0 - math.sin(a) * (deep + more)))
                back.block(shape[::-1], high + back.rng.uniform(-0.05, 0.05), low, bevel=0.13, rough=0.08, tilt=0.008)
    temple = back.finish("Temple", grey)
    rest_uv(temple)
    bind(temple, arm, {"body": np.ones(len(temple.data.vertices))})
    return temple


# One of its great arms, from behind it, up over and down into the water before it: how far out,
# how high over the water, and how far in front of the mouth. Then how thick it is there.
COIL = [((23.0, -3.5, -2.5), 2.2), ((21.0, 2.2, -1.6), 2.45), ((18.0, 5.0, -0.3), 2.6), ((14.8, 4.1, 1.4), 2.35),
        ((12.3, 1.1, 3.0), 1.95), ((10.6, -2.2, 4.2), 1.6), ((9.6, -5.5, 5.0), 1.2)]
WATER_AT = 2.65


def scales(arm):
    """Its great arms: bands of basalt lapped like a lobster's tail round a coil that stands out of
    the water. Each slab is laid flat, then bent round it, and stays rigid as it moves."""
    grey = bpy.data.materials["Masonry"]
    rings = 121
    for s, side in ((-1, "l"), (1, "r")):
        laid = Stones(21 + s)
        path = curve([(x * s, -z - 7.55, h + WATER_AT) for (x, h, z), _ in COIL], rings)
        length = sum((q - p).length for p, q in zip(path, path[1:]))
        thick = [float(np.interp(i / (rings - 1), np.linspace(0, 1, len(COIL)), [r for _, r in COIL])) for i in range(rings)]
        # What shows between the bands.
        core = tube(f"Scales_core_{side}", path, [r * 0.93 for r in thick], 20, grey)
        mark = core.data.color_attributes.new("Col", "FLOAT_COLOR", "CORNER").data
        for one in mark:
            one.color = (0.15, 0.4, 0.3, 1.0)
        rest_uv(core)
        bind(core, arm, coil_holds(np.repeat(np.linspace(0, 1, rings), 20), side))

        def on(along, a, high):
            u = min(max(along / length, 0.0), 1.0) * (rings - 1)
            i = min(int(u), rings - 2)
            at, way = path[i].lerp(path[i + 1], u - i), (path[min(i + 3, rings - 1)] - path[max(i - 2, 0)]).normalized()
            across = way.cross(Vector((0, 0, 1))).normalized()
            up = across.cross(way).normalized()
            r = thick[i] + high
            return at + (across * math.cos(a) + up * math.sin(a)) * r

        start, spots, count = 0.0, [], 8
        while start < length - 0.6:
            long = laid.rng.uniform(1.25, 1.5)
            cuts = [TAU * (i + 0.5 + laid.rng.uniform(-0.06, 0.06)) / count for i in range(count)]
            proud = laid.rng.uniform(-0.02, 0.05)
            for a0, a1 in zip(cuts, cuts[1:] + [cuts[0] + TAU]):
                n = 5
                edge = [a0 + 0.01 + (a1 - a0 - 0.02) * i / n for i in range(n + 1)]
                # The free end of each is rounded a little, like a fingernail.
                bow = [0.14 * math.sin(math.pi * i / n) + laid.rng.uniform(-0.04, 0.04) for i in range(n + 1)]
                shape = [(a * 2.2, 0.0) for a in edge] + [(a * 2.2, long + b) for a, b in list(zip(edge, bow))[::-1]]
                laid.block(shape, 0.2 + proud + laid.rng.uniform(-0.02, 0.02), -0.2, shade=laid.rng.uniform(0.25, 0.55), bevel=0.1, rough=0.05, tilt=0.006)
                spots.append(start)
            start += long * 0.72
        each = laid.each
        o = laid.finish("Scales_" + side, grey)
        v = points_of(o)
        flat, share = np.array(v), np.zeros(len(v))
        for (first, past), begins in zip(each, spots):
            for i in range(first, past):
                a, along, high = v[i, 0] / 2.2, v[i, 1], v[i, 2]
                # Each band rides up over the next.
                v[i] = on(begins + along, a, high + along * 0.2)
            share[first:past] = (begins + 0.7) / length
            # Each has its own piece of the grain, laid as it was before it was bent.
            flat[first:past] += (begins * 1.7, begins * 2.3, 0)
        o.data.vertices.foreach_set("co", v.ravel())
        o.data.update()
        # Bending can turn them inside out.
        outward = 0.0
        for p in o.data.polygons:
            near = min(path[::6], key=lambda q: (q - p.center).length_squared)
            outward += p.normal.dot(p.center - near)
        if outward < 0:
            o.data.flip_normals()
        rest = o.data.uv_layers.new(name="Rest").data
        for loop in o.data.loops:
            rest[loop.index].uv = flat[loop.vertex_index][:2] + flat[loop.vertex_index][2] * 0.7
        bind(o, arm, coil_holds(share, side))


def coil_holds(share, side):
    """Three bones to a coil: behind, over the top, and where it goes in."""
    top, foot = smooth(0.25, 0.5, share), smooth(0.55, 0.8, share)
    return {f"coil_{side}_0": 1 - top, f"coil_{side}_1": top * (1 - foot), f"coil_{side}_2": foot}


def falls(shells, arm):
    """Water coming off its terraces: sheets that lie on the shell from step to step.
    UVs: u across it, v down it in metres."""
    from mathutils.bvhtree import BVHTree
    points, sides = [], []
    for o in shells:
        sides += [tuple(i + len(points) for i in p.vertices) for p in o.data.polygons]
        points += [v.co.copy() for v in o.data.vertices]
    tree = BVHTree.FromPolygons(points, sides)
    water = material("Falls", (0.6, 0.8, 0.85), 0.1)
    verts, faces, spots = [], [], []
    # Where it crosses the front, how wide, and how high it starts, each side.
    for x, wide, top in ((-5.6, 1.8, 21.3), (-10.9, 3.2, 17.1), (-13.9, 2.0, 14.7), (-1.5, 1.6, 23.1), (-17.4, 1.8, 9.2),
                         (4.9, 1.6, 21.3), (8.0, 1.9, 19.3), (12.3, 3.0, 14.7), (16.0, 2.0, 12.1), (2.4, 1.1, 23.1)):
        cols, rows, first = 9, 130, len(verts)
        # Nothing runs down its face: those end behind the brow.
        foot = 1.5 if abs(x) > 9.5 else 14.3
        for k in range(cols + 1):
            far, run, last = None, 0.0, None
            for i in range(rows + 1):
                z = top - (top - foot) * i / rows
                # It spreads as it comes down.
                at = x * (1 + 0.1 * i / rows) + wide * 1.3 * (k / cols - 0.5) * (1 + 0.35 * i / rows)
                hit = tree.ray_cast(Vector((at, -40, z)), Vector((0, 1, 0)), 48)[0]
                reach = hit.y - 0.14 if hit else 8.0
                far = reach if far is None else min(far, reach)
                p = Vector((at, far, z))
                run += (p - last).length if last else 0.0
                last = p
                verts.append(p)
                spots.append((k / cols, run))
        for k in range(cols):
            for i in range(rows):
                q = first + k * (rows + 1) + i
                faces.append((q, q + 1, q + rows + 2, q + rows + 1))
    o = mesh_object("Falls", verts, faces, lambda f, k: spots[faces[f][k]], water)
    bind(o, arm, {"body": np.ones(len(verts))})


def surface_of(shells):
    from mathutils.bvhtree import BVHTree
    points, sides = [], []
    for o in shells:
        sides += [tuple(i + len(points) for i in p.vertices) for p in o.data.polygons]
        points += [v.co.copy() for v in o.data.vertices]
    return BVHTree.FromPolygons(points, sides)


def furnish(arm, fronts, shells):
    stone = material("LidStone", (0.07, 0.1, 0.13), 0.75)
    pale = material("Eye", (0.8, 0.87, 0.87), 0.15)
    flesh = material("Feeler", (0.17, 0.2, 0.32), 0.3)
    dark = material("Throat", (0.035, 0.06, 0.08), 0.5)
    # Down the throat: real rings, closing in faster than they should so it looks endless.
    path, radii = [], []
    for i in range(92):
        t = i / 91
        path.append((0, -1.0 + 13.2 * t ** 0.92, 4.9 - 0.5 * t))
        ring = abs(math.sin(t ** 0.62 * math.pi * 17))
        radii.append((3.75 * (1 - t) ** 0.72 + 0.34) * (0.9 + 0.12 * ring ** 0.5))
    throat = tube("Throat", path, radii, 40, dark, inside=True)
    n = len(throat.data.vertices)
    bind(throat, arm, {"body": np.ones(n)})
    # A dark wall behind its face, round the throat. Its blocks open as it heaves, and you would see
    # out through the back of it.
    verts, faces = [], []
    for k in range(40):
        a = math.tau * k / 40
        for r in (2.4, 9.5):
            verts.append((math.cos(a) * r, 7.0, 4.6 + math.sin(a) * r))
        faces.append((2 * k, 2 * k + 1, (2 * k + 3) % 80, (2 * k + 2) % 80))
    wall = mesh_object("Backing", verts, faces, lambda f, k: (0.5, 0.5), dark)
    bind(wall, arm, {"body": np.ones(len(verts))})
    # What the armour was hiding: soft, ribbed flesh over each cheek.
    raw = material("Wound", (0.3, 0.12, 0.16), 0.25)
    tree, grey = surface_of(shells), bpy.data.materials["Masonry"]
    for d, side in ((-1, "l"), (1, "r")):
        rows, cols, verts, faces = 34, 34, [], []
        # It lies in the rock where the plate was: along the face of it, evened out.
        def face(x, z):
            hit = tree.ray_cast(Vector((x, -40, z)), Vector((0, 1, 0)), 48)[0]
            return hit.y if hit else -5.0
        deep = np.array([[face(d * (8.3 + 2.5 * (k / cols * 2 - 1)), 6.9 + 2.7 * (i / rows * 2 - 1)) for k in range(cols + 1)] for i in range(rows + 1)])
        for _ in range(14):
            wide = np.pad(deep, 1, mode="edge")
            deep = (wide[:-2, 1:-1] + wide[2:, 1:-1] + wide[1:-1, :-2] + wide[1:-1, 2:] + 2 * deep) / 6
        front = float(deep.min())
        for i in range(rows + 1):
            for k in range(cols + 1):
                u, v = k / cols * 2 - 1, i / rows * 2 - 1
                out = max(0.0, 1 - u * u - v * v) ** 0.5
                rib = 0.16 * abs(math.sin(v * 9 + u * u * 1.5 + 0.6 * math.sin(u * 5))) * out
                y = 0.45 * deep[i][k] + 0.55 * front - 0.55 * min(1.0, out * 1.6) - rib + 0.9 * (1 - min(1.0, out * 1.6))
                verts.append((d * (8.3 + u * 2.5), y, 6.9 + v * 2.7))
        for i in range(rows):
            for k in range(cols):
                f = (i * (cols + 1) + k, i * (cols + 1) + k + 1, (i + 1) * (cols + 1) + k + 1, (i + 1) * (cols + 1) + k)
                faces.append(f if d > 0 else f[::-1])
        patch = mesh_object(f"Wound_{side}", verts, faces,
                            lambda f, k: (faces[f][k] % (cols + 1) / cols, faces[f][k] // (cols + 1) / rows), raw)
        bind(patch, arm, {"body": np.ones(len(verts))})
        # And round it the stumps of what the plate was fixed to, broken off.
        broken, count = Stones(40 + d), 11
        for i in range(count):
            a0, a1 = (math.tau * (i + j + broken.rng.uniform(-0.12, 0.12)) / count for j in (0, 1))
            inner, outer = broken.rng.uniform(0.74, 0.86), broken.rng.uniform(1.06, 1.22)
            shape = [(d * 8.3 + math.cos(a) * 2.4 * r, 6.9 + math.sin(a) * 2.6 * r) for r, a in
                     ((outer, a0 + 0.03), (outer * broken.rng.uniform(0.94, 1.04), (a0 + a1) / 2), (outer, a1 - 0.03),
                      (inner, a1 - 0.05), (inner * broken.rng.uniform(0.86, 1.04), (a0 + a1) / 2), (inner, a0 + 0.05))]
            broken.block(shape, -front + 0.75 + broken.rng.uniform(-0.15, 0.3), -front - 1.6, bevel=0.14, rough=0.12, tilt=0.12)
        rim = broken.finish("Rim_" + side, grey)
        rim.data.transform(Matrix.Rotation(math.pi / 2, 4, "X"))
        rest_uv(rim)
        bind(rim, arm, {"body": np.ones(len(rim.data.vertices))})
    for i, (x, z, half, _) in enumerate(EYES):
        at = Vector((x, fronts[i] + half * DEEP, z))
        bpy.ops.mesh.primitive_uv_sphere_add(segments=28, ring_count=16, radius=half * 0.97)
        eye = bpy.context.object
        eye.name = f"Eye_{i}"
        eye.data.name = eye.name
        for p in eye.data.polygons:
            p.use_smooth = True
        eye.data.materials.append(pale)
        layer = eye.data.uv_layers.active.data
        for loop in eye.data.loops:
            c = eye.data.vertices[loop.vertex_index].co / half
            layer[loop.index].uv = (c.x * 0.5 + 0.5, c.z * 0.5 + 0.5)
        eye.data.transform(Matrix.Translation(at))
        bind(eye, arm, {f"eye_{i}": np.ones(len(eye.data.vertices))})
        for top in (True, False):
            shell = lid(f"Lid_{'top' if top else 'low'}_{i}", half, top, stone)
            shell.data.transform(Matrix.Translation(at))
            bind(shell, arm, {f"lid_{'top' if top else 'low'}_{i}": np.ones(len(shell.data.vertices))})
    for k, points in enumerate(FEELERS):
        for s, side in ((-1, "l"), (1, "r")):
            rings = JOINTS * 5 + 1
            path = curve([(p[0] * s, p[1], p[2]) for p in points], rings)
            radii = [THICK[k] * ((1 - i / (rings - 1)) ** 0.75 * 0.9 + 0.1) for i in range(rings)]
            radii[-1] = 0.01
            feeler = tube(f"Feeler_{k}{side}", path, radii, 12, flesh)
            at = np.repeat(np.arange(rings) / 5.0 - 0.5, 12)
            w = {}
            for j in range(JOINTS):
                near = np.clip(1 - abs(np.clip(at, 0, JOINTS - 1) - j), 0, 1)
                w[f"feel_{k}{side}_{j:02d}"] = near
            bind(feeler, arm, w)


# ---- Moving it -----------------------------------------------------------------------------------
#
# A clip is a few poses on named channels, with a time for each. Between them a channel eases, and
# heavy parts arrive late (LAG). The feelers carry a wave that runs from root to tip.
REST = dict(tip=0.0, roll=0.0, turn=0.0, lift=0.0, fore=0.0, brow=0.0, chin=0.0, reach=0.0, up=0.0, bend=0.0,
            slap=0.0, sunk=0.0, wave=1.0, curl=0.0, spread=0.0, sway=1.0, lone=0.0, haul=0.0)
AWAKE = dict(REST, tip=8.0, brow=5.0, chin=5.0, reach=60.0, up=4.0, bend=30.0, slap=10.0, lift=0.9)
ASLEEP = dict(REST, tip=7.0, sunk=62.0, wave=0.25, curl=-10.0, sway=0.25, reach=10.0, up=-34.0)
LAG = dict(reach=0.1, up=0.11, bend=0.16, slap=0.2, lone=0.1, chin=0.05, curl=0.08, spread=0.1)
# Where it pulls, its arms take the strain first and the head follows. Where it breathes, the chin trails.
HAULS = dict(up=-0.15, slap=-0.1, bend=-0.1, haul=-0.17)
LAGS = dict(wrench_l=HAULS, wrench_r=HAULS, stuck=HAULS, drink=dict(chin=0.17), gasp=dict(chin=0.17))


def pose(**more):
    """The waking pose with changes. tip and lift are added to it."""
    return dict(AWAKE, **{k: v + AWAKE[k] if k in ("tip", "lift") else v for k, v in more.items()})


CLIPS = {
    # name: (seconds, loops, [(time, pose, how it gets there)])
    "asleep": (6.0, True, [(0, ASLEEP, "io")]),
    "idle": (6.0, True, [(0, AWAKE, "io"), (1.3, pose(tip=-3, chin=13, brow=8, lift=0.4), "io"), (2.0, pose(tip=-2.6, chin=12, brow=8, lift=0.36), "io"),
                         (3.3, pose(tip=1.5, turn=3, roll=2, chin=3, lift=-0.25, lone=13, slap=2), "io"), (3.75, pose(tip=1.5, turn=3.4, roll=2.6, chin=4, lift=-0.2, lone=-2, slap=16), "in"),
                         (4.7, pose(tip=-2, turn=2, roll=1, chin=11, brow=7, lift=0.3), "io"), (6.0, AWAKE, "io")]),
    "heave": (4.6, False, [(0, ASLEEP, "io"), (0.5, dict(ASLEEP, tip=3.0, lift=-0.35), "io"),
                           (1.15, pose(tip=-3, brow=2, up=24, reach=30, bend=0, slap=-14, lift=-0.9, wave=1.4), "io"),
                           (1.5, pose(tip=2, brow=2, up=0, reach=62, bend=14, slap=16, lift=-1.1, wave=1.6), "in"),
                           (1.7, pose(tip=3, brow=2, up=1, reach=62, bend=18, slap=12, lift=-1.2, wave=1.6), "io"),
                           (2.95, pose(tip=-7, brow=17, chin=10, up=4, lift=0.1, wave=2.2, spread=12), "out"),
                           (3.8, pose(tip=-6, brow=16, chin=9, wave=2.2, spread=10), "io"), (4.6, AWAKE, "io")]),
    "surface": (2.2, False, [(0, dict(ASLEEP, tip=-12, up=-20), "io"), (0.9, pose(tip=-8, up=30, reach=20, slap=-14, lift=0.5, wave=1.6), "out"),
                             (1.3, pose(tip=3, up=0, slap=20, lift=-0.3, wave=1.6), "in"), (2.2, AWAKE, "io")]),
    "aim": (1.3, False, [(0, AWAKE, "io"), (0.7, pose(tip=-14, brow=9, chin=-3, fore=2.0, lift=0.8, up=10, curl=14, wave=0.5), "io"),
                         (1.3, pose(tip=-17.5, brow=14, chin=-5, fore=2.5, lift=0.95, up=12, curl=18, wave=0.3), "io")]),
    "spit": (1.1, False, [(0, pose(tip=-17.5, brow=14, chin=-5, fore=2.5, lift=0.95, up=12, curl=18, wave=0.3), "io"),
                          (0.14, pose(tip=6, brow=19, chin=13, fore=-1.3, lift=-0.1, curl=-16, spread=14), "in"),
                          (0.32, pose(tip=4, brow=15, chin=11, fore=-0.9, curl=-12, spread=12), "out"), (1.1, AWAKE, "io")]),
    "drink_in": (1.3, False, [(0, AWAKE, "io"), (0.7, pose(tip=-9, brow=1, chin=-1, fore=1.2, lift=0.3, up=9, slap=2, curl=10, wave=0.4), "io"),
                              (0.82, pose(tip=-9.5, brow=1, chin=-1, fore=1.25, lift=0.3, up=9, slap=2, curl=10, wave=0.4), "io"),
                              (1.1, pose(tip=6, brow=21, chin=17, fore=-1.2, lift=-0.25, slap=20, curl=-22, wave=1.8, spread=-6), "in"),
                              (1.3, pose(tip=2, brow=18, chin=10, fore=-0.9, lift=-0.15, curl=-20, wave=1.8, spread=-5), "io")]),
    "drink": (2.1, True, [(0, pose(tip=2, brow=18, chin=10, fore=-0.9, lift=-0.15, curl=-20, wave=1.8, sway=1.4, spread=-5), "io"),
                          (1.05, pose(tip=9, brow=22, chin=19, fore=0.6, lift=0.4, up=8, slap=20, lone=9, curl=-25, wave=1.8, sway=1.4, spread=-8), "io"),
                          (1.25, pose(tip=9, brow=22, chin=19, fore=0.6, lift=0.4, up=8, slap=21, lone=11, curl=-25, wave=1.8, sway=1.4, spread=-8), "io"),
                          (1.5, pose(tip=5, brow=19, chin=14, fore=-0.4, lift=0.1, up=1, slap=6, lone=-3, curl=-22, wave=1.8, sway=1.4, spread=-6), "in"),
                          (2.1, pose(tip=2, brow=18, chin=10, fore=-0.9, lift=-0.15, curl=-20, wave=1.8, sway=1.4, spread=-5), "io")]),
    "drink_out": (1.0, False, [(0, pose(tip=2, brow=18, chin=10, fore=-0.9, lift=-0.15, curl=-20, wave=1.8, spread=-5), "io"),
                               (0.16, pose(tip=-1.5, brow=20, chin=16, fore=-0.4, up=7, curl=-16), "io"), (0.36, pose(tip=9, brow=1, chin=-2, fore=-0.6, lift=-0.4, up=-2, slap=20, curl=8), "in"),
                               (0.62, pose(tip=-2, brow=6, chin=7, lift=0.1, slap=6), "io"), (1.0, AWAKE, "io")]),
    "gasp_in": (1.0, False, [(0, AWAKE, "io"), (0.16, pose(tip=-3, brow=8, chin=7, lift=0.25, up=7), "io"), (0.42, pose(tip=10, brow=2, chin=1, fore=-0.9, lift=-0.8, up=-7, slap=19), "in"),
                             (0.72, pose(tip=3, brow=9, chin=9, fore=-0.3, lift=-0.4, up=-4, bend=32, curl=-4, wave=0.5), "io"), (1.0, pose(tip=6, brow=10, chin=8, fore=-0.5, lift=-0.6, up=-6, bend=32, slap=4, curl=-6, wave=0.5), "io")]),
    "gasp": (2.4, True, [(0, pose(tip=6, brow=10, chin=8, fore=-0.5, lift=-0.6, up=-6, bend=32, slap=4, curl=-6, wave=0.5), "io"),
                         (0.95, pose(tip=-1, brow=15, chin=20, fore=0.6, lift=0.35, up=5, bend=32, slap=16, curl=-2, wave=0.5, lone=12), "io"), (1.2, pose(tip=-1, brow=14.5, chin=19, fore=0.6, lift=0.3, up=5, bend=32, slap=16, curl=-2, wave=0.5, lone=13), "io"),
                         (1.42, pose(tip=3, brow=12, chin=13, fore=0.0, lift=-0.2, up=-2, bend=32, slap=8, curl=-4, wave=0.5, lone=-3), "in"),
                         (2.4, pose(tip=6, brow=10, chin=8, fore=-0.5, lift=-0.6, up=-6, bend=32, slap=4, curl=-6, wave=0.5), "io")]),
    "gasp_out": (0.9, False, [(0, pose(tip=6, brow=10, chin=8, fore=-0.5, lift=-0.6, up=-6, bend=32, slap=4, curl=-6, wave=0.5), "io"), (0.16, pose(tip=9, brow=12, chin=14, fore=-0.8, lift=-0.8, up=-8), "io"),
                              (0.42, pose(tip=-7, brow=1, chin=-4, fore=0.7, lift=0.5, up=9, slap=2), "in"), (0.9, AWAKE, "io")]),
    "dive": (2.4, False, [(0, AWAKE, "io"), (0.42, pose(tip=-9, brow=12, up=26, reach=30, lift=0.9, slap=-12, spread=8), "out"),
                          (0.55, pose(tip=-9.5, brow=12, up=28, reach=30, lift=1.0, slap=-14, spread=8), "io"),
                          (1.25, dict(ASLEEP, tip=16, up=6, reach=30, curl=-20, wave=1.2), "io"), (2.4, dict(ASLEEP, tip=22, up=-10, curl=-30, wave=0.6), "io")]),
    "sweep": (2.6, False, [(0, AWAKE, "io"), (0.2, pose(tip=3, turn=4, roll=-2, brow=8, lift=-0.3, slap=16), "io"),
                           (0.95, pose(tip=-4, turn=-19, roll=10, brow=13, fore=1.0, lift=0.5, up=8, reach=52, bend=40, curl=10, haul=-10), "io"),
                           (1.12, pose(tip=-4, turn=-20, roll=10.5, brow=13, fore=1.1, lift=0.5, up=8, reach=52, bend=40, curl=10, haul=-11), "io"),
                           (1.42, pose(tip=5, turn=20, roll=-10, brow=15, fore=-0.8, lift=-0.3, slap=22, reach=54, bend=20, curl=-10, spread=8, haul=10), "in"),
                           (1.85, pose(tip=-1, turn=-4, roll=2, brow=8, lift=0.1, slap=6), "io"), (2.6, AWAKE, "io")]),
    "slam": (2.0, False, [(0, AWAKE, "io"), (1.1, pose(tip=-13, brow=13, fore=0.9, lift=0.7, up=12, curl=8), "io"),
                          (1.38, pose(tip=13, brow=4, fore=-0.8, lift=-0.7, up=-4, bend=42, curl=-8), "in"), (2.0, AWAKE, "io")]),
    "stuck": (1.6, True, [(0, pose(tip=3, brow=9, roll=-1, haul=2, wave=1.9), "io"),
                          (0.95, pose(tip=-10, brow=14, roll=6, turn=7, fore=1.7, up=8, slap=20, bend=20, haul=12, wave=1.9), "io"),
                          (1.12, pose(tip=-10.6, brow=14, roll=6.5, turn=7.5, fore=1.8, up=8, slap=21, bend=20, haul=13, wave=1.9), "io"),
                          (1.28, pose(tip=6, brow=10, chin=10, roll=-4, turn=-2, fore=-0.8, lift=-0.3, slap=0, haul=0, wave=1.9), "in"),
                          (1.6, pose(tip=3, brow=9, roll=-1, haul=2, wave=1.9), "io")]),
    "wrench_l": (1.5, True, [(0, pose(tip=-1, turn=-8, roll=-6, brow=11, chin=8, fore=-0.6, lift=-0.3, haul=-2, wave=1.9), "io"),
                             (0.9, pose(tip=11, turn=4, roll=5, brow=17, chin=16, fore=1.7, lift=-0.1, up=7, slap=22, haul=-12, wave=1.9), "io"),
                             (1.06, pose(tip=11.6, turn=5, roll=6, brow=18, chin=16.5, fore=1.85, lift=-0.1, up=7, slap=23, haul=-13, wave=1.9), "io"),
                             (1.22, pose(tip=-3, turn=-14, roll=-11, brow=10, chin=6, fore=-1.3, lift=-0.4, up=-3, slap=0, haul=0, wave=1.9), "in"),
                             (1.5, pose(tip=-1, turn=-8, roll=-6, brow=11, chin=8, fore=-0.6, lift=-0.3, haul=-2, wave=1.9), "io")]),
    "wrench_r": (1.5, True, [(0, pose(tip=-1, turn=8, roll=6, brow=11, chin=8, fore=-0.6, lift=-0.3, haul=2, wave=1.9), "io"),
                             (0.9, pose(tip=11, turn=-4, roll=-5, brow=17, chin=16, fore=1.7, lift=-0.1, up=7, slap=22, haul=12, wave=1.9), "io"),
                             (1.06, pose(tip=11.6, turn=-5, roll=-6, brow=18, chin=16.5, fore=1.85, lift=-0.1, up=7, slap=23, haul=13, wave=1.9), "io"),
                             (1.22, pose(tip=-3, turn=14, roll=11, brow=10, chin=6, fore=-1.3, lift=-0.4, up=-3, slap=0, haul=0, wave=1.9), "in"),
                             (1.5, pose(tip=-1, turn=8, roll=6, brow=11, chin=8, fore=-0.6, lift=-0.3, haul=2, wave=1.9), "io")]),
    # It sets its arms and heaves back against the chain, and is dragged forward again when they slip.
    "fight": (2.6, True, [(0, pose(tip=-4, turn=-5, roll=3, brow=11, chin=8, fore=-1.6, lift=-0.2, reach=8, bend=32, slap=0), "io"),
                          (0.55, pose(tip=11, turn=-11, roll=7, brow=16, chin=15, fore=1.4, lift=-0.5, up=5, reach=4, bend=38, slap=18), "io"),
                          (0.72, pose(tip=12, turn=-12, roll=8, brow=17, chin=16, fore=1.6, lift=-0.5, up=5, reach=4, bend=38, slap=18), "io"),
                          (0.82, pose(tip=-6, turn=9, roll=-7, brow=20, chin=12, fore=-1.9, lift=0.3, up=-4, reach=14, bend=26, slap=-8), "in"),
                          (1.2, pose(tip=0, turn=5, roll=-3, brow=12, chin=9, fore=-1.1, reach=9, bend=30, slap=2), "out"),
                          (1.85, pose(tip=13, turn=11, roll=-7, brow=16, chin=16, fore=1.6, lift=-0.5, up=5, reach=4, bend=38, slap=19), "io"),
                          (2.06, pose(tip=14, turn=12, roll=-8, brow=17, chin=17, fore=1.8, lift=-0.55, up=5, reach=4, bend=38, slap=19), "io"),
                          (2.17, pose(tip=-7, turn=-8, roll=6, brow=20, chin=11, fore=-2.0, lift=0.3, up=-4, reach=14, bend=26, slap=-8), "in"),
                          (2.6, pose(tip=-4, turn=-5, roll=3, brow=11, chin=8, fore=-1.6, lift=-0.2, reach=8, bend=32, slap=0), "io")]),
    "lurch": (1.1, False, [(0, pose(tip=7, brow=10, chin=8, fore=-1.0, lift=-0.35, up=-4, reach=8, bend=34), "io"),
                           (0.1, pose(tip=-9, brow=20, chin=15, fore=1.0, lift=0.5, roll=-5, up=14, spread=18), "out"),
                           (0.2, pose(tip=-9, brow=20, chin=15, fore=1.0, lift=0.5, roll=-5, up=14, spread=18), "io"),
                           (1.1, pose(tip=7, brow=10, chin=8, fore=-1.0, lift=-0.35, up=-4, reach=8, bend=34), "io")]),
    "crack_l": (1.0, False, [(0, pose(tip=4, turn=-6, roll=-5, brow=12, chin=10, lift=-0.3), "io"),
                             (0.1, pose(tip=-5, turn=14, roll=10, brow=20, chin=15, fore=0.6, up=5, spread=18), "out"),
                             (0.2, pose(tip=-5, turn=14, roll=10, brow=20, chin=15, fore=0.6, up=5, spread=18), "io"),
                             (0.27, pose(tip=-2, turn=10, roll=7, brow=18, chin=12, fore=0.4, up=4, spread=14), "io"),
                             (0.34, pose(tip=-4.5, turn=13, roll=9, brow=19, chin=14, fore=0.5, up=4, spread=14), "io"),
                             (1.0, pose(tip=2, turn=-2, roll=-2, brow=8, chin=7, lift=-0.2), "io")]),
    "torn_l": (1.7, False, [(0, pose(tip=4, turn=-6, roll=-5, brow=12, chin=10, lift=-0.3), "io"),
                            (0.12, pose(tip=-8, turn=20, roll=14, brow=22, chin=16, fore=1.3, lift=0.4, up=24, spread=24, curl=-16), "out"),
                            (0.34, pose(tip=-9, turn=21, roll=15, brow=22, chin=16, fore=1.4, lift=0.45, up=25, spread=24, curl=-16, wave=2.2), "io"),
                            (0.75, pose(tip=-3, turn=-9, roll=-7, brow=16, chin=13, fore=0.3, up=4, slap=18, spread=10, wave=2.2), "io"),
                            (1.15, pose(tip=3, turn=4, roll=4, brow=11, chin=10, lift=-0.4, up=-4, wave=1.6), "io"), (1.7, AWAKE, "io")]),
    "crack_r": (1.0, False, [(0, pose(tip=4, turn=6, roll=5, brow=12, chin=10, lift=-0.3), "io"),
                             (0.1, pose(tip=-5, turn=-14, roll=-10, brow=20, chin=15, fore=0.6, up=5, spread=18), "out"),
                             (0.2, pose(tip=-5, turn=-14, roll=-10, brow=20, chin=15, fore=0.6, up=5, spread=18), "io"),
                             (0.27, pose(tip=-2, turn=-10, roll=-7, brow=18, chin=12, fore=0.4, up=4, spread=14), "io"),
                             (0.34, pose(tip=-4.5, turn=-13, roll=-9, brow=19, chin=14, fore=0.5, up=4, spread=14), "io"),
                             (1.0, pose(tip=2, turn=2, roll=2, brow=8, chin=7, lift=-0.2), "io")]),
    "torn_r": (1.7, False, [(0, pose(tip=4, turn=6, roll=5, brow=12, chin=10, lift=-0.3), "io"),
                            (0.12, pose(tip=-8, turn=-20, roll=-14, brow=22, chin=16, fore=1.3, lift=0.4, up=24, spread=24, curl=-16), "out"),
                            (0.34, pose(tip=-9, turn=-21, roll=-15, brow=22, chin=16, fore=1.4, lift=0.45, up=25, spread=24, curl=-16, wave=2.2), "io"),
                            (0.75, pose(tip=-3, turn=9, roll=7, brow=16, chin=13, fore=0.3, up=4, slap=18, spread=10, wave=2.2), "io"),
                            (1.15, pose(tip=3, turn=-4, roll=-4, brow=11, chin=10, lift=-0.4, up=-4, wave=1.6), "io"), (1.7, AWAKE, "io")]),
    "roar": (2.6, False, [(0, AWAKE, "io"), (0.35, pose(tip=5, brow=1, chin=0, lift=-0.3, curl=10), "io"),
                          (0.75, pose(tip=-12, brow=21, chin=15, lift=0.5, up=16, spread=20, curl=-14, wave=2.4), "in"),
                          (1.8, pose(tip=-11, brow=20, chin=14, lift=0.45, up=15, spread=18, curl=-12, wave=2.4, sway=2.0), "io"), (2.6, AWAKE, "io")]),
    "dying": (5.0, False, [(0, pose(tip=4, brow=19, chin=14, fore=-0.6, curl=-20, wave=1.8), "io"),
                           (0.12, pose(tip=-12, brow=22, chin=16, lift=0.6, up=22, spread=24, curl=-20, wave=2.0), "in"),
                           (1.5, pose(tip=-14, brow=14, chin=10, up=10, spread=8, curl=-4, wave=0.8), "io"),
                           (3.4, dict(ASLEEP, tip=-6, roll=5, up=-18, wave=0.3, curl=-16), "io"), (5.0, dict(ASLEEP, tip=4, roll=8, wave=0.1, curl=-24), "io")]),
}


def eased(t, how):
    if how == "in":
        return t ** 2.6
    if how == "out":
        return 1 - (1 - t) ** 2.6
    return t * t * (3 - 2 * t)


def channel(keys, name, t, loops=False, lag=LAG):
    t -= lag.get(name, 0.0) if len(keys) > 1 else 0.0
    if loops and len(keys) > 1:
        t %= keys[-1][0]
    if t <= keys[0][0]:
        return keys[0][1][name]
    for (a, p, _), (b, q, how) in zip(keys, keys[1:]):
        if t <= b:
            return p[name] + (q[name] - p[name]) * eased((t - a) / (b - a), how)
    return keys[-1][1][name]


def animate(arm):
    arm.animation_data_create()
    bones = arm.pose.bones
    rad = math.radians
    for clip, (seconds, loops, keys) in CLIPS.items():
        action = bpy.data.actions.new(clip)
        arm.animation_data.action = action
        last = round(seconds * FPS)
        # Every clip ends at the phase it began on, so one runs into the next.
        beats = max(1, round(seconds / 3.0)) if loops else max(1, round(seconds / 2.0))
        # The last one always, or a loop comes round short.
        for frame in sorted({*range(0, last + 1, 2 if last > 40 else 1), last}):
            t = frame / FPS
            done = t / seconds
            ch = {name: channel(keys, name, t, loops, dict(LAG, **LAGS.get(clip, {}))) for name in REST}
            # Lag leaves the last frame short: land it on the pose the next clip begins with.
            if not loops and done > 0.8:
                near = eased((done - 0.8) / 0.2, "io")
                ch = {name: v + (keys[-1][1][name] - v) * near for name, v in ch.items()}
            a = TAU * beats * done
            s = ch["sway"]
            put = {}
            put["body"] = ((rad(ch["tip"] + 0.5 * s * math.sin(a)), rad(ch["roll"] + 0.45 * s * math.sin(a + 1.1)), rad(ch["turn"])),
                           (0, ch["fore"], ch["lift"] + 0.09 * s * math.sin(a + 0.6)))
            # Up at the front is a turn back about X.
            put["brow"] = ((rad(-ch["brow"] - 0.9 * s * math.sin(a + 0.4)), 0, 0), None)
            # Asleep, its eyes and the lids on them are drawn back into the stone.
            for i, (_, _, half, _) in enumerate(EYES):
                put[f"eye_{i}"] = ((0, 0, 0), (0, 0.62 * half * ch["sunk"] / 62.0, 0))
            put["chin"] = ((rad(ch["chin"] + 0.8 * s * math.sin(a - 0.3)), 0, 0), None)
            for d, side in ((-1, "l"), (1, "r")):
                late = a - 0.5 - 0.35 * d
                # Up at the shoulder, over, and down into the water.
                up = 1 - ch["sunk"] / 62.0
                put["arm_" + side] = ((rad(-0.7 * (ch["tip"] - 8.0) * (1 - ch["sunk"] / 62.0)), rad(-d * (ch["up"] + max(0, d) * ch["lone"] + 9 * up + 1.2 * s * math.sin(late)) - 0.8 * ch["roll"]), rad(-d * ch["reach"])), None)
                put["fore_" + side] = ((0, rad(d * (4 + 24 * up + 1.4 * s * math.sin(late - 0.5))), rad(-d * ch["bend"])), None)
                put["hand_" + side] = ((0, rad(d * (ch["slap"] + 24 * up + 1.8 * s * math.sin(late - 1.0))), rad(-d * ch["bend"] * 0.5)), None)
                # The coils stand in the water and not on its head: they rear, set themselves and slip.
                own = max(0, d) * ch["lone"] + 1.3 * max(0, d * ch["haul"])
                low = ch["sunk"] / 62.0
                put[f"coil_{side}_0"] = ((rad(-0.25 * ch["tip"]), rad(d * (0.42 * (ch["up"] - 4) + 0.5 * own + 0.9 * s * math.sin(late))), rad(0.35 * ch["turn"])),
                                         (0, 0.5 * ch["fore"], 0.5 * ch["lift"] - 9.5 * low))
                put[f"coil_{side}_1"] = ((rad(0.35 * (ch["bend"] - 30)), rad(d * (-0.45 * (ch["slap"] - 10) + 0.4 * own + 1.5 * s * math.sin(late - 0.8))), 0), None)
                put[f"coil_{side}_2"] = ((0, rad(d * (-0.55 * (ch["slap"] - 10) + 1.9 * s * math.sin(late - 1.5))), 0), None)
                for k in range(4):
                    for j in range(JOINTS):
                        run = a * (2 if k == 2 else 1) - j * 0.52 + k * 1.7 + (0.9 if d > 0 else 0)
                        big = ch["wave"] * (1.2 + 3.2 * j / JOINTS)
                        # Their roots turn back against the head, so they stay lying on the water.
                        level = ch["sunk"] - ch["tip"] if j == 0 else 0.0
                        put[f"feel_{k}{side}_{j:02d}"] = (
                            (rad(level + big * math.sin(run) + ch["curl"] * (0.25 + j / JOINTS) * 0.55), 0,
                             rad(0.8 * big * math.sin(run * 1 + 1.3) - d * ch["spread"] * (0.6 if j < 5 else 0.15))), None)
            for name, (turn, move) in put.items():
                b = bones[name]
                b.rotation_euler = Euler(turn, "XYZ")
                b.keyframe_insert("rotation_euler", frame=frame)
                if move is not None:
                    b.location = move
                    b.keyframe_insert("location", frame=frame)
        keep(arm, action)
    lids(arm)


def keep(arm, action):
    track = arm.animation_data.nla_tracks.new()
    track.name = action.name
    track.strips.new(action.name, 0, action)
    arm.animation_data.action = None
    for b in arm.pose.bones:
        b.rotation_euler = (0, 0, 0)
        b.location = (0, 0, 0)


def lids(arm):
    """The lids have clips of their own, played over whatever the body is doing."""
    def turn(i, open_by):
        # Shut they meet in the middle. Open, they have rolled back into the socket.
        wide = EYES[i][3] * open_by
        return math.radians(-64 * wide), math.radians(50 * wide)

    def clip(name, frames):
        action = bpy.data.actions.new(name)
        arm.animation_data.action = action
        for frame, opens in frames:
            for i, much in opens.items():
                up, down = turn(i, much)
                for part, angle in ((f"lid_top_{i}", up), (f"lid_low_{i}", down)):
                    arm.pose.bones[part].rotation_euler = (angle, 0, 0)
                    arm.pose.bones[part].keyframe_insert("rotation_euler", frame=frame)
        keep(arm, action)
    every = range(4)
    clip("lids_shut", [(0, dict.fromkeys(every, 0.0)), (4, dict.fromkeys(every, 0.0))])
    clip("lids_open", [(0, dict.fromkeys(every, 1.0)), (4, dict.fromkeys(every, 1.0))])
    for i in every:
        clip(f"lid_opens_{i}", [(0, {i: 0.0}), (5, {i: 0.16}), (12, {i: 0.13}), (17, {i: 1.12}), (24, {i: 1.0})])
    # Never quite together.
    clip("lids_blink", [(0, dict.fromkeys(every, 1.0)), (3, {0: 0.0, 1: 0.5}), (5, {1: 0.0, 2: 0.0, 3: 0.3}),
                        (7, {0: 0.1, 3: 0.0}), (14, dict.fromkeys(every, 1.0))])
    clip("lids_narrow", [(0, dict.fromkeys(every, 1.0)), (8, dict.fromkeys(every, 0.55)), (30, dict.fromkeys(every, 0.5))])
    clip("lids_wince", [(0, dict.fromkeys(every, 1.0)), (3, dict.fromkeys(every, 0.05)), (12, dict.fromkeys(every, 0.15)), (24, dict.fromkeys(every, 1.0))])
    clip("lids_wide", [(0, dict.fromkeys(every, 1.0)), (4, dict.fromkeys(every, 1.25)), (40, dict.fromkeys(every, 1.2)), (50, dict.fromkeys(every, 1.0))])


def main():
    body = load()
    thin(body, option("--tris", 170000))
    fronts = cut(body)
    print("BODY", len(body.data.polygons), "EYES", [round(f, 2) for f in fronts])
    arm = rig(fronts)
    temple = masonry(arm)
    scales(arm)
    falls([body, temple], arm)
    rest_uv(body)
    bind(body, arm, holds(points_of(body)))
    # Green marks everything inside the arch, which the shader keeps dark until it wakes.
    v = points_of(body)
    inside = (np.hypot(v[:, 0] / 1.05, v[:, 2] - 4.9) < 5.9) & (v[:, 1] < 2) | (abs(v[:, 0]) < 6.0) & (v[:, 2] < 4.9)
    mark = body.data.color_attributes.new("Col", "FLOAT_COLOR", "POINT").data
    for i, one in enumerate(inside):
        mark[i].color = (0.5, 0.0 if one else 1.0, 0.5, 1.0)
    furnish(arm, fronts, [body])
    animate(arm)
    bpy.context.scene.render.fps = FPS
    bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(os.path.join(ART, "source", "gullet.blend")))
    bpy.ops.export_scene.gltf(filepath=os.path.abspath(os.path.join(ART, "gullet.glb")), export_format="GLB",
                              export_animation_mode="NLA_TRACKS", export_image_format="JPEG", export_jpeg_quality=92,
                              export_tangents=True, export_optimize_animation_size=True, export_force_sampling=True,
                              export_vertex_color="ACTIVE", export_all_vertex_colors=True)
    print("BUILT", os.path.getsize(os.path.join(ART, "gullet.glb")) // 1000000, "MB")


main()
