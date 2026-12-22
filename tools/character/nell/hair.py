"""Nell's hair: big soft curls piled on her head, silver sweeping back off her
brow, with ringlets at the temples, her ears and her gold hoops."""
import math

import numpy as np

from cloth import bake, fine, join, light
from head import local
from shapes import ellipsoid, fbm, join as melt, mix, noise, rgb, smooth, vec

DARK, GREY, SILVER = 0.0, 0.5, 1.0
#          deep in   hair      lit
TONES = {DARK: ("1e181a", "443a3b", "887c7a"), GREY: ("4a4346", "7f7677", "b5abaa"), SILVER: ("81787a", "c3b9b6", "f1e9e2")}
MIDDLE = np.array([0, -20, 60.0])


def curls():
    """Every curl: its path, how fat it is along it, and its tone."""
    rng = np.random.default_rng(31)
    made = []

    def swirl(at, out, size, tone):
        """A fat lock winding in on itself, lying on the hair."""
        out = np.asarray(out, dtype=float)
        out = out / np.linalg.norm(out)
        e = np.cross(out, [0.05, 0.1, 1.0])
        e /= np.linalg.norm(e)
        g = np.cross(out, e)
        t = np.linspace(0, 1, 18)
        a = rng.uniform(0, math.tau) + rng.choice([-1, 1]) * t * rng.uniform(0.75, 1.05) * math.tau
        r = size * (0.92 - 0.72 * t ** 0.85)
        lift = size * (-0.42 + 0.72 * t)
        path = np.asarray(at) + (np.cos(a) * r)[:, None] * e + (np.sin(a) * r)[:, None] * g + lift[:, None] * out
        made.append((path, size * (0.24 + 0.32 * np.sin(np.clip(0.12 + 0.86 * t, 0, 1) * math.pi) ** 0.7), tone + rng.uniform(-0.10, 0.10)))
    golden = math.pi * (3 - math.sqrt(5))

    def cloud(count, centre, radii, allow, sizes, tone):
        kept = []
        for i in range(count):
            up = 1 - 2 * (i + 0.5) / count
            a, r = i * golden * 1.7 + rng.uniform(-0.25, 0.25), math.sqrt(1 - up * up)
            n = np.array([r * math.cos(a), r * math.sin(a), up])
            at = np.array(centre) + n * np.array(radii) + rng.normal(0, 3.0, 3)
            # Smaller curls about her face, so none hangs over it like a bun.
            big = min(rng.choice(sizes), 21 if at[1] > -12 and at[2] < 104 else 25 if at[1] > 0 else 99)
            if not allow(at) or any(np.linalg.norm(at - o) < 0.60 * (big + b) for o, b in kept):
                continue
            kept.append((at, big))
            swirl(at, n + rng.normal(0, 0.18, 3) + [0, 0, 0.1], big, tone(at))
    cloud(420, (3, -20, 124.0), (113, 97, 74.0), lambda at: at[2] > (152 if at[1] > 22 else 96), (17, 21, 25, 29, 33), lambda at: DARK + 0.22 * (at[1] > 25 and at[2] < 135))
    cloud(460, (0, -28, 48.0), (118, 100, 84.0),
          lambda at: at[2] > -52 and (at[1] < 20 - 0.1 * abs(at[2] - 30) and abs(at[0]) > 66 or at[1] < -20 or at[2] > 88 and at[1] < 40),
          (16, 20, 24, 28, 31), lambda at: GREY + 0.1 if at[1] > -10 and at[2] < 100 else DARK)

    # The nape, tucked up under the pile.
    for x, z, size in ((-58, -34, 20), (-30, -44, 22), (0, -40, 24), (30, -45, 21), (58, -33, 21), (-46, -54, 16), (-14, -60, 17), (16, -60, 16), (45, -55, 17)):
        swirl((x, -44 - 58 * math.sqrt(1 - (x / 82) ** 2), z), (x, -90, -14), size, DARK)

    def sweep(points, fat, tone, curl_in=0.0):
        """A lock through a few points, waving as it goes and curling under at the end."""
        points = np.array(points, dtype=float)
        k = np.linspace(0, len(points) - 1, 16)
        # A smooth line through every point.
        path = np.zeros((16, 3))
        for j, u in enumerate(k):
            i = min(int(u), len(points) - 2)
            f = u - i
            p0, p1, p2, p3 = (points[min(max(i + d, 0), len(points) - 1)] for d in (-1, 0, 1, 2))
            path[j] = 0.5 * (2 * p1 + (p2 - p0) * f + (2 * p0 - 5 * p1 + 4 * p2 - p3) * f * f + (3 * p1 - p0 - 3 * p2 + p3) * f ** 3)
        t = np.linspace(0, 1, 16)
        made.append((path, fat * np.sin(np.clip(0.17 + 0.70 * t, 0, 1) * math.pi) ** 0.55, tone))
    # Off her brow: silver curls crowding forward, and a few waves running back between them...
    for x, f, z, size in ((-2, 66, 80, 21), (-26, 64, 84, 18), (24, 64, 82, 19), (-44, 56, 90, 20), (46, 54, 88, 17), (8, 62, 104, 19), (-17, 60, 108, 21), (32, 55, 107, 21),
                          (-38, 60, 72, 14), (38, 60, 70, 13), (12, 70, 70, 11), (-14, 70, 71, 12), (62, 40, 98, 18), (-62, 40, 100, 19)):
        swirl((x, f, z), (0.6 * x, 60, 22), size, SILVER - 0.10 * (z > 98))
    for points, fat, tone in (
            (((-8, 72, 88), (6, 76, 100), (0, 66, 118), (20, 50, 128), (18, 32, 142)), 8.5, 0.90),
            (((16, 70, 78), (34, 72, 92), (30, 62, 108), (50, 46, 118), (50, 26, 132)), 8.0, SILVER),
            (((-22, 70, 78), (-36, 70, 96), (-28, 62, 114), (-48, 42, 124), (-46, 22, 138)), 8.0, 0.86),
            (((48, 58, 76), (60, 52, 84), (62, 40, 100), (76, 20, 104)), 7.0, 0.90), (((-52, 56, 76), (-62, 50, 88), (-64, 36, 102), (-78, 16, 104)), 7.0, 0.88)):
        sweep(points, fat, tone)
    # ...going grey, then dark, as they climb into the pile.
    for x, z, size, tone in ((-6, 122, 21, 0.62), (24, 125, 20, 0.50), (-34, 123, 21, 0.52), (50, 122, 20, 0.40), (-60, 120, 20, 0.42), (9, 142, 22, 0.26),
                             (-21, 144, 22, 0.20), (39, 142, 22, 0.16), (-49, 140, 22, 0.14), (72, 112, 21, 0.46), (-77, 112, 21, 0.46), (66, 134, 20, 0.12), (-72, 134, 20, 0.12)):
        lies = -19 + 85 * math.sqrt(1 - ((x - 3) / 105) ** 2 - ((z - 122) / 71) ** 2)
        swirl((x, lies + 5, z), (0.7 * x, 60, 0.6 * (z - 110)), size, tone)
    # ...and loose curls down the sides of her face, greyer as they go.
    for x, f, z, size, tone in ((56, 54, 70, 17, SILVER), (74, 38, 62, 20, 0.90), (75, 36, 44, 14, SILVER), (84, 24, 36, 20, 0.72), (80, 30, 12, 15, 0.84), (88, 10, 10, 18, 0.60),
                                (76, 26, 90, 21, 0.70), (-54, 55, 69, 18, SILVER), (-73, 40, 68, 18, SILVER), (-75, 37, 47, 16, 0.92), (-84, 24, 46, 21, 0.70),
                                (-79, 32, 22, 16, 0.88), (-88, 12, 12, 19, 0.60), (-80, 20, 90, 22, 0.66)):
        swirl((x, f, z), (x, f + 25, 12), size, tone)
    # Ringlets.
    for x, f, z, long, r, tone, turns, sides in ((77, 38, 24, 70, 6.0, 0.92, 1.9, (1, -1)), (88, 16, -2, 66, 7.5, 0.62, 1.8, (1, -1)), (69, 47, 36, 40, 4.6, SILVER, 1.4, (1, -1)),
                                                 (56, -86, -44, 46, 9, 0.05, 1.4, (1, -1)), (16, -98, -44, 52, 10, 0.0, 1.5, (1, -1))):
        for side in sides:
            t = np.linspace(0, 1, 22)
            a = side * t * math.tau * turns + x + side
            loose = r * (0.75 + 0.35 * t)
            path = np.stack([side * (x + 4 * np.sin(t * 2.5)) + loose * np.cos(a), f + loose * np.sin(a), z - long * t], axis=-1)
            made.append((path, r * 0.85 * np.clip(1.10 - t, 0.12, 1) ** 0.5, tone))
    return made


