"""The great trees round the shrine clearing (#902): our own models, made in Blender.

Three old trees with buttressed trunks, heavy boughs reaching out over open ground and crowns of
soft painted clumps, so their leaves close over a clearing. +X is the side a tree reaches towards.

    "C:/Program Files/Blender Foundation/Blender 4.4/blender.exe" -b --python tools/props/great_trees.py

Writes assets/placeholder/greatwood/great_tree_<n>.glb. Each has two meshes: Wood (colour: red is
how open to the light a place is, green is moss) and Leaves (cards and dark hearts; colour: red is
how high in its clump, green is a number of its own, blue is 1 for a card and 0 for a heart).
"""
import math, os, random
import bpy
from mathutils import Vector, Quaternion, noise

OUT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../assets/placeholder/greatwood"))
UP = Vector((0, 0, 1))


class Build:
    def __init__(self):
        self.v, self.f, self.uv, self.col, self.nor = [], [], [], [], []

    def add(self, p, uv, col, n=None):
        self.v.append(p); self.uv.append(uv); self.col.append(col); self.nor.append(n)
        return len(self.v) - 1

    def make(self, name):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata([tuple(p) for p in self.v], [], self.f)
        layer = mesh.uv_layers.new(name="UVMap")
        for loop in mesh.loops:
            layer.data[loop.index].uv = self.uv[loop.vertex_index]
        paint = mesh.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        for i, c in enumerate(self.col):
            paint.data[i].color = (c[0], c[1], c[2], 1.0)
        mesh.color_attributes.active_color = paint
        for poly in mesh.polygons:
            poly.use_smooth = True
        if self.nor[0] is not None:
            mesh.normals_split_custom_set_from_vertices([tuple(n) for n in self.nor])
        mat = bpy.data.materials.new(name); mat.use_nodes = True
        node = mat.node_tree.nodes.new("ShaderNodeVertexColor"); node.layer_name = "Col"
        mat.node_tree.links.new(node.outputs[0], mat.node_tree.nodes["Principled BSDF"].inputs[0])
        mesh.materials.append(mat)
        thing = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(thing)
        return thing


def curve(points, steps):
    """A smooth line through the points (Catmull-Rom)."""
    p = [2 * points[0] - points[1]] + points + [2 * points[-1] - points[-2]]
    out = []
    for i in range(1, len(p) - 2):
        for s in range(steps):
            t = s / steps
            a, b, c, d = p[i - 1], p[i], p[i + 1], p[i + 2]
            out.append(0.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t
                              + (3 * b - a - 3 * c + d) * t ** 3))
    return out + [points[-1]]


def tube(wood, line, radius, sides, lobes=None, seed=0.0):
    rings, along = [], 0.0
    side = None
    for i, p in enumerate(line):
        way = (line[min(i + 1, len(line) - 1)] - line[max(i - 1, 0)]).normalized()
        if i:
            along += (p - line[i - 1]).length
        side = way.orthogonal().normalized() if side is None else (side - way * side.dot(way)).normalized()
        over = way.cross(side)
        part = i / (len(line) - 1)
        ring = []
        for k in range(sides + 1):
            turn = math.tau * (k % sides) / sides
            out = side * math.cos(turn) + over * math.sin(turn)
            r = radius(part)
            if lobes:
                r *= lobes(p.z, turn)
            r *= 1.0 + 0.16 * noise.noise(Vector((out.x * 1.6, out.y * 1.6, along * 0.5 + seed)))
            place = p + out * r
            open_to = 0.45 + 0.55 * min(1.0, max(0.0, (out.z + 1.0) * 0.5 + 0.2))
            open_to *= 0.55 + 0.45 * min(1.0, max(0.0, place.z / 2.2))
            moss = max(0.0, out.z) * 0.9 + max(0.0, 1.0 - place.z / 2.6) * 0.75
            ring.append(wood.add(place, (k / sides * max(1, round(radius(0) * 5)), along * 0.42),
                                 (open_to, min(1.0, moss), part)))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for k in range(sides):
            wood.f.append((a[k], a[k + 1], b[k + 1], b[k]))


