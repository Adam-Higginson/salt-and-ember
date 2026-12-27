"""Build the old mill bridge on the way to Nell's.

    "C:/Program Files/Blender Foundation/Blender 4.4/blender.exe" -b --factory-startup \
        -P tools/art/mill_bridge.py

World metres, x along the bridge. In Blender the waterfall is at -Y and the sea at +Y
(+Z and -Z in Godot). The lantern shades, lights, sounds and collisions live in
mill_bridge.tscn. The planks follow deck(), the same curve as the smooth floor in
mill_bridge.gd: change both or neither.

Bare colour is painted on the vertices. old_bridge.gdshader adds the rest: U below 0 is not
timber, 0 to 5 is timber, 5 and over is timber worn by feet, and the second UV holds how
much old paint (2 more for boat paint, 4 more for the caps' green) and moss cling there.
"""
from math import cos, exp, pi, sin
from pathlib import Path
from random import Random

import bpy
import bmesh
import numpy as np
from mathutils import Vector, noise

OUT = Path(__file__).resolve().parents[2] / 'assets/placeholder/mill/footbridge.glb'
rng = Random(1136)
bpy.ops.wm.read_factory_settings(use_empty=True)

# Linear pigments.
HEART = (.150, .082, .046)
SILVER = (.255, .262, .255)
RED = (.27, .045, .025)
DAMP = (.062, .046, .036)
MOSS = (.085, .125, .025)
MOSS_LIT = (.19, .22, .05)
FRESH = (.36, .225, .11)
GOLD = (.27, .15, .05)
RUST = (.17, .052, .018)
FLAX = (.40, .30, .17)
STONE = (.215, .185, .15)
SOIL = (.075, .055, .035)
GRASS = (.13, .18, .035)

UP = Vector((0, 0, 1))
X = Vector((1, 0, 0))
Y = Vector((0, 1, 0))
SEA, FALLS = 1, -1

verts, faces, uvs, clings, colours, smooth = [], [], [], [], [], []


def mix(a, b, t):
    """Blends the colours. What clings to [a], or else to [b], stays as it was."""
    t = max(0.0, min(1.0, t))
    return tuple(i + (j - i) * t for i, j in zip(a[:3], b[:3])) + tuple(a[3:] or b[3:])


def step(a, b, v):
    t = max(0.0, min(1.0, (v - a) / (b - a)))
    return t * t * (3 - 2 * t)


def cloud(p, scale, seed=0.0):
    return noise.noise(Vector(p) * scale + Vector((seed, seed * 1.7, -seed)))


def deck(x):
    return .465 - x * x / 16


def add(p, uv, colour):
    """[colour] may carry two more numbers: how much paint and moss cling there."""
    verts.append(tuple(p))
    uvs.append(uv)
    colours.append(colour[:3])
    clings.append(tuple(colour[3:5]) if len(colour) > 3 else (0.0, 0.0))
    return len(verts) - 1


def face(ring, soft=False):
    faces.append(tuple(ring))
    smooth.append(soft)


def weather(p, normal, paint=0.0, tone=0.0, moss=1.0, coat=0):
    """Bare timber silvers towards the sea and stays dark and mossy by the falls.
    Old paint only hangs on where the wind can't reach. Returns colour, paint, moss."""
    sea = step(-.7, 1.1, p.y)
    base = mix(HEART, SILVER, .30 + .55 * sea + .5 * cloud(p, 2.3) + tone)
    base = tuple(k * (1 + tone * .5) for k in base)
    wet = step(.35, -1.1, p.y) * (.5 + .6 * cloud(p, 3.1, 5))
    wet += .5 * step(.22, -.12, p.z - deck(p.x))
    base = mix(base, DAMP, .72 * wet)
    hold = 0.0
    if paint > 0:
        lee = .20 * -normal.y - .16 * normal.z
        hold = max(0.0, min(1.0, paint + lee + .55 * cloud(p, 3.6, 3)))
    grow = moss * (.40 * step(.15, -1.0, p.y) + .20 * max(0, normal.z)
                   + .20 * step(.35, -.05, p.z - deck(p.x)) + .60 * cloud(p, 2.9, 11))
    return base + (hold + 2.0 * coat, max(0.0, min(1.0, grow)))


def box_section(w, d, bevel):
    h, k = w / 2, d / 2
    b = min(bevel, h * .6, k * .6)
    return [(-h, -k + b), (-h + b, -k), (h - b, -k), (h, -k + b),
            (h, k - b), (h - b, k), (-h + b, k), (-h, k - b)]


