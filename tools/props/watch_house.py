"""The Imperial Watch's house on the shelf, modelled from its two paintings.

    blender -b --factory-startup -P tools/props/watch_house.py -- assets/placeholder/watch_house [part ...]

Written in the house's own space, the one its scene uses: nought is the foot of the front wall's
middle at floor height, X towards the lookout, Y up, Z out of the front door, in metres. The joinery
and field stones are the inn's (needle_and_net.py). GROUND is the island's ground round the house as
it was measured there, so the stone foot, the piers and the garden meet it. Name parts to build only
those.
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bmesh  # noqa: E402
import bpy  # noqa: E402
import kit  # noqa: E402
import needle_and_net as inn  # noqa: E402
from mathutils import Matrix, Vector, noise  # noqa: E402
from needle_and_net import (H, M, box, boulder, bloom, cask, chest, cord, g, leaf,  # noqa: E402
        pillow, skin, spar, step, tint, turned)

OUT, ONLY = inn.OUT, inn.ONLY
R = inn.R
W, DEEP, WALL = 4.1, 5.8, .35
DOOR = (.6, 1.6, 1.62)
BIG, SMALL = (-1.95, -.75, 1.02, 1.92), (2.3, 2.95, 1.1, 1.85)
HARBOUR, BUNKS = (1.3, 3.6, 1.0, 2.12), (-2.73, -2.13, 1.3, 1.95)
WAY = (-3.9, -2.9, 1.66)
EAVE, TOP, OVER = 2.5, 4.55, .42
MID = -DEEP / 2
RIDGE = (-1.5, 2.0)
DECK = (4.1, 7.3, -6.0, -1.5)
STEPS = (4.5, 5.6)
# The commander's cabin, built on to the west end: its outside, its wall, its two windows (the second
# along Z), and the roof, whose ridge runs into the big one's hip.
CAB = (-7.25, -4.1, -3.9, -.1)
CAB_WALL, CEILING = .3, 2.35
CAB_FRONT, CAB_WEST = (-5.95, -5.3, 1.05, 1.75), (-2.8, -2.1, 1.15, 1.8)
CAB_ROOF = (2.32, 3.75, .25, -4.25, -7.6)
# The bunk room's two walls (each from, to) and its door along X; the cabin's door along Z.
LONG, CROSS = (-1.47, -1.35), (-1.1, -.95)
BUNK_DOOR, CAB_DOOR, LINTEL = (-2.85, -1.95), (-1.32, -.44), 2.02

LIME = ["f6e9d0", "efe0c3", "faf0db", "e9d9ba"]
GREY = ["b3a694", "a5998a", "bfb19c", "998f86", "b8a892"]
DARK = ["6f6c72", "7c777a", "64626a", "868082", "75706f"]
SLATE = ["444956", "4d515d", "3c404d", "565862", "494b55", "5f5f67"]
OAK = ["7c5436", "87603d", "704b31", "90673f"]
BROWN = ["624a36", "6d533c", "57412f"]
BOARD = ["644a36", "5b4331", "6c523d", "543d2c"]
BLUE = ["3f7396", "386a8c", "477da1"]
NAVY = "24405f"
OCHRE = ["dc9a2c", "e5a535", "d18f27"]
IRON, BRASS, COPPER = inn.IRON, "d29a3c", "b8683f"

# Height of the ground under x -7 to 18 (across) and z -7 to 4 (down), from the floor.
GROUND = [[float(n) for n in row.split()] for row in """
-1.91 -1.84 -1.75 -1.65 -1.56 -1.49 -1.46 -1.74 -2.04 -2.25 -2.22 -2.29 -2.96 -3.77 -4.59 -5.34 -6.09 -6.60
-1.71 -1.63 -1.53 -1.42 -1.33 -1.26 -1.23 -1.50 -1.80 -1.94 -1.91 -1.92 -2.31 -3.02 -3.71 -4.31 -4.74 -5.00
-1.49 -1.41 -1.31 -1.21 -1.11 -1.04 -1.01 -1.28 -1.57 -1.65 -1.62 -1.61 -1.80 -2.35 -2.93 -3.43 -3.78 -4.04
-1.27 -1.19 -1.09 -1.00 -0.91 -0.85 -0.83 -0.93 -1.08 -1.05 -1.18 -1.37 -1.59 -1.87 -2.34 -2.79 -3.12 -3.35
-1.04 -0.97 -0.88 -0.80 -0.73 -0.68 -0.67 -0.70 -0.77 -0.89 -1.04 -1.22 -1.43 -1.64 -1.90 -2.32 -2.62 -2.83
-0.80 -0.75 -0.68 -0.61 -0.56 -0.53 -0.54 -0.58 -0.65 -0.77 -0.91 -1.09 -1.28 -1.48 -1.67 -1.89 -2.15 -2.36
-0.56 -0.52 -0.47 -0.43 -0.40 -0.39 -0.41 -0.46 -0.54 -0.65 -0.79 -0.95 -1.13 -1.32 -1.49 -1.64 -1.75 -1.89
-0.30 -0.29 -0.27 -0.25 -0.24 -0.25 -0.28 -0.33 -0.42 -0.52 -0.65 -0.81 -0.97 -1.14 -1.30 -1.43 -1.53 -1.57
-0.04 -0.05 -0.05 -0.05 -0.06 -0.09 -0.13 -0.19 -0.27 -0.37 -0.50 -0.64 -0.80 -0.95 -1.10 -1.22 -1.30 -1.34
 0.30  0.29  0.32  0.19  0.15  0.10  0.05 -0.01 -0.09 -0.19 -0.31 -0.45 -0.60 -0.75 -0.88 -0.99 -1.06 -1.09
 1.81  2.26  2.06  1.84  1.08  0.42  0.29  0.21  0.16  0.05 -0.08 -0.22 -0.37 -0.51 -0.64 -0.75 -0.81 -0.84
 2.77  2.84  2.83  2.76  2.60  2.20  1.22  1.16  1.55  1.20  0.82  0.26 -0.02 -0.24 -0.38 -0.49 -0.55 -0.58
""".split("\n") if row.strip()]


def ground(x, z):
    a, b = min(16.999, max(0, x + 7)), min(10.999, max(0, z + 7))
    i, j = int(a), int(b)
    s, t = a - i, b - j
    return (GROUND[j][i] * (1 - s) + GROUND[j][i + 1] * s) * (1 - t) \
            + (GROUND[j + 1][i] * (1 - s) + GROUND[j + 1][i + 1] * s) * t


def flat(name, verts, faces, mat, colours, cuts=0, thick=0.0, mottle=.14):
    """A panel, in the house's space."""
    ob = kit.thing(name, [g(*v) for v in verts], faces, M[mat])
    if cuts:
        b = bmesh.new()
        b.from_mesh(ob.data)
        bmesh.ops.subdivide_edges(b, edges=b.edges, cuts=cuts, use_grid_fill=True)
        b.to_mesh(ob.data)
        b.free()
    if thick:
        m = ob.modifiers.new("t", "SOLIDIFY")
        m.thickness, m.offset = thick, 0
        kit.apply(ob)
        kit.tidy(ob)
    return tint(ob, colours, mottle)


def arched(u, v, door, grow=0.0):
    a, b, spring = door
    a, b = a - grow, b + grow
    if not a < u < b:
        return False
    half = (b - a) / 2
    return v < spring or ((u - (a + b) / 2) / half) ** 2 + ((v - spring) / (half + .0)) ** 2 < 1


def within(u, v, b, grow=0.0):
    return b[0] - grow < u < b[1] + grow and b[2] - grow < v < b[3] + grow


def roof_y(x, z):
    """The roof's own height over a place, without its slates."""
    rise = (TOP - EAVE) / (DEEP / 2 + OVER)
    west, east = (TOP - EAVE) / (RIDGE[0] + W + OVER), (TOP - EAVE) / (W + OVER - RIDGE[1])
    return min(TOP, EAVE + rise * (OVER - z), EAVE + rise * (z + DEEP + OVER), EAVE + west * (x + W + OVER),
            EAVE + east * (W + OVER - x))


def dip(x, z):
    """An old roof's back sags between its ends, and nothing in it is quite straight."""
    t = step(EAVE, TOP, roof_y(x, z))
    return -.11 * t * math.sin(math.pi * min(1, max(0, (x - RIDGE[0]) / (RIDGE[1] - RIDGE[0])))) \
            + .045 * noise.noise(Vector((x * .6, z * .7, 2)))


# ------------------------------------------------------------------ the roof

def slate(put, x, s, wide, long, seed):
    """One slate, thicker at its foot, its edge chipped. [put] takes (across, up, out)."""
    L = kit.rng(seed)
    n, m = 3, 2
    verts, faces = [], []
    twist, thick, lift = L.uniform(-.03, .03), L.uniform(.022, .036), L.uniform(0, .014)
    for under in (0, 1):
        for j in range(m + 1):
            for i in range(n + 1):
                a, t = i / n * 2 - 1, j / m
                chip = .022 * noise.noise(Vector((a * 2.3 + seed * .37, seed * .11, 1))) if j == 0 else 0
                out = .05 * (1 - t) + lift * (1 - t) - under * thick + .006 * noise.noise(Vector((a + seed, t, 5)))
                verts.append(g(*put(x + a * wide / 2 + twist * (t - .5) * long, s + t * long + chip, out)))
    k = (n + 1) * (m + 1)
    for j in range(m):
        for i in range(n):
            a = j * (n + 1) + i
            faces.append((a, a + 1, a + n + 2, a + n + 1))
        for i in (0, n):
            a = j * (n + 1) + i
            faces.append((a, a + n + 1, a + n + 1 + k, a + k))
    for i in range(n):
        faces.append((i, i + 1, i + 1 + k, i + k))
    faces.append((k, k + n, k + n + n + 1, k + n + 1))
    ob = kit.thing("Slate", verts, faces, M["Stone"], False)
    if not ob.data.polygons:
        bpy.data.objects.remove(ob)
        return None
    c = Vector(H(L.choice(SLATE))) * L.uniform(.82, 1.2)
    moss, rust = Vector(H("70703c")), Vector(H("7a6a5c"))

    def shade(p, nrm):
        damp = step(.08, .42, noise.noise(p * .9 + Vector((3, 1, 7))) + .25 * noise.noise(p * 5))
        return tuple(c.lerp(rust, .35 * step(0, .5, noise.noise(p * 1.7))).lerp(moss, damp * .55))
    return kit.paint(ob, .2, 11, shade, seed)


def slope(a, b, c, d, sag, seed, near=None, wide=.36, course=.235):
    """A roof's face, slated from its eave [a]-[b] up to [c]-[d]. [near] may hold a corner back."""
    a, b, c, d = (Vector(p) for p in (a, b, c, d))
    run = (b - a).normalized()
    up = (c - a) - run * (c - a).dot(run)
    L, up = up.length, up.normalized()
    n = run.cross(up).normalized()
    if n.y < 0:
        n = -n
    ends = lambda t: ((c - a).dot(run) * t, (b - a).length + (d - b).dot(run) * t)  # noqa: E731

    def put(x, s, out):
        s = min(s, L + .03)
        lo, hi = ends(min(1, s / L))
        p = a + run * min(hi, max(lo, x)) + up * s + n * (out + .03)
        if near:
            p = near(p)
        p.y += sag(p.x, p.z)
        return p
    obs, row, s = [], 0, -.05
    while s < L - .05:
        lo, hi = ends(max(0, s / L))
        x = lo - wide * R.uniform(.2, .9)
        while x < hi:
            w = wide * R.uniform(.72, 1.25)
            if x + w > lo + .03:
                obs.append(slate(put, x + w / 2, s, w * 1.02, min(course * 1.75, L - s + .04), seed + row * 97 + len(obs)))
            x += w
        s += course * R.uniform(.96, 1.04)
        row += 1
    # Boards underneath, seen from the room.
    for i in range(round(L / .2)):
        t0, t1 = i * .2 / L, min(1, (i + 1) * .2 / L)
        lo, hi = ends((t0 + t1) / 2)
        if hi - lo < .15:
            continue
        ps = [a + run * lo + up * L * (t0 + t1) / 2, a + run * hi + up * L * (t0 + t1) / 2]
        if near:
            ps = [near(p) for p in ps]
            if (ps[1] - ps[0]).length < .15:
                continue
        board = spar(ps[0], ps[1], .196, .03, "Wood", BOARD, 0, 0, 0, n)
        bm = bmesh.new()
        bm.from_mesh(board.data)
        bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if e.calc_length() > .3], cuts=9)
        bm.to_mesh(board.data)
        bm.free()
        for v in board.data.vertices:
            q = board.matrix_basis @ v.co
            v.co += board.matrix_basis.inverted().to_3x3() @ Vector((0, 0, sag(q.x, -q.y) - .012))
        obs.append(tint(board, BOARD))
    return [o for o in obs if o]


def caps(a, b, sag, stones=.38):
    """The stones along a ridge or a hip, each lapping the one below."""
    a, b = Vector(a), Vector(b)
    n = max(2, round((b - a).length / stones))
    obs = []
    for i in range(n):
        p, q = a.lerp(b, i / n - .01), a.lerp(b, (i + 1.12) / n)
        line = []
        for k in range(3):
            r = p.lerp(q, k / 2)
            line.append(g(r.x, r.y + sag(r.x, r.z) + .035 + .02 * (1 - k / 2), r.z))
        ob = kit.sweep("Cap", line, [.118, .112, .106], M["Stone"], 8, .8)
        c, moss = Vector(H(R.choice(SLATE))) * 1.12, Vector(H("70703c"))
        obs.append(kit.paint(ob, .2, 9, lambda p, n, c=c: tuple(c.lerp(moss, .6 * step(.05, .4, noise.noise(p * 1.3)))), i))
    return obs


def hip_x(y):
    return W + OVER - (W + OVER - RIDGE[1]) * (y - EAVE) / (TOP - EAVE)


LOOK = (2.62, 3.52, -1.2, -6.3, 7.68)


def roof():
    x, z = W + OVER, DEEP + OVER
    sw, se, nw, ne = (-x, EAVE, OVER), (x, EAVE, OVER), (-x, EAVE, -z), (x, EAVE, -z)
    a, b = (RIDGE[0], TOP, MID), (RIDGE[1], TOP, MID)
    obs = slope(sw, se, a, b, dip, 100) + slope(ne, nw, b, a, dip, 3000)
    obs += slope(nw, sw, a, a, dip, 6000) + slope(se, ne, b, b, dip, 8000)
    obs += caps(a, b, dip)
    for corner, top in ((sw, a), (nw, a), (se, b), (ne, b)):
        obs += caps(corner, top, dip)
    # The lookout's own little roof runs out of the big one's side.
    low, high, z0, z1, far = LOOK
    mid = (z0 + z1) / 2

    def near(p):
        edge = hip_x(p.y) + .06
        return Vector((max(p.x, edge), p.y, p.z))
    still = lambda x, z: .03 * noise.noise(Vector((x * .7, z * .6, 8))) - .05 * step(0, 1, 1 - abs(x - 5.6) / 2.2)  # noqa: E731
    obs += slope((3.0, low, z0), (far, low, z0), (3.0, high, mid), (far, high, mid), still, 11000, near)
    obs += slope((far, low, z1), (3.0, low, z1), (far, high, mid), (3.0, high, mid), still, 13000, near)
    obs += caps((hip_x(high) + .02, high, mid), (far, high, mid), still)
    # Eaves: a board all round, and the rafters' feet.
    e = EAVE - .06
    for p, q in ((sw, se), (nw, ne)):
        obs.append(spar((p[0], e, p[2]), (q[0], e, q[2]), .04, .13, "Wood", OAK, .008, .006, 12))
    obs.append(spar((-x, e, OVER), (-x, e, -z), .04, .13, "Wood", OAK, .008, .006, 9))
    obs.append(spar((x, e, OVER), (x, e, -1.0), .04, .13, "Wood", OAK, .008, .006, 3))
    for i in range(12):
        u = -3.9 + 7.8 * i / 11
        for s0, s1 in ((.36, -.3), (-DEEP - .36, -DEEP + .3)):
            obs.append(spar((u, roof_y(u, s0) - .1, s0), (u, EAVE + (TOP - EAVE) / (DEEP / 2 + OVER) * (OVER + .3) - .1, s1), .09, .11, "Wood", OAK, .012))
    for i in range(8):
        u = -.35 - 5.1 * i / 7
        obs.append(spar((-W - .36, roof_y(-W - .36, MID) - .1, u), (-W + .3, roof_y(-W + .3, MID) - .1, u), .09, .11, "Wood", OAK, .012))
    # The lookout's gable, rafters and plates.
    for s0 in (z0, z1):
        obs.append(spar((far, low - .03, s0), (far, high + .03, mid), .05, .2, "Wood", OAK, .01, .006, 4))
        obs.append(spar((4.45, low - .07, s0), (far, low - .07, s0), .04, .12, "Wood", OAK, .008, .006, 5))
        for i in range(5):
            u = 4.75 + i * .64
            obs.append(spar((u, low - .07, s0), (u, high - .07, mid), .08, .1, "Wood", OAK, .01))
    obs.append(spar((3.6, high - .1, mid), (far - .03, high - .1, mid), .09, .15, "Wood", OAK, .012))
    return obs + chimney()


