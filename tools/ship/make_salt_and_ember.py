"""Build the reimagined Salt and Ember, plank by plank.

Blender 4.4: blender -b -t 4 -P tools/ship/make_salt_and_ember.py

Everything below is in the ship's own space, as in Godot: metres, x starboard,
y up from the water, the bow at -z. The rooms, decks and stairs sit exactly on
the blocks of scenes/workshop/ship_hearth_walkthrough.tscn, which stay the
collision. Each wood is a sheet of eight hand-painted boards; a board picks one
row, and its worn edges take the bright line along the row's top.

With `-- --ghost` it builds her as she's found in the fog instead: the same
boards, silvered, torn and hung with weed. Anything the ghost alone needs draws
on its own dice, so every plank of the two ships matches.
"""
from math import atan2, cos, hypot, pi, sin, tau
from pathlib import Path
from random import Random
import sys

import bpy
import bmesh
import numpy as np
from mathutils import Vector as V

OUT = Path(__file__).resolve().parents[2] / "assets/placeholder/ship"
FLOOR, GALLERY, MAIN, HELM, FORE = 1.0, 3.9, 6.6, 9.3, 3.6
BOW, STERN = -15.5, 12.0
ROWS = 8
rng = Random(41)
GHOST = "--ghost" in sys.argv
dice = Random(17)

# name: dark, body, light (sRGB), roughness, metal
PAINTS = {
    "Cedar": ((104, 42, 24), (171, 78, 34), (214, 118, 54), .85, 0),
    "Lining": ((78, 34, 22), (128, 60, 32), (168, 88, 46), .9, 0),
    "Deck": ((106, 54, 32), (158, 90, 50), (196, 126, 76), .85, 0),
    "Slate": ((36, 29, 35), (64, 53, 58), (102, 84, 82), .85, 0),
    "Gilt": ((150, 82, 24), (222, 146, 46), (255, 208, 112), .55, .15),
    "Canvas": ((176, 146, 108), (222, 198, 156), (246, 230, 194), .95, 0),
    "Rope": ((92, 62, 38), (150, 108, 66), (196, 154, 100), .95, 0),
    "Wool": ((30, 62, 76), (48, 98, 110), (92, 146, 146), .95, 0),
}
PLAIN = {"Glass": ((40, 46, 60), .5), "Pane": ((150, 128, 92), .2), "Ink": ((22, 17, 22), .9)}

FRESH = dict(PAINTS)
if GHOST:
    PAINTS |= {
        "Cedar": ((56, 42, 44), (120, 97, 85), (178, 160, 140), .95, 0),
        "Lining": ((44, 33, 35), (90, 69, 61), (136, 113, 98), .95, 0),
        "Deck": ((72, 58, 56), (126, 108, 96), (178, 162, 146), .95, 0),
        "Slate": ((34, 31, 37), (64, 62, 67), (108, 110, 112), .95, 0),
        "Gilt": ((66, 54, 38), (134, 108, 62), (198, 168, 102), .8, .1),
        "Canvas": ((98, 98, 100), (164, 160, 150), (208, 204, 192), .95, 0),
        "Rope": ((54, 48, 44), (100, 90, 78), (146, 134, 118), .95, 0),
        "Wool": ((40, 50, 56), (76, 92, 96), (118, 136, 134), .95, 0),
        "Moss": ((24, 48, 44), (54, 98, 78), (122, 158, 108), .95, 0),
        "Shell": ((84, 78, 74), (136, 128, 114), (182, 174, 156), .9, 0),
    }
    PLAIN |= {"Glass": ((66, 82, 82), .7), "Pane": ((56, 70, 78), .35)}


# --- paint -----------------------------------------------------------------

def wash(r, nx, ny, u, v):
    """Soft tiling noise: nx by ny blobs over the sheet."""
    field = r.normal(size=(ny, nx))
    a, b = u * nx, v * ny
    i, j = np.floor(a).astype(int), np.floor(b).astype(int)
    s, t = a - i, b - j
    s, t = s * s * (3 - 2 * s), t * t * (3 - 2 * t)
    top = (1 - s) * field[j % ny, i % nx] + s * field[j % ny, (i + 1) % nx]
    low = (1 - s) * field[(j + 1) % ny, i % nx] + s * field[(j + 1) % ny, (i + 1) % nx]
    return (1 - t) * top + t * low


def step(x, edge, soft):
    t = np.clip((x - edge) / soft, 0, 1)
    return (t * t * (3 - 2 * t))[..., None]


def sheet(name, dark, body, light, n=1024):
    """Eight boards, laid in with a flat brush: a body colour, long strokes of
    light and dark over it, a dry bright edge on top and a dark one beneath."""
    r = np.random.default_rng(sum(map(ord, name)))
    y, x = np.mgrid[:n, :n] / n
    dark, body, light = (np.array(c) / 255 for c in (dark, body, light))
    bend = y + .006 * wash(r, 5, 9, x, y)
    long = wash(r, 5, 48, x, bend)
    stroke = wash(r, 9, 120, x + .02 * wash(r, 7, 7, x, y), bend)
    hair = wash(r, 22, 300, x, bend)
    pool = wash(r, 7, 16, x, y)
    tone = .55 * long + .5 * stroke + .16 * hair + .45 * pool
    row = np.floor(y * ROWS).astype(int)
    v = y * ROWS - row
    tone += r.normal(size=ROWS)[row] * .22
    rgb = np.broadcast_to(body, (n, n, 3)).copy()
    rgb += (dark - body) * .62 * step(-tone, .3, .55)
    rgb += (light - body) * .55 * step(tone, .3, .5)
    rgb += (light - rgb) * .4 * step(tone, .95, .25)
    broken = .5 + .5 * np.tanh(1.6 * wash(r, 14, 16, x, y) + .9)
    rgb += (light * 1.05 - rgb) * (step(v, .87, .05) * broken[..., None]) * .85
    rgb += (dark * .8 - rgb) * step(-v, -.11, .08) * .7
    if GHOST:  # what the years left: old paint in patches, salt, green on the gold
        peel = wash(r, 6, 20, x, bend) + .45 * wash(r, 26, 70, x, bend)
        if name in ("Cedar", "Lining", "Gilt", "Wool"):
            old = [np.array(c) / 255 for c in FRESH[name][:3]]
            rich = old[1] + (old[2] - old[1]) * .5 * step(tone, .3, .5) + (old[0] - old[1]) * .6 * step(-tone, .3, .55)
            rgb += (rich * .86 - rgb) * step(peel, .3 if name == "Lining" else .5, .3) * (.62 if name == "Lining" else .75)
        if name == "Gilt":
            rgb += (np.array((88, 148, 134)) / 255 - rgb) * step(-peel, .5, .3) * .7
        if name not in ("Moss", "Shell"):
            rgb += (np.array((204, 210, 204)) / 255 - rgb) * step(wash(r, 9, 40, x, bend) + .5 * hair, .95, .5) * (.13 if name in ("Lining", "Deck", "Wool") else .36)
    if name == "Canvas":  # sewn cloths instead of boards: seams only
        rgb += (dark - rgb) * .35 * step(-np.abs(v - .5), -.03, .02)
    return np.clip(rgb, 0, 1)


