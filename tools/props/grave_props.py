"""Builds what hangs and swims in the Grave of the Lanterns: the dead lanterns
(four close ones and a light one for the crowd), a link of the great chains,
two kinds of glowing jellyfish, a manta, a shoal fish and the spined giant.
Painted in vertex colours. Change a number and run it again:

    "C:/Program Files/Blender Foundation/Blender 4.4/blender.exe" -b \
        --python tools/props/grave_props.py -- assets/placeholder/grave [name ...]

Then let Godot import the .glb files it writes.

The animals carry what their shaders move them by in the texture coordinates:
u is how far along (crown to tip, nose to tail, spine to wing tip) and v tells
the parts of a jellyfish apart (0 bell, 0.5 frilled arms, 1 tentacles).
"""
import math
import os
import random
import sys

import bpy
from mathutils import Matrix, Vector, noise

ARGS = sys.argv[sys.argv.index("--") + 1:]
OUT = ARGS[0]
ONLY = ARGS[1:]

# Shadow, body, light: every paint is a dark, a middle and a light.
BRASS = [(0.10, 0.085, 0.09), (0.30, 0.22, 0.14), (0.58, 0.44, 0.25)]
VERDIGRIS = [(0.06, 0.18, 0.20), (0.17, 0.40, 0.39), (0.46, 0.70, 0.62)]
IRON = [(0.05, 0.065, 0.10), (0.15, 0.17, 0.22), (0.36, 0.40, 0.46)]
RUST = [(0.17, 0.07, 0.06), (0.42, 0.18, 0.10), (0.70, 0.38, 0.20)]
SHELL = [(0.30, 0.29, 0.33), (0.60, 0.57, 0.55), (0.90, 0.86, 0.77)]
WEED = [(0.04, 0.12, 0.11), (0.10, 0.27, 0.19), (0.34, 0.50, 0.26)]
GLASS = [(0.03, 0.08, 0.11), (0.10, 0.20, 0.24), (0.34, 0.50, 0.52)]


def mix(a, b, t):
    t = min(max(t, 0.0), 1.0)
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def step(low, high, x):
    t = min(max((x - low) / (high - low), 0.0), 1.0)
    return t * t * (3 - 2 * t)


def shade(paint, t):
    """The paint at [t], dark to light, in soft bands like laid brush strokes."""
    banded = (math.floor(t * 5) + step(0.25, 0.75, t * 5 % 1)) / 5
    t = t * 0.45 + banded * 0.55
    return mix(paint[0], paint[1], t * 2) if t < 0.5 else mix(paint[1], paint[2], t * 2 - 1)


def strokes(p, scale=9.0, seed=0.0):
    """Noise pulled out sideways, 0 to 1: the drag of a loaded brush."""
    q = Vector((p[0] * scale + seed, p[1] * scale, p[2] * scale * 0.32))
    return min(max(0.5 + 0.8 * noise.noise(q) + 0.35 * noise.noise(q * 2.7), 0.0), 1.0)


