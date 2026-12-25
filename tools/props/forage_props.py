"""Builds the things the shopping quest has you find and buy (#840): the
blackberry bush, the punnet of blackberries, the gold lantern coin, and Jo's
loaf and spice packet, a basket of vegetables (#300) and the bees (#792). Painted in vertex colours,
except the bush's leaves, which are cards cut from bramble_leaves.png by
shaders/bramble_leaf.gdshader. Change a number and run it again:

    "C:/Program Files/Blender Foundation/Blender 4.4/blender.exe" -b \
        --python tools/props/forage_props.py -- assets/placeholder/households

Then let Godot import the .glb files it writes.
"""
import math
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector, noise

OUT = sys.argv[sys.argv.index("--") + 1]
PLUM = [(0.10, 0.05, 0.14), (0.23, 0.11, 0.27), (0.46, 0.32, 0.50)]
RED = [(0.34, 0.08, 0.12), (0.62, 0.17, 0.19), (0.84, 0.42, 0.38)]
GREEN = [(0.34, 0.38, 0.16), (0.60, 0.62, 0.28), (0.82, 0.82, 0.50)]
STRAW = (0.80, 0.60, 0.33)
GOLD = [(0.42, 0.25, 0.06), (0.88, 0.64, 0.14), (1.0, 0.90, 0.46)]
CENTRE = Vector((0, 0, 0.46))
REACH = Vector((0.62, 0.62, 0.56))


def mix(a, b, t):
    t = min(max(t, 0.0), 1.0)
    return tuple(x + (y - x) * t for x, y in zip(a, b))


class Paint:
    """Gathers painted triangles for one mesh."""

    def __init__(self):
        self.verts, self.faces, self.colours, self.uvs, self.normals = [], [], [], [], []

    def add(self, verts, faces, colours, uvs=None, normals=None):
        at = len(self.verts)
        self.verts += [tuple(v) for v in verts]
        self.faces += [tuple(at + i for i in f) for f in faces]
        self.colours += colours
        self.uvs += uvs or [(0, 0)] * len(verts)
        self.normals += normals or [None] * len(verts)

    def build(self, name, roughness, smooth=True):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.verts, [], self.faces)
        layer = mesh.color_attributes.new("Paint", "FLOAT_COLOR", "POINT")
        for i, c in enumerate(self.colours):
            layer.data[i].color = (*c, 1.0)
        uv = mesh.uv_layers.new(name="UV")
        for loop in mesh.loops:
            uv.data[loop.index].uv = self.uvs[loop.vertex_index]
        for face in mesh.polygons:
            face.use_smooth = smooth
        if self.normals[0] is not None:
            mesh.normals_split_custom_set_from_vertices(self.normals)
        # Godot paints a material called -vcol with the mesh's own colours, and
        # reads them as sRGB, so they are written just as they are picked.
        mat = bpy.data.materials.new(name + "-vcol")
        mat.use_nodes = True
        bsdf = mat.node_tree.nodes["Principled BSDF"]
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Metallic"].default_value = 0.0
        node = mat.node_tree.nodes.new("ShaderNodeVertexColor")
        node.layer_name = "Paint"
        mat.node_tree.links.new(node.outputs["Color"], bsdf.inputs["Base Color"])
        mesh.materials.append(mat)
        thing = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(thing)
        return thing


def ball(detail):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=detail, radius=1.0)
    verts = [v.co.copy() for v in bm.verts]
    faces = [tuple(v.index for v in f.verts) for f in bm.faces]
    bm.free()
    return verts, faces


def berry(paint, at, size, ripe, detail, rng):
    """A blackberry, as they really come: lopsided, its beads uneven and not
    all ripe at once. [ripe] runs from 0, small and green, to 1, black."""
    verts, faces = ball(detail)
    turn = Matrix.Rotation(rng.uniform(0, 6.28), 3, "Z") @ Matrix.Rotation(rng.uniform(-0.6, 0.6), 3, "X")
    light = Vector((0.35, -0.35, 0.87)).normalized()
    beads = rng.randint(11, 19)
    long, fat = rng.uniform(0.62, 0.98), rng.uniform(0.54, 0.68)
    lean = Vector((rng.uniform(-0.22, 0.22), rng.uniform(-0.22, 0.22), 0))
    sunny = rng.uniform(0, 6.28)
    for i in range(beads):
        z = 1 - 2 * (i + 0.5) / beads
        a = i * 2.39996 + rng.uniform(-0.35, 0.35)
        r = math.sqrt(1 - z * z) * (1 + 0.16 * z)
        out = Vector((math.cos(a) * r * fat, math.sin(a) * r * fat, z * long)) + lean * (1 - z)
        bead = size * rng.uniform(0.30, 0.50)
        # One side ripens before the other, with the odd bead left behind.
        mine = ripe + 0.16 * math.cos(a - sunny) + rng.uniform(-0.10, 0.10) - (0.35 if rng.random() < 0.06 else 0.0)
        tones = [mix(g, w, mine / 0.45) if mine < 0.45 else mix(w, k, (mine - 0.45) / 0.35)
                 for g, w, k in zip(GREEN, RED, PLUM)]
        squash = Vector((rng.uniform(0.88, 1.12), rng.uniform(0.88, 1.12), rng.uniform(0.85, 1.1)))
        shade = rng.uniform(-0.18, 0.14)
        points, colours = [], []
        for v in verts:
            points.append(Vector(at) + turn @ (out * size) + v * squash * bead)
            up = v.z * 0.3 + (turn @ out).z * 0.45 + 0.48 + shade
            colours.append(mix(mix(tones[0], tones[1], up), tones[2], (v.dot(light) - 0.70) * 1.5))
        paint.add(points, faces, colours)
    # The leafy cap it hangs by.
    top = Vector(at) + turn @ Vector((0, 0, size * (long + 0.22)))
    for k in range(5):
        a = math.tau * k / 5 + rng.uniform(-0.3, 0.3)
        way = Vector((math.cos(a), math.sin(a), 0))
        side = Vector((-way.y, way.x, 0)) * size * 0.2
        reach = size * rng.uniform(0.6, 0.95)
        tip = top + turn @ (way * reach + Vector((0, 0, rng.uniform(-0.35, 0.2) * size)))
        mid = top + turn @ (way * reach * 0.5 + Vector((0, 0, 0.12 * size)))
        paint.add([top, mid - side, tip, mid + side], [(0, 1, 2, 3)],
                [(0.38, 0.46, 0.18), (0.56, 0.62, 0.27), (0.70, 0.68, 0.36), (0.46, 0.54, 0.22)])