def make_paints():
    for name, (dark, body, light, rough, metal) in PAINTS.items():
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        shader = mat.node_tree.nodes["Principled BSDF"]
        shader.inputs["Roughness"].default_value = rough
        shader.inputs["Metallic"].default_value = metal
        pixels = sheet(name, dark, body, light)
        n = len(pixels)
        image = bpy.data.images.new(name.lower() + "_boards", n, n)
        image.pixels.foreach_set(np.dstack((pixels, np.ones((n, n)))).astype(np.float32).ravel())
        image.update()
        image.pack()
        node = mat.node_tree.nodes.new("ShaderNodeTexImage")
        node.image = image
        mat.node_tree.links.new(node.outputs[0], shader.inputs["Base Color"])
        mat.use_backface_culling = name not in ("Canvas",)
    for name, (rgb, rough) in PLAIN.items():
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        shader = mat.node_tree.nodes["Principled BSDF"]
        shader.inputs["Base Color"].default_value = (*((c / 255) ** 2.2 for c in rgb), 1)
        shader.inputs["Roughness"].default_value = rough
        mat.use_backface_culling = True
        if name == "Glass":
            shader.inputs["Alpha"].default_value = .5 if GHOST else .3
            mat.use_backface_culling = False


# --- the workshop: pieces of timber ------------------------------------------

class Part:
    """One named mesh. Faces are turned to look along the way they're told."""

    def __init__(self, name):
        self.name, self.points, self.faces, self.slots = name, [], [], []
        self.uvs, self.tints = [], []

    def face(self, paint, pts, uvs, tints, out):
        pts = [V(p) for p in pts]
        normal = V((0, 0, 0))
        for a, b in zip(pts, pts[1:] + pts[:1]):
            normal += a.cross(b)
        order = range(len(pts)) if normal.dot(V(out)) >= 0 else range(len(pts) - 1, -1, -1)
        base = len(self.points)
        self.points += [(p.x, -p.z, p.y) for p in pts]
        self.faces.append([base + i for i in order])
        self.uvs += [uvs[i] for i in order]
        self.tints += [tints[i] for i in order]
        self.slots.append(paint)

    def finish(self, smooth=38):
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata(self.points, [], self.faces)
        names = list(dict.fromkeys(self.slots))
        for name in names:
            mesh.materials.append(bpy.data.materials[name])
        for poly, slot in zip(mesh.polygons, self.slots):
            poly.material_index = names.index(slot)
            poly.use_smooth = True
        # Adding a layer moves the others, so make both before holding either.
        mesh.uv_layers.new(name="UVMap")
        mesh.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
        uv, colour = mesh.uv_layers["UVMap"], mesh.color_attributes["Col"]
        for i, (st, tint) in enumerate(zip(self.uvs, self.tints)):
            uv.data[i].uv = st
            colour.data[i].color = (*(max(0, min(1, c)) for c in tint), 1)
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.0004)
        bm.to_mesh(mesh)
        bm.free()
        mesh.set_sharp_from_angle(angle=smooth * pi / 180)
        thing = bpy.data.objects.new(self.name, mesh)
        bpy.context.collection.objects.link(thing)


def shade(base=.92, spread=.12):
    """A board's own colour: a little lighter, darker, redder or cooler."""
    k, warm = base + rng.uniform(-spread, spread * .6), rng.uniform(-.05, .05)
    return (k * (1 + warm), k, k * (1 - warm))


def times(tint, k):
    return tuple(c * k for c in tint)


def board(part, a, b, width, thick, up=(0, 1, 0), paint="Cedar", tint=None, bevel=.022, end=.7):
    """A straight board from a to b, its worn corners catching the light."""
    a, b = V(a), V(b)
    along = (b - a).normalized()
    up = V(up)
    across = along.cross(up).normalized()
    up = across.cross(along).normalized()
    w, h = width / 2, thick / 2
    c = min(bevel, w * .6, h * .6)
    ring = [(-w + c, h), (w - c, h), (w, h - c), (w, -h + c), (w - c, -h), (-w + c, -h), (-w, -h + c), (-w, h - c)]
    tint = tint or shade()
    row, start, length = rng.randrange(ROWS), rng.random(), (b - a).length
    lip = min(.05, length * .2)
    stops = [(0, end), (lip, 1), (length - lip, 1), (length, end)]
    at = [[a + along * d + across * x + up * y for x, y in ring] for d, _ in stops]
    for i in range(8):
        j = (i + 1) % 8
        out = across * (ring[i][0] + ring[j][0]) / w + up * (ring[i][1] + ring[j][1]) / h
        flat = i % 2 == 0
        lo, hi = ((row + .08) / ROWS, (row + .97) / ROWS) if flat else ((row + .9) / ROWS, (row + .97) / ROWS)
        for k in range(3):
            u0, u1 = start + stops[k][0] / 4, start + stops[k + 1][0] / 4
            t0, t1 = times(tint, stops[k][1]), times(tint, stops[k + 1][1])
            part.face(paint, [at[k][i], at[k + 1][i], at[k + 1][j], at[k][j]],
                      [(u0, lo), (u1, lo), (u1, hi), (u0, hi)], [t0, t1, t1, t0], out)
    for k, way in ((0, -along), (3, along)):
        uv = [(start + x * .2, (row + .5 + y / max(thick, width) * .3) / ROWS) for x, y in ring]
        part.face(paint, at[k], uv, [times(tint, end * .9)] * 8, way)