class Paint:
    """Gathers painted faces for one mesh."""

    def __init__(self):
        self.verts, self.faces, self.colours, self.uvs = [], [], [], []

    def add(self, verts, faces, colours, uvs=None):
        at = len(self.verts)
        self.verts += [Vector(v) for v in verts]
        self.faces += [tuple(at + i for i in f) for f in faces]
        self.colours += colours
        self.uvs += uvs or [(0.0, 0.0)] * len(verts)

    def grid(self, point, colour, rows, cols, wrap=False, uv=None):
        """A sheet of [rows] by [cols]; [point] and [colour] take 0 to 1 each way."""
        verts, colours, uvs = [], [], []
        for i in range(rows + 1):
            for j in range(cols + (0 if wrap else 1)):
                a, b = i / rows, j / cols
                p = Vector(point(a, b))
                verts.append(p)
                colours.append(colour(p, a, b))
                uvs.append(uv(a, b) if uv else (0.0, 0.0))
        width = cols if wrap else cols + 1
        faces = []
        for i in range(rows):
            for j in range(cols):
                k = (j + 1) % width if wrap else j + 1
                faces.append((i * width + j, i * width + k, (i + 1) * width + k, (i + 1) * width + j))
        self.add(verts, faces, colours, uvs)

    def move(self, since, matrix):
        for i in range(since, len(self.verts)):
            self.verts[i] = matrix @ self.verts[i]

    def build(self, name, roughness=0.8, doubled=False):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata([tuple(v) for v in self.verts], [], self.faces)
        layer = mesh.color_attributes.new("Paint", "FLOAT_COLOR", "POINT")
        for i, c in enumerate(self.colours):
            layer.data[i].color = (*c[:3], 1.0)
        mesh.color_attributes.render_color_index = 0
        uv = mesh.uv_layers.new(name="UVMap")
        for loop in mesh.loops:
            u, v = self.uvs[loop.vertex_index]
            # glTF turns v over on the way out: write it turned already.
            uv.data[loop.index].uv = (u, 1.0 - v)
        mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
        thing = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(thing)
        bpy.context.view_layer.objects.active = thing
        thing.select_set(True)
        if not doubled:
            bpy.ops.object.mode_set(mode="EDIT")
            bpy.ops.mesh.select_all(action="SELECT")
            bpy.ops.mesh.normals_make_consistent(inside=False)
            bpy.ops.object.mode_set(mode="OBJECT")
        material = bpy.data.materials.new(name)
        material.use_nodes = True
        shader = material.node_tree.nodes["Principled BSDF"]
        shader.inputs["Roughness"].default_value = roughness
        colour = material.node_tree.nodes.new("ShaderNodeVertexColor")
        colour.layer_name = "Paint"
        material.node_tree.links.new(colour.outputs["Color"], shader.inputs["Base Color"])
        mesh.materials.append(material)
        return thing


def aged(paint, seed, crust=0.5):
    """Old metal: worn light on top, dark beneath, verdigris and rust in patches."""
    def colour(p, _a=0.0, _b=0.0):
        t = 0.28 + 0.5 * strokes(p, 11, seed) + 0.5 * p.z
        c = shade(paint, t)
        patch = noise.noise(p * 7 + Vector((seed * 3, 0, 0)))
        c = mix(c, shade(VERDIGRIS, t + 0.08), step(0.02, 0.22, patch) * crust * 1.5)
        rot = noise.noise(p * 9 + Vector((0, seed * 5, 4)))
        return mix(c, shade(RUST, t), step(0.18, 0.36, rot) * 0.8)
    return colour


def lathe(paint, profile, colour, segments, facets=0):
    """Turns [profile] (radius, height) round z. [facets] flattens it to that many sides."""
    def point(a, b):
        f = a * (len(profile) - 1)
        i = min(int(f), len(profile) - 2)
        r = profile[i][0] + (profile[i + 1][0] - profile[i][0]) * (f - i)
        z = profile[i][1] + (profile[i + 1][1] - profile[i][1]) * (f - i)
        angle = b * math.tau
        if facets:
            part = math.tau / facets
            r *= math.cos(part / 2) / math.cos((angle % part) - part / 2)
        return (r * math.cos(angle), r * math.sin(angle), z)
    paint.grid(point, colour, (len(profile) - 1) * (2 if segments > 10 else 1), segments, wrap=True)


def tube(paint, path, radius, colour, sides=7, uv=None):
    """A pipe along [path], a list of points. [radius] is a number or takes 0 to 1."""
    path = [Vector(p) for p in path]
    size = radius if callable(radius) else (lambda _t: radius)
    frames, side = [], None
    for i, p in enumerate(path):
        along = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        if side is None:
            side = along.orthogonal().normalized()
        side = (side - along * side.dot(along)).normalized()
        frames.append((p, side, along.cross(side)))

    def point(a, b):
        p, s, t = frames[round(a * (len(path) - 1))]
        angle = b * math.tau
        return p + (s * math.cos(angle) + t * math.sin(angle)) * size(a)
    paint.grid(point, colour, len(path) - 1, sides, wrap=True, uv=uv)


def ring(paint, centre, radius, thick, colour, upright=False, segments=20, facets=0):
    path = []
    for i in range(segments + 1):
        a = i / segments * math.tau
        r = radius
        if facets:
            part = math.tau / facets
            r *= math.cos(part / 2) / math.cos((a % part) - part / 2)
        off = Vector((r * math.cos(a), 0, r * math.sin(a))) if upright else \
            Vector((r * math.cos(a), r * math.sin(a), 0))
        path.append(Vector(centre) + off)
    tube(paint, path, thick, colour, 6)