CURLS = curls()


def nearest(q):
    """The curl each point belongs to: how far off it is, how far the next one
    is, its tone, and the point's place across and along it."""
    shape = q.shape[:-1]
    best = np.full(shape, 1e3, dtype=np.float32)
    second = best.copy()
    tone, across, along = (np.zeros(shape, dtype=np.float32) for _ in range(3))
    which = np.zeros(shape, dtype=int)
    for number, (path, fat, own) in enumerate(CURLS):
        low, high = path.min(axis=0) - fat.max() - 9, path.max(axis=0) + fat.max() + 9
        close = ((q > low) & (q < high)).all(axis=-1)
        if not close.any():
            continue
        p = q[close]
        d, a, b = np.full(len(p), 1e3), np.zeros(len(p)), np.zeros(len(p))
        # Which way is across the curl, turning smoothly along it so the hairs run unbroken.
        across_ = np.cross(np.gradient(path, axis=0), path - MIDDLE)
        across_ /= np.linalg.norm(across_, axis=1, keepdims=True) + 1e-9
        for i in range(len(path) - 1):
            ab = path[i + 1] - path[i]
            t = np.clip((p - path[i]) @ ab / (ab @ ab), 0, 1)
            off = p - path[i] - t[:, None] * ab
            r = fat[i] + (fat[i + 1] - fat[i]) * t
            e = np.linalg.norm(off, axis=1) - r
            side = across_[i] + (across_[i + 1] - across_[i]) * t[:, None]
            hit = e < d
            d, a, b = np.where(hit, e, d), np.where(hit, (off * side).sum(axis=1) / r, a), np.where(hit, (i + t) / (len(path) - 1), b)
        was = best[close]
        hit = d < was
        second[close] = np.where(hit, was, np.minimum(second[close], d))
        for whole, mine in ((best, d), (tone, own), (across, a), (along, b), (which, number)):
            whole[close] = np.where(hit, mine, whole[close])
    return best, second, tone, across, along, which


