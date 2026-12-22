"""What Nell wears, a piece at a time. Each piece is its own model on her
skeleton, so any top goes with any trousers and any boots."""
import math

import numpy as np

import body
from body import barrel, mirrored
from cloth import bake, fine, join, light
from shapes import box, chain, ellipsoid, fbm, join as melt, limb, mix, noise, rgb, smooth, vec

UP = np.array([0, 0, 1.0])


def front_of(field, x, z, start=-0.45):
    """How far forward a piece stands at x, z."""
    y = np.full(np.shape(x), start, dtype=np.float64)
    for _ in range(60):
        p = np.stack(np.broadcast_arrays(x, y, z), axis=-1).astype(np.float32)
        y = y + np.maximum(field(p), 0.0002) * 0.7
    return y


def wool(base, p, height):
    """Yarn: light on the ridges, dark between, never quite even."""
    c = mix(np.broadcast_to(rgb(base) * 0.50, p.shape), rgb(base), smooth(0.10, 0.60, height))
    c = mix(c, np.minimum(rgb(base) * 1.28 + 0.03, 1), 0.75 * smooth(0.62, 1.0, height))
    return c * (0.88 + 0.24 * fbm(p, 16))[..., None]


# ---------------------------------------------------------------- cardigan
CARDIGAN = [(0.64, 0.296, 0.212, 0.0), (0.70, 0.300, 0.214, 0.0), (0.80, 0.284, 0.208, -0.002), (0.90, 0.254, 0.200, -0.006),
            (1.00, 0.226, 0.192, -0.012), (1.10, 0.208, 0.184, -0.012), (1.17, 0.196, 0.160, -0.004), (1.22, 0.166, 0.128, 0.004),
            (1.26, 0.118, 0.100, 0.010), (1.30, 0.088, 0.082, 0.012), (1.35, 0.082, 0.080, 0.012)]
HEM = 0.660
THICK = 0.009
EDGE_Z = (0.64, 0.80, 0.95, 1.10, 1.20, 1.27, 1.32)
EDGE_LEFT = (0.150, 0.135, 0.116, 0.108, 0.094, 0.070, 0.060)
EDGE_RIGHT = (0.128, 0.115, 0.090, 0.084, 0.082, 0.068, 0.060)
CUFF = 0.532


def cardigan_plain(p):
    q = mirrored(p)
    d = barrel(p, CARDIGAN)
    z = q[..., 2]
    sag = q.copy()
    sag[..., 1] = sag[..., 1] * 1.10
    sleeve = chain(sag, [(0.10, 0.0, 1.160), (0.215, 0.0, 1.176), (0.36, 0.004, 1.174), (0.455, 0.0, 1.180)], [0.084, 0.085, 0.074, 0.065], 0.03)
    cuff = np.hypot(sag[..., 1], q[..., 2] - 1.184) - 0.0665 - 0.0045 * np.cos((q[..., 0] - 0.492) / 0.030)
    cuff = np.maximum(cuff, np.abs(q[..., 0] - 0.492) - 0.041)
    sleeve = melt(sleeve, cuff, 0.010)
    return melt(d, sleeve, 0.055)


def edge_of(p):
    """Distance back from the front edges, and from the top of the collar."""
    x, z = p[..., 0], p[..., 2]
    e = np.maximum(x - np.interp(z, EDGE_Z, EDGE_LEFT), -np.interp(z, EDGE_Z, EDGE_RIGHT) - x)
    top = np.where(p[..., 1] < 0.01, 1.312, 1.312 + 0.022 * smooth(0.01, 0.07, p[..., 1])) - z
    return np.where(p[..., 1] < 0.012, e, 9.0), top


def cable(s, t, wide=0.074, long=0.088):
    """Height of a cabled knit, 0 to 1: s round the body, t along it."""
    s, t = s / 1.12, t / 1.12
    k = np.floor(s / wide)
    u = s - (k + 0.5) * wide
    turn = t / long * math.pi + k * 1.1
    out = np.zeros(s.shape)
    for strand in range(3):
        a = turn + strand * math.tau / 3
        c = 0.0165 * np.sin(a)
        over = 0.72 + 0.28 * np.cos(2 * a + 0.6)
        lump = np.clip(1 - ((u - c) / 0.0105) ** 2, 0, 1) ** 0.6 * over
        out = np.maximum(out, lump)
    # A thin rope between the cables.
    side = np.abs(np.abs(u) - wide * 0.46)
    rope = np.clip(1 - (side / 0.0058) ** 2, 0, 1) ** 0.6 * (0.62 + 0.2 * np.sin(t / 0.012 * math.pi + np.sign(u)))
    out = np.maximum(out, rope)
    stitch = 0.10 * np.sin(t / 0.0066 * math.pi + np.abs(u) * 500)
    return np.clip(out + stitch * (out > 0.15) + 0.06, 0, 1)


def rib(s, wide=0.0105):
    return np.abs(np.cos(s / wide * math.pi)) ** 0.8


