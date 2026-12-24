"""Build the reimagined Salt and Ember, plank by plank.

Blender 4.4: blender -b -t 4 -P tools/ship/make_salt_and_ember.py

Everything below is in the ship's own space, as in Godot: metres, x starboard,
y up from the water, the bow at -z. The rooms, decks and stairs sit exactly on
the blocks of scenes/workshop/ship_hearth_walkthrough.tscn, which stay the
collision. Every face takes the board nearest its own width from the timber sheet
(tools/ship/paint_sheets.py), at its real size, so no grain is ever stretched.

She is two ships in one: the ghost found in the fog and the ship she was. Most
timbers serve both, and their paint decides which you see. Where they differ (a
sprung plank, a torn sail, weed) the piece is in a mesh whose name ends in Ghost
or Kept, and scripts/ship/ship_state.gd shows the right ones.

What hangs, billows or trails carries how in a second set of UVs (Part.sway), and
the paint's shader moves it as she rolls.
"""
from math import atan2, cos, hypot, pi, sin, sqrt, tau
from pathlib import Path
from random import Random

import bpy
import bmesh
import numpy as np
from mathutils import Vector as V

OUT = Path(__file__).resolve().parents[2] / "assets/placeholder/ship"
FLOOR, GALLERY, MAIN, HELM, FORE = 1.0, 3.9, 6.6, 9.3, 3.6
BOW, STERN = -15.5, 12.0
rng = Random(41)
dice = Random(17)
chip = Random(5)


# --- paint -----------------------------------------------------------------
# Only names here. The carving and brushwork are in tools/ship/paint_sheets.py and
# the colours in assets/placeholder/ship/paints/, picked up by name on import.

WIDE = 4.0
ROWS = [.45] * 3 + [.34] * 3 + [.22] * 4 + [.11] * 3
TOPS = [sum(ROWS[:i]) for i in range(len(ROWS) + 1)]
SIZE = {"Copper": 2.0, "Glaze": 2.0, "Rug": 2.4, "Flame": 1.0, "Gilt": 2.0, "Iron": 2.0, "Moss": 2.0, "Shell": 2.0, "Canvas": 2.4, "Wool": 2.4, "Rope": 1.0,
        "Glass": 1.0, "Pane": 1.0, "Ink": 1.0, "Leather": 1.2}
NAMES = ("Cedar", "Lining", "Cream", "Deck", "Slate", *SIZE)


class Grain:
    """Where one face lies on its sheet: real metres along and across it. On the
    timber sheet a face takes the row nearest its own width, edge to edge."""

    def __init__(self, paint, width, whole=True):
        self.size = SIZE.get(paint)
        self.start = rng.random()
        if self.size:
            self.v0, self.dv, self.du = rng.random(), 1 / self.size, 1 / self.size
            return
        fit = min(ROWS, key=lambda w: abs(w - width) if width > .05 else w)
        k = rng.choice([i for i, w in enumerate(ROWS) if w == fit])
        inset = 0 if whole else .16
        lo, hi = TOPS[k] + fit * inset, TOPS[k + 1] - fit * inset
        self.v0, self.dv = lo / WIDE, (hi - lo) / max(width, .001) / WIDE
        if rng.random() < .5:
            self.v0, self.dv = hi / WIDE, -self.dv
        self.du = clamp((hi - lo) / max(width, .001), .7, 1.4) / WIDE

    def at(self, along, across):
        # Pictures are measured down from the top, and so are these.
        return (self.start + along * self.du, 1 - (self.v0 + across * self.dv))


def end_grain(paint, points):
    """The sawn end of a timber: one tile of rings, from (x, y) in metres."""
    if paint in SIZE:
        return [(x / SIZE[paint], y / SIZE[paint]) for x, y in points]
    tile = rng.randrange(10)
    reach = max(max(abs(x), abs(y)) for x, y in points)
    k = min(1, .19 / reach)
    return [((tile * .4 + .2 + x * k) / WIDE, 1 - (TOPS[-1] + .21 + y * k) / WIDE) for x, y in points]


def make_paints():
    for name in NAMES:
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        mat.use_backface_culling = name not in ("Canvas", "Glass")


# --- the workshop: pieces of timber ------------------------------------------

class Part:
    """One named piece of her. Faces are turned to look along the way they're told.
    What only the ghost has, or only the kept ship, goes in a mesh of its own."""

    def __init__(self, name):
        self.name, self.only, self.bins = name, "", {}
        self.sway = None  # gives (a kind plus where in its swing, how much) at a point: see hangs()

    def face(self, paint, pts, uvs, tints, out):
        pts = [V(p) for p in pts]
        normal = V((0, 0, 0))
        for a, b in zip(pts, pts[1:] + pts[:1]):
            normal += a.cross(b)
        order = range(len(pts)) if normal.dot(V(out)) >= 0 else range(len(pts) - 1, -1, -1)
        points, faces, slots, st, colours, sways = self.bins.setdefault(self.only, ([], [], [], [], [], []))
        base = len(points)
        points += [(p.x, -p.z, p.y) for p in pts]
        faces.append([base + i for i in order])
        st += [uvs[i] for i in order]
        colours += [tints[i] for i in order]
        sways += [self.sway(pts[i]) if self.sway else (0, 0) for i in order]
        slots.append(paint)

    def finish(self, smooth=62):
        for only, (points, faces, slots, st, colours, sways) in self.bins.items():
            mesh = bpy.data.meshes.new(self.name + only)
            mesh.from_pydata(points, [], faces)
            names = list(dict.fromkeys(slots))
            for name in names:
                mesh.materials.append(bpy.data.materials[name])
            mesh.polygons.foreach_set("material_index", [names.index(s) for s in slots])
            mesh.polygons.foreach_set("use_smooth", [True] * len(slots))
            # Adding a layer moves the others, so make both before holding either.
            mesh.uv_layers.new(name="UVMap")
            if any(amount for _, amount in sways):
                mesh.uv_layers.new(name="Sway")
            mesh.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
            mesh.uv_layers["UVMap"].data.foreach_set("uv", np.array(st, dtype=np.float32).ravel())
            if "Sway" in mesh.uv_layers:  # the file format counts v down from one
                mesh.uv_layers["Sway"].data.foreach_set("uv", np.array([(kind, 1 - amount) for kind, amount in sways], dtype=np.float32).ravel())
            four = np.ones((len(colours), 4), dtype=np.float32)
            four[:, :3] = np.clip(np.array(colours), 0, 1.6) / 1.6
            mesh.color_attributes["Col"].data.foreach_set("color", four.ravel())
            bm = bmesh.new()
            bm.from_mesh(mesh)
            bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.0004)
            bm.to_mesh(mesh)
            bm.free()
            mesh.set_sharp_from_angle(angle=smooth * pi / 180)
            thing = bpy.data.objects.new(self.name + only, mesh)
            bpy.context.collection.objects.link(thing)
            # Big faces hold their own direction, so light rolls over the worn
            # corners and lies flat on the board.
            weigh = thing.modifiers.new("Weigh", "WEIGHTED_NORMAL")
            weigh.keep_sharp, weigh.weight = True, 80


HANGS, BILLOWS, STRUNG, TRAILS = 0, 1, 2, 3


def hangs(top, kind=HANGS):
    """Swings from a hook at height top: a stiff thing, or one that TRAILS."""
    lag = chip.uniform(.02, .2)
    return lambda p: (kind + lag, max(top - p.y, 0))


def strung(low, high, much=1.0):
    """A line made fast at both heights, quivering in between."""
    lag = chip.uniform(.05, .95)
    return lambda p: (STRUNG + lag, much * sin(pi * clamp((p.y - low) / (high - low))))


def shade(base=.92, spread=.12):
    """A board's own colour: a little lighter, darker, redder or cooler."""
    k, warm = base + rng.uniform(-spread, spread * .6), rng.uniform(-.05, .05)
    return (k * (1 + warm), k, k * (1 - warm))


def times(tint, k):
    return tuple(c * k for c in tint)


def board(part, a, b, width, thick, up=(0, 1, 0), paint="Cedar", tint=None, bevel=.022, end=.8, hewn=0.0):
    """A straight board from a to b, its corners worn round. hewn is how far, in
    metres, its edges wander from true: nought is planed, .015 is an old beam."""
    a, b = V(a), V(b)
    along = (b - a).normalized()
    up = V(up)
    across = along.cross(up).normalized()
    up = across.cross(along).normalized()
    w, h = width / 2, thick / 2
    c = min(bevel, w * .6, h * .6)
    tint, length = tint or shade(), (b - a).length
    lip = min(.045, length * .15)
    n = max(1, round((length - 2 * lip) / (.34 if hewn else .85)))
    stops = [0, *(lip + (length - 2 * lip) * i / n for i in range(n + 1)), length]
    rings = []
    for i, d in enumerate(stops):
        last = i in (0, len(stops) - 1)
        ring = []
        for sx, sy in ((-1, 1), (1, 1), (1, -1), (-1, -1)):
            cut, x, y = c * (1.35 if last else 1), w, h
            if hewn:
                cut = min(c * chip.uniform(.6, 1.9), w * .7, h * .7)
                x, y = w - chip.uniform(0, hewn), h - chip.uniform(0, hewn)
                if not last and chip.random() < .1:  # a knock out of the edge
                    cut = min(cut + chip.uniform(.012, .03), w * .8, h * .8)
            if last:
                x, y = x - lip * .16, y - lip * .16
            p, q = (sx * (x - cut), sy * y), (sx * x, sy * (y - cut))
            ring += [p, q] if sx * sy > 0 else [q, p]
        rings.append(ring[1:] + ring[:1])
    at = [[a + along * d + across * x + up * y for x, y in ring] for d, ring in zip(stops, rings)]
    slope = c * 1.414
    broad, deep = w * 2 - 2 * c + 2 * slope, h * 2 - 2 * c
    top, low = Grain(paint, broad), Grain(paint, broad)
    left, right = Grain(paint, max(deep, .02), False), Grain(paint, max(deep, .02), False)
    faces = [(7, 0, top, 0, slope), (0, 1, top, slope, broad - slope), (1, 2, top, broad - slope, broad), (2, 3, right, 0, deep),
             (3, 4, low, 0, slope), (4, 5, low, slope, broad - slope), (5, 6, low, broad - slope, broad), (6, 7, left, 0, deep)]
    for i, j, grain, v0, v1 in faces:
        out = across * (rings[0][i][0] + rings[0][j][0]) / w + up * (rings[0][i][1] + rings[0][j][1]) / h
        for k in range(len(stops) - 1):
            t0, t1 = times(tint, end if k == 0 else 1), times(tint, end if k == len(stops) - 2 else 1)
            part.face(paint, [at[k][i], at[k + 1][i], at[k + 1][j], at[k][j]],
                      [grain.at(stops[k], v0), grain.at(stops[k + 1], v0), grain.at(stops[k + 1], v1), grain.at(stops[k], v1)],
                      [t0, t1, t1, t0], out)
    for k, way in ((0, -along), (-1, along)):
        part.face(paint, at[k], end_grain(paint, rings[k]), [times(tint, end)] * 8, way)


def box(part, x, y, z, paint="Cedar", tint=None, bevel=.025, hewn=0.0):
    """A box between pairs of x, y and z, as one board along its longest side."""
    size = [abs(p[1] - p[0]) for p in (x, y, z)]
    mid = [(p[0] + p[1]) / 2 for p in (x, y, z)]
    k = size.index(max(size))
    a, b = list(mid), list(mid)
    a[k], b[k] = a[k] - size[k] / 2, b[k] + size[k] / 2
    if k == 1:
        board(part, a, b, size[0], size[2], (0, 0, 1), paint, tint, bevel, .85, hewn)
    else:
        board(part, a, b, size[2] if k == 0 else size[0], size[1], (0, 1, 0), paint, tint, bevel, .85, hewn)


def round_grain(paint, girth, sides):
    """How a round timber wears its sheet: there and back across a board, as many
    times as it takes to go round, so there is never a seam. Gives v at each side."""
    if paint == "Rope":
        return 1 / max(girth, .001) / 1.6, [k / sides for k in range(sides + 1)]
    folds = 2 * max(1, round(girth / 2 / .4))
    grain = Grain(paint, girth / folds, False)
    v = []
    for k in range(sides + 1):
        t = folds * k / sides
        t = t % 2
        v.append(grain.at(0, girth / folds * (t if t <= 1 else 2 - t))[1])
    return grain.du, v


def tube(part, path, radii, paint="Rope", sides=8, tint=None, caps=True):
    """A round spar, rope or bent bar through points, each with its thickness."""
    path = [V(p) for p in path]
    radii = radii if isinstance(radii, (list, tuple)) else [radii] * len(path)
    tint = tint or shade(.95, .05)
    du, v = round_grain(paint, tau * max(radii), sides)
    d, rings, across = rng.random(), [], None
    for i, p in enumerate(path):
        way = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        across = way.orthogonal() if across is None else across - way * across.dot(way)
        across.normalize()
        over = way.cross(across)
        d += 0 if i == 0 else (p - path[i - 1]).length * du
        rings.append((d, [p + (across * cos(t) + over * sin(t)) * radii[i] for t in (tau * k / sides for k in range(sides))]))
    for i, ((d0, r0), (d1, r1)) in enumerate(zip(rings, rings[1:])):
        for k in range(sides):
            m = (k + 1) % sides
            part.face(paint, [r0[k], r1[k], r1[m], r0[m]], [(d0, v[k]), (d1, v[k]), (d1, v[k + 1]), (d0, v[k + 1])],
                      [tint] * 4, (r0[k] + r0[m]) / 2 - path[i] + (r1[k] + r1[m]) / 2 - path[i + 1])
    if caps:
        for k, way in ((0, path[0] - path[1]), (-1, path[-1] - path[-2])):
            flat = [(cos(tau * q / sides) * radii[k], sin(tau * q / sides) * radii[k]) for q in range(sides)]
            part.face(paint, rings[k][1], end_grain(paint, flat), [times(tint, .85)] * sides, way)


def lathe(part, centre, profile, paint="Cedar", sides=12, tint=None, arc=(0, tau), inside=False):
    """A turned shape: (radius, height) pairs spun about an upright line. The
    grain runs up it, as in anything turned from one post."""
    centre, tint = V(centre), tint or shade(.95, .06)
    a0, a1 = arc
    spun = [[centre + V((cos(t) * r, y, sin(t) * r)) for t in (a0 + (a1 - a0) * k / sides for k in range(sides + 1))]
            for r, y in profile]
    du, v = round_grain(paint, (a1 - a0) * max(r for r, _ in profile), sides)
    d = rng.random()
    for (p, lo), (q, hi) in zip(zip(profile, spun), zip(profile[1:], spun[1:])):
        run = hypot(q[0] - p[0], q[1] - p[1]) * du
        for k in range(sides):
            t = a0 + (a1 - a0) * (k + .5) / sides
            out = V((cos(t) * (q[1] - p[1]), p[0] - q[0], sin(t) * (q[1] - p[1])))
            if out.length < 1e-6:
                continue
            part.face(paint, [lo[k], lo[k + 1], hi[k + 1], hi[k]], [(d, v[k]), (d, v[k + 1]), (d + run, v[k + 1]), (d + run, v[k])],
                      [tint] * 4, out * (-1 if inside else 1))
        d += run


def dish(part, centre, profile, paint="Gilt", sides=56, fine=2.0):
    """A turned metal piece seen close to: (radius, height, brightness) from the
    outside in. Flat parts wear their paint straight from above and steep ones round
    the girth, so nothing pinches at the middle. fine is sheets to the metre."""
    centre, run = V(centre), 0
    for (r0, y0, t0), (r1, y1, t1) in zip(profile, profile[1:]):
        far = run + hypot(r1 - r0, y1 - y0)
        steep = abs(y1 - y0) > abs(r1 - r0)
        for k in range(sides):
            a, b = tau * k / sides, tau * (k + 1) / sides
            four = [(a, r0, y0, t0, run), (b, r0, y0, t0, run), (b, r1, y1, t1, far), (a, r1, y1, t1, far)]
            four = [q for i, q in enumerate(four) if q[1] > 0 or i != 3]
            mid = (a + b) / 2
            out = V((cos(mid) * (y1 - y0), r0 - r1, sin(mid) * (y1 - y0))) * (1 if y1 > y0 or r1 < r0 else -1)
            part.face(paint, [centre + V((cos(q[0]) * q[1], q[2], sin(q[0]) * q[1])) for q in four],
                      [(q[0] * max(r0, r1) * fine, q[4] * fine) if steep else (cos(q[0]) * q[1] * fine, sin(q[0]) * q[1] * fine) for q in four],
                      [(q[3],) * 3 for q in four], out)
        run = far