def ripeness(rng):
    """Mostly ready to pick, some still red, a few green."""
    return rng.choices([rng.uniform(0.85, 1.0), rng.uniform(0.45, 0.75), rng.uniform(0.0, 0.25)], [6, 3, 1.3])[0]


def tube(paint, path, radii, colours, sides=6):
    verts, faces, paints = [], [], []
    for i, p in enumerate(path):
        along = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        side = along.cross(Vector((0.13, 0.21, 1))).normalized()
        up = side.cross(along)
        for s in range(sides):
            a = math.tau * s / sides
            off = side * math.cos(a) + up * math.sin(a)
            verts.append(p + off * radii[i])
            paints.append(mix(colours[0], colours[1], 0.5 + 0.5 * off.z))
        if i:
            for s in range(sides):
                n = (s + 1) % sides
                at = (i - 1) * sides
                faces.append((at + s, at + n, at + sides + n, at + sides + s))
    paint.add(verts, faces, paints)


def shell(direction, share=1.0):
    return CENTRE + Vector(d * r * share for d, r in zip(direction, REACH))


def leaf(paint, root, out, tip, size, cell, depth, rng):
    """One card of painted leaflets: folded along its midrib, its tip drooping.
    The colour's red is how far out in the bush it is and its green how much it
    moves. Its normals point out of the bush, so the whole bush shades as one."""
    tip = (tip - out * tip.dot(out)).normalized()
    side = tip.cross(out).normalized()
    u0, v0 = (cell % 2) * 0.5, 0.5 - (cell // 2) * 0.5
    verts, faces, uvs, colours, normals = [], [], [], [], []
    for row in range(4):
        v = row / 3
        for col in range(3):
            u = col / 2
            bend = -0.30 * v * v + 0.16 * abs(u - 0.5) * 2 + 0.05
            p = root + side * (u - 0.5) * size + tip * v * size + out * bend * size
            # Leaves lie on the ground, not in it (and stay clear of the root's
            # foot, or GroundSnap would measure the ground under them too).
            p.z = max(p.z, -0.08)
            verts.append(p)
            uvs.append((u0 + 0.01 + u * 0.48, v0 + 0.01 + v * 0.48))
            colours.append((depth, 0.25 + 0.75 * v, rng.random()))
            normals.append(((p - CENTRE).normalized() + out * 0.4).normalized())
    for row in range(3):
        for col in range(2):
            a = row * 3 + col
            faces.append((a, a + 1, a + 4, a + 3))
    paint.add(verts, faces, colours, uvs, normals)


def bush():
    rng = random.Random(840)
    leaves, wood, fruit, roots = Paint(), Paint(), Paint(), Paint()
    # Leaves lap down the outside like thatch, darker ones filling behind them.
    count = 250
    for i in range(count):
        z = 1 - 1.85 * (i + 0.5) / count
        a = i * 2.39996 + rng.uniform(-0.2, 0.2)
        # Below its shoulder the bush spreads, so it spills onto the ground.
        r = math.sqrt(1 - z * z) if z > 0 else 1.0 - 0.14 * z
        d = Vector((math.cos(a) * r, math.sin(a) * r, z))
        inner = i % 3 == 0
        lumps = 0.92 + 0.15 * math.sin(a * 3 + 1.3) * r + 0.08 * math.sin(a * 5 + z * 6)
        share = lumps * (rng.uniform(0.62, 0.78) if inner else rng.uniform(0.90, 1.04))
        tip = Vector((d.x, d.y, 0)) * 0.55 + Vector((rng.uniform(-0.7, 0.7), rng.uniform(-0.7, 0.7), -0.75 + 0.5 * z))
        out = (d + Vector((rng.uniform(-0.35, 0.35), rng.uniform(-0.35, 0.35), rng.uniform(0.0, 0.5)))).normalized()
        size = rng.uniform(0.27, 0.36) * (1.1 if inner else 1.0)
        cell = 0 if inner else rng.choices([0, 1, 2], [4, 5, 2])[0]
        root = shell(d, share) - tip.normalized() * size * 0.45
        root.z = max(root.z, 0.02)
        height = (shell(d, share).z - 0.05) / 0.85
        leaf(leaves, root, out, tip, size, cell, (0.10 if inner else 0.35) + 0.6 * height * (0.4 if inner else 1), rng)
    # Long canes arch out through it, with a leaf or two and fruit at the end.
    for i in range(9):
        a = math.tau * i / 9 + rng.uniform(-0.25, 0.25)
        far, high = rng.uniform(0.60, 0.80), rng.uniform(0.98, 1.24)
        way = Vector((math.cos(a), math.sin(a), 0))
        path = []
        for s in range(10):
            t = s / 9
            path.append(way * (0.06 + far * t ** 1.15) + Vector((0, 0, high * (1 - (1.25 * t - 0.90) ** 2 / 0.81))))
        tube(wood, path, [0.013 * (1 - 0.6 * s / 9) for s in range(10)], [(0.27, 0.13, 0.13), (0.60, 0.34, 0.24)])
        for s in (5, 6, 7, 8, 9):
            out = (way * 0.5 + Vector((0, 0, 1)) + Vector((rng.uniform(-0.5, 0.5), rng.uniform(-0.5, 0.5), 0))).normalized()
            turn = way.cross(Vector((0, 0, 1))) * (1 if s % 2 else -1)
            leaf(leaves, path[s].copy(), out, way * 0.6 + turn + Vector((0, 0, -0.2)), rng.uniform(0.18, 0.25),
                    rng.choice([1, 1, 2]), 0.62 + 0.3 * path[s].z, rng)
    # Fruit hangs in ragged clusters, some of it half lost among the leaves.
    for i in range(21):
        z = 0.88 - 1.08 * (i + 0.5) / 21 + rng.uniform(-0.07, 0.07)
        a = i * 2.39996 + 0.7 + rng.uniform(-0.45, 0.45)
        r = math.sqrt(1 - z * z) if z > 0 else 1.0
        d = Vector((math.cos(a) * r, math.sin(a) * r, z))
        at = shell(d, rng.uniform(0.98, 1.12))
        drop = 0.0
        for k in range(rng.choice([1, 1, 2, 3, 3, 4, 5])):
            ripe = ripeness(rng)
            # They swell as they ripen.
            size = rng.uniform(0.030, 0.048) * (0.62 + 0.38 * min(1.0, ripe * 1.3))
            spread = rng.uniform(0.02, 0.075)
            way = rng.uniform(0, 6.28)
            end = at + d * rng.uniform(0.0, 0.04) + Vector((math.cos(way) * spread, math.sin(way) * spread, -drop))
            end.z = max(end.z, 0.03)
            tube(fruit, [at - d * 0.09 + Vector((0, 0, 0.06)), at.lerp(end, 0.55) + Vector((0, 0, 0.06)), end + Vector((0, 0, size))],
                    [0.005, 0.0045, 0.0035], [(0.35, 0.36, 0.16), (0.58, 0.55, 0.26)], 4)
            berry(fruit, end, size, ripe, 1, rng)
            drop += rng.uniform(0.02, 0.06)
    # The root is the only part GroundSnap measures the ground under: a small
    # foot, set deep, so the bush doesn't sink on a slope by its widest cane.
    tube(roots, [Vector((0, 0, -0.52)), Vector((0, 0, -0.2)), Vector((0.01, 0, 0.12))], [0.09, 0.07, 0.03],
            [(0.27, 0.13, 0.13), (0.50, 0.30, 0.22)])
    # A few late blossoms.
    for a, z in ((0.4, 0.62), (2.3, 0.35), (3.6, 0.7), (5.2, 0.25)):
        r = math.sqrt(1 - z * z)
        d = Vector((math.cos(a) * r, math.sin(a) * r, z))
        leaf(leaves, shell(d, 1.09) - Vector((0, 0, 0.05)), d, Vector((0, 0, 1)), 0.12, 3, 0.95, rng)
    leaves.build("Leaves", 0.9)
    wood.build("Canes", 0.9)
    roots.build("Root", 0.9)
    fruit.build("Berries", 0.8)


def plank(paint, at, along, up, out, length, width, thick, wave, tone, rng):
    """A strip of split willow, bowing out and in as it's woven."""
    steps = 16
    verts, faces, colours = [], [], []
    for s in range(steps + 1):
        t = s / steps
        mid = at + along * (t - 0.5) * length + out * wave(t)
        for w, o in ((-1, -1), (1, -1), (1, 1), (0, 1.35), (-1, 1)):
            verts.append(mid + up * w * width / 2 + out * o * thick / 2)
            c = mix(tone, (0.98, 0.83, 0.55), 0.45 if w == 0 else 0.0)
            c = mix(c, (0.42, 0.25, 0.13), 0.55 if o < 0 else 0.25 * (w == -1))
            colours.append(mix(c, (0.46, 0.28, 0.15), max(0.0, -wave(t) / 0.0035) * 0.4))
        if s:
            for k in range(5):
                n = (k + 1) % 5
                a = (s - 1) * 5
                faces.append((a + k, a + n, a + 5 + n, a + 5 + k))
    paint.add(verts, faces, colours)


def punnet():
    rng = random.Random(12)
    straw, fruit = Paint(), Paint()
    half, tall, splay = Vector((0.115, 0.08)), 0.095, 0.022
    for n, (out, size, reach) in enumerate((((1, 0), half.y, half.x), ((-1, 0), half.y, half.x),
            ((0, 1), half.x, half.y), ((0, -1), half.x, half.y))):
        out = Vector((*out, 0))
        along = Vector((-out.y, out.x, 0))
        stakes = 5 if size > 0.1 else 4
        for row in range(3):
            z = 0.017 + row * 0.029
            wide = 2 * (size + splay * z / tall)
            sign = 1 if row % 2 else -1
            plank(straw, out * (reach + splay * z / tall) + Vector((0, 0, z)), along, Vector((0, 0, 1)), out, wide, rng.uniform(0.019, 0.029),
                    0.003, lambda t, s=sign, b=rng.uniform(-0.004, 0.005): 0.0038 * s * math.sin(math.pi * stakes * t) + b * math.sin(math.pi * t), mix(STRAW, (0.66, 0.44, 0.22), rng.random() * 0.6), rng)
        for k in range(stakes):
            t = (k + 0.5) / stakes
            up = (Vector((0, 0, 1)) + out * splay / tall).normalized()
            at = out * (reach + splay * 0.5) + along * (t - 0.5) * 2 * (size + splay * 0.5) + Vector((0, 0, tall * 0.48))
            plank(straw, at, up, along, out, tall, 0.017, 0.003,
                    lambda v, s=(1 if k % 2 else -1): 0.0042 * s * math.sin(math.pi * 3 * v), mix(STRAW, (0.90, 0.72, 0.44), rng.random()), rng)
        plank(straw, out * (reach + splay) + Vector((0, 0, tall)), along, Vector((0, 0, 1)), out,
                2 * (size + splay) + 0.012, 0.020, 0.010, lambda t: 0.0, (0.72, 0.50, 0.25), rng)
    x, y = half
    straw.add([(-x, -y, 0.004), (x, -y, 0.004), (x, y, 0.004), (-x, y, 0.004)], [(0, 1, 2, 3)], [(0.40, 0.24, 0.12)] * 4)
    straw.add([(-x, -y, 0.075), (x, -y, 0.075), (x, y, 0.075), (-x, y, 0.075)], [(0, 1, 2, 3)], [(0.13, 0.06, 0.13)] * 4)
    for layer, (nx, ny, z) in enumerate(((5, 3, 0.090), (4, 2, 0.117), (2, 1, 0.139))):
        for i in range(nx):
            for j in range(ny):
                px = (i - (nx - 1) / 2) * 0.047 + rng.uniform(-0.005, 0.005)
                py = (j - (ny - 1) / 2) * 0.050 + rng.uniform(-0.005, 0.005)
                berry(fruit, (px, py, z + rng.uniform(-0.004, 0.004)), rng.uniform(0.024, 0.033),
                        rng.uniform(0.5, 0.75) if rng.random() < 0.14 else rng.uniform(0.85, 1.0), 1, rng)
    # A sprig tucked in at one corner.
    for turn, size in ((0.5, 0.085), (-0.5, 0.07), (1.6, 0.07)):
        way = Vector((math.cos(turn), math.sin(turn), 0))
        side = Vector((-way.y, way.x, 0))
        root = Vector((0.085, 0.035, 0.118))
        verts, faces, colours = [], [], []
        for s in range(9):
            t = s / 8
            w = 0.36 * math.sin(math.pi * t ** 0.8) * (1.0 if s % 2 else 0.86)
            mid = root + way * size * t + Vector((0, 0, 0.018 * math.sin(math.pi * t * 0.9) - 0.03 * t * t))
            verts += [mid - side * w * size + Vector((0, 0, 0.010)), mid, mid, mid + side * w * size + Vector((0, 0, 0.010))]
            colours += [(0.60, 0.66, 0.26), (0.74, 0.76, 0.38), (0.36, 0.48, 0.18), (0.30, 0.42, 0.17)]
            if s:
                a = (s - 1) * 4
                faces += [(a, a + 1, a + 5, a + 4), (a + 2, a + 3, a + 7, a + 6)]
        straw.add(verts, faces, colours)
    straw.build("Willow", 1.0)
    fruit.build("Berries", 0.8)


def coin():
    """A fat gold coin about as wide as a palm, a lantern stood proud of it."""
    paint = Paint()
    ring = 40
    # radius, height, how much light the paint gives it
    turned = [(0.0, -0.011, 0.1), (0.056, -0.011, 0.1), (0.066, -0.007, 0.35), (0.069, 0.0, 0.30), (0.066, 0.008, 0.42),
              (0.060, 0.011, 0.60), (0.054, 0.0095, 0.35), (0.051, 0.0058, 0.0), (0.045, 0.0055, 0.42), (0.0, 0.0065, 0.62)]
    verts, faces, colours = [], [], []
    for i, (r, z, tone) in enumerate(turned):
        for s in range(ring):
            a = math.tau * s / ring
            wob = 1 + 0.012 * math.sin(a * 3 + 1) + 0.008 * math.sin(a * 7)
            verts.append(Vector((math.cos(a) * r * wob, math.sin(a) * r * wob, z)))
            t = tone + (0.14 * math.sin(a * 2 + 0.6) + 0.09 * math.sin(a * 5 + 2)) * (r > 0.04)
            colours.append(mix(GOLD[0], GOLD[1], t * 2) if t < 0.5 else mix(GOLD[1], GOLD[2], t * 2 - 1))
        if i:
            for s in range(ring):
                n = (s + 1) % ring
                a = (i - 1) * ring
                faces.append((a + s, a + n, a + ring + n, a + ring + s))
    paint.add(verts, faces, colours)

    def raised(outline, z=0.0060, tall=0.0050, tone=0.9):
        middle = sum((Vector(p) for p in outline), Vector((0, 0))) / len(outline)
        n = len(outline)
        verts = [Vector((*p, z)) for p in outline]
        verts += [Vector((*(middle + (Vector(p) - middle) * 0.86), z + tall)) for p in outline]
        verts.append(Vector((*middle, z + tall * 1.15)))
        faces = [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
        faces += [(n + i, n + (i + 1) % n, 2 * n) for i in range(n)]
        top = mix(GOLD[1], GOLD[2], tone)
        paint.add(verts, faces, [GOLD[0]] * n + [top] * n + [mix(top, GOLD[1], 0.35)])

    def blob(cx, cy, rx, ry, square=1.0, n=16):
        out = []
        for i in range(n):
            a = math.tau * i / n
            c, s = math.cos(a), math.sin(a)
            out.append((cx + rx * math.copysign(abs(c) ** square, c), cy + ry * math.copysign(abs(s) ** square, s)))
        return out

    raised(blob(0, -0.004, 0.0205, 0.0175, 0.75))
    raised(blob(0, -0.0265, 0.0185, 0.0042, 0.45))
    raised(blob(0, 0.0185, 0.0150, 0.0048, 0.45))
    raised([(0, 0.010), (-0.0075, -0.004), (-0.0045, -0.0125), (0.0045, -0.0125), (0.0075, -0.004)],
            z=0.0112, tall=0.0028, tone=1.0)
    arch = [Vector((0.0165 * math.cos(a), 0.0225 + 0.0185 * math.sin(a), 0.0082)) for a in [math.pi * i / 12 for i in range(13)]]
    tube(paint, arch, [0.0028] * 13, [GOLD[0], GOLD[2]], 6)
    paint.build("Coin", 0.8)


def loaf():
    """A round-shouldered loaf, floury, with three cuts opened in the oven."""
    paint = Paint()
    crust = [(0.42, 0.22, 0.10), (0.72, 0.44, 0.20), (0.88, 0.66, 0.36)]
    crumb = (0.93, 0.78, 0.50)
    rng = random.Random(5)
    long, round_ = 72, 36
    # Broad strokes, each a little lighter or darker, laid round the loaf.
    dabs = [[rng.uniform(-0.22, 0.22) for _ in range(13)] for _ in range(19)]
    verts, faces, colours = [], [], []
    for i in range(long + 1):
        t = -1 + 2 * i / long
        girth = max(0.0, 1 - abs(t) ** 2.6) ** 0.5
        for j in range(round_):
            a = math.tau * j / round_
            y, z = math.cos(a), math.sin(a)
            up = max(0.0, z)
            lump = 1 + 0.03 * math.sin(t * 9 + 1) * up + 0.02 * math.sin(a * 3 + t * 5)
            # The cuts run slantwise over the top.
            cut = 0.0
            for c in (-0.46, 0.0, 0.46):
                cut = max(cut, 1 - abs(t - c - y * 0.16) / 0.085)
            cut *= min(1.0, max(0.0, (z - 0.35) * 3))
            r = lump * girth
            verts.append(Vector((t * 0.14, y * 0.078 * r, 0.045 + (z * 0.085 if z > 0 else z * 0.045) * r - 0.010 * cut)))
            c = mix(crust[0], crust[1], 0.25 + 0.9 * z + 0.12 * math.sin(t * 11 + a * 2))
            c = mix(c, crust[2], (z - 0.62) * 1.6 + 0.15 * math.sin(t * 7 + 2))
            c = mix(c, crust[0], 0.8 * max(0.0, abs(t) - 0.75) / 0.25)
            dab = dabs[int((t + 1) * 9 + 0.6 * z)][int(j / round_ * 12)]
            c = mix(c, crust[2] if dab > 0 else crust[0], abs(dab) * 1.5)
            colours.append(mix(c, crumb, cut * 1.3 + dab * (cut > 0)))
        if i:
            for j in range(round_):
                n = (j + 1) % round_
                a = (i - 1) * round_
                faces.append((a + j, a + n, a + round_ + n, a + round_ + j))
    paint.add(verts, faces, colours)
    paint.build("Loaf", 1.0)


def spice():
    """A paper packet, its top folded down and tied round with red thread."""
    paint = Paint()
    paper, shade, warm = (0.93, 0.80, 0.57), (0.60, 0.42, 0.25), (0.86, 0.60, 0.34)
    wide, high = 16, 16

    def sheet(side):
        verts, faces, colours = [], [], []
        for i in range(high + 1):
            v = i / high
            for j in range(wide + 1):
                u = -1 + 2 * j / wide
                fat = 0.034 * (max(0.0, 1 - abs(u) ** 3) ** 0.6) * max(0.0, 1 - v ** 3) ** 0.6 * (0.8 + 0.4 * (1 - v))
                fat *= 1 - 0.30 * math.exp(-((v - 0.52) / 0.06) ** 2) - 0.20 * math.exp(-(u / 0.09) ** 2)
                crease = 0.0025 * math.sin(u * 5 + v * 9) * (1 - abs(u))
                verts.append(Vector((u * 0.066 * (1 - 0.10 * v - 0.05 * math.sin(v * 5 + u)), side * (fat + crease + 0.001), v * (0.143 + 0.006 * math.sin(u * 4 + 1)))))
                c = mix(paper, shade, 0.55 * abs(u) ** 4 + 0.30 * (1 - v) ** 3 + 0.12 * math.sin(u * 5 + v * 9))
                colours.append(mix(c, warm, 0.5 * math.exp(-((v - 0.25) / 0.2) ** 2 - (u / 0.6) ** 2)))
            if i:
                for j in range(wide):
                    a = (i - 1) * (wide + 1) + j
                    face = (a, a + 1, a + wide + 2, a + wide + 1)
                    faces.append(face[::-1] if side > 0 else face)
        paint.add(verts, faces, colours)

    sheet(1)
    sheet(-1)
    # The top, folded over to the front.
    flap = [(-0.058, -0.004, 0.152), (-0.030, -0.006, 0.158), (0.004, -0.004, 0.153), (0.034, -0.006, 0.160), (0.060, -0.004, 0.153),
            (0.052, -0.026, 0.108), (0.008, -0.034, 0.090), (-0.050, -0.027, 0.101)]
    back = [(x, y + 0.004, z - 0.001) for x, y, z in flap]
    paint.add([Vector(p) for p in flap + back], [tuple(range(7, -1, -1)), tuple(range(8, 16))]
            + [(i, (i + 1) % 8, 8 + (i + 1) % 8, 8 + i) for i in range(8)],
            [(0.95, 0.83, 0.60), (0.88, 0.72, 0.48)] * 2 + [(0.92, 0.79, 0.55)] + [(0.80, 0.61, 0.38)] * 3 + [shade] * 8)
    red = [(0.50, 0.10, 0.10), (0.86, 0.28, 0.20)]
    ring = [Vector((0.067 * math.cos(a), 0.033 * math.sin(a), 0.075)) for a in [math.tau * i / 28 for i in range(29)]]
    tube(paint, ring, [0.0026] * 29, red, 5)
    hoop = [Vector((0.0015, 0.036 * math.cos(a), 0.076 + 0.078 * math.sin(a))) for a in [math.tau * i / 28 for i in range(29)]]
    tube(paint, hoop, [0.0026] * 29, red, 5)
    for side in (-1, 1):
        bow = [Vector((side * 0.030 * math.sin(math.pi * t) , -0.040 - 0.006 * math.sin(math.pi * t), 0.075 + 0.020 * math.sin(math.tau * t) + 0.008 * math.sin(math.pi * t))) for t in [i / 12 for i in range(13)]]
        tube(paint, bow, [0.0024] * 13, red, 5)
        tube(paint, [Vector((0, -0.040, 0.075)), Vector((side * 0.010, -0.044, 0.058)), Vector((side * 0.020, -0.042, 0.040))], [0.0024, 0.0022, 0.0018], red, 5)
    paint.build("Packet", 1.0)


def woven(paint, turn, centre, wide, thick, wave, tone, rng, steps=72):
    """A strip of willow going all the way round a basket. [turn] answers how far
    out it is at an angle."""
    verts, faces, colours = [], [], []
    for s in range(steps):
        a = math.tau * s / steps
        out = Vector((math.cos(a), math.sin(a), 0))
        bow = wave(a)
        for w, o in ((-1, -1), (1, -1), (1, 1), (0, 1.5), (-1, 1)):
            verts.append(out * (turn(a) + bow + o * thick / 2) + Vector((0, 0, centre + w * wide / 2)))
            c = mix(tone, (0.98, 0.83, 0.55), 0.5 if w == 0 else 0.0)
            c = mix(c, (0.42, 0.25, 0.13), 0.55 if o < 0 else 0.3 * (w == -1))
            colours.append(mix(c, (0.40, 0.23, 0.12), max(0.0, -bow / 0.006) * 0.55))
        for k in range(5):
            n, m = (k + 1) % 5, (s + 1) % steps
            faces.append((s * 5 + k, s * 5 + n, m * 5 + n, m * 5 + k))
    paint.add(verts, faces, colours)


def root(paint, base, way, long, fat, tones, rng):
    """A carrot, lying from its shoulder [base] to its tip, with ringed skin."""
    path = [base + way * long * t + Vector((0, 0, -0.012 * t * t)) for t in [i / 12 for i in range(13)]]
    radii = [fat * (0.55 if i == 0 else 1.0 - 0.86 * (i / 12) ** 1.25) * rng.uniform(0.93, 1.05) for i in range(13)]
    tube(paint, path, radii, tones, 10)


def frond(paint, base, way, long, rng, tones=((0.24, 0.38, 0.15), (0.60, 0.68, 0.28))):
    """A feathery carrot top: a stalk with leaflets down both sides."""
    side = way.cross(Vector((0, 0, 1))).normalized()
    path = [base + way * long * t + Vector((0, 0, 0.35 * long * math.sin(math.pi * 0.62 * t))) for t in [i / 7 for i in range(8)]]
    tube(paint, path, [0.0028 - 0.0002 * i for i in range(8)], tones, 5)
    for i in range(2, 8):
        for s in (-1, 1):
            size = 0.036 * (1.15 - i / 9) * rng.uniform(0.85, 1.2)
            out = (side * s + way * 0.7 + Vector((0, 0, rng.uniform(-0.1, 0.3)))).normalized()
            up = Vector((0, 0, 1))
            at = path[i]
            wide = out.cross(up).normalized() * size * 0.36
            paint.add([at, at + out * size * 0.55 - wide, at + out * size, at + out * size * 0.55 + wide], [(0, 1, 2, 3)],
                    [tones[0], mix(*tones, 0.55), tones[1], mix(*tones, 0.35)])


def cabbage(paint, at, size, rng):
    """A round head wrapped in curling, pale-veined leaves."""
    verts, faces = ball(3)
    paint.add([Vector(at) + v * size * 0.86 for v in verts], faces,
            [mix((0.42, 0.55, 0.24), (0.84, 0.88, 0.56), 0.5 + 0.5 * v.z) for v in verts])
    for n in range(9):
        a = n * 2.39996
        low = -0.45 + 0.09 * n
        lift = Matrix.Rotation(a, 3, "Z") @ Matrix.Rotation(-0.25 - 0.09 * n, 3, "Y")
        points, quads, colours = [], [], []
        for i in range(9):
            for j in range(9):
                u, v = i / 8 * 2 - 1, j / 8
                frill = 0.05 * math.sin(9 * u + 5 * v + n) * v * v
                yaw, pitch = u * (0.95 - 0.35 * v * v), low + v * 1.45
                r = size * (0.88 + 0.022 * n + 0.10 * v ** 3 + frill * 0.6)
                d = Vector((math.cos(pitch) * math.cos(yaw), math.cos(pitch) * math.sin(yaw), math.sin(pitch)))
                points.append(Vector(at) + lift @ (d * r))
                vein = max(0.0, 1 - abs(u) * 9) + 0.5 * max(0.0, 1 - abs(math.sin(6 * v + 5 * abs(u))) * 5)
                c = mix((0.27, 0.44, 0.21), (0.60, 0.70, 0.32), v * 0.8 + 0.15 * rng.random())
                colours.append(mix(c, (0.90, 0.92, 0.68), min(vein, 1.0) * 0.6))
                if i and j:
                    k = i * 9 + j
                    quads.append((k - 10, k - 1, k, k - 9))
        paint.add(points, quads, colours)


def leek(paint, base, way, long, fat, rng):
    path = [base + way * long * t for t in [i / 10 for i in range(11)]]
    at = len(paint.colours)
    tube(paint, path, [fat * (1.12 if i == 0 else 1.0) for i in range(11)], [(0.80, 0.80, 0.62), (0.98, 0.97, 0.86)], 9)
    for i in range(at, len(paint.colours)):
        paint.colours[i] = mix(paint.colours[i], (0.42, 0.58, 0.26), ((i - at) // 9 / 10 - 0.35) * 1.5)
    side = way.cross(Vector((0, 0, 1))).normalized()
    for n in range(6):
        lean = (way + side * (n - 2.5) * 0.24 + Vector((0, 0, rng.uniform(-0.05, 0.3)))).normalized()
        across = lean.cross(Vector((0, 0, 1))).normalized()
        verts, faces, colours = [], [], []
        size = long * rng.uniform(0.55, 0.8)
        for s in range(7):
            t = s / 6
            mid = path[-1] + lean * size * t - Vector((0, 0, 0.10 * size * t * t * (2 + n % 3)))
            w = fat * 1.05 * (1 - t ** 3)
            fold = Vector((0, 0, w * 0.5))
            verts += [mid - across * w + fold, mid, mid + across * w + fold]
            c = mix((0.40, 0.58, 0.27), (0.22, 0.40, 0.25), t)
            colours += [mix(c, (0.70, 0.78, 0.44), 0.25), c, mix(c, (0.70, 0.78, 0.44), 0.4)]
            if s:
                k = (s - 1) * 3
                faces += [(k, k + 1, k + 4, k + 3), (k + 1, k + 2, k + 5, k + 4)]
        paint.add(verts, faces, colours)


def garden_basket():
    """The basket Tess carries along the bean rows (#885): round, deep and hand-woven, with a hoop to carry it
    by and a crowd of carrots, leeks and a cabbage in it."""
    rng = random.Random(300)
    straw, veg = Paint(), Paint()
    tall, stakes = 0.17, 20

    def reach(z):
        return 0.135 + 0.045 * math.sin(min(z / tall, 1.0) * math.pi * 0.5)
    for row in range(9):
        z = 0.012 + row * 0.0182
        sign = 1 if row % 2 else -1
        wobble = rng.uniform(0, 6.28)
        woven(straw, lambda a, z=z, b=wobble: reach(z) + 0.0018 * math.sin(3 * a + b), z, rng.uniform(0.0165, 0.0205), 0.0045,
                lambda a, s=sign: 0.0058 * s * math.sin(stakes * a), mix(STRAW, (0.62, 0.40, 0.20), rng.random() * 0.65), rng, 160)
    for k in range(stakes):
        a = math.tau * (k + 0.5) / stakes
        out = Vector((math.cos(a), math.sin(a), 0))
        path = [out * reach(t * tall) + Vector((0, 0, t * tall)) for t in [i / 9 for i in range(10)]]
        tube(straw, path, [0.0052] * 10, [(0.44, 0.27, 0.13), (0.86, 0.66, 0.37)], 6)
    # The rim, two withies twisted round each other.
    for turn in (0.0, math.pi):
        ring = []
        for s in range(145):
            a = math.tau * s / 144
            t = a * 16 + turn
            ring.append(Vector((math.cos(a), math.sin(a), 0)) * (reach(tall) + 0.0085 * math.cos(t)) + Vector((0, 0, tall + 0.004 + 0.0085 * math.sin(t))))
        tube(straw, ring, [0.0092] * 145, [(0.46, 0.27, 0.12), (0.92, 0.70, 0.38)], 7)
    # The hoop, three withies plaited, bound where it meets the rim.
    for n in range(3):
        hoop = []
        for s in range(61):
            t = s / 60
            a = math.pi * t
            twist = t * 26 + math.tau * n / 3
            r = reach(tall) + 0.007 * math.cos(twist)
            hoop.append(Vector((math.cos(a) * r, 0.007 * math.sin(twist), 0.105 + math.sin(a) * (0.205 + 0.007 * math.cos(twist)))))
        tube(straw, hoop, [0.0078] * 61, [(0.42, 0.24, 0.11), (0.90, 0.67, 0.35)], 7)
    for s in (-1, 1):
        for k in range(5):
            ring = [Vector((s * (reach(tall) + 0.019 * math.cos(b)), 0.019 * math.sin(b), 0.142 + k * 0.0105)) for b in [math.tau * i / 14 for i in range(15)]]
            tube(straw, ring, [0.0056] * 15, [(0.55, 0.19, 0.13), (0.82, 0.38, 0.25)], 5)
    straw.add([Vector((0, 0, 0.006))] + [Vector((math.cos(math.tau * i / 24) * 0.135, math.sin(math.tau * i / 24) * 0.135, 0.006)) for i in range(24)],
            [(0, 1 + i, 1 + (i + 1) % 24) for i in range(24)], [(0.36, 0.21, 0.11)] * 25)
    # A checked cloth tucked in under them.
    verts, faces, colours = [Vector((0, 0, 0.135))], [], [(0.86, 0.80, 0.68)]
    for i in range(48):
        a = math.tau * i / 48
        for r, z in ((0.10, 0.142), (0.166, 0.170 + 0.007 * math.sin(6 * a)), (0.196, 0.177 + 0.009 * math.sin(6 * a)), (0.207, 0.150 + 0.018 * math.sin(4 * a + 1))):
            verts.append(Vector((math.cos(a) * r, math.sin(a) * r, z)))
            colours.append(mix((0.90, 0.84, 0.70), (0.34, 0.50, 0.60), 0.8 if r > 0.2 else 0.06 + 0.06 * (i % 2)))
        for k in range(3):
            j = (i + 1) % 48
            faces.append((1 + i * 4 + k, 1 + i * 4 + k + 1, 1 + j * 4 + k + 1, 1 + j * 4 + k))
        faces.append((0, 1 + i * 4, 1 + ((i + 1) % 48) * 4))
    straw.add(verts, faces, colours)
    cabbage(veg, (-0.062, 0.030, 0.222), 0.080, rng)
    # Turnips, white below and purple at the shoulder, at the near side.
    for x, y, z, size in ((-0.095, -0.075, 0.190, 0.044), (-0.030, -0.108, 0.192, 0.047), (-0.050, -0.052, 0.214, 0.041)):
        verts, faces = ball(3)
        veg.add([Vector((x, y, z)) + Vector((v.x, v.y, v.z * 0.88 - (0.4 * max(0.0, -v.z - 0.8)))) * size for v in verts], faces,
                [mix(mix((0.80, 0.72, 0.60), (0.97, 0.93, 0.84), v.z + 0.7), (0.62, 0.26, 0.48), (v.z - 0.12) * 3.2) for v in verts])
        for k in range(4):
            way = Vector((math.cos(k * 1.7 + x * 40), math.sin(k * 1.7 + x * 40), 1.5)).normalized()
            tube(veg, [Vector((x, y, z + size * 0.8)) + way * 0.045 * t for t in (0, 0.5, 1)], [0.004, 0.0035, 0.002], [(0.36, 0.50, 0.20), (0.72, 0.78, 0.40)], 5)
    orange = [(0.72, 0.27, 0.09), (0.98, 0.60, 0.24)]
    for n, (x, y, z, turn) in enumerate(((0.105, -0.095, 0.196, 2.75), (0.120, -0.055, 0.204, 2.95), (0.085, -0.105, 0.226, 2.60), (0.125, -0.012, 0.200, 3.10), (0.110, -0.040, 0.236, 2.85), (0.118, 0.022, 0.214, 3.25))):
        way = Vector((math.cos(turn), math.sin(turn) * 0.6, -0.10)).normalized()
        base = Vector((x, y, z))
        root(veg, base, way, rng.uniform(0.15, 0.18), rng.uniform(0.021, 0.026), orange, rng)
        for k in range(4):
            top = (-way + Vector((rng.uniform(-0.2, 0.2), rng.uniform(-0.45, 0.45), rng.uniform(0.0, 0.5)))).normalized()
            frond(veg, base, top, rng.uniform(0.09, 0.13), rng)
    for y, z in ((0.070, 0.200), (0.105, 0.195), (0.088, 0.228)):
        leek(veg, Vector((-0.02 + rng.uniform(-0.01, 0.01), y, z)), Vector((1, rng.uniform(-0.12, 0.05), 0.12)).normalized(), 0.15, 0.0145, rng)
    straw.build("Willow", 1.0)
    veg.build("Vegetables", 0.85)


def bee():
    """A bumblebee, a unit long, nose along -Y (forward in Godot): furry bands, a
    fat tail, legs tucked and four wings. The wings' UVs are at 1 so that
    shaders/bee.gdshader can beat them, the pollen's at a half, the rest at 0."""
    rng = random.Random(792)
    body = Paint()
    gold, dark, cream = (0.96, 0.66, 0.17), (0.16, 0.10, 0.07), (0.98, 0.90, 0.70)

    def lump(at, size, tone, fluff, detail=3, part=0.0):
        verts, faces = ball(detail)
        points, colours = [], []
        for v in verts:
            shag = 1 + fluff * (noise_at(v * 9.0) + rng.uniform(-0.4, 0.4))
            points.append(Vector(at) + Vector((v.x * size[0], v.y * size[1], v.z * size[2])) * shag)
            c = tone(v)
            colours.append(mix(mix(c, (0.10, 0.06, 0.05), 0.30 * max(0.0, -v.z)), (1.0, 0.90, 0.62), 0.22 * max(0.0, v.z)))
        body.add(points, faces, colours, [(part, 0)] * len(points))
    lump((0, 0.17, 0.0), (0.225, 0.31, 0.21),
            lambda v: cream if v.y > 0.72 else (dark if v.y > 0.30 or -0.42 < v.y < -0.05 else gold), 0.05, 4)
    lump((0, -0.15, 0.03), (0.20, 0.20, 0.195), lambda v: gold if v.y < 0.25 else dark, 0.07, 4)
    lump((0, -0.37, 0.0), (0.135, 0.115, 0.13), lambda v: dark, 0.04)
    for s in (-1, 1):
        lump((s * 0.085, -0.43, 0.035), (0.038, 0.034, 0.052), lambda v: mix((0.05, 0.04, 0.05), (0.75, 0.80, 0.85), (v.z - 0.45) * 2.2), 0.0, 2)
        tube(body, [Vector((s * 0.04, -0.46, 0.08)), Vector((s * 0.075, -0.53, 0.15)), Vector((s * 0.105, -0.61, 0.13))], [0.013, 0.012, 0.016], [dark, (0.35, 0.24, 0.16)], 5)
        for y, back in ((-0.20, -0.05), (-0.08, 0.03), (0.04, 0.11)):
            tube(body, [Vector((s * 0.12, y, -0.11)), Vector((s * 0.20, y + back * 0.6, -0.17)), Vector((s * 0.17, y + back * 1.6, -0.27))], [0.020, 0.018, 0.010], [dark, (0.42, 0.28, 0.16)], 5)
        # The pollen basket on her back leg.
        lump((s * 0.19, 0.13, -0.22), (0.045, 0.065, 0.05), lambda v: (0.98, 0.80, 0.34), 0.06, 2, 0.5)
        for fore, (long, wide, y, sweep) in enumerate(((0.46, 0.13, -0.13, 0.25), (0.31, 0.10, 0.0, 0.62))):
            root_at = Vector((s * 0.07, y, 0.20))
            way = Vector((s * math.cos(sweep), math.sin(sweep), 0.16)).normalized()
            across = Vector((-way.y * s, abs(way.x), 0)).normalized()
            verts, faces, colours, uvs = [], [], [], []
            for i in range(9):
                t = i / 8
                w = wide * math.sin(math.pi * min(0.06 + 0.86 * t ** 0.75, 1.0))
                for j in range(5):
                    u = j / 4 * 2 - 1
                    verts.append(root_at + way * long * t + across * u * w + Vector((0, 0, 0.02 * (1 - u * u))))
                    vein = 1.0 if j in (0, 2) or i in (3, 6) else 0.0
                    colours.append(mix((1.0, 0.97, 0.88), (0.66, 0.50, 0.33), vein * 0.55))
                    uvs.append((1.0, t))
                if i:
                    for j in range(4):
                        k = (i - 1) * 5 + j
                        faces.append((k, k + 1, k + 6, k + 5))
            body.add(verts, faces, colours, uvs)
    body.build("Bee", 0.9)


def noise_at(p):
    return noise.noise(p)


def write(name, make):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    make()
    bpy.ops.export_scene.gltf(filepath=f"{OUT}/{name}.glb", export_format="GLB", export_yup=True,
            export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_animations=False)
    print("WROTE", name, sum(len(m.polygons) for m in bpy.data.meshes), "faces")


MODELS = {"blackberry_bush": bush, "blackberry_punnet": punnet, "lantern_coin": coin, "loaf": loaf,
        "spice_packet": spice, "garden_basket": garden_basket, "bee": bee}
# Name some after the folder to make only those.
for chosen in sys.argv[sys.argv.index("--") + 2:] or MODELS:
    write(chosen, MODELS[chosen])