def knit(p):
    """How high the knitting stands (metres), and how lit it is (0 to 1)."""
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    ax = np.abs(x)
    e, top = edge_of(p)
    # The sleeve is knitted apart and sewn in: a seam runs round the armhole.
    armhole = ax - 0.212 - 0.10 * np.maximum(1.17 - z, 0)
    on_sleeve = smooth(-0.001, 0.001, armhole) * smooth(1.045, 1.055, z)
    s = np.arctan2(x, -(y + 0.004)) * 0.2355
    round_arm = np.arctan2(y, z - 1.172) * 0.072
    trunk_h = cable(s + 0.037, z)
    sleeve_h = cable(round_arm + 0.037, ax)
    h = trunk_h + (sleeve_h - trunk_h) * on_sleeve
    seam = np.exp(-(armhole / 0.0045) ** 2) * smooth(1.045, 1.055, z)
    h = h * (1 - 0.8 * seam)
    lift = 0.0065 * h
    # Hem, cuffs, front bands and collar are ribbed.
    hem = smooth(0.744, 0.738, z) * (ax < 0.36)
    ribs = rib(s, 0.0125)
    h, lift = h + (ribs - h) * hem, lift + (0.0045 * ribs + 0.001 - lift) * hem
    cuff = smooth(0.448, 0.454, ax)
    ribs = rib(round_arm, 0.0125)
    h, lift = h + (ribs - h) * cuff, lift + (0.0045 * ribs - lift) * cuff
    wide = np.interp(z, [0.65, 1.02, 1.12, 1.22, 1.30], [0.031, 0.033, 0.050, 0.052, 0.040])
    near = np.minimum(e, top * 0.85)
    band = smooth(wide + 0.0015, wide - 0.0015, near) * (ax < 0.24)
    ribs = rib(near, 0.0110)
    h, lift = h + (ribs - h) * band, lift + (0.0065 + 0.0035 * ribs - lift) * band
    # Pockets.
    px, pz = ax - 0.212, z - 0.822
    pocket = smooth(0.0015, -0.0015, np.maximum(np.abs(px) - 0.052 , np.abs(pz) - 0.066)) * (y < 0)
    welt = pocket * smooth(0.038, 0.041, pz)
    inside = cable(px + 0.037, z + 0.03)
    inside = inside + (rib(px, 0.0105) - inside) * smooth(0.038, 0.041, pz)
    rim = smooth(-0.010, 0, np.maximum(np.abs(px) - 0.052, -pz - 0.066))
    h = h + (inside - h) * pocket
    lift = lift + (0.0085 + 0.0055 * inside + 0.003 * welt - 0.003 * rim - lift) * pocket
    return lift, h


def cardigan(p):
    plain = cardigan_plain(p)
    near = np.abs(plain) < 0.03
    lift = np.zeros(plain.shape, dtype=np.float32)
    lift[near] = knit(p[near])[0]
    lift = -melt(-lift, np.full_like(lift, 0.0010), 0.003)
    outer = plain - lift
    d = np.maximum(outer, -(plain + THICK))
    e, top = edge_of(p)
    d = -melt(-d, np.minimum(e, 0.06), 0.006)
    d = -melt(-d, top, 0.006)
    d = -melt(-d, p[..., 2] - HEM, 0.006)
    return -melt(-d, CUFF - np.abs(p[..., 0]), 0.006)


def cardigan_paint(p, n):
    _, h = knit(p)
    c = wool("93301e", p, h)
    c = mix(c, rgb("5a1a10"), 0.30 * smooth(0.0, -0.9, n[..., 2]))
    c = mix(c, rgb("b04a2c"), 0.25 * smooth(0.2, 0.9, n[..., 2]))
    return mix(c, rgb("4a1810"), smooth(-0.004, -0.007, cardigan_plain(p)) * 0.6)


def disc(p, c, r, thick, n):
    """A round button facing along n."""
    n = np.asarray(n) / np.linalg.norm(n)
    q = p - np.asarray(c, dtype=np.float32)
    along = q @ n.astype(np.float32)
    out = np.linalg.norm(q - along[..., None] * n, axis=-1)
    a, b = out - r + 0.002, np.abs(along) - thick + 0.002
    return np.hypot(np.maximum(a, 0), np.maximum(b, 0)) + np.minimum(np.maximum(a, b), 0) - 0.002, out, along, q


def buttons(places, r, field, code):
    spots = []
    for x, z in places:
        # Sewn on to the highest of the wool behind it, so none of it sinks.
        round_ = np.linspace(0, math.tau, 9)[:-1]
        y = min(float(front_of(field, np.array(x + a * r * 0.7), np.array(z + b * r * 0.7))) for a, b in zip(np.cos(round_), np.sin(round_)))
        y1 = front_of(field, np.array(x + 0.012), np.array(z))
        y2 = front_of(field, np.array(x - 0.012), np.array(z))
        way = np.array([float(y1 - y2) / 0.024, -1.0, 0.05])
        spots.append(((x, y - r * 0.16, z), way))

    def shape(p):
        best = None
        for c, way in spots:
            d, out, along, q = disc(p, c, r, r * 0.22, way)
            d = d + 0.0016 * smooth(r * 0.75, r * 0.6, out)
            for hx in (-1, 1):
                for hz in (-1, 1):
                    d = np.maximum(d, r * 0.13 - np.hypot(q[..., 0] - hx * r * 0.25, q[..., 2] - hz * r * 0.25))
            best = d if best is None else np.minimum(best, d)
        return best

    def colour(p, n):
        grainy = noise(p * vec(1, 1, 5), 160)
        c = mix(np.broadcast_to(rgb(code), p.shape), rgb(code) * 1.35, smooth(0.4, 0.8, grainy) * 0.6)
        for c0, _ in spots:
            out = np.hypot(p[..., 0] - c0[0], p[..., 2] - c0[2])
            c = mix(c, rgb(code) * 0.55, 0.7 * np.exp(-((out - r * 0.70) / (r * 0.08)) ** 2))
        return c
    xs, zs = [c[0][0] for c in spots], [c[0][2] for c in spots]
    ys = [c[0][1] for c in spots]
    m = r + 0.006
    return shape, (min(xs) - m, min(ys) - m, min(zs) - m), (max(xs) + m, max(ys) + m, max(zs) + m), colour


# ---------------------------------------------------------------- shirt
SHIRT = [(0.90, 0.166, 0.146, -0.004), (0.98, 0.166, 0.150, -0.010), (1.03, 0.172, 0.158, -0.012), (1.10, 0.170, 0.156, -0.012),
         (1.17, 0.160, 0.130, -0.004), (1.22, 0.138, 0.102, 0.004), (1.255, 0.092, 0.080, 0.010), (1.285, 0.064, 0.064, 0.012), (1.33, 0.063, 0.063, 0.012)]
VEE_Z, VEE = (1.146, 1.20, 1.26, 1.32), (0.0, 0.030, 0.049, 0.056)


def shirt_plain(p, sleeves):
    d = barrel(p, SHIRT)
    if sleeves:
        q = mirrored(p)
        s = chain(q, [(0.11, 0.0, 1.180), (0.19, 0.0, 1.190), (0.30, 0.004, 1.186), (0.405, 0.002, 1.186)], [0.068, 0.065, 0.062, 0.060], 0.03)
        roll = np.hypot(q[..., 1], q[..., 2] - 1.188) - 0.0580 - 0.0035 * np.cos((q[..., 0] - 0.405) / 0.0075)
        roll = np.maximum(roll, np.abs(q[..., 0] - 0.405) - 0.029)
        d = melt(melt(d, s, 0.040), roll, 0.006)
    return d