def sweep(path, side, section, paint, wear=0, rough=.0, jag=0.0, scale=1.45):
    """A piece of timber along [path]. [paint] is given a point and its normal. [jag]
    breaks the ends into splinters. [section] may be a function of 0..1 along it."""
    n = len(path)
    u0, v0 = rng.random() * .7 + wear * 5.05, rng.random()
    run, last = 0.0, None
    seed = rng.random() * 40
    for i, centre in enumerate(path):
        a, b = path[max(0, i - 1)], path[min(n - 1, i + 1)]
        along = (b - a).normalized()
        out = (side - along * side.dot(along)).normalized()
        top = out.cross(along)
        if top.z < -.001:
            top = -top
        if i:
            run += (centre - path[i - 1]).length
        shape = section(i / (n - 1)) if callable(section) else section
        ring, points, v = [], [], v0
        for k, (p, q) in enumerate(shape):
            at = centre + out * p + top * q
            at += (out * cloud(at, 7, seed) + top * cloud(at, 7, seed + 9)) * rough
            if jag and i in (0, n - 1):
                at += along * (1 if i == 0 else -1) * rng.random() * jag
            normal = (out * p / max(abs(s[0]) for s in shape)
                      + top * q / max(abs(s[1]) for s in shape)).normalized()
            if k:
                v += Vector((p - shape[k - 1][0], q - shape[k - 1][1])).length / .72
            points.append((at, normal))
            ring.append(add(at, (u0 + run / scale, v), paint(at, normal)))
        if last:
            for k in range(len(ring)):
                face([last[k - 1], last[k], ring[k], ring[k - 1]])
        if i in (0, n - 1):
            # End grain, darker in the middle where the water gets in.
            cap = [add(at, (-1, 0), mix(paint(at, normal), DAMP, .35)) for at, normal in points]
            mid = add(sum((at for at, _ in points), Vector()) / len(points)
                      + along * (.02 if i == 0 else -.02) * (1 if jag else 0),
                      (-1, 0), mix(HEART, DAMP, .6))
            for k in range(len(cap)):
                face([cap[k - 1], cap[k], mid])
        last = ring


def line(a, b, spacing=.06, bow=Vector(), kink=0.0):
    a, b = Vector(a), Vector(b)
    n = max(2, int((b - a).length / spacing))
    points = []
    for i in range(n + 1):
        t = i / n
        p = a.lerp(b, t) + bow * (4 * t * (1 - t))
        if kink and 0 < i < n:
            p += Vector((cloud((t * 3, kink, 0), 1), cloud((kink, t * 3, 5), 1), 0)) * .08 * t * (1 - t)
        points.append(p)
    return points


def rod(path, radius, colour, sides=6, soft=True):
    """Rope, iron and stems: no grain. [radius] and [colour] may be functions of 0..1."""
    last = None
    n = len(path)
    for i, p in enumerate(path):
        t = i / (n - 1)
        along = (path[min(n - 1, i + 1)] - path[max(0, i - 1)]).normalized()
        a = along.cross(X if abs(along.x) < .8 else UP).normalized()
        b = along.cross(a)
        r = radius(t) if callable(radius) else radius
        c = colour(t) if callable(colour) else colour
        ring = [add(p + (a * cos(k * 2 * pi / sides) + b * sin(k * 2 * pi / sides)) * r,
                    (-1, 0), c) for k in range(sides)]
        if last:
            for k in range(sides):
                face([last[k - 1], last[k], ring[k], ring[k - 1]], soft)
        else:
            face(ring[::-1])
        last = ring
    face(last)


ROPE = .0125


class Timber:
    """A squared timber from [a] to [b] for the ropes to lie on. The same way up as sweep()."""

    def __init__(self, a, b, side, w, d, bevel=.02):
        along = (b - a).normalized()
        out = (side - along * side.dot(along)).normalized()
        self.axes = np.array([out, out.cross(along), along])
        self.middle = np.array((a + b) / 2)
        self.half = np.array([w / 2, d / 2, (b - a).length / 2])
        self.bevel = bevel

    def push(self, p):
        """How deep each point's rope is in the timber, and the way out."""
        local = (p - self.middle) @ self.axes.T
        q = np.abs(local) - self.half + self.bevel
        out = np.maximum(q, 0)
        length = np.linalg.norm(out, axis=1)
        flat = q.max(axis=1)
        away = np.where((length > 1e-9)[:, None], out / np.maximum(length, 1e-9)[:, None],
                        np.eye(3)[q.argmax(axis=1)])
        depth = ROPE - (length + np.minimum(flat, 0) - self.bevel)
        return depth, (away * np.where(local < 0, -1, 1)) @ self.axes