def sweep(part, path, side, width, thick, paint="Gilt", tint=None):
    """A moulding laid along a path that lies in an upright plane."""
    path, side = [V(p) for p in path], V(side).normalized()
    tint, d, rings = tint or shade(.97, .04), 0, []
    w, h = width / 2, thick / 2
    c = min(w, h) * .45
    slope = c * 1.414
    shape = [(-w + c, h), (w - c, h), (w, h - c), (w, -h + c), (w - c, -h), (-w + c, -h), (-w, -h + c), (-w, h - c)]
    broad, deep = width - 2 * c + 2 * slope, thick - 2 * c
    top, low, edge = Grain(paint, broad), Grain(paint, broad), Grain(paint, deep, False)
    spans = [(top, slope, broad - slope), (top, broad - slope, broad), (edge, 0, deep), (low, 0, slope),
             (low, slope, broad - slope), (low, broad - slope, broad), (edge, deep, 0), (top, 0, slope)]
    for i, p in enumerate(path):
        way = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        flat = (side - way * side.dot(way)).normalized()
        up = flat.cross(way).normalized()
        up = -up if up.y < -.01 or (abs(up.y) <= .01 and up.z > 0) else up
        d += 0 if i == 0 else (p - path[i - 1]).length
        rings.append((d, flat, up, [p + flat * x + up * y for x, y in shape]))
    for (d0, f0, u0, r0), (d1, _, _, r1) in zip(rings, rings[1:]):
        for i in range(8):
            j = (i + 1) % 8
            grain, lo, hi = spans[i]
            out = f0 * (shape[i][0] + shape[j][0]) / w + u0 * (shape[i][1] + shape[j][1]) / h
            part.face(paint, [r0[i], r1[i], r1[j], r0[j]], [grain.at(d0, lo), grain.at(d1, lo), grain.at(d1, hi), grain.at(d0, hi)], [tint] * 4, out)
    for (d, _, _, r), way in ((rings[0], path[0] - path[1]), (rings[-1], path[-1] - path[-2])):
        part.face(paint, r, end_grain(paint, shape), [tint] * 8, way)


# --- her lines ---------------------------------------------------------------

PLAN = [(-16.9, .07), (-15.5, .98), (-14, 1.98), (-12, 3.45), (-10, 4.72), (-7, 5.85), (-4, 6.42), (-1, 6.7),
        (6, 6.7), (9, 6.5), (12, 6.1)]


def clamp(x, lo=0.0, hi=1.0):
    return max(lo, min(hi, x))


def half(z):
    """Half her breadth at deck level, through the plan's points as one fair curve."""
    z = clamp(z, PLAN[0][0], PLAN[-1][0])
    k = next(i for i in range(len(PLAN) - 1) if z <= PLAN[i + 1][0])

    def slope(i):
        a, b = PLAN[max(i - 1, 0)], PLAN[min(i + 1, len(PLAN) - 1)]
        return (b[1] - a[1]) / (b[0] - a[0])
    (z0, w0), (z1, w1) = PLAN[k], PLAN[k + 1]
    n, t = z1 - z0, (z - z0) / (z1 - z0)
    return ((2 * t**3 - 3 * t**2 + 1) * w0 + (t**3 - 2 * t**2 + t) * n * slope(k)
            + (3 * t**2 - 2 * t**3) * w1 + (t**3 - t**2) * n * slope(k + 1))


def sheer(z):
    """How far her lines sweep up towards the ends."""
    return .75 * clamp((-z - 4) / 11.5)**2 + .55 * clamp((z - 3) / 9)**2


def height(level, z):
    return level + sheer(z) * clamp((level + 1) / 5.7)


def skin(side, z, level, inset=0.0, belly=1.0):
    """A point on her side: round-bellied, drawn in to the keel and sharp at the bow.
    The lining inside her takes no belly, so it keeps to the walls you walk against."""
    y = height(level, z)
    w = half(z) + .1
    w += belly * .62 * sin(pi * clamp((y + 1.4) / 9.4)) * clamp((z + 16.6) / 7)
    w -= belly * .16 * clamp((y - 7.8) / 2.6)
    if y < 1:
        middle = clamp(min((z + 16.9) / 10, (13.5 - z) / 6))
        w *= 1 - clamp((1 - y) / 4.3) ** (1.15 + 1.6 * middle)
    k = clamp((-9 - z) / 7.9)**2
    z += k * ((1 - y) * .6 if y < 1 else (1 - y) * .16)
    return V((side * max(w - inset, .02), y, z))


def outward(side, z):
    return V((side, 0, -(half(z + .2) - half(z - .2)) / .4))


# Where each raised part of her side sweeps up from the one before it.
def waist_start(level):
    return -1.1 - 1.7 * (1 - clamp((level - 4.7) / 3.0))**2


def castle_start(level):
    return 6.2 - 1.6 * (1 - clamp((level - 7.7) / 2.7))**2


def first(level):
    if level > 7.7:
        return castle_start(level)
    if level > 4.7:
        return waist_start(level)
    return -15.5 if level > 2.75 else -16.9


WALES = [(.55, .98), (2.98, 3.4), (4.32, 4.7), (7.32, 7.7), (10.02, 10.4)]


def courses():
    """Her planking, bottom to top: each strake's two edges, and if it's a dark wale."""
    level, rows = -3.1, []
    for lo, hi in WALES:
        n = max(1, round((lo - level) / .46))
        rows += [(level + (lo - level) * i / n, level + (lo - level) * (i + 1) / n, False) for i in range(n)]
        rows.append((lo, hi, True))
        level = hi
    return rows


def strake(part, side, lo, hi, z0, z1, paint, proud, inner=False, tint=None, sprung=0.0):
    """One curved board of her skin between two levels, with rounded edges."""
    long = z1(lo) - z0(lo)
    n = max(1, round(long / .8))
    lip = min(.035 / max(long, .1), .2)
    stops = [0, *(lip + (1 - 2 * lip) * i / n for i in range(n + 1)), 1]
    tint, grain = tint or shade(.94, .16), Grain(paint, hi - lo)
    b = min(.03, (hi - lo) * .12)
    warp = rng.uniform(-.018, .018)
    wide, back = hi - lo, -.055 - proud * 1.3
    grid = []
    for t in stops:
        line = []
        last = t in (0, 1)
        wander = [chip.uniform(-.006, .006) for _ in range(2)]
        for level, sink, v in ((lo - .012, back, 0), (lo + b + wander[0], 0, b), (hi - b + wander[1], 0, wide - b), (hi + .012, back, wide)):
            z = z0(level) + (z1(level) - z0(level)) * t + (.012 if t == 1 else -.012 if t == 0 else 0)
            loose = sprung * t * t if sprung > 0 else sprung  # one end started, or the board gone
            depth = -(loose + proud + sink + warp * (1 - 2 * t) - (.022 if last else 0))
            if inner:
                depth = .24 - sink + (.012 if last else 0)
            line.append((skin(side, z, level, depth, 0 if inner else 1), grain.at(t * long, v), times(tint, .84 if last else 1)))
        grid.append(line)
    out = V((side * (-1 if inner else 1), 0, 0)) + (V((0, 0, 0)) if inner else outward(side, (z0(lo) + z1(lo)) / 2) * .5)
    for a, c in zip(grid, grid[1:]):
        for j in range(3):
            four = [a[j], c[j], c[j + 1], a[j + 1]]
            part.face(paint, [q[0] for q in four], [q[1] for q in four], [q[2] for q in four], out)


def transom(y):
    """How far aft her flat stern is at this height: it leans out as it rises."""
    return STERN + .06 + .05 * (y - 1)


def planking(part, inner=False):
    for side in (-1, 1):
        for index, (lo, hi, wale) in enumerate(courses()):
            if inner and hi < .9:
                continue
            begin = first((lo + hi) / 2)
            end = STERN - (.05 if inner else 0)
            cuts, z = [], begin + .7 + (index * .93) % 2.1
            while z < end - .8:
                cuts.append(z)
                z += rng.uniform(2.3, 3.9)
            if inner and begin < -1.7:  # the lining is parted by the galley's front wall
                cuts = sorted([c for c in cuts if abs(c + 1.05) > .7] + [-1.05])
            if not wale and not inner:  # and a dark skin behind the rest of her planks
                strake(part, side, lo - .03, hi + .03, lambda level: cuts[0] - .9, lambda level: end, "Slate", -.16, tint=(.25, .25, .25))
            swept = begin not in (-15.5, -16.9)
            top = first(hi + .01) if hi > 4.72 else begin
            edges = [None, *cuts, end]
            if wale and not inner:  # one dark piece behind the wale, so no butt shows daylight
                strake(part, side, lo - .02, hi + .02, lambda level: cuts[0] - .4, lambda level: end, "Slate", .03, tint=(.4, .4, .4))
            for a, b in zip(edges, edges[1:]):
                def z0(level, a=a):
                    if a is not None:
                        return a
                    if not swept:
                        return begin
                    return waist_start(level) if level < 7.71 and lo < 7.6 else castle_start(level)

                def z1(level, b=b):  # her sides run right out to the leaning stern
                    return b if b != end or inner else max(STERN, transom(height(level, STERN)))
                tint, sprung = shade(.94, .14), 0.0
                if not wale and chip.random() < .14:  # a plank from a different tree
                    tint = (tint[0] * .8, tint[1] * .88, tint[2] * 1.02)
                dark = tint
                if not inner and not wale and lo > 1.3:
                    luck = dice.random()
                    if luck < .05:
                        sprung, dark = -.13, (.16, .15, .17)
                    elif luck < .1 and a is not None:
                        sprung = dice.uniform(.1, .26)
                paint = "Slate" if wale else "Cedar"
                if inner and not wale:  # limewash above a wainscot; the crawl and store stay bare
                    paint = "Cream" if lo > 2.2 and (begin if a is None else a) > -1.2 else "Lining"
                part.only = "Ghost" if sprung else ""
                strake(part, side, lo, hi, z0, z1, paint, .1 if wale and not inner else 0, inner, dark, sprung)
                if sprung:
                    part.only = "Kept"
                    strake(part, side, lo, hi, z0, z1, paint, 0, inner, tint)
                part.only = ""


def rim(side, inset=0.0, lift=0.0):
    """The line of her rail: along the bow, up over the waist, up over the stern."""
    at = [(z, 4.7) for z in np.linspace(-15.5, waist_start(4.7), 22)]
    at += [(waist_start(q), q) for q in np.linspace(4.7, 7.7, 11)[1:]]
    at += [(z, 7.7) for z in np.linspace(-1.1, castle_start(7.7), 9)[1:]]
    at += [(castle_start(q), q) for q in np.linspace(7.7, 10.4, 11)[1:]]
    at += [(z, 10.4) for z in np.linspace(6.2, STERN + .62, 9)[1:]]
    return [skin(side, z, level, inset) + V((0, lift, 0)) for z, level in at]


def hull():
    part = Part("Hull")
    planking(part)
    for side in (-1, 1):
        sweep(part, rim(side, .02, .06), (side, 0, 0), .5, .16, "Gilt")
        sweep(part, rim(side, -.1, -.1), (side, 0, 0), .16, .16, "Slate")
        post = skin(side, BOW, 4.7)
        board(part, post + V((0, -1.6, .02)), post + V((0, .42, 0)), .38, .38, (0, 0, 1), "Slate", bevel=.05, hewn=.014)
        lathe(part, post + V((0, .42, 0)), [(.0, 0), (.2, .02), (.24, .1), (.1, .2), (.17, .32), (.15, .45), (0, .56)], "Gilt")
    # Keel, stem and rudder.
    stem = [skin(1, -16.9, q) for q in np.linspace(-3.1, 2.75, 12)]
    tube(part, [V((0, p.y, p.z - .02)) for p in stem] + [V((0, 3.2, stem[-1].z - .35))], [.24] * 12 + [.3], "Slate", 8)
    tube(part, [(0, -3.2, z) for z in np.linspace(stem[0].z, 12.2, 10)], .24, "Slate", 8)
    for i, w in enumerate((.42, .42, .42)):
        board(part, (0, -3.1, 12.65 + i * .43), (0, 3.6 - i * .7, 12.75 + i * .43), .24, w, (0, 0, 1), "Cedar", shade(.7))
    for y in (-.4, 1.4, 2.9):
        box(part, (-.17, .17), (y, y + .16), (12.3, 13.5), "Slate")
    part.finish()


def lining():
    """What you see of her sides from inside: boards, and the ribs that hold them."""
    part = Part("Lining")
    planking(part, inner=True)
    for side in (-1, 1):
        for z in np.arange(-10.2, 11.5, 1.75):
            top = 4.6 if z < -1.2 else 7.6 if z < 6.2 else 10.3
            low = 3.5 if z < -1.2 else 1.0
            path = [skin(side, z, q - sheer(z) * .6, .34, 0) for q in np.linspace(low, top, 7)]
            for a, b in zip(path, path[1:]):
                board(part, a, b, .27, .22, (side, 0, 0), "Slate", shade(.95, .05), .045, 1, .014)
    part.finish()


# --- floors and walls ----------------------------------------------------------

def minus(lo, hi, gaps):
    spans = [(lo, hi)]
    for a, b in gaps:
        spans = [s for p, q in spans for s in ((p, min(q, a)), (max(p, b), q)) if s[1] - s[0] > .03]
    return spans


def strips(v0, v1, width, holes, reach):
    """Boards filling a shape with rectangular holes: (v, v, u, u). The board lines
    also fall on the edges of the holes. reach(v) gives how far a board may run."""
    lines = sorted({round(v, 3) for v in np.linspace(v0, v1, max(1, round((v1 - v0) / width)) + 1)}
                   | {round(e, 3) for h in holes for e in h[:2] if v0 < e < v1})
    for k, (a, b) in enumerate(zip(lines, lines[1:])):
        if b - a < .02:
            continue
        lo, hi = reach(max(abs(a), abs(b)) if v0 < 0 < v1 and v1 == -v0 else (a + b) / 2)
        for p, q in minus(lo, hi, [h[2:] for h in holes if h[0] < b - .01 and h[1] > a + .01]):
            cut = p + 1 + (k * 1.37) % 3
            while cut < q - .9:
                yield a, b, p, cut
                p, cut = cut, cut + rng.uniform(3, 4.4)
            yield a, b, p, q


def deck(part, y, z0, z1, holes=(), width=.34, paint="Deck", beams=(), base=.94):
    """Boards laid fore and aft, a margin plank round the edge, beams beneath."""
    zs = np.linspace(z0, z1, 200)

    def reach(x):
        inside = [z for z in zs if half(z) - .2 > x]
        return (inside[0], inside[-1]) if inside else (0, 0)
    side = max(half(z) for z in zs) - .2
    for a, b, p, q in strips(-side, side, width, holes, reach):
        lift = rng.uniform(-.012, 0)
        board(part, ((a + b) / 2, y - .05 + lift, p), ((a + b) / 2, y - .05 + lift, q), b - a, .1,
              paint=paint, tint=shade(base, .13), bevel=.014)
    for s in (-1, 1):
        path = [(s * (half(z) - .3), y + .01, z) for z in zs[::14]]
        for a, b in zip(path, path[1:]):
            if not any(h[0] < a[0] < h[1] and h[2] < (a[2] + b[2]) / 2 < h[3] for h in holes):
                board(part, a, b, .34, .09, paint="Lining", tint=shade(.8, .04), end=1)
    if len(beams) and y < 8:  # the shelf along her sides that the beam ends rest on
        for s in (-1, 1):
            ends = [z for z in np.linspace(z0 + .1, z1 - .1, 6) if half(z) > 1.5]
            for a, b in zip(ends, ends[1:]):
                board(part, (s * (half(a) - .24), y - .47, a), (s * (half(b) - .24), y - .47, b), .3, .2, paint="Slate", tint=shade(.9, .05), bevel=.035, end=1, hewn=.01)
    for z in beams:
        w = half(z) + (.06 if y < 8 else -.1)  # right through the lining
        for p, q in minus(-w, w, [h[:2] for h in holes if h[2] < z < h[3]]):
            board(part, (p, y - .24, z), (q, y - .24, z), .28, .3, paint="Slate", tint=shade(.95, .06), bevel=.045, hewn=.018)


def wall(part, axis, at, u0, u1, y0, y1, openings=(), thick=.16, paint="Lining", row=.36, base=.95):
    """Level boards across the ship ("x") or along it ("z"), with openings framed."""
    def spot(u, y, d=0.0):
        return (u, y, at + d) if axis == "x" else (at + d, y, u)
    holes = [(o[2], o[3], o[0], o[1]) for o in openings]
    for a, b, p, q in strips(y0, y1, row, holes, lambda y: (u0(y), u1(y)) if callable(u0) else (u0, u1)):
        d = rng.uniform(-.01, .01)
        up = (0, 0, 1) if axis == "x" else (1, 0, 0)
        board(part, spot(p, (a + b) / 2, d), spot(q, (a + b) / 2, d), b - a, thick, up, paint, shade(base, .12))
    deep = thick + .16
    for a, b, lo, hi in openings:
        for u in (a, b):
            board(part, spot(u, lo), spot(u, hi + .1), .2, deep, (0, 0, 1) if axis == "x" else (1, 0, 0), "Slate", shade(1, .05), .035, hewn=.01)
        board(part, spot(a - .22, hi + .06), spot(b + .22, hi + .06), deep, .24, paint="Slate", tint=shade(1, .05))
        board(part, spot(a - .28, hi + .21), spot(b + .28, hi + .21), deep + .08, .08, paint="Gilt")


def stairs(part, x, foot, y, rise, run, width, n, aft, paint="Deck"):
    way = 1 if aft else -1
    for i in range(n):
        top = y + rise * (i + 1) / n
        z = foot + way * run * (i + .5) / n
        box(part, (x - width / 2 + .05, x + width / 2 - .05), (top - .09, top), (z - run / n / 2 - .05, z + run / n / 2 + .05), paint, shade(.95, .1))
        box(part, (x - width / 2 + .09, x + width / 2 - .09), (top - rise / n, top - .08), (z + way * .02, z + way * .07), "Lining", shade(.6, .04))
    for s in (-1, 1):
        a = V((x + s * (width / 2 - .02), y - .02, foot))
        board(part, a, a + V((0, rise, way * run)), .1, .42, paint="Slate", tint=shade(1, .04))


BALUSTER = [(.05, 0), (.05, .08), (.035, .11), (.075, .27), (.08, .36), (.045, .52), (.035, .62), (.055, .68), (.05, .76)]