def shirt_detail(p):
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    ax = np.abs(x)
    front = smooth(0.02, -0.03, y)
    vee = np.where(z > VEE_Z[0], ax - np.interp(z, VEE_Z, VEE), 9.0)
    vee = np.where(y < 0.01, vee, 9.0)
    top = 1.300 + 0.012 * smooth(0.0, 0.06, y) - z
    body_ = np.stack([x, y, z * 0.22], axis=-1)
    folds = fbm(body_, 19, 2) - 0.5
    lift = 0.0065 * folds * smooth(1.25, 1.18, z)
    sleeve = smooth(0.17, 0.22, ax) * smooth(0.375, 0.36, ax)
    lift = lift + sleeve * 0.006 * (fbm(p * vec(1.3, 0.5, 0.5), 38, 5) - 0.5)
    # The collar lies open in two points.
    tip = 0.034 + 0.030 * smooth(1.262, 1.215, z)
    collar = smooth(0.0015, -0.0015, np.minimum(vee, top * 0.8) - tip) * smooth(1.206, 1.209, z + 0.10 * np.abs(ax - 0.075))
    lift = lift + collar * 0.0065
    placket = smooth(0.0165, 0.0150, ax) * front * smooth(1.150, 1.144, z)
    lift = lift + placket * 0.0022
    return lift, vee, top, folds, collar, placket


def shirt(sleeves):
    def field(p):
        plain = shirt_plain(p, sleeves)
        lift, vee, top, *_ = shirt_detail(p)
        d = np.maximum(plain - lift, -(plain + 0.005))
        d = -melt(-d, np.minimum(vee, 0.05), 0.004)
        d = -melt(-d, top, 0.004)
        d = np.maximum(d, 0.945 - p[..., 2])
        if not sleeves:
            d = np.maximum(d, np.abs(p[..., 0]) - 0.150)
        return np.maximum(d, np.abs(p[..., 0]) - 0.432)
    return field


def shirt_paint(p, n):
    _, vee, top, folds, collar, placket = shirt_detail(p)
    c = mix(np.broadcast_to(rgb("f0e2c6"), p.shape), rgb("dac8a8"), smooth(0.05, -0.28, folds))
    c = mix(c, rgb("fbf3e2"), 0.6 * smooth(0.05, 0.25, folds))
    c = mix(c, rgb("a8926f"), 0.5 * np.exp(-((collar - 0.5) / 0.25) ** 2) + 0.4 * np.exp(-((placket - 0.5) / 0.25) ** 2))
    return c * (1 - 0.12 * smooth(0, -0.9, n[..., 2]))[..., None]


# ---------------------------------------------------------------- apron
def apron_sheet(p):
    """Off the shirt and out over the trousers."""
    t = [(0.50, 0.265, 0.215, -0.010), (0.70, 0.245, 0.206, -0.010), (0.85, 0.222, 0.192, -0.008), (0.95, 0.206, 0.192, -0.010),
         (1.00, 0.194, 0.186, -0.012), (1.10, 0.187, 0.176, -0.012), (1.17, 0.180, 0.152, -0.004), (1.25, 0.12, 0.10, 0.006), (1.30, 0.072, 0.072, 0.012)]
    return barrel(p, t)


def apron_parts(p):
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    ax = np.abs(x)
    angle = np.abs(np.arctan2(x, -y))
    skirt = np.maximum(np.maximum(angle * 0.20 - 0.265, z - 0.985), 0.535 - z)
    bib = np.maximum(np.maximum(ax - np.interp(z, [0.97, 1.13], [0.115, 0.082]), z - 1.128), np.maximum(0.96 - z, y + 0.02))
    band = np.abs(z - 0.972) - 0.021
    lean = np.interp(z, [1.10, 1.20, 1.27], [0.072, 0.084, 0.076])
    strap = np.maximum(np.maximum(np.abs(ax - lean) - 0.0115, 1.10 - z), z - 1.268)
    back = np.maximum(np.maximum(np.abs(ax - np.interp(z, [0.97, 1.25], [0.02, 0.078])) - 0.0115, 0.97 - z), -y)
    strap = np.where(y > 0, back, strap)
    return skirt, bib, band, strap


def apron(p):
    skirt, bib, band, strap = apron_parts(p)
    sheet = apron_sheet(p)
    angle = np.arctan2(p[..., 0], -p[..., 1])
    z = p[..., 2]
    pleat = 0.0075 * np.sin(angle * 13 + 0.7 * np.sin(z * 9)) * smooth(0.95, 0.72, z)
    lift = pleat + 0.003 * smooth(0.0, -0.004, band) + 0.003 * smooth(0, -0.003, strap)
    pocket = np.maximum(np.abs(np.abs(p[..., 0]) - 0.085) - 0.058, np.abs(z - 0.800) - 0.060)
    lift = lift + 0.004 * smooth(0.001, -0.001, pocket) * (p[..., 1] < 0)
    d = np.maximum(sheet - lift, -(sheet - lift + 0.005))
    where = np.minimum(np.minimum(skirt, bib), np.minimum(band, strap))
    return -melt(-d, -where, 0.003)