def barnacle(paint, at, out, size, rng):
    out = Vector(out).normalized()
    turn = out.to_track_quat("Z", "Y").to_matrix().to_4x4()
    since = len(paint.verts)
    tone = rng.random() * 0.25
    lathe(paint, [(size, -size * 0.3), (size * 0.85, size * 0.4), (size * 0.5, size),
                  (size * 0.32, size * 0.95), (size * 0.2, size * 0.5)],
          lambda p, a, b: shade(SHELL, 0.2 + tone + 0.55 * a * (0.7 + 0.3 * math.cos(b * 44)))
          if a < 0.7 else SHELL[0], 8)
    paint.move(since, Matrix.Translation(Vector(at)) @ turn)


def weed(paint, at, length, rng):
    """A torn ribbon of weed trailing from [at]."""
    sway, lean, width = rng.uniform(0, 6), rng.uniform(0, math.tau), rng.uniform(0.008, 0.018)
    across = Vector((math.cos(lean), math.sin(lean), 0))
    away = Vector((-across.y, across.x, 0))

    def point(a, b):
        w = width * (1 - a * a) * (1 + 0.35 * math.sin(a * 17 + sway)) + 0.001
        return Vector(at) + across * (b - 0.5) * 2 * w + away * (
            0.05 * a + 0.022 * math.sin(a * 5 + sway)) + Vector((0, 0, -length * a))
    paint.grid(point, lambda p, a, b: shade(WEED, 0.25 + 0.5 * a + 0.3 * abs(b - 0.5)), 9, 2)