def chimney():
    """A stone stack, and a copper flue the sea has turned green at its seams."""
    obs, y, row = [], 3.64, 0
    cx, cz = -.45, -3.95
    while y < 5.05:
        tall = R.uniform(.22, .29)
        k = .34 - .03 * step(3.6, 5, y)
        for i in range(8):
            side, way = divmod(i, 2)
            shift = (.5 if row % 2 else -.5) * .12
            u = (-.5 + way) * k + shift * (1 if way else 1)
            lx, lz = ((u, k - .1), (u, -k + .1), (k - .1, u), (-k + .1, u))[side]
            sx, sz = (k * 1.02, .22) if side < 2 else (.22, k * 1.02)
            obs.append(boulder(cx + lx, y + tall / 2, cz + lz, sx, tall * 1.02, sz, GREY + LIME[1:2], .14, 2, .016))
        y += tall
        row += 1
    obs.append(box(cx - .24, cx + .24, 3.4, y, cz - .24, cz + .24, "Stone", "6d6663"))
    # It starts where the slates do: none of it shows from the room.
    for ob in obs:
        place = ob.matrix_basis.copy()
        for v in ob.data.vertices:
            at = place @ v.co
            at.z = max(at.z, roof_y(at.x, -at.y) + dip(at.x, -at.y) - .01)
            v.co = place.inverted() @ at
    for lx in (-.2, .2):
        for lz in (-.2, .2):
            obs.append(boulder(cx + lx, y + .06, cz + lz, .43, .15, .43, GREY, .14, 2, .014))
    top = y + .12
    flue = turned([(0, 0), (.27, 0), (.275, .05), (.235, .09), (.215, .14), (.185, .5), (.19, .53), (.215, .56), (.215, .62), (.18, .64), (.17, .5)],
            (cx, top, cz), "Brass", COPPER, 28, .01)
    hat = turned([(0, .8), (.1, .785), (.25, .7), (.265, .68), (.25, .672), (0, .7)], (cx, top, cz), "Brass", COPPER, 28, .01)
    green, red = Vector(H("6fa08a")), Vector(H(COPPER))

    def shade(p, n):
        h = p.z - top
        seam = max(.9 * math.exp(-((h - .08) / .05) ** 2), .7 * math.exp(-((h - .6) / .05) ** 2))
        return tuple(red.lerp(green, min(.8, seam * (.45 + noise.noise(p * 9)) + max(0, noise.noise(p * 4) - .25))))
    for ob in (flue, hat):
        kit.paint(ob, .12, 12, shade, 3)
    obs += [flue, hat]
    for i in range(4):
        a = math.pi / 4 + i * math.pi / 2
        obs.append(box(cx + .17 * math.cos(a) - .012, cx + .17 * math.cos(a) + .012, top + .6, top + .73,
                cz + .17 * math.sin(a) - .012, cz + .17 * math.sin(a) + .012, "Brass", COPPER, .003, 0, 0))
    print("FLUE TOP", top + .8)
    return obs


# ------------------------------------------------------------------ the walls

def reveal(b, face, out, deep=WALL):
    """The thickness of the wall round a window. [face] puts (along, up, in from outside) in place."""
    a0, a1, y0, y1 = b
    obs = []
    for p, q, r, s in (((a0 - .05, y0), (a0, y0), (a0, y1), (a0 - .05, y1)), ((a1, y0), (a1 + .05, y0), (a1 + .05, y1), (a1, y1)),
            ((a0 - .05, y1), (a1 + .05, y1), (a1 + .05, y1 + .05), (a0 - .05, y1 + .05)),
            ((a0 - .05, y0 - .05), (a1 + .05, y0 - .05), (a1 + .05, y0), (a0 - .05, y0))):
        v = [face(u, h, d) for d in (-.02, deep + .01) for u, h in (p, q, r, s)]
        obs.append(flat("Reveal", v, [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], "Plaster", LIME))
    return obs


def corner_stones(x, z, top):
    """Long and short by turns, bedded into both faces. They stand on the foot."""
    sx, sz = (1 if x > 0 else -1), (1 if z > -1 else -1)
    obs, y, i = [], -.02, 0
    while y < top - .1:
        tall = min(R.uniform(.24, .34), top - y)
        a, b = (.5, .28) if i % 2 else (.28, .5)
        obs.append(boulder(x - sx * (a / 2 - .045), y + tall / 2, z - sz * (b / 2 - .045), a, tall * 1.02, b, GREY + LIME[1:2], .15, 2, .02))
        y += tall
        i += 1
    return obs


def arch(door, place, deep, colours):
    """Jambs and wedge stones as deep as the wall. [place] puts (along, up) at the wall's middle."""
    a, b, spring = door
    mid, half = (a + b) / 2, (b - a) / 2
    obs = []

    def stone(u, v, w, tall, roll=0.0):
        ob = boulder(0, 0, 0, w, tall, deep, colours, .14, 2, .016)
        ob.matrix_world = place(u, v) @ Matrix.Rotation(-roll, 4, "Y")
        obs.append(ob)
    for side, edge in ((-1, a), (1, b)):
        y, i = 0.0, 0
        while y < spring - .05:
            tall = min(R.uniform(.25, .36), spring - y)
            if spring - y - tall < .12:
                tall = spring - y
            w = .34 if i % 2 else .23
            stone(edge + side * (w / 2 - .01), y + tall / 2, w, tall * 1.02)
            y += tall
            i += 1
    for i in range(7):
        t = math.pi * (i + .5) / 7
        r = half + .12
        stone(mid + math.cos(t) * r, spring + math.sin(t) * r, .28 if i != 3 else .33, .27, t)
    return obs


def foot(west=-W, east=W, back=-DEEP, front=0, joined=False):
    """Dark field stones from the slope up to the floor, leaning in a little as they rise."""
    obs = []
    sides = [((west, front), (east, front), (0, 1)), ((east, front), (east, back), (1, 0)), ((east, back), (west, back), (0, -1)), ((west, back), (west, front), (-1, 0))]
    if joined:
        sides.pop(1)
    for (ax, az), (bx, bz), (nx, nz) in sides:
        L = math.hypot(bx - ax, bz - az)
        y = .12
        row = 0
        while y > -3:
            tall = R.uniform(.24, .36)
            u = -.06 - (R.uniform(.1, .3) if row % 2 else 0)
            some = False
            while u < L - .1:
                w = R.uniform(.34, .72)
                u = max(u, -.06)
                w = min(w, L + .06 - u)
                t = (u + w / 2) / L
                x, z = ax + (bx - ax) * t, az + (bz - az) * t
                top = y + (R.uniform(-.06, .16) if row == 0 else 0)
                if ground(x + nx * .2, z + nz * .2) < top + .06:
                    out = .02 + .09 * (row * .3) ** .8
                    some = True
                    lay = (w * 1.0, .34) if nz else (.34, w * 1.0)
                    within_cabin = not joined and nx < 0 and CAB[2] < z < CAB[3]
                    if not within_cabin and not (row == 0 and nz > 0 and DOOR[0] - .1 < x < DOOR[1] + .1):
                        obs.append(boulder(x + nx * (out - .1), top - tall / 2, z + nz * (out - .1), lay[0], tall * 1.06, lay[1], DARK, .2, 2, .03))
                u += w * .97
            y -= tall * .96
            row += 1
            if not some:
                break
    obs.append(box(west + .06, east - .06, -3, -.06, back + .06, front - .06, "Stone", "4a474c", 0, 0, 0))
    return obs


def window_stones(b, z, way):
    """A lintel and a sill, a hand proud of the wall."""
    a0, a1, y0, y1 = b
    return [boulder((a0 + a1) / 2, y1 + .1, z + way * .0, a1 - a0 + .42, .21, .2, GREY, .08, 3, .016),
            boulder((a0 + a1) / 2, y0 - .075, z + way * .05, a1 - a0 + .34, .15, .32, GREY, .08, 3, .014)]


def bare_stones():
    """Where the limewash has come away altogether: a few stones together, here and there."""
    obs = []
    front, west, east = (lambda u, v: (u, v, -.035)), (lambda u, v: (-W + .035, v, u)), (lambda u, v: (W - .035, v, u))
    for put, u, v, rows in ((front, -3.1, .55, 3), (front, -2.7, 2.16, 1), (front, -.35, .5, 2), (front, 2.35, .5, 2), (front, 3.3, 1.55, 3), (front, 2.1, 2.2, 1),
            (west, -4.9, .5, 2), (east, -4.9, .7, 3), (east, -2.0, 1.2, 2)):
        for row in range(rows):
            x = u + R.uniform(-.16, .1)
            for _ in range(R.choice((2, 3)) if row else 2):
                w, tall = R.uniform(.2, .36), .17
                a, b, c = put(x + w / 2, v + row * .175)
                lay = (w * .97, .14) if put is front else (.14, w * .97)
                obs.append(boulder(a, b, c, lay[0], tall, lay[1], ["a89c90", "9a8f89", "b3a695", "8f8580"], .22, 3, .016))
                x += w
    return obs


def rafter_ends():
    """The feet of the rafters under the eaves, front, back and west."""
    obs = []
    for i in range(14):
        x = -W - .1 + (2 * W + .2) * i / 13
        for z, way in ((0, 1), (-DEEP, -1)):
            obs.append(spar((x, EAVE + .2, z - way * .1), (x, EAVE - .035, z + way * .33), .075, .1, "Wood", BROWN, .01, .003, 2))
    for i in range(10):
        z = -DEEP + DEEP * i / 9
        obs.append(spar((-W + .1, EAVE + .2, z), (-W - .33, EAVE - .035, z), .075, .1, "Wood", BROWN, .01, .003, 2))
    return obs


def walls():
    obs = foot()
    # Where the cabin stands against it, its own room shows.
    west = lambda u, v: not within(u, v, (CAB[2], CAB[3], -1, CAB_ROOF[0]))  # noqa: E731
    top = lambda u: EAVE + .24  # noqa: E731
    front = lambda u, v: not (arched(u, v, DOOR, .08) or within(u, v, BIG) or within(u, v, SMALL))  # noqa: E731
    back = lambda u, v: not (within(u, v, HARBOUR) or within(u, v, BUNKS))  # noqa: E731
    east = lambda u, v: not arched(u, v, WAY, .08)  # noqa: E731
    obs.append(skin("Front", lambda u, v, o: (u, v, .012 + o), -W, W, -.12, top, front, .042, "Plaster", .032, 11, .3, LIME))
    obs.append(skin("Back", lambda u, v, o: (u, v, -DEEP - .012 - o), -W, W, -.12, top, back, .06, "Plaster", .032, 17, .28, LIME))
    obs.append(skin("East", lambda u, v, o: (W + .012 + o, v, u), -DEEP, 0, -.12, top, east, .05, "Plaster", .032, 23, .28, LIME))
    obs.append(skin("West", lambda u, v, o: (-W - .012 - o, v, u), -DEEP, 0, -.12, top, west, .05, "Plaster", .032, 37, .28, LIME))
    obs += bare_stones() + rafter_ends()
    for x in (-W, W):
        for z in (0, -DEEP):
            obs += corner_stones(x, z, EAVE - .02)
    # Proud of the plaster outside, and nearly flush with it indoors.
    obs += arch(DOOR, lambda u, v: Matrix.Translation(g(u, v, -.118)), .455, GREY)
    obs += arch(WAY, lambda u, v: Matrix.Translation(g(W - .135, v, u)) @ Matrix.Rotation(math.pi / 2, 4, "Z"), .41, GREY)
    for b in (BIG, SMALL):
        obs += window_stones(b, .03, 1) + reveal(b, lambda u, v, d: (u, v, -d), 1)
        obs += inn.casement(*b, -.24, 2, 2, "Wood", BLUE, .17, .034)
    for b, n, m in ((HARBOUR, 1, 1), (BUNKS, 2, 2)):
        obs += window_stones(b, -DEEP - .03, -1) + reveal(b, lambda u, v, d: (u, v, -DEEP + d), -1)
        obs += inn.casement(*b, -DEEP + .06, n, m, "Wood", BLUE if n > 1 else BROWN, .17, .034)
    # The harbour window: three lights between posts, each with small panes over a tall one.
    a, b, c, d = HARBOUR
    for i in range(3):
        x0, x1 = a + (b - a) * i / 3, a + (b - a) * (i + 1) / 3
        if i:
            obs.append(box(x0 - .045, x0 + .045, c, d, -DEEP + .05, -DEEP + .24, "Wood", BROWN))
        for k in (1, 2):
            x = x0 + (x1 - x0) * k / 3
            obs.append(box(x - .012, x + .012, c + .04, d - .04, -DEEP + .12, -DEEP + .15, "Wood", BROWN, .004, 0, 0))
        for y in (1.42, 1.78):
            obs.append(box(x0 + .03, x1 - .03, y - .012, y + .012, -DEEP + .122, -DEEP + .148, "Wood", BROWN, .004, 0, 0))
    # The step up to the door, and the hook the washing line hangs from.
    obs.append(boulder(1.1, -.045, .1, 1.32, .1, .62, ["9d9690"], .06, 4, .012))
    obs.append(boulder(1.12, -.25, .58, 1.6, .2, .56, ["a39b95"], .08, 4, .02))
    obs.append(boulder(1.14, -.43, .98, 1.9, .18, .62, ["958e8c"], .1, 4, .02))
    return obs + coil(.17, 1.52, .1)


def coil(x, y, z, r=.15, long=.3, turns=6, way=1):
    """Rope hung over a peg, in long loops."""
    obs = [box(x - .02, x + .02, y - .02, y + .03, z - .1 * way, z + .05 * way, "Wood", BROWN, .006, 0)]
    for i in range(turns):
        w, h = r * R.uniform(.55, .95), long * R.uniform(.82, 1.08)
        d = (.01 + .012 * (i % 4)) * way
        loop = []
        for k in range(17):
            a = math.tau * k / 16
            loop.append((x + w * math.sin(a) * (1 - .45 * math.cos(a)), y + .02 - h * (1 - math.cos(a)), z + d))
        obs.append(cord(loop, .0125, "Rope", ["cfae72", "c29f62", "d9bb82"], 6, 2))
    a = [(x + .15 * r * math.sin(k * 1.3), y - .16 - .012 * k, z + .05 * way) for k in range(6)]
    obs.append(cord(a, .014, "Rope", "b8925a", 6, 2))
    return obs


def glass():
    """Panes that face out of doors, so that the shader knows which side it is seen from."""
    v, f = [], []
    for (a, b, c, d), z, way in ((BIG, -.17, 1), (SMALL, -.17, 1), (HARBOUR, -DEEP + .135, -1), (BUNKS, -DEEP + .135, -1)):
        n = len(v)
        ring = [g(a, c, z), g(b, c, z), g(b, d, z), g(a, d, z)]
        v += ring if way > 0 else [ring[1], ring[0], ring[3], ring[2]]
        f.append((n, n + 1, n + 2, n + 3))
    (a, b, c, d), z = CAB_FRONT, CAB[3] - .15
    f.append(tuple(len(v) + k for k in range(4)))
    v += [g(a, c, z), g(b, c, z), g(b, d, z), g(a, d, z)]
    (a, b, c, d), x = CAB_WEST, CAB[0] + .15
    f.append(tuple(len(v) + k for k in range(4)))
    v += [g(x, c, a), g(x, c, b), g(x, d, b), g(x, d, a)]
    me = bpy.data.meshes.new("Panes")
    me.from_pydata(v, [], f)
    uv = me.uv_layers.new(name="UVMap")
    for p in me.polygons:
        for k, i in enumerate(p.loop_indices):
            uv.data[i].uv = ((0, 0), (1, 0), (1, 1), (0, 1))[k]
    me.materials.append(M["Glass"])
    ob = bpy.data.objects.new("Panes", me)
    bpy.context.scene.collection.objects.link(ob)
    return [kit.paint(ob, 0)]


# ------------------------------------------------------------------ the commander's cabin

def westward(obs, face):
    """Turns what was made along X, facing out along Z from nought, to a wall that faces west at [face]."""
    turn = Matrix.Translation(g(face, 0, 0)) @ Matrix.Rotation(-math.pi / 2, 4, "Z")
    for ob in obs:
        ob.matrix_world = turn @ ob.matrix_basis
    return obs


