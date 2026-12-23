"""Jo's hair: rope twists drawn back off her face into one coiled bun, tied with a
mustard band, with a pencil through it and her spectacles pushed up and forgotten.
The strands and their paint are Nell's; what they are wound into is Jo's."""
import math

import numpy as np

from borrow import borrow
from cloth import bake, fine, join, light
from head import local, scalp, skull, world
from shapes import box, chain, ellipsoid, fbm, join as melt, limb, mix, noise, rgb, smooth, vec

base = borrow("hair")
DARK, GREY = base.DARK, base.GREY
# Tess's brown, with a little ash at Jo's temples.
base.TONES = {DARK: ("1c100b", "44291b", "87593d"), GREY: ("3a2c26", "705c50", "b3a08f"), base.SILVER: ("6b5a50", "a59283", "dccdbd")}
base.MIDDLE = MIDDLE = np.array([0, -20, 36.0])
BUN = np.array([0.0, -58.0, 134.0])
UP = np.array([0.0, -0.40, 0.917])
UP /= np.linalg.norm(UP)
ACROSS = np.array([1.0, 0, 0])
BACK = np.cross(UP, ACROSS)


def on_head(way, lift):
    """Out from the middle of her head to a little above her scalp."""
    way = way / np.linalg.norm(way, axis=-1, keepdims=True)
    t = np.full(len(way), 60.0)
    for _ in range(50):
        t = t - 0.9 * (skull((MIDDLE + way * t[:, None]).astype(np.float32)) - lift)
    return MIDDLE + way * t[:, None]


def rope(path, half, turns, tone, start=0.0, flat=1.0, grip=0.60):
    """Two locks wound round one another along a path. half is the rope's half width."""
    n = len(path)
    along = np.gradient(path, axis=0)
    along /= np.linalg.norm(along, axis=1, keepdims=True)
    out = path - MIDDLE
    out -= along * (out * along).sum(axis=1, keepdims=True)
    out /= np.linalg.norm(out, axis=1, keepdims=True)
    side = np.cross(along, out)
    a = start + np.linspace(0, turns * math.tau, n)
    made = []
    for k in (0, math.pi):
        at = path + (np.cos(a + k) * half * (1 - grip) * 1.15)[:, None] * side + (np.sin(a + k) * half * (1 - grip) * flat)[:, None] * out
        made.append((at, half * grip * np.ones(n), tone))
    return made