def newel(part, p, tall=1.12):
    p = V(p)
    board(part, p, p + V((0, tall, 0)), .18, .18, (0, 0, 1), "Slate", shade(1, .05), .03, hewn=.007)
    lathe(part, p + V((0, tall, 0)), [(.0, 0), (.12, .01), (.12, .05), (.06, .08), (.1, .15), (.09, .22), (0, .28)], "Gilt", 10)


def rail(part, a, b, tall=1.0, posts=(True, True)):
    """A turned balustrade under a gilt-edged handrail."""
    a, b = V(a), V(b)
    n = max(1, round((b - a).length / .34))
    for i in range(1, n):
        part.only = "Kept" if dice.random() < .16 else ""  # the ghost has lost some
        lathe(part, a.lerp(b, i / n), [(r, y * (tall - .1) / .76 + .055) for r, y in BALUSTER], "Cedar", 12, times(shade(.84, .06), 1))
    part.only = ""
    lift = V((0, tall, 0))
    board(part, a + lift, b + lift, .18, .1, paint="Slate", tint=shade(1.05, .04), bevel=.03, hewn=.008)
    board(part, a + lift + V((0, .06, 0)), b + lift + V((0, .06, 0)), .1, .035, paint="Gilt")
    board(part, a + V((0, .05, 0)), b + V((0, .05, 0)), .13, .1, paint="Slate")
    for at, wanted in ((a, posts[0]), (b, posts[1])):
        if wanted:
            newel(part, at, tall + .1)


def decks():
    part = Part("Decks")
    deck(part, MAIN, -1.05, 11.75, [(4.65, 6.45, .6, 4.3)], beams=np.arange(-.2, 11.6, 1.45))
    deck(part, HELM, 6.25, 11.75, [(4.3, 7, 6, 10.2), (-7, -4.3, 6, 10.2)], beams=np.arange(7.1, 11.6, 1.4))
    deck(part, FORE, -15.4, -1.1, [(-.75, .75, -11.2, -7.3)], beams=np.arange(-14, -1.5, 1.5))
    part.finish()
    part = Part("Galley")
    deck(part, FLOOR, -1.0, 11.75, width=.42, base=.86)
    deck(part, GALLERY, -.95, 11.75, [(-2.8, 2.8, -1.5, 7.5)], width=.3, beams=np.arange(-.2, 11.6, 1.6), base=.9)
    for s in (-1, 1):
        box(part, (s * 2.7, s * 3.08), (GALLERY - .36, GALLERY + .02), (-.95, 7.6), "Slate", bevel=.045, hewn=.016)
        for z in (.4, 7.5):
            board(part, (s * 2.95, FLOOR, z), (s * 2.95, GALLERY - .3, z), .3, .3, (0, 0, 1), "Slate", bevel=.05, hewn=.016)
            for way in (-1, 1) if z < 5 else (-1,):  # knees run well up into the beam
                board(part, (s * 2.93, 2.78, z), (s * 2.93, GALLERY - .2, z + way * .92), .17, .22, (1, 0, 0), "Slate", shade(.95), .04, hewn=.012)
        rail(part, (s * 2.84, GALLERY, -.9), (s * 2.84, GALLERY, 3.3))
        rail(part, (s * 2.84, GALLERY, 3.3), (s * 2.84, GALLERY, 7.54), posts=(False, True))
    box(part, (-2.8, 2.8), (GALLERY - .34, GALLERY + .02), (7.43, 7.62), "Slate", bevel=.045, hewn=.016)
    rail(part, (-.96, GALLERY, 7.54), (2.84, GALLERY, 7.54), posts=(True, False))
    part.finish()


def rooms():
    part = Part("Rooms")

    def inside(z, k):
        return lambda y: k * (half(z) - .1)
    # The great window looks out over the foredeck at the lantern.
    door, window = (-3.1, -1.9, FLOOR, 3.05), (-2.75, 2.75, 3.75, 6.1)
    wall(part, "x", -1.05, inside(-1, -1), inside(-1, 1), FLOOR, MAIN - .1, [window, door], .2, "Cream")
    for x in (-1.85, -.95, .95, 1.85):
        board(part, (x, 3.75, -1.05), (x, 6.1, -1.05), .07, .09, (0, 0, 1), "Slate")
    for side in (-1, 1):  # knees rounding the window's top corners
        curve = [(side * (2.7 - 1.15 * (1 - cos(t))), 6.05 - 1.0 * (1 - sin(t)), -1.05) for t in np.linspace(0, pi / 2, 8)]
        sweep(part, curve, (0, 0, 1), .26, .14, "Gilt")
    box(part, (-3.0, 3.0), (3.62, 3.76), (-1.3, -.8), "Slate")
    wall(part, "x", 11.72, inside(11.7, -1), inside(11.7, 1), FLOOR, HELM - .1, [], .1, "Cream")
    for x0, x1 in ((-6.4, -3.25), (-1.75, 6.4)):  # a skirting where the floor meets the wall
        board(part, (x0, FLOOR + .07, -.93), (x1, FLOOR + .07, -.93), .07, .2, paint="Slate", tint=shade(.9))
    board(part, (-6.0, FLOOR + .07, 11.64), (6.0, FLOOR + .07, 11.64), .07, .2, paint="Slate", tint=shade(.9))
    # The captain's cabin.
    wall(part, "x", 6.27, -4.2, 4.2, MAIN, HELM - .1, [(1.3, 2.5, MAIN, 8.7), (-3.5, -.7, 7.5, 8.75), (2.9, 3.8, 7.5, 8.75)], .15, "Cedar")
    for s in (-1, 1):
        wall(part, "z", s * 4.12, 6.2, 11.7, MAIN, HELM - .1, [], .15, "Cedar")
        board(part, (s * 4.16, MAIN, 6.24), (s * 4.16, HELM, 6.24), .3, .3, (0, 0, 1), "Slate", bevel=.045, hewn=.014)
    for lo, hi, n in ((-3.5, -.7, 5), (2.9, 3.8, 2)):
        for i in range(1, n):
            x = lo + (hi - lo) * i / n
            board(part, (x, 7.5, 6.27), (x, 8.75, 6.27), .045, .06, (0, 0, 1), "Slate")
        board(part, (lo, 8.1, 6.27), (hi, 8.1, 6.27), .06, .045, paint="Slate")
        box(part, (lo - .2, hi + .2), (7.36, 7.5), (6.05, 6.45), "Gilt")
    # The crawl: rough boarding and props, close on both sides.
    ways = [[(-3.2, -1.1), (-3.2, -4.7), (1.3, -4.7), (1.3, -6.1), (-.75, -6.1), (-.75, -11.2), (.75, -11.2), (.75, -7.5),
             (2.7, -7.5), (2.7, -3.3), (-1.8, -3.3), (-1.8, -1.1)]]
    for line in ways:
        centre = V((0, 0, -5.4))
        for (x0, z0), (x1, z1) in zip(line, line[1:]):
            a, b = V((x0, 0, z0)), V((x1, 0, z1))
            way = (b - a).normalized()
            out = V((way.z, 0, -way.x))  # away from the passage, which is on the left hand
            board(part, a - way * .22 + out * .2 + V((0, FLOOR + 1.3, 0)), b + way * .22 + out * .2 + V((0, FLOOR + 1.3, 0)), 2.6, .05, out, "Slate", (.25, .25, .25))
            for i in range(6):
                y = FLOOR + .22 + i * .43
                d = out * -(.05 + rng.uniform(0, .05))
                board(part, a - d + V((0, y, 0)), b - d + V((0, y + rng.uniform(-.03, .03), 0)), .41, .1, out, "Lining", shade(.72, .12))
            for end in (a, b):
                board(part, end + out * .02 + V((0, FLOOR, 0)), end + out * .02 + V((0, FORE - .1, 0)), .2, .2, out, "Slate")
    board(part, (-.25, FLOOR - .16, -7.6), (-.25, FLOOR - .16, -1.1), 6.1, .06, paint="Slate", tint=(.25, .25, .25))  # no daylight between the boards
    for a, b, p, q in strips(-3.3, 2.8, .4, [], lambda x: (-7.6, -1.1)):
        board(part, ((a + b) / 2, FLOOR - .05, p), ((a + b) / 2, FLOOR - .05, q), b - a - .015, .1, paint="Deck", tint=shade(.7, .1))
    stairs(part, 5.55, 4.6, GALLERY, MAIN - GALLERY, 4.0, 1.7, 15, False)
    stairs(part, -1.9, 3.2, FLOOR, GALLERY - FLOOR, 4.3, 1.7, 16, True)
    stairs(part, 0, -7.2, FLOOR, FORE - FLOOR, 4.0, 1.45, 14, False)
    stairs(part, -4.85, -5.42, FORE, MAIN - FORE, 4.3, 1.7, 16, True)
    for s in (-1, 1):
        stairs(part, s * 5.15, 6.2, MAIN, HELM - MAIN, 4.0, 1.7, 15, True)
        rail(part, (s * 4.26, HELM, 6.28), (s * 4.26, HELM, 10.2))
        rail(part, (s * .8, FORE, -7.24), (s * .8, FORE, -11.2))
    rail(part, (-.8, FORE, -7.24), (.8, FORE, -7.24), posts=(False, False))
    rail(part, (-4.26, HELM, 6.28), (4.26, HELM, 6.28), posts=(False, False))
    rail(part, (4.6, MAIN, .6), (4.6, MAIN, 4.36))
    rail(part, (4.6, MAIN, 4.36), (6.3, MAIN, 4.36), posts=(False, False))
    rail(part, (-3.95, MAIN, -1.05), (6.4, MAIN, -1.05))
    part.finish()


# --- stern ---------------------------------------------------------------------

def window(part, x, y, z, w, h, facing):
    """An arched, leaded window in a gilt frame. facing: the way it looks out."""
    f = V(facing).normalized()
    a = V((0, 1, 0)).cross(f)
    p = V((x, y, z))
    arch = [(-w / 2, 0)] + [(-w / 2 * cos(t), h - w / 2 + w / 2 * sin(t)) for t in np.linspace(0, pi, 9)] + [(w / 2, 0)]
    pts = [p + a * q + V((0, r, 0)) + f * .02 for q, r in arch]
    part.face("Pane", pts, [(0, 0)] * len(pts), [(1, 1, 1)] * len(pts), f)
    sweep(part, [p + a * q + V((0, r, 0)) + f * .06 for q, r in arch], f, .14, .1, "Gilt")
    board(part, p - a * (w / 2 + .1) + f * .08, p + a * (w / 2 + .1) + f * .08, .22, .1, paint="Gilt")
    board(part, p + f * .04, p + V((0, h, 0)) + f * .04, .045, .05, f, "Slate")
    for k in (.33, .66):
        board(part, p - a * w / 2 + V((0, h * k, 0)) + f * .04, p + a * w / 2 + V((0, h * k, 0)) + f * .04, .045, .05, f, "Slate")


def stern():
    part = Part("Stern")

    back = transom
    for lo, hi, wale in courses():
        y0, y1 = height(lo, STERN), height(hi, STERN)
        y, w = (y0 + y1) / 2, skin(1, STERN, (lo + hi) / 2).x
        cuts = [-w, rng.uniform(-.6, -.1) * w, rng.uniform(.1, .6) * w, w]
        for a, b in zip(cuts, cuts[1:]):
            tint = shade(.92, .15)
            board(part, (a + .005, y, back(y)), (b - .005, y, back(y)), y1 - y0 - .012, .24 if wale else .12, (0, 0, 1),
                  "Slate" if wale else "Cedar", tint)
    for s in (-1, 1):
        edge = [skin(s, STERN, q, .02) for q in np.linspace(.6, 10.4, 12)]
        sweep(part, [V((p.x, p.y, back(p.y) + .1)) for p in edge], (0, 0, 1), .34, .26, "Gilt")
        low = [skin(s, STERN, q, .04) for q in np.linspace(-3.0, .7, 12)]
        sweep(part, [V((p.x, p.y, back(p.y) + .06)) for p in low], (0, 0, 1), .34, .3, "Slate")
    # The gallery: a bay of five windows on gilt brackets.
    lo, hi, w, z = 6.95, 9.25, 4.7, 13.35
    for y, wide, deep, paint in ((lo - .1, w + .2, .2, "Slate"), (lo + .12, w + .1, .14, "Gilt"), (hi, w + .2, .24, "Slate"), (hi + .18, w + .32, .1, "Gilt")):
        box(part, (-wide, wide), (y, y + deep), (12.1, z + (wide - w)), paint)
    for y in np.arange(lo + .2, hi, .36):
        board(part, (-w, y + .16, z - .1), (w, y + .16, z - .1), .35, .12, (0, 0, 1), "Cedar")
        for s in (-1, 1):
            board(part, (s * (w - .06), y + .16, 12.2), (s * (w - .06), y + .16, z - .1), .35, .12, (1, 0, 0), "Cedar")
    for i in range(5):
        window(part, (i - 2) * 1.75, lo + .5, z - .02, 1.05, 1.5, (0, 0, 1))
    for i in range(6):
        x = clamp((i - 2.5) * 1.75, -w + .1, w - .1)
        lathe(part, (x, lo + .2, z), [(.12, 0), (.12, .15), (.07, .2), (.09, 1.0), (.07, 1.75), (.13, 1.82), (.13, 2.05)], "Gilt", 8)
        curl = [(x, lo - .1 - 1.2 * sin(t), 12.35 + (z - 12.45) * (1 - (1 - cos(t))) ) for t in np.linspace(0, pi / 2, 8)]
        tube(part, curl, [.17, .16, .15, .13, .12, .11, .1, .07], "Gilt", 7)
    for s in (-1, 1):
        window(part, s * w, lo + .5, 12.75, .62, 1.4, (s, 0, 0))
    # A sloping lead roof, then the taffrail with a rising sun of carved rays.
    for i in range(18):
        x = -w - .1 + (2 * w + .2) * (i + .5) / 18
        board(part, (x * 1.02, hi + .28, z + .2), (x * .97, hi + .95, 12.45), .52, .1, paint="Slate", tint=shade(1.15, .14))
    crown = height(10.4, STERN) + .1
    arch = [(x, crown + .95 * cos(x / 5.95 * pi / 2) ** 1.5, 12.55) for x in np.linspace(-5.95, 5.95, 21)]
    for (a, b) in zip(arch, arch[1:]):
        m = (a[0] + b[0]) / 2
        board(part, (m, crown - .1, 12.52), (m, (a[1] + b[1]) / 2, 12.52), .57, .12, (0, 0, 1), "Cedar")
    sweep(part, arch, (0, 0, 1), .34, .18, "Gilt")
    for i in range(9):
        t = pi * (i + .5) / 9
        tube(part, [(cos(t) * .35, crown + .02 + sin(t) * .28, 12.62), (cos(t) * 1.35, crown + .02 + sin(t) * .8, 12.62)], [.09, .025], "Gilt", 6)
    lathe(part, (0, crown - .02, 12.6), [(.32, 0), (.3, .14), (.2, .26), (0, .32)], "Gilt", 14)
    part.finish()


# --- bow ----------------------------------------------------------------------

LAMP_Z, LAMP_FLOOR, HOOK = -25.0, 5.6, 11.5


def bezier(p, n=14):
    p = [V(q) for q in p]
    return [p[0] * (1 - t)**3 + p[1] * 3 * t * (1 - t)**2 + p[2] * 3 * t * t * (1 - t) + p[3] * t**3 for t in np.linspace(0, 1, n)]


def feather(part, run, outs, wide):
    """One gilt feather, laid like a slate: its lower edge lifts over the next."""
    shape = [.35, .75, .95, 1, 1, .98, .92, .8, .55, .06]
    tint, sides, d, rings = shade(.95, .1), 10, dice.random(), []
    for i, p in enumerate(run):
        way = (run[min(i + 1, len(run) - 1)] - run[max(i - 1, 0)]).normalized()
        out = V(outs[i]).normalized()
        across = way.cross(out).normalized()
        across = across if across.y < 0 else -across
        across = (across + out * .16).normalized()
        d += 0 if i == 0 else (p - run[i - 1]).length * .5
        rings.append((d, out, [p + across * cos(t) * wide * shape[i] + out * sin(t) * .034 * shape[i] ** .5 for t in (tau * k / sides for k in range(sides))]))
    for (d0, o0, r0), (d1, _, r1) in zip(rings, rings[1:]):
        for k in range(sides):
            m = (k + 1) % sides
            t = tau * (k + .5) / sides
            mid = (r0[k] + r0[m]) / 2 - sum(r0, V((0, 0, 0))) / sides
            part.face("Gilt", [r0[k], r1[k], r1[m], r0[m]], [(d0, k * .03), (d1, k * .03), (d1, k * .03 + .03), (d0, k * .03 + .03)], [times(tint, 1 + .12 * cos(t))] * 4, mid)
    quill = [p + V(o).normalized() * .036 for p, o in zip(run[:-1], outs)]
    tube(part, quill, [.017, .017, .016, .015, .013, .011, .009, .006, .002], "Gilt", 5, times(tint, 1.12))