def cabin():
    """The outside of it: foot, walls, windows, and a roof whose ridge runs into the hip of the big one."""
    x0, x1, z0, z1 = CAB
    low, high, near_z, far_z, end = CAB_ROOF
    mid = (near_z + far_z) / 2
    rise = (high - low) / (near_z - mid)
    obs = foot(x0, x1, z0, z1, True)
    flat_top = lambda u: low + rise * (near_z - z1)  # noqa: E731
    gable = lambda u: low + rise * (near_z - mid - abs(u - mid)) - .03  # noqa: E731
    obs.append(skin("Front", lambda u, v, o: (u, v, z1 + .012 + o), x0, x1, -.12, flat_top, lambda u, v: not within(u, v, CAB_FRONT), .045, "Plaster", .032, 41, .3, LIME))
    obs.append(skin("Back", lambda u, v, o: (u, v, z0 - .012 - o), x0, x1, -.12, flat_top, lambda u, v: True, .06, "Plaster", .032, 43, .28, LIME))
    obs.append(skin("West", lambda u, v, o: (x0 - .012 - o, v, u), z0, z1, -.12, gable, lambda u, v: not within(u, v, CAB_WEST), .045, "Plaster", .032, 47, .28, LIME))
    for z in (z0, z1):
        obs += corner_stones(x0, z, low + .1)
    obs += window_stones(CAB_FRONT, z1 + .03, 1) + reveal(CAB_FRONT, lambda u, v, d: (u, v, z1 - d), 1, CAB_WALL)
    obs += inn.casement(*CAB_FRONT, z1 - .22, 2, 2, "Wood", BLUE, .15, .034)
    obs += westward(window_stones(CAB_WEST, .03, 1) + inn.casement(*CAB_WEST, -.22, 2, 2, "Wood", BLUE, .15, .034), x0)
    obs += reveal(CAB_WEST, lambda u, v, d: (x0 + d, v, u), 1, CAB_WALL)
    for u, v, rows in ((-6.75, .55, 3), (-4.95, 1.9, 1)):
        for row in range(rows):
            x = u + R.uniform(-.16, .1)
            for _ in range(2):
                w = R.uniform(.2, .36)
                obs.append(boulder(x + w / 2, v + row * .175, z1 - .035, w * .97, .17, .14, ["a89c90", "9a8f89", "b3a695", "8f8580"], .22, 3, .016))
                x += w
    # The roof. It stops where the big one's slates begin.
    def near(p):
        edge = -W if p.y < EAVE - .12 else -W - OVER + (RIDGE[0] + W + OVER) * (p.y - EAVE) / (TOP - EAVE) - .06
        return Vector((min(p.x, edge), p.y, p.z))
    still = lambda x, z: .03 * noise.noise(Vector((x * .7, z * .6, 21))) - .04 * step(0, 1, 1 - abs(x + 6) / 1.8)  # noqa: E731
    deep = -2.4
    obs += slope((end, low, near_z), (deep, low, near_z), (end, high, mid), (deep, high, mid), still, 21000, near)
    obs += slope((deep, low, far_z), (end, low, far_z), (deep, high, mid), (end, high, mid), still, 23000, near)
    obs += caps((end, high, mid), (near(Vector((0, high, mid))).x, high, mid), still)
    for z in (near_z, far_z):
        obs.append(spar((end, low - .03, z), (end, high + .03, mid), .05, .18, "Wood", OAK, .01, .006, 4))
        obs.append(spar((end, low - .06, z), (-W - .05, low - .06, z), .04, .11, "Wood", OAK, .008, .006, 4))
    for z, way in ((z1, 1), (z0, -1)):
        for i in range(6):
            x = end + .3 + i * .55
            obs.append(spar((x, low + .17, z - way * .1), (x, low - .05, z + way * .28), .07, .09, "Wood", BROWN, .01, .003, 2))
    # The hook the washing line hangs from.
    obs.append(cord([(x0 + .2, 1.62, z1), (x0 + .2, 1.62, z1 + .1), (x0 + .2, 1.66, z1 + .13)], .012, "Iron", IRON, 7, 2))
    return obs


def cabin_room():
    """The inside of it: the same boards and limewash, under a low boarded ceiling."""
    warm = ["f1e4cc", "ebdcc0", "f5ead5"]
    x0, x1, z0, z1 = CAB[0] + CAB_WALL, CAB[1], CAB[2] + CAB_WALL, CAB[3] - CAB_WALL
    top = lambda u: CEILING + .02  # noqa: E731
    obs = planks(x0 - .03, x1 + .02, z0 - .03, z1 + .03, .19, BOARD)
    obs.append(skin("Room", lambda u, v, o: (u, v, z1 - .008 - o), x0, x1, 0, top, lambda u, v: not within(u, v, CAB_FRONT), .055, "Plaster", .009, 81, .1, warm))
    obs.append(skin("Room", lambda u, v, o: (u, v, z0 + .008 + o), x0, x1, 0, top, lambda u, v: True, .055, "Plaster", .009, 83, .12, warm))
    obs.append(skin("Room", lambda u, v, o: (x0 + .008 + o, v, u), z0, z1, 0, top, lambda u, v: not within(u, v, CAB_WEST), .055, "Plaster", .009, 87, .1, warm))
    obs.append(skin("Room", lambda u, v, o: (x1 - .008 - o, v, u), z0, z1, 0, top, lambda u, v: not within(u, v, (*CAB_DOOR, -1, LINTEL)), .055, "Plaster", .009, 89, .12, warm))
    z = z0
    while z < z1 - .01:
        w = min(.2, z1 - z)
        obs.append(box(x0, x1, CEILING, CEILING + .03, z + .002, z + w - .002, "Wood", BOARD, .005, .0015, 5))
        z += w
    for x in (-6.3, -5.5, -4.7):
        obs.append(box(x - .055, x + .055, CEILING - .1, CEILING, z0, z1, "Wood", BROWN, .014, .005, 6))
    for x in (x0 + .06, x1 - .06):
        for z in (z0 + .05, z1 - .05):
            obs.append(box(x - .06, x + .06, 0, CEILING, z - .05, z + .05, "Wood", BROWN, .014, .006, 3))
    a, b, c, d = CAB_FRONT
    obs.append(box(a - .1, b + .1, c - .06, c, z1 - .09, z1 + .02, "Wood", BROWN, .012))
    obs.append(box(a - .1, b + .1, d, d + .1, z1 - .05, z1, "Wood", BROWN, .012))
    a, b, c, d = CAB_WEST
    obs.append(box(x0 - .02, x0 + .09, c - .06, c, a - .1, b + .1, "Wood", BROWN, .012))
    obs.append(box(x0, x0 + .05, d, d + .1, a - .1, b + .1, "Wood", BROWN, .012))
    for z in (z0 + .02, z1 - .02):
        obs.append(box(x0, x1, 0, .12, z - .016, z + .016, "Wood", BROWN, .006, .002, 4))
    obs.append(box(x0 + .004, x0 + .036, 0, .12, z0, z1, "Wood", BROWN, .006, .002, 4))
    obs.append(box(x1 - .036, x1 - .004, 0, .12, z0, CAB_DOOR[0] - .08, "Wood", BROWN, .006, .002, 4))
    return obs


def frame(a, b, put):
    """A plain door frame round an opening from [a] to [b]. [put] makes a box of (along, up, through)."""
    obs = []
    for p, q in ((a - .08, a + .01), (b - .01, b + .08)):
        obs.append(put(p, q, 0, LINTEL + .1, 3))
    obs.append(put(a - .08, b + .08, LINTEL, LINTEL + .11, 3))
    return obs


def inner_walls():
    """What walls the bunk room off: limewashed panels between timbers, up to the slates, and the two
    bedroom doors' frames. It stops the stove's light, as the rest of the room's inside doesn't."""
    warm = ["f1e4cc", "ebdcc0", "f5ead5"]
    west, far = -W + WALL, -DEEP + WALL
    under = lambda x, z: roof_y(x, z) + dip(x, z) - .03  # noqa: E731
    solid, obs = (lambda u, v: True), []
    doorway = lambda u, v: not within(u, v, (*BUNK_DOOR, -1, LINTEL))  # noqa: E731
    a, b = LONG
    c, d = CROSS
    for z, way, seed in ((b, 1, 91), (a, -1, 93)):
        obs.append(skin("Inner", lambda u, v, o, z=z, way=way: (u, v, z + way * o), west, d if way > 0 else c, 0, lambda u, z=z: under(u, z), doorway, .055, "Plaster", .008, seed, .1, warm))
    for x, way, seed in ((d, 1, 95), (c, -1, 97)):
        obs.append(skin("Inner", lambda u, v, o, x=x, way=way: (x + way * o, v, u), far, b if way > 0 else a, 0, lambda u, x=x: under(x, u), solid, .055, "Plaster", .008, seed, .12, warm))
    m, n = .018, EAVE
    # Its timbers stand a little proud of both faces.
    obs.append(box(c - m, d + m, 0, under(d, b) - .1, a - m, b + m, "Wood", BROWN, .014, .006, 5))
    for z in (-2.75, -4.15):
        obs.append(box(c - m, d + m, 0, n, z - .06, z + .06, "Wood", BROWN, .012, .005, 4))
    # As deep as the tie that rides on it.
    obs.append(box(c - .03, d + .03, n - .09, n + .22, far, b, "Wood", BROWN, .014, .006, 8))
    obs.append(box(west, d, n - .09, n + .05, a - m, b + m, "Wood", BROWN, .014, .006, 6))
    obs.append(box(west, west + .1, 0, n, a - m, b + m, "Wood", BROWN, .012, .005, 4))
    for z in (a - .02, b + .02):
        for p, q in ((west, BUNK_DOOR[0] - .08), (BUNK_DOOR[1] + .08, c if z < a else d)):
            obs.append(box(p, q, 0, .12, z - .014, z + .014, "Wood", BROWN, .006, .002, 3))
    obs.append(box(d + .006, d + .034, 0, .12, far, b, "Wood", BROWN, .006, .002, 4))
    obs.append(box(c - .034, c - .006, 0, .12, far, a, "Wood", BROWN, .006, .002, 4))
    obs += frame(*BUNK_DOOR, lambda p, q, y0, y1, k: box(p, q, y0, y1, a - .035, b + .035, "Wood", BROWN, .012, .004, k))
    # The cabin's is as deep as the stone it goes through.
    obs += frame(*CAB_DOOR, lambda p, q, y0, y1, k: box(-W - .035, -W + WALL + .035, y0, y1, p, q, "Wood", BROWN, .012, .004, k))
    obs.append(box(-W - .03, -W + WALL + .03, -.05, .004, CAB_DOOR[0], CAB_DOOR[1], "Wood", BROWN, .008, .003, 2))
    return obs


def inner_door():
    """A bedroom's: five oiled planks on two ledges, hinged at its own nought and shut along X."""
    wide, tall, obs = .87, 2.0, []
    for i in range(5):
        obs.append(box(wide * i / 5 + .002, wide * (i + 1) / 5 - .002, .012, tall, -.02, .02, "Wood", ["7a5638", "835d3c", "714f33"], .006, .002, 9))
    for y in (.3, 1.68):
        obs.append(box(.05, wide - .05, y - .065, y + .065, -.045, -.018, "Wood", ["573d28"], .006, .002, 4))
        obs.append(spar((0, y, .025), (wide * .66, y, .025), .01, .05, "Iron", IRON, .004, 0))
        obs.append(cord([(0, y - .05, 0), (0, y + .05, 0)], .014, "Iron", IRON, 8, 0))
        for i in range(3):
            obs.append(turned([(0, -.008), (.011, -.004), (.011, .004), (0, .008)], (.1 + i * .2, y, .032), "Iron", IRON, 7))
    obs.append(spar((.1, .42, -.032), (wide - .1, 1.56, -.032), .024, .1, "Wood", ["573d28"], .006, .002, 5))
    x = wide - .1
    for s in (-.04, .035):
        obs.append(cord([(x + .045 * math.sin(t), .95 + .045 * math.cos(t), s) for t in [math.tau * k / 14 for k in range(15)]], .009, "Iron", IRON, 7, 0))
        obs.append(turned([(0, -.012), (.026, -.01), (.026, .01), (0, .012)], (x, .995, s), "Iron", IRON, 12))
    return obs


def cabin_desk():
    """Where the commander reads her post: as high as the watch desk, half as long, its knees from +Z."""
    L, B, T, obs = .55, .29, .76, []
    for i in range(3):
        z = -B - .01 + .2 * i
        obs.append(box(-L, L, T - .045, T, z + .001, z + .199, "Wood", ["8c5d3a", "7f5334", "966440"], .009, .003, 4))
    for x in (-L + .06, L - .06):
        for z in (-B + .05, B - .05):
            obs.append(box(x - .032, x + .032, 0, T - .045, z - .032, z + .032, "Wood", OAK, .01, .003, 4))
        obs.append(box(x - .02, x + .02, .16, .21, -B + .05, B - .05, "Wood", OAK, .008, .002, 2))
    obs.append(box(-L + .08, L - .08, T - .15, T - .045, -B + .03, B - .08, "Wood", OAK, .01, .003, 3))
    for x in (-L + .1, 0, L - .1):
        obs.append(box(x - .008, x + .008, T, T + .16, -B, -B + .17, "Wood", OAK, .004, .002, 1))
    obs.append(box(-L + .09, L - .09, T + .16, T + .178, -B - .005, -B + .18, "Wood", OAK, .006, .002, 3))
    return obs


def letters():
    """On it: her sister's last three, tied up, one open, and the ink."""
    obs = []
    for i in range(3):
        obs.append(box(-.36, -.2, .001 + i * .009, .008 + i * .009, -.03 + .004 * i, .08 + .003 * i, "Cloth", ["efe3c6", "e6d8b6"], .001, .0008, 2, .1 * i))
    obs.append(box(-.285, -.275, .0, .031, -.034, .088, "Cloth", "2f5570", .001, 0, 1))
    obs += inn.sheet(.06, .0, .05, .2, .26, "efe5cb", [("5d4937", .0016, [(-.36, .36 - .09 * k), (.3 if k % 3 else .1, .36 - .09 * k)]) for k in range(8)], .12)
    obs.append(turned([(0, 0), (.03, 0), (.034, .012), (.03, .04), (.016, .046), (.018, .056), (0, .05)], (.33, 0, -.02), "Glaze", "27466b", 16))
    obs.append(cord([(.33, .045, -.02), (.35, .12, -.03), (.385, .2, -.05)], .004, "Cloth", "f2ead8", 5, 3))
    return obs


# ------------------------------------------------------------------ the room

def planks(x0, x1, z0, z1, wide, colours, along="x", thick=.05, top=0.0):
    obs, k = [], 0
    lo, hi, a0, a1 = (z0, z1, x0, x1) if along == "x" else (x0, x1, z0, z1)
    while lo < hi - .02:
        w = min(wide * R.uniform(.88, 1.12), hi - lo)
        u = a0
        while u < a1 - .02:
            long = R.uniform(1.3, 2.5)
            if a1 - u - long < .6:
                long = a1 - u
            p = (u + .002, u + long - .002, top - thick, top + R.uniform(-.003, .002), lo + .002, lo + w - .002)
            if along != "x":
                p = (p[4], p[5], p[2], p[3], p[0], p[1])
            obs.append(box(*p, "Wood", colours, .005, .0015, 1))
            for e in (u + .05, u + long - .05):
                for q in (.28, .72):
                    at = (e, top + .001, lo + w * q) if along == "x" else (lo + w * q, top + .001, e)
                    obs.append(turned([(.008, 0), (.006, .003), (0, .0035)], at, "Iron", "3a302c", 5))
            u += long
        lo += w
        k += 1
    return obs


def room():
    inner, near, far = W - WALL, -WALL, -DEEP + WALL
    obs = planks(-inner - .03, inner + .05, far - .03, near + .05, .19, BOARD)
    obs.append(box(W - WALL - .1, W + .1, -.05, .002, WAY[0] - .02, WAY[1] + .02, "Wood", BROWN, .008, .003, 2))
    warm = ["f1e4cc", "ebdcc0", "f5ead5"]
    top = lambda u: EAVE + .26  # noqa: E731
    obs.append(skin("Room", lambda u, v, o: (u, v, near - .008 - o), -inner, inner, 0, top,
            lambda u, v: not (arched(u, v, DOOR, .08) or within(u, v, BIG) or within(u, v, SMALL)), .055, "Plaster", .009, 61, .1, warm))
    obs.append(skin("Room", lambda u, v, o: (u, v, far + .008 + o), -inner, inner, 0, top,
            lambda u, v: not (within(u, v, HARBOUR) or within(u, v, BUNKS)), .055, "Plaster", .009, 63, .12, warm))
    obs.append(skin("Room", lambda u, v, o: (inner - .008 - o, v, u), far, near, 0, top, lambda u, v: not arched(u, v, WAY, .08), .055, "Plaster", .009, 67, .1, warm))
    obs.append(skin("Room", lambda u, v, o: (-inner + .008 + o, v, u), far, near, 0, top, lambda u, v: not within(u, v, (*CAB_DOOR, -1, LINTEL)), .055, "Plaster", .009, 71, .12, warm))
    # Posts against the walls, a plate along their heads, ties across and the roof's bones.
    for x in (-3.66, .22, 1.2, 3.66):
        obs.append(box(x - .07, x + .07, 0, EAVE - .02, far, far + .11, "Wood", BROWN, .014, .006, 3))
    for x in (-3.66, -.35, 3.66):
        obs.append(box(x - .07, x + .07, 0, EAVE - .02, near - .11, near, "Wood", BROWN, .014, .006, 3))
    obs.append(box(-inner, inner, EAVE - .04, EAVE + .12, far, far + .15, "Wood", BROWN, .016, .006, 9))
    obs.append(box(-inner, inner, EAVE - .04, EAVE + .12, near - .15, near, "Wood", BROWN, .016, .006, 9))
    for x in (-inner + .075, inner - .075):
        obs.append(box(x - .075, x + .075, EAVE - .04, EAVE + .12, far, near, "Wood", BROWN, .016, .006, 7))
    # The west one rides on the bunk room's wall.
    for x in (-1.025, 1.2):
        obs.append(box(x - .08, x + .08, EAVE + .02, EAVE + .2, far, near, "Wood", BROWN, .018, .008, 8))
        obs.append(box(x - .06, x + .06, EAVE + .18, roof_y(x, MID) - .1, MID - .06, MID + .06, "Wood", BROWN, .012, .004, 3))
        for z in (far + .05, near - .05):
            if x < 0:
                continue
            way = 1 if z < MID else -1
            obs.append(spar((x, EAVE - .55, z), (x, EAVE + .06, z + way * .55), .09, .1, "Wood", BROWN, .012))
        for way in (1, -1):
            obs.append(spar((x, EAVE + .2, MID + way * 1.3), (x, roof_y(x, MID) - .5, MID), .08, .1, "Wood", BROWN, .012))
    obs.append(spar((RIDGE[0], TOP - .13, MID), (RIDGE[1], TOP - .13, MID), .1, .17, "Wood", BROWN, .012, .006, 4))
    for x in (-3.2, -2.4, -1.5, -.6, .3, 1.2, 2.0, 2.8, 3.4):
        for z in (near, far):
            way = 1 if z == near else -1
            t = min(1, (x + W + OVER) / (RIDGE[0] + W + OVER), (W + OVER - x) / (W + OVER - RIDGE[1]))
            e = (DEEP / 2 + OVER) * t
            end = MID + way * (DEEP / 2 + OVER - e)
            obs.append(spar((x, roof_y(x, z) - .08, z), (x, roof_y(x, end) - .08, end), .08, .1, "Wood", BROWN, .01, .005, 3))
    for cx in (-1, 1):
        for cz in (near, far):
            a = (cx * inner, roof_y(cx * inner, cz) - .1, cz)
            obs.append(spar(a, (RIDGE[0 if cx < 0 else 1], TOP - .13, MID), .1, .13, "Wood", BROWN, .012, .006, 4))
    # Sills and heads inside, and skirting dark with boots.
    for (a, b, c, d), z, way in ((BIG, near, -1), (SMALL, near, -1), (BUNKS, far, 1), (HARBOUR, far, 1)):
        obs.append(box(a - .1, b + .1, c - .06, c, z - .02, z + way * .09, "Wood", BROWN, .012))
        obs.append(box(a - .1, b + .1, d, d + .1, z, z + way * .05, "Wood", BROWN, .012))
    for a, b, z in ((-inner, DOOR[0] - .3, near - .02), (DOOR[1] + .3, inner, near - .02), (-inner, CROSS[0], far + .02), (.1, inner, far + .02)):
        obs.append(box(a, b, 0, .12, z - .016, z + .016, "Wood", BROWN, .006, .002, 4))
    for a, b in ((far, WAY[0] - .3), (WAY[1] + .3, near)):
        obs.append(box(inner - .036, inner - .004, 0, .12, a, b, "Wood", BROWN, .006, .002, 3))
    obs.append(box(-inner + .004, -inner + .036, 0, .12, far, CAB_DOOR[0] - .08, "Wood", BROWN, .006, .002, 4))
    return obs + cabin_room()