def lantern(name, seed, style):
    """A drowned lantern, about 45 cm tall, hanging by its handle."""
    rng = random.Random(seed)
    metal, glass = Paint(), Paint()
    old = aged(IRON if style == "tall" else BRASS, seed, 0.62)
    facets = {"hexagon": 6, "tall": 4}.get(style, 0)
    round_it = 24
    wide = {"onion": 0.125, "hexagon": 0.115, "tall": 0.095, "broken": 0.12}[style]
    high = {"onion": 0.20, "hexagon": 0.22, "tall": 0.28, "broken": 0.2}[style]
    top = high / 2
    # The foot, stepped like something turned on a lathe, and the reservoir.
    lathe(metal, [(0.0, -top - 0.075), (wide * 0.98, -top - 0.075), (wide * 1.06, -top - 0.062),
                  (wide * 0.92, -top - 0.045), (wide * 0.7, -top - 0.03), (wide * 0.98, -top - 0.012),
                  (wide * 1.0, -top + 0.004), (wide * 0.6, -top + 0.008)], old, round_it, facets)
    # The cap: a flared brim, a swept roof and a chimney with vents.
    since = len(metal.verts)
    lathe(metal, [(wide * 0.6, top - 0.004), (wide * 1.18, top - 0.004), (wide * 1.24, top + 0.008),
                  (wide * 0.98, top + 0.028), (wide * 0.66, top + 0.062), (wide * 0.42, top + 0.078),
                  (wide * 0.42, top + 0.112), (wide * 0.56, top + 0.118), (wide * 0.46, top + 0.136),
                  (wide * 0.12, top + 0.15), (0.0, top + 0.15)], old, round_it, facets)
    for i in range(6):
        a = i / 6 * math.tau
        at = Vector((math.cos(a), math.sin(a), 0)) * wide * 0.41 + Vector((0, 0, top + 0.095))
        tube(metal, [at - Vector((0, 0, 0.01)), at + Vector((0, 0, 0.01))], 0.006,
             lambda p, a, b: IRON[0], 5)
    # The handle, up from two ears, with a ring at the top.
    arch = [(wide * 1.12 * math.cos(t) * (1 + 0.10 * math.sin(t)), 0,
             top + 0.02 + 0.2 * math.sin(t)) for t in [math.pi * i / 18 for i in range(19)]]
    tube(metal, arch, 0.0065, old)
    ring(metal, (0, 0, top + 0.243), 0.026, 0.0055, old, upright=True, segments=14)
    if style == "broken":
        # The roof has slumped and the handle's gone with it.
        metal.move(since, Matrix.Translation((0.024, 0, -0.012)) @ Matrix.Rotation(0.27, 4, "Y"))
    # The cage that held the panes.
    bars = facets or (5 if style == "broken" else 6)
    swell = 1.16 if style in ("onion", "broken") else 1.0
    missing = {1, 2} if style == "broken" else set()
    for i in range(bars):
        a = i / bars * math.tau
        path = []
        for k in range(9):
            t = k / 8
            r = wide * (0.94 + (swell - 0.92) * math.sin(math.pi * t))
            path.append((r * math.cos(a), r * math.sin(a), -top + high * t))
        if i in missing:
            path = [(x * (1 + 0.3 * k / 4), y * (1 + 0.25 * k / 4), z) for k, (x, y, z)
                    in enumerate(path[:4])]
        tube(metal, path, 0.0065, old)
    if style != "tall":
        ring(metal, (0, 0, 0.012), wide * (0.95 + swell - 0.92) * (1.0 if not facets else 1.02),
             0.006, old, facets=facets, segments=24)
    else:
        # A storm lantern's two air pipes.
        for s in (-1, 1):
            tube(metal, [(s * wide * 0.7, 0, -top - 0.05), (s * wide * 1.35, 0, -top + 0.01),
                         (s * wide * 1.42, 0, 0), (s * wide * 1.35, 0, top - 0.01),
                         (s * wide * 0.6, 0, top + 0.05)], 0.011, old, 8)
    # The glass: whole, or a jagged bowl of it.
    profile = [(wide * (0.82 + (swell - 0.98) * math.sin(math.pi * k / 10)), -top + high * k / 10)
               for k in range(11)]
    if style == "broken":
        def shards(a, b):
            edge = 0.42 + 0.2 * abs(math.sin(b * 23)) * math.sin(b * 9)
            z = min(a, 1.0) * edge
            r = wide * (0.82 + 0.18 * math.sin(math.pi * z))
            return (r * math.cos(b * math.tau), r * math.sin(b * math.tau), -top + high * z)
        glass.grid(shards, lambda p, a, b: shade(GLASS, 0.25 + a * 0.7), 6, 30, wrap=True)
    else:
        lathe(glass, profile, lambda p, a, b: shade(
            GLASS, 0.18 + 0.5 * strokes(p, 13, seed) + 0.25 * a), round_it, facets)
    # The sea's had them a long time.
    for _ in range(3):
        a = rng.uniform(0, math.tau)
        low = rng.random() < 0.65
        for _n in range(rng.randint(3, 6)):
            b = a + rng.uniform(-0.5, 0.5)
            z = -top - rng.uniform(0.01, 0.06) if low else top + rng.uniform(0.02, 0.05)
            r = wide * (0.94 if low else 0.86)
            barnacle(metal, (r * math.cos(b), r * math.sin(b), z),
                     (math.cos(b), math.sin(b), 0.2 if low else 0.9), rng.uniform(0.007, 0.015), rng)
    for _ in range(4):
        a = rng.uniform(0, math.tau)
        weed(metal, (wide * 0.9 * math.cos(a), wide * 0.9 * math.sin(a), -top - 0.05),
             rng.uniform(0.12, 0.34), rng)
    metal.build("Shell", 0.75)
    glass.build("Glass", 0.25)


def crowd_lantern(_name):
    """The same lantern for the thousands: about two hundred triangles."""
    metal, glass = Paint(), Paint()
    old = aged(BRASS, 3, 0.7)
    lathe(metal, [(0.0, -0.17), (0.12, -0.17), (0.11, -0.10)], old, 7)
    lathe(metal, [(0.15, 0.10), (0.075, 0.17), (0.055, 0.21), (0.0, 0.25)], old, 7)
    tube(metal, [(0.13, 0, 0.12), (0.10, 0, 0.27), (0, 0, 0.33), (-0.10, 0, 0.27),
                 (-0.13, 0, 0.12)], 0.008, old, 3)
    for i in range(4):
        a = i / 4 * math.tau + 0.4
        at = Vector((math.cos(a), math.sin(a), 0))
        tube(metal, [at * 0.108 + Vector((0, 0, -0.1)), at * 0.13, at * 0.115 + Vector((0, 0, 0.1))],
             0.008, old, 3)
    lathe(glass, [(0.092, -0.1), (0.115, 0.0), (0.092, 0.1)],
          lambda p, a, b: shade(GLASS, 0.3 + 0.4 * a), 7)
    metal.build("Shell", 0.8)
    glass.build("Glass", 0.3)