def box(part, x, y, z, paint="Cedar", tint=None, bevel=.025):
    """A box between pairs of x, y and z, as one board along its longest side."""
    size = [abs(p[1] - p[0]) for p in (x, y, z)]
    mid = [(p[0] + p[1]) / 2 for p in (x, y, z)]
    k = size.index(max(size))
    a, b = list(mid), list(mid)
    a[k], b[k] = a[k] - size[k] / 2, b[k] + size[k] / 2
    if k == 1:
        board(part, a, b, size[0], size[2], (0, 0, 1), paint, tint, bevel, .85)
    else:
        board(part, a, b, size[2] if k == 0 else size[0], size[1], (0, 1, 0), paint, tint, bevel, .85)


def tube(part, path, radii, paint="Rope", sides=8, tint=None, caps=True):
    """A round spar, rope or bent bar through points, each with its thickness."""
    path = [V(p) for p in path]
    radii = radii if isinstance(radii, (list, tuple)) else [radii] * len(path)
    tint = tint or shade(.95, .05)
    row, d, rings, across = rng.randrange(ROWS), rng.random(), [], None
    for i, p in enumerate(path):
        way = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        across = way.orthogonal() if across is None else across - way * across.dot(way)
        across.normalize()
        over = way.cross(across)
        d += 0 if i == 0 else (p - path[i - 1]).length / 4
        rings.append((d, [p + (across * cos(t) + over * sin(t)) * radii[i] for t in (tau * k / sides for k in range(sides))]))
    for i, ((d0, r0), (d1, r1)) in enumerate(zip(rings, rings[1:])):
        for k in range(sides):
            m = (k + 1) % sides
            v0, v1 = ((row + .1 + .8 * abs(1 - 2 * q / sides)) / ROWS for q in (k, k + 1))
            part.face(paint, [r0[k], r1[k], r1[m], r0[m]], [(d0, v0), (d1, v0), (d1, v1), (d0, v1)],
                      [tint] * 4, (r0[k] + r0[m]) / 2 - path[i] + (r1[k] + r1[m]) / 2 - path[i + 1])
    if caps:
        for ring, way in ((rings[0], path[0] - path[1]), (rings[-1], path[-1] - path[-2])):
            part.face(paint, ring[1], [(ring[0], (row + .5) / ROWS)] * sides, [times(tint, .85)] * sides, way)


def lathe(part, centre, profile, paint="Cedar", sides=12, tint=None, arc=(0, tau), inside=False):
    """A turned shape: (radius, height) pairs spun about an upright line."""
    centre, tint, row = V(centre), tint or shade(.95, .06), rng.randrange(ROWS)
    a0, a1 = arc
    spun = [[centre + V((cos(t) * r, y, sin(t) * r)) for t in (a0 + (a1 - a0) * k / sides for k in range(sides + 1))]
            for r, y in profile]
    d = 0
    for (p, lo), (q, hi) in zip(zip(profile, spun), zip(profile[1:], spun[1:])):
        run = hypot(q[0] - p[0], q[1] - p[1])
        for k in range(sides):
            t = a0 + (a1 - a0) * (k + .5) / sides
            out = V((cos(t) * (q[1] - p[1]), p[0] - q[0], sin(t) * (q[1] - p[1])))
            if out.length < 1e-6:
                continue
            u0, u1 = (k * (a1 - a0) / sides * max(p[0], q[0]) / 4 for k in (k, k + 1))
            v0, v1 = ((row + .12 + .8 * min(1, e / max(.5, d + run))) / ROWS for e in (d, d + run))
            part.face(paint, [lo[k], lo[k + 1], hi[k + 1], hi[k]], [(u0, v0), (u1, v0), (u1, v1), (u0, v1)],
                      [tint] * 4, out * (-1 if inside else 1))
        d += run


def sweep(part, path, side, width, thick, paint="Gilt", tint=None):
    """A moulding laid along a path that lies in an upright plane."""
    path, side = [V(p) for p in path], V(side).normalized()
    tint, row, d, rings = tint or shade(.97, .04), rng.randrange(ROWS), 0, []
    w, h = width / 2, thick / 2
    c = min(w, h) * .45
    shape = [(-w + c, h), (w - c, h), (w, h - c), (w, -h + c), (w - c, -h), (-w + c, -h), (-w, -h + c), (-w, h - c)]
    for i, p in enumerate(path):
        way = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        flat = (side - way * side.dot(way)).normalized()
        up = flat.cross(way).normalized()
        up = -up if up.y < -.01 or (abs(up.y) <= .01 and up.z > 0) else up
        d += 0 if i == 0 else (p - path[i - 1]).length / 4
        rings.append((d, flat, up, [p + flat * x + up * y for x, y in shape]))
    for (d0, f0, u0, r0), (d1, _, _, r1) in zip(rings, rings[1:]):
        for i in range(8):
            j = (i + 1) % 8
            lo, hi = (row + (.1 if i % 2 == 0 else .9)) / ROWS, (row + .97) / ROWS
            out = f0 * (shape[i][0] + shape[j][0]) / w + u0 * (shape[i][1] + shape[j][1]) / h
            part.face(paint, [r0[i], r1[i], r1[j], r0[j]], [(d0, lo), (d1, lo), (d1, hi), (d0, hi)], [tint] * 4, out)
    for (d, _, _, r), way in ((rings[0], path[0] - path[1]), (rings[-1], path[-1] - path[-2])):
        part.face(paint, r, [(d, (row + .5) / ROWS)] * 8, [tint] * 8, way)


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