def under(q):
    """What the curls lie on."""
    d = melt(ellipsoid(q, (0, -36, 48), (101, 88, 76)), ellipsoid(q, (0, -46, -14), (74, 58, 46)), 20)
    return np.minimum(d, ellipsoid(q, (3, -19, 122), (105, 85, 71)))


def strands(across, along, which):
    """Hairs running along the curl, 0 to 1: a broad sweep of the brush and the marks of its bristles."""
    p = np.stack([across + 0.10 * np.sin(along * 7 + which), 0.22 * along, 3.7 * which], axis=-1)
    soft = 0.45 * noise(p, 3.2) + 0.33 * noise(p, 8.0, 3) + 0.22 * noise(p, 17.0, 5)
    # Fine lines drawn round the curl, thick and thin as the brush was pressed.
    lines = 0.5 + 0.5 * np.sin(across * 14 + 5 * noise(p, 1.6, 7) + which)
    return 0.70 * soft + 0.30 * lines * (0.45 + noise(p, 2.4, 9) * 0.9)


def hair(p):
    q = local(p).astype(np.float32)
    best, second, _, across, along, which = nearest(q)
    d = melt(best, second, 6.0)
    close = np.abs(d) < 10
    d[close] -= 2.8 * (strands(across[close], along[close], which[close]) - 0.5)
    return np.minimum(d, under(q)) / 1000