def curls():
    rng = np.random.default_rng(12)
    made = []
    # Where each twist starts on her right half: across, forward, up.
    starts = [(9, 72, 74), (27, 66, 73), (43, 58, 67), (56, 47, 55), (65, 35, 41), (71, 23, 25), (76, 6, 16), (78, -14, 6), (72, -36, -14), (60, -58, -36),
              (42, -74, -50), (21, -84, -57)]
    ring = [np.array(p, dtype=float) for p in starts] + [np.array((0, -86, -59.0))] + [np.array((-x, f, z), dtype=float) for x, f, z in starts[::-1]]
    n = 34
    t = np.linspace(0, 1, n)
    end = (BUN - MIDDLE) / np.linalg.norm(BUN - MIDDLE)
    paths = []
    for p in ring:
        a = (p - MIDDLE) / np.linalg.norm(p - MIDDLE)
        # They run back over her head before they turn in, as combed hair does.
        turn = math.acos(np.clip(a @ end, -1, 1))
        way = (np.sin((1 - t) * turn)[:, None] * a + np.sin(t * turn)[:, None] * end) / math.sin(turn)
        sweep = np.array([0.20 * np.sign(p[0]) * (p[2] > -20), -0.12 * (p[1] > 0), 0.0])
        way = way + np.sin(t * math.pi)[:, None] * sweep
        paths.append(on_head(way, 3.0))
    paths = np.array(paths)
    gap = np.linalg.norm(paths - np.roll(paths, 1, axis=0), axis=2)
    half = np.clip(0.27 * (gap + np.roll(gap, -1, axis=0)), 4.5, 11.5)
    half *= np.clip(0.50 + 3.5 * t, 0, 1)
    for i, path in enumerate(paths):
        long = np.linalg.norm(np.diff(path, axis=0), axis=1).sum()
        front = ring[i][1] > 20
        tone = rng.uniform(0.0, 0.10) + (0.26 if abs(ring[i][0]) in (56, 65) else 0.12 if front else 0)
        side = 1 if ring[i][0] >= 0 else -1
        made += rope(path, half[i], side * long / 46, tone, rng.uniform(0, math.tau), 0.8)
    # The bun: one thick rope wound round and up on itself.
    t = np.linspace(0, 1, 84)
    a = t * math.tau * 2.85 + 0.6
    r = 34.5 - 27 * t ** 1.45
    rise = -10 + 43 * t ** 1.05
    path = BUN + (np.cos(a) * r)[:, None] * ACROSS + (np.sin(a) * r)[:, None] * BACK + rise[:, None] * UP
    made += rope(path, 13.5 - 3.0 * t, 10.5, 0.06, 0.0, 1.0, 0.62)
    # A corkscrew that got away in front of each ear, as Tess's do.
    for side, long, turns in ((1, 58, 2.3), (-1, 50, 2.0)):
        k = np.linspace(0, 1, 26)
        a = side * k * math.tau * turns + 1.2
        loose = 5.6 * smooth(-0.1, 0.35, k)
        x = np.interp(k, [0, 0.25, 1], [64, 73, 74])
        f = np.interp(k, [0, 0.25, 1], [35, 30, 27])
        path = np.stack([side * x + loose * np.cos(a), f + loose * np.sin(a), 46 - long * k], axis=-1)
        made.append((path, 5.0 * np.clip(1.08 - k, 0.12, 1) ** 0.45 * smooth(-0.25, 0.2, k), 0.20))
    return made


def under(q):
    """The hair drawn flat between the twists, and the ball the bun is wound on."""
    cap = np.maximum(skull(q) - 3.2, scalp(q) + 1.5)
    w = q - vec(*BUN)
    a, b, c = w @ vec(*ACROSS), w @ vec(*BACK), w @ vec(*UP)
    ball = ellipsoid(np.stack([a, b, c], axis=-1), (0, 0, 7), (33, 33, 27))
    return melt(cap, ball, 6)


base.CURLS = curls()
base.under = under


def hair_paint(p, n):
    """Nell's strands, and the short hairs combed back from Jo's face between the twists."""
    q = local(p).astype(np.float32)
    best = base.nearest(q)[0]
    bare = under(q) < best - 0.5
    c = base.hair_paint(p, n)
    combed = noise(q * vec(0.55, 0.10, 0.22), 1.0, 5)
    flat = mix(np.broadcast_to(rgb("241610"), p.shape), rgb("4a3325"), smooth(0.45, 0.85, combed))
    return np.where(bare[..., None], flat, c)


# ---------------------------------------------------------------- ears
def ear_frame(p):
    q = local(p).astype(np.float32)
    q[..., 0] = np.abs(q[..., 0])
    w = (q - vec(73.0, -7, -12)) / 0.88
    # Leaning back, and standing a little away from her head behind.
    w = np.stack([w[..., 0] + 0.24 * w[..., 1], w[..., 1] + 0.16 * w[..., 2], w[..., 2]], axis=-1)
    return w


RIM = [(3, 10, -6), (4, 13, 8), (6, 8, 20), (7, -3, 24.5), (7, -13, 18), (6, -16, 6), (5, -13, -7), (3, -5, -17)]


