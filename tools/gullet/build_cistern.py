"""The drowned cistern's stonework (#1180), made from nothing so it can be committed:

    blender -b -P tools/gullet/build_cistern.py

Writes assets/placeholder/gullet/cistern.glb. The names match what GulletArena and the
well above it (swallow.gd) look for. The collision is GulletArena's own plain shapes: nothing here stands more than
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


# A wall is laid flat, as (across, up) with its face towards +Z, and stood up afterwards.
def stand(o, back=0.0):
    for v in o.data.vertices:
        x, up, out = v.co
        v.co = (-x, out - back, up)
    o.data.update()
    return o


def course(s, x0, x1, low, high):
    """One row of a wall, each stone a little proud of or behind its neighbours."""
    x = x0
    while x < x1 - 0.05:
        long = rng.uniform(1.0, 2.1)
        if x1 - x - long < 0.7:
            long = x1 - x
        g = 0.025
        n = max(1, round(long / 0.6))
        line = [(x + g + (long - 2 * g) * i / n, low + g) for i in range(n + 1)]
        line += [(x + long - g - (long - 2 * g) * i / n, high - g) for i in range(n + 1)]
        s.block(line, rng.uniform(0.05, 0.17), -0.25, bevel=0.07)
        x += long


def courses(top):
    low = -0.7
    while low < top:
        high = low + rng.uniform(0.75, 1.15)
        yield low, high
        low = high


def wall():
    """The foot of one side of the cistern: GulletArena stands it against each of its plain walls."""
    s = Stones()
    for low, high in courses(13):
        course(s, -4.55, 4.55, low, high)
    return stand(s.finish("Wall", STONE))


SPRINGS = 3.2
ARCH = 2.3


def doorway():
    """The way in from the well: a small waking mouth's sleeping twin."""
    s = Stones()
    outer = ARCH + 1.05
    for side in (-1, 1):
        z = -0.7
        while z < SPRINGS - 0.1:
            tall = min(rng.uniform(0.7, 1.0), SPRINGS - z)
            wide = outer + rng.uniform(-0.12, 0.12)
            a, b = sorted((side * ARCH, side * wide))
            s.block([(a, z + 0.02), ((a + b) / 2, z + 0.02), (b, z + 0.02), (b, z + tall - 0.02), ((a + b) / 2, z + tall - 0.02), (a, z + tall - 0.02)],
                    0.42 + rng.uniform(-0.05, 0.05), -1.5, bevel=0.09)
            z += tall
    count = 11
    for i in range(count):
        key = i == count // 2
        s.block(sector(ARCH - 0.12 * key, outer + 0.35 * key + rng.uniform(0, 0.12), math.pi * i / count, math.pi * (i + 1) / count, gap=0.02, at=(0, SPRINGS)),
                0.42 + 0.2 * key + rng.uniform(-0.04, 0.04), -1.5, bevel=0.09)
    for low, high in courses(13):
        for side in (-1, 1):
            near = outer - 0.15
            if high > SPRINGS:
                near = math.sqrt(max(0.0, (outer - 0.1) ** 2 - (max(low, SPRINGS) - SPRINGS) ** 2))
            if near < 0.3:
                if side == 1:
                    course(s, -9, 9, low, high)
                continue
            course(s, *sorted((side * near, side * 9)), low, high)
    return stand(s.finish("Doorway", STONE), 31.75)


def well():
    """Six metres of the well's lining, set one on another: GulletArena's walls are behind it."""
    s = Stones()
    z = 0.0
    for k in range(6):
        ledge = k == 5
        count = 13 if k % 2 else 12
        start = rng.uniform(0, 1)
        for i in range(count):
            a0, a1 = (math.tau * (i + start + j) / count for j in (0, 1))
            r0 = 2.53 if ledge else rng.uniform(2.66, 2.77)
            s.block(sector(r0, 3.3, a0, a1, gap=0.018), z + (0.97 if not ledge else 0.98), z + 0.02 if not ledge else z + 0.4, bevel=0.06, rough=0.01, tilt=0)
            if ledge:
                s.block(sector(rng.uniform(2.68, 2.75), 3.3, a0, a1, gap=0.018), z + 0.42, z, bevel=0.03, rough=0.01, tilt=0)
        z += 1.0
    return s.finish("Well", STONE)


# The way out at the foot of the well: half its width, how high it is, and where it ends.
OUT_HALF = 2.43
OUT_HIGH = 4.6
OUT_TO = 5.1