def apron_paint(p, n):
    skirt, bib, band, strap = apron_parts(p)
    x, z = p[..., 0], p[..., 2]
    base, dark, pale = rgb("4f7277"), rgb("2f474d"), rgb("7fa0a0")
    c = mix(np.broadcast_to(base, p.shape), dark, smooth(0.45, 0.75, fbm(p * vec(1, 1, 0.3), 22)) * 0.7)
    angle = np.arctan2(x, -p[..., 1])
    ridge = np.sin(angle * 13 + 0.7 * np.sin(z * 9)) * smooth(0.95, 0.75, z)
    c = mix(c, pale, 0.35 * smooth(0.3, 1, ridge))
    c = mix(c, dark, 0.45 * smooth(-0.3, -1, ridge))
    where = np.minimum(np.minimum(skirt, bib), np.minimum(band, strap))
    c = mix(c, rgb("e3d6ba"), 0.8 * np.exp(-((where + 0.0085) / 0.0011) ** 2) * smooth(-0.2, 0.3, np.sin((x + z) * 900)))
    pocket = np.maximum(np.abs(np.abs(x) - 0.085) - 0.058, np.abs(z - 0.800) - 0.060)
    c = mix(c, dark, 0.7 * np.exp(-(pocket / 0.0018) ** 2) * (p[..., 1] < 0))
    # Two stripes near the hem, and a dusting of flour.
    for at in (0.575, 0.592):
        c = mix(c, rgb("e3d6ba"), 0.75 * smooth(0.0036, 0.0026, np.abs(z - at)))
    flour = smooth(0.62, 0.80, fbm(p, 26, 9)) * smooth(0.62, 0.75, z) * smooth(0.95, 0.85, z)
    return mix(c, rgb("efe8da"), 0.35 * flour)


# ---------------------------------------------------------------- raincoat
# To the design of tools/character/raincoat.py: gold sailcloth, rope and wooden
# toggles, flap pockets and a hood down her back.
COAT = [(0.54, 0.302, 0.234, 0.0), (0.65, 0.292, 0.230, 0.0), (0.80, 0.270, 0.218, -0.002), (0.90, 0.250, 0.208, -0.006), (1.00, 0.226, 0.198, -0.010),
        (1.10, 0.210, 0.190, -0.010), (1.17, 0.198, 0.166, -0.004), (1.22, 0.170, 0.132, 0.004), (1.26, 0.120, 0.102, 0.010), (1.30, 0.090, 0.086, 0.012), (1.36, 0.092, 0.090, 0.012)]
COAT_HEM, COAT_VEE, COAT_CUFF = 0.560, 1.204, 0.604
TOGGLES = (1.165, 1.055, 0.945, 0.835)


def coat_plain(p):
    q = mirrored(p)
    d = barrel(p, COAT)
    sleeve = chain(q * vec(1, 1.06, 1), [(0.10, 0.0, 1.160), (0.215, 0.0, 1.176), (0.38, 0.004, 1.176), (0.60, 0.0, 1.184)], [0.086, 0.088, 0.080, 0.077], 0.03)
    return melt(d, np.maximum(sleeve, q[..., 0] - 0.65), 0.055)


def coat_marks(p):
    """Placket, pockets, flaps and rolled edges, each 0 to 1, and the stitching."""
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    ax = np.abs(x)
    front = y < 0
    placket = smooth(0.0010, -0.0010, np.abs(x - 0.010) - 0.029) * front * (z < COAT_VEE + 0.01)
    corner = lambda dx, dz, r: np.hypot(np.maximum(dx + r, 0), np.maximum(dz + r, 0)) + np.minimum(np.maximum(dx + r, dz + r), 0) - r
    pocket_d = corner(np.abs(ax - 0.178) - 0.058, np.abs(z - 0.722) - 0.078, 0.016)
    flap_d = corner(np.abs(ax - 0.178) - 0.063, np.abs(z - 0.797) - 0.027, 0.006)
    pocket = smooth(0.0012, -0.0012, pocket_d) * front
    flap = smooth(0.0012, -0.0012, flap_d) * front
    trunk_ = ax < 0.40
    hem = np.exp(-((z - COAT_HEM - 0.006) / 0.0055) ** 2) * trunk_
    cuff = np.exp(-((ax - COAT_CUFF + 0.006) / 0.0055) ** 2) + 0.6 * np.exp(-((ax - COAT_CUFF + 0.050) / 0.0032) ** 2)
    line = lambda d, w=0.0011: np.exp(-(d / w) ** 2)
    dash = lambda t: smooth(-0.35, -0.1, np.sin(t / 0.0085 * math.pi))
    thread = (line(x + 0.013) + line(x - 0.033)) * dash(z) * front * (z < COAT_VEE - 0.004) * (z > COAT_HEM + 0.02)
    thread = np.maximum(thread, line(z - COAT_HEM - 0.040) * dash((np.arctan2(x, -y)) * 0.27) * trunk_)
    around = np.where(np.abs(ax - 0.178) > 0.048, z, x)
    thread = np.maximum(thread * (1 - pocket), line(pocket_d + 0.0075) * dash(around) * pocket * (1 - flap))
    thread = np.maximum(thread, line(flap_d + 0.0065) * dash(np.where(np.abs(ax - 0.178) > 0.056, z, x)) * flap)
    return placket, pocket, flap, hem, cuff, thread


def coat_hood(p):
    points, fat = [], []
    for t in np.linspace(0, 1, 21):
        a = math.radians(-68 + 316 * t)
        back = max(0.0, math.sin(a)) ** 1.3
        ends = 1 - float(smooth(0, 0.3, min(t, 1 - t)))
        r = 0.108 + 0.060 * back
        points.append((math.cos(a) * r - math.cos(a) * 0.05 * ends, math.sin(a) * r + 0.006 - 0.048 * ends, 1.290 - 0.020 * back - 0.060 * ends))
        fat.append((0.021 + 0.026 * back) * (0.40 + 0.60 * float(smooth(0, 0.12, min(t, 1 - t)))))
    d = chain(p, points, fat, 0.02)
    sag = ellipsoid(p, (0, 0.172, 1.205), (0.128, 0.050, 0.125))
    d = melt(d, sag, 0.05)
    # The mouth of the hood, folded down on itself.
    fold = ellipsoid(p, (0, 0.135, 1.318), (0.088, 0.046, 0.032))
    return -melt(-d, fold, 0.022)


