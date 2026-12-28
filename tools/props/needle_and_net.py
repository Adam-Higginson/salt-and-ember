"""The Needle & Net, the inn on the quay, modelled from its two paintings (#1154).

    blender -b --factory-startup -P tools/props/needle_and_net.py -- assets/placeholder/inn [part ...]

Written in the inn's own space, the one its scene uses: X towards the bakery, Y up from the
quay's paving, Z back into the cliff, in metres. `g` turns that into Blender's. Whatever stands on
something is given that thing's height, so nothing floats. The parts are outside, down, up, sign,
door, table, stool, supper, flowers, lamp, bridge and glass; name some to build only those.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bmesh  # noqa: E402
import bpy  # noqa: E402
import kit  # noqa: E402
from mathutils import Matrix, Vector, noise  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:]
OUT, ONLY = ARGS[0], ARGS[1:]
W, DEEP, WALL = 4.15, 6.5, .3
EAVE, RIDGE, REAR, LOFT = 3.3, 6.0, 5.3, 3.0
MID = 3.25
DOOR = (1.85, 3.05, 1.65)
WINDOW = (-3.4, -2.6, 1.1, 1.95)
BAY = [(-2, .05), (-1.5, -.8), (.5, -.8), (1, .05)]
R = kit.rng(1154)

CREAM = ["f1e3c8", "ead9bb", "f5e9d2", "e4d2b6"]
BARE = ["c9b79f", "b9a9a0", "d3bf9c", "b0a09d", "c6b098"]
TILES = ["bf5534", "ad4a2e", "cc6a40", "9c4233", "b84f3b", "d47b4d"]
OAK = ["85603a", "91683f", "785433", "9c7346"]
DARK_OAK = ["6a4c30", "745436", "5e4229"]
TEAL = ["1c4859", "205163", "184052"]
FLAGS = ["786f80", "6a6377", "82787e", "605c70", "877a78", "72687d"]
QUOIN = ["ded0b8", "cfc0ab", "e8dcc4", "c3b3a4"]
IRON, BRASS = "2c2a30", "c98f35"


def g(x, y, z):
    return Vector((x, -z, y))


def ry(z):
    return EAVE + (RIDGE - EAVE) * z / MID if z <= MID else RIDGE - (RIDGE - REAR) * (z - MID) / MID


def step(a, b, v):
    t = min(1, max(0, (v - a) / (b - a)))
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return Vector(a).lerp(Vector(b), t)


H = kit.hexed
M = {}


def mats():
    M.clear()
    for name, colour, rough, metal in [
            ("Stone", "b9a690", .95, 0), ("Plaster", "f1e3c8", .97, 0), ("Flag", "8a7f8c", .6, 0),
            ("Wood", "7a4526", .8, 0), ("WoodPale", "b98a54", .8, 0), ("Iron", IRON, .6, .2),
            ("Brass", BRASS, .4, .5), ("Glaze", "e9e0cf", .4, 0), ("Cloth", "a33a31", .95, 0),
            ("Rope", "c9a86a", .95, 0), ("Ember", "ff6a1e", .9, 0), ("Leaf", "4d7a35", .9, 0),
            ("Glass", "3f6f5a", .3, 0)]:
        M[name] = kit.coat(name, H(colour), rough, metal)


def outward(ob):
    """Turns a closed shape right side out. Where a thin block's bevels overlap, Blender can
    guess wrong, and then you look through its top at the inside of its foot."""
    b = bmesh.new()
    b.from_mesh(ob.data)
    if all(e.is_manifold for e in b.edges) and b.calc_volume(signed=True) < 0:
        bmesh.ops.reverse_faces(b, faces=b.faces)
        b.to_mesh(ob.data)
        TURNED.append(ob.name)
    b.free()


TURNED = []


def tint(ob, colours, mottle=.14, scale=9, seed=None):
    outward(ob)
    c = H(colours if isinstance(colours, str) else R.choice(colours))
    return kit.paint(ob, mottle, scale, lambda p, n: tuple(c), R.uniform(0, 99) if seed is None else seed)


def box(x0, x1, y0, y1, z0, z1, mat, colours, bevel=.012, rough=.004, cuts=1, turn=0.0):
    at = g((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
    ob = kit.block(mat, (abs(x1 - x0), abs(z1 - z0), abs(y1 - y0)), M[mat], at, bevel, rough, cuts,
            R.uniform(0, 50), turn)
    return tint(ob, colours)


def spar(a, b, wide, tall, mat, colours, bevel=.01, rough=.004, cuts=2, up=(0, 1, 0)):
    """A squared timber from [a] to [b]; [tall] is across [up]."""
    a, b = g(*a), g(*b)
    run = b - a
    ob = kit.block(mat, (wide, tall, run.length), M[mat], (0, 0, 0), bevel, rough, cuts, R.uniform(0, 50))
    z = run.normalized()
    u = g(*up)
    if abs(z.dot(u.normalized())) > .98:
        u = Vector((0, 1, 0))
    x = u.cross(z).normalized()
    y = z.cross(x)
    ob.data.transform(Matrix((x, y, z)).transposed().to_4x4())
    ob.matrix_world = Matrix.Translation((a + b) / 2)
    return tint(ob, colours)


def turned(profile, at, mat, colours, sides=24, wobble=.0, mottle=.1):
    ob = kit.lathe(mat, profile, M[mat], sides, wobble, R.uniform(0, 9))
    ob.matrix_world = Matrix.Translation(g(*at))
    return tint(ob, colours, mottle)


def cord(points, r, mat, colours, sides=8, smooth=6, flat=1.0):
    path = [g(*p) for p in points]
    if len(path) > 2 and smooth:
        path = kit.curve(path, smooth)
    return tint(kit.sweep(mat, path, r, M[mat], sides, flat), colours)


def boulder(x, y, z, sx, sy, sz, colours, soft=.3, cuts=3, rough=.035, turn=0.0, mat="Stone"):
    """A dressed field stone, its corners worn round."""
    b = bmesh.new()
    bmesh.ops.create_cube(b, size=2)
    bmesh.ops.subdivide_edges(b, edges=b.edges, cuts=cuts, use_grid_fill=True)
    far = Vector((R.uniform(0, 60), R.uniform(0, 60), R.uniform(0, 60)))
    for v in b.verts:
        # A cube with its corners pulled in, not a ball.
        q = v.co
        p = Vector([c * math.sqrt(max(0, 1 - soft * (q[(i + 1) % 3] ** 2 + q[(i + 2) % 3] ** 2) / 2
                + soft * soft * (q[(i + 1) % 3] * q[(i + 2) % 3]) ** 2 / 3)) for i, c in enumerate(q)])
        p = Vector((p.x * sx, p.y * sz, p.z * sy)) * .5
        p += noise.noise_vector(p * 5 + far) * rough * 1.2
        v.co = p
    me = bpy.data.meshes.new(mat)
    b.to_mesh(me)
    b.free()
    me.materials.append(M[mat])
    ob = bpy.data.objects.new(mat, me)
    bpy.context.scene.collection.objects.link(ob)
    ob.matrix_world = Matrix.Translation(g(x, y, z)) @ Matrix.Rotation(turn, 4, "Z")
    kit.tidy(ob)
    return tint(ob, colours, .2, 7)


def skin(name, put, u0, u1, foot, top, keep, fine, mat, lumps, seed, wash=.55, colours=None):
    """A wall's face: [put] takes (along, up, out) to the room. Field stones show through the
    limewash where it has worn, and their shapes swell under it where it hasn't."""
    n = max(1, round((u1 - u0) / fine))
    tall = max(top(u0 + (u1 - u0) * i / 20) - foot for i in range(21))
    m = max(1, round(tall / fine))
    verts, faces, paint = [], [], []
    lime = [H(c) for c in (colours or CREAM)]
    bare = [H(c) for c in BARE]
    for j in range(m + 1):
        for i in range(n + 1):
            u = u0 + (u1 - u0) * i / n
            v = foot + (top(u) - foot) * j / m
            q = Vector((u * 2.7 + seed, v * 4.1, seed * 3.3))
            q += noise.noise_vector(q * .8) * .35
            near, spots = noise.voronoi(q)
            joint = step(.02, .3, near[1] - near[0])
            own = noise.cell(spots[0] * 7.7)
            worn = step(.05, .5, noise.noise(Vector((u * .9 + seed, v * 1.1, 4))) + wash - .55
                    + .35 * noise.noise(Vector((u * 5, v * 5, seed))))
            out = lumps * (joint * (.55 + .45 * own) * (.42 + .58 * worn)
                    + .3 * noise.noise(Vector((u * 1.3, v * 1.3, seed))))
            edge = min(u - u0, u1 - u, 0.12) / .12
            out *= max(0, edge)
            verts.append(g(*put(u, v, out)))
            white = mix(lime[int(own * 97) % len(lime)], lime[0], .5)
            white = white * (.86 + .14 * joint)
            rock = Vector(bare[int(own * 61) % len(bare)]) * (.62 + .42 * joint)
            paint.append(mix(white, rock, worn * .8))
    for j in range(m):
        for i in range(n):
            u = u0 + (u1 - u0) * (i + .5) / n
            v = foot + (top(u) - foot) * (j + .5) / m
            if keep(u, v):
                a = j * (n + 1) + i
                faces.append((a, a + 1, a + n + 2, a + n + 1))
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.materials.append(M[mat])
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    b = bmesh.new()
    b.from_mesh(me)
    for f in b.faces:
        f.smooth = True
    # Which way is out of the wall?
    side = g(*put(u0, foot, 1)) - g(*put(u0, foot, 0))
    if b.faces and sum(1 if f.normal.dot(side) > 0 else -1 for f in list(b.faces)[::50]) < 0:
        bmesh.ops.reverse_faces(b, faces=b.faces)
    b.to_mesh(me)
    b.free()
    kit.paint(ob, .1, 6, None, seed)
    layer = me.color_attributes["Col"]
    base = Vector(M[mat]["paint"])
    for v in me.vertices:
        c = layer.data[v.index].color
        k = [c[i] / base[i] for i in range(3)]
        layer.data[v.index].color = (*[paint[v.index][i] * k[i] for i in range(3)], 1)
    return ob


def in_door(u, v, grow=0.0):
    x0, x1, spring = DOOR
    x0, x1 = x0 - grow, x1 + grow
    if not x0 < u < x1:
        return False
    half = (x1 - x0) / 2
    return v < spring or ((u - (x0 + x1) / 2) / half) ** 2 + ((v - spring) / half) ** 2 < 1


def in_box(u, v, b, grow=0.0):
    return b[0] - grow < u < b[1] + grow and b[2] - grow < v < b[3] + grow


def bay_hole(u, v, grow=0.0):
    return -2.0 - grow < u < 1.0 + grow and v < 2.6 + grow


# ------------------------------------------------------------------ the outside

def sag(x, z):
    """An old roof: its ridge dips between the gables, and it lifts a little at the ends."""
    return .04 + .26 * abs(x / 4.45) ** 2 * step(-1.2, 2.6, z) + .07 * (noise.noise(Vector((x * .55, z * .7, 3))) + .5)


def tile(put, x, s, wide, long, seed):
    """One clay pantile, humped across and thick at its foot. [put] takes (across, up the slope,
    out) to the room."""
    n, m = 6, 3
    verts, faces, L = [], [], kit.rng(seed)
    twist, slip, thick = L.uniform(-.07, .07), L.uniform(-.035, .035), L.uniform(.036, .055)
    hump = L.uniform(.04, .056)
    for under in (0, 1):
        for j in range(m + 1):
            for i in range(n + 1):
                a, t = i / n * 2 - 1, j / m
                out = hump * (1 - abs(a) ** 2.3) + .062 * (1 - t) - under * thick + .012
                chip = .014 * noise.noise(Vector((a * 3 + seed, t * 2, 1)))
                verts.append(g(*put(x + a * wide / 2 + twist * (t - .5) * long, s + slip + t * long + (chip if j == 0 else 0), out)))
    k = (n + 1) * (m + 1)
    for j in range(m):
        for i in range(n):
            a = j * (n + 1) + i
            faces.append((a, a + 1, a + n + 2, a + n + 1))
            # Its underside shows from the quay.
            faces.append((a + k, a + n + 1 + k, a + n + 2 + k, a + 1 + k))
        for i in (0, n):
            a = j * (n + 1) + i
            faces.append((a, a + n + 1, a + n + 1 + k, a + k))
    for i in range(n):
        faces.append((i, i + 1, i + 1 + k, i + k))
        a = m * (n + 1) + i
        faces.append((a, a + 1, a + 1 + k, a + k))
    ob = kit.thing("Tile", verts, faces, M["Stone"])
    for p in ob.data.polygons:
        p.use_smooth = p.index < n * m * 2 + 4
    c = Vector(H(R.choice(TILES))) * R.uniform(.85, 1.14)
    pale = Vector(H("e7a173"))

    def shade(p, nrm):
        return tuple(c.lerp(pale, max(0, noise.noise(p * 2.1) - .1) * .9))
    return kit.paint(ob, .2, 11, shade, seed)


def tiled(put, x0, x1, up, seed, wide=.52, course=.42, skip=None):
    obs, row, s = [], 0, 0.0
    while s < up - .06:
        x = x0 + (wide * .5 if row % 2 else 0) - wide * .5
        while x < x1:
            w = wide * R.uniform(.94, 1.06)
            if x0 - .05 < x + w / 2 < x1 + .05 and not (skip and skip(x + w / 2, s)):
                obs.append(tile(put, x + w / 2, s, w * 1.07, min(course * 1.42, up - s + .05), seed + len(obs)))
            x += w
        s += course
        row += 1
    return obs