def chain_link(_name):
    """One link of the great chain, a metre long, lying along z."""
    paint = Paint()
    rng = random.Random(8)
    old = aged(IRON, 4, 0.45)
    path = []
    for i in range(41):
        a = i / 40 * math.tau
        path.append((0.24 * math.cos(a) * (1 + 0.12 * math.cos(a) ** 2), 0,
                     0.27 * (1 if math.sin(a) >= 0 else -1) * min(1, abs(math.sin(a)) * 3)
                     + 0.2 * math.sin(a)))
    tube(paint, path, lambda t: 0.088 + 0.008 * math.sin(t * 40), old, 12)
    # The stud across the middle that a ship's cable has.
    tube(paint, [(-0.26, 0, 0), (-0.1, 0, 0), (0.1, 0, 0), (0.26, 0, 0)],
         lambda t: 0.06 + 0.03 * abs(t - 0.5) * 2, old, 10)
    for _ in range(6):
        centre = rng.randrange(40)
        for _n in range(rng.randint(3, 7)):
            p = Vector(path[(centre + rng.randint(-2, 2)) % 40])
            out = Vector((p.x * rng.uniform(0.2, 1.2), rng.choice([-1, 1]) * rng.uniform(0.2, 1), 0))
            out.normalize()
            barnacle(paint, p + out * 0.085, out, rng.uniform(0.02, 0.045), rng)
    for _ in range(4):
        p = path[rng.randrange(40)]
        weed(paint, (p[0], 0.05, p[2] - 0.05), rng.uniform(0.3, 0.8), rng)
    paint.build("Link", 0.8)


def jellyfish(_name, seed, colours, tall, arms, tentacles, reach):
    """A jellyfish a metre across, crown up. u runs crown to tip, v names the part."""
    rng = random.Random(seed)
    dark, body, light = colours
    lobes = 16
    bell = Paint()

    def dome(a, b, inner=False):
        t = a * math.pi * 0.56
        lip = step(0.8, 1.0, a) * 0.035 * math.cos(b * math.tau * lobes)
        r = 0.5 * math.sin(t) ** (0.8 if tall < 0.6 else 0.62) + lip
        z = tall * math.cos(t) - (0.03 * abs(math.cos(b * math.pi * lobes)) if a > 0.93 else 0)
        if inner:
            r, z = r * 0.86, z * 0.72 - 0.015
        return (r * math.cos(b * math.tau), r * math.sin(b * math.tau), z)

    def skin(p, a, b):
        rib = 0.5 + 0.5 * math.cos(b * math.tau * lobes)
        c = mix(light, body, step(0.0, 0.55, a))
        c = mix(c, dark, step(0.45, 0.9, a) * 0.6 * (1 - rib * 0.6))
        return mix(c, light, step(0.9, 1.0, a) * 0.85 + 0.18 * strokes(p, 5, seed))
    bell.grid(dome, skin, 20, 64, wrap=True, uv=lambda a, b: (a, 0.0))
    # The underside, and the four-leaved glow inside it.
    bell.grid(lambda a, b: dome(a, b, True),
              lambda p, a, b: mix(light, dark, step(0.05, 0.6, a * (1.25 - 0.5 * abs(
                  math.sin(b * math.tau * 2))))), 12, 32, wrap=True, uv=lambda a, b: (a, 0.12))
    bell.build("Bell", 0.3, doubled=True)

    trail = Paint()
    for i in range(arms):
        spin = i / arms * math.tau
        out = Vector((math.cos(spin), math.sin(spin), 0))
        across = Vector((-out.y, out.x, 0))
        length = reach * rng.uniform(0.42, 0.62)
        beat = rng.uniform(0, 6)

        def frill(a, b, out=out, across=across, length=length, beat=beat):
            w = 0.13 * (1 - a) ** 0.7 * (1 + 0.3 * math.sin(a * 21 + beat)) + 0.006
            ruffle = 0.055 * math.sin(a * 34 + beat) * abs(b - 0.5) * 2 * (1 - a * 0.5)
            return out * (0.09 + 0.05 * math.sin(a * 6 + beat) + ruffle) + across * (
                (b - 0.5) * 2 * w) + Vector((0, 0, tall * 0.25 - length * a))
        trail.grid(frill, lambda p, a, b: mix(mix(light, body, a), dark, 0.55 * a * a), 34, 4,
                   uv=lambda a, b: (a, 0.5))
    for i in range(tentacles):
        spin = (i + rng.uniform(-0.25, 0.25)) / tentacles * math.tau
        length = reach * rng.uniform(0.6, 1.0)
        beat = rng.uniform(0, 6)
        path = []
        for k in range(25):
            t = k / 24
            r = 0.48 - 0.12 * t + 0.03 * math.sin(t * 7 + beat)
            turn = spin + 0.12 * math.sin(t * 4 + beat)
            path.append((r * math.cos(turn), r * math.sin(turn), -0.02 - length * t))
        tube(trail, path, lambda t: 0.0085 * (1 - t) + 0.0016, lambda p, a, b: mix(light, body, a),
             4, uv=lambda a, b: (a, 1.0))
    trail.build("Trail", 0.3, doubled=True)