def coat_cloth(p):
    plain = coat_plain(p)
    x, z = p[..., 0], p[..., 2]
    placket, pocket, flap, hem, cuff, thread = coat_marks(p)
    fold = fbm(p * vec(1, 1, 0.35), 15, 6) - 0.5
    hang = np.sin(np.arctan2(x, -p[..., 1]) * 7 + 0.6) * smooth(0.95, 0.56, z)
    rumple = np.sin(np.abs(x) * 95 + 5 * noise(p, 14)) * smooth(0.27, 0.36, np.abs(x)) * (z > 1.0)
    lift = 0.011 * fold + 0.0055 * hang + 0.0026 * rumple + 0.0035 * placket + 0.0060 * pocket + 0.0055 * flap + 0.0045 * np.maximum(hem, cuff) - 0.0008 * thread
    lift = -melt(-lift, np.full_like(lift, 0.0010), 0.003)
    outer = plain - lift
    d = np.maximum(outer, -(plain + 0.006))
    vee = np.where((z > COAT_VEE) & (p[..., 1] < 0.012), np.abs(x) - 0.60 * (z - COAT_VEE), np.where(p[..., 1] < 0.012, np.hypot(x, z - COAT_VEE), 9.0))
    top = 1.314 + 0.016 * smooth(0.0, 0.06, p[..., 1]) - z
    for keep in (np.minimum(vee, 0.06), top, z - COAT_HEM, COAT_CUFF - np.abs(x)):
        d = -melt(-d, keep, 0.005)
    return d


def raincoat(p):
    return melt(coat_cloth(p), coat_hood(p), 0.010)


def coat_paint(p, n):
    base, ochre, shade = rgb("f0a81c"), rgb("dc9320"), rgb("a86a1c")
    c = mix(np.broadcast_to(base, p.shape), ochre, smooth(0.38, 0.75, fbm(p, 13, 1)) * 0.60)
    c = mix(c, rgb("f3bb45"), 0.55 * smooth(0.55, 0.85, fbm(p * vec(1, 1, 0.4), 26, 8)))
    placket, pocket, flap, hem, cuff, thread = coat_marks(p)
    seam = lambda m: 4 * m * (1 - m)
    c = mix(c, shade, 0.7 * np.maximum(np.maximum(seam(placket), seam(pocket)), seam(flap)))
    c = mix(c, shade, 0.35 * smooth(0.62, 0.56, p[..., 2]) * smooth(0.4, 0.7, fbm(p, 20, 3)))
    c = mix(c, shade, 0.30 * smooth(-0.1, -0.9, n[..., 2]))
    c = mix(c, rgb("ecc46c"), 0.85 * np.clip(np.maximum(hem, cuff), 0, 1))
    own = coat_hood(p) > 0.003
    c = mix(c, rgb("f6dc9c"), 0.95 * np.clip(thread, 0, 1) * own)
    return c


def coat_trims():
    """The toggles, their rope and the leather tabs that hold it."""
    reach = np.linspace(-0.088, 0.108, 9)
    rope, wood, tabs = [], [], []
    for z in TOGGLES:
        y = front_of(coat_cloth, reach, np.full(9, z))
        for off in (-0.0068, 0.0068):
            rope.append([(x, yy - 0.0115 - 0.004 * math.sin(i / 8 * math.pi), z + off * (1 - 0.35 * math.sin(i / 8 * math.pi))) for i, (x, yy) in enumerate(zip(reach, y))])
        for end in (0, 8):
            tabs.append((reach[end], y[end] - 0.003, z))
        ym = float(front_of(coat_cloth, np.array(0.010), np.array(z)))
        wood.append([(0.004, ym - 0.016, z - 0.035), (0.010, ym - 0.0200, z), (0.016, ym - 0.016, z + 0.035)])

    def ropes(p):
        return np.minimum.reduce([chain(p, r, [0.0036] * 9, 0.001) for r in rope]) + 0.0005 * np.sin((p[..., 0] + 0.6 * p[..., 2]) * 1500)

    def leather_tabs(p):
        return np.minimum.reduce([box(p, t, (0.0145, 0.0095, 0.0165), 0.004) for t in tabs])

    def toggles(p):
        return np.minimum.reduce([chain(p, w, [0.0062, 0.0122, 0.0062], 0.006) for w in wood])
    return ropes, leather_tabs, toggles


def raincoat_top():
    ropes, tabs, toggles = coat_trims()
    lo, hi = (-0.12, -0.26, 0.72), (0.14, -0.10, 1.22)
    grain = lambda p, n: mix(np.broadcast_to(rgb("7a4a2a"), p.shape), rgb("a56c3e"), smooth(0.4, 0.8, noise(p * vec(1, 1, 0.12), 420)) * 0.7 + 0.3 * smooth(0.3, 1, n[..., 2]))
    twist = lambda p, n: mix(np.broadcast_to(rgb("dcbf86"), p.shape), rgb("93703f"), smooth(0.1, 0.9, np.sin((p[..., 0] + 0.6 * p[..., 2]) * 1500)) * 0.7)
    highs = [fine("Raincoat", raincoat, (-0.615, -0.27, 0.55), (0.615, 0.27, 1.35), 0.0026, coat_paint), fine("Ropes", ropes, lo, hi, 0.0013, twist),
             fine("Tabs", tabs, lo, hi, 0.0015, leather("63381f")), fine("Toggles", toggles, lo, hi, 0.0014, grain)]
    lows = [light(highs[0], 16000, lambda p: (coat_plain(p) < -0.0052) & (coat_hood(p) > -0.002) | (coat_hood(p) < -0.008)), light(highs[1], 2400), light(highs[2], 700), light(highs[3], 1000)]
    return bake(highs, join(lows, "Raincoat"), "nell_raincoat", 2048, crease=0.030, reach=0.006, dark=0.62)


# ---------------------------------------------------------------- trousers
WAIST = [(0.78, 0.206, 0.168, 0.0), (0.86, 0.206, 0.172, -0.002), (0.93, 0.188, 0.166, -0.006), (0.99, 0.174, 0.158, -0.010), (1.02, 0.174, 0.158, -0.010)]
LEG = [(0.104, 0.0, 0.830), (0.158, -0.012, 0.540), (0.190, 0.002, 0.290)]


def trousers_plain(p):
    q = mirrored(p)
    d = np.maximum(barrel(p, WAIST), 0.80 - p[..., 2])
    legs = chain(q, LEG, [0.110, 0.112, 0.102], 0.04)
    legs = np.maximum(legs, 0.245 - p[..., 2])
    legs = np.maximum(legs, 0.008 - q[..., 0] - 9 * np.maximum(p[..., 2] - 0.755, 0))
    return melt(d, legs, 0.060)