def main_roof():
    obs = []
    front = math.hypot(MID + .4, ry(MID) - ry(-.4))
    back = math.hypot(MID + .1, RIDGE - ry(DEEP + .1))
    T = .208

    def ahead(x, s, out):
        t = s / front
        z = -.45 + (MID + .45) * t
        y = ry(z) + T
        n = Vector((0, (MID + .4), -(ry(MID) - ry(-.4)))) / front
        lift = out + sag(x, z)
        return x, y + n.y * lift, z + n.z * lift

    def behind(x, s, out):
        z = DEEP + .15 - (DEEP + .15 - MID) * s / back
        return x, ry(z) + T + out + sag(x, z), z
    dormer = lambda x, s: -1.22 < x < .22 and 1.05 < s < 3.1  # noqa: E731
    ahead_of = tiled(ahead, -4.45, 4.45, front, 100, skip=dormer)
    for ob in ahead_of:
        # Those that run up to the dormer stop inside the thickness of its walls.
        middle = sum(v.co.x for v in ob.data.vertices) / len(ob.data.vertices)
        for v in ob.data.vertices:
            p = v.co
            if not (-1.27 < p.x < .27 and .2 < -p.y < 2.3 and p.z < 5.0):
                continue
            if -1.27 < middle < .27:
                front = -p.y < 1.3
                p.y = -.2 if front else -2.3
                p.z = min(p.z, ry(.2) + .24) if front else max(p.z, ry(2.3) + .2)
            else:
                p.x = -1.3 if middle < -.5 else .3
    obs += ahead_of
    obs += tiled(behind, -4.45, 4.45, back, 900)
    x = -4.5
    while x < 4.45:
        long = R.uniform(.36, .42)
        ridge = []
        for k in range(4):
            u = x + long * 1.12 * k / 3
            ridge.append(g(u, ry(MID) + T + sag(u, MID) - .02 + .03 * (1 - k / 3), MID))
        cap = kit.sweep("Ridge", ridge, [.17, .165, .155, .15], M["Stone"], 12)
        obs.append(tint(cap, TILES, .2, 10))
        x += long
    # The dark battens under the tiles, and boards under the eave.
    # Open under the dormer, or its room would be boarded up.
    for x0, x1, z0, z1 in ((-4.43, -1.25, -.42, MID), (.25, 4.43, -.42, MID), (-1.25, .25, -.42, .2), (-1.25, .25, 2.2, MID)):
        obs.append(spar(((x0 + x1) / 2, ry(z0) + .19, z0), ((x0 + x1) / 2, ry(z1) + .19, z1), x1 - x0, .03, "Wood", "3a2018"))
    obs.append(spar((0, RIDGE + .19, MID), (0, ry(DEEP) + .13, DEEP + .05), 8.86, .03, "Wood", "3a2018"))
    obs.append(box(-4.45, 4.45, ry(-.44) - .02, ry(-.44) + .2, -.475, -.445, "Wood", OAK, .008, .004, 6))
    for i in range(23):
        x = -4.4 + i * .4
        obs.append(spar((x, ry(-.44) + .01, -.44), (x, ry(.08) + .01, .08), .39, .03, "Wood", DARK_OAK))
    for i in range(15):
        x = -4.08 + i * 8.16 / 14
        obs.append(spar((x, ry(-.38) - .075, -.38), (x, ry(.06) - .075, .06), .1, .13, "Wood", OAK, .014))
    for x in (-4.47, 4.47):
        obs.append(spar((x, ry(-.47) + .06, -.47), (x, RIDGE + .1, MID + .03), .055, .27, "Wood", OAK))
        obs.append(spar((x, RIDGE + .1, MID - .03), (x, ry(DEEP + .1) + .06, DEEP + .1), .055, .27, "Wood", OAK))
        obs.append(box(x - .04, x + .04, RIDGE - .35, RIDGE + .22, MID - .07, MID + .07, "Wood", OAK))
    return obs


def quoins(x, side, z, top):
    """Alternate long and short corner stones, bedded into both faces."""
    obs, y, i = [], -.05, 0
    while y < top - .1:
        tall = min(R.uniform(.24, .33), top - y)
        a, b = (.44, .27) if i % 2 else (.27, .44)
        obs.append(boulder(x - side * (a / 2 - .035), y + tall / 2, z + b / 2 - .045, a, tall * 1.02, b,
                QUOIN + BARE[:2], .16, 3, .02))
        y += tall
        i += 1
    return obs


def casement(x0, x1, y0, y1, z, across, down, mat="Wood", colours=OAK, deep=.2, bar=.026):
    """A window's frame and bars, its outside face at [z]."""
    obs = [box(x0 - .01, x0 + .055, y0, y1, z, z + deep, mat, colours),
            box(x1 - .055, x1 + .01, y0, y1, z, z + deep, mat, colours),
            box(x0, x1, y1 - .055, y1 + .01, z, z + deep, mat, colours),
            box(x0, x1, y0 - .01, y0 + .055, z, z + deep, mat, colours)]
    for i in range(1, across):
        x = x0 + .055 + (x1 - x0 - .11) * i / across
        obs.append(box(x - bar / 2, x + bar / 2, y0 + .05, y1 - .05, z + .05, z + .085, mat, colours, .005, 0))
    for i in range(1, down):
        y = y0 + .055 + (y1 - y0 - .11) * i / down
        obs.append(box(x0 + .05, x1 - .05, y - bar / 2, y + bar / 2, z + .053, z + .082, mat, colours, .005, 0))
    return obs


def outside():
    obs = []
    holes = lambda u, v: not (in_door(u, v, .1) or bay_hole(u, v, -.03) or in_box(u, v, WINDOW, .02))  # noqa: E731
    obs.append(skin("Front", lambda u, v, o: (u, v, -.012 - o), -W, W, -.1, lambda u: EAVE + .12, holes, .032,
            "Plaster", .05, 11))
    for side, seed in ((1, 23), (-1, 37)):
        obs.append(skin("Gable", lambda u, v, o, s=side: (s * (W + .012 + o), v, u), 0, DEEP, -.1,
                lambda u: ry(u) + .06, lambda u, v: True, .045, "Plaster", .05, seed, .38))
        obs += quoins(side * W, side, 0, 3.0)
    # The door's arch: jambs and wedge stones as deep as the wall.
    x0, x1, spring = DOOR
    mid, half = (x0 + x1) / 2, (x1 - x0) / 2
    for side, edge in ((-1, x0), (1, x1)):
        y, i = 0.0, 0
        while y < spring - .05:
            tall = min(R.uniform(.24, .34), spring - y)
            if spring - y - tall < .1:
                tall = spring - y
            a = .34 if i % 2 else .24
            obs.append(boulder(edge + side * (a / 2 - .015), y + tall / 2, .15, a, tall * 1.02, .47, QUOIN, .14, 3, .018))
            y += tall
            i += 1
    for i in range(9):
        a = math.pi * (i + .5) / 9
        r = half + .125
        ob = boulder(0, 0, 0, .3 if i != 4 else .34, .245, .47, QUOIN, .14, 3, .018)
        ob.matrix_world = Matrix.Translation(g(mid + math.cos(a) * r, spring + math.sin(a) * r, .15)) \
                @ Matrix.Rotation(-a, 4, "Y")
        obs.append(ob)
    obs.append(boulder(mid, -.02, .1, 1.3, .07, .55, ["a89a92", "b5a79a"], .1, 3, .01))
    # The little window by the bench.
    a, b, c, d = WINDOW
    obs += casement(a, b, c, d, -.035, 2, 3, deep=.36)
    obs.append(spar((a - .16, d + .07, -.06), (b + .16, d + .075, -.06), .2, .15, "Wood", OAK, .02, .008))
    obs.append(spar((a - .12, c - .05, -.08), (b + .12, c - .05, -.08), .24, .09, "Wood", OAK, .02, .006))
    # Behind the sign.
    obs += bay_outside()
    obs += dormer()
    obs += chimney()
    obs += main_roof()
    obs += bracket()
    obs += seat_outside()
    return obs


def bay_line(grow):
    return [(-2 - grow, .03), (-1.5 - grow * .6, -.8 - grow), (.5 + grow * .6, -.8 - grow), (1 + grow, .03)]


def rail(pts, y0, y1, thick, colours=TEAL, mat="Wood", bevel=.012):
    """A moulding round the bay's three sides, its outside face along [pts]."""
    obs = []
    for (ax, az), (bx, bz) in zip(pts, pts[1:]):
        run = Vector((bx - ax, bz - az)).normalized()
        inn = Vector((-run.y, run.x)) * thick / 2
        e = run * thick * .28
        y = (y0 + y1) / 2
        obs.append(spar((ax + inn.x - e.x, y, az + inn.y - e.y), (bx + inn.x + e.x, y, bz + inn.y + e.y),
                thick, y1 - y0, mat, colours, bevel))
    return obs


def bay_outside():
    obs = []
    # Boards below, one by one, with a plinth and a deep sill on brackets.
    line = bay_line(.0)
    for (ax, az), (bx, bz) in zip(line, line[1:]):
        L = math.hypot(bx - ax, bz - az)
        n = round(L / .165)
        for i in range(n):
            t0, t1 = (i + .02) / n, (i + .98) / n
            p = (ax + (bx - ax) * (t0 + t1) / 2, az + (bz - az) * (t0 + t1) / 2)
            ob = kit.block("Wood", (L / n * .965, .05, .8), M["Wood"], g(p[0], .42, p[1]), .008, .002, 1,
                    R.uniform(0, 50), math.atan2(-(bz - az), bx - ax))
            obs.append(tint(ob, TEAL, .2))
    obs += rail(bay_line(.035), 0, .11, .09)
    obs += rail(bay_line(.1), .8, .9, .22)
    obs += rail(bay_line(.045), .72, .8, .1)
    for (x, z) in ((-1.42, -.86), (-.5, -.86), (.42, -.86)):
        obs.append(spar((x, .79, z + .02), (x, .5, z + .05), .09, .1, "Wood", TEAL, .02))
        obs.append(box(x - .045, x + .045, .68, .8, z - .06, z + .04, "Wood", TEAL, .02))
    # Posts, bars and head.
    for x, z in line:
        zz = z if z < 0 else .04
        obs.append(box(x - .06, x + .06, .88, 2.36, zz - .05, zz + .07, "Wood", TEAL, .014))
    for x in (-.833, -.167):
        obs.append(box(x - .035, x + .035, .88, 2.36, -.81, -.72, "Wood", TEAL, .01))

    def bars(ax, az, bx, bz, n):
        found = []
        for i in range(1, n):
            t = i / n
            x, z = ax + (bx - ax) * t, az + (bz - az) * t
            found.append(box(x - .013, x + .013, .88, 2.36, z - .015, z + .015, "Wood", TEAL, .004, 0))
        for y, w in ((1.42, .026), (1.92, .05)):
            found.append(spar((ax, y, az), (bx, y, bz), .03, w, "Wood", TEAL, .004, 0))
        return found
    obs += bars(-2, .02, -1.5, -.77, 3)
    obs += bars(-1.5, -.77, -.833, -.77, 2)
    obs += bars(-.833, -.77, -.167, -.77, 2)
    obs += bars(-.167, -.77, .5, -.77, 2)
    obs += bars(.5, -.77, 1, .02, 3)
    obs += rail(bay_line(.02), 2.34, 2.52, .13)
    obs += rail(bay_line(.09), 2.5, 2.57, .24)
    obs += rail(bay_line(.15), 2.56, 2.63, .32)
    # Its lid slopes back to the wall under the eave.
    top, low = [(-2.05, .02), (-1.45, -.2), (.45, -.2), (1.05, .02)], bay_line(.18)
    v = [g(x, 2.64, z) for x, z in low] + [g(x, 2.93, z + .05) for x, z in top]
    lid = kit.thing("Lid", v, [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (4, 5, 6, 7), (0, 1, 2, 3)], M["Wood"], False)
    b = bmesh.new()
    b.from_mesh(lid.data)
    bmesh.ops.subdivide_edges(b, edges=b.edges, cuts=6, use_grid_fill=True)
    b.to_mesh(lid.data)
    b.free()
    obs.append(tint(lid, "2b6873", .25))
    return obs


def dormer():
    obs, x0, x1, top = [], -1.37, .37, 4.86
    peak, mid = 5.5, -.5
    face = lambda u: top + (peak - top) * (1 - abs(u - mid) / (mid - x0))  # noqa: E731
    hole = (-1.0, 0, 3.9, 4.7)
    obs.append(skin("Dormer", lambda u, v, o: (u, v, .19 - o), x0, x1, 3.35, face,
            lambda u, v: not in_box(u, v, hole, .02), .035, "Plaster", .035, 51))
    for x, s in ((x0, -1), (x1, 1)):
        obs.append(skin("Cheek", lambda u, v, o, x=x, s=s: (x + s * (.012 + o), v, u), .19, 2.2, 3.35,
                lambda u: 4.9, lambda u, v: True, .06, "Plaster", .02, 53))
    obs += casement(*hole, .13, 2, 2, deep=.2, bar=.034)
    obs.append(spar((-1.1, 4.76, .1), (.1, 4.76, .1), .14, .11, "Wood", OAK, .016))
    obs.append(spar((-1.12, 3.86, .09), (.12, 3.86, .09), .2, .08, "Wood", OAK, .016))
    pitch = math.hypot(1.1, .7)
    for s in (-1, 1):
        def put(a, up, out, s=s):
            t = up / pitch
            n = Vector((s * .7, 1.1)) / pitch
            lift = out * .8 + .03
            return mid + s * 1.13 * (1 - t) + n.x * lift, 4.84 + .71 * t + n.y * lift + .1, a
        obs += tiled(put, -.02, 2.45, pitch, 2000 + s, .4, .34)
        obs.append(spar((mid + s * 1.12, 4.86, -.03), (mid, 5.6, -.03), .06, .13, "Wood", OAK))
        obs.append(spar((mid + s * 1.1, 4.87, 1.2), (mid, 5.56, 1.2), 2.4, .03, "Wood", "3a2018"))
    for k in range(7):
        a = -.06 + k * .38
        cap = kit.sweep("Ridge", [g(mid, 5.68 + .02, a), g(mid, 5.68, a + .42)], [.125, .115], M["Stone"], 10)
        obs.append(tint(cap, TILES, .2))
    # It runs back into the main roof and stops there, or it would come through the ceiling.
    for ob in obs:
        ob.data.transform(ob.matrix_world)
        ob.matrix_world = Matrix.Identity(4)
        for v in ob.data.vertices:
            meets = max(.35, (v.co.z - .13 - EAVE) * MID / (RIDGE - EAVE))
            if -v.co.y > meets:
                v.co.y = -meets
    return obs


def chimney():
    """Up through the roof, narrowing, in line with the hearth below."""
    obs, y, row = [], 4.35, 0
    cx, cz = -3.5, 2.02
    while y < 6.95:
        tall = R.uniform(.24, .32)
        k = 1 - .14 * step(4.6, 6.8, y)
        a, b = .52 * k, .62 * k
        # Only what stands out of the roof: lower down it would come into the guest room.
        for x0, x1, z0, z1, n in ((-a, a, -b, -b + .25, 3 - row % 2), (-a, a, b - .25, b, 2 + row % 2),
                (-a, -a + .25, -b + .22, b - .22, 2), (a - .25, a, -b + .22, b - .22, 2)):
            for i in range(n):
                far = z1 if x1 - x0 > .3 else z0 + (z1 - z0) * (i + 1) / n
                if y < ry(cz + far) - .02:
                    continue
                if x1 - x0 > .3:
                    u0, u1 = x0 + (x1 - x0) * i / n, x0 + (x1 - x0) * (i + 1) / n
                    obs.append(boulder(cx + (u0 + u1) / 2, y + tall / 2, cz + (z0 + z1) / 2, u1 - u0, tall * 1.02,
                            z1 - z0, QUOIN + BARE[:3], .16, 2, .02))
                else:
                    u0, u1 = z0 + (z1 - z0) * i / n, z0 + (z1 - z0) * (i + 1) / n
                    obs.append(boulder(cx + (x0 + x1) / 2, y + tall / 2, cz + (u0 + u1) / 2, x1 - x0, tall * 1.02,
                            u1 - u0, QUOIN + BARE[:3], .16, 2, .02))
        y += tall
        row += 1
    obs.append(box(cx - .3, cx + .22, 4.3, y, cz - .44, cz + .44, "Stone", "6d5f58"))
    for x in (-.29, .29):
        for z in (-.38, 0, .38):
            obs.append(boulder(cx + x * .95, y + .07, cz + z, .6, .17, .42, QUOIN, .16, 2, .015))
    obs.append(turned([(0, 0), (.2, 0), (.19, .05), (.155, .1), (.15, .3), (.185, .33), (.185, .4), (.13, .4),
            (.12, .1), (0, .1)], (cx, y + .13, cz), "Stone", TILES[:3], 20, .02))
    print("CHIMNEY POT TOP", y + .53)
    return obs