def settle(points, rest, pinned, timbers, turn, loose, steps=260):
    """Lets a rope fall into place: tension, stiffness, weight, a breath of sea wind, and
    friction on the timbers and on itself. Run once, here: the game only gets the result.
    [turn] numbers the turns, which are hauled in until they grip; -1 is left as it is.
    Then the [loose] one gives a little."""
    p = np.array(points)
    before = p.copy()
    n = len(p)
    free = np.where(pinned, 0.0, 1.0)
    apart = np.abs(np.subtract.outer(np.arange(n), np.arange(n))) > 5
    pull = np.array((0, -2.2, -9.8)) / 120 ** 2
    rest = rest.copy()
    for step_ in range(steps):
        # Pulled tight while it can still slip round the timber, then left to grip.
        hauling = step_ < steps * .6
        if step_ == int(steps * .6) + 1:
            rest[turn == loose] *= 1.05
        length = np.linalg.norm(np.diff(p, axis=0), axis=1)
        for k in range(turn.max() + 1):
            mine = np.flatnonzero(turn[:-1] == k)
            if hauling and length[mine].sum() < rest[mine].sum() * 1.05:
                rest[mine] *= .994
        speed = (p - before) * .96
        size = np.linalg.norm(speed, axis=1, keepdims=True)
        speed *= np.minimum(1, .004 / np.maximum(size, 1e-9))
        before = p.copy()
        p = p + (speed + pull) * free[:, None]
        for pass_ in range(14):
            for reach, stiff in ((1, 1.0), (2, .35)):
                for odd in range(reach * 2):
                    i = np.arange(odd, n - reach, reach * 2)
                    if not len(i):
                        continue
                    k = i + reach
                    d = p[k] - p[i]
                    length = np.maximum(np.linalg.norm(d, axis=1), 1e-9)
                    want = rest[i] if reach == 1 else (rest[i] + rest[i + 1]) * .985
                    off = length - want
                    if reach == 2:
                        off = np.minimum(off, 0)
                    share = np.maximum(free[i] + free[k], 1e-9)
                    move = d * (stiff * off / length / share)[:, None]
                    p[i] += move * free[i, None]
                    p[k] -= move * free[k, None]
            if pass_ % 4 == 1:
                d = p[:, None] - p[None]
                length = np.sqrt((d * d).sum(axis=2)) + 1e-9
                near = np.where(apart & (length < ROPE * 1.9), ROPE * 1.9 - length, 0)
                near *= free[None, :] * free[:, None]
                p += (d * (near / length)[:, :, None]).sum(axis=1) * .35
            for timber in timbers:
                depth, away = timber.push(p)
                touch = (depth > 0) & (free > 0)
                p[touch] += (away * depth[:, None])[touch]
                # Old hemp grips old wood.
                slid = p - before
                slid -= away * (slid * away).sum(axis=1)[:, None]
                drag = timber.axes[2] * (slid @ timber.axes[2])[:, None]
                p[touch] -= (drag * .6 + (slid - drag) * (.03 if hauling else .5))[touch]
    return p


def strands(path, tone):
    """A three-strand rope along [path], its lay running round it. The end has frayed."""
    path = [Vector(p) for p in path]
    n = len(path)
    out, last, run = None, None, 0.0
    for i, p in enumerate(path):
        along = (path[min(n - 1, i + 1)] - path[max(0, i - 1)]).normalized()
        if out is None:
            out = along.cross(X if abs(along.x) < .8 else UP)
        out = (out - along * out.dot(along)).normalized()
        b = along.cross(out)
        if i:
            run += (p - path[i - 1]).length
        ring = []
        for k in range(6):
            t = k * pi / 3 + run * 2 * pi / .115
            r = ROPE * (1.13 if k % 2 else .80)
            c = mix(tone, DAMP, (.0 if k % 2 else .62) + .3 * cloud(p, 9))
            ring.append(add(p + (out * cos(t) + b * sin(t)) * r, (-1, 0), c))
        if last:
            for k in range(6):
                face([last[k - 1], last[k], ring[k], ring[k - 1]], True)
        else:
            face(ring[::-1])
        last = ring
    face(last)
    for k in range(7):
        t = k * 2.4
        root = path[-1] + (out * cos(t) + b * sin(t)) * ROPE * .55
        tip = root + along * (.022 + .012 * (k % 3)) + (out * cos(t) + b * sin(t)) * .013
        rod([root - along * .008, root.lerp(tip, .5) + along * .004, tip - UP * .006],
            lambda t: .0034 * (1 - .7 * t), mix(tone, SILVER, .35), 3)


def lashing(centre, along, w, d, turns, side, tail, timbers):
    """One old rope wound [turns] times round [timbers], hitched over its own turns, with
    [tail] metres left to hang. [w] and [d] are the bundle's size along [side] and across."""
    # Its own dice, so changing a rope leaves the rest of the bridge as it was.
    for _ in range(turns * 3 + (2 if tail else 0)):
        rng.random()
    dice = Random(round(centre.x * 1000) + turns * 77)
    tail = tail or .07
    along = along.normalized()
    a = (side - along * side.dot(along)).normalized()
    b = along.cross(a)
    h, q = w / 2 + ROPE * 1.3, d / 2 + ROPE * 1.3
    pitch = ROPE * 2.15
    base = -pitch * turns / 2
    route, slack, whose = [], [], []
    # Wound from the middle of one face, corners cut, each turn at its own angle.
    corners = [(1, 0), (1, .8), (.8, 1), (-.8, 1), (-1, .8), (-1, -.8), (-.8, -1), (.8, -1),
               (1, -.8)]
    for k in range(turns):
        tilt, loose = dice.uniform(-.016, .016), dice.uniform(.955, 1.0)
        for c, (i, j) in enumerate(corners):
            route.append(centre + a * i * h + b * j * q
                         + along * (base + (k + c / 9) * pitch + tilt * j))
            slack.append(loose)
            whose.append(k)
    # The hitch: down over the turns, back up behind them, down again and away.
    top, foot = base + (turns + .55) * pitch, base - 1.2 * pitch
    face_, over, under = w / 2, w / 2 + ROPE * 3.4, w / 2 - ROPE * 1.6
    hitch = [(over - ROPE, .010, top - ROPE), (over, .004, 0), (face_ + ROPE, -.006, foot),
             (under, -.008, foot + ROPE * 1.2), (under, -.018, top - ROPE * 1.4),
             (face_ + ROPE, -.022, top + ROPE * .4), (over, -.026, 0),
             (over - ROPE * .6, -.030, foot)]
    start = len(route)
    route += [centre + a * i + b * j + along * k for i, j, k in hitch]
    slack += [1.0] * len(hitch)
    route.append(route[-1] - UP * tail * .55 + a * .012 - Y * .02)
    route.append(route[-1] - UP * tail * .45 - Y * tail * .2)
    slack += [1.0, 1.0]
    whose += [turns] * 3 + [-1] + [turns + 1] * 4 + [-1] * 2

    points, rest, pinned, turn = [], [], [], []
    for k in range(len(route) - 1):
        n = max(1, round((route[k + 1] - route[k]).length / .0155))
        for i in range(n):
            points.append(route[k].lerp(route[k + 1], i / n))
            rest.append((route[k + 1] - route[k]).length / n * slack[k])
            pinned.append(start + 3 <= k < start + 4)
            turn.append(whose[k])
    points.append(route[-1])
    pinned.append(False)
    turn.append(-1)
    pinned[0] = True
    rest = np.array(rest + [rest[-1]])
    tone = mix(FLAX, mix(SILVER, DAMP, .3), dice.uniform(.1, .5))
    strands(settle(points, rest, np.array(pinned), timbers, np.array(turn),
                   turns - 2), tone)