def weather(p):
    """Weed and wet at the waterline, salt above it, her sides warmer up high."""
    wet = clamp((1.1 - p.y) / 1.3)
    salt = clamp(1 - abs(p.y - 1.5) / .8) * .1
    if GHOST:  # weed climbs higher, and damp runs down from the rails
        damp = clamp((2.3 - p.y) / 2.2)
        k = 1 - .12 * clamp((p.y - 5) / 5)
        return (k * (1 - .62 * damp), k * (1 - .3 * damp), k * (1 - .46 * damp))
    k = .86 + .14 * clamp((p.y - 1) / 5)
    return (k * (1 - .55 * wet) - salt * .5, k * (1 - .38 * wet), k * (1 - .3 * wet) + salt * .3)


def strake(part, side, lo, hi, z0, z1, paint, proud, inner=False, tint=None, sprung=0.0):
    """One curved board of her skin between two levels, with rounded edges."""
    n = max(2, round((z1(lo) - z0(lo)) / .8))
    tint, row, start = tint or shade(.94, .16), rng.randrange(ROWS), rng.random()
    b = min(.05, (hi - lo) * .18)
    warp = rng.uniform(-.018, .018)
    marks = [(lo - .012, -.05, .04), (lo + b, 0, .13), (hi - b, 0, .88), (hi + .012, -.05, .97)]
    grid = []
    for i in range(n + 1):
        t = i / n
        line = []
        for level, sink, v in marks:
            z = z0(level) + (z1(level) - z0(level)) * t
            loose = sprung * t * t if sprung > 0 else sprung  # one end started, or the board gone
            depth = -(loose + proud + sink + warp * (1 - 2 * t)) if not inner else .24 - sink
            p = skin(side, z, level, depth, 0 if inner else 1)
            k = weather(p) if not inner else (1, 1, 1)
            edge = .62 if i in (0, n) else 1
            line.append((p, (start + z / 4, (row + v) / ROWS), tuple(q * r * edge for q, r in zip(tint, k))))
        grid.append(line)
    out = V((side * (-1 if inner else 1), 0, 0)) + (V((0, 0, 0)) if inner else outward(side, (z0(lo) + z1(lo)) / 2) * .5)
    for a, c in zip(grid, grid[1:]):
        for j in range(3):
            four = [a[j], c[j], c[j + 1], a[j + 1]]
            part.face(paint, [q[0] for q in four], [q[1] for q in four], [q[2] for q in four], out)


def planking(part, inner=False):
    for side in (-1, 1):
        for index, (lo, hi, wale) in enumerate(courses()):
            if inner and hi < .9:
                continue
            begin = first((lo + hi) / 2)
            end = STERN - (.05 if inner else 0)
            cuts, z = [], begin + 1.2 + (index * 1.7) % 3.4
            while z < end - 1.2:
                cuts.append(z)
                z += rng.uniform(3.0, 4.6)
            swept = begin not in (-15.5, -16.9)
            top = first(hi + .01) if hi > 4.72 else begin
            edges = [None, *cuts, end]
            for a, b in zip(edges, edges[1:]):
                def z0(level, a=a):
                    if a is not None:
                        return a
                    if not swept:
                        return begin
                    return waist_start(level) if level < 7.71 and lo < 7.6 else castle_start(level)
                tint, sprung = shade(.94, .16), 0.0
                if GHOST and not inner and not wale and lo > 1.3:
                    luck = dice.random()
                    if luck < .05:
                        sprung, tint = -.13, (.16, .15, .17)
                    elif luck < .1 and a is not None:
                        sprung = dice.uniform(.1, .26)
                strake(part, side, lo, hi, z0, lambda level, b=b: b,
                       "Slate" if wale else ("Lining" if inner else "Cedar"), .1 if wale and not inner else 0, inner, tint, sprung)


def rim(side, inset=0.0, lift=0.0):
    """The line of her rail: along the bow, up over the waist, up over the stern."""
    at = [(z, 4.7) for z in np.linspace(-15.5, waist_start(4.7), 22)]
    at += [(waist_start(q), q) for q in np.linspace(4.7, 7.7, 11)[1:]]
    at += [(z, 7.7) for z in np.linspace(-1.1, castle_start(7.7), 9)[1:]]
    at += [(castle_start(q), q) for q in np.linspace(7.7, 10.4, 11)[1:]]
    at += [(z, 10.4) for z in np.linspace(6.2, STERN + .15, 9)[1:]]
    return [skin(side, z, level, inset) + V((0, lift, 0)) for z, level in at]


def hull():
    part = Part("Hull")
    planking(part)
    for side in (-1, 1):
        sweep(part, rim(side, .02, .06), (side, 0, 0), .5, .16, "Gilt")
        sweep(part, rim(side, -.1, -.1), (side, 0, 0), .16, .16, "Slate")
        post = skin(side, BOW, 4.7)
        board(part, post + V((0, -1.6, .02)), post + V((0, .42, 0)), .36, .36, (0, 0, 1), "Slate")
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
                board(part, a, b, .26, .2, (side, 0, 0), "Lining", shade(.82, .05), end=1)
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
    for z in beams:
        w = half(z) - .25
        for p, q in minus(-w, w, [h[:2] for h in holes if h[2] < z < h[3]]):
            board(part, (p, y - .24, z), (q, y - .24, z), .26, .28, paint="Lining", tint=shade(.8, .05))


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
            board(part, spot(u, lo), spot(u, hi + .1), .2, deep, (0, 0, 1) if axis == "x" else (1, 0, 0), "Slate", shade(1, .05))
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
    board(part, p, p + V((0, tall, 0)), .17, .17, (0, 0, 1), "Slate", shade(1, .05))
    lathe(part, p + V((0, tall, 0)), [(.0, 0), (.12, .01), (.12, .05), (.06, .08), (.1, .15), (.09, .22), (0, .28)], "Gilt", 10)


