"""Builds the reef's five fish (#1143): storybook-chunky, our own.

    blender -b --python tools/reef/model_fish.py -- OUT_FOLDER [SHEET.png]

Each is one mesh with its colour in vertex colours ("Col", exported as COLOR_0). The alpha of
that colour is how much of the tail's wag reaches the point (0 nose, 1 tail), which
shaders/reef/reef_fish.gdshader reads. Nose along -Z in the game (+Y here), origin at the
middle, real size in metres.
"""
import math
import os
import sys

import bpy
from mathutils import Vector

ARGS = sys.argv[sys.argv.index("--") + 1:]
OUT = ARGS[0]
SHEET = ARGS[1] if len(ARGS) > 1 else ""


def linear(colour):
    """sRGB hex to the linear numbers a vertex colour holds."""
    values = [int(colour[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    return [v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in values]


def mix(a, b, t):
    t = max(0.0, min(1.0, t))
    return [x + (y - x) * t for x, y in zip(a, b)]


def smooth(low, high, x):
    t = max(0.0, min(1.0, (x - low) / (high - low)))
    return t * t * (3 - 2 * t)


def curve(points, u):
    """A smooth line through (u, value) points."""
    if u <= points[0][0]:
        return points[0][1]
    for i in range(len(points) - 1):
        a, b = points[i], points[i + 1]
        if u <= b[0]:
            before = points[max(i - 1, 0)]
            after = points[min(i + 2, len(points) - 1)]
            t = (u - a[0]) / (b[0] - a[0])
            m0 = (b[1] - before[1]) / max(b[0] - before[0], 1e-6) * (b[0] - a[0])
            m1 = (after[1] - a[1]) / max(after[0] - a[0], 1e-6) * (b[0] - a[0])
            return ((2 * t**3 - 3 * t**2 + 1) * a[1] + (t**3 - 2 * t**2 + t) * m0
                    + (-2 * t**3 + 3 * t**2) * b[1] + (t**3 - t**2) * m1)
    return points[-1][1]


class Fish:
    """Gathers points (with colours) and faces. u runs 0 at the nose to 1 at the tail's tip."""

    def __init__(self, length, body_share):
        self.length = length
        self.body_share = body_share
        self.points = []
        self.colours = []
        self.faces = []

    def y(self, u):
        return self.length * (0.5 - u)

    def u(self, y):
        return 0.5 - y / self.length

    def add(self, point, colour, wag=None):
        u = self.u(point[1])
        if wag is None:
            wag = smooth(0.12, 1.0, u)
        self.points.append(Vector(point))
        self.colours.append((colour[0], colour[1], colour[2], wag))
        return len(self.points) - 1

    def body(self, high, wide, belly, paint, rings=22, sides=14, spine=None):
        """Lofts rings from nose to the tail's root. high, wide, belly are (u, metres)."""
        rows = []
        for r in range(rings + 1):
            t = r / rings
            # Closer rings at the head, where the shape turns.
            u = self.body_share * (t ** 1.25)
            h, w = curve(high, u), curve(wide, u)
            low = curve(belly, u)
            mid = 0.0 if spine is None else curve(spine, u)
            if r == 0:
                rows.append([self.add((0, self.y(u), mid), paint(u, 0.0, 0.0))])
                continue
            row = []
            for s in range(sides):
                a = math.tau * s / sides
                up, out = math.cos(a), math.sin(a)
                z = up * (h if up >= 0 else low)
                # A little squared off, so the flanks are full.
                x = math.copysign(abs(out) ** 0.9, out) * w
                row.append(self.add((x, self.y(u), mid + z), paint(u, up, out)))
            rows.append(row)
        for r in range(rings):
            a, b = rows[r], rows[r + 1]
            for s in range(sides):
                n = (s + 1) % sides
                if r == 0:
                    self.faces.append((a[0], b[s], b[n]))
                else:
                    self.faces.append((a[s], b[s], b[n], a[n]))
        self.faces.append(tuple(rows[-1]))

    def fin(self, roots, tips, root_colour, tip_colour, thick=0.0):
        """A sheet between two lines of points (x, u, z), painted from root to tip."""
        first = [self.add((p[0], self.y(p[1]), p[2]), root_colour) for p in roots]
        rays = [1.0 if i % 2 == 0 else 0.74 for i in range(len(tips))]
        middle = [self.add(((a[0] + b[0]) / 2 + thick, self.y((a[1] + b[1]) / 2), (a[2] + b[2]) / 2),
                           [c * ray for c in mix(root_colour, tip_colour, 0.45)])
                  for a, b, ray in zip(roots, tips, rays)]
        last = [self.add((p[0], self.y(p[1]), p[2]), [c * (0.4 + 0.6 * ray) for c in tip_colour])
                for p, ray in zip(tips, rays)]
        for one, two in ((first, middle), (middle, last)):
            for i in range(len(one) - 1):
                self.faces.append((one[i], two[i], two[i + 1], one[i + 1]))

    def ball(self, centre, radius, squash, colour, sides=8, rows=4, toward=1.0):
        """A dome on the flank facing sideways (toward = which side)."""
        cx, cy, cz = centre
        rings = []
        for r in range(rows):
            lift = (math.pi / 2) * r / rows
            ring = []
            for s in range(sides):
                a = math.tau * s / sides
                ring.append(self.add((cx + toward * math.sin(lift) * radius * squash,
                                      cy + math.cos(a) * math.cos(lift) * radius,
                                      cz + math.sin(a) * math.cos(lift) * radius), colour, 0.0))
            rings.append(ring)
        top = self.add((cx + toward * radius * squash, cy, cz), colour, 0.0)
        for r in range(rows - 1):
            for s in range(sides):
                n = (s + 1) % sides
                face = (rings[r][s], rings[r][n], rings[r + 1][n], rings[r + 1][s])
                self.faces.append(face if toward > 0 else face[::-1])
        for s in range(sides):
            face = (rings[-1][s], rings[-1][(s + 1) % sides], top)
            self.faces.append(face if toward > 0 else face[::-1])

    def eyes(self, u, z, wide, radius, iris, pupil="10141c", look=0.0):
        """Big storybook eyes: an iris ring, a pupil and a catch of light, both sides."""
        for side in (-1.0, 1.0):
            x = side * (curve(wide, u) * 0.88)
            y = self.y(u)
            self.ball((x, y, z), radius, 0.55, linear(iris), 10, 3, side)
            self.ball((x + side * radius * 0.40, y + radius * look, z), radius * 0.62, 0.45,
                      linear(pupil), 8, 3, side)
            self.ball((x + side * radius * 0.62, y + radius * (0.24 + look), z + radius * 0.24),
                      radius * 0.2, 0.6, linear("ffffff"), 6, 2, side)

    def pectorals(self, u, z, wide, size, root, tip, steps=6):
        """A round little paddle on each flank, held out and back."""
        du = size / self.length
        for side in (-1.0, 1.0):
            x = side * curve(wide, u) * 0.92
            roots, tips = [], []
            for i in range(steps + 1):
                k = i / steps
                angle = math.radians(42 - 100 * k)
                reach = 0.62 + 0.38 * math.sin(math.pi * (0.12 + 0.76 * k))
                roots.append((x, u - du * 0.06 + du * 0.10 * k, z + size * (0.13 - 0.26 * k)))
                tips.append((x + side * size * 0.52 * reach, u + du * 0.90 * reach * math.cos(angle),
                             z + size * 0.90 * reach * math.sin(angle)))
            self.fin(roots, tips, root, tip)

    def mouth(self, u_from, u_to, z_from, z_to, wide, colour):
        """A curved line of a mouth, with the corner turned up."""
        for side in (-1.0, 1.0):
            line = []
            for i in range(5):
                k = i / 4
                u = u_from + (u_to - u_from) * k
                z = z_from + (z_to - z_from) * k * k
                line.append((side * (curve(wide, u) * 1.02 + 0.0006), u, z))
            thick = self.length * 0.006
            roots = [(p[0], p[1], p[2] + thick) for p in line]
            tips = [(p[0], p[1], p[2] - thick * (1.0 - 0.6 * i / 4)) for i, p in enumerate(line)]
            self.fin(roots, tips, linear(colour), linear(colour))

    def tail(self, root_u, root_high, span, reach, fork, root, tip, steps=12):
        """A tail fin from the body's end: span its half height, fork how deep the notch."""
        roots, tips = [], []
        for i in range(steps + 1):
            s = i / steps * 2.0 - 1.0
            roots.append((0.0, root_u - 0.02, s * root_high))
            far = root_u + (1.0 - root_u) * (1.0 - fork * (1.0 - abs(s) ** 1.3))
            tips.append((0.0, far * reach, s * span * (1.0 - 0.12 * s * s)))
        self.fin(roots, tips, root, tip)

    def ridge(self, high, u_from, u_to, tall, sweep, root, tip, up=1.0, steps=7, spine=None,
              shape=None):
        """A back or belly fin sitting along the body's edge."""
        roots, tips = [], []
        for i in range(steps + 1):
            s = i / steps
            u = u_from + (u_to - u_from) * s
            base = curve(high, u) * 0.92
            mid = 0.0 if spine is None else curve(spine, u)
            roots.append((0.0, u, mid + up * base))
            rise = math.sin(math.pi * min(0.08 + s * 0.92, 1.0)) ** 0.7 if shape is None else shape(s)
            tips.append((0.0, u + sweep * (0.35 + 0.65 * s), mid + up * (base + tall * rise)))
        self.fin(roots, tips, root, tip)

    def make(self, name):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.points, [], self.faces)
        mesh.update()
        colours = mesh.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        for i, colour in enumerate(self.colours):
            colours.data[i].color = colour
        mesh.color_attributes.active_color = colours
        for face in mesh.polygons:
            face.use_smooth = True
        thing = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(thing)
        return thing


def silver():
    """The shoaler: slim, blue-green back, bright flank, a dark fine line."""
    f = Fish(0.25, 0.80)
    high = [(0, 0), (0.06, 0.016), (0.20, 0.031), (0.38, 0.035), (0.58, 0.025), (0.72, 0.012), (0.80, 0.008)]
    belly = [(0, 0), (0.06, 0.013), (0.20, 0.029), (0.38, 0.034), (0.58, 0.022), (0.72, 0.010), (0.80, 0.007)]
    wide = [(0, 0), (0.06, 0.011), (0.22, 0.019), (0.42, 0.019), (0.62, 0.011), (0.80, 0.003)]
    back, flank, under = linear("1f5c72"), linear("a9d3da"), linear("eef6ee")

    def paint(u, up, out):
        c = mix(under, flank, smooth(-0.65, -0.1, up))
        c = mix(c, back, smooth(0.3, 0.7, up))
        if 0.02 < up < 0.3 and u > 0.24:
            c = mix(c, linear("e9fbff"), 0.8)
        if abs(u - 0.25) < 0.012 and up < 0.4:
            c = mix(c, back, 0.5)
        return c

    f.body(high, wide, belly, paint, 16, 10)
    f.mouth(0.012, 0.085, -0.006, -0.002, wide, "274a55")
    f.tail(0.78, 0.008, 0.045, 1.0, 0.62, linear("4f8c9a"), linear("e8cf66"), 8)
    f.ridge(high, 0.36, 0.55, 0.020, 0.07, linear("2e6c80"), linear("8fc0c4"),
            shape=lambda s: (1 - s) ** 0.8 * smooth(0, 0.2, s) + 0.06)
    f.ridge(belly, 0.58, 0.70, 0.010, 0.04, linear("cfe4dc"), linear("d8c46a"), -1.0)
    f.pectorals(0.27, -0.008, wide, 0.038, linear("9fc9c8"), linear("e4d98e"), 4)
    f.eyes(0.13, 0.006, wide, 0.0105, "f3d263")
    return f


def ember():
    """Round, warm orange with cream bands: the friendly one."""
    f = Fish(0.22, 0.76)
    high = [(0, 0), (0.05, 0.022), (0.18, 0.047), (0.36, 0.058), (0.54, 0.045), (0.68, 0.018), (0.76, 0.012)]
    belly = [(0, 0), (0.05, 0.020), (0.18, 0.043), (0.36, 0.053), (0.54, 0.040), (0.68, 0.016), (0.76, 0.011)]
    wide = [(0, 0), (0.05, 0.015), (0.20, 0.029), (0.40, 0.030), (0.60, 0.017), (0.76, 0.004)]
    orange, deep, cream = linear("ff7a1c"), linear("d9430f"), linear("ffefc6")

    def paint(u, up, out):
        c = mix(linear("ffb545"), orange, smooth(-0.6, 0.0, up))
        c = mix(c, deep, smooth(0.45, 0.95, up))
        for at, half in ((0.27, 0.045), (0.55, 0.035)):
            bow = at + 0.03 * (1 - abs(up))
            c = mix(c, linear("7a2410"), 1 - smooth(half * 1.05, half * 1.6, abs(u - bow)))
            c = mix(c, cream, 1 - smooth(half * 0.75, half * 1.05, abs(u - bow)))
        if u < 0.07:
            c = mix(c, linear("ffc07a"), 0.6)
        return c

    f.body(high, wide, belly, paint, 30, 14)
    f.mouth(0.012, 0.11, -0.016, -0.006, wide, "6e1f0e")
    f.tail(0.74, 0.012, 0.047, 1.0, 0.25, orange, linear("ffe0a0"))
    f.ridge(high, 0.24, 0.66, 0.026, 0.08, deep, linear("ffc23c"),
            shape=lambda s: 0.55 + 0.45 * math.sin(math.pi * s) - 0.4 * s * s)
    f.ridge(belly, 0.46, 0.66, 0.022, 0.08, orange, linear("ffc23c"), -1.0)
    f.pectorals(0.33, -0.012, wide, 0.050, linear("ffa230"), linear("fff0c2"), 9)
    f.eyes(0.14, 0.012, wide, 0.0155, "fff3d8")
    return f


def lantern():
    """Small, plum, with a pale stripe that glows, and great big eyes for the dark."""
    f = Fish(0.18, 0.78)
    high = [(0, 0), (0.05, 0.017), (0.18, 0.033), (0.34, 0.037), (0.56, 0.025), (0.70, 0.011), (0.78, 0.008)]
    belly = [(0, 0), (0.05, 0.015), (0.18, 0.030), (0.34, 0.034), (0.56, 0.022), (0.70, 0.010), (0.78, 0.007)]
    wide = [(0, 0), (0.05, 0.012), (0.22, 0.022), (0.40, 0.020), (0.62, 0.011), (0.78, 0.003)]
    plum, night, glow = linear("5e2a6e"), linear("2c1646"), linear("dcfff0")

    def paint(u, up, out):
        c = mix(linear("8d4a86"), plum, smooth(-0.7, -0.1, up))
        c = mix(c, night, smooth(0.25, 0.85, up))
        # The stripe: the sides' own row of points, so it stays crisp.
        if abs(up - 0.0) < 0.3 and 0.2 < u < 0.76:
            c = list(glow)
        return c

    f.body(high, wide, belly, paint, 20, 14)
    f.tail(0.76, 0.008, 0.034, 1.0, 0.45, plum, linear("c67ab8"))
    f.ridge(high, 0.34, 0.62, 0.017, 0.08, night, linear("b05fae"))
    f.ridge(belly, 0.52, 0.68, 0.012, 0.06, plum, linear("b05fae"), -1.0)
    f.mouth(0.012, 0.085, -0.010, -0.004, wide, "1a0c28")
    f.pectorals(0.31, -0.015, wide, 0.034, linear("8d4a86"), linear("e7b6dc"), 4)
    f.eyes(0.135, 0.008, wide, 0.0125, "bff2e2")
    return f


def slate():
    """The big slow wrasse: a heavy brow, thick lips, heavy-lidded and thinking."""
    f = Fish(0.90, 0.80)
    high = [(0, 0), (0.03, 0.055), (0.09, 0.100), (0.17, 0.168), (0.30, 0.190), (0.50, 0.155), (0.70, 0.075), (0.80, 0.060)]
    belly = [(0, 0), (0.03, 0.050), (0.09, 0.085), (0.17, 0.110), (0.34, 0.145), (0.52, 0.125), (0.70, 0.065), (0.80, 0.055)]
    wide = [(0, 0), (0.03, 0.048), (0.10, 0.072), (0.25, 0.098), (0.45, 0.090), (0.65, 0.048), (0.80, 0.015)]
    blue, dark, pale = linear("527f9c"), linear("2b4866"), linear("a9c1bd")

    def paint(u, up, out):
        c = mix(pale, blue, smooth(-0.55, 0.05, up))
        c = mix(c, dark, smooth(0.35, 0.9, up))
        # Soft broad bars and a warmer face.
        bar = 0.5 + 0.5 * math.sin((u - 0.3) * math.tau * 5.0)
        if 0.32 < u < 0.72 and up > -0.3:
            c = mix(c, dark, smooth(0.55, 0.9, bar) * 0.55)
        if u < 0.2:
            c = mix(c, linear("7d93a8"), 0.5 * (1 - smooth(0.1, 0.2, u)))
        if abs(u - 0.25 - 0.04 * (1 - up * up)) < 0.011 and up < 0.55:
            c = mix(c, dark, 0.65)
        return c

    f.body(high, wide, belly, paint, 28, 16)
    # Lips: two soft rolls at the front, a little pout.
    for z, r in ((0.006, 0.033), (-0.036, 0.028)):
        for side in (-1.0, 1.0):
            f.ball((side * 0.004, f.y(0.034), z), r, 1.3, linear("b9a2a4"), 10, 3, side)
    f.tail(0.78, 0.058, 0.150, 1.0, 0.12, dark, linear("7fb0b4"))
    f.ridge(high, 0.27, 0.70, 0.065, 0.09, dark, linear("6fa0ae"), steps=10,
            shape=lambda s: 0.55 + 0.45 * smooth(0.45, 0.85, s) - 0.5 * smooth(0.85, 1.0, s))
    f.ridge(belly, 0.54, 0.72, 0.055, 0.08, blue, linear("8fbcb8"), -1.0)
    f.mouth(0.045, 0.135, -0.026, -0.014, wide, "22364d")
    f.pectorals(0.30, -0.040, wide, 0.170, linear("6d97a8"), linear("e4d79a"), 8)
    f.eyes(0.125, 0.048, wide, 0.040, "f0ce6e", look=-0.08)
    # Lids and brows: what makes it look thoughtful.
    for side in (-1.0, 1.0):
        x = side * curve(wide, 0.12) * 0.9
        roots = [(x, 0.085, 0.074), (x + side * 0.014, 0.12, 0.093), (x, 0.165, 0.082)]
        tips = [(x + side * 0.022, 0.082, 0.058), (x + side * 0.042, 0.118, 0.066), (x + side * 0.024, 0.162, 0.062)]
        f.fin(roots, tips, dark, linear("45688a"))
    return f


def ribbon():
    """Long and pale, a red-gold mane down its back: the thing at the edge."""
    f = Fish(1.60, 0.97)
    high = [(0, 0), (0.015, 0.052), (0.05, 0.092), (0.12, 0.100), (0.30, 0.080), (0.60, 0.058), (0.85, 0.032), (0.97, 0.008)]
    belly = [(0, 0), (0.015, 0.042), (0.05, 0.072), (0.12, 0.084), (0.30, 0.068), (0.60, 0.048), (0.85, 0.028), (0.97, 0.007)]
    wide = [(0, 0), (0.015, 0.032), (0.05, 0.054), (0.14, 0.050), (0.50, 0.032), (0.85, 0.015), (0.97, 0.002)]
    pale, blue, rose = linear("d5e2e2"), linear("7fa3bd"), linear("e0776a")

    def paint(u, up, out):
        c = mix(linear("f2efe4"), pale, smooth(-0.6, 0.0, up))
        c = mix(c, blue, smooth(0.4, 0.95, up))
        spot = math.sin(u * 62.0)
        if spot > 0.75 and abs(up) < 0.3 and 0.14 < u < 0.9:
            c = mix(c, linear("5f82a8"), 0.7)
        return c

    f.body(high, wide, belly, paint, 40, 10)
    f.ridge(high, 0.07, 0.95, 0.095, 0.045, rose, linear("ffc08a"), steps=38,
            shape=lambda s: (1.30 - s) * (0.85 + 0.15 * math.cos(s * 40)) if s > 0.04 else 1.6)
    # Two long plumes over the head.
    for back, tall in ((0.0, 0.20), (0.03, 0.15)):
        f.fin([(0, 0.055 + back, 0.082), (0, 0.078 + back, 0.090)],
              [(0, 0.17 + back * 2, tall + 0.05), (0, 0.192 + back * 2, tall + 0.025)],
              rose, linear("ffd29a"))
    f.ridge(belly, 0.35, 0.93, 0.030, 0.03, linear("bcd0d6"), linear("e6b7a6"), -1.0, steps=20,
            shape=lambda s: 0.9 - 0.6 * s)
    f.tail(0.95, 0.008, 0.055, 1.0, 0.2, rose, linear("f6b98a"), steps=6)
    f.mouth(0.008, 0.06, -0.028, -0.020, wide, "3d5670")
    f.pectorals(0.115, -0.030, wide, 0.110, pale, linear("eec0ae"))
    f.eyes(0.045, 0.024, wide, 0.033, "cfe9f2")
    return f


def export(thing, name):
    for other in bpy.context.collection.objects:
        other.select_set(other == thing)
    bpy.context.view_layer.objects.active = thing
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), use_selection=True,
                              export_format="GLB", export_vertex_color="ACTIVE",
                              export_active_vertex_color_when_no_material=True,
                              export_materials="NONE", export_yup=True)