def nail(p, out, r=.013):
    p, out = Vector(p), out.normalized()
    rod([p - out * .012, p + out * .004], r * rng.uniform(.85, 1.2),
        mix(RUST, DAMP, rng.random() * .6), 6, False)


# ------------------------------------------------------------------ deck

def board(x, w, y0, y1, kind):
    slope = Vector((1, 0, -x / 8)).normalized()
    cup = rng.uniform(.004, .013)
    twist = rng.uniform(-.006, .006)
    drop = rng.uniform(.002, .014)
    # One has worked loose and swung on its last nail.
    skew = .10 if kind == 'loose' else rng.uniform(-.018, .018)
    tone = rng.uniform(-.34, .34)
    thick = rng.uniform(.052, .07)
    split = rng.choice([0, 0, .1, .16, .24])
    split_end = rng.choice([0, 1])
    cols = [-.5, -.44, -.16, .0, .16, .44, .5]

    def section(t):
        open_ = split * step(.16, 0, abs((1 - t) - split_end)) * .10
        top = []
        for c in cols:
            z = cup * ((2 * c) ** 2 - 1) + twist * c * (t - .5) * 4 - drop
            z -= .011 if abs(c) == .5 else 0
            z -= open_ * 2.6 if c == 0 else 0
            top.append((c * w, z))
        return [(-.5 * w, -thick), (.5 * w, -thick)] + top[::-1]

    def paint(p, n):
        if kind == 'boat':
            c = weather(p, n, .40 + .3 * step(.3, .9, abs(p.y)), tone, .5, 1)
        elif kind == 'fresh':
            c = mix(FRESH, weather(p, n, 0, .1, .7), .38 + .5 * cloud(p, 3))
        else:
            c = weather(p, n, .16 * step(.55, .95, abs(p.y)), tone, .85)
        # Feet keep the middle clear of moss. Dirt gathers along the joints.
        c = c[:4] + (c[4] * step(.30, .72, abs(p.y)),)
        edge = abs((p - Vector((x, p.y, deck(x)))).dot(slope)) / (w / 2)
        return mix(c, DAMP, .48 * step(.82, 1.0, edge))

    n = max(8, int((y1 - y0) / .12))
    path = [Vector((x + skew * (i / n - .5), y0 + (y1 - y0) * i / n, deck(x)))
            for i in range(n + 1)]
    sweep(path, slope, section, paint, 1, .004, .035 if kind != 'snapped' else .055)
    out = slope.cross(Y)
    if out.z < 0:
        out = -out
    for y in (y0 + .16, y1 - .16):
        if kind == 'snapped' and y > .3:
            continue
        for s in (-.27, .27):
            if rng.random() < .82:
                nail(Vector((x, y + rng.uniform(-.025, .025), deck(x) - .006 - drop))
                     + slope * (s * w + rng.uniform(-.015, .015)), out)


x, count = -2.79, 0
while x < 2.74:
    w = rng.uniform(.165, .30)
    if 2.79 - (x + w) < .15:
        w = 2.79 - x
    centre = x + w / 2
    count += 1
    kind = {5: 'fresh', 9: 'loose', 15: 'boat', 18: 'snapped'}.get(count, 'old')
    y0 = -1.05 + rng.uniform(-.07, .05)
    y1 = 1.05 + rng.uniform(-.06, .08)
    if kind == 'snapped':
        y1 = .60
        w = max(w, .24)
        centre = x + w / 2
    gap = .085 if kind == 'loose' else rng.uniform(.010, .026)
    board(centre, w - gap, y0, y1, kind)
    if kind == 'snapped':
        # The stub still nailed on under the rail.
        s = Vector((1, 0, -centre / 8)).normalized()
        sweep([Vector((centre, y, deck(centre) - .03)) for y in (.955, .99, 1.03, 1.08)], s,
              box_section(w - .03, .055, .01), lambda p, n: weather(p, n, .1), 0, .006, .06)
    x += w

# Two bearers under the planks, and the fascia the posts are bolted to.
for y in (-.55, .55):
    sweep([Vector((i * .35, y, deck(i * .35) - .16)) for i in range(-8, 9)], Y,
          box_section(.13, .18, .02), lambda p, n: mix(weather(p, n), DAMP, .55), 0, .008)