def rail(part, a, b, tall=1.0, posts=(True, True)):
    """A turned balustrade under a gilt-edged handrail."""
    a, b = V(a), V(b)
    n = max(1, round((b - a).length / .34))
    for i in range(1, n):
        lost = GHOST and dice.random() < .16
        lathe(Part("Lost") if lost else part, a.lerp(b, i / n), [(r, y * (tall - .1) / .76 + .02) for r, y in BALUSTER], "Cedar", 7, shade(.95, .08))
    lift = V((0, tall, 0))
    board(part, a + lift, b + lift, .17, .1, paint="Slate", tint=shade(1.05, .04))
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
        box(part, (s * 2.72, s * 2.9), (GALLERY - .34, GALLERY + .02), (-.95, 7.6), "Slate")
        for z in (.4, 7.5):
            board(part, (s * 2.95, FLOOR, z), (s * 2.95, GALLERY - .3, z), .28, .28, (0, 0, 1), "Slate")
            for way in (-1, 1):
                board(part, (s * 2.95, 2.9, z), (s * 2.95, GALLERY - .3, z + way * .75), .16, .2, (1, 0, 0), "Lining", shade(.8))
        rail(part, (s * 2.84, GALLERY, -.9), (s * 2.84, GALLERY, 3.3))
        rail(part, (s * 2.84, GALLERY, 3.3), (s * 2.84, GALLERY, 7.54), posts=(False, True))
    box(part, (-2.8, 2.8), (GALLERY - .34, GALLERY + .02), (7.45, 7.6), "Slate")
    rail(part, (-.96, GALLERY, 7.54), (2.84, GALLERY, 7.54), posts=(True, False))
    part.finish()


def rooms():
    part = Part("Rooms")

    def inside(z, k):
        return lambda y: k * (half(z) - .1)
    # The great window looks out over the foredeck at the lantern.
    door, window = (-3.1, -1.9, FLOOR, 3.05), (-2.75, 2.75, 3.75, 6.1)
    wall(part, "x", -1.05, inside(-1, -1), inside(-1, 1), FLOOR, MAIN - .1, [window, door], .2)
    for x in (-1.85, -.95, .95, 1.85):
        board(part, (x, 3.75, -1.05), (x, 6.1, -1.05), .07, .09, (0, 0, 1), "Slate")
    for side in (-1, 1):  # knees rounding the window's top corners
        curve = [(side * (2.7 - 1.15 * (1 - cos(t))), 6.05 - 1.0 * (1 - sin(t)), -1.05) for t in np.linspace(0, pi / 2, 8)]
        sweep(part, curve, (0, 0, 1), .26, .14, "Gilt")
    box(part, (-3.0, 3.0), (3.62, 3.76), (-1.3, -.8), "Slate")
    wall(part, "x", 11.72, inside(11.7, -1), inside(11.7, 1), FLOOR, HELM - .1, [], .1)
    # The captain's cabin.
    wall(part, "x", 6.27, -4.2, 4.2, MAIN, HELM - .1, [(1.3, 2.5, MAIN, 8.7), (-3.5, -.7, 7.5, 8.75), (2.9, 3.8, 7.5, 8.75)], .15, "Cedar")
    for s in (-1, 1):
        wall(part, "z", s * 4.12, 6.2, 11.7, MAIN, HELM - .1, [], .15, "Cedar")
        board(part, (s * 4.16, MAIN, 6.24), (s * 4.16, HELM, 6.24), .3, .3, (0, 0, 1), "Slate")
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
            for i in range(6):
                y = FLOOR + .22 + i * .43
                d = out * -(.05 + rng.uniform(0, .05))
                board(part, a - d + V((0, y, 0)), b - d + V((0, y + rng.uniform(-.03, .03), 0)), .41, .1, out, "Lining", shade(.72, .12))
            for end in (a, b):
                board(part, end + out * .02 + V((0, FLOOR, 0)), end + out * .02 + V((0, FORE - .1, 0)), .2, .2, out, "Slate")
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
    part.face("Ink" if GHOST and dice.random() < .4 else "Pane", pts, [(0, 0)] * len(pts), [(1, 1, 1)] * len(pts), f)
    sweep(part, [p + a * q + V((0, r, 0)) + f * .06 for q, r in arch], f, .14, .1, "Gilt")
    board(part, p - a * (w / 2 + .1) + f * .08, p + a * (w / 2 + .1) + f * .08, .22, .1, paint="Gilt")
    board(part, p + f * .04, p + V((0, h, 0)) + f * .04, .045, .05, f, "Slate")
    for k in (.33, .66):
        board(part, p - a * w / 2 + V((0, h * k, 0)) + f * .04, p + a * w / 2 + V((0, h * k, 0)) + f * .04, .045, .05, f, "Slate")