def coat(x, y, z):
    """A watch greatcoat hung by its collar, seen from the room (it looks along -X). Narrow at the
    hook and falling in deep folds, so there is wall to see between it and the next."""
    n, rows, long = 48, 16, .96
    navy, far = Vector(H("2c3d5e")), R.uniform(0, 30)
    wide = lambda t: .03 + .075 * step(0, .12, t) + .03 * step(.12, .6, t) + .035 * step(.5, 1, t)  # noqa: E731
    v, f, tone = [], [], []
    for j in range(rows + 1):
        t = j / rows
        for i in range(n):
            a = math.tau * i / n
            ply = math.cos(a * 9 + far + .6 * math.sin(t * 3 + far)) * step(.1, .7, t)
            out = 1 + .17 * ply
            v.append(g(x - .045 - (.028 + .035 * t) * math.cos(a) * out, y - long * t - .012 * ply * t, z + wide(t) * math.sin(a) * out))
            tone.append(navy * ((.98 + .3 * ply) * (.75 if t < .05 else 1)))
    for j in range(rows):
        for i in range(n):
            k = (i + 1) % n
            f.append((j * n + i, j * n + k, (j + 1) * n + k, (j + 1) * n + i))
    at = lambda q: (v[q].x, v[q].z, -v[q].y)  # noqa: E731
    obs = [cord([at(rows * n + i % n) for i in range(n + 1)], .0065, "Cloth", "c79a45", 5, 0)]
    front = [at(j * n) for j in range(1, rows + 1)]
    obs.append(cord([(p[0] - .004, p[1], p[2] - .006) for p in front], .005, "Cloth", "c79a45", 6, 0))
    obs.append(cord([(p[0] - .003, p[1], p[2] + .004) for p in front], .005, "Cloth", "141b2c", 6, 0))
    near = {tuple(round(c, 4) for c in p): q for p, q in zip(v, tone)}
    ob = kit.thing("Cloth", v, f, M["Cloth"])
    kit.paint(ob, .14, 14, lambda p, nrm: tuple(near.get(tuple(round(c, 4) for c in p), navy)))
    obs.append(ob)
    for s in (-1, 1):
        arm = [(x - .05, y - .1, z + s * .085), (x - .062, y - .24, z + s * .128), (x - .075, y - .44, z + s * .14), (x - .085, y - .6, z + s * .136)]
        obs.append(tint(kit.sweep("Cloth", kit.curve([g(*p) for p in arm], 4), [.036] * 6 + [.034] * 7, M["Cloth"], 12), "25344f", .16))
        obs.append(tint(kit.sweep("Cloth", [g(x - .083, y - .545, z + s * .137), g(x - .084, y - .56, z + s * .1365)], .0362, M["Cloth"], 12), "c79a45"))
    for k in range(4):
        p = front[3 + 2 * k]
        obs.append(turned([(0, -.007), (.011, -.003), (.011, .004), (0, .008)], (p[0] - .008, p[1], p[2] + .032), "Brass", BRASS, 8))
    # Its collar, turned down either side of the loop it hangs by.
    for s in (-1, 1):
        obs.append(cord([(x - .02, y + .006, z), (x - .055, y - .005, z + s * .04), (x - .082, y - .05, z + s * .042), (x - .088, y - .095, z + s * .014)], .017, "Cloth", "1b2540", 8, 4))
    obs.append(cord([(x - .03, y, z - .014), (x - .03, y + .05, z), (x - .03, y, z + .014)], .004, "Cloth", "141b2c", 5, 3))
    return obs


PEGS = (-2.49, -2.0, -1.51, -1.05)
CAP_PEG = -1.95


def coats():
    """Three greatcoats and a satchel."""
    x, obs = W - WALL - .1, []
    for z in PEGS[:3]:
        obs += coat(x, 1.69 + R.uniform(-.01, .01), z)
    z, y = PEGS[3], 1.05
    obs.append(box(x - .13, x - .01, y, y + .26, z - .17, z + .17, "Hide", "7d4a2b", .03, .006, 3))
    obs.append(box(x - .145, x - .125, y + .09, y + .27, z - .175, z + .175, "Hide", "8f5833", .012, .004, 2))
    obs.append(box(x - .16, x - .14, y + .06, y + .15, z - .025, z + .025, "Brass", BRASS, .006, 0))
    obs.append(cord([(x - .07, y + .2, z - .165), (x - .06, 1.5, z - .05), (x - .05, 1.69, z), (x - .06, 1.5, z + .05), (x - .07, y + .2, z + .165)], .011, "Hide", "6b3d22", 6, 5, .5))
    return obs


def boots():
    """A pair, its toes along -X."""
    obs = []
    for s in (-.07, .07):
        leg = kit.balls("Hide", [(g(0, .07, s), .052), (g(-.05, .05, s), .05), (g(-.11, .042, s), .046), (g(-.15, .038, s), .038),
                (g(0, .13, s), .052), (g(.003, .19, s), .055), (g(.005, .25, s), .058), (g(.005, .3, s), .058)], M["Hide"], .011, 3, .6)
        obs.append(tint(leg, ["5a3826", "4e3022"], .2, 14))
        obs.append(box(-.19, .055, 0, .022, s - .05, s + .05, "Hide", "2b1d18", .01, .002, 2))
        obs.append(turned([(.05, 0), (.062, .005), (.062, .03), (.05, .035), (.045, -.02)], (.005, .33, s), "Hide", "6d4630", 16))
    return obs


def fittings():
    """What is fixed to the walls: shelves, pegs, the boot rack, drawings, a pan, the plant."""
    inner, far = W - WALL, -DEEP + WALL
    obs = []
    # Shelves beside the stove.
    x0, x1, z0, z1 = .33, 1.1, far + .02, far + .36
    for x in (x0, x1):
        obs.append(box(x - .025, x + .025, 0, 2.15, z0, z1, "Wood", OAK, .008, .003, 3))
    for y in (.5, .98, 1.42, 1.84, 2.15):
        obs.append(box(x0 - .02, x1 + .02, y - .018, y + .018, z0, z1 + .01, "Wood", OAK, .006, .002, 3))
    obs += small_box(.54, .998, far + .19, .32, .2, .24) + small_box(.58, 1.858, far + .19, .34, .19, .24)
    obs += small_box(.72, .518, far + .2, .5, .27, .28)
    for i, (c, w) in enumerate((("2f5570", .26), ("7a3a30", .24), ("c9b68e", .25))):
        obs += tome(.54, 1.438 + i * .05, far + .18, .05 * (i - 1), c, w)
    for i, c in enumerate(("8a7a58", "3d5a52")):
        obs += tome(.88, 1.438 + i * .05, far + .18, .1 - .2 * i, c, .24)
    obs.append(turned([(0, 0), (.07, 0), (.085, .05), (.08, .13), (.05, .16), (.06, .18), (0, .18)], (.9, 1.858, far + .18), "Glaze", "9a7a52", 20))
    obs.append(turned([(0, 0), (.08, 0), (.095, .1), (.09, .14), (0, .13)], (.9, .998, far + .18), "Glaze", "5c7480", 20))
    # A basket under them.
    for i in range(7):
        r = .13 + .006 * i
        obs.append(turned([(r, -.018), (r + .016, 0), (r, .018), (r - .012, 0)], (.72, .03 + i * .034, far + .2), "Rope", ["b98d52", "a97d45"], 20, .03))
    # Rope, and the pan by the stove.
    obs += coil(1.2, 1.72, far + .13, .12, .3, 5)
    obs.append(box(-.02, .1, 2.0, 2.05, far + .01, far + .05, "Wood", BROWN, .006))
    obs.append(cord([(.04, 2.02, far + .07), (.04, 1.99, far + .07), (.04, 1.66, far + .05)], .011, "Iron", "2a272c", 6, 0))
    pan = turned([(0, 0), (.095, 0), (.125, .045), (.118, .045), (.09, .01), (0, .01)], (0, 0, 0), "Iron", "2a272c", 26)
    pan.matrix_world = Matrix.Translation(g(.04, 1.54, far + .025)) @ Matrix.Rotation(math.pi / 2, 4, "X")
    obs.append(pan)
    # A shelf over Wilf's bunk: books, and a plant that gets the window's light.
    y = 1.62
    obs.append(box(-3.52, -2.96, y - .03, y, far + .0, far + .2, "Wood", OAK, .008, .003, 3))
    for x in (-3.44, -3.04):
        obs.append(spar((x, y - .2, far + .02), (x, y - .03, far + .17), .04, .045, "Wood", OAK, .008))
    x = -3.5
    for c, t, h in (("7a3a30", .035, .2), ("5b3b2c", .03, .18), ("2f5570", .038, .21), ("6a4a30", .03, .19)):
        obs += upright(x, y, far + .1, t, h, c)
        x += t + .004
    obs += plant(-3.16, y, far + .11)
    # Wilf's ship, and a net of Bram's over his own bed.
    obs += drawing(-3.3, 1.28, far + .02, .34, .24, False) + hung_net(-1.6, 1.98, far + .05)
    # The commander's books, over her desk.
    back = CAB[2] + CAB_WALL
    obs.append(box(-5.3, -4.5, 1.52, 1.55, back, back + .19, "Wood", OAK, .008, .003, 3))
    for x in (-5.2, -4.6):
        obs.append(spar((x, 1.35, back + .02), (x, 1.52, back + .16), .035, .04, "Wood", OAK, .008))
    x = -5.24
    for c, t, h in (("27466b", .04, .21), ("27466b", .04, .21), ("27466b", .04, .21), ("7a3a30", .032, .18), ("8a7a58", .045, .2), ("3d5a52", .03, .17)):
        obs += upright(x, 1.55, back + .1, t, h, c)
        x += t + .004
    # Pegs along the lookout's wall, and the rack the boots stand in.
    obs.append(box(inner - .05, inner - .005, 1.66, 1.8, -2.72, -.8, "Wood", OAK, .012, .003, 4))
    for z in PEGS:
        obs.append(cord([(inner - .04, 1.72, z), (inner - .1, 1.7, z), (inner - .13, 1.74, z)], .011, "Brass", BRASS, 7, 3))
        obs.append(turned([(0, -.014), (.016, -.005), (.016, .008), (0, .016)], (inner - .13, 1.75, z), "Brass", BRASS, 10))
    # One in the cabin, for the officer's cap.
    z, near = CAP_PEG, CAB[1]
    obs.append(box(near - .022, near, 1.36, 1.53, z - .07, z + .07, "Wood", OAK, .012, .003, 3))
    obs.append(cord([(near - .01, 1.44, z), (near - .1, 1.455, z), (near - .19, 1.485, z)], .011, "Brass", BRASS, 8, 3))
    obs.append(turned([(0, -.014), (.016, -.005), (.016, .008), (0, .016)], (near - .195, 1.488, z), "Brass", BRASS, 10))
    for a, b in ((.37, .21), (.2, .04)):
        obs.append(box(inner - a, inner - b, .17, .2, -2.68, -.84, "Wood", OAK, .008, .003, 4))
    for z in (-2.68, -.86):
        obs.append(box(inner - .39, inner - .03, 0, .3, z - .028, z + .028, "Wood", OAK, .014))
    obs.append(box(inner - .4, inner - .37, .1, .22, -2.7, -.83, "Wood", OAK, .01, .002, 4))
    return obs


def hung_net(x, y, z, wide=.62, long=.72):
    """A net over two pegs, gathered where it hangs, with its corks along the foot."""
    obs, n, m = [], 8, 7
    at = lambda i, j: (x + wide * (i / n - .5) * (1 - .35 * (j / m) ** 2), y - .12 * math.sin(math.pi * i / n) * (1 - j / m) - long * j / m - .05 * math.sin(i * 1.9) * j / m, z + .012 * math.sin(i * 2.1 + j))  # noqa: E731
    for i in range(n + 1):
        for way in (1, -1):
            line = [at(k, j) for j in range(m + 1) for k in (i + way * (j % 2),) if 0 <= k <= n]
            if len(line) > 2:
                obs.append(cord(line, .0032, "Rope", ["b8a072", "a8905f"], 4, 2))
    obs.append(cord([at(i, 0) for i in range(n + 1)], .007, "Rope", "c9a968", 6, 3))
    for i in range(0, n + 1, 2):
        obs.append(turned([(0, -.03), (.024, -.024), (.026, .02), (0, .03)], at(i, m), "Wood", ["b98a55", "c69660"], 10))
    for s in (-.5, .5):
        obs.append(box(x + wide * s - .014, x + wide * s + .014, y - .014, y + .014, z - .05, z + .04, "Wood", BROWN, .005, 0))
    return obs


def small_box(x, y, z, w, h, d):
    obs = [box(x - w / 2, x + w / 2, y, y + h * .7, z - d / 2, z + d / 2, "Wood", OAK, .008, .002, 2),
            box(x - w / 2 - .006, x + w / 2 + .006, y + h * .7 + .004, y + h, z - d / 2 - .006, z + d / 2 + .006, "Wood", OAK, .012, .002, 2)]
    obs.append(box(x - .022, x + .022, y + h * .58, y + h * .82, z + d / 2, z + d / 2 + .014, "Brass", BRASS, .004, 0, 0))
    return obs


def tome(x, y, z, turn, colour, w=.24, t=.046):
    a = kit.block("Cloth", (w, .2, t), M["Cloth"], g(x, y + t / 2, z), .005, .001, 1, 3, turn)
    b = kit.block("Cloth", (w - .012, .194, t * .7), M["Cloth"], g(x, y + t / 2, z + .005), .002, 0, 0, 3, turn)
    return [tint(a, colour), tint(b, "ead9b4")]


def upright(x, y, z, t, h, colour):
    obs = [box(x, x + t, y, y + h, z - .07, z + .07, "Cloth", colour, .006, .001, 1)]
    for q in (.2, .8):
        obs.append(box(x + .001, x + t - .001, y + h * q - .004, y + h * q + .004, z + .068, z + .073, "Brass", BRASS, 0, 0, 0))
    return obs


def plant(x, y, z):
    obs = [turned([(0, 0), (.055, 0), (.08, .1), (.088, .105), (.085, .125), (.07, .12), (0, .11)], (x, y, z), "Glaze", "a5633f", 20)]
    for i in range(26):
        a = i * 2.4
        obs.append(leaf((x + .03 * math.cos(a), y + .13 + .05 * R.random(), z + .03 * math.sin(a)), a, R.uniform(.1, .17), R.uniform(0, .9)))
    for k, (dx, dz, long) in enumerate(((.1, .09, .5), (.13, .05, .34), (-.03, .11, .28))):
        line = [(x, y + .12, z), (x + dx * .8, y + .12, z + dz)] + [(x + dx + .015 * math.sin(t * 3 + k), y + .05 - long * t / 4, z + dz + .01) for t in range(1, 5)]
        obs.append(cord(line, .004, "Leaf", "4c6b2c", 5, 3))
        for t in range(1, 9):
            p = (x + dx + .015 * math.sin(t * 1.5 + k), y + .05 - long * t / 9, z + dz + .012)
            obs.append(leaf(p, R.uniform(.2, 2.9), R.uniform(.05, .085), R.uniform(-.3, .5)))
    return obs


SHIP = [[(-.32, -.22), (-.24, -.36), (.22, -.36), (.34, -.2), (-.32, -.22)], [(-.1, -.2), (-.1, .36)], [(.12, -.2), (.12, .3)],
        [(-.1, .32), (-.28, -.1), (-.02, -.1), (-.1, .32)], [(.12, .27), (-.0, -.12), (.26, -.12), (.12, .27)], [(-.42, -.4), (-.2, -.43), (0, -.4), (.2, -.43), (.42, -.4)]]