for side in (FALLS, SEA):
    cuts = [-2.66, -.52 if side == SEA else .63, 2.66]
    for a, b in zip(cuts, cuts[1:]):
        n = int((b - a) / .075)
        sweep([Vector((a + .006 + (b - a - .012) * i / n, side * .965,
                       deck(a + (b - a) * i / n) - .185)) for i in range(n + 1)],
              Y, box_section(.17, .25, .022),
              lambda p, n: weather(p, n, .36, 0, 1.0), 0, .012, .012)

# ------------------------------------------------------------------ rails

POSTS = [-2.46, -1.23, 0, 1.23, 2.46]
LAMPS = {(-2.46, FALLS), (2.46, SEA)}
# How far each post's head has gone over: along the bridge, then away from the sea.
LEAN = {}
for side in (FALLS, SEA):
    for px in POSTS:
        LEAN[px, side] = Vector((rng.uniform(-.045, .045), -rng.uniform(.045, .10), 0))
LEAN[-2.46, FALLS] = Vector((-.035, -.045, 0))
LEAN[2.46, SEA] = Vector((.05, -.075, 0))
SINK = {(-1.23, SEA): .045, (0, SEA): .075, (1.23, FALLS): .035}
RAIL = .80


def post_at(px, side, height):
    """A point on a post's centre line, [height] over the deck beside it."""
    return Vector((px, side * .965, deck(px) + height - SINK.get((px, side), 0))) \
        + LEAN[px, side] * height


def cap(at, tilt, chipped=False):
    """A four-sided lid that was green and gold once."""
    axis = (UP + tilt).normalized()
    a = (X - axis * X.dot(axis)).normalized()
    b = axis.cross(a)

    def worn(p, coat, hold):
        if coat == GOLD:
            return mix(weather(p, UP, 0, .1, .8), GOLD, step(-.12, .16, cloud(p, 12, 6)))
        return weather(p, X * 0, .56 + hold, -.05, .8, 2)
    levels = [(-.012, .098, None, .12), (.058, .10, None, .05),
              (.060, .114, GOLD, -.12), (.080, .114, GOLD, -.12),
              (.082, .118, None, .0), (.128, .062, None, .08),
              (.168, .012, None, -.05)]
    last = None
    for h, r, coat, hold in levels:
        ring = []
        for k in range(8):
            c = [(-1, -1), (0, -1), (1, -1), (1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0)][k]
            m = r * (1 + .05 * cloud((h * 9, k, r * 9), 3))
            p = at + axis * h + a * c[0] * m + b * c[1] * m
            if chipped and k in (3, 4, 5) and h > -.01:
                p -= (a * c[0] + b * c[1]) * m * (.62 if k == 4 else .2)
                p -= axis * (.03 if h > .1 else 0)
                ring.append(add(p, (-1, 0), mix(HEART, SILVER, .55)))
            else:
                wood = (h * 1.2, k / 8 + h)
                ring.append(add(p, (-1, 0) if coat else wood, worn(p, coat, hold)))
        if last:
            for k in range(8):
                face([last[k - 1], last[k], ring[k], ring[k - 1]])
        else:
            face(ring[::-1])
        last = ring
    face(last)


BARE_HEAD = (1.23, FALLS)
CHIPPED = (0, SEA)
for side in (FALLS, SEA):
    for px in POSTS:
        lamp = (px, side) in LAMPS
        top = 2.42 if lamp else .93
        # A lamp post springs from the deck like the others, so its lean carries on up.
        a, b = post_at(px, side, -.30), post_at(px, side, top)
        width = .165 if lamp else .15
        bare = (px, side) == BARE_HEAD
        stem = line(a, b, .09, kink=px + side + 9)
        sweep(stem, X,
              lambda t, w=width: box_section(w * (1 - .06 * t), w * (1 - .06 * t), .02),
              lambda p, n: weather(p, n, .40 - .12 * step(.3, 1.0, p.y), 0, .9),
              0, .010, .075 if bare else .01)
        if not bare:
            cap(b, LEAN[px, side] * 1.3 + Vector((rng.uniform(-.05, .05),
                rng.uniform(-.05, .05), 0)), (px, side) == CHIPPED)
        # The bolts that hold it to the fascia, weeping rust.
        for h in (-.14, -.24):
            p = post_at(px, side, h) + Y * side * .078
            nail(p, Y * side, .021)
        if (px, side) in {(-2.46, SEA), (0, FALLS), (2.46, FALLS), (2.46, SEA), (-1.23, FALLS)}:
            tied = min(stem[1:-1], key=lambda p, z=post_at(px, side, rng.uniform(.52, .6)).z:
                       abs(p.z - z))
            at = stem.index(tied)
            girth = width * (1 - .06 * at / (len(stem) - 1)) + .004
            timbers = [Timber(stem[at - 1], stem[at + 1], X, girth, girth)]
            # The rails either side, which a loose end can come to rest on.
            for qx in POSTS:
                if abs(qx - px) < 1.3 and qx != px:
                    timbers.append(Timber(post_at(px, side, .41), post_at(qx, side, .41), Y,
                                          .068, .074))
            lashing(tied, stem[at + 1] - stem[at - 1], girth, girth,
                    rng.choice([3, 4, 5]), X, rng.choice([0, .16, .24]), timbers)