def leg_axis(p):
    q = mirrored(p)
    z = q[..., 2]
    cx = np.interp(z, [0.29, 0.54, 0.83], [0.190, 0.158, 0.104])
    return q[..., 0] - cx, q[..., 1]


def trousers_folds(p):
    dx, y = leg_axis(p)
    z = p[..., 2]
    a = np.arctan2(dx, -y)
    side = np.sign(p[..., 0])
    warp = 1.3 * noise(p, 9, 3)
    low = np.sin((z * 95 + 1.6 * np.cos(a) + 5 * warp + side)) * smooth(0.50, 0.36, z)
    knee = np.sin((z * 60 + 2.2 * np.sin(a) + 4 * warp + 2 * side)) * np.exp(-((z - 0.53) / 0.10) ** 2)
    hang = np.sin(a * 5 + 5 * warp + side) * smooth(0.46, 0.62, z) * smooth(0.93, 0.80, z)
    return 0.45 * low + 0.35 * knee + 0.5 * hang


def cuffs(p):
    dx, y = leg_axis(p)
    z = p[..., 2]
    out = np.hypot(dx, y / 0.98)
    ring = out - 0.1135 - 0.003 * np.sin((z - 0.214) / 0.108 * math.pi)
    d = np.maximum(ring, -(ring + 0.013))
    lean = z + 0.004 * np.sin(np.arctan2(dx, -y) * 3)
    return -melt(-d, 0.054 - np.abs(lean - 0.268), 0.010)


def belt(p):
    q = barrel(p, WAIST)
    return -melt(-np.maximum(q - 0.0105, -(q - 0.001)), 0.0245 - np.abs(p[..., 2] - 0.962), 0.005)


def loops(p):
    q = barrel(p, WAIST)
    angle = np.arctan2(p[..., 0], -p[..., 1])
    d = 9.0
    for at in (0.55, -0.55, 1.5, -1.5, 2.6, -2.6):
        d = np.minimum(d, np.abs((angle - at) * 0.165) - 0.0085)
    return np.maximum(np.maximum(q - 0.0150, -(q - 0.0095)), np.maximum(d, np.abs(p[..., 2] - 0.962) - 0.034))


def trousers(p):
    plain = trousers_plain(p)
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    lift = 0.0058 * trousers_folds(p)
    seam = np.exp(-(x / 0.0025) ** 2) * (y < 0) * smooth(0.80, 0.82, z)
    outer = plain - lift + 0.0022 * seam
    d = np.maximum(outer, -(plain + 0.010))
    return np.maximum(d, z - 1.000)


def trousers_paint(p, n):
    h = trousers_folds(p)
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    base = rgb("23293b")
    c = mix(np.broadcast_to(base, p.shape), rgb("141826"), smooth(0.05, -0.7, h) * 0.85)
    c = mix(c, rgb("3c4458"), 0.65 * smooth(0.15, 0.85, h))
    c = mix(c, rgb("484f60"), 0.35 * smooth(0.55, 0.8, fbm(p * vec(1, 1, 0.35), 24, 4)))
    dx, ly = leg_axis(p)
    outseam = np.exp(-(ly / 0.0022) ** 2) * (dx > 0) * (z < 0.93)
    c = mix(c, rgb("101320"), 0.6 * outseam)
    c = mix(c, rgb("a07c3e"), 0.45 * (np.exp(-((ly - 0.006) / 0.001) ** 2)) * (dx > 0) * (z < 0.93) * (np.sin(z * 900) > -0.2))
    c = mix(c, rgb("101320"), 0.6 * np.exp(-(x / 0.002) ** 2) * (z > 0.76))
    return c


def cuff_paint(p, n):
    c = mix(np.broadcast_to(rgb("7c828e"), p.shape), rgb("646b7a"), smooth(0.4, 0.85, fbm(p, 26)))
    z = p[..., 2]
    for at in (0.222, 0.312):
        c = mix(c, rgb("474a6c"), 0.6 * np.exp(-((z - at) / 0.0016) ** 2))
    return c


def leather(code):
    def colour(p, n):
        c = mix(np.broadcast_to(rgb(code), p.shape), rgb(code) * 0.68, smooth(0.45, 0.9, fbm(p, 30)))
        return mix(c, np.minimum(rgb(code) * 1.5, 1), 0.4 * smooth(0.6, 0.85, fbm(p, 60, 3)))
    return colour


def belt_paint(p, n):
    c = leather("5f3a26")(p, n)
    edge = np.abs(np.abs(p[..., 2] - 0.962) - 0.0195)
    return mix(c, rgb("2c180f"), 0.7 * np.exp(-(edge / 0.0014) ** 2))


BRASS = "c08a35"


def brass(p, n):
    c = mix(np.broadcast_to(rgb(BRASS), p.shape), rgb("6e4615"), smooth(0.45, 0.8, fbm(p, 60)) * 0.7)
    c = mix(c, rgb("f4d68a"), 0.8 * smooth(0.45, 0.95, n[..., 2]))
    return mix(c, rgb("5c3a12"), 0.4 * smooth(-0.2, -0.9, n[..., 2]))