SIGN_AT = (4.86, 2.86, -.16)


def bracket():
    """The sign's arm, off the corner towards the nets, so it faces the water."""
    x, y, z = SIGN_AT
    obs = [box(4.03, 4.17, 2.0, 3.08, z - .07, z + .07, "Wood", TEAL, .016),
            box(4.0, 4.2, 1.95, 2.03, z - .09, z + .09, "Wood", TEAL, .016),
            box(4.02, 4.18, 2.05, 2.2, z, .02, "Wood", TEAL), box(4.02, 4.18, 2.6, 2.75, z, .02, "Wood", TEAL),
            spar((4.1, y + .1, z), (5.5, y + .16, z), .1, .13, "Wood", TEAL, .016),
            spar((4.1, 2.38, z), (4.62, y + .08, z), .08, .1, "Wood", TEAL, .014)]
    curl = []
    for i in range(13):
        a = -math.pi / 2 + math.tau * 1.05 * i / 12
        r = .1 - .05 * i / 12
        curl.append((5.5 + math.cos(a) * r, y + .25 + math.sin(a) * r, z))
    obs.append(cord([(5.42, y + .15, z)] + curl, .042, "Wood", TEAL, 10, 3))
    for s in (-1, 1):
        obs.append(cord([(x + s * .3375, y + .1, z - .03), (x + s * .3375, y + .035, z), (x + s * .3375, y + .1, z + .03)],
                .009, "Iron", IRON, 6))
    return obs


def sign():
    """Hangs from its two hooks: the middle of them is its own nought."""
    obs, a, b, drop = [], .62, .42, .62
    n = 44
    v, f = [], []
    rings = [(1.0, -.028), (1.0, .028), (.95, .04), (.88, .04), (.86, .03), (0, .03)]
    for side in (1, -1):
        for k, d in rings[1:]:
            v += [g(math.cos(math.tau * i / n) * a * k, math.sin(math.tau * i / n) * b * k - drop, d * side) for i in range(n)]
    m = len(rings) - 1
    for h in range(2):
        for j in range(m - 1):
            for i in range(n):
                p, q = (h * m + j) * n, (h * m + j + 1) * n
                f.append((p + i, p + (i + 1) % n, q + (i + 1) % n, q + i))
    for i in range(n):
        f.append((i, (i + 1) % n, m * n + (i + 1) % n, m * n + i))
    board = kit.thing("Wood", v, f, M["Wood"])
    b_ = bmesh.new()
    b_.from_mesh(board.data)
    bmesh.ops.subdivide_edges(b_, edges=[e for e in b_.edges if e.calc_length() > .12], cuts=5)
    b_.to_mesh(board.data)
    b_.free()
    dark, rim = Vector(H("184852")), Vector(H("23636d"))

    def shade(p, nrm):
        r = math.hypot(p.x / a, (p.z + drop) / b)
        return tuple(rim if r > .87 else dark)
    obs.append(kit.paint(board, .22, 7, shade, 5))
    for s in (1, -1):
        d = s * .042
        # The needle, eye uppermost, with its thread going to the net.
        # Each face is drawn for whoever stands before it.
        top, tip = Vector((.14 * s, .27)), Vector((-.36 * s, -.12))
        run = tip - top
        pts = [(top.x + run.x * t, top.y + run.y * t - drop, d) for t in (0, .12, .3, .6, .85, 1)]
        obs.append(tint(kit.sweep("Brass", [g(*p) for p in pts], [.018, .034, .036, .031, .019, .003], M["Brass"], 10, .45), "e0a53c"))
        eye = [(top.x + run.x * t, top.y + run.y * t - drop, d + s * .014) for t in (.07, .24)]
        obs.append(tint(kit.sweep("Wood", [g(*p) for p in eye], .012, M["Wood"], 8, .5), "143a43"))
        cols, rows = 6, 4

        def knot(i, j, d=d, s=s):
            t, h = i / cols, j / rows
            left, right = Vector((-.02, -.02)), Vector((.42, .1))
            x = left.x + (right.x - left.x) * t + .015 * h
            y = left.y + (right.y - left.y) * t - .09 * math.sin(math.pi * t) - h * (.23 + .05 * math.sin(math.pi * t))
            x = x + (.17 - x) * h * .34
            return x * s, y - drop, d
        for i in range(cols + 1):
            obs.append(cord([knot(i, j) for j in range(rows + 1)], .0062, "Brass", "e0a53c", 5, 3))
        for j in range(rows + 1):
            obs.append(cord([knot(i, j) for i in range(cols + 1)], .0085 if j in (0, rows) else .0062, "Brass", "e0a53c", 5, 3))
        obs.append(cord([(.12 * s, .24 - drop, d), (.03 * s, .1 - drop, d), knot(0, 0)], .0065, "Brass", "e0a53c", 5, 5))
    for s in (-1, 1):
        x = s * .27
        rise = -drop + b * math.sqrt(1 - (x / a) ** 2)
        links = 3
        for i in range(links):
            t0, t1 = (i - .12) / links, (i + 1.12) / links
            y0, y1 = rise * t0 + .012, rise * t1
            w = .02
            loop = [(x + w * math.sin(q) * (1 if i % 2 else 0), (y0 + y1) / 2 + (y0 - y1) / 2 * math.cos(q),
                    w * math.sin(q) * (0 if i % 2 else 1)) for q in [math.tau * k / 12 for k in range(13)]]
            obs.append(cord(loop, .0072, "Iron", IRON, 6, 0))
    return obs


def seat_outside():
    """The bench under the little window, its blanket over the end."""
    obs = []
    for i in range(3):
        z = -.5 + i * .13
        obs.append(box(-3.72, -2.5, .41, .45, z, z + .122, "Wood", OAK, .01))
    for x in (-3.6, -2.62):
        for z in (-.46, -.17):
            obs.append(box(x - .035, x + .035, 0, .42, z - .035, z + .035, "Wood", OAK, .01))
        obs.append(box(x - .03, x + .03, .17, .23, -.44, -.18, "Wood", OAK))
        obs.append(box(x - .03, x + .03, .36, .418, -.49, -.12, "Wood", OAK))
        obs.append(spar((x, .4, -.14), (x, .9, -.09), .07, .05, "Wood", OAK))
    for y in (.62, .8):
        obs.append(spar((-3.72, y, -.135 + (y - .6) * .1), (-2.5, y, -.135 + (y - .6) * .1), .035, .12, "Wood", OAK))
    n, m = 14, 40
    v, f = [], []
    path = [(.7, -.077), (.84, -.07), (.872, -.105), (.84, -.13), (.62, -.142), (.47, -.185), (.451, -.3), (.451, -.49), (.415, -.507), (.1, -.52)]
    way = kit.curve([Vector((0, a, b)) for a, b in path], 5)
    for j, p in enumerate(way):
        for i in range(n + 1):
            u = i / n
            fold = .012 * math.sin(u * 19 + j * .13) * step(0, 6, j)
            hang = j / len(way)
            v.append(g(-3.66 + .46 * u + .03 * math.sin(j * .3), p.y + .004 + (abs(fold) if .2 < hang < .75 else 0),
                    p.z - .012 - (abs(fold) * 1.6 if hang >= .7 else 0)))
    for j in range(len(way) - 1):
        for i in range(n):
            a = j * (n + 1) + i
            f.append((a, a + 1, a + n + 2, a + n + 1))
    cloth = kit.thing("Cloth", v, f, M["Cloth"])
    s = cloth.modifiers.new("thick", "SOLIDIFY")
    s.thickness, s.offset = .012, 1
    kit.apply(cloth)
    kit.tidy(cloth)
    obs.append(tint(cloth, "a5332f", .22, 16))
    for i in range(n + 1):
        # Each tassel is knotted into the hem where the hem really is.
        end = v[(len(way) - 1) * (n + 1) + i]
        x, y, z = end.x, end.z, -end.y
        obs.append(cord([(x, y + .02, z), (x + R.uniform(-.006, .006), y - .055, z - .004)], .0045, "Cloth", "a5332f", 5, 0))
    return obs


# ------------------------------------------------------------------ downstairs

def clipped(poly, p, q):
    """What is left of [poly] on [p]'s side of the line halfway to [q]."""
    mid, way, kept = (p + q) / 2, q - p, []
    for a, b in zip(poly, poly[1:] + poly[:1]):
        da, db = (a - mid).dot(way), (b - mid).dot(way)
        if da <= 0:
            kept.append(a)
        if (da < 0) != (db < 0) and da != db:
            kept.append(a + (b - a) * (da / (da - db)))
    return kept


def flags(region, wide=.66, deep=.52):
    """Old flagstones over [region] (a convex outline): no two alike, their corners walked round."""
    region = [Vector(p) for p in region]
    x0, x1 = min(p.x for p in region) - wide, max(p.x for p in region) + wide
    z0, z1 = min(p.y for p in region) - deep, max(p.y for p in region) + deep
    seeds, row, z = [], 0, z0
    while z < z1:
        x = x0 + R.uniform(.1, .75) * wide
        while x < x1:
            # Now and then one big slab, or two small ones where one broke.
            luck = R.random()
            if luck > .13:
                seeds.append(Vector((x + R.uniform(-.17, .17) * wide, z + R.uniform(-.2, .2) * deep)))
            if luck > .84:
                seeds.append(seeds[-1] + Vector((R.uniform(-.1, .1), R.choice((-1, 1)) * .5)) * deep)
            x += wide * R.uniform(.7, 1.3)
        z, row = z + deep, row + 1
    obs, warm = [], Vector(H("a8917c"))
    for p in seeds:
        cell = region[:]
        for q in seeds:
            if q is not p and (q - p).length < 2.4 * wide and len(cell) > 2:
                cell = clipped(cell, p, q)
        if len(cell) < 3:
            continue
        mid = sum(cell, Vector((0, 0))) / len(cell)
        if min((c - mid).length for c in cell) < .05:
            continue
        # In from the joint, then the corners cut and cut again.
        n = len(cell)
        cell = [c + (mid - c).normalized() * min(.013, (mid - c).length * .3) for c in cell]
        for _ in range(3):
            cell = [a + (b - a) * k for a, b in zip(cell, cell[1:] + cell[:1]) for k in (.08, .92)]
        n, top = len(cell), R.uniform(.004, .011)
        v, f = [], []
        for inset, y in ((0, -.05), (0, top - .011), (.006, top - .003), (.018, top)):
            for c in cell:
                r = c + (mid - c).normalized() * inset
                v.append(g(r.x, y, r.y))
        for k in (.7, .4, .15):
            for c in cell:
                r = mid + (c - mid) * k
                v.append(g(r.x, top + .0025 * noise.noise(Vector((r.x * 5, r.y * 5, 3))), r.y))
        for ring in range(6):
            for a in range(n):
                b = (a + 1) % n
                f.append((ring * n + a, ring * n + b, ring * n + n + b, ring * n + n + a))
        f.append(tuple(6 * n + a for a in range(n)))
        ob = kit.thing("Flag", v, f, M["Flag"])
        outward(ob)
        if ob.data.polygons[-1].normal.z < 0:
            ob.data.flip_normals()
        c = Vector(H(R.choice(FLAGS))) * R.uniform(.9, 1.06)
        obs.append(kit.paint(ob, .26, 4.5, lambda p, n, c=c: tuple(c.lerp(warm,
                max(0, min(1, .35 + noise.noise(p * 1.1))) * .36)), R.uniform(0, 99)))
    return obs


def downstairs():
    obs = [box(-3.88, 3.88, -.06, -.018, -.02, 6.25, "Flag", "4b434d", 0, 0, 0)]
    lid = kit.thing("Flag", [g(x, -.018, z) for x, z in bay_line(-.02)], [(0, 1, 2, 3)], M["Flag"], False)
    obs.append(tint(lid, "4b434d"))
    obs += flags([(-3.86, .3), (3.86, .3), (3.86, 6.22), (-3.86, 6.22)])
    obs += flags([(-1.96, .3), (-1.46, -.78), (.46, -.78), (.96, .3)])
    # The walls inside.
    warm = ["f0ddbf", "e9d3b2", "f3e4ca"]
    holes = lambda u, v: not (in_door(u, v, .1) or bay_hole(u, v, -.02) or in_box(u, v, WINDOW, .02))  # noqa: E731
    low = lambda u: 2.84  # noqa: E731
    obs.append(skin("Room", lambda u, v, o: (u, v, WALL + .008 + o), -3.86, 3.86, 0, low, holes, .05, "Plaster", .025, 61, .3, warm))
    obs.append(skin("Room", lambda u, v, o: (u, v, 6.2 - .008 - o), -3.86, 3.86, 0, lambda u: 3.02, lambda u, v: True, .07, "Plaster", .025, 63, .34, warm))
    for s, seed in ((1, 67), (-1, 71)):
        obs.append(skin("Room", lambda u, v, o, s=s: (s * (3.85 - .008 - o), v, u), .3, 6.2, 0, low, lambda u, v: True, .06, "Plaster", .025, seed, .36, warm))
    obs += ceiling()
    obs += hearth()
    obs += bay_seat()
    obs += bar()
    obs += back_shelf()
    obs += pantry()
    obs += stairs()
    obs += picture()
    a, b, c, d = WINDOW
    obs.append(spar((a - .12, d + .06, .32), (b + .12, d + .06, .32), .1, .13, "Wood", OAK, .016))
    obs.append(spar((a - .1, c - .04, .33), (b + .1, c - .04, .33), .14, .07, "Wood", OAK, .016))
    # Skirting, dark with boots.
    for x0, x1 in ((-3.84, -2.02), (1.02, 1.55)):
        obs.append(box(x0, x1, 0, .16, .3, .335, "Wood", DARK_OAK, .008))
    return obs


BEAMS = (2.3, 4.55)