for side in (FALLS, SEA):
    for i, (px, qx) in enumerate(zip(POSTS, POSTS[1:])):
        a, b = post_at(px, side, RAIL), post_at(qx, side, RAIL)
        a, b = a.lerp(b, -.01), b.lerp(a, -.01)
        # Each length has dropped a little out of the old curve.
        rise = Vector((0, 0, .075 - rng.uniform(.02, .055)))
        if side == SEA and i == 1:
            rise = Vector((0, -.02, -.055))
        sweep(line(a, b, .08, rise), Y, box_section(.142, .088, .022),
              lambda p, n: weather(p, n, .33 - .28 * max(0, n.z), .06, .75), 0, .010, .022)
        a, b = post_at(px, side, .41), post_at(qx, side, .41 + rng.uniform(-.03, .03))
        paint = lambda p, n: weather(p, n, .42, 0, .8)
        if side == FALLS and i == 2:
            # Broken through, and splinted with a driftwood stick.
            mid = a.lerp(b, .47) + Vector((0, .015, -.085))
            sweep(line(a, mid + X * .035, .05), Y, box_section(.066, .072, .018), paint,
                  0, .007, .08)
            sweep(line(mid + Vector((-.02, .03, .015)), b, .05), Y,
                  box_section(.064, .070, .018), paint, 0, .007, .08)
            s0, s1 = a.lerp(mid, .48) + Y * .068, mid.lerp(b, .55) + Y * .075
            sweep(line(s0, s1, .05, Vector((0, .01, .02)), 4), Y,
                  lambda t: box_section(.05 - .012 * t, .05 - .012 * t, .016),
                  lambda p, n: mix(SILVER, HEART, .25 + .6 * cloud(p, 6)), 0, .012, .03)
            for t, turns, tail in ((.16, 6, .2), (.80, 5, .12)):
                rail = (a, mid + X * .035) if t < .5 else (mid + Vector((-.02, .03, .015)), b)
                lashing(s0.lerp(s1, t) - Y * .033, s1 - s0, .155, .085, turns, Y, tail,
                        [Timber(*rail, Y, .068, .074),
                         Timber(s0 + Vector((0, .01, .02)) * (4 * t * (1 - t)),
                                s1 + Vector((0, .01, .02)) * (4 * t * (1 - t)), Y,
                                .05 - .012 * t, .05 - .012 * t, .016)])
        elif side == SEA and i == 3:
            # Slipped its peg at one end.
            sweep(line(a, b - UP * .15, .05), Y, box_section(.066, .072, .018), paint,
                  0, .008, .03)
        else:
            sweep(line(a, b, .05, Vector((0, 0, .055))), Y, box_section(.066, .072, .018),
                  paint, 0, .008, .01)

# ------------------------------------------------------------------ lanterns

# Keep in step with East and West in mill_bridge.tscn: (x, Blender y, height).
SHADES = {(2.46, SEA): None, (-2.46, FALLS): None}


def shaped(t, z, side, skin=0.0):
    """A point on a shade, from its middle: [t] round it, [z] up it. The same dents and lean
    as lamp_paper.gdshader, where Godot's z is Blender's -y."""
    r = max(0, 1 - (z / .255) ** 2) ** .5
    n = Vector((r * cos(t), r * sin(t), z / .255))
    dents = ((.20, (.35, -.85, .35)), (.12, (-.6, .6, -.5))) if side == SEA else \
        ((.17, (.5, -.75, -.45)), (.10, (-.8, -.4, .3)))
    r = r * .19 * (1 - sum(k * exp(-4 * (n - Vector(c)).length_squared) for k, c in dents)) + skin
    lean = Vector((.018, -.012, 0)) if side == SEA else Vector((-.012, -.016, 0))
    return Vector((r * cos(t), r * sin(t), z)) + lean * n.z


for (px, side) in sorted(LAMPS):
    root = post_at(px, side, 2.18)
    drop = -.045 if side == SEA else -.012
    tip = root + Vector((0, side * .60, drop))
    sweep(line(root - Y * side * .15, tip, .06), X, box_section(.085, .10, .02),
          lambda p, n: weather(p, n, .34, 0, .5), 0, .008, .02)
    foot = post_at(px, side, 1.90)
    sweep(line(foot, root + Y * side * .27 - UP * .03, .06), X, box_section(.06, .065, .015),
          lambda p, n: weather(p, n, .4, 0, .5), 0, .006)
    hook = root + Vector((0, side * .50, drop * .85))
    shade = hook - UP * .47
    SHADES[px, side] = shade
    rod([hook - UP * .03, hook - UP * .20], .009, RUST, 6)
    for z, r, h in ((.235, .088, .035), (-.25, .075, .032)):
        ring = shade + shaped(0, z, side).lerp(shaped(pi, z, side), .5)
        rod([ring - UP * h / 2, ring + UP * h / 2], r, mix(DAMP, RUST, .5), 14,
            False)
    # Split bamboo hoops. One has sprung on each shade, and the sea wind has snapped another.
    for k in range(-5, 6):
        z = k * .038
        lift = .03 if k == 2 else 0
        snapped = side == SEA and k == -1
        pts = []
        for j in range(12 if snapped else 25):
            # The snapped one lets go where the paper is torn.
            t = j * 2 * pi / 24 + (3.95 if snapped else 0)
            p = shaped(t, z + lift * max(0, cos(t - .4)) ** 3, side, .003)
            if snapped and j < 4:
                p += Vector((cos(t), sin(t), -.9)) * .016 * (4 - j) ** 1.4 / 2
            pts.append(shade + p)
        rod(pts, .0045, mix(FLAX, HEART, .55 + .35 * cloud((k, side, 2), 1.3)), 4)
    # What is left of the tassel.
    knot = shade - UP * .27
    rod([knot, knot - UP * .05], .018, RED, 6)
    for k in range(5):
        end = knot + Vector((rng.uniform(-.02, .02), -.03 - rng.random() * .05,
                             -.10 - rng.random() * .12))
        rod([knot - UP * .04, (knot + end) / 2 - UP * .02, end], .006, mix(RED, HEART, .4), 4)