def fittings():
    """The buckle, and her pocket watch on its strap."""
    by = float(front_of(belt, np.array(0.004), np.array(0.962))) - 0.0035
    wx, wz = 0.092, 0.868
    wy = float(front_of(trousers, np.array(wx), np.array(wz))) - 0.011
    ty = float(front_of(belt, np.array(wx), np.array(0.955))) - 0.004

    def shape(p):
        q = p - vec(0.004, by, 0.962)
        frame = np.maximum(np.abs(q[..., 0]) - 0.026, np.abs(q[..., 2]) - 0.030)
        hollow = np.maximum(np.abs(q[..., 0]) - 0.0185, np.abs(q[..., 2]) - 0.0225)
        d = np.maximum(np.maximum(frame, -hollow), np.abs(q[..., 1]) - 0.0045)
        d = np.minimum(d, limb(p, (-0.020, by - 0.004, 0.962), (0.024, by - 0.005, 0.962), 0.0028, 0.0024))
        case, out, along, _ = disc(p, (wx, wy, wz), 0.0315, 0.0085, (0.12, -1, 0.05))
        face = np.maximum(out - 0.0255, 0.0062 - along)
        d = np.minimum(d, np.maximum(case, -face))
        d = np.minimum(d, limb(p, (wx, wy, wz + 0.031), (wx, wy, wz + 0.039), 0.0052, 0.0052))
        w = p - vec(wx, wy, wz + 0.049)
        ring = np.hypot(np.hypot(w[..., 0], w[..., 2]) - 0.0095, w[..., 1]) - 0.0022
        return np.minimum(d, ring)

    def colour(p, n):
        c = brass(p, n)
        q = p - vec(wx, wy, wz)
        out = np.hypot(q[..., 0], q[..., 2])
        front = (q[..., 1] < -0.003) & (out < 0.0252)
        dial = np.broadcast_to(rgb("f1e6cc"), p.shape)
        a = np.arctan2(q[..., 0], q[..., 2])
        tick = (np.abs(np.sin(a * 6)) < 0.16) & (out > 0.0185) & (out < 0.0232)
        hands = (np.minimum(limb(q * vec(1, 0, 1), (0, 0, 0), (0.012, 0, 0.011), 0.0011, 0.0006),
                            limb(q * vec(1, 0, 1), (0, 0, 0), (-0.007, 0, 0.009), 0.0014, 0.0008)) < 0) | (out < 0.0022)
        dial = mix(dial, rgb("2a1d14"), (tick | hands).astype(float))
        return np.where(front[..., None], dial, c)

    def tab(p):
        strap = chain(p, [(wx, ty - 0.004, 0.985), (wx, ty - 0.004, 0.945), (wx, wy, wz + 0.057)], [0.004] * 3)
        return np.maximum(strap - 0.003, np.abs(p[..., 0] - wx) - 0.0065)
    return shape, colour, tab, (by, wy)


# ---------------------------------------------------------------- boots
TURN = math.radians(9)


def boot_frame(p):
    """Along the foot: across, forward, up, from under the ankle."""
    q = mirrored(p)
    x, y = q[..., 0] - 0.200, -(q[..., 1] - 0.004)
    return np.stack([x * math.cos(TURN) - y * math.sin(TURN), y * math.cos(TURN) + x * math.sin(TURN), q[..., 2]], axis=-1)


def boot_plain(b):
    shaft = chain(b, [(0, -0.006, 0.300), (0, -0.006, 0.150), (0, 0.000, 0.090)], [0.056, 0.052, 0.050], 0.02)
    foot = chain(b, [(0, -0.018, 0.062), (0.0, 0.055, 0.060), (0.002, 0.105, 0.056)], [0.042, 0.043, 0.046], 0.03)
    d = melt(shaft, foot, 0.045)
    d = melt(d, ellipsoid(b, (0.002, 0.108, 0.052), (0.051, 0.052, 0.046)), 0.02)
    return np.maximum(d, np.maximum(0.030 - b[..., 2], b[..., 2] - 0.288))


def outline(b, grow):
    q = b * vec(1, 1, 0)
    return chain(q, [(0, -0.022, 0), (0, 0.050, 0), (0.003, 0.108, 0)], [0.043 + grow, 0.041 + grow, 0.052 + grow], 0.03)


def boot(p):
    b = boot_frame(p)
    d = boot_plain(b)
    x, f, z = b[..., 0], b[..., 1], b[..., 2]
    cap = f - 0.098 + 0.5 * x * x / 0.05
    d = d - 0.0022 * smooth(-0.001, 0.001, cap) * (z < 0.11)
    collar = np.abs(z - 0.278) - 0.010
    d = d - 0.004 * smooth(0.002, -0.004, collar)
    creases = np.sin(z * 210 + 2 * np.cos(x * 40)) * np.exp(-((z - 0.135) / 0.045) ** 2)
    return d - 0.0018 * creases


def sole(p):
    b = boot_frame(p)
    f, z = b[..., 1], b[..., 2]
    tread = 0.0030 * smooth(0.2, 0.6, np.sin(f * 330)) * smooth(0.016, 0.013, z)
    d = np.maximum(outline(b, 0.0075) + tread, np.maximum(z - 0.0335, -z))
    heel = np.maximum(np.maximum(0.008 - f, f - 0.034), z - 0.011)
    return -melt(-d, heel, 0.004)


def lace_points():
    """Up the front of the boot, side to side."""
    rows = []
    for t in np.linspace(0, 1, 7):
        z = 0.108 + 0.158 * t
        rows.append(z)
    spots = []
    for z in rows:
        for x in (-0.0185, 0.0185):
            f = 0.16
            for _ in range(80):
                f -= max(float(boot_plain(np.array([[x, f, z]], dtype=np.float32))[0]), 0.0002) * 0.8
            spots.append((x, f + 0.001, z))
    return spots


def laces(spots):
    def field(p):
        b = boot_frame(p)
        d = None
        for i in range(0, len(spots) - 2, 2):
            for a, c in ((i, i + 3), (i + 1, i + 2)):
                m = tuple((np.array(spots[a]) + np.array(spots[c])) / 2 + np.array([0, 0.0065, 0]))
                e = chain(b, [spots[a], m, spots[c]], [0.0024] * 3)
                d = e if d is None else np.minimum(d, e)
        top = np.array(spots[-1])
        for way in (-1, 1):
            bow = chain(b, [(0, top[1] + 0.006, top[2] + 0.004), (way * 0.022, top[1] + 0.012, top[2] + 0.010), (way * 0.026, top[1] + 0.011, top[2] - 0.006),
                            (0, top[1] + 0.007, top[2] + 0.002)], [0.0022] * 4)
            tail = chain(b, [(0, top[1] + 0.006, top[2]), (way * 0.013, top[1] + 0.012, top[2] - 0.024)], [0.0021] * 2)
            d = np.minimum(d, np.minimum(bow, tail))
        return d
    return field