def ceiling():
    obs, x = [], -3.86
    well = lambda x, z: -3.02 < x < -.08 and z > 5.23  # noqa: E731
    while x < 3.85:
        wide = min(R.uniform(.19, .27), 3.86 - x)
        cut = 5.24 if -3.02 < x + wide / 2 < -.06 else 6.2
        obs.append(box(x + .003, x + wide - .003, 2.78, 2.815, .3, cut, "Wood", DARK_OAK, .006, .002, 2))
        x += wide
    for i in range(15):
        x = -3.7 + i * 7.4 / 14
        cut = 5.24 if -3.05 < x < -.05 else 6.2
        obs.append(spar((x, 2.715, .3), (x, 2.715, cut), .1, .14, "Wood", OAK, .014, .006))
    for z in BEAMS:
        obs.append(spar((-3.86, 2.55, z), (3.86, 2.55, z), .23, .24, "Wood", OAK, .025, .012, 5))
        for x, s in ((-3.74, 1), (3.74, -1)):
            obs.append(boulder(x, 2.34, z, .24, .2, .3, QUOIN, .16, 2, .015))
    # The bowed beam over the window, and its struts.
    n = 14
    for i in range(n):
        a, b = -3.86 + 7.72 * i / n, -3.86 + 7.72 * (i + 1) / n
        up = lambda x: 2.4 + .16 * (1 - (x / 3.86) ** 2)  # noqa: E731
        obs.append(spar((a - .03, up(a), .62), (b + .03, up(b), .62), .2, .24, "Wood", OAK, .02 if i in (0, n - 1) else 0, .004, 1))
    # Round the stairwell.
    obs.append(spar((-3.05, 2.86, 5.21), (-.03, 2.86, 5.21), .09, .27, "Wood", OAK))
    obs.append(spar((-.05, 2.86, 5.2), (-.05, 2.86, 6.2), .09, .27, "Wood", OAK))
    return obs


def hearth():
    obs = []
    z0, z1, face = 1.24, 2.8, -3.13
    # Two stone cheeks, the hood above, black inside.
    for a, b in ((z0, z0 + .33), (z1 - .33, z1)):
        y, i = 0.0, 0
        while y < 1.5:
            tall = min(R.uniform(.22, .3), 1.5 - y)
            if 1.5 - y - tall < .1:
                tall = 1.5 - y
            obs.append(boulder((-3.85 + face) / 2, y + tall / 2, (a + b) / 2, .74, tall * 1.02, .36 + .03 * (i % 2),
                    QUOIN + BARE, .16, 3, .02))
            y += tall
            i += 1
    soot = "241a1c"
    obs.append(box(-3.84, -3.72, 0, 1.55, z0 + .3, z1 - .3, "Stone", soot, 0, .01, 4))
    obs.append(box(-3.84, face - .06, 0, .17, z0 + .3, z1 - .3, "Stone", "3a2c2a", 0, .008, 3))
    # Its hood leans back to the wall as it climbs.
    rows = [(1.68, face + .02), (2.0, face - .06), (2.35, face - .16), (2.82, face - .3)]
    v, f = [], []
    k, m = 22, 12
    for j in range(m + 1):
        y = 1.66 + (2.83 - 1.66) * j / m
        t = (y - 1.66) / 1.17
        out = face + .02 - .32 * t
        for i in range(k + 1):
            u = z0 + .02 + .1 * t + (z1 - z0 - .04 - .2 * t) * i / k
            v.append(g(out + .02 * noise.noise(Vector((u * 5, y * 5, 2))), y, u))
    for j in range(m):
        for i in range(k):
            a = j * (k + 1) + i
            f.append((a, a + 1, a + k + 2, a + k + 1))
    n = len(v)
    for j in range(m + 1):
        for i in (0, k):
            p = v[j * (k + 1) + i]
            v.append(Vector((-3.86, p.y, p.z)))
    for j in range(m):
        f.append((j * (k + 1), (j + 1) * (k + 1), n + 2 * j + 2, n + 2 * j))
        f.append((j * (k + 1) + k, (j + 1) * (k + 1) + k, n + 2 * j + 3, n + 2 * j + 1))
    obs.append(tint(kit.thing("Plaster", v, f, M["Plaster"]), "efdcbd", .2, 5))
    # The mantel: one great timber on two corbels.
    obs.append(spar((-3.03, 1.6, z0 - .12), (-3.03, 1.6, z1 + .12), .34, .2, "Wood", OAK, .03, .012, 5))
    obs.append(box(-3.84, -3.1, 1.5, 1.69, z0 - .02, z1 + .02, "Wood", DARK_OAK, .01))
    for z in (z0 + .16, z1 - .16):
        obs.append(spar((-3.1, 1.24, z), (-2.98, 1.51, z), .16, .15, "Wood", OAK, .025))
    # Hearthstones.
    z = z0 - .04
    while z < z1:
        wide = min(R.uniform(.34, .55), z1 + .04 - z)
        if z1 + .04 - z - wide < .2:
            wide = z1 + .04 - z
        obs.append(boulder(-2.95, .085, z + wide / 2, .46, .18, wide, QUOIN[:3], .1, 3, .012))
        z += wide
    # Fire basket: dogs, bars, logs, embers.
    for z in (1.66, 2.38):
        obs.append(cord([(-3.6, .3, z), (-3.2, .3, z)], .016, "Iron", IRON, 8, 0))
        for x in (-3.58, -3.2):
            obs.append(cord([(x, .17, z), (x, .32 if x < -3.4 else .52, z)], .018, "Iron", IRON, 8, 0))
        obs.append(turned([(0, -.03), (.03, -.012), (.034, .01), (.02, .035), (0, .04)], (-3.2, .54, z), "Iron", IRON, 12))
    for y in (.3, .43):
        obs.append(cord([(-3.2, y, 1.66), (-3.2, y, 2.38)], .012, "Iron", IRON, 8, 0))
    for i in range(1, 7):
        z = 1.66 + .72 * i / 7
        obs.append(cord([(-3.2, .25, z), (-3.2, .47, z)], .009, "Iron", IRON, 6, 0))
    for a, b, r in (((-3.5, .355, 1.68), (-3.46, .36, 2.35), .062), ((-3.33, .35, 1.72), (-3.36, .355, 2.32), .055),
            ((-3.44, .46, 1.75), (-3.36, .455, 2.26), .058), ((-3.3, .44, 1.85), (-3.53, .45, 2.2), .045)):
        log = kit.sweep("Wood", [g(*(a[q] + (b[q] - a[q]) * i / 5 for q in range(3))) for i in range(6)], r, M["Wood"], 9, 1, .18, r * 90)
        obs.append(tint(log, ["4a2c1c", "3a2019"], .35))
    # The coals lie on a bed of ash.
    obs.append(box(-3.66, -3.23, .14, .186, 1.69, 2.35, "Stone", ["2a2220", "3a2c26"], .02, .012, 5))
    for i in range(46):
        r = R.uniform(.018, .042)
        lump = kit.block("Ember", (r * 2, r * 1.7, r * 1.5), M["Ember"], g(R.uniform(-3.62, -3.26), .17 + r * .55, R.uniform(1.72, 2.32)), r * .3, .004, 0, i, R.uniform(0, 3))
        obs.append(tint(lump, ["a83a0a", "701f06", "c9600f", "3a1008"], .4, 20))
    obs += kettle()
    # Mittens drying on the rail under the mantel.
    obs.append(cord([(-2.99, 1.42, 1.38), (-2.99, 1.42, 1.96)], .009, "Iron", IRON, 8, 0))
    for z in (1.38, 1.96):
        obs.append(cord([(-2.99, 1.42, z), (-2.99, 1.52, z)], .009, "Iron", IRON, 8, 0))
    for z, c in ((1.52, "e8dcc4"), (1.72, "b23a30")):
        obs.append(cord([(-2.99, 1.43, z - .005), (-2.995, 1.36, z)], .004, "Rope", "e8dcc4", 5, 0))
        obs.append(mitten(-2.99, 1.36, z, c))
    return obs


def mitten(x, y, z, colour):
    """Hung by its cuff, thumb out."""
    hand = kit.balls("Cloth", [(g(x, y - .03, z), .034), (g(x, y - .06, z), .036), (g(x, y - .1, z), .043),
            (g(x, y - .14, z), .045), (g(x, y - .175, z), .036), (g(x, y - .1, z + .045), .02), (g(x, y - .125, z + .058), .018)],
            M["Cloth"], .008, 3)
    c, pale = Vector(H(colour)), Vector(H("f2e6cf"))

    def shade(p, n):
        band = (p.z - y + .3) * 60
        return tuple(pale if colour != "e8dcc4" and -.075 < p.z - y < -.045 else c * (.92 + .1 * math.sin(band * 3)))
    for v in hand.data.vertices:
        v.co.x = x + (v.co.x - x) * .62
    return kit.paint(hand, .12, 40, shade, 2)


def kettle():
    """Black iron, on its crane over the fire."""
    x, z = -3.34, 2.02
    obs = [cord([(-3.7, 1.3, 2.44), (-3.4, 1.3, 2.28), (x, 1.3, z), (-3.33, 1.3, 1.9)], .016, "Iron", IRON, 8, 4),
            cord([(-3.7, .17, 2.44), (-3.7, 1.42, 2.44)], .02, "Iron", IRON, 8, 0),
            cord([(-3.7, .98, 2.44), (-3.45, 1.28, 2.31)], .012, "Iron", IRON, 8, 0)]
    top = 1.0
    hook = [(x, 1.32, z), (x + .02, 1.27, z), (x, 1.22, z), (x, 1.16, z), (x + .018, 1.12, z), (x, 1.1, z)]
    obs.append(cord(hook, .008, "Iron", IRON, 6, 5))
    obs.append(turned([(0, -.235), (.09, -.235), (.125, -.2), (.142, -.13), (.13, -.06), (.095, -.02), (.07, -.012), (.072, 0),
            (.03, .02), (.012, .024), (.012, .035), (.018, .045), (0, .055)], (x, top - .06, z), "Iron", "221f25", 28))
    arc = [(x, top - .1 + .22 * math.sin(a), z + .125 * math.cos(a)) for a in [math.pi * i / 10 for i in range(11)]]
    obs.append(cord(arc, .009, "Iron", "221f25", 8, 0))
    spout = [(x, top - .2, z - .1), (x, top - .17, z - .17), (x, top - .1, z - .2), (x, top - .06, z - .235)]
    ob = kit.sweep("Iron", kit.curve([g(*p) for p in spout], 5), [.034 - .0011 * i for i in range(16)], M["Iron"], 10)
    obs.append(tint(ob, "221f25"))
    return obs


def bay_seat():
    """A teal bench round the bay with a plank top, and boards up to the sill."""
    obs = []
    low = [(-1.5, .1), (-1.22, -.32), (.22, -.32), (.5, .1)]
    out = [(-1.92, .1), (-1.45, -.74), (.45, -.74), (.92, .1)]
    for (ax, az), (bx, bz) in zip(low, low[1:]):
        L = math.hypot(bx - ax, bz - az)
        n = max(3, round(L / .16))
        for i in range(n):
            t = (i + .5) / n
            ob = kit.block("Wood", (L / n * .96, .035, .4), M["Wood"], g(ax + (bx - ax) * t, .2, az + (bz - az) * t),
                    .007, .002, 1, R.uniform(0, 50), math.atan2(-(bz - az), bx - ax))
            obs.append(tint(ob, TEAL, .2))
    for x0, x1 in ((-1.93, -1.5), (.5, .93)):
        obs.append(box(x0, x1, 0, .4, .08, .13, "Wood", TEAL))
    for k in range(3):
        for j in range(3):
            t0, t1 = j / 3 + .01, (j + 1) / 3 - .01
            a, b, c, d = low[k], low[k + 1], out[k + 1], out[k]
            lerp = lambda p, q, t: (p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t)  # noqa: E731
            q = [lerp(a, d, t0), lerp(b, c, t0), lerp(b, c, t1), lerp(a, d, t1)]
            if j == 0:
                # A nosing over the boards.
                q[0], q[1] = lerp(a, d, -.09), lerp(b, c, -.09)
            v = [g(p[0], .405, p[1]) for p in q] + [g(p[0], .45, p[1]) for p in q]
            top = kit.thing("Wood", v, [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], M["Wood"], False)
            bm = bmesh.new()
            bm.from_mesh(top.data)
            bmesh.ops.bevel(bm, geom=bm.edges[:], offset=.008, segments=2, affect="EDGES")
            bm.to_mesh(top.data)
            bm.free()
            obs.append(tint(top, OAK, .2))
    back = [(-1.9, .1), (-1.44, -.7), (.44, -.7), (.9, .1)]
    for (ax, az), (bx, bz) in zip(back, back[1:]):
        L = math.hypot(bx - ax, bz - az)
        n = max(3, round(L / .17))
        for i in range(n):
            t = (i + .5) / n
            ob = kit.block("Wood", (L / n * .96, .025, .42), M["Wood"], g(ax + (bx - ax) * t, .63, az + (bz - az) * t),
                    .006, .002, 1, R.uniform(0, 50), math.atan2(-(bz - az), bx - ax))
            obs.append(tint(ob, TEAL, .2))
    obs += [spar((ax, .87, az), (bx, .87, bz), .2, .05, "Wood", TEAL, .012) for (ax, az), (bx, bz) in
            zip([(-1.93, .06), (-1.45, -.72), (.45, -.72)], [(-1.45, -.72), (.45, -.72), (.93, .06)])]
    # Its cheeks, from the glass back to the frame, or the quay shows past the bench ends.
    obs += [box(x0, x1, 0, 2.52, .0, .3, "Wood", TEAL, .008) for x0, x1 in ((-2.1, -1.93), (.93, 1.1))]
    # The teal frame it opens into the room through.
    obs += [box(-2.08, -1.96, 0, 2.62, .24, .36, "Wood", TEAL, .016), box(.96, 1.08, 0, 2.62, .24, .36, "Wood", TEAL, .016),
            box(-2.14, 1.14, 2.42, 2.66, .22, .39, "Wood", TEAL, .02), box(-2.18, 1.18, 2.6, 2.68, .2, .43, "Wood", TEAL, .014)]
    lid = kit.thing("Wood", [g(x, 2.5, z) for x, z in bay_line(-.02)] + [g(-2, 2.5, .3), g(1, 2.5, .3)],
            [(0, 1, 2, 3), (0, 3, 5, 4)], M["Wood"], False)
    obs.append(tint(lid, DARK_OAK))
    return obs


BAR = .95