def fish_body(paint, length, wide, high, colour, rows=22, cols=14):
    """A swimmer nose to +y, tail to -y; [wide] and [high] take 0 (nose) to 1."""
    def point(a, b):
        angle = b * math.tau
        return (wide(a) * math.cos(angle), length * (0.5 - a), high(a) * math.sin(angle))
    paint.grid(point, colour, rows, cols, wrap=True, uv=lambda a, b: (a, 0.0))


def manta(_name):
    """A manta three metres from tip to tip, nose to +y."""
    paint = Paint()
    dark, body, light = (0.03, 0.07, 0.15), (0.08, 0.18, 0.30), (0.58, 0.74, 0.76)

    def wing(top):
        def point(a, b):
            s = b * 2 - 1
            far = abs(s)
            front = 0.52 - 0.72 * far ** 1.7 + 0.05 * math.cos(far * 9)
            back = -0.55 + 0.28 * math.sin(far * math.pi) + 0.32 * far ** 2.2
            y = front + (min(back, front - 0.01) - front) * a
            thick = 0.2 * math.sin(math.pi * min(a * 1.04, 1)) ** 0.7 * (1 - far) ** 1.35 + 0.004
            return (1.5 * s, y, thick * (1 if top else -0.65))
        return point

    def back(p, a, b):
        far = abs(b * 2 - 1)
        c = mix(body, dark, strokes(p, 2.2) * 0.75 + far * 0.3)
        blaze = step(0.10, 0.02, abs(a - 0.24 - far * 0.55)) * step(0.55, 0.25, far)
        return mix(c, light, blaze * 0.8)

    def belly(p, a, b):
        far = abs(b * 2 - 1)
        spots = step(0.32, 0.42, noise.noise(p * 6))
        return mix(mix(light, body, step(0.45, 1, far)), dark, spots * 0.7)
    along = lambda a, b: (abs(b * 2 - 1), a)
    paint.grid(wing(True), back, 14, 44, uv=along)
    paint.grid(wing(False), belly, 14, 44, uv=along)
    # The two horns by its mouth, and the whip of a tail.
    for s in (-1, 1):
        tube(paint, [(s * 0.2, 0.44, 0), (s * 0.22, 0.62, 0.0), (s * 0.17, 0.76, -0.03)],
             lambda t: 0.055 * (1 - t * 0.75), lambda p, a, b: mix(body, dark, a), 7)
    tube(paint, [(0, -0.45 - k * 0.12, 0.02 * math.sin(k)) for k in range(14)],
         lambda t: 0.028 * (1 - t) + 0.003, lambda p, a, b: mix(body, dark, a), 5)
    paint.build("Body", 0.6, doubled=True)


def shoal_fish(_name):
    """One small silver fish, 30 cm, cheap enough for hundreds."""
    paint = Paint()
    dark, body, light = (0.05, 0.13, 0.22), (0.22, 0.44, 0.52), (0.86, 0.96, 0.90)
    fish_body(paint, 0.3, lambda a: 0.018 * math.sin(math.pi * min(a + 0.05, 1)) ** 0.8 + 0.001,
              lambda a: 0.042 * math.sin(math.pi * min(a + 0.04, 1)) ** 0.7 + 0.002,
              lambda p, a, b: mix(mix(light, body, step(-0.02, 0.012, p.z)), dark,
                                  step(0.008, 0.035, p.z)), 9, 8)
    paint.add([(0, -0.135, 0), (0, -0.205, 0.05), (0, -0.175, 0), (0, -0.205, -0.05)],
              [(0, 1, 2), (0, 2, 3)], [body, dark, body, dark],
              [(0.9, 0), (1, 0), (0.97, 0), (1, 0)])
    paint.build("Body", 0.25, doubled=True)