def well_foot():
    """Its last five metres, open towards the cistern (+Y here), and the short passage out."""
    s = Stones()
    edge = math.asin(OUT_HALF / 2.7)
    for k in range(6):
        z = -1.0 + k
        # From one side of the opening round to the other, a whole number of stones, and a narrow
        # one at each end of every other course.
        count = 9
        cuts = [i / count for i in range(count + 1)]
        if k % 2:
            cuts = [0.0] + [(i + 0.5) / count for i in range(count)] + [1.0]
        for c0, c1 in zip(cuts, cuts[1:]):
            a0, a1 = (math.pi / 2 + edge + (math.tau - 2 * edge) * c for c in (c0, c1))
            r0 = 2.7 if c0 == 0.0 or c1 == 1.0 else rng.uniform(2.66, 2.77)
            s.block(sector(r0, 3.3, a0, a1, gap=0.018), z + 0.97, z + 0.02, bevel=0.06, rough=0.01, tilt=0)
        # The sides of the passage, from where the round wall stops.
        near = math.cos(edge) * 2.7
        ends = [near, 2.35, 3.75, OUT_TO] if k % 2 else [near, 3.05, 4.3, OUT_TO]
        for side in (-1, 1):
            for n, (y0, y1) in enumerate(zip(ends, ends[1:])):
                x0, x1 = OUT_HALF + (rng.uniform(-0.04, 0.03) if n else 0.0), 3.1
                back = y0 + 0.018 + (0.3 if n == 0 else 0.0)
                shape = [(x0, y0 + 0.018), (x1, back), (x1, y1 - 0.018), (x0, y1 - 0.018)]
                if side < 0:
                    shape = [(-x, y) for x, y in reversed(shape)]
                s.block(shape, min(z + 0.97, OUT_HIGH + 0.1), z + 0.02, bevel=0.06, rough=0.01, tilt=0)
    # Over it, five wedges that lean on each other, and the roof of the passage behind them.
    for i in range(5):
        a0, a1 = (math.pi / 2 - edge - 0.06 + (edge + 0.06) * 2 * (i + j) / 5 for j in (0, 1))
        s.block(sector(2.6 if i == 2 else 2.68, 3.3, a0, a1, gap=0.016), 5.0, OUT_HIGH - (0.1 if i == 2 else 0.0), bevel=0.06, rough=0.01, tilt=0, under=True)
    for n, (y0, y1) in enumerate(zip((1.9, 3.2, 4.15), (3.2, 4.15, OUT_TO))):
        for x0, x1 in ((-2.6, -0.7), (-0.7, 1.1), (1.1, 2.6)) if n % 2 else ((-2.6, -1.1), (-1.1, 0.7), (0.7, 2.6)):
            s.block([(x0 + 0.018, y0 + 0.018), (x1 - 0.018, y0 + 0.018), (x1 - 0.018, y1 - 0.018), (x0 + 0.018, y1 - 0.018)],
                    5.2, OUT_HIGH + 0.03 + rng.uniform(0, 0.05), bevel=0.06, rough=0.01, tilt=0, under=True)
    return s.finish("WellFoot", STONE)


def gate_posts():
    """Either side of the causeway where the bars come up: you walk in between them."""
    s = Stones()
    for side in (-1, 1):
        z = -1.6
        for half, tall in ((0.62, 1.9), (0.44, 1.35), (0.42, 0.95), (0.58, 0.32), (0.36, 0.28)):
            x, y = side * 2.42, -11.5
            s.block([(x + half * a, y + half * b) for a, b in ((-1, -1), (0, -1), (1, -1), (1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0))],
                    z + tall, z, bevel=0.08, rough=0.03, tilt=0.008)
            z += tall
    return s.finish("GatePosts", STONE)


def bars():
    """Old iron, which stands in the water under the causeway until something wakes."""
    import bmesh
    bm = bmesh.new()

    def rod(a, b, r, tip=None):
        a, b = Vector(a), Vector(b)
        made = bmesh.ops.create_cone(bm, cap_ends=True, segments=8, radius1=r, radius2=r if tip is None else tip, depth=(b - a).length)["verts"]
        turn = (b - a).to_track_quat("Z", "Y").to_matrix()
        for v in made:
            v.co = (a + b) / 2 + turn @ v.co
    for i in range(9):
        x = -1.8 + i * 0.45
        tall = 2.25 + 0.3 * math.cos(x * 0.85)
        rod((x, -11.5, -0.4), (x, -11.5, tall), 0.055)
        rod((x, -11.5, tall - 0.02), (x, -11.5, tall + 0.1), 0.05, 0.1)
        rod((x, -11.5, tall + 0.1), (x, -11.5, tall + 0.45), 0.1, 0.008)
    for z in (0.45, 2.05):
        for y in (-11.44, -11.56):
            rod((-1.98, y, z), (1.98, y, z), 0.05)
    mesh = bpy.data.meshes.new("Bars")
    layer = bm.loops.layers.color.new("Col")
    for f in bm.faces:
        f.smooth = True
        for loop in f.loops:
            loop[layer] = (0.5, 1, 0.6, 1)
    bm.to_mesh(mesh)
    mesh.uv_layers.new(name="UVMap")
    mesh.materials.append(STONE)
    o = bpy.data.objects.new("Bars", mesh)
    bpy.context.scene.collection.objects.link(o)
    return o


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
for make in (dais, column, wall, doorway, well, well_foot, gate_posts, bars):
    make()
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "cistern.glb"), export_format="GLB", export_vertex_color="ACTIVE",
                          export_all_vertex_colors=True)