def bar():
    obs = []
    # Panelled teal front along the room, round the corner to the wall.
    for z0, z1 in ((2.15, 2.68), (2.7, 3.22), (3.24, 3.76)):
        obs.append(box(2.07, 2.11, .1, .86, z0, z1, "Wood", TEAL, .006))
        for a, b in ((z0, z0 + .08), (z1 - .08, z1)):
            obs.append(box(2.045, 2.09, .1, .88, a, b, "Wood", TEAL, .01))
        obs.append(box(2.05, 2.09, .78, .88, z0, z1, "Wood", TEAL, .01))
        obs.append(box(2.05, 2.09, .1, .2, z0, z1, "Wood", TEAL, .01))
        for i in range(1, 4):
            z = z0 + .08 + (z1 - z0 - .16) * i / 4
            obs.append(box(2.062, 2.074, .2, .78, z - .006, z + .006, "Wood", "123a43", .002, 0, 0))
    for i in range(5):
        x0 = 2.1 + i * .262
        obs.append(box(x0, x0 + .254, .1, .88, 2.13, 2.17, "Wood", TEAL, .008))
    obs += [box(2.03, 2.6, 0, .11, 2.11, 3.8, "Wood", TEAL, .01), box(2.5, 3.42, 0, .11, 2.11, 2.58, "Wood", TEAL, .01),
            box(2.1, 2.6, .1, .88, 3.72, 3.77, "Wood", TEAL, .01), box(2.56, 2.6, .1, .88, 2.56, 3.76, "Wood", DARK_OAK, .01),
            box(2.58, 3.4, .1, .88, 2.55, 2.59, "Wood", DARK_OAK, .01), box(3.37, 3.41, .1, .88, 2.14, 2.58, "Wood", TEAL, .01),
            box(2.0, 2.16, 0, .89, 2.08, 2.24, "Wood", TEAL, .02)]
    # One slab of oak, its corner cut off where people squeeze round it.
    edge = [(1.97, 2.24), (2.14, 2.05), (3.44, 2.05), (3.44, 2.63), (2.66, 2.63), (2.66, 3.84), (1.97, 3.84)]
    v = [g(x, .88, z) for x, z in edge] + [g(x, BAR, z) for x, z in edge]
    n = len(edge)
    top = kit.thing("Wood", v, [tuple(range(n)), tuple(range(n, 2 * n))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)], M["Wood"], False)
    bm = bmesh.new()
    bm.from_mesh(top.data)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if e.calc_length() > .2], cuts=5, use_grid_fill=False)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.to_mesh(top.data)
    bm.free()
    obs.append(tint(top, "8d5029", .24, 5))
    for a, b in zip(edge, edge[1:] + edge[:1]):
        obs.append(cord([(a[0], .915, a[1]), (b[0], .915, b[1])], .036, "Wood", OAK, 8, 0))
    # A post up from the corner to the beam, with braces.
    px, pz = 2.3, 2.3
    obs.append(box(px - .075, px + .075, BAR, 2.44, pz - .075, pz + .075, "Wood", OAK, .02, .006, 3))
    obs.append(box(px - .1, px + .1, 2.3, 2.44, pz - .1, pz + .1, "Wood", OAK, .02))
    obs.append(box(px - .095, px + .095, BAR, 1.03, pz - .095, pz + .095, "Wood", OAK, .02))
    for s in (-1, 1):
        obs.append(spar((px + s * .06, 2.02, pz), (px + s * .42, 2.45, pz), .1, .09, "Wood", OAK, .014))
    # What stands on it.
    for x, z, t in ((2.16, 2.98, .5), (2.3, 3.09, 2.1), (2.14, 3.2, 4.4)):
        obs += mug(x, BAR, z, t)
    obs += loaf_on_board(2.32, BAR, 3.52)
    obs += bell(2.78, BAR, 2.24)
    return obs


def mug(x, y, z, turn=0.0, colours=("ece3d3", "3f5f80")):
    r, h = .044, .1
    ob = turned([(0, .001), (r * .93, .001), (r, .0115), (r, .0125), (r, .0215), (r, .0225), (r * 1.03, h * .5), (r, h - .0125), (r, h - .0115), (r, h), (r * .88, h), (r * .86, .015), (0, .012)], (x, y, z), "Glaze", colours[0], 22, .01)
    blue, white = Vector(H(colours[1])), Vector(H(colours[0]))
    kit.paint(ob, .1, 30, lambda p, n: tuple(blue if p.z - y > h - .012 or .012 < p.z - y < .022 else white), 3)
    c, s = math.cos(turn), math.sin(turn)
    ear = [(x + c * (r + .028 * math.sin(a)), y + h * .5 + .032 * math.cos(a), z + s * (r + .028 * math.sin(a))) for a in [math.pi * i / 8 for i in range(9)]]
    return [ob, cord(ear, .0065, "Glaze", colours[0], 7, 0)]


def bowl(x, y, z, r=.095, full=True, colour="e6dcc8", stew="9a4a22"):
    ob = turned([(0, .001), (r * .5, .001), (r * .52, .012), (r * .8, .03), (r * .97, .062), (r, .075), (r * .95, .077), (r * .75, .038), (0, .02)], (x, y, z), "Glaze", colour, 26, .01)
    band, white = Vector(H("55788c")), Vector(H(colour))
    kit.paint(ob, .1, 30, lambda p, n: tuple(band if .058 < p.z < .066 else white), 3)
    obs = [ob]
    if full:
        obs.append(turned([(0, .058), (r * .9, .057), (r * .9, .05)], (x, y, z), "Glaze", stew, 22, .0, .3))
        for i in range(7):
            a, q = R.uniform(0, 6.28), R.uniform(0, r * .62)
            obs.append(turned([(0, -.006), (.011, -.002), (.009, .006), (0, .008)], (x + math.cos(a) * q, y + .058, z + math.sin(a) * q), "Glaze", ["e08a35", "e8d29a", "7a9440"], 8))
    return obs


def loaf_on_board(x, y, z, board=True):
    obs = []
    if board:
        obs.append(box(x - .15, x + .15, y, y + .022, z - .2, z + .2, "Wood", ["b07a45"], .009))
        y += .022
        obs.append(cloth_under(x, y, z))
        y += .006
    r = Matrix.Rotation(.2, 4, "Z")
    v = kit.balls("Cloth", [((0, -.07, .045), .06), ((0, 0, .052), .07), ((0, .07, .045), .06)], M["Cloth"], .012, 4)
    v.matrix_world = Matrix.Translation(g(x, y, z)) @ r
    low = min(q.co.z for q in v.data.vertices)
    for q in v.data.vertices:
        q.co.z = max(q.co.z, 0) if q.co.z < .008 else q.co.z
    crust, flour = Vector(H("b5692c")), Vector(H("edd3a0"))
    obs.append(kit.paint(v, .2, 22, lambda p, n: tuple(crust.lerp(flour, step(.55, .8, math.sin(p.y * 62 + p.x * 20) * .5 + .5) * max(0, n.z))), 1))
    assert low < .02
    return obs


def cloth_under(x, y, z):
    """A striped cloth on the board, its end over the edge and down on the bar."""
    v, f, n, m = [], [], 22, 16
    way = kit.curve([Vector((a, 0, b)) for a, b in ((.1, .001), (-.1, .001), (-.151, .002), (-.168, -.017), (-.235, -.0205))], 5)
    for p in way:
        for i in range(n + 1):
            w = (i / n - .5) * .27
            v.append(g(x + p.x, y + p.z + .0015 * (1 + math.sin(w * 60 + p.x * 20)), z + w + .01 * math.sin(p.x * 17)))
    for j in range(len(way) - 1):
        for i in range(n):
            a = j * (n + 1) + i
            f.append((a, a + 1, a + n + 2, a + n + 1))
    ob = kit.thing("Cloth", v, f, M["Cloth"])
    s = ob.modifiers.new("thick", "SOLIDIFY")
    s.thickness, s.offset = .003, 0
    kit.apply(ob)
    red, white = Vector(H("a93c35")), Vector(H("ece0cc"))
    return kit.paint(ob, .1, 30, lambda p, k: tuple(red if abs((-p.y - z) * 11 % 1 - .5) < .17 else white), 2)


def bell(x, y, z):
    """Ring for Nell."""
    return [turned([(0, 0), (.085, 0), (.088, .012), (.07, .022), (0, .024)], (x, y, z), "Brass", "a8752c", 30),
            turned([(0, .02), (.012, .02), (.012, .045), (.074, .04), (.077, .046), (.068, .062), (.056, .09), (.034, .108), (.01, .113), (.008, .128), (.013, .134), (.011, .145), (0, .148)], (x, y, z), "Brass", "dda03f", 30)]


def rounded(profile, n=5):
    """A thrown pot's profile, with the corners of its belly worn off."""
    way = kit.curve([Vector((a, 0, b)) for a, b in profile], n)
    return [(max(0, p.x), p.z) for p in way]


def jug_of_flowers(x, y, z, r=.15, clay="d9cfc0", n=5, tall=1.0):
    """Hydrangeas from the bakehouse pots, crowded into a jar."""
    h = r * 1.25 * tall
    obs = [turned(rounded([(0, 0), (r * .42, 0), (r * .5, .01), (r * .66, h * .38), (r * .6, h * .66), (r * .4, h * .86), (r * .47, h), (r * .4, h), (r * .34, h * .84), (0, h * .8)]), (x, y, z), "Glaze", clay, 24, .02)]
    top = y + h
    heads = [(0, .75, 0)] + [(math.cos(a) * .72, .42 + .1 * (i % 2), math.sin(a) * .72) for i, a in enumerate(math.tau * k / n for k in range(n))]
    for i, (dx, dy, dz) in enumerate(heads):
        c = (x + dx * r, top + dy * r, z + dz * r)
        obs.append(cord([(x + dx * r * .1, top - .02, z + dz * r * .1), (x + dx * r * .6, top + dy * r * .4, z + dz * r * .6), c], .006, "Leaf", "4c6b2c", 5, 3))
        obs.append(bloom(c, r * .52, i))
    for i in range(n + 4):
        a = math.tau * (i + .4) / (n + 4)
        obs.append(leaf((x + math.cos(a) * r * .3, top - .005, z + math.sin(a) * r * .3), a, r * 1.02, R.uniform(-.12, .28)))
    return obs


def leaf(at, a, long, rise):
    v, f = [], []
    for j in range(6):
        t = j / 5
        wide = long * .34 * math.sin(math.pi * min(1, t * .93 + .07)) ** .8
        d = t * long
        y = at[1] + rise * d * 2 - .9 * long * t * t * .5
        for s in (-1, 0, 1):
            v.append(g(at[0] + math.cos(a) * d - math.sin(a) * wide * s, y + (.012 if s else 0), at[2] + math.sin(a) * d + math.cos(a) * wide * s))
    for j in range(5):
        for s in range(2):
            q = j * 3 + s
            f.append((q, q + 1, q + 4, q + 3))
    ob = kit.thing("Leaf", v, f, M["Leaf"])
    m = ob.modifiers.new("t", "SOLIDIFY")
    m.thickness = .003
    kit.apply(ob)
    kit.tidy(ob)
    return tint(ob, ["4f7a34", "3f6a2f", "638c3a"], .3, 20)


PINK = ["f07fb0", "f79ac2", "e86aa2", "fbb6d2"]


def bloom(c, r, seed):
    """A mophead: a ball of little four-petalled flowers."""
    v, f, n = [], [], 60
    tone = []
    L = kit.rng(seed * 31 + 7)
    base = Vector(H(L.choice(PINK)))
    core = Vector(g(*c))
    for i in range(n):
        up = 1 - 1.62 * (i + .5) / n
        a = i * 2.39996
        q = math.sqrt(max(0, 1 - up * up))
        d = Vector((q * math.cos(a), q * math.sin(a), up))
        x = d.orthogonal().normalized()
        x.rotate(Matrix.Rotation(L.uniform(0, 6), 3, d))
        y = d.cross(x)
        at = core + d * r * L.uniform(.86, 1.04)
        col = base * L.uniform(.8, 1.22)
        for k in range(4):
            b = k * math.pi / 2
            e, s = x * math.cos(b) + y * math.sin(b), y * math.cos(b) - x * math.sin(b)
            w = r * .3
            m = len(v)
            v += [at, at + e * w * .62 + s * w * .5 + d * w * .16, at + e * w * 1.12 + d * w * .04, at + e * w * .62 - s * w * .5 + d * w * .16]
            f.append((m, m + 3, m + 2, m + 1))
            tone += [col * .8, col * 1.25, col * 1.4, col * 1.25]
    me = bpy.data.meshes.new("Leaf")
    me.from_pydata(v, [], f)
    me.materials.append(M["Leaf"])
    ob = bpy.data.objects.new("Leaf", me)
    bpy.context.scene.collection.objects.link(ob)
    kit.paint(ob, .05, 9, None, 0)
    for i, d in enumerate(me.color_attributes["Col"].data):
        d.color = (*tone[i], 1)
    ball = kit.lathe("Leaf", [(0, -r * .8), (r * .6, -r * .5), (r * .82, 0), (r * .6, r * .55), (0, r * .8)], M["Leaf"], 12)
    ball.matrix_world = Matrix.Translation(core)
    tint(ball, "d05c90", .2)
    return kit.joined("Leaf", [ob, ball])


SHELF_Z = (2.45, 4.55)


def back_shelf():
    """Behind the bar: cupboards, then crockery, jars and bottles up to the beam."""
    obs, (z0, z1), x0, x1 = [], SHELF_Z, 3.5, 3.84
    obs += [box(x0 - .02, x1, 0, .86, z0, z0 + .05, "Wood", OAK), box(x0 - .02, x1, 0, .86, z1 - .05, z1, "Wood", OAK),
            box(x0 - .05, x1, .86, .905, z0 - .03, z1 + .03, "Wood", OAK, .012)]
    n = 4
    for i in range(n):
        a, b = z0 + .05 + (z1 - z0 - .1) * i / n, z0 + .05 + (z1 - z0 - .1) * (i + 1) / n
        obs.append(box(x0, x0 + .03, .08, .85, a + .008, b - .008, "Wood", TEAL, .01))
        obs.append(box(x0 - .012, x0 + .01, .18, .75, a + .09, b - .09, "Wood", TEAL, .012))
        obs.append(turned([(0, -.014), (.014, -.008), (.014, .008), (0, .014)], (x0 - .015, .5, (b - .045 if i % 2 == 0 else a + .045)), "Brass", BRASS, 12))
    obs.append(box(x0 + .02, x1, 0, .09, z0, z1, "Wood", DARK_OAK))
    for z in (z0, z1 - .045, (z0 + z1) / 2 - .02):
        obs.append(box(x0 + .06, x1, .9, 2.14, z, z + .045, "Wood", OAK, .008))
    shelves = [1.24, 1.58, 1.9]
    for y in shelves:
        obs.append(box(x0 + .05, x1, y - .03, y, z0, z1, "Wood", OAK, .008))
    obs.append(box(x0 + .02, x1, 2.12, 2.18, z0 - .03, z1 + .03, "Wood", OAK, .014))
    glaze = ["e9dfcb", "7f9aa6", "c98b54", "4f7079", "b8543a", "dccaa2"]
    for y, kinds in ((.905, "jarjug"), (1.24, "plates"), (1.58, "mugs"), (1.9, "bottles")):
        z = z0 + .13
        while z < z1 - .1:
            if abs(z - (z0 + z1) / 2) < .07:
                z += .1
                continue
            x = R.uniform(3.68, 3.74)
            if kinds == "plates":
                lean = kit.lathe("Glaze", [(0, .004), (.06, .004), (.075, .012), (.108, .022), (.112, .026), (.105, .028), (.07, .018), (0, .012)], M["Glaze"], 26)
                lean.data.transform(Matrix.Translation(g(3.77, y + .108, z)) @ Matrix.Rotation(math.radians(-80), 4, "Y"))
                low = min(q.co.z for q in lean.data.vertices)
                lean.data.transform(Matrix.Translation((0, 0, y - low)))
                obs.append(tint(lean, glaze, .12, 22))
                z += .236
            elif kinds == "mugs":
                obs += mug(x, y, z, R.uniform(2.6, 3.7), (R.choice(glaze), "3f5f80"))
                z += .15
            elif kinds == "bottles":
                h = R.uniform(.15, .2)
                obs.append(turned([(0, 0), (.036, 0), (.038, .01), (.038, h * .55), (.014, h * .75), (.013, h), (.017, h), (.017, h + .012), (0, h + .012)], (x, y, z), "Glass", ["3f6f4a", "7a4a22", "3a6570", "8a6a2a"], 16))
                z += R.uniform(.11, .17)
            else:
                h = R.uniform(.15, .24)
                obs.append(turned([(0, 0), (.06, 0), (.072, .02), (.078, h * .5), (.066, h * .82), (.058, h * .86), (.066, h * .9), (.066, h * .95), (.012, h), (.012, h + .02), (0, h + .025)], (x, y, z), "Glaze", glaze, 20, .01))
                z += R.uniform(.19, .26)
    return obs