def stern():
    part = Part("Stern")

    def back(y):
        return STERN + .06 + .05 * (y - 1)
    for lo, hi, wale in courses():
        y0, y1 = height(lo, STERN), height(hi, STERN)
        y, w = (y0 + y1) / 2, skin(1, STERN, (lo + hi) / 2).x
        cuts = [-w, rng.uniform(-.6, -.1) * w, rng.uniform(.1, .6) * w, w]
        for a, b in zip(cuts, cuts[1:]):
            tint = tuple(p * q for p, q in zip(shade(.92, .15), weather(V((0, y, 0)))))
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
        for i in range(7):  # feathers folded back along her bows
            level = 2.5 - i * .24
            z0, z1 = -16.75 + i * .06, -13.6 - i * .32
            run = [skin(s, z, level - .5 * k * k, -.07) for k, z in ((k, z0 + (z1 - z0) * k) for k in np.linspace(0, 1, 9))]
            tube(part, run, [.12, .15, .16, .155, .14, .12, .095, .065, .02], "Gilt", 7)
    # The great spar over the walkway, and the frame that carries it.
    heel, tip = V((0, 7.2, -13.2)), V((0, HOOK + .3, LAMP_Z - .3))
    run = [heel.lerp(tip, t) for t in np.linspace(-.06, 1, 12)]
    tube(part, run, list(np.linspace(.42, .27, 12)), "Cedar", 14, shade(.85, .02))
    for t in (.02, .1, .4, .55, .7, .85, .97):
        p, q = heel.lerp(tip, t), heel.lerp(tip, t + .018)
        r = .42 - .15 * t + .05
        tube(part, [p, q], r, "Gilt", 14)
    neck = bezier([tip, tip + V((0, .8, -1.5)), tip + V((0, 2.5, -1.3)), tip + V((0, 2.1, .2))], 16)
    tube(part, neck, list(np.linspace(.27, .1, 16)), "Gilt", 10)
    for s in (-1, 1):
        board(part, (s * 1.3, FORE, -13.2), (s * 1.12, 6.75, -13.2), .34, .34, (0, 0, 1), "Slate")
        board(part, (s * 1.2, 5.6, -13.2), (s * .4, 6.75, -13.2), .2, .24, (0, 0, 1), "Lining")
        lathe(part, (s * 1.42, 7.04, -13.2), [(0, 0), (.17, .02), (.2, .1), (.08, .18), (.13, .28), (0, .4)], "Gilt", 10)
    board(part, (-1.6, 6.9, -13.2), (1.6, 6.9, -13.2), .42, .32, paint="Slate")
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
        tube(part, bar, [.13, .1, .09, .085, .085, .085, .09, .1, .13], "Slate", 8)
        lathe(part, bar[4] - V((0, .09, 0)), [(.08, 0), (.14, .05), (.14, .13), (.08, .18)], "Gilt", 8)
        if i == 9:  # the way in
            continue
        for j in range(8):
            if GHOST and i in (2, 6) and j > 3 + (i == 6):  # two panes broken
                continue
            t0, t1 = j / 8, (j + 1) / 8
            for k in range(3):
                b0, b1 = a + tau / 10 * k / 3, a + tau / 10 * (k + 1) / 3
                pts = [at(b0, bulge(t0) - .04, low + (high - low) * t0), at(b1, bulge(t0) - .04, low + (high - low) * t0),
                       at(b1, bulge(t1) - .04, low + (high - low) * t1), at(b0, bulge(t1) - .04, low + (high - low) * t1)]
                part.face("Glass", pts, [(0, 0)] * 4, [(1, 1, 1)] * 4, at(b0, 1, 0) - c)
    gap = (turn, turn + tau * 9 / 10)

    def hoop(radius, y, gauge, paint="Gilt", arc=(0, tau)):
        ring = [at(q, radius, y) for q in np.linspace(*arc, 41)]
        tube(part, ring, gauge, paint, 8, caps=arc != (0, tau))
    hoop(bulge(0), low, .13)
    hoop(bulge(1), high, .14)
    for t in (.28, .72):
        hoop(bulge(t), low + (high - low) * t, .06, "Gilt", gap)
    for i in range(24):  # the floor, boards like slices of a pie
        a0, a1 = tau * i / 24, tau * (i + 1) / 24
        tint = shade(.92, .13)
        pts = [at(a0 + .008, .3, LAMP_FLOOR), at(a0 + .003, 2.5, LAMP_FLOOR), at(a1 - .003, 2.5, LAMP_FLOOR), at(a1 - .008, .3, LAMP_FLOOR)]
        k = rng.randrange(ROWS)
        part.face("Deck", pts, [(0, (k + .4) / ROWS), (.55, (k + .1) / ROWS), (.55, (k + .95) / ROWS), (0, (k + .6) / ROWS)], [tint] * 4, (0, 1, 0))
    lathe(part, c, [(0, LAMP_FLOOR - .001), (2.52, LAMP_FLOOR - .02)], "Ink", 24)
    lathe(part, c, [(.32, LAMP_FLOOR), (.32, LAMP_FLOOR + .03), (0, LAMP_FLOOR + .03)], "Gilt", 20)
    bowl = [(2.62, 5.62), (2.72, 5.45), (2.5, 5.2), (2.0, 4.85), (1.35, 4.6), (.7, 4.42), (.42, 4.2)]
    lathe(part, c, bowl[::-1], "Slate", 30)
    lathe(part, c, [(0, 3.35), (.13, 3.5), (.22, 3.75), (.1, 3.92), (.3, 4.05), (.46, 4.2), (.3, 4.32)], "Gilt", 16)
    roof = [(2.5, 9.12), (3.2, 9.16), (3.28, 9.3), (2.75, 9.5), (2.05, 9.85), (1.45, 10.2), (1.1, 10.5)]
    lathe(part, c, roof, "Slate", 30)
    lathe(part, c, [(2.5, 9.14), (1.1, 10.1), (0, 10.3)], "Lining", 30, inside=True)
    for i in range(10):
        a = turn + tau * i / 10
        tube(part, [at(a, q + .02, y + .03) for q, y in roof[2:]], [.09, .075, .065, .06, .055], "Gilt", 6)
        lathe(part, at(a, 3.27, 9.26), [(0, -.1), (.12, 0), (.1, .12), (0, .3)], "Gilt", 8)
    hoop(3.27, 9.2, .085)
    lathe(part, c, [(1.12, 10.45), (1.2, 10.55), (.82, 10.65), (.78, 10.95), (.98, 11.02), (.55, 11.2), (.2, 11.35), (.1, 11.5)], "Gilt", 20)
    ring = [c + V((cos(q) * .42, 11.85 + sin(q) * .42, 0)) for q in np.linspace(0, tau, 21)]
    tube(part, ring, .085, "Gilt", 8, caps=False)
    tube(part, [c + V((0, 12.2, 0)), c + V((0, 13.95, -.1))], .06, "Slate", 7)
    # The dead burner, waiting for a flame.
    burner = c + V((0, LAMP_FLOOR, -.9))
    lathe(part, burner, [(.5, 0), (.5, .1), (.3, .18), (.16, .4), (.16, .62), (.42, .8), (.55, .95), (.5, 1.02), (.36, .98), (0, .9)], "Gilt", 18)
    tube(part, [burner + V((0, .9, 0)), burner + V((.02, 1.12, 0)), burner + V((-.03, 1.3, .02))], [.07, .06, .03], "Ink", 6)
    part.finish()


# --- rig ----------------------------------------------------------------------