def ears(p):
    w = ear_frame(p)
    d = ellipsoid(w, (0, -1, 3), (5.5, 14, 21))
    d = -melt(-d, ellipsoid(w, (7.5, 0, 2), (6, 9.5, 15)), 4)
    d = melt(d, chain(w, RIM, [2.6, 3.4, 3.9, 4.0, 3.8, 3.4, 3.2, 3.6]), 2.5)
    d = melt(d, chain(w, [(4, -9, 12), (5, -7, 2), (4, -2, -8)], [2.2, 2.8, 2.6]), 3)
    d = melt(d, ellipsoid(w, (3, 3.5, -17), (4.6, 7.0, 7.5)), 5)
    d = melt(d, ellipsoid(w, (3, 11, -3), (3.6, 3.6, 5)), 4)
    return d * 0.88 / 1000


def ear_paint(p, n):
    w = ear_frame(p)
    deep = smooth(1.15, 0.55, np.linalg.norm((w - vec(3, 0, 1)) / vec(6, 9, 14), axis=-1))
    c = mix(np.broadcast_to(rgb("ad683c"), p.shape), rgb("6f3820"), 0.75 * deep)
    return mix(c, rgb("bb4a30"), 0.30 * smooth(-8, -20, w[..., 2]) + 0.22 * smooth(14, 24, w[..., 2]))


def studs(p):
    w = ear_frame(p) - vec(8.0, 3.5, -17.5)
    return (np.linalg.norm(w, axis=-1) - 3.9) * 0.88 / 1000


# ---------------------------------------------------------------- band, pencil, spectacles
def about_bun(q):
    w = q - vec(*BUN)
    return w @ vec(*ACROSS), w @ vec(*BACK), w @ vec(*UP)


def band(p):
    q = local(p).astype(np.float32)
    a, b, c = about_bun(q)
    round_ = np.arctan2(a, b)
    ring = np.hypot(np.hypot(a, b) - 38, 0.62 * (c + 20 - 1.5 * np.sin(round_ * 3))) - 7.0 - 0.8 * np.sin(round_ * 17 + c * 0.5)
    # Knotted at the front, a little to one side, with two short ends.
    k = np.stack([a - 13, b + 37, c + 19], axis=-1) if BACK[1] < 0 else np.stack([a - 13, b - 37, c + 19], axis=-1)
    way = -1 if BACK[1] < 0 else 1
    k[..., 1] *= way
    knot = ellipsoid(k, (0, 5, 1), (8, 7, 7.5))
    ends = np.minimum(flat_leaf(k, (0, 6, 1), (24, 8, 11), 8.5), flat_leaf(k, (0, 6, 1), (-19, 9, 13), 8.0))
    return melt(melt(ring, knot, 3), ends, 2) / 1000


def flat_leaf(p, a, b, wide):
    """A short end of cloth, narrow at the knot and cut off square."""
    a, b = vec(*a), vec(*b)
    ab = b - a
    long = float(np.linalg.norm(ab))
    way = ab / long
    out = vec(0, 1, 0.25)
    out = out - way * float(out @ way)
    out = out / np.linalg.norm(out)
    side = np.cross(way, out)
    w = p - a
    t, s, u = w @ way, w @ side, w @ out
    half = 2.5 + (wide - 2.5) * np.clip(t / long, 0, 1) ** 0.7
    q = np.stack([np.maximum(-t, t - long), np.abs(s) - half, np.abs(u - 1.5 * np.sin(s * 0.45)) - 1.3], axis=-1)
    return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(axis=-1), 0) - 0.5


def band_paint(p, n):
    q = local(p)
    c = mix(np.broadcast_to(rgb("cf982f"), p.shape), rgb("a06a1d"), smooth(0.4, 0.8, fbm(p, 55)))
    return mix(c, rgb("ecc566"), 0.5 * smooth(0.2, 0.9, n[..., 2]))


PENCIL = (np.array([-74.0, -52.0, 166.0]), np.array([64.0, -66.0, 118.0]))