def cask(x, y, z, r=.21, h=.58):
    """Standing on its end."""
    prof = [(0, .02), (r * .8, .02), (r * .82, 0), (r * .88, 0), (r * .97, h * .25), (r, h * .5), (r * .97, h * .75), (r * .88, h), (r * .82, h), (r * .8, h - .02), (0, h - .02)]
    obs = [turned(prof, (x, y, z), "Wood", OAK, 26, .015)]
    for t in (.1, .3, .7, .9):
        q = r * (.88 + .12 * math.sin(math.pi * t)) + .005
        obs.append(turned([(q - .012, -.016), (q, -.016), (q, .016), (q - .012, .016)], (x, y + h * t, z), "Iron", IRON, 26))
    return obs


def pantry():
    obs, cream = [], ["eed9b8", "e6cfae"]
    hole = lambda u, v: not (2.43 < u < 3.4 and v < 2.15)  # noqa: E731
    flat = lambda u: 2.8  # noqa: E731
    obs.append(skin("Room", lambda u, v, o: (u, v, 4.92 - o), 1.66, 3.85, 0, flat, hole, .06, "Plaster", .02, 81, .3, cream))
    obs.append(skin("Room", lambda u, v, o: (u, v, 5.04 + o), 1.74, 3.85, 0, flat, hole, .08, "Plaster", .015, 83, .3, cream))
    obs.append(skin("Room", lambda u, v, o: (1.64 - o, v, u), 4.92, 6.2, 0, flat, lambda u, v: True, .06, "Plaster", .02, 85, .3, cream))
    obs.append(skin("Room", lambda u, v, o: (1.76 + o, v, u), 5.03, 6.2, 0, flat, lambda u, v: True, .08, "Plaster", .015, 87, .3, cream))
    obs += [box(2.36, 2.46, 0, 2.2, 4.88, 5.08, "Wood", OAK, .016), box(3.37, 3.47, 0, 2.2, 4.88, 5.08, "Wood", OAK, .016),
            box(2.3, 3.53, 2.12, 2.26, 4.87, 5.09, "Wood", OAK, .02), box(1.6, 1.7, 0, 2.7, 4.88, 4.98, "Wood", OAK, .016)]
    for y in (.45, .9, 1.35, 1.8):
        obs.append(box(1.8, 3.35, y - .035, y, 5.9, 6.19, "Wood", OAK, .008))
        x = 1.95
        while x < 3.25:
            h = R.uniform(.15, .27)
            r = R.uniform(.055, .085)
            if R.random() < .3:
                obs += [box(x - r, x + r, y, y + h * .8, 5.96, 6.14, "Wood", ["a87a48", "95683c"], .008)]
            else:
                obs.append(turned([(0, 0), (r * .8, 0), (r, .02), (r, h * .7), (r * .75, h * .86), (r * .85, h * .9), (r * .85, h), (0, h)], (x, y, 6.04), "Glaze", ["d9cbb0", "9c6a45", "c7a06a", "6f8790"], 18, .02))
            x += r * 2 + R.uniform(.03, .1)
    for x in (1.82, 3.32):
        obs.append(box(x - .025, x + .025, 0, 2.0, 5.92, 6.19, "Wood", OAK))
    for z in (5.33, 5.86):
        obs += cask(3.62, 0, z)
    # Herbs drying on a pole from wall to wall.
    obs.append(spar((1.75, 2.6, 5.5), (3.86, 2.62, 5.5), .035, .035, "Wood", OAK, .012))
    for x, z in ((2.35, 5.5), (2.7, 5.5), (3.0, 5.5)):
        obs.append(cord([(x, 2.61, z), (x, 2.42, z)], .004, "Rope", "c9a86a", 5, 0))
        for i in range(12):
            a = R.uniform(0, 6.28)
            obs.append(cord([(x, 2.44, z), (x + .02 * math.cos(a), 2.34, z + .02 * math.sin(a)), (x + .06 * math.cos(a), 2.16 + R.uniform(0, .06), z + .06 * math.sin(a))], [.004] * 12 + [.012], "Leaf", ["6f8a45", "8a9a58", "8c6fa0"], 5, 6))
    return obs


def stairs():
    obs, n, x0, x1, z0, z1 = [], 15, .75, -3.0, 5.27, 6.19
    run, rise = (x1 - x0) / n, LOFT / n
    for i in range(n):
        a, b, y = x0 + run * i, x0 + run * (i + 1), rise * (i + 1)
        if i < n - 1:
            obs.append(box(b - .01, a + .035, y - .045, y, z0 - .02, z1, "Wood", OAK, .012, .004, 2))
        obs.append(box(a - .025, a, y - rise, y - .04, z0, z1, "Wood", DARK_OAK, .004, .002))
    slope = LOFT / (x1 - x0)
    line = lambda x: (x - x0) * slope  # noqa: E731
    # The string down the side, then boards to the floor.
    obs.append(spar((x0 + .06, line(x0) + .02, z0 - .035), (x1 + .06, LOFT - .1, z0 - .035), .05, .3, "Wood", OAK, .012))
    x = x0 - .22
    while x > x1 + .02:
        w = .2
        top = line(x - w / 2) - .08
        if top > .12:
            obs.append(box(x - w + .004, x - .004, 0, top, z0 - .01, z0 + .02, "Wood", TEAL, .006))
            # A lath behind each join, or the light from under the stairs comes through.
            obs.append(box(x - w - .03, x - w + .03, 0, min(top, line(x - w) - .1), z0 + .016, z0 + .032, "Wood", DARK_OAK, .003))
        x -= w
    # Newel, balusters and rail.
    obs.append(box(x0 - .02, x0 + .1, 0, 1.12, z0 - .1, z0 + .02, "Wood", OAK, .02))
    obs.append(turned([(0, 0), (.05, 0), (.062, .02), (.07, .06), (.055, .1), (0, .12)], (x0 + .04, 1.12, z0 - .04), "Wood", OAK, 18))
    for i in range(12):
        x = x0 - .13 - i * .25
        y = line(x)
        top = y + .9
        if top > 2.72:
            break
        obs.append(box(x - .018, x + .018, y + .1, top, z0 - .053, z0 - .017, "Wood", OAK, .008))
    end = x0 - 1.8 / LOFT * (x0 - x1) + .02
    obs.append(spar((x0 + .02, .93, z0 - .035), (end, line(end) + .92, z0 - .035), .06, .06, "Wood", OAK, .018))
    # A rail up the wall side, as far as the loft.
    obs.append(spar((x0, .95, 6.13), (x1 + .1, LOFT + .9, 6.13), .05, .055, "Wood", OAK, .018))
    for t in (.05, .35, .65, .95):
        x = x0 + (x1 - x0) * t
        obs.append(spar((x, LOFT * t + .92, 6.14), (x, LOFT * t + .86, 6.2), .03, .03, "Iron", IRON, .004))
    return obs


def picture():
    """The needle and the net again, framed, by the door."""
    x, z, y, hw, hh = 3.8, 1.95, 1.72, .3, .36
    obs = [box(x, x + .035, y - hh, y + hh, z - hw, z + hw, "Wood", "2a2523", .004)]
    for a, b, c, d in ((z - hw - .05, z - hw + .02, y - hh - .05, y + hh + .05), (z + hw - .02, z + hw + .05, y - hh - .05, y + hh + .05),
            (z - hw - .05, z + hw + .05, y - hh - .05, y - hh + .02), (z - hw - .05, z + hw + .05, y + hh - .02, y + hh + .05)):
        obs.append(box(x - .03, x + .035, c, d, a, b, "Wood", OAK, .012))
    f = x - .004
    needle = [(f, y + .06 + .22 * t, z - .2 + .34 * t) for t in (0, .2, .5, .8, 1)]
    obs.append(tint(kit.sweep("WoodPale", [g(*p) for p in needle], [.004, .02, .024, .022, .01], M["WoodPale"], 8, .4), "d9b277"))
    for i in range(6):
        obs.append(cord([(f, y + .02 + .03 * i - .3 * t, z - .08 + .055 * i - .03 * t) for t in (0, .5, 1)], .0035, "Rope", "e2cfa2", 5, 2))
    for j in range(5):
        obs.append(cord([(f, y + .02 + .03 * i - .06 * j, z - .08 + .055 * i - .0075 * j) for i in range(6)], .0035, "Rope", "e2cfa2", 5, 2))
    return obs


# ------------------------------------------------------------------ upstairs

RAIL_TO = .75


def upstairs():
    obs, pine = [], ["b98a54", "a97a47", "c49a62", "b08250"]
    x = -3.86
    while x < 3.85:
        w = min(R.uniform(.17, .24), 3.86 - x)
        cut = 5.24 if -3.02 < x + w / 2 < -.06 else 6.2
        obs.append(box(x + .002, x + w - .002, LOFT - .02, LOFT + .003, .3, cut, "WoodPale", pine, .004, .001, 3))
        x += w
    cream = ["f0ddbf", "e8d4b4"]
    face = lambda u: ry(u) - .02  # noqa: E731
    for s, seed in ((1, 91), (-1, 93)):
        obs.append(skin("Loft", lambda u, v, o, s=s: (s * (3.85 - .09 - o), v, u), .3, 6.2, 2.98, face, lambda u, v: True, .07, "Plaster", .02, seed, .25, cream))
    obs.append(skin("Loft", lambda u, v, o: (u, v, 6.192 - o), -3.86, 3.86, 2.98, lambda u: ry(6.19), lambda u, v: True, .08, "Plaster", .02, 95, .25, cream))
    obs.append(skin("Loft", lambda u, v, o: (u, v, .308 + o), -3.86, 3.86, 2.98, lambda u: ry(.31), lambda u, v: not -1.1 < u < .1, .08, "Plaster", .012, 97, .25, cream))
    # Boards and rafters under both slopes, and collars across.
    dorm = (-1.25, .25)
    for lo, hi in ((.3, MID), (MID, 6.2)):
        n = 12 if lo < 1 else 10
        for i in range(n):
            a, b = lo + (hi - lo) * i / n, lo + (hi - lo) * (i + 1) / n
            spans = [(-3.86, 3.86)]
            if b < 2.25:
                spans = [(-3.86, dorm[0]), (dorm[1], 3.86)]
            for p, q in spans:
                za, zb = a, b
                obs.append(spar(((p + q) / 2, ry(za) - .025, za), ((p + q) / 2, ry(zb) - .025, zb), q - p, .02, "Wood", ["9a6a3e", "8f6038", "a57546"], .003, .001, 3))
    for i in range(9):
        x = -3.6 + 7.2 * i / 8
        inside = dorm[0] - .05 < x < dorm[1] + .05
        if inside:
            obs.append(spar((x, ry(2.25) - .09, 2.25), (x, RIDGE - .1, MID), .09, .13, "Wood", OAK, .012))
        else:
            obs.append(spar((x, ry(.3) - .09, .3), (x, RIDGE - .1, MID), .09, .13, "Wood", OAK, .012))
        obs.append(spar((x, RIDGE - .1, MID), (x, ry(6.2) - .09, 6.2), .09, .13, "Wood", OAK, .012))
        z = 2.3
        if i % 2 == 0:
            obs.append(spar((x, ry(z) - .12, z), (x, ry(z) - .12, 6.21), .08, .14, "Wood", OAK, .012))
    obs.append(spar((-3.86, RIDGE - .13, MID), (3.86, RIDGE - .13, MID), .12, .2, "Wood", OAK, .02))
    # The dormer's own cheeks and lid.
    for x, s in ((dorm[0] + .008, 1), (dorm[1] - .008, -1)):
        low = lambda u: max(LOFT, ry(u) - .06) if u > .55 else LOFT + (ry(.55) - .06 - LOFT) * max(0, u - .3) / .25  # noqa: E731
        obs.append(cheek(x, s, low, cream))
    obs.append(box(dorm[0], dorm[1], 4.985, 5.0, .3, 2.06, "Wood", "9a6a3e", 0, 0, 3))
    obs.append(skin("Loft", lambda u, v, o: (u, v, .328 + o), dorm[0], dorm[1], 2.98, lambda u: 5.0, lambda u, v: not in_box(u, v, (-1.0, 0, 3.9, 4.7), .0), .05, "Plaster", .008, 101, .25, cream))
    obs += [box(-1.08, .08, 3.84, 3.91, .3, .47, "Wood", OAK, .012), box(-1.06, .06, 4.69, 4.78, .3, .36, "Wood", OAK, .012),
            box(-1.06, -.99, 3.86, 4.75, .3, .36, "Wood", OAK, .01), box(-.01, .06, 3.86, 4.75, .3, .36, "Wood", OAK, .01)]
    # The chimney breast comes up through the room.
    obs.append(skin("Breast", lambda u, v, o: (-3.24 + o, v, u), 1.34, 2.7, LOFT, lambda u: ry(u) - .02, lambda u, v: True, .05, "Plaster", .035, 103, .6))
    for z, s in ((1.34, -1), (2.7, 1)):
        obs.append(skin("Breast", lambda u, v, o, z=z, s=s: (u, v, z + s * o), -3.85, -3.24, LOFT, lambda u, z=z: ry(z) - .02, lambda u, v: True, .06, "Plaster", .02, 105, .6))
    # Half a partition behind the bed; an open rail over the landing.
    wall = lambda u: ry(4.09) - .02  # noqa: E731
    for z, s in ((4.05, -1), (4.13, 1)):
        obs.append(skin("Loft", lambda u, v, o, z=z, s=s: (u, v, z + s * (.006 + o)), RAIL_TO, 3.86, LOFT, wall, lambda u, v: True, .07, "Plaster", .012, 107 + s, .2, cream))
    obs.append(box(RAIL_TO - .06, RAIL_TO + .05, LOFT, ry(4.09) - .03, 4.03, 4.15, "Wood", OAK, .016))
    obs += railing(-2.4, RAIL_TO - .06, 4.09)
    obs += railing(-3.0, -.02, 5.2)
    obs += railing_z(-.07, 5.2, 6.15)
    obs += loft_room()
    return obs