# ------------------------------------------------------------------ stone


def rough_stone(outline, top, depth, seed):
    """A worn block from an outline of (x, y). [top] gives its height at a point."""
    cx = sum(p[0] for p in outline) / len(outline)
    cy = sum(p[1] for p in outline) / len(outline)
    tint = rng.uniform(.72, 1.22)

    def paint(p, up):
        c = tuple(k * tint * (1 + .35 * cloud(p, 5, seed)) for k in STONE)
        c = mix(c, DAMP, .5 * step(.2, -1.2, p.y) + .3 * (1 - up))
        crust = .30 * step(.3, -1, p.y) + .55 * cloud(p, 2.7, 12) + .16 + .12 * (1 - up)
        return c + (0.0, max(0.0, min(1.0, crust)))
    last = None
    for z, shrink, up in ((-depth, .0, 0), (-.032, .0, .2), (-.008, .012, .7), (0, .032, 1)):
        ring = []
        for ox, oy in outline:
            d = max(.001, ((ox - cx) ** 2 + (oy - cy) ** 2) ** .5)
            m = 1 - min(.7, shrink / d)
            px, py = cx + (ox - cx) * m, cy + (oy - cy) * m
            p = Vector((px, py, top(px, py) + z))
            p += Vector((cloud(p, 6, seed), cloud(p, 6, seed + 3), 0)) * .012
            ring.append(add(p, (-1, 0), paint(p, up)))
        if last:
            for k in range(len(ring)):
                face([last[k - 1], last[k], ring[k], ring[k - 1]])
        else:
            face(ring[::-1])
        last = ring
    p = Vector((cx, cy, top(cx, cy) - .004))
    mid = add(p, (-1, 0), paint(p, 1))
    for k in range(len(last)):
        face([last[k - 1], last[k], mid])


def cells(points, box, joint):
    """The patch of ground nearest each point: crazy paving."""
    for i, p in enumerate(points):
        poly = [(box[0], box[2]), (box[1], box[2]), (box[1], box[3]), (box[0], box[3])]
        for j, q in enumerate(points):
            if i == j:
                continue
            nx, ny = q[0] - p[0], q[1] - p[1]
            size = (nx * nx + ny * ny) ** .5
            nx, ny = nx / size, ny / size
            limit = (p[0] + q[0]) / 2 * nx + (p[1] + q[1]) / 2 * ny - joint / 2
            cut = []
            for k in range(len(poly)):
                a, b = poly[k - 1], poly[k]
                da, db = a[0] * nx + a[1] * ny - limit, b[0] * nx + b[1] * ny - limit
                if da * db < 0:
                    t = da / (da - db)
                    cut.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
                if db <= 0:
                    cut.append(b)
            poly = cut
        # A point in the middle of each long edge, so the sides aren't ruled.
        ring = []
        for k in range(len(poly)):
            a, b = poly[k - 1], poly[k]
            ring.append(a)
            if ((a[0] - b[0]) ** 2 + (a[1] - b[1]) ** 2) ** .5 > .16:
                ring.append(((a[0] + b[0]) / 2 + rng.uniform(-.014, .014),
                             (a[1] + b[1]) / 2 + rng.uniform(-.014, .014)))
        yield ring


def landing(ax):
    """The top of the stone ramp's collision in mill_bridge.tscn."""
    return -.228 - .375 * (abs(ax) - 3.34)


def tuft(p, blades, height):
    for _ in range(blades):
        root = p + Vector((rng.uniform(-.035, .035), rng.uniform(-.035, .035), -.02))
        h = height * rng.uniform(.55, 1.2)
        # Everything that grows here leans the way the sea wind blows.
        bend = Vector((rng.uniform(-.25, .25), rng.uniform(-.75, -.15), 0)) * h
        tone = mix(GRASS, MOSS_LIT, rng.random())
        rod([root, root + bend * .25 + UP * h * .6, root + bend + UP * h],
            lambda t: .0075 * (1.05 - t), lambda t: mix(MOSS, tone, .3 + t), 3)