def clump(leaves, at, size, rnd, cards):
    """One soft mass of leaves: a dark heart, shingled over with painted cards."""
    squash = Vector((1.0, 1.0, 0.68))
    base = len(leaves.v)
    rows, cols = 5, 9
    for r in range(rows + 1):
        for c in range(cols):
            tilt, turn = math.pi * r / rows, math.tau * c / cols
            n = Vector((math.sin(tilt) * math.cos(turn), math.sin(tilt) * math.sin(turn), math.cos(tilt)))
            wob = 0.70 * (1 + 0.18 * noise.noise(n * 1.7 + at))
            leaves.add(at + Vector(a * b for a, b in zip(n, squash)) * size * wob, (0.5, 0.5),
                       (0.5 + 0.5 * n.z, 0.5, 0.0), n)
    for r in range(rows):
        for c in range(cols):
            d = (c + 1) % cols
            leaves.f.append((base + r * cols + c, base + (r + 1) * cols + c, base + (r + 1) * cols + d, base + r * cols + d))
    for i in range(cards):
        z = 1 - 2 * (i + 0.5) / cards
        turn = i * 2.39996 + rnd.uniform(-0.3, 0.3)
        n = Vector((math.sqrt(1 - z * z) * math.cos(turn), math.sqrt(1 - z * z) * math.sin(turn), z))
        reach = rnd.uniform(0.78, 1.04) * (1 + 0.18 * noise.noise(n * 1.7 + at))
        mid = at + Vector(a * b for a, b in zip(n, squash)) * size * reach
        face = (n + Vector((rnd.gauss(0, .38), rnd.gauss(0, .38), rnd.gauss(0.12, .3)))).normalized()
        # Sprays hang: their tips point down and out.
        tip = (n * 0.55 - UP * 0.8 + Vector((rnd.gauss(0, .4), rnd.gauss(0, .4), 0)))
        tip = (tip - face * tip.dot(face)).normalized()
        across = face.cross(tip)
        half = size * rnd.uniform(0.34, 0.48)
        own = rnd.random()
        spot = [leaves.add(mid + across * x * half + tip * y * half - face * 0.12 * half * (x * x + y * y),
                           (0.5 + x / 2, 0.5 + y / 2), (0.5 + 0.5 * n.z, own, 1.0), n)
                for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        leaves.f.append(tuple(spot))


def tree(number, height, girth, lean, boughs, seed, roots=7):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    rnd = random.Random(seed)
    wood, leaves = Build(), Build()
    spine = curve([Vector((-lean * 0.12, 0, -1.6)), Vector((0, 0, 0)),
                   Vector((lean * 0.10, rnd.uniform(-.3, .3), height * 0.26)),
                   Vector((-lean * 0.05, rnd.uniform(-.4, .4), height * 0.5)),
                   Vector((lean * 0.30, rnd.uniform(-.5, .5), height * 0.76))], 6)
    phase = rnd.uniform(0, 6)

    def flare(z, turn):
        low = math.exp(-max(z, 0.0) / 1.15)
        ridge = 0.5 + 0.5 * math.cos(turn * roots + phase)
        return 1 + low * (0.35 + 0.95 * ridge * ridge) + 0.07 * math.cos(turn * roots + phase + z * 0.4)
    tube(wood, spine, lambda t: girth * (1 - 0.62 * t), 28, flare, seed)
    for k in range(roots):
        turn = (math.tau * k - phase) / roots + rnd.uniform(-.12, .12)
        out = Vector((math.cos(turn), math.sin(turn), 0))
        bend = Vector((-out.y, out.x, 0)) * rnd.uniform(-.7, .7)
        far = girth * rnd.uniform(2.3, 3.3)
        tube(wood, curve([out * girth * 0.9 + UP * 0.75, out * girth * 1.55 + UP * 0.28,
                          out * far * 0.8 + bend * 0.5 + UP * 0.05, out * far + bend - UP * 0.5], 4),
             lambda t: girth * (0.36 - 0.22 * t), 8, None, seed + k)
    ends = []
    for start, turn, reach, rise, thick in boughs:
        spot = spine[int(start * (len(spine) - 1))]
        out = Vector((math.cos(math.radians(turn)), math.sin(math.radians(turn)), 0))
        aside = Vector((-out.y, out.x, 0))
        w = rnd.uniform(-.9, .9)
        line = curve([spot - out * girth * 0.2, spot + out * reach * 0.3 + UP * rise * 0.55 + aside * w * 0.5,
                      spot + out * reach * 0.66 + UP * rise * 0.7 - aside * w,
                      spot + out * reach + UP * rise], 5)
        tube(wood, line, lambda t: girth * thick * (1 - 0.78 * t), 10, None, seed + turn)
        ends.append((line[-1], 1.0)); ends.append((line[int(len(line) * 0.62)] + UP * 0.9, 0.9))
        for s in (-1, 1):
            root = line[int(len(line) * rnd.uniform(0.42, 0.6))]
            far = root + (out * rnd.uniform(.5, .8) + aside * s).normalized() * reach * rnd.uniform(.32, .45) \
                + UP * rnd.uniform(.5, 1.7)
            tube(wood, curve([root, (root + far) / 2 + UP * 0.35, far], 4),
                 lambda t: girth * thick * 0.42 * (1 - 0.75 * t), 7, None, seed + turn + s)
            ends.append((far, 0.85))
    top = spine[-1]
    ends += [(top + UP * height * 0.10, 1.25), (top + Vector((1.9, 0.8, height * 0.02)), 1.05),
             (top + Vector((-1.7, -1.2, height * 0.03)), 1.05), (top + Vector((0.2, 2.0, 0)), 0.95)]
    for at, part in ends:
        size = height * 0.128 * part * rnd.uniform(0.9, 1.15)
        clump(leaves, at, size, rnd, int(74 * part) + 16)
        # A smaller tuft riding each one breaks the outline up.
        off = Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-.25, .5))).normalized()
        clump(leaves, at + off * size * 0.95, size * rnd.uniform(.5, .64), rnd, 38)
    wood.make("Wood"); leaves.make("Leaves")
    bpy.ops.object.select_all(action="SELECT")
    path = os.path.join(OUT, f"great_tree_{number}.glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_apply=True,
                              export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_materials="EXPORT")
    lows = [p for p in leaves.v]
    print("TREE", number, "wood", len(wood.f), "leaves", len(leaves.f), "lowest leaf %.1f top %.1f reach %.1f back %.1f"
          % (min(p.z for p in lows), max(p.z for p in lows), max(p.x for p in lows), min(p.x for p in lows)))


# start (part of the trunk), turn (degrees from +X), reach, rise, thickness
tree(1, 15.5, 1.05, 2.2, [(.58, 6, 8.6, 3.4, .5), (.66, 62, 6.8, 3.4, .42), (.62, -58, 7.2, 3.2, .44),
                          (.74, 140, 4.6, 2.6, .34), (.72, -135, 4.8, 2.4, .34)], 11)
tree(2, 18.0, 0.92, 1.4, [(.62, -8, 7.4, 3.8, .46), (.70, 48, 6.4, 3.2, .4), (.66, -72, 5.8, 3.4, .4),
                          (.78, 165, 4.4, 2.6, .34)], 29, 6)
tree(3, 14.0, 1.2, 3.0, [(.54, 20, 8.0, 3.8, .5), (.60, -30, 8.2, 3.6, .48), (.70, 95, 5.4, 2.8, .36),
                         (.70, -110, 5.4, 2.8, .36), (.78, 180, 3.8, 2.4, .3)], 47, 8)