def pencil_place(q):
    a, b = PENCIL
    long = np.linalg.norm(b - a)
    way = (b - a) / long
    t = (q - vec(*a)) @ vec(*way)
    off = q - vec(*a) - t[..., None] * vec(*way)
    return t, long, off


def pencil(p):
    q = local(p).astype(np.float32)
    t, long, off = pencil_place(q)
    r = np.linalg.norm(off, axis=-1)
    thick = 4.3 * np.clip((long - t) / 17, 0.10, 1)
    return np.maximum((r - thick) * 0.95, np.maximum(-t, t - long)) / 1000


def pencil_paint(p, n):
    t, long, off = pencil_place(local(p).astype(np.float32))
    left = long - t
    c = mix(np.broadcast_to(rgb("2f6a72"), p.shape), rgb("5a99a0"), 0.6 * smooth(0.1, 0.9, n[..., 2]))
    c = np.where((left < 17 + 1.5 * np.sin(np.arctan2(off[..., 0], off[..., 2]) * 6))[..., None], rgb("dcb582"), c)
    c = np.where((left < 5.0)[..., None], rgb("2a2526"), c)
    c = np.where((t < 13)[..., None], rgb("c9a04a"), c)
    return np.where((t < 8)[..., None], rgb("b5584a"), c)


def lens_frame(q):
    """Across, up along the glass, and off it: the spectacles lie back on her hair."""
    tilt = math.radians(52)
    w = q - vec(0, 65, 99)
    up = w[..., 2] * math.cos(tilt) - w[..., 1] * math.sin(tilt)
    off = w[..., 1] * math.cos(tilt) + w[..., 2] * math.sin(tilt)
    return w[..., 0], up, off + 0.0055 * w[..., 0] ** 2


def spectacles(p):
    q = local(p).astype(np.float32)
    q[..., 0] = np.abs(q[..., 0])
    x, up, off = lens_frame(q)
    rim = np.hypot(np.hypot(x - 26.5, up) - 20.0, off) - 1.9
    bridge = np.hypot(np.hypot(x, up + 1) - 8.0, off) - 1.8
    bridge = np.maximum(bridge, -(up + 1))
    arms = chain(q, [(46.5, 58, 101), (64, 47, 95), (83, 9, 68), (88, -22, 40), (84, -34, 21)], [2.0, 1.9, 1.9, 1.9, 2.2])
    return np.minimum(np.minimum(rim, bridge), arms) / 1000


def brass(p, n):
    c = mix(np.broadcast_to(rgb("c4923c"), p.shape), rgb("7a5120"), smooth(0.1, -0.7, n[..., 2]))
    return mix(c, rgb("f6dc92"), 0.85 * smooth(0.4, 0.95, n[..., 2]))


def on(x, y, z):
    """A corner of the box a piece is made in, from millimetres about her eyes; y runs back."""
    return tuple(float(v) for v in world((x, -y, z)))


def build():
    highs = [fine("Hair", base.hair, on(-100, -92, -95), on(100, 140, 205), 0.0013, hair_paint, None),
             fine("Ears", ears, on(-105, -25, -55), on(105, 40, 25), 0.0010, ear_paint, 0.25),
             fine("Studs", studs, on(-100, -20, -45), on(100, 20, -5), 0.0009, brass),
             fine("Band", band, on(-60, -30, 65), on(60, 115, 185), 0.0011, band_paint),
             fine("Pencil", pencil, on(-85, 40, 105), on(75, 75, 175), 0.0009, pencil_paint, 0.4),
             fine("Spectacles", spectacles, on(-92, -85, 5), on(92, 45, 125), 0.0009, brass)]
    lows = [light(highs[0], 16500), light(highs[1], 2400), light(highs[2], 120), light(highs[3], 1700), light(highs[4], 260), light(highs[5], 2400)]
    return bake(highs, join(lows, "Hair"), "jo_hair", 2048, crease=0.012, reach=0.0042, dark=0.45, roughness=0.6)