def bow():
    part = Part("Bow")
    # The heron, gilt, leaning out from the stem beneath the walkway.
    neck = bezier([(0, 1.1, -16.75), (0, 2.5, -17.0), (0, 2.1, -18.4), (0, 2.95, -18.35)], 16)
    size = [.16, .3, .38, .4, .37, .31, .25, .2, .17, .15, .14, .13, .13, .14, .16, .17]
    tube(part, neck, size, "Gilt", 12)
    tube(part, [(0, 2.9, -18.3), (0, 3.08, -18.5), (0, 3.08, -18.75), (0, 3.0, -19.0), (0, 2.88, -19.9)], [.15, .2, .16, .085, .012], "Gilt", 10)
    tube(part, [(0, 3.18, -18.45), (0, 3.33, -18.1), (0, 3.28, -17.6)], [.07, .05, .01], "Slate", 6)
    for s in (-1, 1):
        lathe(part, (s * .15, 3.07, -18.62), [(0, -.045), (.045, 0), (0, .045)], "Ink", 8)
        root = [skin(s, z, y, -.0) for z, y in ((-16.95, 2.1), (-16.75, 2.05), (-16.4, 1.95), (-15.9, 1.82), (-15.3, 1.7))]
        tube(part, root, [.05, .22, .26, .18, .03], "Gilt", 16)  # her shoulder, which the wing grows from
        # Three rows of feathers folded back along her bows, each lying over the next.
        for row, (count, high, step, back, reach_, wide, off) in enumerate(((11, 2.5, .155, .5, 3.05, .115, .05), (8, 2.5, .17, .3, 1.75, .115, .1), (6, 2.42, .16, .1, .95, .1, .15))):
            for i in range(count):
                level, z0 = high - i * step, -16.75 + back + .03 * i
                z1 = z0 + reach_ * (1 - .055 * i) + (.06 if i % 2 else 0)
                spots = [(k, z0 + (z1 - z0) * k) for k in np.linspace(0, 1, 10)]
                run = [skin(s, z, level - (.42 - .1 * row) * k * k, -off - .012 * (count - i) * .4) for k, z in spots]
                feather(part, run, [outward(s, z) for _, z in spots], wide)
    # The great spar over the walkway, and the frame that carries it.
    heel, tip = V((0, 7.2, -13.2)), V((0, HOOK + .3, LAMP_Z - .3))
    run = [heel.lerp(tip, t) for t in np.linspace(-.06, 1, 12)]
    tube(part, run, list(np.linspace(.42, .27, 12)), "Cedar", 24, shade(.85, .02))
    for t in (.02, .1, .4, .55, .7, .85, .97):
        p, q = heel.lerp(tip, t), heel.lerp(tip, t + .018)
        r = .42 - .15 * t + .05
        tube(part, [p, q], r, "Gilt", 24)
    neck = bezier([tip, tip + V((0, .8, -1.5)), tip + V((0, 2.5, -1.3)), tip + V((0, 2.1, .2))], 16)
    tube(part, neck, list(np.linspace(.27, .1, 16)), "Gilt", 10)
    for s in (-1, 1):
        board(part, (s * 1.3, FORE, -13.2), (s * 1.12, 6.75, -13.2), .36, .36, (0, 0, 1), "Slate", bevel=.055, hewn=.018)
        board(part, (s * 1.2, 5.6, -13.2), (s * .4, 6.75, -13.2), .2, .24, (0, 0, 1), "Slate", bevel=.04, hewn=.012)
        lathe(part, (s * 1.42, 7.04, -13.2), [(0, 0), (.17, .02), (.2, .1), (.08, .18), (.13, .28), (0, .4)], "Gilt", 10)
    board(part, (-1.6, 6.9, -13.2), (1.6, 6.9, -13.2), .42, .34, paint="Slate", bevel=.055, hewn=.018)
    # The walkway: cross boards between rope rails, slung from the spar.
    a, b = V((0, FORE, -15.1)), V((0, LAMP_FLOOR, LAMP_Z + 2.35))
    n = 26
    for i in range(n):
        p = a.lerp(b, (i + .5) / n)
        board(part, p + V((-.76, -.05, 0)), p + V((.76, -.05 + rng.uniform(-.012, .012), rng.uniform(-.02, .02))), .285, .08, paint="Deck", tint=shade(.95, .16))
    for s in (-1, 1):
        board(part, a + V((s * .6, -.17, 0)), b + V((s * .6, -.17, 0)), .14, .16, paint="Slate")
        hangers = [a.lerp(b, k) for k in (.0, .2, .4, .6, .8, 1)]
        for p, q in zip(hangers, hangers[1:]):
            for h in (.5, 1.0):
                sag = [p.lerp(q, t) + V((s * .74, h - .12 * sin(pi * t), 0)) for t in np.linspace(0, 1, 6)]
                tube(part, sag, .034, "Rope", 6)
        for p in hangers:
            t = (-13.2 - p.z) / (-13.2 - tip.z)
            tube(part, [p + V((s * .74, -.16, 0)), p + V((s * .74, 1, 0)), V((s * .22, heel.lerp(tip, t).y - .1, p.z))], .036, "Rope", 6)
            lathe(part, p + V((s * .74, .93, 0)), [(.03, 0), (.075, .03), (.075, .11), (.03, .14)], "Gilt", 7)
    # Stays from the spar down to her stem.
    tube(part, [heel.lerp(tip, .5), (0, 2.75, -17.05)], .045, "Rope", 6)
    part.finish()


def lantern():
    """The great dark lantern. Its open side faces the ship, and you walk in."""
    part = Part("GreatLantern")
    c = V((0, 0, LAMP_Z))
    r = 2.62
    turn = pi / 2 + tau / 20

    def at(angle, radius, y):
        return c + V((cos(angle) * radius, y, sin(angle) * radius))

    def bulge(t):  # the cage swells at its middle, as the Returners' lamps do
        return r - .28 + .36 * sin(pi * t)
    low, high = LAMP_FLOOR + .1, 9.2
    for i in range(10):
        a = turn + tau * i / 10
        bar = [at(a, bulge(t), low + (high - low) * t) for t in np.linspace(0, 1, 9)]
        tube(part, bar, [.13, .1, .09, .085, .085, .085, .09, .1, .13], "Iron", 8)
        lathe(part, bar[4] - V((0, .09, 0)), [(.08, 0), (.14, .05), (.14, .13), (.08, .18)], "Gilt", 8)
        if i == 9:  # the way in
            continue
        for j in range(8):
            part.only = "Kept" if i in (2, 6) and j > 3 + (i == 6) else ""  # two panes broken
            t0, t1 = j / 8, (j + 1) / 8
            for k in range(3):
                b0, b1 = a + tau / 10 * k / 3, a + tau / 10 * (k + 1) / 3
                pts = [at(b0, bulge(t0) - .04, low + (high - low) * t0), at(b1, bulge(t0) - .04, low + (high - low) * t0),
                       at(b1, bulge(t1) - .04, low + (high - low) * t1), at(b0, bulge(t1) - .04, low + (high - low) * t1)]
                part.face("Glass", pts, [(0, 0)] * 4, [(1, 1, 1)] * 4, at(b0, 1, 0) - c)
    part.only = ""
    gap = (turn, turn + tau * 9 / 10)

    def hoop(radius, y, gauge, paint="Gilt", arc=(0, tau)):
        ring = [at(q, radius, y) for q in np.linspace(*arc, 41)]
        tube(part, ring, gauge, paint, 8, caps=arc != (0, tau))
    hoop(bulge(0), low, .13)
    hoop(bulge(1), high, .14)
    for t in (.28, .72):
        hoop(bulge(t), low + (high - low) * t, .06, "Gilt", gap)
    n, wide = 15, 5.0 / 15
    for i in range(n):  # the floor: straight boards, cut to the ring
        x0, x1 = -2.5 + i * wide, -2.5 + (i + 1) * wide
        ends = [sqrt(max(0, 2.5 ** 2 - x * x)) for x in (x0, x1)]
        joint = rng.uniform(-.9, .9)
        for front in (False, True):
            if front and min(ends) < 1:
                continue
            tint, grain = shade(.92, .16), Grain("Deck", wide)
            whole = min(ends) < 1
            lines = []
            for x, e in ((x0 + .007, ends[0]), (x0 + .02, ends[0]), (x1 - .02, ends[1]), (x1 - .007, ends[1])):
                lines.append((x, (-e if not front else joint + .004), (e if front or whole else joint - .004)))
            for k, ((xa, a0, a1), (xb, b0, b1)) in enumerate(zip(lines, lines[1:])):
                ya, yb = LAMP_FLOOR - .012 * (k == 0), LAMP_FLOOR - .012 * (k == 2)  # worn edges
                part.face("Deck", [c + V((xa, ya, a0)), c + V((xa, ya, a1)), c + V((xb, yb, b1)), c + V((xb, yb, b0))],
                          [grain.at(a0, xa - x0), grain.at(a1, xa - x0), grain.at(b1, xb - x0), grain.at(b0, xb - x0)], [tint] * 4, (0, 1, 0))
    lathe(part, c, [(0, LAMP_FLOOR - .03), (2.52, LAMP_FLOOR - .03)], "Ink", 24)
    lathe(part, c, [(2.68, 5.63), (2.25, 5.61)], "Iron", 40)
    bowl = [(2.62, 5.62), (2.72, 5.45), (2.5, 5.2), (2.0, 4.85), (1.35, 4.6), (.7, 4.42), (.42, 4.2)]
    lathe(part, c, bowl[::-1], "Iron", 30)
    lathe(part, c, [(0, 3.35), (.13, 3.5), (.22, 3.75), (.1, 3.92), (.3, 4.05), (.46, 4.2), (.3, 4.32)], "Gilt", 16)
    roof = [(2.5, 9.12), (3.2, 9.16), (3.28, 9.3), (2.75, 9.5), (2.05, 9.85), (1.45, 10.2), (1.1, 10.5)]
    lathe(part, c, roof, "Iron", 30)
    lathe(part, c, [(2.5, 9.14), (1.1, 10.1), (0, 10.3)], "Lining", 30, inside=True)
    for i in range(10):
        a = turn + tau * i / 10
        tube(part, [at(a, q + .02, y + .03) for q, y in roof[2:]], [.09, .075, .065, .06, .055], "Gilt", 6)
        lathe(part, at(a, 3.27, 9.26), [(0, -.1), (.12, 0), (.1, .12), (0, .3)], "Gilt", 8)
    hoop(3.27, 9.2, .085)
    lathe(part, c, [(1.12, 10.45), (1.2, 10.55), (.82, 10.65), (.78, 10.95), (.98, 11.02), (.55, 11.2), (.2, 11.35), (.1, 11.5)], "Gilt", 20)
    ring = [c + V((cos(q) * .42, 11.85 + sin(q) * .42, 0)) for q in np.linspace(0, tau, 21)]
    tube(part, ring, .085, "Gilt", 8, caps=False)
    tube(part, [c + V((0, 12.2, 0)), c + V((0, 13.95, -.1))], .06, "Iron", 7)
    # The dead burner, waiting for a flame.
    burner = c + V((0, LAMP_FLOOR, 0))
    foot = [(.5, 0, .7), (.51, .03, .9), (.5, .1, .95), (.46, .12, .9), (.3, .18, .8), (.2, .28, .85), (.16, .4, .9), (.155, .54, .9), (.17, .62, .85),
            (.28, .69, .8), (.42, .8, .85), (.51, .9, .9), (.545, .96, .95), (.553, .985, 1), (.545, 1.005, 1.05), (.525, 1.013, 1.05), (.505, 1.005, 1)]
    well = [(.505, 1.005, 1), (.485, .988, .85), (.44, .976, .85), (.3, .968, .8), (.21, .965, .62), (.17, .964, .25), (.1, .963, .16), (0, .962, .12)]  # a shallow bowl, sooty round the wick
    foot, well = ([(r_ * 1.3, y, t) for r_, y, t in ring] for ring in (foot, well))
    dish(part, burner, foot)
    dish(part, burner, well)
    tube(part, [burner + V(q) for q in ((0, .95, 0), (.008, 1.02, 0), (.014, 1.09, 0), (.004, 1.15, .006))], [.03, .027, .025, .022], "Ink", 10)
    for lean, high in ((-.022, .055), (.004, .07), (.026, .048)):  # its frayed end, which glows once it's lit
        tube(part, [burner + V((.004, 1.135, .006)), burner + V((.004 + lean * .5, 1.15 + high * .5, .006)), burner + V((.004 + lean, 1.15 + high, .01))], [.013, .009, .002], "Flame", 6, (.6, .14, .03))
    part.finish()


# --- rig ----------------------------------------------------------------------

def cant(y, ghost=True):
    """How far a yard has slipped out of level: metres up for each metre across."""
    return 0 if not ghost else .16 if y > 20 else -.045


def cloth_left(u, v, seed):
    """Above nought where the ghost's sail survives: a ragged foot, rents and holes."""
    def ragged(x, k):
        return .5 + .5 * sin(x * 13.7 * k + seed) * cos(x * 31.3 + seed * 2.1)
    left = [.97 - .32 * ragged(u, 1) - .1 * ragged(u, 3.7) - v]
    main = seed < 2
    for at, top, wide in (((.18, .3, .03), (.43, .52, .04), (.71, .16, .03), (.86, .5, .04)) if main else ((.3, .2, .04), (.62, .42, .05))):
        left.append(abs(u - at - .03 * sin(v * 9 + seed)) - wide * (v - top) / (1 - top) * (1.4 + .4 * sin(v * 24)))
    for x, y, r in (((.32, .36, .05), (.57, .3, .03), (.6, .62, .07), (.1, .58, .04)) if main else ((.72, .3, .07), (.45, .5, .04), (.17, .45, .06))):
        a, b = u - x, (v - y) * .8
        turn = atan2(b, a)
        left.append(hypot(a, b) - r * (.8 + .16 * sin(turn * 3 + x * 40) + .12 * sin(turn * 7 + y * 30)))
    return min(left)


def trim(corners, left):
    """What remains of one patch of cloth once the torn part is cut away."""
    kept = []
    for a, b in zip(corners, corners[1:] + corners[:1]):
        fa, fb = left(*a), left(*b)
        if fa > 0:
            kept.append(a)
        if (fa > 0) != (fb > 0):
            k = fa / (fa - fb)
            kept.append((a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k))
    return kept


def rig():
    part = Part("Rig")
    x, z = 0, 4.7
    tube(part, [(x, y, z) for y in (1, 6, 12, 18, 24)], [.42, .4, .36, .3, .2], "Cedar", 24, shade(.8, .02))
    for y in (1.05, 2.9, 5.9, 6.65, 8.4, 12.2, 15):
        lathe(part, (x, y, z), [(.4, 0), (.47, .02), (.47, .2), (.4, .22)], "Slate" if y not in (6.65, 15) else "Gilt", 14)
    lathe(part, (x, 17.6, z), [(.3, 0), (.5, .3), (1.05, .62), (1.12, .7), (1.12, .8), (.3, .82)], "Cedar", 16)
    for i in range(12):
        a = tau * i / 12
        lathe(part, (x + cos(a) * 1.02, 18.4, z + sin(a) * 1.02), [(r * .7, y * .75) for r, y in BALUSTER], "Cedar", 6)
    tube(part, [(x + cos(q) * 1.02, 19.02, z + sin(q) * 1.02) for q in np.linspace(0, tau, 25)], .06, "Gilt", 7, caps=False)
    lathe(part, (x, 23.9, z), [(.2, 0), (.3, .06), (.16, .2), (.24, .4), (.12, .6), (0, .95)], "Gilt", 12)
    for y, w, ghost in ((17.1, 6.3, True), (22.4, 4.4, True), (17.1, 6.3, False), (22.4, 4.4, False)):
        slip = cant(y, ghost)
        part.only = "Ghost" if ghost else "Kept"
        yard = [(q * w, y - .22 * q * q + slip * q * w, z - .55) for q in np.linspace(-1, 1, 9)]
        tube(part, yard, [.08, .13, .16, .19, .2, .19, .16, .13, .08], "Cedar", 10, shade(.75, .02))
        for q in (-.93, .93):
            lathe(part, (q * w, y - .3 + slip * q * w, z - .55), [(.13, 0), (.17, .04), (.17, .2), (.13, .24)], "Gilt", 8)
        tube(part, [(-w * .9, y - .1 - slip * w * .9, z - .55), (0, y + 1.5, z - .2), (w * .9, y - .1 + slip * w * .9, z - .55)], .03, "Rope", 5)
    part.only = ""
    for s in (-1, 1):  # shrouds, with ratlines to climb
        feet = [skin(s, q, 7.7, -.1) + V((0, .1, 0)) for q in (3.1, 4.0, 4.9)]
        head = V((s * .5, 17.6, z))
        part.sway = strung(8, 17.6, .6)  # together, so the ratlines stay on them
        for p in feet:
            tube(part, [p.lerp(head, t) for t in np.linspace(0, 1, 9)], .038, "Rope", 6)
            lathe(part, p - V((0, .05, 0)), [(0, 0), (.13, .08), (.13, .2), (0, .3)], "Slate", 8)
        for i in range(1, 21):
            t = i * .042
            tube(part, [feet[0].lerp(head, t), feet[1].lerp(head, t) - V((0, .03, 0)), feet[2].lerp(head, t)], .02, "Rope", 5)
    part.sway = strung(9.3, 19, 2.2)
    tube(part, [V((0, 19, z - .2)).lerp(V((0, 9.3, -18.5)), t) for t in np.linspace(0, 1, 19)], .042, "Rope", 6)
    for s in (-1, 1):
        part.sway = strung(10.5, 23.6, 1.3)
        tube(part, [V((0, 23.6, z)).lerp(skin(s, 11.8, 10.4) + V((0, .1, 0)), t) for t in np.linspace(0, 1, 13)], .035, "Rope", 6)
    part.sway = None
    part.finish()
    sails = Part("Sails")
    for top, foot, w0, w1, belly, ghost in [(*sail, g) for sail in ((16.8, 12.3, 5.4, 6.1, 1.5), (22.2, 17.9, 3.7, 4.7, 1.15)) for g in (True, False)]:
        sails.only = "Ghost" if ghost else "Kept"
        nx, ny = (72, 40) if ghost else (40, 20)
        free = 1 if ghost else .45  # torn and hanging, or sheeted home

        def filling(p, top=top, foot=foot, w1=w1, free=free):
            v, q = clamp((top - p.y) / (top - foot)), clamp(p.x / w1, -1, 1)
            return BILLOWS + (.1 if top < 20 else .45), free * v * (1 - .35 * q * q) + (1 - free) * .8 * sin(pi * v) * (1 - q * q)
        sails.sway = filling
        slip, seed = cant(top, ghost), 1 if top < 20 else 4

        def cloth(u, v):  # v runs down from the yard
            q = 2 * u - 1
            full = sin(pi * (.12 + .8 * v)) * (1 - q * q * .75)
            crease = .05 * cos(q * 21) * (1 - v) ** 3 + .035 * cos(q * 9 + v * 5) * v
            hem = .55 * (1 - q * q) * v**3
            return V((q * (w0 + (w1 - w0) * v) * (1 - .05 * sin(pi * v)), top - .22 * q * q * (1 - v) - (top - foot) * v + hem + slip * q * w0,
                      z - .75 - belly * full + crease))
        for i in range(nx):
            for j in range(ny):
                cells = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
                if ghost:
                    cells = [(p * nx, q * ny) for p, q in trim([(p / nx, q / ny) for p, q in cells], lambda u, v: cloth_left(u, v, seed))]
                    if len(cells) < 3:
                        continue
                pts = [cloth(p / nx, q / ny) for p, q in cells]
                uvs = [(q / ny * (top - foot) / 2.4, p / nx * 2 * w1 / 2.4) for p, q in cells]
                tint = [times((1, .985, .95), .9 + .1 * sin(pi * q / ny) - .1 * abs(2 * p / nx - 1)**3) for p, q in cells]
                sails.face("Canvas", pts, uvs, tint, (0, 0, -1))
        edge = [cloth(0, v) for v in np.linspace(0, 1, 9)] + [cloth(u, 1) for u in np.linspace(0, 1, 14)[1:]] + [cloth(1, v) for v in np.linspace(1, 0, 9)[1:]]
        if ghost:
            for u in (0, 1):
                tube(sails, [cloth(u, v) for v in np.linspace(0, .62, 8)], .035, "Rope", 5)
            continue
        tube(sails, edge, .035, "Rope", 5)
        for u, v, w, h in ((.22, .7, .1, .16), (.7, .35, .08, .2), (.58, .82, .12, .1)):  # patches
            def patch(a, b, off=.018):
                return cloth(u + (a + .05 * b) * w, v + (b + .06 * a) * h) + V((0, 0, -off))
            for i in range(4):
                for j in range(4):
                    cells = [(i / 4, j / 4), (i / 4 + .25, j / 4), (i / 4 + .25, j / 4 + .25), (i / 4, j / 4 + .25)]
                    sails.face("Canvas", [patch(a, b) for a, b in cells], [(.08 + b * .3, .06 + a * .17) for a, b in cells], [(.93, .78, .6)] * 4, (0, 0, -1))
            rim_ = [(k / 4, 0) for k in range(5)] + [(1, k / 4) for k in range(1, 5)] + [(1 - k / 4, 1) for k in range(1, 5)] + [(0, 1 - k / 4) for k in range(1, 5)]
            tube(sails, [patch(a, b, .02) for a, b in rim_], .013, "Rope", 5, caps=False)
    sails.finish(80)