for end in (-1, 1):
    spots = [(end * (2.94 + .27 * i + rng.uniform(-.09, .09)),
              -.84 + .43 * j + (.2 if i % 2 else 0) + rng.uniform(-.13, .13))
             for i in range(4) for j in range(5)]
    box = sorted((end * 2.80, end * 3.88)) + [-1.04, 1.04]
    for outline in cells(spots, box, .022):
        sunk, tx, ty = rng.uniform(.0, .028), rng.uniform(-.03, .03), rng.uniform(-.03, .03)
        cx, cy = outline[0]
        rough_stone(outline, lambda px, py: landing(px) - sunk + tx * (px - cx)
                    + ty * (py - cy), .30, rng.random() * 30)
    ground = [(box[0] + .02, -1.0), (box[1] - .02, -1.0), (box[1] - .02, 1.0), (box[0] + .02, 1.0)]
    rings = [[add((px, py, landing(px) - d), (-1, 0), SOIL) for px, py in ground]
             for d in (.55, .034)]
    face(rings[0][::-1])
    face(rings[1])
    for k in range(4):
        face([rings[0][k - 1], rings[0][k], rings[1][k], rings[1][k - 1]])
    for _ in range(17):
        px, py = end * rng.uniform(2.86, 3.82), rng.choice(
            [rng.uniform(-1.05, -.45), rng.uniform(.5, 1.05), rng.uniform(-1.05, 1.05)])
        # Only where a joint is: away from every stone's middle.
        near = sorted((Vector((px, py)) - Vector(s)).length for s in spots)
        if near[1] - near[0] < .13:
            tuft(Vector((px, py, landing(px) - .02)), 5, rng.uniform(.05, .11))

    # The stacked piers the ends rest on, down to the rock on the sea side.
    for side, courses in ((FALLS, 3), (SEA, 9)):
        for k in range(courses):
            z = -.03 - .27 * k
            split = rng.uniform(-.16, .16)
            jut = rng.uniform(-.012, .012)
            for a, b in ((-.42, split - .012), (split + .012, .42)):
                y0, y1 = sorted((side * .06, side * (1.31 + jut)))
                outline = [(end * 2.36 + px, py) for px, py in
                           ((a, y0), ((a + b) / 2, y0), (b, y0), (b, (y0 + y1) / 2),
                            (b, y1), ((a + b) / 2, y1), (a, y1), (a, (y0 + y1) / 2))]
                rough_stone(outline, lambda px, py, z=z: z - .015, .265, rng.random() * 30)
    for k in range(4):
        for i in range(2):
            px = end * (3.05 + .42 * i + (.1 if k % 2 else 0))
            z = landing(px) - .20 - .25 * k
            outline = [(px - .2, .50), (px, .49), (px + .2, .5), (px + .205, .8),
                       (px + .2, 1.10), (px, 1.12), (px - .2, 1.1), (px - .205, .8)]
            rough_stone(outline, lambda qx, qy, z=z: z, .245, rng.random() * 30)

    # Reeds and daisies have come up round the posts.
    for side in (FALLS, SEA):
        for _ in range(9):
            px, py = end * rng.uniform(2.05, 2.72), side * rng.uniform(1.12, 1.32)
            tuft(Vector((px, py, -.05)), 5, rng.uniform(.16, .34))
        for _ in range(4):
            root = Vector((end * rng.uniform(2.1, 2.72), side * rng.uniform(1.12, 1.3), -.05))
            head = root + Vector((rng.uniform(-.05, .05), -.09, rng.uniform(.26, .40)))
            rod([root, (root + head) / 2 + Y * .02, head], .005, MOSS, 4)
            out = Vector((rng.uniform(-.4, .4), rng.uniform(-.5, .1), 1)).normalized()
            for k in range(7):
                t = k * 2 * pi / 7
                a = out.cross(X).normalized()
                d = a * cos(t) + out.cross(a) * sin(t)
                rod([head + d * .008, head + d * .026, head + d * .044 + out * .004],
                    lambda t: .004 + .007 * sin(pi * min(1, t + .1)), (.72, .62, .46), 3)
            rod([head - out * .006, head + out * .011], .013, (.62, .30, .03), 6)

# ------------------------------------------------------------------ export

mesh = bpy.data.meshes.new('OldMillBridge')
mesh.from_pydata(verts, [], faces)
paint = mesh.color_attributes.new('Pigment', 'FLOAT_COLOR', 'POINT')
paint.data.foreach_set('color', [c for rgb in colours for c in (*(max(0, k) for k in rgb), 1.0)])
mesh.color_attributes.active_color = paint
layer = mesh.uv_layers.new()
for item in mesh.loops:
    layer.data[item.index].uv = uvs[item.vertex_index]
cling = mesh.uv_layers.new()
for item in mesh.loops:
    # glTF counts V from the other edge: turn it over here so the shader reads it as is.
    held, moss = clings[item.vertex_index]
    cling.data[item.index].uv = (held, 1 - moss)
for poly, soft in zip(mesh.polygons, smooth):
    poly.use_smooth = soft
bm = bmesh.new()
bm.from_mesh(mesh)
bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
bm.to_mesh(mesh)
bm.free()
bpy.context.collection.objects.link(bpy.data.objects.new('OldMillBridge', mesh))
bpy.ops.export_scene.gltf(filepath=str(OUT), export_format='GLB', export_animations=False,
                          export_vertex_color='ACTIVE', export_yup=True)
mesh.calc_loop_triangles()
print('BRIDGE triangles', len(mesh.loop_triangles), 'planks', count)
for (px, side), at in SHADES.items():
    print('BRIDGE shade', 'East' if px > 0 else 'West',
          'Vector3(%.3f, %.3f, %.3f)' % (at.x, at.z, -at.y))