def drawing(x, y, z, wide, tall, tall_one):
    """Paper pinned to the back wall, looking along Z."""
    obs = inn.sheet(0, 0, 0, wide, tall, "e6d6b2", [("5d4937", .0022, line) for line in SHIP], .03 if tall_one else -.05)
    turn = Matrix.Translation(g(x, y, z)) @ Matrix.Rotation(math.pi / 2, 4, "Z")
    for ob in obs:
        ob.matrix_world = turn @ ob.matrix_basis
    return obs


# ------------------------------------------------------------------ the lookout

def deck():
    x0, x1, z0, z1 = DECK
    obs = planks(x0 - .02, x1 + .04, z0 - .04, z1 + .04, .165, ["8c6444", "805a3c", "98704c", "75523a"], "x", .055)
    for z in (z0 + .1, (z0 + z1) / 2, z1 - .1):
        obs.append(box(x0, x1 + .06, -.27, -.056, z - .07, z + .07, "Wood", OAK, .014, .006, 5))
    for x in (x0 + .2, x1 - .1):
        obs.append(box(x - .07, x + .07, -.46, -.27, z0 - .05, z1 + .05, "Wood", OAK, .014, .006, 6))
    low, high, r0, r1, far = LOOK
    posts = [(x0 + .18, z1 - .12), (x1 - .12, z1 - .12), (x1 - .12, z0 + .12), (x0 + .18, z0 + .12)]
    for i, (x, z) in enumerate(posts):
        down = ground(x, z)
        obs.append(box(x - .1, x + .1, down + .25, low - .1, z - .1, z + .1, "Wood", OAK, .02, .01, 7))
        # Its pier: three rough blocks let into the slope.
        for k, (w, y) in enumerate(((.62, down - .28), (.52, down + .02), (.42, down + .24))):
            obs.append(boulder(x + R.uniform(-.02, .02), y, z + R.uniform(-.02, .02), w, .32 if k < 2 else .16, w, DARK + GREY[:2], .16, 3, .03, R.uniform(-.2, .2)))
        for lx, lz in ((1, 0), (0, 1)):
            sx, sz = (-1 if x > 5.5 else 1) * lx, (1 if z < MID - 1 else -1) * lz
            if sx and x < 5:
                continue
            obs.append(spar((x, low - .62, z), (x + sx * .52, low - .12, z + sz * .52), .08, .1, "Wood", OAK, .012))
        # Braced under the floor.
        sx, sz = (-1 if x > 5.5 else 1), (1 if z < MID - 1 else -1)
        if -down > 1.3:
            drop = min(1.5, -down - .55)
            obs.append(spar((x, -.3 - drop, z), (x + sx * drop * .95, -.3, z), .1, .12, "Wood", OAK, .014))
            obs.append(spar((x, -.3 - drop, z), (x, -.3, z + sz * drop * .95), .1, .12, "Wood", OAK, .014))
    for z in (z1 - .12, z0 + .12):
        obs.append(box(x0 - .02, far - .12, low - .13, low + .03, z - .075, z + .075, "Wood", OAK, .016, .006, 5))
    x = x1 - .12
    obs.append(box(x - .075, x + .075, low - .13, low + .03, z0 + .05, z1 - .05, "Wood", OAK, .016, .006, 6))
    obs.append(box(x - .05, x + .05, low, high - .1, (z0 + z1) / 2 - .05, (z0 + z1) / 2 + .05, "Wood", OAK, .012))
    obs += handrail((x1 - .12, z1 - .12), (x1 - .12, z0 + .12)) + handrail((x1 - .12, z0 + .12), (x0 + .18, z0 + .12))
    obs += handrail((x1 - .12, z1 - .12), (STEPS[1] + .08, z1 - .12))
    newel = STEPS[1] + .08
    obs.append(box(newel - .06, newel + .06, -.3, 1.14, z1 - .18, z1 - .06, "Wood", OAK, .016, .004, 3))
    obs += stair(newel)
    # The flagpole, strapped to the corner nearest the house.
    px, pz = x0 + .22, z0 - .36
    obs.append(turned([(0, -.75), (.055, -.75), (.058, 1), (.047, 6.3), (.05, 6.32), (.05, 6.36), (0, 6.36)], (px, 0, pz), "Wood", ["8a6142"], 14, .01))
    obs.append(turned([(0, 6.35), (.03, 6.36), (.035, 6.38), (.08, 6.42), (.1, 6.49), (.08, 6.56), (.03, 6.6), (0, 6.605)], (px, 0, pz), "Brass", BRASS, 20))
    for y in (.3, 1.5):
        obs.append(box(px - .05, px + .05, y - .05, y + .05, pz, z0 + .05, "Wood", OAK, .01))
        obs.append(turned([(.062, -.03), (.072, -.02), (.072, .02), (.062, .03)], (px, y, pz), "Iron", IRON, 14))
    obs.append(cord([(px + .06, 6.25, pz + .03), (px + .075, 3.2, pz + .04), (px + .065, 1.15, pz + .04)], .006, "Rope", "cbb07c", 5, 3))
    obs.append(spar((px + .06, 1.06, pz + .05), (px + .06, 1.24, pz + .05), .022, .03, "Wood", OAK, .004, 0))
    # A hook for the lantern at the gable.
    obs.append(cord([(far - .12, low + .0, z1 - .12), (far - .1, low - .1, z1 - .12), (far - .08, low - .14, z1 - .12)], .01, "Iron", IRON, 6, 3))
    return obs


def handrail(a, b):
    (ax, az), (bx, bz) = a, b
    L = math.hypot(bx - ax, bz - az)
    obs = [spar((ax, 1.0, az), (bx, 1.0, bz), .11, .075, "Wood", OAK, .016, .006, 5), spar((ax, .17, az), (bx, .17, bz), .06, .07, "Wood", OAK, .01, .004, 4)]
    n = round(L / .36)
    for i in range(1, n):
        t = i / n
        x, z = ax + (bx - ax) * t, az + (bz - az) * t
        thick = .036 if i % 3 == 0 else .024
        obs.append(box(x - thick, x + thick, -.02 if thick > .03 else .2, .98, z - thick, z + thick, "Wood", OAK, .008, .003, 2))
    return obs


def stair(newel):
    a, b = STEPS
    z1 = DECK[3]
    obs = []
    n, rise, tread = 5, .165, .29
    for i in range(n):
        y, z = -rise * (i + 1), z1 + .04 + tread * i
        obs.append(box(a - .03, b + .02, y - .055, y, z - .03, z + tread + .02, "Wood", ["8c6444", "98704c"], .012, .005, 4))
    for x in (a, b + .0):
        obs.append(spar((x, -.14, z1 - .02), (x, -rise * n - .16, z1 + .06 + tread * n), .07, .2, "Wood", OAK, .014, .005, 4))
    end = z1 + tread * n - .02
    obs.append(box(newel - .055, newel + .055, -1.15, .22, end - .055, end + .055, "Wood", OAK, .016, .004, 3))
    obs.append(spar((newel, 1.0, z1 - .1), (newel, .16, end + .02), .1, .075, "Wood", OAK, .016, .005, 4))
    obs.append(spar((newel, .42, z1 - .1), (newel, -.42, end), .05, .07, "Wood", OAK, .01, .004, 4))
    for i in range(1, 4):
        t = i / 4
        y, z = 1.0 - .84 * t, z1 - .1 + (end - z1 + .1) * t
        obs.append(box(newel - .024, newel + .024, y - .98, y, z - .024, z + .024, "Wood", OAK, .008, .003, 2))
    obs.append(boulder((a + b) / 2, -.99, end + .3, 1.5, .16, .62, GREY, .1, 4, .02))
    return obs


# ------------------------------------------------------------------ the leaf of a door

def door():
    """Ochre planks with iron straps, hinged at its own nought and shut along X; arched to fit."""
    a, b, spring = DOOR
    wide = b - a - .03
    half = wide / 2
    obs, n = [], 6
    for i in range(n):
        p, q = wide * i / n, wide * (i + 1) / n
        top = lambda x: spring + math.sqrt(max(0, half * half - (x - half) ** 2))  # noqa: E731
        v, m = [], 5
        for d in (-.028, .028):
            v += [g(p + .002, .012, d), g(q - .002, .012, d)]
            v += [g(q - .002 + (p - q + .004) * k / m, top(q + (p - q) * k / m) - .012, d) for k in range(m + 1)]
        c = len(v) // 2
        f = [tuple(range(c)), tuple(range(c, 2 * c))] + [(j, (j + 1) % c, c + (j + 1) % c, c + j) for j in range(c)]
        ob = kit.thing("Wood", v, f, M["Wood"], False)
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        bmesh.ops.bevel(bm, geom=[e for e in bm.edges if e.calc_face_angle(0) > .5], offset=.007, segments=2, affect="EDGES")
        bmesh.ops.triangulate(bm, faces=[e for e in bm.faces if len(e.verts) > 4])
        bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if e.calc_length() > .35], cuts=6)
        bmesh.ops.triangulate(bm, faces=bm.faces)
        bm.to_mesh(ob.data)
        bm.free()
        obs.append(tint(ob, OCHRE, .24, 6))
    for y in (.36, 1.52):
        obs.append(box(.05, wide - .05, y - .07, y + .07, -.055, -.026, "Wood", ["b87f2a"], .006, .002, 3))
        for d in (-.06, .033):
            obs.append(spar((.0, y, d), (wide * .74, y, d), .01, .062, "Iron", IRON, .004, 0))
            obs.append(spar((wide * .74, y, d), (wide * .8, y, d), .01, .1, "Iron", IRON, .004, 0))
        obs.append(cord([(0, y - .06, 0), (0, y + .06, 0)], .018, "Iron", IRON, 8, 0))
        for i in range(4):
            for d in (-.067, .04):
                obs.append(turned([(0, -.01), (.012, -.005), (.012, .005), (0, .01)], (.1 + i * .19, y, d), "Iron", IRON, 7))
    x = wide - .14
    for s in (-.05, .045):
        ring = [(x + .062 * math.sin(t), .93 + .062 * math.cos(t), s) for t in [math.tau * k / 16 for k in range(17)]]
        obs.append(cord(ring, .011, "Iron", IRON, 7, 0))
        obs.append(turned([(0, -.014), (.032, -.012), (.032, .012), (0, .014)], (x, .99, s - .012 * (1 if s > 0 else -1)), "Iron", IRON, 14))
    return obs


# ------------------------------------------------------------------ furniture

def bunk():
    """Head along -X, its middle at nought. The mattress is .46 up."""
    obs = []
    L, B = 1.0, .475
    for x, tall in ((-L + .04, .98), (L - .04, .74)):
        for z in (-B + .04, B - .04):
            obs.append(box(x - .04, x + .04, 0, tall, z - .04, z + .04, "Wood", OAK, .014, .004, 3))
            obs.append(turned([(0, -.01), (.045, 0), (.05, .025), (.03, .05), (0, .056)], (x, tall, z), "Wood", OAK, 12))
        for k in range(4):
            y0 = .26 + (tall - .34) * k / 4
            obs.append(box(x - .018, x + .018, y0, y0 + (tall - .34) / 4 - .006, -B + .05, B - .05, "Wood", OAK, .006, .003, 2))
        obs.append(box(x - .03, x + .03, tall - .1, tall - .02, -B + .03, B - .03, "Wood", OAK, .014, .003, 3))
    for z in (-B + .025, B - .025):
        obs.append(box(-L + .05, L - .05, .2, .36, z - .022, z + .022, "Wood", OAK, .01, .003, 4))
    obs.append(box(-L + .07, L - .07, .28, .45, -B + .05, B - .05, "Cloth", "e9dfcb", .05, .008, 5))
    obs.append(pillow(-L + .28, .435, 0, .36, .66, .15))
    return obs


SLEEPERS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "watch_sleepers.json")
LAID = .468
# How far up the bed each has it: to the chin, and no further.
CHIN = {"bram": -.28, "sarr": -.45, "wilf": -.27}
# Sarr is tall, and lies this much nearer the head (the LieSarr mark).
UP = {"bram": 0, "sarr": .13, "wilf": 0}


def asleep(who):
    """How high the cloth lies over somebody in bed, at x along the bed and z across it: over what
    tools/anim/watch_things.gd measured of them. It falls away steeply at first and then lies out flat,
    as wool does, so there's a shoulder, a hip and feet in it."""
    with open(SLEEPERS) as file:
        cells = [(x * .05 - UP[who], z * .05, y + .03) for x, z, y in json.load(file)[who] if x * .05 - UP[who] > CHIN[who] - .03]
    grid, size = {}, .05
    for i in range(-14, 23):
        for j in range(-11, 12):
            x, z = i * size, j * size
            grid[i, j] = max([LAID] + [y - (y - LAID) * (1 - math.exp(-max(0, math.hypot(x - q, z - w) - .03) / .15)) for q, w, y in cells if abs(x - q) < .5 and abs(z - w) < .5])
    for _ in range(2):
        # Softened, but never down into them.
        soft = {(i, j): sum(grid.get((i + p, j + q), v) for p in (-1, 0, 1) for q in (-1, 0, 1)) / 9 for (i, j), v in grid.items()}
        grid = {k: max(v, soft[k]) * .5 + soft[k] * .5 + .004 for k, v in grid.items()}

    def high(x, z):
        i, j = max(-14, min(21.99, x / size)), max(-11, min(10.99, z / size))
        a, c = math.floor(i), math.floor(j)
        p, q = i - a, j - c
        at = lambda m, n: grid[min(22, a + m), min(11, c + n)]  # noqa: E731
        return (at(0, 0) * (1 - p) + at(1, 0) * p) * (1 - q) + (at(0, 1) * (1 - p) + at(1, 1) * p) * q
    return high


def blanket(high=None, x0=-.42, turned_back=False, bare=False):
    """Navy wool with two pale stripes at the foot, and the sheet turned back over it. [high] is how
    it lies over somebody ([asleep]). Every way of laying it has the same points, so one can move to
    another: made, turned back to the foot to get in, and drawn up."""
    x1, B, n, m = .945, .44, 40, 42

    def lie(x, s):
        """Where the cloth is [s] across from the middle, measured along itself."""
        edge, drop = B + .005, max(0, abs(s) - B)
        way = 1 if s > 0 else -1
        z = max(-edge, min(edge, s))
        u = (x - x0) / (x1 - x0)
        y = high(x, z) if high else LAID
        if turned_back:
            # Gathered in folds over the last of the bed.
            x = .46 + .46 * u
            y = LAID + .05 + .035 * math.sin(u * 30) * (1 - u) + .05 * (1 - u)
        y += .007 * noise.noise(Vector((x * 5, s * 5, 3)))
        if high and not turned_back:
            y += .006 * math.sin(x * 9 + s * 11)
        if high and not turned_back:
            # Tucked in behind the foot of the bed.
            y = y + (min(y, .47) - y) * step(.905, .945, x)
        if drop:
            z += way * (.014 + .016 * step(0, .2, drop) * (1 + math.sin(x * 13)))
            y = (y - .013) - drop / .2 * (y - .013 - .255)
        elif not high or turned_back:
            y -= .035 * step(.1, 0, edge - abs(s))
        return x, y, z

    def cloth(a, b, lift, shade, rows):
        v, f = [], []
        for j in range(rows + 1):
            for i in range(n + 1):
                s = (i / n * 2 - 1) * (B + .2)
                x, y, z = lie(a + (b - a) * j / rows, s)
                out = lift if abs(s) < B else 0
                v.append(g(x, y + out, z + (0 if abs(s) < B else math.copysign(lift, s))))
        for j in range(rows):
            for i in range(n):
                q = j * (n + 1) + i
                f.append((q, q + 1, q + n + 2, q + n + 1))
        ob = kit.thing("Cloth", v, f, M["Cloth"])
        k = ob.modifiers.new("t", "SOLIDIFY")
        k.thickness, k.offset = .014, 1
        kit.apply(ob)
        if bare:
            return ob
        kit.tidy(ob)
        return kit.paint(ob, .12, 13, shade, 5)
    navy, pale = Vector(H(NAVY)), Vector(H("c6cfd8"))
    return [cloth(x0, x1, .0, lambda p, nrm: tuple(pale if .56 < p.x < .6 or .655 < p.x < .695 else navy), m),
            cloth(x0 - .02, x0 + .2, .013, lambda p, nrm: H("f4ecdd"), 6)]


def sleeping(who):
    """Somebody's blanket over them, with the other ways it can lie as shape keys: Flat and Back."""
    def draped():
        return blanket(asleep(who), CHIN[who])
    ways = {"Flat": dict(), "Back": dict(high=asleep(who), x0=CHIN[who], turned_back=True)}

    def keys(whole):
        whole.shape_key_add(name="Basis")
        for name, how in ways.items():
            at = [tuple(v.co) for ob in blanket(bare=True, **how) for v in ob.data.vertices]
            for ob in [o for o in bpy.data.objects if o is not whole]:
                bpy.data.objects.remove(ob)
            assert len(at) == len(whole.data.vertices), (name, len(at), len(whole.data.vertices))
            key = whole.shape_key_add(name=name)
            for point, co in zip(key.data, at):
                point.co = co
    draped.keys = keys
    return draped


def side_table():
    obs = [box(-.2, .2, .03, .42, -.19, .19, "Wood", OAK, .01, .003, 2), box(-.225, .225, .42, .46, -.215, .215, "Wood", OAK, .012, .003, 2),
            box(-.21, .21, 0, .05, -.2, .2, "Wood", BROWN, .01)]
    obs.append(box(.196, .214, .25, .39, -.15, .15, "Wood", OAK, .008))
    obs.append(turned([(0, -.014), (.016, -.005), (.016, .006), (0, .014)], (.224, .32, 0), "Brass", BRASS, 10))
    return obs