def sheet(things):
    """Side views, then from in front and above, each fish scaled to fill its row."""
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    shading = scene.display.shading
    shading.light = "STUDIO"
    shading.color_type = "VERTEX"
    scene.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("w")
    world.color = (0.02, 0.07, 0.10)
    scene.world = world
    for i, thing in enumerate(things):
        size = 1.0 / thing.dimensions.y
        row = (len(things) - 1) / 2 - i
        thing.scale = (size,) * 3
        # Side on: nose to the left.
        thing.rotation_euler = (0, 0, math.pi / 2)
        thing.location = (-0.6, 0, row * 0.55)
        other = thing.copy()
        bpy.context.collection.objects.link(other)
        other.rotation_euler = (math.radians(12), 0, math.radians(148))
        other.location = (0.65, 0, row * 0.55)
    camera = bpy.data.cameras.new("c")
    camera.type = "ORTHO"
    camera.ortho_scale = len(things) * 0.56
    eye = bpy.data.objects.new("c", camera)
    scene.collection.objects.link(eye)
    eye.location = (0, -10, 0)
    eye.rotation_euler = (math.pi / 2, 0, 0)
    scene.camera = eye
    scene.render.resolution_x = 1400
    scene.render.resolution_y = 1500
    scene.render.filepath = SHEET
    bpy.ops.render.render(write_still=True)


bpy.ops.wm.read_factory_settings(use_empty=True)
os.makedirs(OUT, exist_ok=True)
made = []
for name, build in (("fish_silver", silver), ("fish_ember", ember), ("fish_lantern", lantern),
                    ("fish_slate", slate), ("fish_ribbon", ribbon)):
    fish = build()
    thing = fish.make(name)
    thing.data.calc_loop_triangles()
    print("FISH", name, "triangles", len(thing.data.loop_triangles))
    export(thing, name)
    made.append(thing)
if SHEET:
    sheet(made)