# --- what's aboard ---------------------------------------------------------------

def firebox(part):
    """The stove's open mouth: brick within, charred logs on a bed of coals, and
    the door swung back. The flames are in the scene (GreatLanternRelit/Fires)."""
    x0, x1, y0, y1, z0, z1 = -.4, .4, 1.4, 1.84, 3.08, 3.86
    for x, way in ((x0, 1), (x1, -1)):
        for i in range(4):  # brick sides, in courses
            for j in range(3):
                a, b = z0 + .04 + (z1 - z0) * j / 3 - .1 * (i % 2), z0 + .04 + (z1 - z0) * (j + 1) / 3 - .1 * (i % 2)
                box(part, (x + way * .002, x + way * .03), (y0 + .11 * i + .004, y0 + .11 * (i + 1) - .004), (max(a, z0) + .005, min(b, z1) - .005), "Slate", times((1.5, .95, .75), chip.uniform(.3, .5)), .008)
    for i in range(4):
        for j in range(4):
            a, b = x0 + .2 * j - .1 * (i % 2), x0 + .2 * (j + 1) - .1 * (i % 2)
            box(part, (max(a, x0) + .005, min(b, x1) - .005), (y0 + .11 * i + .004, y0 + .11 * (i + 1) - .004), (z1 - .04, z1 - .01), "Slate", times((1.5, .95, .75), chip.uniform(.25, .42)), .008)
    for lo, hi, z in ((y0, y0 + .02, 0), (y1 - .02, y1, 0)):
        box(part, (x0, x1), (lo, hi), (z0, z1), "Ink", (.9, .8, .75), .004)
    for _ in range(260):  # coals, hottest in the middle
        x, z = chip.gauss(0, .2), chip.uniform(3.14, 3.74)
        if abs(x) > .36 or not z0 + .06 < z < z1 - .08:
            continue
        r_, hot = chip.uniform(.013, .034), chip.random() < .85 - abs(x)
        y = y0 + .02 + .05 * (1 - (x / .4) ** 2) + chip.uniform(0, .015)
        lathe(part, (x, y, z), [(0, -r_ * .7), (r_, -r_ * .2), (r_ * .8, r_ * .5), (0, r_ * .75)], "Flame" if hot else "Ink", 6, times((1, .5, .2), chip.uniform(.06, .5)) if hot else (1.4, 1.2, 1.1))
    for a, b, r_ in (((-.3, 1.5, 3.36), (.27, 1.52, 3.28), .055), ((-.24, 1.5, 3.56), (.3, 1.49, 3.6), .06), ((-.24, 1.585, 3.62), (.2, 1.6, 3.24), .05)):
        a, b = V(a), V(b)
        run = [a.lerp(b, t) + V((0, .008 * sin(t * 9), 0)) for t in np.linspace(0, 1, 7)]
        tube(part, run, [r_ * q for q in (.96, 1.04, .97, .9, .98, 1.05, .95)], "Cedar", 11, (.13, .105, .1))
        for k in range(16):  # where it has burnt through to red
            p, way = a.lerp(b, chip.uniform(.12, .88)), chip.uniform(-.5, 3.6)
            q = p + V((0, sin(way) * r_ * .93, -cos(way) * r_ * .93))
            long, slip = chip.uniform(.02, .1), V((0, chip.uniform(-.008, .008), chip.uniform(-.004, .004)))
            tube(part, [q - (b - a) * long, q + slip, q + (b - a) * long * .4 - slip, q + (b - a) * long], [.001, chip.uniform(.003, .008), chip.uniform(.002, .006), .001], "Flame", 5, times((1, .36, .1), chip.uniform(.15, .55)), caps=False)
    for lo, hi in (((-.46, -.38), (1.36, 1.88)), ((.38, .46), (1.36, 1.88)), ((-.46, .46), (1.345, 1.42)), ((-.46, .46), (1.82, 1.895))):
        box(part, lo, hi, (3.03, 3.13), "Gilt", bevel=.016)
    for i in range(7):  # a low fender keeps the logs in
        tube(part, [(-.33 + i * .11, 1.41, 3.09), (-.33 + i * .11, 1.5, 3.075)], .009, "Iron", 6)
    tube(part, [(-.38, 1.5, 3.075), (.38, 1.5, 3.075)], .012, "Iron", 7)
    board(part, (-.47, 1.62, 3.0), (-.9, 1.62, 2.84), .46, .045, (.35, 0, -.94), "Iron", shade(1.15, .02), .015)
    board(part, (-.53, 1.62, 2.955), (-.84, 1.62, 2.84), .3, .03, (.35, 0, -.94), "Gilt", bevel=.012)
    for y in (1.48, 1.76):
        tube(part, [(-.465, y - .05, 3.0), (-.465, y + .05, 3.0)], .022, "Gilt", 8)
    lathe(part, (-.86, 1.6, 2.79), [(0, 0), (.026, .01), (.03, .03), (.026, .05), (0, .06)], "Gilt", 10)


def furniture():
    part = Part("Furniture")
    # The stove: squat, round-shouldered and full of character.
    for x in (-.6, .6):
        for z in (3.3, 3.9):
            lathe(part, (x, FLOOR, z), [(.06, 0), (.12, .04), (.06, .16), (.1, .3)], "Gilt", 8)
    for s in (-1, 1):
        box(part, (s * .4, s * .85), (1.28, 1.95), (3.1, 4.1), "Iron", bevel=.09)
    box(part, (-.45, .45), (1.28, 1.4), (3.12, 4.1), "Iron", bevel=.03)
    box(part, (-.45, .45), (1.84, 1.95), (3.12, 4.1), "Iron", bevel=.03)
    box(part, (-.5, .5), (1.3, 1.94), (3.86, 4.09), "Iron", bevel=.03)
    box(part, (-.95, .95), (1.95, 2.1), (3.02, 4.18), "Iron", shade(1.2, .02), .05)
    box(part, (-.9, .9), (1.88, 1.95), (3.05, 4.15), "Gilt")
    for x in (-.42, .42):
        lathe(part, (x, 2.1, 3.55), [(.3, 0), (.3, .03), (.24, .035), (0, .035)], "Iron", 16)
    firebox(part)
    lathe(part, (0, 2.1, 3.85), [(.3, 0), (.34, .1), (.2, .32), (.17, .5), (.17, 6.2), (.24, 6.25), (.24, 6.45), (.17, 6.5)], "Iron", 12)
    for y in (3.0, 4.6, 6.62):
        lathe(part, (0, y, 3.85), [(.17, 0), (.21, .02), (.21, .1), (.17, .12)], "Gilt", 12)
    # Counters either side, a table long enough for everyone.
    for s in (-1, 1):
        for i in range(4):
            z = 1.2 + i * 1.25
            box(part, (s * 5.56, s * 6.4), (FLOOR, 1.82), (z + .02, z + 1.23), "Lining", shade(.9, .1), .04)
            for d in (.33, .92):
                box(part, (s * 5.5, s * 5.57), (1.18, 1.72), (z + d - .24, z + d + .24), "Cedar", shade(.95, .1))
                lathe(part, (s * 5.48, 1.45, z + d + (.16 if d < .6 else -.16)), [(0, -.035), (.035, 0), (0, .035)], "Gilt", 8)
        for i in range(3):
            x = s * (5.6 + i * .29)
            board(part, (x, 1.86, 1.15), (x, 1.86, 6.25), .285, .09, paint="Deck", hewn=.005)
    for i in range(4):
        z = .56 + i * .29
        board(part, (-1.15 - chip.uniform(0, .05), 1.76, z), (2.15 + chip.uniform(0, .05), 1.76, z), .285, .09, paint="Deck", hewn=.007)
    for x in (-.75, 1.75):
        for z in (.68, 1.32):
            lathe(part, (x, FLOOR, z), [(.07, 0), (.1, .06), (.05, .14), (.1, .36), (.06, .56), (.09, .7)], "Slate", 9)
        box(part, (x - .06, x + .06), (1.14, 1.24), (.68, 1.32), "Slate")
    for z in (-.03, 2.02):
        board(part, (-1.05, 1.41, z), (2.05, 1.41, z), .36, .09, paint="Deck", hewn=.008)
        for x in (-.7, 1.7):
            box(part, (x - .05, x + .05), (FLOOR, 1.37), (z - .13, z + .13), "Slate")
    # Bunks: carved boxes with a mattress, a pillow and a rumpled blanket.

    def bunk(x, z, along_z, y=GALLERY):
        w, l = (1.25, 1.95) if along_z else (1.95, 1.15)
        colour = rng.choice([(1, 1, 1), (.95, .75, .7), (.8, .9, .75), (1, .9, .6)])
        box(part, (x, x + w), (y + .05, y + .34), (z, z + l), "Lining", shade(.9, .08), .03)
        box(part, (x + .07, x + w - .07), (y + .3, y + .5), (z + .07, z + l - .07), "Canvas", (.95, .92, .86), .08)
        for a, b in (((x, z), (x + w, z)), ((x, z + l), (x + w, z + l))) if along_z else (((x, z), (x, z + l)), ((x + w, z), (x + w, z + l))):
            board(part, (a[0], y + .45, a[1]), (b[0], y + .45, b[1]), .1, .72, paint="Cedar")
            board(part, (a[0], y + .83, a[1]), (b[0], y + .83, b[1]), .14, .06, paint="Gilt")
        if along_z:
            box(part, (x + .16, x + w - .16), (y + .48, y + .66), (z + .12, z + .52), "Canvas", (1, 1, 1), .08)
            box(part, (x + .03, x + w - .03), (y + .42, y + .58), (z + .72, z + l - .1), "Wool", colour, .07)
        else:
            box(part, (x + .12, x + .52), (y + .48, y + .66), (z + .16, z + l - .16), "Canvas", (1, 1, 1), .08)
            box(part, (x + .72, x + w - .1), (y + .42, y + .58), (z + .03, z + l - .03), "Wool", colour, .07)
    # Along her port side stand carved double bunks: see Things in salt_and_ember.tscn.
    for x in (-3.1, -.98, 1.14):
        bunk(x, 10.55, False)
    bunk(-4.02, 9.5, True, MAIN)
    # The captain's chart table, with a chart curling off its edge.
    for i in range(4):
        z = 8.65 + i * .3
        board(part, (-1.25, 7.46, z), (1.05, 7.46, z), .295, .1, paint="Deck")
    for x in (-1.0, .8):
        for z in (8.7, 9.5):
            lathe(part, (x, MAIN, z), [(.07, 0), (.1, .06), (.05, .16), (.1, .45), (.06, .7), (.09, .82)], "Slate", 9)
    chart = [[V((-.85 + 1.5 * i / 10, 7.525 + .35 * max(0, i / 10 - .8)**1.5 * 4, 8.7 + .85 * j)) for j in (0, 1)] for i in range(11)]
    for i, (a, b) in enumerate(zip(chart, chart[1:])):
        part.face("Canvas", [a[0], b[0], b[1], a[1]], [(i / 16, .03), ((i + 1) / 16, .03), ((i + 1) / 16, .22), (i / 16, .22)], [(1, .95, .82)] * 4, (0, 1, 0))
    for y in (MAIN + .05, 7.25, 7.9, 8.45):
        box(part, (3.62, 4.04), (y, y + .06), (8.0, 11.0), "Cedar")
    for z in (8.0, 9.5, 11.0):
        box(part, (3.6, 4.04), (MAIN, 8.5), (z - .04, z + .04), "Slate")
    for shelf in (MAIN + .11, 7.31, 7.96):
        z = 8.1
        while z < 10.8:
            w, h = rng.uniform(.06, .14), rng.uniform(.3, .46)
            if rng.random() < .78 and abs(z - 9.5) > .16:
                box(part, (3.68, 3.98), (shelf, shelf + h), (z, z + w), rng.choice(["Wool", "Cedar", "Slate", "Canvas"]), shade(.85, .15), .01)
            z += w + .015
    # A chart pinned up on her cabin's side, between two battens.
    for i in range(8):
        for j in range(4):
            four = [V((4.03 - .012 * sin((i + a) * 1.9 + (j + b)), 7.55 + (j + b) * .2, 6.75 + (i + a) * .13)) for a, b in ((0, 0), (1, 0), (1, 1), (0, 1))]
            part.face("Canvas", four, [((i + a) * .055 + .3, (j + b) * .08 + .2) for a, b in ((0, 0), (1, 0), (1, 1), (0, 1))], [(1, .93, .76)] * 4, (-1, 0, 0))
    for y in (7.55, 8.35):
        tube(part, [(4.02, y, 6.69), (4.02, y, 7.85)], .022, "Cedar", 8)
    # The wheel.
    hub, wheel = V((0, HELM + 1.05, 8.7)), Part("Wheel")  # which turns idly: ship_state.gd
    for r, g, paint in ((.72, .05, "Cedar"), (.63, .025, "Gilt"), (.26, .045, "Cedar")):
        tube(wheel, [hub + V((cos(t) * r, sin(t) * r, 0)) for t in np.linspace(0, tau, 29)], g, paint, 8, caps=False)
    for i in range(8):
        d = V((cos(tau * i / 8), sin(tau * i / 8), 0))
        tube(wheel, [hub + d * k for k in (.06, .3, .5, .72, .8, .95, 1.04)], [.03, .045, .025, .03, .028, .05, .02], "Cedar", 7)
    tube(part, [hub + V((0, 0, -.14)), hub + V((0, 0, .14))], .13, "Gilt", 12)
    wheel.finish()
    for z in (8.42, 8.98):
        board(part, (0, HELM, z), (0, hub.y + .1, z), .3, .16, (0, 0, 1), "Slate")
    # Round ports between the bunks and clear of her ribs, seen from both sides.
    for z in (2.575, 5.025, 7.85):
        for depth, way in ((-.06, -1), (.32, 1)):
            p = skin(-1, z, 5.0, depth, 1 if way < 0 else 0)
            ring = [p + V((0, sin(t) * .27, cos(t) * .27)) for t in np.linspace(0, tau, 21)]
            tube(part, ring, .065, "Gilt", 7, caps=False)
            part.face("Pane", ring[:-1], [(0, 0)] * 20, [(1, 1, 1)] * 20, (way, 0, 0))
            for d in (V((0, .27, 0)), V((0, 0, .27))):
                tube(part, [p - d, p + d], .022, "Slate", 5)
    part.finish()



LAMPS = [(0, 2.8, 2.7, 6.6), (1.5, 5.8, 3, 6.3), (0, 3.2, 9, 3.75), (0, 5.9, 9, 6.35), (0, 8.8, 9, 9.05)]