def lantern():
    """A brass ship's lantern standing at nought. Its glass is the scene's to light."""
    obs = [turned([(0, 0), (.075, 0), (.08, .01), (.072, .03), (.058, .04), (.056, .06), (.064, .066), (0, .066)], (0, 0, 0), "Brass", BRASS, 24),
            turned([(0, .265), (.066, .265), (.07, .255), (.062, .25), (.066, .262), (.07, .275), (.05, .3), (.034, .325), (.034, .345), (.044, .35), (.03, .366), (0, .37)], (0, 0, 0), "Brass", BRASS, 24)]
    for i in range(4):
        a = math.pi / 4 + i * math.pi / 2
        x, z = .062 * math.cos(a), .062 * math.sin(a)
        obs.append(cord([(x, .05, z), (x * 1.06, .16, z * 1.06), (x, .265, z)], .0055, "Brass", BRASS, 6, 3))
    for y in (.115, .205):
        obs.append(turned([(.062, -.004), (.068, 0), (.062, .004)], (0, y, 0), "Brass", BRASS, 24))
    obs.append(cord([(.032 * math.cos(t), .395 + .032 * math.sin(t), 0) for t in [math.tau * k / 14 for k in range(15)]], .005, "Brass", BRASS, 6, 0))
    obs.append(turned([(0, .068), (.05, .07), (.054, .1), (.054, .22), (.048, .25), (0, .252)], (0, 0, 0), "LampGlass", "ffd88a", 20, 0, .04))
    return obs


def bracket():
    """What a lantern hangs from on a wall behind it (-Z). The lantern's ring is at nought."""
    return [box(-.035, .035, -.16, .1, -.21, -.185, "Iron", IRON, .006), cord([(0, .05, -.19), (0, .09, -.1), (0, .07, 0), (0, .02, .01)], .011, "Iron", IRON, 7, 5),
            cord([(0, -.1, -.19), (0, -.02, -.14), (0, .07, -.08)], .009, "Iron", IRON, 6, 4)]


def compass():
    """Sarr's, in a lidded brass case, left open."""
    obs = [turned([(0, 0), (.042, 0), (.05, .005), (.05, .02), (.046, .022), (.044, .016), (0, .016)], (0, 0, 0), "Brass", BRASS, 28),
            turned([(0, 0), (.041, 0), (.041, .002), (0, .002)], (0, .0165, 0), "Cloth", "efe4c8", 24)]
    lid = turned([(0, 0), (.05, 0), (.05, .008), (.036, .013), (0, .015)], (0, 0, 0), "Brass", "dca745", 28)
    lid.matrix_world = Matrix.Translation(g(-.056, .07, 0)) @ Matrix.Rotation(math.radians(-104), 4, "Y")
    obs.append(lid)
    for s, c in ((1, "a8322a"), (-1, "3a3f4c")):
        obs.append(flat("Brass", [(0, .0195, .006), (s * .022, .0195, s * .024), (0, .0195, -.006)], [(0, 1, 2)], "Cloth", c, 0, .0012))
    obs.append(turned([(0, 0), (.004, 0), (.003, .003), (0, .004)], (0, .0195, 0), "Brass", BRASS, 8))
    obs.append(cord([(.05, .012, 0), (.07, .004, .02), (.1, .004, .0), (.13, .004, .03)], .003, "Brass", BRASS, 5, 4))
    return obs


def mug_and_letter():
    """Bram's mug, and the letter it stands on, still sealed."""
    obs = [box(-.125, .125, 0, .004, -.08, .08, "Cloth", "efe3c6", .001, .0008, 3, .25), ]
    obs.append(flat("Seal", [(-.115, .0048, -.075), (0, .0052, .015), (.115, .0048, -.075)], [(0, 1, 2)], "Cloth", "dccba6", 1, .0008))
    obs[-1].matrix_world = Matrix.Rotation(.25, 4, "Z")
    obs.append(turned([(0, 0), (.015, 0), (.017, .002), (.012, .004), (0, .0035)], (.045, .0055, .03), "Cloth", "a8322a", 14, .1))
    # White enamel, with a broad blue band and a blue lip.
    r, h, x, z = .05, .118, -.065, -.02
    cup = turned([(0, .001), (r * .93, .001), (r, .012), (r, .04), (r, .041), (r, .08), (r, .081), (r, h - .009), (r, h - .008), (r * 1.05, h), (r * .9, h - .002), (r * .88, .015), (0, .012)], (x, .0045, z), "Glaze", "f3eee2", 28, .005)
    blue, white = Vector(H("2a62a6")), Vector(H("f6f1e6"))
    kit.paint(cup, .06, 30, lambda p, n: tuple(blue if .0452 < p.z < .0848 or p.z > h + .003 else white), 3)
    c, s = math.cos(.9), math.sin(.9)
    ear = [(x + c * (r + .032 * math.sin(a)), .0045 + h * .52 + .036 * math.cos(a), z + s * (r + .032 * math.sin(a))) for a in [math.pi * i / 8 for i in range(9)]]
    return obs + [cup, cord(ear, .0075, "Glaze", "f3eee2", 7, 0)]


def red_book():
    """Wilf's, with a ribbon where he has got to."""
    return tome(0, 0, 0, .35, "b3261f", .17, .045) + [cord([(.02, .03, .1), (.03, .015, .13), (.035, .003, .15)], .0035, "Cloth", "e0b04a", 4, 3, .4)]


def table():
    obs = []
    for i in range(5):
        z = -.4 + .16 * i
        obs.append(box(-.62, .62, .7, .75 + R.uniform(-.002, .002), z + .002, z + .158, "Wood", ["9a6a42", "8c5d3a", "a67549"], .008, .003, 4))
    obs.append(box(-.52, .52, .6, .7, -.31, .31, "Wood", OAK, .012, .003, 3))
    for x in (-.52, .52):
        for z in (-.31, .31):
            obs.append(box(x - .05, x + .05, 0, .7, z - .05, z + .05, "Wood", OAK, .018, .005, 4))
            sx = 1 if x > 0 else -1
            obs.append(turned([(0, -.006), (.01, -.003), (.01, .003), (0, .006)], (x + sx * .052, .65, z), "Iron", IRON, 8))
        obs.append(box(x - .03, x + .03, .12, .19, -.3, .3, "Wood", OAK, .01))
    obs.append(box(-.52, .52, .125, .185, -.028, .028, "Wood", OAK, .01, .003, 3))
    for s in (-1, 1):
        obs.append(spar((s * .47, .18, 0), (s * .2, .62, 0), .05, .06, "Wood", OAK, .01))
    return obs


def table_things():
    """On the table, at nought: a jug, apples, a mug and a chart they argue over. All towards the
    stove, so there is room for a bowl at each of the three places and for Wilf's writing case."""
    obs = chart(.06, 0, -.19, .44, .30, -.08)
    jx, jz = .36, -.27
    obs.append(turned(inn.rounded([(0, 0), (.05, 0), (.06, .01), (.085, .08), (.075, .14), (.045, .18), (.055, .215), (.048, .215), (.038, .18), (0, .17)]), (jx, 0, jz), "Glaze", "b88a54", 24, .01))
    obs.append(cord([(jx + .045, .19, jz), (jx + .105, .17, jz), (jx + .1, .1, jz), (jx + .08, .08, jz)], .009, "Glaze", "a87a48", 7, 4))
    ax, az = -.31, -.26
    obs.append(turned([(0, 0), (.05, 0), (.055, .01), (.11, .06), (.115, .075), (.105, .07), (.05, .02), (0, .018)], (ax, 0, az), "Glaze", "dfe6e2", 26))
    for i, (x, z, y) in enumerate(((-.04, -.02, .05), (.03, -.03, .05), (0, .05, .05), (-.005, 0, .1))):
        r, x, z = .036, x + ax, z + az
        obs.append(turned([(0, .006), (r * .6, -r * .0), (r, r * .8), (r * .8, r * 1.5), (r * .3, r * 1.72), (0, r * 1.5)], (x, y, z), "Glaze", ["b3302a", "c43d2e", "a82a2a"], 14))
        obs.append(cord([(x, y + .05, z), (x + .006, y + .072, z)], .002, "Wood", "4a3020", 4, 0))
    return obs + inn.mug(-.13, .003, -.10, 2.2, ("8f9499", "6c7278"))


COAST = [[(-.4, .1), (-.3, .25), (-.16, .2), (-.1, .32), (.04, .26), (.02, .1), (-.12, .0), (-.2, -.08), (-.34, -.06), (-.4, .1)],
        [(.16, -.05), (.24, .08), (.36, .04), (.38, -.14), (.27, -.26), (.17, -.2), (.16, -.05)], [(-.24, -.28), (-.14, -.22), (-.06, -.3), (-.15, -.37), (-.24, -.28)]]


def chart(x, y, z, wide, deep, turn):
    """A sea chart lying flat, one corner lifting."""
    n, v, f = 14, [], []
    c, s = math.cos(turn), math.sin(turn)

    def put(a, b, lift):
        h = .03 * step(.3, .55, a) * step(.25, .55, b) + .016 * step(.3, .55, -a) * step(.2, .55, -b)
        u, w = a * wide, b * deep
        return (x + u * c - w * s, y + .002 + h + lift, z + u * s + w * c)
    for j in range(n + 1):
        for i in range(n + 1):
            v.append(g(*put(i / n - .5, j / n - .5, 0)))
    for j in range(n):
        for i in range(n):
            a = j * (n + 1) + i
            f.append((a, a + 1, a + n + 2, a + n + 1))
    ob = kit.thing("Cloth", v, f, M["Cloth"])
    k = ob.modifiers.new("t", "SOLIDIFY")
    k.thickness, k.offset = .002, 1
    kit.apply(ob)
    sea, land, rim = Vector(H("dccfa6")), Vector(H("c4a873")), Vector(H("c2a874"))

    def inside(a, b):
        hit = False
        for poly in COAST:
            for (x0, y0), (x1, y1) in zip(poly, poly[1:]):
                if (y0 > b) != (y1 > b) and a < (x1 - x0) * (b - y0) / (y1 - y0) + x0:
                    hit = not hit
        return hit

    def shade(p, nrm):
        q = Vector((p.x - x, -p.y - z))
        a, b = (q.x * c + q.y * s) / wide, (-q.x * s + q.y * c) / deep
        return tuple(land if inside(a, -b) else rim.lerp(sea, step(0, .1, .5 - max(abs(a), abs(b)))))
    obs = [kit.paint(ob, .1, 14, shade, 3)]
    for poly in COAST:
        obs.append(cord([put(a, -b, .0035) for a, b in poly], .0016, "Cloth", "6b4a35", 4, 2, .5))
    for a0, b0, a1, b1 in ((-.46, .44, .46, -.2), (-.46, -.44, .3, .46), (-.46, .36, .46, .3)):
        obs.append(cord([put(a0 + (a1 - a0) * t / 6, b0 + (b1 - b0) * t / 6, .003) for t in range(7)], .0008, "Cloth", "8a5a4a", 4, 0))
    return obs


def desk():
    """2.2 long, its middle at nought, drawers at both ends; the knees go in from +Z."""
    L, B, T = 1.1, .33, .76
    obs = []
    for i in range(3):
        z = -B - .02 + .23 * i
        obs.append(box(-L - .03, L + .03, T - .05, T + R.uniform(-.001, .001), z + .001, z + .229, "Wood", ["8c5d3a", "7f5334", "966440"], .009, .003, 6))
    for s in (-1, 1):
        a, b = sorted((s * (L - .02), s * (L - .46)))
        obs.append(box(a, b, .06, T - .05, -B + .02, B - .04, "Wood", OAK, .01, .003, 3))
        obs.append(box(a - .015, b + .015, 0, .08, -B, B - .02, "Wood", BROWN, .012, .003, 2))
        for k in range(3):
            y = .11 + k * .2
            obs.append(box(a + .035, b - .035, y, y + .18, B - .045, B - .02, "Wood", ["8c5d3a", "966440"], .01, .002, 2))
            obs.append(turned([(0, -.01), (.03, -.006), (.03, .0), (0, .006)], ((a + b) / 2, y + .1, B - .014), "Brass", BRASS, 12))
            obs.append(cord([((a + b) / 2 - .028, y + .1, B - .008), ((a + b) / 2, y + .068, B + .006), ((a + b) / 2 + .028, y + .1, B - .008)], .005, "Brass", BRASS, 6, 4))
    obs.append(box(-L + .44, L - .44, T - .15, T - .05, -B + .04, B - .06, "Wood", OAK, .01, .003, 3))
    obs.append(box(-L - .03, L + .03, T, T + .07, -B - .02, -B + .01, "Wood", OAK, .008, .002, 5))
    # One chest lives under it, pushed well back.
    for ob in chest(-.34, .34, -.27, .08, 0):
        obs.append(ob)
    return obs


def chair():
    """A captain's stool with a low back. It faces -Z, to the desk."""
    obs = [turned([(0, .41), (.2, .41), (.215, .425), (.215, .445), (.2, .46), (.12, .452), (0, .45)], (0, 0, 0), "Wood", OAK, 28, .01)]
    for i in range(4):
        a = math.pi / 4 + i * math.pi / 2
        c, s = math.cos(a), math.sin(a)
        obs.append(cord([(c * .13, .42, s * .13), (c * .17, .2, s * .17), (c * .2, 0, s * .2)], .021, "Wood", OAK, 9, 3))
        b = a + math.pi / 2
        obs.append(cord([(c * .172, .19, s * .172), (math.cos(b) * .172, .19, math.sin(b) * .172)], .012, "Wood", OAK, 7, 0))
    for k in range(5):
        a = math.radians(40 + 25 * k)
        obs.append(cord([(.17 * math.cos(a), .45, .17 * math.sin(a)), (.21 * math.cos(a), .72, .21 * math.sin(a) + .02)], .011, "Wood", OAK, 7, 0))
    obs.append(cord([(.235 * math.cos(math.radians(d)), .73 + .012 * math.sin(math.radians(d)), .215 * math.sin(math.radians(d)) + .02) for d in range(15, 166, 15)], .026, "Wood", OAK, 9, 3))
    return obs


def ledger(x, y, z, turn):
    """Open at the day, ruled and half written."""
    obs = [kit.block("Cloth", (.52, .34, .014), M["Cloth"], g(0, .007, 0), .004, .001, 2, 3)]
    tint(obs[0], "6d3326")
    for s in (-1, 1):
        n, v, f = 12, [], []
        for j in range(5):
            for i in range(n + 1):
                t = i / n
                v.append(g(s * (.004 + .245 * t), .016 + .034 * math.sin(math.pi * min(1, t * .9 + .12)) ** .7 * (1 - .55 * t), -.155 + .31 * j / 4))
        for j in range(4):
            for i in range(n):
                a = j * (n + 1) + i
                f.append((a, a + 1, a + n + 2, a + n + 1))
        ob = kit.thing("Cloth", v, f, M["Cloth"])
        if sum(p.normal.z for p in ob.data.polygons) < 0:
            ob.data.flip_normals()
        obs.append(tint(ob, "f3e8cd", .06))
        up = lambda t: .018 + .034 * math.sin(math.pi * min(1, t * .9 + .12)) ** .7 * (1 - .55 * t)  # noqa: E731
        for k in range(9 if s < 0 else 5):
            t0, t1 = .14, R.uniform(.6, .9)
            obs.append(cord([(s * (.004 + .245 * (t0 + (t1 - t0) * q / 6)), up(t0 + (t1 - t0) * q / 6), -.115 + k * .027) for q in range(7)], .0016, "Cloth", "4a3d3a", 4, 0, .5))
    m = Matrix.Translation(g(x, y, z)) @ Matrix.Rotation(-turn, 4, "Z")
    for ob in obs:
        ob.matrix_world = m @ ob.matrix_basis
    return obs


def armillary(x, y, z, r=.13):
    """Rings about a little painted world, in a cradle on a turned foot."""
    obs = [turned([(0, 0), (.085, 0), (.09, .012), (.07, .028), (.03, .04), (.018, .06), (.026, .08), (.016, .1), (.02, .12), (0, .12)], (x, y, z), "Wood", BROWN, 24)]
    c = Vector((x, y + .13 + r, z))

    def ring(radius, tilt, spin, thick=.006, wide=1.8, part=math.tau):
        m = Matrix.Rotation(spin, 3, "Y") @ Matrix.Rotation(tilt, 3, "X")
        n = 28
        pts = [c + m @ Vector((radius * math.cos(part * k / n), 0, radius * math.sin(part * k / n))) for k in range(n + 1)]
        return cord(pts, thick, "Brass", [BRASS, "dca745"], 6, 0, wide)
    obs += [ring(r, math.pi / 2, .2), ring(r * .96, .41, .2), ring(r * .92, math.pi / 2, 1.5), ring(r * .9, -.3, .2, .005)]
    obs.append(ring(r + .016, 0, 0, .007))
    half = [c + Vector((0, -(r + .016) * math.sin(t), (r + .016) * math.cos(t))) for t in [math.pi * k / 14 for k in range(15)]]
    obs.append(cord(half, .008, "Brass", BRASS, 6, 0))
    globe = turned([(.048 * math.cos(t), .048 * math.sin(t)) for t in [math.radians(d) for d in range(-90, 91, 15)]], tuple(c), "Glaze", "3f7391", 20)
    sea, land = Vector(H("3f7391")), Vector(H("d9c48e"))
    kit.paint(globe, .08, 20, lambda p, n: tuple(land if noise.noise(p * 38) > .12 else sea), 1)
    obs.append(globe)
    pole = Vector((.35, .94, 0)).normalized()
    obs.append(cord([c - pole * (r + .03), c + pole * (r + .04)], .0035, "Brass", BRASS, 6, 0))
    return obs