def cheek(x, s, low, cream):
    """One side of the dormer, cut off along the slope of the roof it stands in."""
    ob = skin("Loft", lambda u, t, o: (x + s * o, low(u) + (5.0 - low(u)) * t, u), .32, 2.12, 0, lambda u: 1,
            lambda u, v: True, .06, "Plaster", .006, 99, .2, cream)
    return ob


def railing(x0, x1, z, y=LOFT, tall=.92):
    obs = [box(x0 - .04, x0 + .04, y, y + tall + .06, z - .04, z + .04, "Wood", OAK, .014),
            spar((x0, y + tall, z), (x1, y + tall, z), .06, .055, "Wood", OAK, .016),
            spar((x0, y + .1, z), (x1, y + .1, z), .04, .045, "Wood", OAK, .01)]
    n = round((x1 - x0) / .16)
    for i in range(1, n):
        x = x0 + (x1 - x0) * i / n
        obs.append(box(x - .015, x + .015, y + .1, y + tall, z - .015, z + .015, "Wood", OAK, .006, 0, 0))
    return obs


def railing_z(x, z0, z1, y=LOFT, tall=.92):
    obs = [box(x - .04, x + .04, y, y + tall + .06, z0 - .04, z0 + .04, "Wood", OAK, .014),
            spar((x, y + tall, z0), (x, y + tall, z1), .06, .055, "Wood", OAK, .016),
            spar((x, y + .1, z0), (x, y + .1, z1), .04, .045, "Wood", OAK, .01)]
    for i in range(1, 6):
        z = z0 + (z1 - z0) * i / 6
        obs.append(box(x - .015, x + .015, y + .1, y + tall, z - .015, z + .015, "Wood", OAK, .006, 0, 0))
    return obs


def loft_room():
    obs, F = [], LOFT + .003
    # The bed, its head to the partition: frame, mattress, patchwork quilt, two pillows.
    x0, x1, z0, z1 = 2.0, 3.7, 1.9, 4.0
    for x in (x0 + .04, x1 - .04):
        obs.append(box(x - .045, x + .045, F, F + 1.12, z1 - .08, z1, "Wood", OAK, .016))
        obs.append(box(x - .045, x + .045, F, F + .68, z0, z0 + .08, "Wood", OAK, .016))
        for z, t in ((z1 - .04, 1.12), (z0 + .04, .68)):
            obs.append(turned([(0, 0), (.035, 0), (.05, .03), (.035, .07), (0, .085)], (x, F + t, z), "Wood", OAK, 16))
        obs.append(box(x - .025, x + .025, F + .2, F + .36, z0 + .05, z1 - .05, "Wood", OAK, .01))
    for y0, y1, z in ((.35, 1.0, z1 - .055), (.25, .6, z0 + .025)):
        n = 7
        for i in range(n):
            a, b = x0 + .08 + (x1 - x0 - .16) * i / n, x0 + .08 + (x1 - x0 - .16) * (i + 1) / n
            obs.append(box(a + .003, b - .003, F + y0, F + y1, z, z + .03, "Wood", OAK, .006))
        obs.append(box(x0 + .02, x1 - .02, F + y1 - .02, F + y1 + .05, z - .012, z + .042, "Wood", OAK, .014))
    obs.append(box(x0 + .06, x1 - .06, F + .3, F + .5, z0 + .08, z1 - .08, "Cloth", "e8dcc6", .035, .008, 2))
    obs.append(quilt(x0 + .0, x1 - .0, z0 + .075, z1 - .62, F + .515))
    obs.append(box(x0 + .05, x1 - .05, F + .505, F + .545, z1 - .74, z1 - .56, "Cloth", "f1e8d6", .02, .008, 4))
    for x in (x0 + .47, x1 - .47):
        p = kit.balls("Cloth", [(g(x + dx, F + .565, z1 - .33 + dz), .085) for dx in (-.24, -.12, 0, .12, .24) for dz in (-.1, 0, .1)], M["Cloth"], .02, 5)
        obs.append(tint(p, "f3ead9", .08))
    # Beside it, and what is on it.
    obs += table_square(1.42, 1.86, 3.5, 3.94, F, .55)
    obs += book(1.7, F + .55, 3.6, .3, "7a2f2a")
    # Desk under the window.
    obs += table_square(-1.4, .4, .42, .95, F, .74, drawers=True)
    top = F + .74
    paper = box(-.72, -.42, top, top + .004, .56, .78, "Cloth", "f0e3c4", 0, 0, 0, .12)
    obs.append(paper)
    obs += book(.12, top, .66, -.3, "2f5a62") + book(.13, top + .035, .66, .2, "8a5a2c")
    obs.append(turned([(0, 0), (.032, 0), (.036, .01), (.034, .04), (.016, .05), (.018, .062), (.01, .062), (0, .05)], (-.3, top, .62), "Glass", "2f4a5a", 14))
    obs.append(cord([(-.3, top + .045, .62), (-.27, top + .16, .6), (-.2, top + .25, .57)], [.002 + .0008 * min(i, 9) for i in range(13)], "Cloth", "efe6d2", 6, 6))
    # Chest at the foot of the slope, washstand by the chimney.
    obs += chest(1.95, 3.55, .5, 1.0, F)
    obs += table_square(-3.2, -2.0, .46, .95, F, .62)
    y = F + .62
    obs += [turned([(0, 0), (.07, 0), (.075, .012), (.14, .05), (.17, .085), (.178, .09), (.168, .094), (.12, .05), (0, .025)], (-2.75, y, .7), "Glaze", "ece4d6", 28, .01),
            turned([(0, .062), (.135, .062)], (-2.75, y, .7), "Glaze", "a9c4c6", 22),
            turned([(0, 0), (.055, 0), (.06, .01), (.082, .08), (.07, .15), (.045, .19), (.055, .23), (.047, .23), (.036, .19), (0, .18)], (-2.33, y, .68), "Glaze", "ece4d6", 24, .01),
            cord([(-2.27, y + .2, .68), (-2.2, y + .19, .68), (-2.19, y + .12, .68), (-2.25, y + .07, .68)], .008, "Glaze", "ece4d6", 8, 5)]
    obs.append(towel(-3.05, F + .62, .46))
    # Linen on the landing: a press, and open shelves of folded blankets.
    obs += press(2.45, 3.8, 5.72, 6.18, F, 1.75)
    for y in (.35, .75, 1.15):
        obs.append(box(3.45, 3.84, F + y - .03, F + y, 4.4, 5.55, "Wood", OAK, .008))
        z = 4.6
        while z < 5.45:
            h = 0
            for k in range(R.randint(2, 3)):
                t = R.uniform(.05, .075)
                if h + t > .33:
                    break
                obs.append(box(3.5, 3.82, F + y + h, F + y + h + t, z - .13, z + .13, "Cloth", ["e8dcc6", "a9462f", "4f7a7d", "c79a4a", "8f9a76", "d9c7a8"], .022, .006, 3))
                h += t - .002
            z += .3
    for z in (4.4, 5.52):
        obs.append(box(3.45, 3.84, F, F + 1.25, z, z + .035, "Wood", OAK, .008))
    return obs


def quilt(x0, x1, z0, z1, y):
    """Patches sewn in squares, falling over both sides of the bed."""
    drop, n, m = .3, 46, 40
    wide = x1 - x0 + 2 * drop
    v, f = [], []
    for j in range(m + 1):
        for i in range(n + 1):
            s = -drop + wide * i / n
            z = z0 + (z1 - z0) * j / m
            w = x1 - x0
            r = .05
            if s < 0:
                p = (x0 - .012 - .02 * step(0, .3, -s) * (1 + math.sin(z * 14)), y - .04 + s)
            elif s > w:
                p = (x1 + .012 + .02 * step(0, .3, s - w) * (1 + math.sin(z * 13)), y - .04 - (s - w))
            else:
                e = min(s, w - s)
                p = (x0 + s, y - .04 * (1 - step(0, r * 1.6, e)) + .012 * noise.noise(Vector((s * 3, z * 3, 1))))
            puff = .008 * abs(math.sin(math.pi * s / .19) * math.sin(math.pi * (z - z0) / .19)) ** .5
            v.append(g(p[0], p[1] + (puff if 0 < s < w else 0), z))
    for j in range(m):
        for i in range(n):
            a = j * (n + 1) + i
            f.append((a, a + 1, a + n + 2, a + n + 1))
    ob = kit.thing("Cloth", v, f, M["Cloth"])
    mod = ob.modifiers.new("t", "SOLIDIFY")
    mod.thickness = .018
    mod.offset = -1
    kit.apply(ob)
    kit.tidy(ob)
    patch = [Vector(H(c)) for c in ("2f6c72", "e3d2ac", "a83e33", "d59a45", "7f9a83", "c9736a", "3d5570", "efe3c8")]

    def shade(p, nrm):
        s = p.x - x0
        if p.x < x0 or p.x > x1:
            s = (-(y - .04 - p.z)) if p.x < x0 else (x1 - x0) + (y - .04 - p.z)
        i, j = math.floor(s / .19), math.floor((-p.y - z0) / .19)
        seam = min(abs(s / .19 - round(s / .19)), abs((-p.y - z0) / .19 - round((-p.y - z0) / .19)))
        return tuple(patch[(i * 3 + j * 5 + (i * j) % 3) % len(patch)] * (.8 if seam < .05 else 1))
    return kit.paint(ob, .12, 14, shade, 4)


def towel(x, y, z):
    v, f = [], []
    way = [(-.32, -.018), (-.1, -.02), (-.004, -.012), (.006, .02), (.007, .24)]
    for a, b in way:
        for i in range(7):
            v.append(g(x + .26 * i / 6, y + a + .0, z + b + (.006 * math.sin(i * 2.1) if a < -.05 else 0)))
    for j in range(len(way) - 1):
        for i in range(6):
            q = j * 7 + i
            f.append((q, q + 1, q + 8, q + 7))
    ob = kit.thing("Cloth", v, f, M["Cloth"])
    mod = ob.modifiers.new("t", "SOLIDIFY")
    mod.thickness, mod.offset = .008, 1
    kit.apply(ob)
    kit.tidy(ob)
    return tint(ob, "dfe3d6", .12, 20)


def table_square(x0, x1, z0, z1, floor, tall, drawers=False):
    obs = [box(x0 - .02, x1 + .02, floor + tall - .04, floor + tall, z0 - .015, z1 + .02, "Wood", OAK, .012, .003, 3),
            box(x0 + .03, x1 - .03, floor + tall - .15, floor + tall - .035, z0 + .03, z1 - .03, "Wood", OAK, .008)]
    for x in (x0 + .045, x1 - .045):
        for z in (z0 + .045, z1 - .045):
            obs.append(box(x - .028, x + .028, floor, floor + tall - .04, z - .028, z + .028, "Wood", OAK, .012))
    if drawers:
        for i in range(3):
            a, b = x0 + .1 + (x1 - x0 - .2) * i / 3, x0 + .1 + (x1 - x0 - .2) * (i + 1) / 3
            obs.append(box(a + .015, b - .015, floor + tall - .14, floor + tall - .05, z1 - .035, z1 - .015, "Wood", OAK, .008))
            obs.append(turned([(0, -.012), (.013, -.006), (.013, .006), (0, .012)], ((a + b) / 2, floor + tall - .095, z1 - .005), "Brass", BRASS, 10))
    return obs


def book(x, y, z, turn, colour):
    a = kit.block("Cloth", (.15, .21, .035), M["Cloth"], g(x, y + .0175, z), .004, .001, 1, 3, turn)
    b = kit.block("Cloth", (.146, .2, .025), M["Cloth"], g(x + .004, y + .0175, z), .002, 0, 0, 3, turn)
    return [tint(a, colour), tint(b, "ead9b4")]


def chest(x0, x1, z0, z1, floor):
    obs = [box(x0, x1, floor + .03, floor + .36, z0, z1, "Wood", OAK, .014, .004, 3), box(x0 - .02, x1 + .02, floor, floor + .06, z0 - .02, z1 + .02, "Wood", DARK_OAK, .014),
            box(x0 - .015, x1 + .015, floor + .36, floor + .48, z0 - .015, z1 + .015, "Wood", OAK, .035, .004, 3)]
    for x in (x0 + .22, x1 - .22):
        obs.append(box(x - .025, x + .025, floor + .05, floor + .487, z0 - .02, z1 + .021, "Iron", IRON, .006))
    m = (x0 + x1) / 2
    obs.append(box(m - .05, m + .05, floor + .27, floor + .4, z1 + .008, z1 + .024, "Brass", BRASS, .008))
    return obs


def press(x0, x1, z0, z1, floor, tall):
    obs = [box(x0, x1, floor, floor + tall, z0 + .03, z1, "Wood", OAK, .01, .003, 2), box(x0 - .04, x1 + .04, floor + tall, floor + tall + .07, z0 - .03, z1, "Wood", OAK, .02),
            box(x0 - .025, x1 + .025, floor, floor + .12, z0 - .01, z1, "Wood", DARK_OAK, .012)]
    m = (x0 + x1) / 2
    for a, b in ((x0 + .04, m - .01), (m + .01, x1 - .04)):
        obs.append(box(a, b, floor + .16, floor + tall - .05, z0 + .01, z0 + .04, "Wood", TEAL, .01))
        for y0, y1 in ((.26, .82), (.92, tall - .15)):
            obs.append(box(a + .08, b - .08, floor + y0, floor + y1, z0 - .004, z0 + .02, "Wood", TEAL, .014))
    for x in (m - .05, m + .05):
        obs.append(turned([(0, -.014), (.015, -.006), (.015, .008), (0, .014)], (x, floor + .87, z0 - .004), "Brass", BRASS, 10))
    return obs


# ------------------------------------------------------------------ what stands about