def pan(part, p, r, deep=.09, handle=(0, 1, 0)):
    """A copper pan hung by its handle, turned a little, solid from every side."""
    p, up = V(p), V(handle)
    n, turn = 18, rng.uniform(-.5, .5)
    face = V((sin(turn), 0, cos(turn)))
    side = up.cross(face)
    d = deep
    rings = [(0, 0), (r * .8, 0), (r * .93, d * .12), (r, d), (r * 1.06, d * 1.02), (r * 1.05, d * 1.08), (r * .95, d * 1.04), (r * .88, d * .2), (r * .78, d * .1), (0, d * .1)]
    tint, run = shade(.95, .08), 0
    for (q0, d0), (q1, d1) in zip(rings, rings[1:]):
        far = run + hypot(q1 - q0, d1 - d0)
        for k in range(n):
            t = [tau * (k + j) / n for j in (0, 1)]
            way = [side * cos(q) + up * sin(q) for q in t]
            four = [p - up * r + way[j] * q + face * (d - h) for j, q, h in ((0, q0, d0), (1, q0, d0), (1, q1, d1), (0, q1, d1))]
            if min(q0, q1) == 0:
                four = [four[0], four[2], four[3]] if q0 == 0 else [four[0], four[1], four[2]]
            uv = [(t[0] * r, run), (t[1] * r, run), (t[1] * r, far), (t[0] * r, far)]
            uv = uv if len(four) == 4 else [uv[0], uv[2], uv[3]] if q0 == 0 else uv[:3]
            part.face("Copper", four, uv, [tint] * len(four), (way[0] + way[1]) * (d1 - d0) + face * (q1 - q0) * 2)
        run = far
    tube(part, [p - up * .02 + face * d * .9, p + up * .11 + face * d * .8, p + up * .24], [.014, .011, .016], "Iron", 6)


def jar(part, p, r, h, paint="Glaze", tint=None):
    lathe(part, p, [(0, .003), (r * .7, 0), (r, h * .25), (r * .96, h * .6), (r * .62, h * .85), (r * .7, h), (r * .55, h), (r * .5, h * .9), (0, h * .88)], paint, 12, tint)


def plate(part, p, r, facing):
    """A plate standing on its edge, leaning back against a wall."""
    p, f = V(p), V(facing).normalized()
    side, n = V((0, 1, 0)).cross(f), 16
    up = (V((0, 1, 0)) - f * .22).normalized()
    f = side.cross(up)
    tint = rng.choice([(.95, .97, 1), (.6, .85, .95), (1.1, .8, .6), (1, .95, .8)])
    c = p + up * r
    rings = [[c + (side * cos(tau * k / n) + up * sin(tau * k / n)) * q + f * d for k in range(n)] for q, d in ((r * .6, .006), (r * .66, .012), (r, .028))]
    part.face("Glaze", rings[0], [(.5, .5)] * n, [times(tint, 1.1)] * n, f)
    for a, b, k_ in ((rings[0], rings[1], .7), (rings[1], rings[2], 1)):
        for k in range(n):
            m = (k + 1) % n
            part.face("Glaze", [a[k], a[m], b[m], b[k]], [(k / 40, .1), ((k + 1) / 40, .1), ((k + 1) / 40, .14), (k / 40, .14)], [times(tint, k_)] * 4, f)


def sack(part, p, r, h):
    lathe(part, p, [(0, .01), (r * .9, 0), (r * 1.08, h * .25), (r, h * .6), (r * .45, h * .86), (r * .3, h * .9), (r * .52, h), (0, h * .97)], "Canvas", 12, times((.95, .8, .6), rng.uniform(.8, 1)))
    hoop = [V(p) + V((cos(t) * r * .33, h * .895, sin(t) * r * .33)) for t in np.linspace(0, tau, 11)]
    tube(part, hoop, .016, "Rope", 6, caps=False)


def homely():
    """The things that make her somewhere people live. All out of the way: on
    counters and shelves, on the walls or above your head."""
    part = Part("Homely")
    for x, y, z, top in LAMPS:  # the hooks for the lanterns, which are hung in the scene
        part.sway = lambda p, top=top: (HANGS, max(top - p.y, 0) * (.5 if top - y > 2 else 1))  # in step with the lantern on it; the long one swings half as far
        tube(part, [(x, y + .26, z), (x, top, z)], .014, "Iron", 6)
        part.sway = None
    # Pans on an iron rail over the counters, and ladles between them.
    for s in (-1, 1):
        x = s * 5.35
        for z0, z1 in ((1.35, 3.0), (4.0, 5.75)) if s > 0 else ((1.5, 5.6),):
            tube(part, [(x, 3.12, z0), (x, 3.12, z1)], .017, "Iron", 7)
            for z in (z0 + .05, z1 - .05):
                tube(part, [(x, 3.12, z), (x, 3.87, z)], .013, "Iron", 6)
            z = z0 + .25
            while z < z1 - .2:
                size = rng.uniform(.1, .19)
                part.sway = hangs(3.12)
                pan(part, (x, 2.88, z), size, .05 + size * .25, (0, 1, 0))
                part.sway = None
                z += size + rng.uniform(.16, .26)
    for s in (-1, 1):  # what stands on the counters, back against the lining
        z = 1.35
        while z < 6.05:
            kind, x = rng.random(), s * (6.1 + rng.uniform(-.05, .08))
            if kind < .5:
                jar(part, (x, 1.905, z), rng.uniform(.07, .12), rng.uniform(.18, .34), tint=rng.choice([(1, .95, .85), (.55, .8, .85), (1.1, .7, .45), (.75, .85, .6)]))
            elif kind < .68:
                for q in range(rng.randint(3, 6)):
                    lathe(part, (x, 1.905 + q * .018, z), [(0, .004), (.08, 0), (.125, .02), (.12, .024), (0, .012)], "Glaze", 14, (.95, .95, .92))
            elif kind < .84:
                lathe(part, (x, 1.905, z), [(0, .01), (.12, 0), (.15, .04), (.15, .17), (.16, .18), (.145, .18), (.14, .1), (0, .09)], "Copper", 14)
            else:
                sack(part, (x, 1.905, z), .13, .34)
            z += rng.uniform(.3, .5)
    # A chopping board with a loaf and a knife; a kettle on the stove.
    board(part, (5.62, 1.925, 3.35), (5.62, 1.925, 3.95), .32, .035, paint="Lining", tint=shade(1.25, .03), hewn=.004)
    lathe(part, (5.6, 1.94, 3.58), [(0, 0), (.1, .01), (.13, .05), (.09, .1), (0, .12)], "Deck", 12, (1.1, .75, .45))
    board(part, (5.72, 1.95, 3.75), (5.62, 1.95, 3.9), .035, .012, paint="Iron", tint=(1.5, 1.5, 1.5))
    lathe(part, (.42, 2.135, 3.45), [(0, .01), (.13, 0), (.16, .05), (.13, .15), (.06, .2), (.05, .22), (.02, .23), (.03, .26), (0, .27)], "Iron", 14, (1.3, 1.3, 1.3))
    tube(part, [(.52, 2.2, 3.36), (.62, 2.26, 3.28), (.66, 2.33, 3.25)], [.03, .022, .016], "Iron", 7)
    # Shelves of plates on the pale wall behind the table, bowls set out on it.
    for y, x0, x1 in ((2.5, -.9, 2.5), (3.02, -.9, 2.5)):
        board(part, (x0, y, -.84), (x1, y, -.84), .22, .045, paint="Slate", hewn=.006)
        for x in (x0 + .15, (x0 + x1) / 2, x1 - .15):
            board(part, (x, y - .17, -.93), (x, y - .02, -.8), .05, .05, (1, 0, 0), "Slate")
        x = x0 + .2
        while x < x1 - .15:
            if rng.random() < .62:
                size = rng.uniform(.11, .16)
                plate(part, (x, y + .022, -.8), size, (0, 0, 1))
                x += size * 2 + .03
            else:
                jar(part, (x, y + .022, -.83), .065, rng.uniform(.14, .22), tint=rng.choice([(.55, .8, .85), (1.1, .7, .45), (.95, .95, .9)]))
                x += .19
    for x, z in ((-.55, .72), (.35, 1.28), (1.15, .7), (-.3, 1.27)):
        lathe(part, (x, 1.81, z), [(0, .006), (.045, 0), (.09, .035), (.105, .07), (.095, .07), (.07, .03), (0, .02)], "Glaze", 14, rng.choice([(.6, .85, .9), (1, .95, .85), (1.1, .75, .5)]))
        tube(part, [(x + .06, 1.86, z), (x + .16, 1.9, z + .03)], [.012, .008], "Lining", 6, (1.3, 1.2, 1))
    # Rugs where feet are cold.
    for x0, x1, z0, z1, y, tint in ((-1.6, 1.0, 7.9, 10.1, MAIN, (1, 1, 1)), (-1.3, 1.3, 8.0, 10.0, GALLERY, (.9, .95, 1.1)), (1.55, 4.0, 5.2, 7.0, FLOOR, (1.05, 1, .9))):
        nx, nz = 10, 8

        def lie(i, j):
            return V((x0 + (x1 - x0) * i / nx, y + .022 + .006 * sin(i * 1.7 + j), z0 + (z1 - z0) * j / nz + .02 * sin(i * 1.1)))
        for i in range(nx):
            for j in range(nz):
                band = (.45, .42, .5) if j in (1, 6) or i in (0, nx - 1) else (1.45, 1.5, 1.3) if j in (3, 4) and i % 3 == 1 else (1, 1, 1)
                part.face("Rug", [lie(i, j), lie(i + 1, j), lie(i + 1, j + 1), lie(i, j + 1)], [(i * .11, j * .1), (i * .11 + .11, j * .1), (i * .11 + .11, j * .1 + .1), (i * .11, j * .1 + .1)],
                          [tuple(a * b for a, b in zip(tint, band))] * 4, (0, 1, 0))
    part.finish()


def doors():
    """What opens: each leaf is a mesh of its own, built shut. The scene's locks and
    doors turn them about their hinges."""
    def leaf_(name, x0, x1, z0, z1, y, hinge):
        part = Part(name)
        n = max(2, round((x1 - x0) / .3))
        for i in range(n):  # stout planks, with two battens and an iron strap
            x = x0 + (x1 - x0) * (i + .5) / n
            board(part, (x, y + .06, z0 + .02), (x, y + .06, z1 - .02), (x1 - x0) / n - .012, .07, paint="Deck", hewn=.006)
        for t in (.16, .84):
            z = z0 + (z1 - z0) * t
            board(part, (x0 + .05, y + .0, z), (x1 - .05, y + .0, z), .16, .06, paint="Slate")
            far = x1 - .08 if hinge == x0 else x0 + .08
            board(part, (hinge, y + .104, z), (far, y + .104, z), .075, .014, paint="Iron")
            tube(part, [(hinge, y + .1, z - .09), (hinge, y + .1, z + .09)], .026, "Iron", 8)
        grip = x1 - .16 if hinge == x0 else x0 + .16
        ring = [V((grip + cos(t) * .07, y + .115, z0 + .55 + sin(t) * .07)) for t in np.linspace(0, tau, 15)]
        tube(part, ring, .012, "Iron", 6, caps=False)
        part.finish()
    leaf_("HatchAftIn", 4.66, 5.545, .62, 4.28, MAIN, 4.66)
    leaf_("HatchAftOut", 5.555, 6.44, .62, 4.28, MAIN, 6.44)
    leaf_("HatchForePort", -.74, -.005, -11.18, -7.32, FORE, -.74)
    leaf_("HatchForeStarboard", .005, .74, -11.18, -7.32, FORE, .74)
    for name, x, z, y in (("PadlockAft", 5.55, .74, MAIN), ("PadlockFore", 0, -11.05, FORE)):
        part = Part(name)
        board(part, (x - .2, y + .12, z), (x + .2, y + .12, z), .07, .016, paint="Iron")
        box(part, (x - .06, x + .06), (y + .13, y + .19), (z - .08, z + .05), "Gilt", bevel=.015)
        tube(part, [(x - .035, y + .16, z + .04), (x - .035, y + .16, z + .1), (x, y + .16, z + .13), (x + .035, y + .16, z + .1), (x + .035, y + .16, z + .04)], .012, "Iron", 6)
        part.finish()
    part = Part("CabinDoor")  # hinged at x 1.3
    for i in range(4):
        x = 1.31 + 1.18 * (i + .5) / 4
        board(part, (x, MAIN + .03, 6.27), (x, 8.68, 6.27), .285, .06, (0, 0, 1), "Cedar")
    for y in (MAIN + .3, 8.35):
        for way in (-1, 1):
            board(part, (1.33, y, 6.27 + way * .045), (2.47, y, 6.27 + way * .045), .17, .035, (0, 0, 1), "Slate")
        board(part, (1.3, y, 6.2), (2.0, y, 6.2), .06, .012, (0, 0, 1), "Iron")
    for way in (-1, 1):
        ring = [V((2.36, 7.62 + cos(t) * .07, 6.27 + way * .07 + .02 * way * sin(t / 2))) for t in np.linspace(0, tau, 15)]
        tube(part, ring, .014, "Gilt", 7, caps=False)
    part.finish()


def skinned(part, rings, paint, tint, sides_out=True, fine=1.2):
    """Leather or cloth drawn over a row of closed rings of points."""
    run = chip.random()
    for r0, r1 in zip(rings, rings[1:]):
        n = len(r0)
        c0, c1 = sum(r0, V((0, 0, 0))) / n, sum(r1, V((0, 0, 0))) / n
        far, round_ = run + max((q - p).length for p, q in zip(r0, r1)), 0
        for k in range(n):
            m = (k + 1) % n
            step = ((r0[k] - r0[m]).length + (r1[k] - r1[m]).length) / 2
            out = (r0[k] + r0[m]) / 2 - c0 + (r1[k] + r1[m]) / 2 - c1
            part.face(paint, [r0[k], r1[k], r1[m], r0[m]], [(run / fine, round_ / fine), (far / fine, round_ / fine), (far / fine, (round_ + step) / fine), (run / fine, (round_ + step) / fine)],
                      [tint] * 4, out * (1 if sides_out else -1))
            round_ += step
        run = far


def slab(part, outline, low, high, paint, tint):
    """A flat piece cut to an outline: (x, z) points round it, seen from both faces."""
    tops, lows = [high(x, z) for x, z in outline], [low(x, z) for x, z in outline]
    uv = [(x / 1.2, z / 1.2) for x, z in outline]
    mid = sum(tops, V((0, 0, 0))) / len(tops)
    foot = sum(lows, V((0, 0, 0))) / len(lows)
    part.face(paint, tops, uv, [tint] * len(tops), mid - foot)
    part.face(paint, lows, uv, [tint] * len(lows), foot - mid)
    for k in range(len(outline)):
        m = (k + 1) % len(outline)
        part.face(paint, [lows[k], lows[m], tops[m], tops[k]], [(k * .03, 0), (k * .03 + .03, 0), (k * .03 + .03, .03), (k * .03, .03)],
                  [times(tint, .85)] * 4, (tops[k] + tops[m]) / 2 - mid)