def giant(_name):
    """The spined thing that showed in the lightning, forty metres long, nose to +y."""
    paint = Paint()
    dark, body, light = (0.012, 0.03, 0.055), (0.035, 0.08, 0.12), (0.12, 0.25, 0.30)

    def wide(a):
        return 0.15 + 3.6 * step(0, 0.2, a) * (1 - step(0.25, 1.0, a)) ** 1.1

    def high(a):
        return 0.12 + 3.0 * step(0, 0.16, a) * (1 - step(0.22, 1.0, a)) ** 1.15

    def hide(p, a, b):
        t = 0.35 * strokes(p, 0.35, 2) + 0.35 * step(-2, 3, p.z)
        return shade([dark, body, light], t)
    fish_body(paint, 40, wide, high, hide, 60, 28)
    # The spines down its back, tallest at the shoulder, leaning towards the tail.
    for k in range(17):
        a = 0.13 + k * 0.045
        tall = 3.1 * math.sin(math.pi * (0.12 + 0.86 * k / 17)) ** 1.2 + 0.4
        foot = Vector((0, 40 * (0.5 - a), high(a) * 0.86))
        tube(paint, [foot, foot + Vector((0, -tall * 0.2, tall * 0.5)),
                     foot + Vector((0, -tall * 0.62, tall))],
             lambda t, tall=tall: 0.24 * tall ** 0.5 * (1 - t) + 0.02,
             lambda p, t, b: mix(body, light, t * 0.7), 6, uv=lambda t, b, a=a: (a, 0.0))
    # Four long flippers.
    for s in (-1, 1):
        for at, size in ((0.24, 7.5), (0.55, 4.0)):
            root = Vector((s * wide(at) * 0.8, 40 * (0.5 - at), -high(at) * 0.35))

            def fin(a, b, s=s, size=size, root=root):
                chord = size * 0.3 * (1 - a) ** 0.6 * (0.6 + 0.4 * a) + 0.03
                return root + Vector((s * size * a, -size * 0.55 * a ** 1.5 + (0.5 - b) * chord * 2,
                                      -size * 0.22 * a))
            paint.grid(fin, lambda p, a, b: mix(body, dark, a), 10, 4,
                       uv=lambda a, b, at=at: (at, a))
    paint.build("Body", 0.9, doubled=True)


JOBS = {
    "dead_lantern_onion": lambda n: lantern(n, 1, "onion"),
    "dead_lantern_hexagon": lambda n: lantern(n, 2, "hexagon"),
    "dead_lantern_tall": lambda n: lantern(n, 5, "tall"),
    "dead_lantern_broken": lambda n: lantern(n, 7, "broken"),
    "dead_lantern_crowd": crowd_lantern,
    "chain_link": chain_link,
    "jelly_moon": lambda n: jellyfish(n, 3, [(0.05, 0.16, 0.36), (0.16, 0.52, 0.66),
                                             (0.78, 1.0, 0.94)], 0.34, 4, 26, 1.7),
    "jelly_veil": lambda n: jellyfish(n, 9, [(0.20, 0.07, 0.36), (0.62, 0.28, 0.64),
                                             (1.0, 0.80, 0.86)], 0.62, 5, 18, 3.6),
    "manta": manta,
    "shoal_fish": shoal_fish,
    "giant": giant,
}

os.makedirs(OUT, exist_ok=True)
for job, make in JOBS.items():
    if ONLY and job not in ONLY:
        continue
    bpy.ops.wm.read_factory_settings(use_empty=True)
    make(job)
    tris = sum(len(p.vertices) - 2 for m in bpy.data.meshes for p in m.polygons)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, job + ".glb"), export_format="GLB",
                              export_yup=True, export_vertex_color="ACTIVE",
                              export_all_vertex_colors=False)
    print("BUILT", job, tris, "triangles")