def hair_paint(p, n):
    q = local(p).astype(np.float32)
    best, second, tone, across, along, which = nearest(q)
    bare = under(q) < best - 0.5
    hairs = strands(across, along, which)
    # Each curl shines across its shoulder, and darkens where it tucks in.
    shine = np.exp(-((along - 0.42) / 0.24) ** 2) * np.exp(-((across + 0.10) / 0.62) ** 2)
    lit = -0.02 + 1.00 * hairs + 0.30 * shine + 0.16 * n[..., 2]
    lit = lit - 0.34 * smooth(6.5, 0.5, second - best) - 0.16 * smooth(0.55, 1.0, np.abs(across))
    c = np.zeros(p.shape)
    keys = sorted(TONES)
    shades = {}
    for key in keys:
        deep, base, bright = (rgb(code) for code in TONES[key])
        k = mix(np.broadcast_to(deep, p.shape), base, smooth(0.10, 0.46, lit))
        shades[key] = mix(k, bright, 0.95 * smooth(0.46, 0.92, lit))
    tone = np.clip(tone + 0.55 * (hairs - 0.5) * (tone > 0.3), 0, 1)
    c = np.where((tone < 0.5)[..., None], mix(shades[DARK], shades[GREY], np.clip(tone * 2, 0, 1)), mix(shades[GREY], shades[SILVER], np.clip(tone * 2 - 1, 0, 1)))
    c = c * (0.94 + 0.12 * fbm(p, 22))[..., None]
    return mix(c, rgb("2c2628"), bare.astype(float))


def ears(p):
    q = local(p).astype(np.float32)
    q[..., 0] = np.abs(q[..., 0])
    w = q - vec(80, -4, -14)
    w[..., 0] += 0.35 * w[..., 1]
    d = ellipsoid(w, (0, 0, 0), (9, 14, 25))
    return -melt(-d, ellipsoid(w, (9, 3, 3), (6, 8, 13)), 4) / 1000


def ear_paint(p, n):
    q = np.abs(local(p))
    inner = smooth(1.05, 0.9, np.hypot((q[..., 1] - 0) / 9, (local(p)[..., 2] + 11) / 14)) * (np.abs(n[..., 0]) > 0.2)
    return mix(np.broadcast_to(rgb("a9623a"), p.shape), rgb("6f3820"), 0.8 * inner)


def hoops(p):
    q = local(p).astype(np.float32)
    w = np.stack([np.abs(q[..., 0]) - 87, q[..., 1] - 2, q[..., 2] + 56], axis=-1)
    return (np.hypot(np.hypot(w[..., 1], w[..., 2]) - 16.5, w[..., 0]) - 2.5) / 1000


def hoop_paint(p, n):
    return mix(mix(np.broadcast_to(rgb("d69a35"), p.shape), rgb("8c5a20"), smooth(0.1, -0.6, n[..., 2])), rgb("f8dc8c"), smooth(0.4, 0.95, n[..., 2]))


def build():
    highs = [fine("Hair", hair, (-0.190, -0.115, 1.26), (0.190, 0.190, 1.665), 0.0014, hair_paint, None),
             fine("Ears", ears, (-0.10, -0.035, 1.34), (0.10, 0.035, 1.43), 0.0012, ear_paint, 0.25),
             fine("Hoops", hoops, (-0.095, -0.03, 1.315), (0.095, 0.03, 1.375), 0.0009, hoop_paint)]
    lows = [light(highs[0], 22000), light(highs[1], 700), light(highs[2], 900)]
    return bake(highs, join(lows, "Hair"), "nell_hair", 2048, crease=0.016, reach=0.011, dark=0.45, roughness=0.6)