def sea_boot(part, at, toe):
    """One leather boot left standing, its top fallen over and a lace undone."""
    toe = V(toe).normalized()
    side = toe.cross(V((0, 1, 0)))

    def put(x, y, z):  # the higher up the leg, the more it has slumped
        over = max(y - .15, 0)
        return at + toe * (x - over**2 * .7) + V((0, y - over**2 * .3, 0)) + side * (z + over**2 * 1.15)
    hide, worn, sole = (1, 1, 1), (1.25, 1.2, 1.1), (.42, .36, .34)
    # Front and back of the leg and foot in profile, and half its width, top to toe.
    shape = [(.088, .425, -.082, .435, .078), (.083, .395, -.076, .4, .072), (.068, .375, -.066, .38, .06), (.074, .335, -.07, .33, .066), (.063, .3, -.066, .29, .057),
             (.07, .255, -.064, .24, .06), (.06, .22, -.062, .2, .053), (.063, .185, -.062, .155, .051), (.074, .155, -.07, .11, .05), (.1, .13, -.078, .06, .053),
             (.135, .112, -.076, .012, .056), (.17, .1, .02, .004, .057), (.21, .094, .11, .004, .063), (.25, .09, .185, .004, .064), (.285, .076, .235, .004, .056), (.306, .05, .28, .006, .036), (.313, .03, .303, .012, .014)]
    n, rings = 16, []
    for fx, fy, bx, by, w in shape:
        ring = []
        for k in range(n):
            c, s = cos(tau * k / n), sin(tau * k / n)
            c, s = abs(c)**.85 * (1 if c > 0 else -1), abs(s)**.85 * (1 if s > 0 else -1)
            ring.append(put((fx + bx) / 2 + (fx - bx) / 2 * c, (fy + by) / 2 + (fy - by) / 2 * c, w * s))
        rings.append(ring)
    skinned(part, rings[:3], "Leather", worn)
    skinned(part, rings[2:13], "Leather", hide)
    skinned(part, rings[12:], "Leather", times(hide, .8))  # the toe cap, scuffed darker
    part.face("Leather", rings[-1], [(0, 0)] * n, [times(hide, .8)] * n, toe)
    down = []  # the lining, following the leg down into the dark
    for ring in (rings[0], rings[1], rings[3], rings[5], rings[6]):
        middle = sum(ring, V((0, 0, 0))) / n
        down.append([middle + (p - middle) * .84 for p in ring])
    skinned(part, [rings[0], down[0]], "Leather", worn)
    skinned(part, down, "Leather", (.5, .45, .42), False)
    part.face("Ink", down[-1], [(0, 0)] * n, [(1, 1, 1)] * n, (0, 1, 0))
    for ring, thick in ((rings[12], .0045), (rings[2], .006)):  # stitched seams
        tube(part, [p + (p - sum(ring, V((0, 0, 0))) / n).normalized() * .002 for p in ring + ring[:1]], thick, "Leather", 6, times(hide, .6), caps=False)
    # The sole, a welt standing out all round, with a stacked heel and an arch.
    foot = [(-.084, 0), (-.076, .036), (-.045, .054), (0, .054), (.06, .046), (.12, .056), (.19, .071), (.25, .068), (.295, .048), (.32, .016)]
    whole = foot + [(x, -z) for x, z in reversed(foot[1:])]
    slab(part, whole, lambda x, z: put(x, -.016, z), lambda x, z: put(x, .008, z), "Leather", times(sole, 1.25))
    fore, heel = [p for p in whole if p[0] > .1], [p for p in whole if p[0] < .03]
    slab(part, [(x * .985, z * .95) for x, z in fore], lambda x, z: put(x, -.046, z), lambda x, z: put(x, -.015, z), "Leather", sole)
    slab(part, [(x * .97, z * .95) for x, z in heel], lambda x, z: put(x, -.046, z), lambda x, z: put(x, -.015, z), "Leather", sole)
    # The lacing: eyelets up both sides of the front, crossed cords, one end undone.
    holes = [(.118, .134, .03), (.092, .162, .031), (.078, .198, .031), (.075, .236, .034), (.082, .272, .034), (.08, .31, .034)]
    eyes = [[put(x - .004, y, s * w) for s in (-1, 1)] for x, y, w in holes]
    tube(part, [put(x + .001, y, 0) for x, y, _ in [(.135, .1, 0), *((x - .016, y, 0) for x, y, _ in holes), (.082, .4, 0), (.09, .425, 0)]], [.012, .024, .026, .026, .028, .028, .028, .026, .012], "Leather", 8, times(worn, .75))  # the tongue
    for a, b in eyes:
        for p in (a, b):
            tube(part, [p - toe * .004, p + toe * .007], .0085, "Gilt", 7)
    for (a, b), (c, d) in zip(eyes, eyes[1:]):
        for p, q in ((a, d), (b, c)):
            tube(part, [p + toe * .008, (p + q) / 2 + toe * .027 + V((0, .004, 0)), q + toe * .008], .0052, "Rope", 6, (1.1, 1, .85))
    p = eyes[-1][1]
    tube(part, [p + toe * .008, p + toe * .05 + V((0, -.02, 0)), p + toe * .07 + side * .03 + V((0, -.14, 0)), p + toe * .075 + side * .05 - V((0, .27, 0)),
                V((p.x, at.y - .04, p.z)) + toe * .1 + side * .07, V((p.x, at.y - .04, p.z)) + toe * .19 + side * .04, V((p.x, at.y - .04, p.z)) + toe * .23 + side * .09], .005, "Rope", 6, (1.1, 1, .85))
    p = eyes[-1][0]
    tube(part, [p + toe * .008, p + toe * .035 + V((0, -.03, 0)), p + toe * .03 - side * .02 - V((0, .1, 0))], .005, "Rope", 6, (1.1, 1, .85))
    tube(part, [put(-.075, .37, -.012), put(-.1, .42, -.01), put(-.108, .45, 0), put(-.1, .42, .01), put(-.075, .37, .012)], .006, "Leather", 6, times(hide, .7))  # the loop to pull it on by


def written(part, put, lines, wide, step, seed):
    """Lines of handwriting: runs of ink, raised a hair off the page. put(x, y) is a place on it."""
    pen = Random(seed)
    for i in range(lines):
        x, y = pen.uniform(0, .01), -i * step
        last = wide * (pen.uniform(.35, .9) if i == lines - 1 else pen.uniform(.86, 1))
        while x < last - .01:
            long = min(pen.uniform(.014, .045), last - x)
            n = max(2, round(long / .006))
            path = [put(x + long * k / n, y + pen.uniform(-.0022, .0022)) for k in range(n + 1)]
            for p, q in zip(path, path[1:]):  # flat strokes of the pen, lying on the page
                along = (q - p).normalized()
                thick = (put(x, y + .01) - put(x, y)).normalized() * .0012
                part.face("Ink", [p - thick, q - thick, q + thick, p + thick], [(0, 0)] * 4, [(1, 1, 1)] * 4, along.cross(thick))
            x += long + .008


def sheet(part, put, wide, tall, nx=6, ny=4, tint=(1, .95, .82)):
    for i in range(nx):
        for j in range(ny):
            four = [put(wide * a / nx, tall * b / ny) for a, b in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))]
            part.face("Canvas", four, [(a / nx * wide / 2.4 + .3, b / ny * tall / 2.4 + .05) for a, b in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))],
                      [times(tint, .92 + .1 * sin(i * 2.1 + j * 1.3))] * 4, (four[1] - four[0]).cross(four[3] - four[0]))


def lamp_card(part, at):
    """The cook's card for the lamp's supper, pinned to a dark board at a child's height.
    Its words are the game's to show; this is what they look like from across the room."""
    box(part, (at.x - .19, at.x + .19), (at.y - .24, at.y + .24), (at.z - .005, at.z + .022), "Slate", (.75, .7, .7), .006)

    def put(x, y):
        a, b = x / .28, y / .36
        return at + V((x - .14 + .012 * (b - .5), y - .185, .027 + .02 * max(0, .3 - b)**1.3 * (1 + a) + .004 * sin(a * 5)))
    sheet(part, put, .28, .36, 7, 7, (1.12, 1.05, .9))

    def pen(x0, y0, big=1.0):
        return lambda x, y: put(x0 + x * big, y0 + y * big) + V((0, 0, .0018))
    written(part, pen(.03, .325, 1.0), 1, .22, .02, 3)
    written(part, pen(.03, .29), 2, .2, .02, 5)
    written(part, pen(.03, .075), 3, .22, .019, 8)
    # A tomato and a chilli, drawn small in red.
    for x, r in ((.085, .034), (.12, .026)):
        c = put(x, .165 + (r - .034)) + V((0, 0, .002))
        ring = [c + V((cos(t) * r * 1.1, sin(t) * r * .92, 0)) for t in (tau * k / 14 for k in range(14))]
        part.face("Rug", ring, [(cos(tau * k / 14) * .015 + .5, sin(tau * k / 14) * .015 + .09) for k in range(14)], [(1.6, .95, .75)] * 14, (0, 0, 1))
        tube(part, ring + ring[:1], .0014, "Ink", 4, caps=False)
        for t in (.5, 1.2, 1.9, 2.6):
            tube(part, [c + V((0, r * .8, .002)), c + V((cos(t) * r * .5, r * .8 + sin(t) * r * .32, .002))], .0018, "Ink", 4)
    pod = [put(.17 + .055 * t, .2 - .07 * t**1.6) + V((0, 0, .004)) for t in np.linspace(0, 1, 7)]
    tube(part, pod, [.009, .011, .0105, .009, .0065, .004, .001], "Rug", 7, (1.6, .8, .6))
    tube(part, [pod[0], pod[0] + V((-.01, .014, 0))], .0025, "Ink", 5)
    tube(part, [put(.14, .347), put(.14, .347) + V((0, .002, .022))], [.004, .005], "Iron", 6)
    lathe(part, put(.14, .347) + V((0, -.004, .024)), [(0, -.006), (.009, -.003), (.009, .005), (0, .008)], "Gilt", 8)


def stool_over(part, at, turn):
    """A three-legged stool knocked on to its side."""
    along, side = V((cos(turn), 0, sin(turn))), V((-sin(turn), 0, cos(turn)))
    middle = at + V((0, .19, 0))
    # The seat stands on its rim; its legs point along the floor.
    face_ = [(k * tau / 20) for k in range(20)]
    rings = [[middle + along * d + (side * cos(t) + V((0, 1, 0)) * sin(t)) * r for t in face_] for d, r in ((-.024, .165), (-.02, .182), (.016, .185), (.022, .172))]
    skinned(part, rings, "Deck", (.95, .9, .85), fine=2)
    for ring, way in ((rings[0], -along), (rings[-1], along)):
        c = sum(ring, V((0, 0, 0))) / 20
        grain = Grain("Deck", .38)
        part.face("Deck", ring, [grain.at((p - c).dot(side) + .2, (p - c).y + .19) for p in ring], [(.95, .9, .85)] * 20, way)
    ends = []
    for t in (-pi / 2 + 1.05, -pi / 2 - 1.05, pi / 2):
        spoke = side * cos(t) + V((0, 1, 0)) * sin(t)
        foot = middle + along * .42 + spoke * .185
        foot.y = max(foot.y, at.y + .026)
        tube(part, [middle + along * .01 + spoke * .1, (middle + along * .2 + spoke * .14), foot], [.026, .023, .019], "Slate", 8, (1.1, 1, 1))
        ends.append(middle.lerp(foot, .55) + spoke * .035)
    for a, b in zip(ends, ends[1:] + ends[:1]):
        tube(part, [a, b], .011, "Slate", 6)


def log_book(part, at, turn):
    """The ship's log, open where the captain stopped, with its pen and ink."""
    right, near = V((cos(turn), 0, sin(turn))), V((-sin(turn), 0, cos(turn)))
    w, h = .235, .33

    def on(x, y, z):
        return at + right * x + near * z + V((0, y, 0))
    for s in (-1, 1):
        slab(part, [(s * .004, -h / 2 - .012), (s * (w + .014), -h / 2 - .012), (s * (w + .014), h / 2 + .012), (s * .004, h / 2 + .012)],
             lambda x, z: on(x, 0, z), lambda x, z: on(x, .008, z), "Leather", (.9, .75, .7))
        leaf_ = [(0, .024), (.012, .04), (.035, .05), (.075, .05), (.13, .044), (.19, .037), (w, .031)]  # how the pages lie over
        for (x0, y0), (x1, y1) in zip(leaf_, leaf_[1:]):
            four = [on(s * x0, y0, -h / 2), on(s * x1, y1, -h / 2), on(s * x1, y1, h / 2), on(s * x0, y0, h / 2)]
            part.face("Canvas", four, [(x / 2.4 + .4, z / 2.4 + .05) for x, z in ((x0, 0), (x1, 0), (x1, h), (x0, h))], [(1.15, 1.08, .94)] * 4, (0, 1, 0))
            for z in (-h / 2, h / 2):  # the cut edges of the pages
                part.face("Canvas", [on(s * x0, .008, z), on(s * x1, .008, z), on(s * x1, y1, z), on(s * x0, y0, z)], [(x0, 0), (x1, 0), (x1, .03), (x0, .03)], [(.8, .74, .62)] * 4, near * z)
        part.face("Canvas", [on(s * w, .008, -h / 2), on(s * w, .008, h / 2), on(s * w, .031, h / 2), on(s * w, .031, -h / 2)], [(0, 0), (h, 0), (h, .02), (0, .02)], [(.8, .74, .62)] * 4, right * s)

        def lies(x, z):
            x = clamp(abs(x), 0, w)
            i = next(i for i in range(len(leaf_) - 1) if x <= leaf_[i + 1][0] + 1e-6)
            (x0, y0), (x1, y1) = leaf_[i], leaf_[i + 1]
            return y0 + (y1 - y0) * (x - x0) / (x1 - x0)
        start = .03 if s > 0 else -.21
        written(part, lambda x, y: on(start + x, lies(start + x, 0) + .0014, -.13 - y), 13 if s < 0 else 5, .17, .02, 20 + s)
    tube(part, [on(.004, .03, -h / 2 + .02), on(.004, .035, h / 2), on(.012, .006, h / 2 + .035), on(.03, .004, h / 2 + .08)], .004, "Rug", 5, (1.5, .5, .4))  # the ribbon
    # The pen, dropped across the page, and the ink beside it.
    nib, tip = on(.09, .05, .045), on(.26, .085, -.125)
    tube(part, [nib, nib.lerp(tip, .12), nib.lerp(tip, 1)], [.0008, .0032, .0016], "Canvas", 6, (1.15, 1.1, 1))
    way = (tip - nib).normalized()
    wing = way.cross(V((0, 1, 0))).normalized()
    for s in (-1, 1):
        edge = [(.28, 0), (.36, .02), (.55, .031), (.75, .032), (.92, .022), (1.03, .003)]
        for (a, wa), (b, wb) in zip(edge, edge[1:]):
            four = [nib.lerp(tip, a), nib.lerp(tip, b), nib.lerp(tip, b) + (wing * s - way * .5) * wb + V((0, wb * .3, 0)), nib.lerp(tip, a) + (wing * s - way * .5) * wa + V((0, wa * .3, 0))]
            part.face("Canvas", four, [(a, 0), (b, 0), (b, .1), (a, .1)], [(1.2, 1.15, 1.05) if s > 0 else (.95, .92, .9)] * 4, (0, 1, 0))
    lathe(part, on(.36, 0, -.06), [(.036, 0), (.04, .008), (.04, .035), (.022, .046), (.02, .056), (.025, .06), (.015, .06), (.014, .05), (0, .05)], "Glaze", 12, (.35, .42, .55))


def paper(part, at, turn, curl):
    """A page let fall: one corner lifting, a few lines of writing on it."""
    right, near = V((cos(turn), 0, sin(turn))), V((-sin(turn), 0, cos(turn)))
    w, h = .2, .27

    def put(x, y):
        a, b = x / w, y / h
        lift = curl * (max(0, a + b - 1.1) * 1.6)**2 * 2.2 + .004 * sin(a * 4 + turn) + curl * .5 * max(0, .35 - a)
        return at + right * (x - w / 2) - near * (y - h / 2) + V((0, .004 + lift, 0))
    sheet(part, put, w, h, 6, 6, (1.05, 1, .88))
    written(part, lambda x, y: put(.022 + x, h - .04 + y) + V((0, .0016, 0)), 7, .15, .024, round(turn * 10) + 50)


def folded(part, at, wide, deep):
    """A thick wool blanket folded in four, striped at its ends."""
    y, thick = at.y, .042
    for layer in range(4):
        shift = chip.uniform(-.012, .012)
        n, rows = 14, []
        for i in range(n + 1):  # across it, end to end
            x = -wide / 2 + wide * i / n
            sag = .006 * sin(i * 1.3 + layer * 2) - .012 * (abs(2 * i / n - 1))**4
            row = []
            for k in range(12):
                t = tau * k / 12
                c, s = cos(t), sin(t)
                flat = abs(c)**.35 * (1 if c > 0 else -1)
                row.append(V((at.x + x, y + thick / 2 + sag + s * thick / 2 * (1.05 if c < 0 else .95), at.z + shift + flat * deep / 2)))
            rows.append(row)
        for i in range(n):
            stripe = i in (1, 2, n - 3, n - 2)
            skinned(part, rows[i:i + 2], "Rug", (1.55, 1.45, 1.2) if stripe else (1.15, .78, .7), fine=2.4)
        for row, way in ((rows[0], (-1, 0, 0)), (rows[-1], (1, 0, 0))):
            part.face("Rug", row, [(p.z / 2.4, p.y / 2.4) for p in row], [(.9, .65, .6)] * 12, way)
        y += thick - .003


def left_behind():
    """What her crew left: the falls of a boat cut away, one boot, and a place kept
    for a lantern at the supper table."""
    part = Part("LeftBehind")
    for z, long in ((3.3, 1.5), (5.4, 1.05)):  # davits, swung out, their ropes cut through
        foot, head = skin(-1, z, 6.7, .3), skin(-1, z, 6.7, -.85) + V((0, 2.75, 0))
        curve = [V((foot.x, MAIN, z)), V((foot.x, MAIN + 1.7, z)), V((foot.x - .1, MAIN + 2.4, z)), V((foot.x - .5, MAIN + 2.8, z)), head]
        tube(part, curve, [.07, .065, .055, .05, .045], "Iron", 9)
        box(part, (head.x - .05, head.x + .05), (head.y - .3, head.y - .08), (z - .07, z + .07), "Cedar")
        part.sway = hangs(head.y - .2, TRAILS)
        for k in (-.035, .035):
            path = [head + V((k + .03 * sin(q * 4 + z), -.25 - long * q, k + .03 * cos(q * 3))) for q in np.linspace(0, 1, 6)]
            tube(part, path, .017, "Rope", 6)
            for i in range(5):  # the cut end, burst into strands
                a = tau * i / 5
                tube(part, [path[-1], path[-1] + V((cos(a) * .035, -.09, sin(a) * .035))], [.007, .002], "Rope", 4)
        part.sway = None
        end = V((foot.x + .16, MAIN + .04, z + .1))  # and the end that stayed aboard
        tube(part, [V((foot.x + .06, MAIN + 1.0, z)), V((foot.x + .1, MAIN + .4, z + .05)), end, end + V((.35, 0, .12)), end + V((.6, 0, -.1))], .017, "Rope", 6)
    sea_boot(part, V((3.1, MAIN + .046, 1.7)), V((-.62, 0, .78)))
    # A crook to hang him from, small enough for the table, and a scorched bowl by it.
    x, z = 1.95, 1.0
    lathe(part, (x + .18, 1.81, z), [(0, .02), (.07, .02), (.08, 0), (.05, .03), (0, .03)], "Gilt", 12)
    tube(part, [(x + .18, 1.83, z), (x + .18, 2.3, z), (x + .15, 2.38, z), (x + .07, 2.41, z), (x, 2.37, z), (x - .01, 2.33, z), (x + .02, 2.31, z)], .012, "Gilt", 7)
    lathe(part, (1.62, 1.81, .74), [(0, .008), (.05, 0), (.1, .04), (.115, .075), (.105, .075), (.08, .035), (0, .022)], "Glaze", 16, (.32, .27, .25))
    lamp_card(part, V((-1.3, 2.08, -.945)))
    stool_over(part, V((2.72, FLOOR, 2.12)), .5)
    log_book(part, V((-.42, 7.528, 9.22)), .1)
    for x, z, turn, curl in ((-.55, 7.75, .3, .02), (.15, 7.35, 1.9, .035), (.95, 8.1, -.7, .015), (1.55, 7.2, .9, .03),
                             (1.75, 8.75, 2.4, .02), (-1.75, 8.5, -.2, .03), (.62, 7.0, 2.9, .012)):
        rug = .03 if -1.6 < x < 1.0 and z > 7.8 else .008
        paper(part, V((x, MAIN + rug, z)), turn, curl)
    part.finish()
    part = Part("CaptainBlanket")  # to lay over him: a mesh of its own, so it can go from here
    folded(part, V((-3.4, MAIN + .575, 10.98)), .74, .5)
    part.finish()