def cant(y):
    """How far a yard has slipped out of level: metres up for each metre across."""
    return 0 if not GHOST else .16 if y > 20 else -.045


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
    tube(part, [(x, y, z) for y in (1, 6, 12, 18, 24)], [.42, .4, .36, .3, .2], "Cedar", 14, shade(.8, .02))
    for y in (1.05, 2.9, 5.9, 6.65, 8.4, 12.2, 15):
        lathe(part, (x, y, z), [(.4, 0), (.47, .02), (.47, .2), (.4, .22)], "Slate" if y not in (6.65, 15) else "Gilt", 14)
    lathe(part, (x, 17.6, z), [(.3, 0), (.5, .3), (1.05, .62), (1.12, .7), (1.12, .8), (.3, .82)], "Cedar", 16)
    for i in range(12):
        a = tau * i / 12
        lathe(part, (x + cos(a) * 1.02, 18.4, z + sin(a) * 1.02), [(r * .7, y * .75) for r, y in BALUSTER], "Cedar", 6)
    tube(part, [(x + cos(q) * 1.02, 19.02, z + sin(q) * 1.02) for q in np.linspace(0, tau, 25)], .06, "Gilt", 7, caps=False)
    lathe(part, (x, 23.9, z), [(.2, 0), (.3, .06), (.16, .2), (.24, .4), (.12, .6), (0, .95)], "Gilt", 12)
    for y, w in ((17.1, 6.3), (22.4, 4.4)):
        slip = cant(y)
        yard = [(q * w, y - .22 * q * q + slip * q * w, z - .55) for q in np.linspace(-1, 1, 9)]
        tube(part, yard, [.08, .13, .16, .19, .2, .19, .16, .13, .08], "Cedar", 10, shade(.75, .02))
        for q in (-.93, .93):
            lathe(part, (q * w, y - .3 + slip * q * w, z - .55), [(.13, 0), (.17, .04), (.17, .2), (.13, .24)], "Gilt", 8)
        tube(part, [(-w * .9, y - .1 - slip * w * .9, z - .55), (0, y + 1.5, z - .2), (w * .9, y - .1 + slip * w * .9, z - .55)], .03, "Rope", 5)
    for s in (-1, 1):  # shrouds, with ratlines to climb
        feet = [skin(s, q, 7.7, -.1) + V((0, .1, 0)) for q in (3.1, 4.0, 4.9)]
        head = V((s * .5, 17.6, z))
        for p in feet:
            tube(part, [p, head], .038, "Rope", 6)
            lathe(part, p - V((0, .05, 0)), [(0, 0), (.13, .08), (.13, .2), (0, .3)], "Slate", 8)
        for i in range(1, 21):
            t = i * .042
            tube(part, [feet[0].lerp(head, t), feet[1].lerp(head, t) - V((0, .03, 0)), feet[2].lerp(head, t)], .02, "Rope", 5)
    tube(part, [(0, 19, z - .2), (0, 9.3, -18.5)], .042, "Rope", 6)
    for s in (-1, 1):
        tube(part, [(0, 23.6, z), skin(s, 11.8, 10.4) + V((0, .1, 0))], .035, "Rope", 6)
    part.finish()
    sails = Part("Sails")
    for top, foot, w0, w1, belly in ((16.8, 12.3, 5.4, 6.1, 1.5), (22.2, 17.9, 3.7, 4.7, 1.15)):
        nx, ny = (72, 40) if GHOST else (26, 14)
        slip, seed = cant(top), 1 if top < 20 else 4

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
                if GHOST:
                    cells = [(p * nx, q * ny) for p, q in trim([(p / nx, q / ny) for p, q in cells], lambda u, v: cloth_left(u, v, seed))]
                    if len(cells) < 3:
                        continue
                pts = [cloth(p / nx, q / ny) for p, q in cells]
                uvs = [(q / ny * 1.2, p / nx * 1.5) for p, q in cells]
                tint = [times((1, .985, .95), .9 + .1 * sin(pi * q / ny) - .1 * abs(2 * p / nx - 1)**3) for p, q in cells]
                sails.face("Canvas", pts, uvs, tint, (0, 0, -1))
        edge = [cloth(0, v) for v in np.linspace(0, 1, 9)] + [cloth(u, 1) for u in np.linspace(0, 1, 14)[1:]] + [cloth(1, v) for v in np.linspace(1, 0, 9)[1:]]
        if GHOST:
            for u in (0, 1):
                tube(sails, [cloth(u, v) for v in np.linspace(0, .62, 8)], .035, "Rope", 5)
            continue
        tube(sails, edge, .035, "Rope", 5)
        for u, v, w, h in ((.22, .7, .1, .16), (.7, .35, .08, .2), (.58, .82, .12, .1)):  # patches
            pts = [cloth(u + a * w, v + b * h) + V((0, 0, -.03)) for a, b in ((0, 0), (1, .08), (.95, 1), (-.06, .92))]
            sails.face("Canvas", pts, [(.1, .55), (.2, .55), (.2, .6), (.1, .6)], [(.8, .68, .55)] * 4, (0, 0, -1))
    sails.finish(80)


# --- what's aboard ---------------------------------------------------------------