def boot_paint(spots):
    def colour(p, n):
        b = boot_frame(p)
        x, f, z = b[..., 0], b[..., 1], b[..., 2]
        c = leather("6e2a20")(p, n)
        c = mix(c, rgb("a8553c"), 0.45 * smooth(0.55, 0.8, fbm(p, 34, 6)) + 0.30 * smooth(0.3, 0.95, n[..., 2]) * (f > 0.03))
        c = mix(c, rgb("3a120d"), 0.75 * np.exp(-((f - 0.098 + 0.5 * x * x / 0.05) / 0.0018) ** 2) * (z < 0.11))
        c = mix(c, rgb("3a120d"), 0.6 * np.exp(-((z - 0.263) / 0.0016) ** 2))
        tongue = (np.abs(x) < 0.0125) & (f > 0.02) & (z > 0.10)
        c = np.where(tongue[..., None], c * 0.55, c)
        for s in spots:
            eye = np.linalg.norm(b - vec(*s), axis=-1)
            c = mix(c, rgb("d8a850"), 0.9 * smooth(0.0052, 0.0044, eye))
        return c
    return colour


def sole_paint(p, n):
    c = leather("6b4a33")(p, n)
    z = p[..., 2]
    c = mix(c, rgb("2e2019"), smooth(0.014, 0.011, z))
    return mix(c, rgb("d2b184"), 0.6 * np.exp(-((z - 0.0285) / 0.0012) ** 2) * (np.sin((p[..., 0] + p[..., 1]) * 800) > 0))


# ---------------------------------------------------------------- pieces
def shell_inside(plain, depth):
    return lambda p: plain(p) < -depth


def under_cardigan(p, n):
    """The shirt, but wool-coloured where only wool should show, so a swinging
    arm that moves the cardigan never uncovers a speck of white."""
    e, _ = edge_of(p)
    return mix(shirt_paint(p, n), rgb("8a2a1b"), smooth(0.000, 0.003, e) * (p[..., 2] < 1.262))


def cardigan_top():
    field, lo, hi, colour = buttons([(-0.103, 1.075), (-0.108, 0.965), (-0.125, 0.858), (-0.137, 0.752)], 0.0215, cardigan, "c08646")
    highs = [fine("Cardigan", cardigan, (-0.54, -0.245, 0.65), (0.54, 0.235, 1.345), 0.0026, cardigan_paint),
             fine("Shirt", shirt(False), (-0.155, -0.18, 0.94), (0.155, 0.17, 1.325), 0.0022, under_cardigan),
             fine("Buttons", field, lo, hi, 0.0011, colour)]
    lows = [light(highs[0], 17000, shell_inside(cardigan_plain, 0.0045)),
            light(highs[1], 2600, lambda p: (shirt_plain(p, False) < -0.0043) | (p[:, 1] > 0.03) & (p[:, 2] < 1.24) | (np.abs(p[:, 0]) > 0.104) & (p[:, 2] < 1.20)), light(highs[2], 900)]
    made = bake(highs, join(lows, "Cardigan"), "nell_cardigan", 2048, crease=0.016, reach=0.008, dark=0.38)
    # Behind the lapels the shirt sits well back, so a swinging arm can't push it through.
    for v in made.data.vertices:
        p = np.array(v.co)
        if p[1] < 0.03 and float(shirt_plain(p[None], False)[0]) < 0.0040:
            v.co.y += 0.020 * float(smooth(0.055, 0.088, abs(p[0]))) * float(smooth(1.26, 1.21, p[2]))
    return made


def apron_top():
    field, lo, hi, colour = buttons([(0.0, 1.135)], 0.0062, shirt(True), "d9cdb4")
    highs = [fine("Blouse", shirt(True), (-0.44, -0.18, 0.94), (0.44, 0.17, 1.325), 0.0024, shirt_paint),
             fine("Apron", apron, (-0.28, -0.24, 0.52), (0.28, 0.22, 1.28), 0.0022, apron_paint),
             fine("Button", field, lo, hi, 0.0008, colour)]
    lows = [light(highs[0], 7000, lambda p: shirt_plain(p, True) < -0.0043), light(highs[1], 7000), light(highs[2], 80)]
    return bake(highs, join(lows, "Kitchen"), "nell_kitchen", 2048, crease=0.02, reach=0.007, dark=0.3)


def trouser_legs():
    metal, colour, tab, _ = fittings()
    highs = [fine("Trousers", trousers, (-0.32, -0.19, 0.24), (0.32, 0.19, 1.005), 0.0026, trousers_paint),
             fine("Cuffs", cuffs, (-0.32, -0.13, 0.205), (0.32, 0.13, 0.33), 0.0022, cuff_paint),
             fine("Belt", lambda p: belt(p), (-0.20, -0.19, 0.92), (0.20, 0.17, 1.00), 0.0020, belt_paint),
             fine("Loops", lambda p: np.minimum(loops(p), tab(p)), (-0.20, -0.20, 0.90), (0.20, 0.18, 1.00), 0.0018, leather("7a4a2e")),
             fine("Brass", metal, (-0.03, -0.215, 0.83), (0.13, -0.13, 1.0), 0.0010, colour)]
    lows = [light(highs[0], 7500, lambda p: trousers_plain(p) < -0.0055), light(highs[1], 2200), light(highs[2], 1000), light(highs[3], 700),
            light(highs[4], 2200)]
    return bake(highs, join(lows, "Trousers"), "nell_trousers", 2048, crease=0.03, reach=0.006, dark=0.35)


def boots_feet():
    spots = lace_points()
    lo, hi = (-0.29, -0.19, -0.004), (0.29, 0.075, 0.295)
    highs = [fine("Boots", boot, lo, hi, 0.0020, boot_paint(spots)), fine("Soles", sole, lo, (0.29, 0.075, 0.04), 0.0018, sole_paint),
             fine("Laces", laces(spots), (-0.26, -0.13, 0.09), (0.26, 0.0, 0.29), 0.0014, lambda p, n: mix(np.broadcast_to(rgb("3a2219"), p.shape), rgb("8a5a3c"), smooth(-0.2, 0.9, n[..., 2])))]
    lows = [light(highs[0], 4600, lambda p: p[:, 2] < 0.0302), light(highs[1], 2400), light(highs[2], 3600)]
    return bake(highs, join(lows, "Boots"), "nell_boots", 1024, crease=0.015, reach=0.004, dark=0.35)