def belongings():
    """What the crew left by their beds and on the table when they ran."""
    part = Part("Belongings")
    # A shelf over the beds, with books and a ship somebody was building in a bottle.
    y, z = 5.2, 11.42
    box(part, (.35, 1.95), (y - .04, y), (z - .13, z + .2), "Cedar", bevel=.012)
    for x in (.55, 1.75):
        board(part, (x, y - .26, z + .17), (x, y - .03, z - .08), .05, .05, (1, 0, 0), "Cedar", bevel=.01)
    for x, tall, wide, lean, paint in ((.46, .25, .05, 0, "Rug"), (.525, .29, .065, 0, "Leather"), (.6, .23, .045, .05, "Wool"), (.7, .26, .06, .09, "Rug")):
        foot, head = V((x, y, z)), V((x - lean, y + tall, z))
        board(part, foot, head, .19, wide, (1, 0, 0), paint, (1.15, 1.1, 1), .008, 1)
        for k in (.18, .8):  # gilt bands across its spine
            board(part, foot.lerp(head, k) + V((0, 0, -.004)), foot.lerp(head, k + .03) + V((0, 0, -.004)), .19, wide + .001, (1, 0, 0), "Gilt", (1, 1, 1), .008, 1)
        board(part, foot.lerp(head, .04) + V((0, 0, .007)), foot.lerp(head, .96) + V((0, 0, .007)), .185, wide * .68, (1, 0, 0), "Canvas", (1.1, 1.0, .85), .003, 1)
    bottle_ship(part, V((1.38, y, z)))
    # Washing on a line, never taken in.
    a, b = V((-3.3, 5.86, 11.36)), V((.1, 5.8, 11.36))

    def line(q):
        return a.lerp(b, q) + V((0, -.62 * q * (1 - q), 0))
    tube(part, [line(q) for q in np.linspace(0, 1, 15)], .009, "Rope", 5)
    for q, paint, heel in ((.12, "Rug", 1), (.2, "Rug", 1), (.37, "Canvas", -1), (.53, "Wool", 1), (.61, "Wool", 1), (.82, "Rug", -1)):
        sock(part, line(q), paint, heel)
    # A hand of cards stopped halfway, and two mugs gone cold.
    x, y, z = -.62, 1.801, 1.0
    for i in range(9):
        card(part, V((x + chip.uniform(-.006, .006), y + i * .0028, z + chip.uniform(-.006, .006))), .2 + chip.uniform(-.06, .06), False)
    for i in range(5):  # one hand, put down in a fan
        card(part, V((x - .24 + i * .034, y + i * .0022, z - .24 + .009 * (i - 2)**2)), .34 - i * .17, True, i)
    for i, (dx, dz, turn) in enumerate(((.1, .02, -.5), (.15, .07, .35), (.07, .11, 1.2), (.13, -.06, .9), (.02, .16, -1.0))):  # and one thrown
        card(part, V((x + dx, y + i * .0022, z + dz)), turn, i % 2 == 0, i + 1)
    for dx, dz, tint, turn in ((-.26, .16, (.5, .7, .85), 2.4), (-.4, -.2, (1.0, .62, .4), 3.4)):
        mug(part, V((x + dx, y, z + dz)), tint, turn)
    part.finish()


def bottle_ship(part, at):
    """A little cutter in a corked bottle, lying in its cradle."""
    for s in (-.1, .1):
        box(part, (at.x + s - .013, at.x + s + .013), (at.y, at.y + .045), (at.z - .07, at.z + .07), "Cedar", (.8, .7, .6), .005)
    mid, way = at + V((0, .115, 0)), V((1, 0, 0))
    hull = [mid + way * q for q in (-.105, -.07, 0, .06, .1)]
    tube(part, [p + V((0, -.035, 0)) for p in hull], [.006, .02, .026, .018, .003], "Cedar", 8, (1.1, .6, .5))
    tube(part, [mid + V((-.005, -.03, 0)), mid + V((-.005, .066, 0))], .003, "Cedar", 5)
    for four in (((-.07, -.004), (-.012, -.004), (-.012, .058), (-.05, .035)), ((.0, -.004), (.075, -.008), (.002, .058))):
        sail = [mid + V((x, h, .004)) for x, h in four]
        for out in (-1, 1):
            part.face("Canvas", sail, [(x, h) for x, h in four], [(1.3, 1.25, 1.1)] * len(four), (0, 0, out))
    # The glass is only drawn as the light catches it: rings, a neck, a few long glints.
    for q, wide in ((-.155, .055), (.13, .07), (.185, .03)):
        ring = [mid + V((q, cos(k) * wide, sin(k) * wide)) for k in np.linspace(0, tau, 19)]
        tube(part, ring, .0045, "Glaze", 6, (.62, .95, .85), caps=False)
    for k in (.45, -.9, 2.6):
        glint = [mid + V((x, cos(k) * w, -abs(sin(k)) * w)) for x, w in ((-.155, .055), (-.13, .07), (.13, .07), (.17, .035), (.235, .028))]
        tube(part, glint, .0032, "Glaze", 6, (.75, 1.05, .95))
    tube(part, [mid + V((.215, 0, 0)), mid + V((.262, 0, 0))], [.026, .029], "Cedar", 9, (1.3, 1.05, .8))


def sock(part, peg, paint, heel):
    """A knitted sock hung by its cuff."""
    part.sway = hangs(peg.y)
    long, tint = chip.uniform(.29, .34), (1.15, 1.1, 1.05)
    path = [peg + V((0, .012, 0)), peg + V((0, -.05, 0)), peg + V((0, -long * .6, 0)), peg + V((heel * .008, -long, 0)), peg + V((heel * .055, -long - .05, 0)),
            peg + V((heel * .12, -long - .06, 0)), peg + V((heel * .165, -long - .055, 0))]
    tube(part, path[:2], [.05, .054], paint, 9, times(tint, .78))
    tube(part, path[1:], [.051, .048, .055, .053, .046, .02], paint, 9, tint)
    tube(part, [peg + V((0, -.03, -.035)), peg + V((0, .035, -.012))], [.008, .006], "Cedar", 5, (1.3, 1.1, .85))
    part.sway = None


def card(part, at, turn, up, spots=0):
    """A playing card: its face with a few red or black pips, or its patterned back."""
    right, near = V((cos(turn), 0, sin(turn))), V((-sin(turn), 0, cos(turn)))
    w, h = .031, .046

    def on(x, z, lift=.0):
        return at + right * x + near * z + V((0, .002 + lift, 0))
    slab(part, [(-w, -h), (w, -h), (w, h), (-w, h)], lambda x, z: on(x, z, -.002), lambda x, z: on(x, z), "Canvas", (1.3, 1.22, 1.05))
    if not up:
        part.face("Rug", [on(-w * .82, -h * .87, .0006), on(w * .82, -h * .87, .0006), on(w * .82, h * .87, .0006), on(-w * .82, h * .87, .0006)],
                  [(0, 0), (.05, 0), (.05, .08), (0, .08)], [(1.1, .5, .5)] * 4, (0, 1, 0))
        return
    red = spots % 2 == 0
    places = [(0, 0), (-.013, -.026), (.013, .026), (.013, -.026), (-.013, .026)][:spots + 1]
    for x, z in places:
        pip = [on(x, z - .0085, .0006), on(x + .006, z, .0006), on(x, z + .0085, .0006), on(x - .006, z, .0006)]
        part.face("Wool" if red else "Ink", pip, [(0, 0), (.01, 0), (.01, .01), (0, .01)], [(1.3, .25, .2) if red else (1, 1, 1)] * 4, (0, 1, 0))


def mug(part, at, tint, turn):
    lathe(part, at, [(0, .004), (.04, 0), (.045, .012), (.043, .09), (.047, .1), (.041, .1), (.037, .07), (0, .068)], "Glaze", 16, tint)
    way = V((cos(turn), 0, sin(turn)))
    tube(part, [at + way * r + V((0, y, 0)) for r, y in ((.04, .082), (.07, .08), (.08, .055), (.068, .028), (.04, .022))], .0075, "Glaze", 6, tint)


# --- the ghost --------------------------------------------------------------------

def strands(part, p, long, n=4, spread=.13):
    """A clump of hanging weed: many fine threads, and a few flat leaves among them."""
    p = V(p)
    part.sway = hangs(p.y, TRAILS)
    for _ in range(n * 2 + 2):
        q = p + V((dice.uniform(-spread, spread) * .3, dice.uniform(-.02, .05), dice.uniform(-spread, spread) * 1.25))
        drop, lean, lean2, turn = long * dice.uniform(.3, 1), dice.uniform(-.05, .05), dice.uniform(-.12, .12), dice.uniform(0, 6)
        path = [q + V((lean * k, -drop * k, lean2 * k + .035 * sin(k * 5 + turn) * k)) for k in (0, .3, .65, 1)]
        r = dice.uniform(.005, .013)
        tube(part, path, [r * .7, r, r * .8, .001], "Moss", 3, times((1, 1, 1), dice.uniform(.55, 1.05)), caps=False)
    for _ in range(max(1, n // 2)):
        leaf(part, p + V((dice.uniform(-.03, .03), 0, dice.uniform(-spread, spread))), long * dice.uniform(.5, 1.1), dice.uniform(.018, .034))
    part.sway = None


def leaf(part, p, long, wide):
    """One ribbon of kelp, crimped along its edges and seen from both sides."""
    turn, curl = dice.uniform(-.9, .9), dice.uniform(0, 6)
    side, face, n = V((sin(turn), 0, cos(turn))), V((cos(turn), 0, -sin(turn))), 5
    rows = []
    for k in range(n + 1):
        t = k / n
        middle = p + V((0, -long * t, 0)) + side * (.05 * sin(t * 4 + curl) * t) + face * (.03 * sin(t * 5 + curl))
        half_ = wide * (.35 + 1.1 * t) * (1 - t ** 5)
        rows.append([middle - side * half_ + face * (.012 * sin(k * 2.4 + curl)), middle, middle + side * half_ + face * (.012 * cos(k * 2.1 + curl))])
    tint = times((1.05, 1.1, .8), dice.uniform(.65, 1.05))
    for way in (1, -1):
        for k in range(n):
            for m in (0, 1):
                four = [rows[k][m], rows[k][m + 1], rows[k + 1][m + 1], rows[k + 1][m]]
                part.face("Moss", [q + face * .0012 * way for q in four], [(m * .04, k * .06), (m * .04 + .04, k * .06), (m * .04 + .04, k * .06 + .06), (m * .04, k * .06 + .06)],
                          [times(tint, .8 if m == 0 else 1)] * 4, face * way)


def overgrowth():
    """Weed, shells and trailing rope. Nothing hangs where you walk."""
    part = Part("Overgrowth")
    part.only = "Ghost"
    for side in (-1, 1):
        for _ in range(70):  # weed under the lowest wale
            z = dice.uniform(-15.8, 11.8)
            strands(part, skin(side, z, .6, -.11), dice.uniform(.3, .85), 4)
        for _ in range(26):  # and trailing from the higher ones
            z = dice.uniform(-15, 11.6)
            strands(part, skin(side, z, dice.choice((3.0, 4.35) if z < -1 else (3.0, 4.35, 7.35)), -.08), dice.uniform(.15, .5), 3)
        for _ in range(34):  # shells in families
            z, level = dice.uniform(-15.5, 11.5), dice.uniform(-.5, 1.7)
            for _ in range(dice.randint(6, 13)):
                a, b = clamp(z + dice.gauss(0, .1), -16, 11.8), level + dice.gauss(0, .07)
                p, r = skin(side, a, b, -.01), .01 + .028 * dice.random() ** 2
                tube(part, [p, p + outward(side, a).normalized() * r * .8], [r, r * .45], "Shell", 7, times((1, 1, 1), dice.uniform(.7, 1)))
    for _ in range(22):  # across her stern
        x = dice.uniform(-5.6, 5.6)
        strands(part, (x, dice.choice((.7, 3.1, 6.85)), 12.45 if abs(x) > 1 else 13.45), dice.uniform(.4, 1.1), 3)
    heel, tip = V((0, 7.2, -13.2)), V((0, HOOK + .3, LAMP_Z - .3))
    for i in range(20):  # the long spar, on either side of the walkway
        q = heel.lerp(tip, .12 + .8 * i / 20)
        strands(part, q + V((dice.choice((-.3, .3)), -.2, 0)), dice.uniform(.3, .75), 4, .1)
    for i in range(34):  # a green fringe round the lantern's eaves, thin over the way in
        a = pi / 2 + tau * (i + .5) / 34
        if abs(sin(a / 2 - pi / 4)) < .14:
            continue
        strands(part, (cos(a) * 3.22, 9.14, LAMP_Z + sin(a) * 3.22), dice.uniform(.35, 1.5), 4, .12)
        strands(part, (cos(a) * 2.6, 5.2, LAMP_Z + sin(a) * 2.6), dice.uniform(.3, .9), 3, .12)
    for y, w in ((16.9, 6), (22.2, 4.2)):  # rigging parted and left to swing
        for _ in range(4):
            x = dice.uniform(-w, w)
            top = V((x, y + cant(y) * x, 4.15))
            long = dice.uniform(1.5, 4)
            part.sway = hangs(top.y, TRAILS)
            tube(part, [top + V((.25 * sin(k * 3), -long * k, .2 * sin(k * 4))) for k in np.linspace(0, 1, 7)], .026, "Rope", 5)
    part.finish()


def shadows():
    """How closed-in every corner is, baked into the colour's fourth channel. The
    ghost's torn pieces and the kept ship's whole ones never darken each other."""
    scene = bpy.context.scene
    scene.render.engine, scene.cycles.samples, scene.cycles.device = "CYCLES", 48, "CPU"
    scene.world = scene.world or bpy.data.worlds.new("Air")
    scene.world.light_settings.distance = 1.3
    things = list(bpy.context.collection.objects)
    for thing in things:
        thing.data.color_attributes.new("Shut", "FLOAT_COLOR", "CORNER")
        thing.data.color_attributes.active_color = thing.data.color_attributes["Shut"]
    for only in ("Ghost", "Kept"):
        for thing in things:
            thing.hide_render = thing.name.endswith("Ghost" if only == "Kept" else "Kept") or thing.name.startswith("Overgrowth") and only == "Kept"
            wanted = thing.name.endswith("Ghost") if only == "Ghost" else not thing.name.endswith("Ghost")
            thing.select_set(wanted)
            if wanted:
                bpy.context.view_layer.objects.active = thing
        bpy.ops.object.bake(type="AO", target="VERTEX_COLORS")
    for thing in things:
        mesh = thing.data
        n = len(mesh.loops) * 4
        shut, col = np.empty(n, np.float32), np.empty(n, np.float32)
        mesh.color_attributes["Shut"].data.foreach_get("color", shut)
        mesh.color_attributes["Col"].data.foreach_get("color", col)
        col[3::4] = 1 if thing.name.startswith("Sails") else np.clip(shut[0::4], .12, 1)
        mesh.color_attributes["Col"].data.foreach_set("color", col)
        mesh.color_attributes.remove(mesh.color_attributes["Shut"])
        mesh.color_attributes.active_color = mesh.color_attributes["Col"]
        mesh.color_attributes.render_color_index = 0


def outline():
    """The shape of her side as numbers, for what hangs on it (HullOutline)."""
    z0, step, low, up, rows = -15.0, .5, 0.0, .25, 34
    zs = [z0 + step * i for i in range(55)]
    rims = [skin(1, z, 4.7 if z < -1.1 else 7.7 if z < 6.2 else 10.4).y + .14 for z in zs]
    wide = [skin(1, z, (low + up * j + sheer(z) * -1 / 5.7) / (1 + sheer(z) / 5.7)).x if low + up * j <= top + up else 0 for z, top in zip(zs, rims) for j in range(rows)]
    text = """[gd_resource type="Resource" script_class="HullOutline" format=3]

[ext_resource type="Script" path="res://scripts/ship/hull_outline.gd" id="1"]

[resource]
script = ExtResource("1")
start_z = %s
step = %s
rims = PackedFloat32Array(%s)
low_y = %s
height_step = %s
heights = %d
widths = PackedFloat32Array(%s)
""" % (z0, step, ", ".join("%.4f" % r for r in rims), low, up, rows, ", ".join("%.4f" % w for w in wide))
    (OUT.parents[2] / "data/ship/salt_and_ember_outline.tres").write_text(text, newline="\n")


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    make_paints()
    for build in (hull, lining, decks, rooms, stern, bow, lantern, rig, furniture, homely, overgrowth, doors, left_behind, belongings):
        build()
    outline()
    shadows()
    for thing in bpy.context.collection.objects:
        print(thing.name, sum(len(p.vertices) - 2 for p in thing.data.polygons), "triangles")
    bpy.ops.export_scene.gltf(filepath=str(OUT / "salt_and_ember.glb"), export_format="GLB", export_animations=False,
                              export_apply=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False)