def furniture():
    part = Part("Furniture")
    # The stove: squat, round-shouldered and full of character.
    for x in (-.6, .6):
        for z in (3.3, 3.9):
            lathe(part, (x, FLOOR, z), [(.06, 0), (.12, .04), (.06, .16), (.1, .3)], "Gilt", 8)
    box(part, (-.85, .85), (1.28, 1.95), (3.1, 4.1), "Slate", bevel=.12)
    box(part, (-.95, .95), (1.95, 2.1), (3.02, 4.18), "Slate", shade(1.2, .02), .05)
    box(part, (-.9, .9), (1.88, 1.95), (3.05, 4.15), "Gilt")
    for x in (-.42, .42):
        lathe(part, (x, 2.1, 3.55), [(.3, 0), (.3, .03), (.24, .035), (0, .035)], "Slate", 16)
    box(part, (-.38, .38), (1.42, 1.82), (3.04, 3.12), "Gilt")
    box(part, (-.31, .31), (1.48, 1.76), (3.0, 3.06), "Ink")
    lathe(part, (0, 2.1, 3.85), [(.3, 0), (.34, .1), (.2, .32), (.17, .5), (.17, 6.2), (.24, 6.25), (.24, 6.45), (.17, 6.5)], "Slate", 12)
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
            board(part, (x, 1.86, 1.15), (x, 1.86, 6.25), .285, .09, paint="Deck")
    for i in range(4):
        z = .56 + i * .29
        board(part, (-1.15, 1.76, z), (2.15, 1.76, z), .285, .09, paint="Deck")
    for x in (-.75, 1.75):
        for z in (.68, 1.32):
            lathe(part, (x, FLOOR, z), [(.07, 0), (.1, .06), (.05, .14), (.1, .36), (.06, .56), (.09, .7)], "Slate", 9)
        box(part, (x - .06, x + .06), (1.14, 1.24), (.68, 1.32), "Slate")
    for z in (-.03, 2.02):
        board(part, (-1.05, 1.41, z), (2.05, 1.41, z), .36, .09, paint="Deck")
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
    for z in (.35, 2.45, 4.55):
        bunk(-6.45, z, True)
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
        part.face("Canvas", [a[0], b[0], b[1], a[1]], [(i / 30, .3), ((i + 1) / 30, .3), ((i + 1) / 30, .36), (i / 30, .36)], [(1, .95, .82)] * 4, (0, 1, 0))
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
    # The wheel and the binnacle.
    hub = V((0, HELM + 1.05, 8.7))
    for r, g, paint in ((.72, .05, "Cedar"), (.63, .025, "Gilt"), (.26, .045, "Cedar")):
        tube(part, [hub + V((cos(t) * r, sin(t) * r, 0)) for t in np.linspace(0, tau, 29)], g, paint, 8, caps=False)
    for i in range(8):
        d = V((cos(tau * i / 8), sin(tau * i / 8), 0))
        tube(part, [hub + d * k for k in (.06, .3, .5, .72, .8, .95, 1.04)], [.03, .045, .025, .03, .028, .05, .02], "Cedar", 7)
    tube(part, [hub + V((0, 0, -.14)), hub + V((0, 0, .14))], .13, "Gilt", 12)
    for z in (8.42, 8.98):
        board(part, (0, HELM, z), (0, hub.y + .1, z), .3, .16, (0, 0, 1), "Slate")
    lathe(part, (0, HELM, 7.75), [(.34, 0), (.34, .1), (.24, .16), (.22, .75), (.32, .82), (.32, .9), (.26, .92)], "Cedar", 10)
    lathe(part, (0, HELM + .92, 7.75), [(.26, 0), (.25, .12), (.17, .23), (0, .28)], "Gilt", 14)
    # The ladder she's boarded by.
    side = skin(-1, 3, 7.7, -.18)
    for z in (2.78, 3.22):
        tube(part, [skin(-1, z, q, -.24) for q in np.linspace(-.6, 7.8, 9)], .04, "Rope", 6)
    for i in range(17):
        p = skin(-1, 3, -.4 + i * .5, -.24)
        board(part, p + V((0, 0, -.27)), p + V((0, 0, .27)), .1, .05, paint="Deck")
    # Round ports by the bunks, seen from both sides.
    for z in (1.3, 3.4, 5.5):
        for depth, way in ((-.06, -1), (.32, 1)):
            p = skin(-1, z, 5.0, depth, 1 if way < 0 else 0)
            ring = [p + V((0, sin(t) * .27, cos(t) * .27)) for t in np.linspace(0, tau, 21)]
            tube(part, ring, .065, "Gilt", 7, caps=False)
            part.face("Pane", ring[:-1], [(0, 0)] * 20, [(1, 1, 1)] * 20, (way, 0, 0))
            for d in (V((0, .27, 0)), V((0, 0, .27))):
                tube(part, [p - d, p + d], .022, "Slate", 5)
    part.finish()



# --- the ghost --------------------------------------------------------------------

def strands(part, p, long, n=4, spread=.16):
    """A clump of hanging weed, thinning to nothing."""
    p = V(p)
    for _ in range(n):
        q = p + V((dice.uniform(-spread, spread), dice.uniform(-.03, .03), dice.uniform(-spread, spread)))
        drop, lean, lean2 = long * dice.uniform(.45, 1), dice.uniform(-.09, .09), dice.uniform(-.09, .09)
        path = [q + V((lean * sin(k * 3), -drop * k, lean2 * sin(k * 2.4))) for k in (0, .3, .65, 1)]
        r = dice.uniform(.022, .045)
        tube(part, path, [r * .7, r, r * .7, .004], "Moss", 4, times((1, 1, 1), dice.uniform(.65, 1)), caps=False)


def overgrowth():
    """Weed, shells and trailing rope. Nothing hangs where you walk."""
    part = Part("Overgrowth")
    for side in (-1, 1):
        for _ in range(70):  # weed under the lowest wale
            z = dice.uniform(-15.8, 11.8)
            strands(part, skin(side, z, .6, -.12), dice.uniform(.4, 1.1), 3)
        for _ in range(26):  # and trailing from the higher ones
            z = dice.uniform(-15, 11.6)
            strands(part, skin(side, z, dice.choice((3.0, 4.35) if z < -1 else (3.0, 4.35, 7.35)), -.13), dice.uniform(.25, .8), 3)
        for _ in range(34):  # shells in families
            z, level = dice.uniform(-15.5, 11.5), dice.uniform(-.5, 1.7)
            for _ in range(dice.randint(3, 8)):
                a, b = clamp(z + dice.uniform(-.35, .35), -16, 11.8), level + dice.uniform(-.25, .25)
                p, r = skin(side, a, b, -.02), dice.uniform(.03, .075)
                tube(part, [p, p + outward(side, a).normalized() * r * 1.1], [r, r * .5], "Shell", 8, times((1, 1, 1), dice.uniform(.7, 1)))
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
            tube(part, [top + V((.25 * sin(k * 3), -long * k, .2 * sin(k * 4))) for k in np.linspace(0, 1, 7)], .026, "Rope", 5)
    part.finish()


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    make_paints()
    for build in (hull, lining, decks, rooms, stern, bow, lantern, rig, furniture, *([overgrowth] if GHOST else [])):
        build()
        thing = bpy.context.collection.objects[-1]
        print(thing.name, len(thing.data.polygons))
    OUT.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(OUT / ("salt_and_ember_ghost.glb" if GHOST else "salt_and_ember.glb")), export_format="GLB", export_animations=False,
                              export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_image_format="JPEG", export_image_quality=88)