def round_top(r, y0, y1):
    """Planks sawn round, side by side."""
    obs, n = [], 6
    for i in range(n):
        a, b = -r + 2 * r * i / n, -r + 2 * r * (i + 1) / n
        pts = []
        for k in range(9):
            x = a + .0015 + (b - a - .003) * k / 8
            pts.append((x, math.sqrt(max(.0, r * r - x * x))))
        ring = [(x, z) for x, z in pts] + [(x, -z) for x, z in reversed(pts)]
        q = len(ring)
        lift = R.uniform(-.0015, .0015)
        v = [g(x, y0, z) for x, z in ring] + [g(x, y1 + lift - .006, z) for x, z in ring] + [g(x * .994, y1 + lift, z * .99) for x, z in ring]
        f = [tuple(range(q)), tuple(range(2 * q, 3 * q))]
        for h in range(2):
            f += [(h * q + j, h * q + (j + 1) % q, (h + 1) * q + (j + 1) % q, (h + 1) * q + j) for j in range(q)]
        ob = kit.thing("Wood", v, f, M["Wood"], False)
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        bmesh.ops.triangulate(bm, faces=[e for e in bm.faces if len(e.verts) > 4])
        bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if e.calc_length() > .16], cuts=3)
        bmesh.ops.triangulate(bm, faces=bm.faces)
        bm.to_mesh(ob.data)
        bm.free()
        obs.append(tint(ob, ["8a4f2a", "935831", "7d4625"], .26, 7))
    return obs


def table():
    """The round table: a post on crossed feet, braced."""
    obs = round_top(.6, .685, .74)
    for a in (.4, .4 + math.pi / 2):
        c, s = math.cos(a), math.sin(a)
        obs.append(spar((-c * .52, .645, -s * .52), (c * .52, .645, s * .52), .09, .08, "Wood", OAK, .016))
        obs.append(spar((-c * .42, .05, -s * .42), (c * .42, .05, s * .42), .12, .1, "Wood", OAK, .02))
        for d in (-1, 1):
            obs.append(spar((d * c * .08, .3, d * s * .08), (d * c * .38, .62, d * s * .38), .07, .08, "Wood", OAK, .014))
    obs.append(turned([(0, .05), (.095, .05), (.095, .16), (.07, .2), (.08, .4), (.07, .55), (.1, .61), (.1, .66), (0, .66)], (0, 0, 0), "Wood", OAK, 20, .01))
    return obs


def stool():
    h, r = .46, .19
    obs = [turned([(0, h - .045), (r * .94, h - .045), (r, h - .034), (r, h - .012), (r * .96, h - .002), (r * .7, h - .004), (0, h - .008)], (0, 0, 0), "Wood", OAK, 30, .012)]
    for i in range(4):
        a = math.pi / 4 + i * math.pi / 2
        c, s = math.cos(a), math.sin(a)
        obs.append(tint(kit.sweep("Wood", [g(c * .11, h - .04, s * .11), g(c * .145, .2, s * .145), g(c * .17, 0, s * .17)], [.024, .024, .02], M["Wood"], 9), OAK))
        b = a + math.pi / 2
        q, y = .15, .17 if i % 2 else .21
        obs.append(tint(kit.sweep("Wood", [g(c * q, y, s * q), g(math.cos(b) * q, y, math.sin(b) * q)], .012, M["Wood"], 7), OAK))
    return obs


def supper():
    """What is laid on the bay's table: two bowls eaten from, and one more."""
    obs = []
    for x, z, a in ((-.33, .06, 2.9), (.33, .02, .2), (.02, .33, 1.4)):
        obs += bowl(x, 0, z)
        c, s = math.cos(a), math.sin(a)
        sx, sz = x - s * .14, z + c * .14
        obs.append(cord([(sx - c * .08, .004, sz - s * .08), (sx + c * .05, .006, sz + s * .05)], .0045, "Brass", "b9a27a", 6, 0))
        obs.append(turned([(0, .001), (.014, .002), (.019, .007), (.016, .008), (0, .005)], (sx + c * .066, 0, sz + s * .066), "Brass", "b9a27a", 12))
    obs.append(turned([(0, 0), (.08, 0), (.115, .012), (.118, .016), (.08, .01), (0, .008)], (-.24, 0, -.3), "Wood", "a8703d", 24))
    obs += [move_up(o, .009) for o in small_loaf(-.24, -.3)]
    return obs


def bowls():
    """Four for the evening, nested, and their spoons, to stand in the supper basket."""
    obs = []
    for i in range(4):
        obs += [move_up(o, .02 + i * .022) for o in bowl(.004 * (i % 2), 0, -.004 * (i // 2), full=False)]
    for i, (x, z) in enumerate(((-.115, .03), (-.12, -.01), (-.112, -.05))):
        obs.append(cord([(x, .02, z), (x - .012, .13, z + .008), (x - .02, .2, z + .012)], .0045, "Brass", "b9a27a", 6, 0))
        obs.append(kit.balls("Brass", [((0, 0, 0), .014)], M["Brass"], .006, 2))
        obs[-1].matrix_world = Matrix.Translation(g(x - .021, .21, z + .013))
        kit.paint(obs[-1], .2, 22, lambda p, n: tuple(Vector(H("b9a27a"))), 1)
    return obs


def places():
    """The evening's three places at the table by the fire, from its middle, from Nell's basket."""
    obs = []
    for x, z, a in ((-.41, -.02, 1.57), (.43, .08, -1.4), (-.09, -.38, 3.0)):
        obs += bowl(x, 0, z, full=False)
        c, s = math.cos(a), math.sin(a)
        sx, sz = x - s * .13, z + c * .13
        obs.append(cord([(sx - c * .08, .004, sz - s * .08), (sx + c * .05, .006, sz + s * .05)], .0045, "Brass", "b9a27a", 6, 0))
        obs.append(turned([(0, .001), (.014, .002), (.019, .007), (.016, .008), (0, .005)], (sx + c * .066, 0, sz + s * .066), "Brass", "b9a27a", 12))
    return obs


def small_loaf(x, z):
    v = kit.balls("Cloth", [((-.03, 0, .028), .036), ((.03, 0, .028), .036)], M["Cloth"], .009, 3)
    for q in v.data.vertices:
        q.co.z = max(q.co.z, 0)
    v.matrix_world = Matrix.Translation(g(x, 0, z))
    crust, flour = Vector(H("b5692c")), Vector(H("edd3a0"))
    return [kit.paint(v, .2, 22, lambda p, n: tuple(crust.lerp(flour, step(.6, .85, math.sin(p.x * 90) * .5 + .5) * max(0, n.z))), 1)]


def move_up(ob, y):
    ob.data.transform(Matrix.Translation((0, 0, y)))
    return ob


def lamp():
    """A brass table lamp. Its glass and flame are the scene's."""
    return [turned([(0, 0), (.075, 0), (.08, .008), (.07, .02), (.035, .035), (.028, .05), (.045, .06), (.062, .085), (.062, .115), (.045, .135), (.03, .14), (.03, .15), (.038, .155), (.038, .168), (.012, .172), (.012, .18), (0, .18)], (0, 0, 0), "Brass", "d09a3c", 30),
            cord([(.03, .15, 0), (.06, .15, 0)], .004, "Brass", "a8752c", 6, 0),
            turned([(0, -.008), (.013, -.008), (.013, .008), (0, .008)], (.063, .15, 0), "Brass", "a8752c", 12)]


def door():
    """The oak leaf, hinged at its own nought and shut along -X; arched to fit."""
    x0, x1, spring = DOOR
    wide = x1 - x0 - .02
    half = wide / 2
    obs, n = [], 6
    for i in range(n):
        a, b = -wide * i / n, -wide * (i + 1) / n
        top = lambda x: spring + math.sqrt(max(0, half * half - (x + half) ** 2))  # noqa: E731
        v, m = [], 5
        for d in (-.03, .03):
            v += [g(a - .002, .015, d), g(b + .002, .015, d)]
            v += [g(b + .002 + (a - b - .004) * k / m, top(b + (a - b) * k / m) - .01, d) for k in range(m + 1)]
        q = len(v) // 2
        f = [tuple(range(q)), tuple(range(q, 2 * q))] + [(j, (j + 1) % q, q + (j + 1) % q, q + j) for j in range(q)]
        ob = kit.thing("Wood", v, f, M["Wood"], False)
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        bmesh.ops.bevel(bm, geom=[e for e in bm.edges if e.calc_face_angle(0) > .5], offset=.006, segments=2, affect="EDGES")
        bmesh.ops.triangulate(bm, faces=[e for e in bm.faces if len(e.verts) > 4])
        bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if e.calc_length() > .35], cuts=6)
        bmesh.ops.triangulate(bm, faces=bm.faces)
        bm.to_mesh(ob.data)
        bm.free()
        obs.append(tint(ob, ["8a4a24", "94532a", "7d411f"], .24, 6))
    for y in (.4, 1.55):
        for d in (-.036, .036):
            obs.append(spar((-.02, y, d), (-wide * .72, y, d), .01, .06, "Iron", IRON, .004, 0))
        obs.append(cord([(0, y - .05, 0), (0, y + .05, 0)], .016, "Iron", IRON, 8, 0))
        for i in range(4):
            for s in (-1, 1):
                obs.append(turned([(0, -.012), (.012, -.006), (.012, .006), (0, .012)], (-.12 - i * .2, y, s * .042), "Iron", IRON, 8))
    for y in (.4, 1.55):
        obs.append(box(-wide + .04, -.04, y - .07, y + .07, .03, .034, "Wood", DARK_OAK, .002, 0))
    for s in (-1, 1):
        ring = [(-wide + .13 + .05 * math.sin(a), 1.0 - .05 + .05 * math.cos(a), s * .052) for a in [math.tau * k / 16 for k in range(17)]]
        obs.append(cord(ring, .008, "Iron", IRON, 7, 0))
        obs.append(turned([(0, -.012), (.03, -.01), (.03, .01), (0, .012)], (-wide + .13, 1.0, s * .036), "Iron", IRON, 14))
    return obs


def bridge():
    """The footbridge from the quay's end up to the cove path, planked and roped."""
    obs = []
    x0, y0, x1, y1, z = -4.25, .0, -7.5, .72, -1.55
    run = math.hypot(x1 - x0, y1 - y0)
    n = round(run / .21)
    at = lambda t: (x0 + (x1 - x0) * t, y0 + (y1 - y0) * t - .03 - .0 * math.sin(math.pi * t))  # noqa: E731
    for i in range(n):
        t = (i + .5) / n
        x, y = at(t)
        ob = kit.block("Wood", (.195, 1.5 + R.uniform(-.05, .05), .06), M["Wood"], (0, 0, 0), .012, .008, 3, i * 3)
        ob.matrix_world = Matrix.Translation(g(x, y, z + R.uniform(-.02, .02))) @ Matrix.Rotation(math.atan2(y1 - y0, -(x1 - x0)) , 4, "Y") @ Matrix.Rotation(R.uniform(-.02, .02), 4, "Z")
        obs.append(tint(ob, ["9a6a42", "8a5c3a", "a67549", "7d5538"], .25))
    for s in (-.5, .5):
        obs.append(spar((x0, y0 - .15, z + s), (x1, y1 - .15, z + s), .13, .18, "Wood", DARK_OAK, .02, .01, 4))
    for s in (-.7, .7):
        tops = []
        for t, foot in ((.02, -2.1), (.5, -2.5), (.98, -.9)):
            x, y = at(t)
            obs.append(turned([(0, y + foot), (.075, y + foot), (.078, y + .5), (.07, y + .97), (.05, y + 1.02), (0, y + 1.03)], (x, 0, z + s), "Wood", ["8a5c3a", "7d5538"], 14, .04))
            obs.append(turned([(.076, -.03), (.09, -.015), (.09, .015), (.076, .03)], (x, y + .86, z + s), "Rope", "d2b57c", 14))
            tops.append((x, y + .86, z + s))
        for a, b in zip(tops, tops[1:]):
            obs.append(cord([tuple(a[q] + (b[q] - a[q]) * k / 8 - (.17 * math.sin(math.pi * k / 8) if q == 1 else 0) for q in range(3)) for k in range(9)], .021, "Rope", "d2b57c", 9, 3))
    return obs


def glass():
    """Every pane, a hand's breadth inside its bars."""
    v, f = [], []

    def pane(a, b, y0, y1):
        n = len(v)
        v.extend([g(a[0], y0, a[1]), g(b[0], y0, b[1]), g(b[0], y1, b[1]), g(a[0], y1, a[1])])
        f.append((n, n + 1, n + 2, n + 3))
    line = [(-1.98, .02), (-1.5, -.77), (.5, -.77), (.98, .02)]
    for a, b in zip(line, line[1:]):
        pane(a, b, .89, 2.35)
    a, b, c, d = WINDOW
    pane((a + .04, .03), (b - .04, .03), c + .04, d - .04)
    pane((-.97, .2), (-.03, .2), 3.94, 4.66)
    me = bpy.data.meshes.new("Panes")
    me.from_pydata(v, [], f)
    uv = me.uv_layers.new(name="UVMap")
    for p in me.polygons:
        for k, i in enumerate(p.loop_indices):
            uv.data[i].uv = ((0, 0), (1, 0), (1, 1), (0, 1))[k]
    me.materials.append(M["Glass"])
    ob = bpy.data.objects.new("Panes", me)
    bpy.context.scene.collection.objects.link(ob)
    return [tint(ob, "ffffff", 0)]


PARTS = {"outside": (outside, .5), "down": (downstairs, .55), "up": (upstairs, .5), "sign": (sign, 0), "door": (door, 0),
        "table": (table, .4), "stool": (stool, .2), "supper": (supper, .1), "bowls": (bowls, .1), "places": (places, .1), "lamp": (lamp, 0), "flowers": (lambda: jug_of_flowers(0, 0, 0, .13), 0), "jar": (lambda: jug_of_flowers(0, 0, 0, .15, ["8a4a2c", "7a3e24"], 5, 1.25), 0),
        "mat": (lambda: [turned([(0, 0), (.118, 0), (.122, .003), (.118, .006), (.09, .005), (.085, .0065), (.05, .005), (.045, .0065), (0, .006)], (0, 0, 0), "Cloth", ["b8935a", "a37d48"], 36, .02)], 0), "bridge": (bridge, .4), "glass": (glass, 0)}
os.makedirs(OUT, exist_ok=True)
for part, (build, corners) in PARTS.items():
    if ONLY and part not in ONLY:
        continue
    kit.clear()
    mats()
    R.seed(1154 + len(part))
    whole = kit.joined(part.capitalize(), build())
    if corners:
        kit.shade_corners(corners, .7, 14)
    kit.save(os.path.join(OUT, part + ".glb"))
    print("TURNED", len(TURNED), sorted(set(n.split(".")[0] for n in TURNED)))
    TURNED.clear()
    print("BUILT", part, len(whole.data.vertices), "corners", len(whole.data.polygons), "faces")
