"""The drowned cistern's stonework (#1180), made from nothing so it can be committed:

    blender -b -P tools/gullet/build_cistern.py

Writes assets/placeholder/gullet/cistern.glb. The names match what GulletArena looks for: Dais,
WayOut and Column. The collision is GulletArena's own plain shapes: nothing here stands more than
a few centimetres proud of them. Vertex colour: red is each stone's own shade, green is how
sheltered it is, blue is how near the edge of its stone.
"""
import math
import os
import random
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from stones import Stones, sector  # noqa: E402

OUT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "placeholder", "gullet"))
DAIS = 9.0
rng = random.Random(1180)


# How far down the outer courses lie, just under the water.
SHELF = -0.24


def rings(s, at, radii, each, deep=1.6, dry=99.0):
    for k, (r0, r1) in enumerate(zip(radii, radii[1:])):
        count = each[k]
        start = rng.uniform(0, math.tau)
        cuts = sorted(start + math.tau * (i + rng.uniform(-0.17, 0.17)) / count for i in range(count))
        cuts.append(cuts[0] + math.tau)
        for a0, a1 in zip(cuts, cuts[1:]):
            low = -0.03 * (r1 > radii[-1] - 0.1)
            s.block(sector(r0, r1, a0, a1, at=at), rng.uniform(-0.03, 0.02) + low + (SHELF if r1 > dry else 0), -deep, bevel=0.06 if r1 < radii[-1] else 0.16)


def path(s, to, wide, start, stop, sunk=0.0):
    """Worn paving from the dais outwards."""
    way = Vector((to[0], to[1], 0)).normalized()
    side = Vector((-way.y, way.x, 0))
    d = start
    while d < stop - 0.2:
        long = min(rng.uniform(0.9, 1.5), stop - d)
        split = rng.uniform(-0.28, 0.28) * wide
        for a, b in ((-wide / 2, split), (split, wide / 2)):
            g = 0.03
            corners = []
            for u, v in ((d + g, a + g), (d + long - g, a + g), (d + long - g, b - g), (d + g, b - g)):
                corners.append(u * way + v * side)
            fine = []
            for p, q in zip(corners, corners[1:] + corners[:1]):
                n = max(1, round((q - p).length / 0.5))
                fine += [tuple((p + (q - p) * i / n).xy) for i in range(n)]
            s.block(fine, rng.uniform(-0.035, 0.012) + sunk, -1.6)
        d += long


def dais():
    s = Stones()
    rings(s, (0, 0), [0.0, 1.35, 3.0, 4.4, 5.6, 7.3, DAIS], [5, 9, 13, 17, 20, 23], dry=5.7)
    # Blender's -Y is Godot's +Z: you come in from -Y here, and the mouth is at +Y.
    for side in (-1, 1):
        for at in ((13 * side, 4), (10 * side, -10)):
            rings(s, at, [0.0, 1.5, 3.0], [5, 11])
            path(s, at, 3.0, DAIS - 0.05, math.hypot(*at) - 2.9, SHELF)
    path(s, (0, -1), 4.0, DAIS - 0.05, 33)
    # Broken rock round every edge, half in the water.
    for middle, r, count in (((0, 0), DAIS, 62), ((13, 4), 3, 17), ((-13, 4), 3, 17), ((10, -10), 3, 17), ((-10, -10), 3, 17)):
        for i in range(count):
            a = math.tau * (i + rng.uniform(-0.35, 0.35)) / count
            size = rng.uniform(0.5, 1.15) * (1.0 if r > 5 else 0.75)
            d = r + size * 0.42
            p = (middle[0] + math.cos(a) * d, middle[1] + math.sin(a) * d)
            # Nothing stands where a path goes.
            if any(abs(p[0] * w[1] - p[1] * w[0]) / math.hypot(*w) < 1.6 + size * 0.5 and p[0] * w[0] + p[1] * w[1] > 0
                   and math.hypot(*p) < math.hypot(*w) for w in ((13, 4), (-13, 4), (10, -10), (-10, -10), (0, -33))):
                continue
            # Under the paving where a path leaves.
            high = 0.06 - size * 0.4 - (0.2 if rng.random() < 0.4 else 0)
            s.boulder((p[0], p[1], high), size)
    # And the lip of the dry middle.
    for i in range(34):
        a = math.tau * (i + rng.uniform(-0.4, 0.4)) / 34
        size = rng.uniform(0.28, 0.55)
        s.boulder((math.cos(a) * (5.75 + size * 0.2), math.sin(a) * (5.75 + size * 0.2), -0.13 - size * 0.4), size)
    for side in (-1, 1):
        for i in range(12):
            s.boulder((side * (2.2 + rng.uniform(0, 0.5)), -10 - i * 1.9, -0.85), rng.uniform(0.6, 1.1))
    return s.finish("Dais", STONE)


def way_out():
    s = Stones()
    path(s, (0, 1), 4.0, 9.0, 33)
    for side in (-1, 1):
        for i in range(12):
            s.boulder((side * (2.2 + rng.uniform(0, 0.4)), 10 + i * 1.9, -0.9), rng.uniform(0.6, 1.0))
    return s.finish("WayOut", STONE)


def column():
    """One of the drowned hall's piers: fluted drums on a stepped foot, going up out of sight."""
    s = Stones()

    def octagon(r, flute):
        out = []
        for i in range(32):
            a = math.tau * i / 32
            edge = math.cos(math.pi / 8) / math.cos((a + math.pi / 8) % (math.pi / 4) - math.pi / 8)
            groove = flute if i % 4 in (1, 3) else 0.0
            out.append((math.cos(a) * r * edge * (1 - groove), math.sin(a) * r * edge * (1 - groove)))
        return out
    z = -5.0
    for r, tall in ((3.0, 4.2), (2.75, 1.3), (2.45, 0.9)):
        s.block(octagon(r, 0), z + tall, z, bevel=0.12, tilt=0)
        z += tall
    while z < 30:
        tall = rng.uniform(1.9, 3.1)
        s.block(octagon(2.0 + rng.uniform(-0.03, 0.03), 0.045), z + tall, z, bevel=0.1, rough=0.03, tilt=0.002)
        z += tall
    return s.finish("Column", STONE)


bpy.ops.wm.read_factory_settings(use_empty=True)
STONE = bpy.data.materials.new("Stone")
STONE.use_nodes = True
STONE.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.1, 0.12, 0.14, 1)
dais()
way_out()
column()
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "cistern.glb"), export_format="GLB", export_vertex_color="ACTIVE",
                          export_all_vertex_colors=True)