def desk_things():
    """On the desk, at its top: books under the armillary, the ledger, ink, a chart and dividers."""
    obs = tome(-.86, 0, -.1, .1, "2f5570", .24) + tome(-.85, .047, -.1, -.1, "5d4a2f", .22, .038)
    obs += armillary(-.85, .086, -.1, .115)
    obs += ledger(-.22, 0, .05, -.06)
    obs.append(turned([(0, 0), (.032, 0), (.036, .006), (.036, .035), (.02, .045), (.022, .055), (.015, .055), (0, .04)], (.13, 0, -.1), "Glass", "27323f", 18))
    quill = [(.13, .04, -.1), (.145, .11, -.11), (.175, .2, -.13), (.22, .28, -.15)]
    obs.append(cord(quill, .002, "Cloth", "e9dfc8", 5, 4))
    v = []
    for k in range(8):
        t = k / 7
        p = Vector(quill[1]).lerp(Vector(quill[3]), t) + Vector((-.012 * math.sin(math.pi * t), .0, 0))
        w = .022 * math.sin(math.pi * min(1, t * .8 + .18))
        v += [tuple(p + Vector((-w, w * .6, 0))), tuple(p + Vector((w, -w * .6, 0)))]
    obs.append(flat("Feather", v, [(k * 2, k * 2 + 1, k * 2 + 3, k * 2 + 2) for k in range(7)], "Cloth", "f4eddd", 0, .0015))
    obs += chart(.64, 0, .02, .62, .46, .05)
    top = (.66, .016, -.02)
    for s, a in ((1, .5), (-1, -.15)):
        end = (top[0] + .17 * math.sin(a) * 1.0, .008, top[2] + .17 * math.cos(a))
        obs.append(cord([top, tuple(Vector(top).lerp(Vector(end), .6)), end], .0045, "Brass", BRASS, 6, 3))
    obs.append(turned([(0, -.005), (.012, -.003), (.012, .005), (0, .008)], top, "Brass", "e0ae4e", 12))
    return obs


def chart_bucket():
    """Rolled charts standing in a cut-down cask."""
    obs = cask(0, 0, 0, .15, .36)
    for i, (x, z, lean) in enumerate(((-.05, -.03, -.12), (.05, -.04, .1), (.0, .06, .03), (.07, .04, .2), (-.06, .05, -.2))):
        tall = R.uniform(.56, .74)
        t = (x + lean * .4, tall, z + R.uniform(-.06, .06))
        obs.append(cord([(x * .8, .1, z * .8), t], .024, "Cloth", ["efe2c2", "e4d3ac", "f4ead2"], 12, 0))
        q = Vector((x * .8, .1, z * .8)).lerp(Vector(t), .8)
        d = (Vector(t) - Vector((x * .8, .1, z * .8))).normalized() * .012
        obs.append(cord([tuple(q - d), tuple(q + d)], .0258, "Cloth", ["8e3029", "2f5570"], 12, 0))
    return obs


def stove():
    """A pot-bellied iron stove on its stones at nought, its pipe bent over to the chimney."""
    obs = []
    for i in range(9):
        a = math.tau * i / 9
        r = .46
        obs.append(boulder(r * math.cos(a), -.0, r * math.sin(a), .36, .1, .36, GREY, .2, 2, .02, R.uniform(0, 1)))
    obs.append(turned([(0, .0), (.5, .0), (.48, .045), (0, .05)], (0, 0, 0), "Stone", "8d8582", 24, .02))
    for i in range(4):
        a = math.pi / 4 + i * math.pi / 2
        obs.append(cord([(.2 * math.cos(a), .24, .2 * math.sin(a)), (.27 * math.cos(a), .15, .27 * math.sin(a)), (.25 * math.cos(a), .05, .25 * math.sin(a))], .026, "Iron", "2e2c33", 8, 4))
    dark = "35333b"
    body = turned([(0, .22), (.24, .22), (.27, .25), (.27, .3), (.245, .32), (.26, .45), (.262, .58), (.245, .72), (.27, .735), (.29, .75), (.29, .78), (.2, .8), (0, .8)], (0, 0, 0), "Iron", dark, 36)
    # The mouth, cut out of its front, with the fire behind.
    bm = bmesh.new()
    bm.from_mesh(body.data)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if -f.calc_center_median().y > .17 and abs(f.calc_center_median().x) < .12 and .34 < f.calc_center_median().z < .7], context="FACES")
    bm.to_mesh(body.data)
    bm.free()
    obs.append(body)
    for x in (-.135, .135):
        obs.append(box(x - .02, x + .02, .33, .69, .215, .265, "Iron", dark, .006))
    for y in (.345, .675):
        obs.append(box(-.155, .155, y - .02, y + .02, .225, .27, "Iron", dark, .006))
    for x in (-.065, 0, .065):
        obs.append(box(x - .006, x + .006, .36, .66, .238, .25, "Iron", dark, .002, 0, 0))
    obs.append(box(-.13, .13, .5, .512, .238, .25, "Iron", dark, .002, 0, 0))
    obs.append(box(-.2, .2, .29, .31, .2, .36, "Iron", dark, .008))
    obs.append(turned([(.0, -.015), (.018, -.008), (.018, .01), (0, .02)], (.155, .51, .285), "Brass", BRASS, 10))
    for i in range(12):
        a, r = R.uniform(0, 6.28), .13 * math.sqrt(R.random())
        obs.append(boulder(r * math.cos(a), .36 + .05 * R.random(), .04 + r * math.sin(a), .08, .07, .08, ["ff7a22", "ff9a3a", "e24a14"], .4, 1, .008, 0, "Ember"))
    obs += inn.burning_log((-.12, .42, .06), (.11, .45, .0), .035) + inn.burning_log((.1, .43, .1), (-.06, .49, -.03), .03)
    obs.append(turned([(.24, 0), (.25, .005), (.25, .38), (.24, .4)], (0, .33, -.0), "Char", "1c1210", 20))
    bm = bmesh.new()
    bm.from_mesh(obs[-1].data)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if -f.calc_center_median().y > .1], context="FACES")
    bm.to_mesh(obs[-1].data)
    bm.free()
    path = [(0, .78, -.05), (0, 1.6, -.05), (0, 2.5, -.05), (0, 2.78, .0), (0, 2.98, .2), (0, 3.12, .5), (0, 3.24, .8), (0, 3.42, .95), (0, 3.7, .95), (0, 4.0, .95)]
    obs.append(cord(path, .075, "Iron", "302e35", 14, 4))
    # Boxed in where it goes through the boards: a plank frame, an iron plate and a collar.
    rise = (TOP - EAVE) / (DEEP / 2 + OVER)
    y = roof_y(-.5, -3.97) + dip(-.5, -3.97) - .1
    for half, thick, low, stuff, c in ((.33, .05, .03, "Wood", BROWN), (.22, .03, .06, "Iron", "3a3840")):
        obs.append(spar((0, y - low - half * rise, .95 - half), (0, y - low + half * rise, .95 + half), half * 2, thick, stuff, c, .01, .002, 3))
    obs.append(turned([(.074, -.16), (.1, -.15), (.115, -.05), (.14, .04), (.074, .05)], (0, y - .03, .95), "Iron", dark, 20))
    for y in (.82, 1.55, 2.35):
        obs.append(turned([(.074, -.025), (.088, -.018), (.088, .018), (.074, .025)], (0, y, -.05), "Iron", dark, 18))
    obs.append(box(-.09, .09, 1.2, 1.21, -.06, -.04, "Iron", dark, .002, 0, 0))
    return obs


def kettle():
    """Pewter, standing at nought."""
    grey = "7d828a"
    obs = [turned([(0, 0), (.095, 0), (.115, .02), (.118, .06), (.1, .11), (.065, .14), (.06, .15), (.05, .152), (.02, .165), (.012, .17), (.016, .185), (0, .19)], (0, 0, 0), "Steel", grey, 28)]
    ob = kit.sweep("Steel", kit.curve([g(.1, .05, 0), g(.15, .08, 0), g(.17, .13, 0), g(.2, .15, 0)], 4), [.024, .023, .022, .021, .02, .019, .018, .017, .016, .015, .014, .013, .013], M["Steel"], 10)
    obs.append(tint(ob, grey))
    obs.append(cord([(.06 * s, .13 + .11 * math.sin(t), 0) for s, t in [(math.cos(q) * 1.15, q) for q in [math.pi * k / 10 for k in range(11)]]], .007, "Steel", "5d6169", 7, 2))
    return obs


def log_box():
    obs = []
    for x in (-.2, .2):
        for y in (.0, .11):
            obs.append(box(x - .012, x + .012, y, y + .1, -.16, .16, "Wood", OAK, .006, .003, 2))
    for z in (-.16, .16):
        for y in (.0, .11):
            obs.append(box(-.21, .21, y, y + .1, z - .012, z + .012, "Wood", OAK, .006, .003, 2))
    obs.append(box(-.2, .2, 0, .02, -.16, .16, "Wood", BROWN, .002, 0, 0))
    for i, (x, y) in enumerate(((-.12, .07), (0, .075), (.12, .07), (-.06, .17), (.07, .175), (.0, .26))):
        r = R.uniform(.046, .056)
        log = kit.sweep("Wood", [g(x, y, -.14 - R.uniform(0, .03)), g(x + .005, y, 0), g(x, y, .14 + R.uniform(0, .04))], r, M["Wood"], 12, 1, .2, i)
        bark, pale = Vector(H("6a4a34")), Vector(H("dbb27a"))
        obs.append(kit.paint(log, .2, 14, lambda p, n: tuple(pale if abs(n.y) > .7 else bark), i))
    return obs


def rug(wide, deep, stripes=True, seed=3):
    """Flat woven, grey with blue at the ends, and a fringe."""
    n, m, v, f = 30, 16, [], []
    for j in range(m + 1):
        for i in range(n + 1):
            x, z = (i / n - .5) * wide, (j / m - .5) * deep
            v.append(g(x, .009 + .004 * noise.noise(Vector((x * 3, z * 3, seed))), z + .006 * noise.noise(Vector((x * 2, seed, 1)))))
    for j in range(m):
        for i in range(n):
            a = j * (n + 1) + i
            f.append((a, a + 1, a + n + 2, a + n + 1))
    ob = kit.thing("Cloth", v, f, M["Cloth"])
    k = ob.modifiers.new("t", "SOLIDIFY")
    k.thickness, k.offset = .01, -1
    kit.apply(ob)
    kit.tidy(ob)
    grey, blue = Vector(H("c3b8a8")), Vector(H("4a6c92"))
    obs = [kit.paint(ob, .16, 24, lambda p, nrm: tuple(blue if any(a < abs(p.x) / (wide / 2) < b for a, b in ((.56, .64), (.7, .84), (.9, .94))) else grey), seed)]
    for s in (-1, 1):
        for k in range(round(deep / .028)):
            z = -deep / 2 + .014 + k * .028
            obs.append(cord([(s * wide / 2, .006, z), (s * (wide / 2 + .045), .004, z + R.uniform(-.008, .008))], .004, "Cloth", "d8cebd", 4, 0))
    return obs


# ------------------------------------------------------------------ out of doors

SOCKS = 1.65


def sock(x, y, band, colour, long=.38):
    """Pegged by its cuff, its toe towards +X. What hangs below the line can blow."""
    spots = [(g(x, y - .04 - long * .62 * k / 7, 0), .05 - .004 * (k > 4)) for k in range(8)]
    heel = y - .04 - long * .66
    spots += [(g(x + .012 + .0155 * k, heel - .03 - .004 * k, 0), .046 - .0015 * k) for k in range(7)]
    ob = kit.balls("Cloth", spots, M["Cloth"], .009, 4, .7)
    for v in ob.data.vertices:
        v.co.y *= .55
    c, pale = Vector(H(colour)), Vector(H("f1e7d2"))

    def shade(p, n):
        h = y - p.z
        rib = .93 + .07 * math.sin(p.x * 260)
        if band and (.045 < h < .065 or .085 < h < .105):
            return tuple(Vector(H(band)) * rib)
        if p.x > x + .09 or h < .025:
            return tuple((pale if colour != "efe4cd" else Vector(H("e0d2b4"))) * rib)
        return tuple(c * rib)
    kit.paint(ob, .1, 30, shade, 2)
    for v in ob.data.vertices:  # big thick ones, for sea boots
        v.co = Vector((x + (v.co.x - x) * SOCKS, v.co.y * SOCKS * .8, y + (v.co.z - y) * SOCKS))
    hang(ob, y)
    return ob


def hang(ob, y):
    """Tells the shader how far below what holds it each corner is."""
    deep = ob.data.uv_layers["Deep"]
    for loop in ob.data.loops:
        deep.data[loop.index].uv = (deep.data[loop.index].uv[0], max(0, y - ob.data.vertices[loop.vertex_index].co.z))


def washing():
    """A post at nought, a line along X to the wall's hook, and somebody's socks."""
    L, top = 1.95, 1.72
    obs = [turned([(0, -.4), (.05, -.4), (.052, 1), (.045, top + .1), (.03, top + .14), (0, top + .15)], (0, 0, 0), "Wood", OAK, 12, .06),
            turned([(.05, -.02), (.062, 0), (.05, .02)], (0, top, 0), "Rope", "cbb07c", 12)]
    at = lambda t: (L * t, top - .11 * math.sin(math.pi * t) + .0 * t, 0)  # noqa: E731
    obs.append(cord([at(k / 12) for k in range(13)], .006, "Rope", "d9c08c", 6, 2))
    for t, band, c in ((.14, "a8322a", "efe4cd"), (.4, "", NAVY), (.66, "", "e6d9bd")):
        x, y, _ = at(t)
        obs.append(sock(x, y, band, c))
        for d in (-.05, .05):
            obs.append(box(x + d - .011, x + d + .011, y - .085, y + .045, -.02, .02, "WoodPale", "d2a468", .003, 0, 0))
    return obs


def flag():
    """A dark blue banner that flies from X nought, its picture laid across it."""
    n, m, L, B = 40, 18, 2.8, 1.7
    v, f = [], []
    for j in range(m + 1):
        for i in range(n + 1):
            v.append(g(L * i / n, -B * j / m, 0))
    for j in range(m):
        for i in range(n):
            a = j * (n + 1) + i
            f.append((a, a + n + 1, a + n + 2, a + 1))
    me = bpy.data.meshes.new("Flag")
    me.from_pydata(v, [], f)
    uv = me.uv_layers.new(name="UVMap")
    for loop in me.loops:
        k = loop.vertex_index
        uv.data[loop.index].uv = (k % (n + 1) / n, 1 - k // (n + 1) / m)
    me.materials.append(M["Banner"])
    ob = bpy.data.objects.new("Flag", me)
    bpy.context.scene.collection.objects.link(ob)
    me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    for d in me.color_attributes["Col"].data:
        d.color = (1, 1, 1, 1)
    return [ob]


def hollyhock(x, z, tall, colours, seed):
    L = kit.rng(seed)
    y = ground(x, z) - .03
    lean = L.uniform(-.05, .05)
    obs = [cord([(x, y, z), (x + lean * .5, y + tall * .5, z), (x + lean, y + tall, z)], .012, "Leaf", "5f7d3a", 6, 4)]
    for i in range(8):
        a = i * 2.4 + seed
        obs.append(leaf((x, y + .1 + .05 * i, z), a, .3 - .018 * i, L.uniform(.1, .5)))
    n = 13
    for i in range(n):
        t = .36 + .6 * i / n
        a = i * 2.1 + seed if i % 3 else math.pi / 2 + L.uniform(-.5, .5)
        r = .085 * (1.1 - .75 * (t - .36) / .6)
        c = Vector((x + lean * t + math.cos(a) * r * .7, y + tall * t, z + math.sin(a) * r * .7))
        d = Vector((math.cos(a), .25, math.sin(a))).normalized()
        side = d.cross(Vector((0, 1, 0))).normalized()
        up = side.cross(d)
        v, f = [tuple(c)], []
        k = 15
        for q in range(k):
            b = math.tau * q / k
            p = c + (side * math.cos(b) + up * math.sin(b)) * r * (1 + .1 * math.sin(b * 5)) + d * r * (.38 + .06 * math.sin(b * 5 + 1))
            v.append(tuple(p))
        f = [(0, 1 + q, 1 + (q + 1) % k) for q in range(k)]
        ob = kit.thing("Leaf", [g(*p) for p in v], f, M["Leaf"])
        mod = ob.modifiers.new("t", "SOLIDIFY")
        mod.thickness = .003
        kit.apply(ob)
        col = Vector(H(L.choice(colours)))
        heart = g(*c)
        obs.append(kit.paint(ob, .1, 20, lambda p, nrm, col=col, heart=heart, r=r: tuple(col * (.45 + .75 * min(1, (p - heart).length / r))), i))
        obs.append(turned([(0, -.008), (.01, 0), (0, .01)], tuple(c + d * .018), "Leaf", "f0cf62", 6))
    for i in range(5):
        t = .95 + .012 * i
        obs.append(turned([(0, -.012), (.014, 0), (0, .016)], (x + lean * t + .012 * math.cos(i * 2), y + tall * t, z + .012 * math.sin(i * 2)), "Leaf", "7a9a4a", 7))
    return obs


def cabbage(x, z, r, seed):
    L = kit.rng(seed)
    y = ground(x, z) + .02
    obs = [turned([(0, 0), (r * .42, r * .1), (r * .5, r * .4), (r * .34, r * .72), (0, r * .8)], (x, y, z), "Leaf", "b5d3a4", 16, .08)]
    for ring, count, rise in ((.5, 6, 1.1), (.85, 8, .5)):
        for i in range(count):
            a = math.tau * (i + ring) / count + L.uniform(-.15, .15)
            n, v, f = 6, [], []
            for j in range(n + 1):
                t = j / n
                w = r * .55 * ring ** .4 * math.sin(math.pi * min(1, t * .72 + .2)) ** .7
                d = r * (.12 + ring * 1.0 * t)
                h = r * (.05 + rise * .72 * t ** .8 - .42 * t ** 3)
                for s in (-1, -.5, 0, .5, 1):
                    frill = .05 * r * math.sin(t * 9 + s * 5 + i) * abs(s)
                    lift = h + r * .22 * s * s * (1 - t * .5) + frill
                    v.append(g(x + math.cos(a) * d - math.sin(a) * w * s, y + lift, z + math.sin(a) * d + math.cos(a) * w * s))
            for j in range(n):
                for s in range(4):
                    q = j * 5 + s
                    f.append((q, q + 1, q + 6, q + 5))
            ob = kit.thing("Leaf", v, f, M["Leaf"])
            mod = ob.modifiers.new("t", "SOLIDIFY")
            mod.thickness = .004
            kit.apply(ob)
            kit.tidy(ob)
            obs.append(tint(ob, ["6fa37c", "7fb08a", "5f9472"], .22, 16))
    return obs


def beans(x0, x1, z):
    """Runner beans up a frame of sticks tied with string."""
    obs, top = [], 1.25
    n = 5
    for i in range(n):
        x = x0 + (x1 - x0) * i / (n - 1)
        y = ground(x, z)
        for s in (-.13, .13):
            obs.append(cord([(x, y - .1, z + s * 1.4), (x - s * .1, y + top, z - s * .25)], .011, "Wood", ["a37a4c", "8f6a42"], 6, 0))
        for k in range(15):
            t = R.uniform(.08, .95)
            s = R.choice((-1, 1)) * .13 * 1.4
            px, py, pz = x + R.uniform(-.05, .05), y + top * t, z + s * (1 - t)
            obs.append(leaf((px, py, pz), R.uniform(0, 6.3), R.uniform(.1, .16), R.uniform(-.3, .6)))
            if k % 4 == 0:
                obs.append(cord([(px, py, pz + .03), (px + .005, py - .08, pz + .045), (px + .012, py - .15, pz + .04)], .0075, "Leaf", "86ad4a", 5, 3, .6))
            if k % 4 == 1:
                obs.append(turned([(0, -.014), (.018, 0), (.01, .016), (0, .018)], (px, py, pz + .03), "Leaf", ["e2552f", "ee7a3a"], 8))
    y = (ground(x0, z) + ground(x1, z)) / 2 + top - .04
    obs.append(cord([(x0 - .14, y, z), (x1 + .14, y, z)], .013, "Wood", "a37a4c", 6, 0))
    for i in range(n):
        x = x0 + (x1 - x0) * i / (n - 1)
        obs.append(turned([(.016, -.02), (.024, 0), (.016, .02)], (x, y, z), "Rope", "d9c08c", 8))
    return obs


WHITE = ["fbf6e6", "f4edd2", "fffbf0"]


def garden():
    """What grows in the bed under the big window."""
    obs = []
    for x, z, tall, c in ((-3.0, .42, 1.65, ["d8463a", "e2604a"]), (-2.55, .5, 1.95, ["cf3a34", "dc5040"]), (-2.25, .4, 1.45, ["e88a5a", "e2704a"]), (-3.45, .5, 1.3, ["e88a5a", "efa070"])):
        obs += hollyhock(x, z, tall, c, round(x * 10) + 60)
    pink, inn.PINK[:] = list(inn.PINK), WHITE
    for i, (x, z, r) in enumerate(((-2.5, .95, .13), (-2.28, 1.05, .12), (-2.42, 1.16, .11), (-2.1, .9, .13), (-2.66, 1.1, .11))):
        y = ground(x, z)
        obs.append(cord([(x, y - .02, z), (x, y + .24 + .05 * (i % 2), z)], .008, "Leaf", "4c6b2c", 5, 0))
        obs.append(bloom((x, y + .3 + .06 * (i % 2), z), r, i))
        for k in range(5):
            obs.append(leaf((x, y + .14, z), k * 1.26 + i, .2, .35))
    inn.PINK[:] = pink
    for i in range(34):
        x, z = -1.72 + R.uniform(-.2, .24), .82 + R.uniform(-.2, .24)
        y, tall = ground(x, z), R.uniform(.34, .52)
        dx, dz = (x + 1.7) * .5, (z - .84) * .5
        obs.append(cord([(x, y - .02, z), (x + dx, y + tall, z + dz)], .004, "Leaf", "7d9468", 4, 0))
        obs.append(cord([(x + dx * .72, y + tall * .72, z + dz * .72), (x + dx * 1.05, y + tall * 1.05, z + dz * 1.05)], .012, "Leaf", ["7a68b8", "8d78c8", "6a58a8"], 5, 0))
    obs += beans(-1.3, -.45, .62)
    for i, (x, z, r) in enumerate(((-1.28, 1.28, .19), (-.84, 1.34, .2), (-.42, 1.26, .17), (-3.3, 1.2, .18))):
        obs += cabbage(x, z, r, i + 4)
    # Dug earth under it all.
    n, m, v, f = 24, 10, [], []
    for j in range(m + 1):
        for i in range(n + 1):
            x, z = -3.85 + 3.7 * i / n, .1 + 1.5 * j / m
            edge = min(i, n - i, j, m - j)
            v.append(g(x, ground(x, z) + (-.05 if edge == 0 else .045 + .03 * noise.noise(Vector((x * 4, z * 4, 1)))), z))
    for j in range(m):
        for i in range(n):
            a = j * (n + 1) + i
            f.append((a, a + n + 1, a + n + 2, a + 1))
    earth = kit.thing("Stone", v, f, M["Stone"])
    if sum(p.normal.z for p in earth.data.polygons) < 0:
        earth.data.flip_normals()
    obs.append(kit.paint(earth, .3, 7, lambda p, nrm: H("6a4b36"), 2))
    return obs


GARDEN = [(-4.05, .35), (-4.1, 1.1), (-3.75, 1.72), (-2.9, 1.9), (-2.0, 1.92), (-1.1, 1.88)]


def slabs():
    """Flat stones from the spur to the door, and across to the foot of the deck's stair."""
    obs = []
    for i, (x, z, w, d) in enumerate(((1.15, 1.72, 1.15, .74), (2.1, 1.5, .78, .62), (2.0, 2.2, .7, .55), (2.95, 1.62, .86, .7), (3.75, 1.3, .66, .56), (3.7, 1.98, .8, .6),
            (4.5, 1.12, .8, .6), (5.25, .98, .82, .62), (4.62, 1.82, .78, .62), (5.5, 1.72, .9, .66), (6.4, 1.5, .76, .58), (6.35, 2.2, .7, .5), (7.25, 1.82, .84, .62), (8.1, 1.6, .7, .54), (8.1, 2.25, .74, .5), (9.0, 1.95, .86, .6))):
        # Each lies to the slope it is let into.
        ob = boulder(0, 0, 0, w, .15, d, GREY, .16, 3, .02, R.uniform(-.3, .3))
        ob.data.transform(ob.matrix_basis)
        ob.matrix_basis = Matrix.Identity(4)
        h = ground(x, z)
        for v in ob.data.vertices:
            v.co.z += ground(x + v.co.x, z - v.co.y) - h
        ob.location = g(x, h - .035, z)
        obs.append(ob)
    return obs


def garden_wall():
    """Dry stone, knee high, round the bed, ending at a little gate."""
    obs = []
    pts = kit.curve([Vector((x, 0, z)) for x, z in GARDEN], 12)
    run, far = [0.0], 0.0
    for a, b in zip(pts, pts[1:]):
        far += (b - a).length
        run.append(far)

    def along(d):
        for i in range(len(pts) - 1):
            if run[i + 1] >= d:
                t = (d - run[i]) / max(1e-6, run[i + 1] - run[i])
                p = pts[i].lerp(pts[i + 1], t)
                w = pts[i + 1] - pts[i]
                return p.x, p.z, math.atan2(-w.z, w.x)
        w = pts[-1] - pts[-2]
        return pts[-1].x, pts[-1].z, math.atan2(-w.z, w.x)
    for row in range(3):
        d = -R.uniform(0, .2)
        while d < far:
            w = R.uniform(.24, .44)
            x, z, a = along(max(0, min(far, d + w / 2)))
            tall = (.22, .2, .17)[row]
            y = ground(x, z) - .05 + (.1, .28, .45)[row]
            obs.append(boulder(x + R.uniform(-.02, .02), y, z + R.uniform(-.02, .02), w * 1.04, tall * 1.08, .4 - .05 * row, DARK + GREY, .26, 2, .03, a + R.uniform(-.06, .06)))
            d += w
    for x, z in ((-1.0, 1.85), (-.02, 1.6)):
        y = ground(x, z)
        obs.append(turned([(0, -.3), (.055, -.3), (.058, .5), (.05, .82), (.03, .87), (0, .88)], (x, y, z), "Wood", OAK, 12, .07))
        for h in (.2, .62):
            obs.append(turned([(.055, -.03), (.072, -.01), (.072, .01), (.055, .03)], (x, y + h, z), "Rope", "cbb07c", 12))
    for k in range(3):
        x, z = -.02, 1.32 - .42 * k
        obs.append(boulder(x, ground(x, z) + .1, z, .34, .34, .44, DARK + GREY, .26, 2, .03, .1 * k))
    # The gate, swung in off its post.
    a = math.radians(38)
    hx, hz = -.07, 1.58
    c, s = math.cos(a), math.sin(a)
    y = ground(hx, hz) + .06
    for h in (.14, .52):
        obs.append(spar((hx, y + h, hz), (hx - .86 * c, y + h, hz - .86 * s), .03, .06, "Wood", OAK, .008))
    for k in range(5):
        t = .06 + .78 * k / 4
        obs.append(cord([(hx - t * c, y, hz - t * s), (hx - t * c, y + .68 + .03 * (k % 2), hz - t * s)], .02, "Wood", OAK, 8, 0))
    obs.append(spar((hx - .05 * c, y + .14, hz - .05 * s), (hx - .82 * c, y + .52, hz - .82 * s), .024, .05, "Wood", OAK, .008))
    return obs


def butt():
    return cask(0, 0, 0, .27, .68) + [turned([(0, 0), (.21, 0), (.21, .004), (0, .004)], (0, .655, 0), "Glass", "34566a", 24)]


CHALK = "f3efe2"


def wall_chart():
    """The same waters as the table's, hung up between two battens: it lies flat, its top towards -Z."""
    obs = chart(0, .006, 0, .78, .56, 0)
    for z in (-.285, .285):
        obs.append(box(-.42, .42, .0, .026, z - .016, z + .016, "Wood", BROWN, .006, .002, 4))
        for x in (-.42, .42):
            obs.append(turned([(0, -.02), (.018, -.016), (.022, 0), (.018, .016), (0, .02)], (x, .013, z), "Wood", BROWN, 10))
    obs.append(cord([(-.36, .016, -.29), (-.02, .016, -.43), (0, .016, -.437), (.02, .016, -.43), (.36, .016, -.29)], .005, "Cloth", "c9b184", 6, 0))
    obs.append(turned([(0, 0), (.012, .002), (.012, .03), (0, .034)], (0, 0, -.43), "Iron", IRON, 8))
    return obs


def lifebuoy():
    """Canvas over cork, its red gone soft with weather, and a grab line round it. It lies flat, and hangs by +Y out."""
    ring = lambda a, r, y=.055: (r * math.sin(a), y, r * math.cos(a))  # noqa: E731
    obs = [cord([ring(math.tau * k / 48, .25) for k in range(49)], .064, "Cloth", ["efe3c8", "e6d7b6"], 16, 0)]
    for q in range(4):
        mid = math.tau * (q + .5) / 4
        obs.append(cord([ring(mid + .30 * (k / 8 - .5) * 2, .25) for k in range(9)], .0665, "Cloth", ["a4442f", "99402c"], 16, 0))
        for side in (-1, 1):
            e = mid + side * .30
            obs.append(cord([ring(e - .02, .25), ring(e + .02, .25)], .071, "Cloth", "cbb58b", 16, 0))
        over = [ring(mid + math.tau / 4 * k / 8, .325 - .012 * abs(math.sin(math.pi * k / 8)), .06) for k in range(9)]
        obs.append(cord(over, .009, "Cloth", "c9b184", 7, 0))
    return obs


def harbour_slate():
    """The harbour's slate, for the wall by the arch: its back at nought, facing +Z. Boats out and in, in
    fives, and a stick of chalk on the ledge."""
    obs = [box(-.27, .27, -.38, .38, .012, .03, "Stone", "3b4450", .004, .002, 5)]
    for x in (-.29, .29):
        obs.append(box(x - .03, x + .03, -.43, .43, 0, .045, "Wood", OAK, .008, .003, 5))
    for y in (-.4, .4):
        obs.append(box(-.26, .26, y - .03, y + .03, 0, .045, "Wood", OAK, .008, .003, 4))
    obs.append(box(-.25, .25, -.44, -.42, .03, .09, "Wood", OAK, .006, .002, 3))
    obs.append(cord([(.06, -.41, .065), (.13, -.41, .07)], .008, "Cloth", CHALK, 7, 0))
    for y, groups in ((-.17, (5, 4)), (-.3, (5, 3))):
        for g_, many in enumerate(groups):
            for k in range(min(many, 4)):
                x = -.19 + g_ * .2 + k * .034
                obs.append(cord([(x, y - .038, .031), (x + .006, y + .038, .031)], .0045, "Cloth", CHALK, 5, 0))
            if many == 5:
                x = -.205 + g_ * .2
                obs.append(cord([(x, y - .028, .0315), (x + .13, y + .028, .0315)], .0045, "Cloth", CHALK, 5, 0))
    return obs


def slate_arch():
    """What the Watch has chalked on it since: the white arch, with the sea under it."""
    foot, spring = -.03, .1
    obs = []
    for wide, thick in ((.15, .012), (.105, .0065)):
        bow = [(wide * math.cos(t), spring + wide * math.sin(t), .032) for t in [math.pi * k / 16 for k in range(17)]]
        obs.append(cord([(wide, foot, .032)] + bow + [(-wide, foot, .032)], thick, "Cloth", CHALK, 6, 0))
    for y, reach in ((-.055, .2), (-.085, .13)):
        obs.append(cord([(-reach + reach * k / 8, y + .009 * math.sin(k * 1.6), .032) for k in range(17)], .0055, "Cloth", CHALK, 5, 0))
    return obs


PARTS = {"walls": (walls, .5), "roof": (roof, .3), "room": (room, .5), "deck": (deck, .4), "glass": (glass, 0), "door": (door, 0),
        "cabin": (cabin, .5), "inner_walls": (inner_walls, .35), "inner_door": (inner_door, 0), "cabin_desk": (cabin_desk, .2), "letters": (letters, .04), "sea_chest": (lambda: chest(-.4, .4, -.24, .24, 0), .1),
        "fittings": (fittings, .2), "coats": (coats, .15), "boots": (boots, .1), "bunk": (bunk, .25), 
        **{"blanket_" + who: (sleeping(who), 0) for who in ("sarr", "bram", "wilf")}, "side_table": (side_table, .2), "lantern": (lantern, 0), "bracket": (bracket, 0), "compass": (compass, 0),
        "mug_and_letter": (mug_and_letter, .05), "red_book": (red_book, .05), "table": (table, .3), "table_things": (table_things, .08),
        "stool": (inn.stool, .2), "desk": (desk, .3), "chair": (chair, .2), "desk_things": (desk_things, .08), "chart_bucket": (chart_bucket, .1),
        "stove": (stove, .2), "kettle": (kettle, 0), "log_box": (log_box, .12), "rug": (lambda: rug(.95, .62), 0), "door_rug": (lambda: rug(1.5, .8, seed=8), 0),
        "washing": (washing, 0), "flag": (flag, 0), "garden": (garden, .25), "garden_wall": (garden_wall, .25), "slabs": (slabs, .2), "slate": (harbour_slate, 0), "wall_chart": (wall_chart, .04), "lifebuoy": (lifebuoy, .05), "slate_arch": (slate_arch, 0), "butt": (butt, .15)}


def main():
    os.makedirs(OUT, exist_ok=True)
    for part, (build, corners) in PARTS.items():
        if ONLY and part not in ONLY:
            continue
        kit.clear()
        inn.mats()
        for name, colour, rough, metal in [("Hide", "6b4029", .8, 0), ("Steel", "7d828a", .5, .4), ("LampGlass", "ffd88a", .4, 0), ("Banner", "17365a", .95, 0)]:
            M[name] = kit.coat(name, H(colour), rough, metal)
        R.seed(part)
        whole = kit.joined(part.title().replace("_", ""), build())
        if corners:
            kit.shade_corners(corners, .65, 12)
        if hasattr(build, "keys"):
            build.keys(whole)
        kit.save(os.path.join(OUT, part + ".glb"))
        whole.data.calc_loop_triangles()
        print("BUILT", part, len(whole.data.vertices), "corners", len(whole.data.loop_triangles), "triangles", flush=True)


main()
