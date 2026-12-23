"""Jo's head. The skin's loops, lids, lashes, teeth and moving shapes are made by
Nell's head script; the skull, the lids' cut, the paint and the look at rest are Jo's.

She is Tess's older sister: the same brown skin, round eyes, dark brows, blunt nose
and red cheeks, on a long face with high cheekbones and a firm chin.

Millimetres, as Nell's: x to her left, f forward, z up from the line of her eyes."""
import math

import numpy as np

from borrow import borrow
from shapes import chain, dabs, ellipsoid, fbm, join, limb, mix, noise, rgb, smooth, vec

base = borrow("head")
EYE_LINE = 1.503
# Her head is made at Nell's size and set on a little larger, to sit with Tess's and Dot's.
HEAD_SIZE = 1.09
EYE = base.EYE = (35.0, 47.0, 0.0)
HALF = base.HALF = 17.2
MOUTH_Z, MOUTH_HALF = base.MOUTH_Z, base.MOUTH_HALF = -59.5, 28.5
WIDE, BALL, LID = base.WIDE, base.BALL, base.LID
mouth_z, surface, flat_at, stroke = base.mouth_z, base.surface, base.flat_at, base.stroke


def world(p):
    p = np.asarray(p, dtype=np.float64) * HEAD_SIZE / 1000
    return np.stack([p[..., 0], -p[..., 1], EYE_LINE + p[..., 2]], axis=-1)


def local(p):
    p = np.asarray(p) * 1000 / HEAD_SIZE
    return np.stack([p[..., 0], -p[..., 1], p[..., 2] - EYE_LINE * 1000 / HEAD_SIZE], axis=-1)


base.world, base.local = world, local
# Her face is looked out at from lower down than Nell's: her mouth sits lower, and
# seen too steeply the line between the lips comes out as a saw.
MIDDLE = -33.0


def ray(w):
    """Where a row of the head looks out from, and how steeply. Down her neck it levels
    off slowly, so no row lands above the one before it."""
    t = np.clip((-50.0 - w) / 50.0, 0, 1)
    origin = np.stack([np.zeros_like(t), 5 - 21 * t, MIDDLE - (125 + MIDDLE) * t], axis=-1)
    return origin, np.radians(np.where(w > -50, w, -50 * (1 - t ** 1.5)))


def aim(p):
    """The row and column that looks at a point on the front of the face."""
    p = np.asarray(p, dtype=np.float64)
    f = p[..., 1] - 5
    return (np.degrees(np.arctan2(p[..., 0], f)),
            np.degrees(np.arctan2(p[..., 2] - MIDDLE, np.hypot(p[..., 0], f))))


base.ray, base.aim = ray, aim

# How she looks when she isn't doing anything: level and attentive, a mouth that
# neither smiles nor sulks.
base.REST = dict(low=0.10, cheek=0.10, brow=0.5, inner=0.5, outer=-0.3, sly=0.08, ease=0.72)


def named(make):
    """What Nell's script calls Nell's is Jo's here."""
    return lambda name, *rest: make(name.replace("Nell", "Jo").replace("nell", "jo"), *rest)


def picture(name, pixels):
    if name == "nell_eyes":
        # The family's eyes are nearly black, with red brown where the light gets in.
        n = len(pixels)
        g = (np.arange(n) + 0.5) / n * 2 - 1
        r = np.hypot(*np.meshgrid(g, g)) * 90
        dark = mix(pixels, pixels * np.array([0.66, 0.52, 0.56]), smooth(29.3, 28.0, r) * (pixels.sum(axis=-1) < 2.2))
        pixels = dark
    return base_picture(name.replace("nell", "jo"), pixels)


base_picture = base.picture
base.picture = picture
base.painted = named(base.painted)


def lid_edge(s, upper, shut=0.0, wide=0.0, low=0.0):
    """Rounder eyes than Nell's, like Tess's and Dot's, a little lower at the outside."""
    s = np.asarray(s, dtype=np.float64)
    lean = 1.0 * s
    top = 9.9 * (1 - np.abs(s + 0.05 * (1 - s * s)) ** 2.4) * (1 + 0.24 * wide)
    bottom = -7.4 * (1 - np.abs(s) ** 2.1) * (1 - low)
    meet = -4.0 * (1 - np.abs(s) ** 2.0)
    return lean + (top + (meet - top) * shut if upper else bottom + (meet - bottom) * shut)


def neck(p):
    return limb(p, (0, -11, -40), (0, -17, -135), 38, 40)


def skull(p):
    """The head in one piece, lids and all, as a signed distance."""
    q = p.copy()
    q[..., 0] = np.abs(q[..., 0])
    d = ellipsoid(q, (0, -22, 36), (73, 91, 86))
    d = join(d, ellipsoid(q, (0, 6, -20), (70, 70, 68)), 22)
    # A long jaw to a square, firm chin.
    d = join(d, ellipsoid(q, (0, 16, -62), (50, 54, 42)), 22)
    d = join(d, ellipsoid(q, (31, 14, -66), (17, 30, 20)), 22)
    d = join(d, ellipsoid(q, (0, 52, -84), (24, 25, 22)), 26)
    d = join(d, ellipsoid(q, (0, 56, -58), (33, 21, 24)), 16)
    # Cheekbones, high and wide, over cheeks still round enough to be Tess's sister's.
    d = join(d, ellipsoid(q, (40, 44, -21), (25, 24, 16)), 22)
    d = join(d, ellipsoid(q, (33, 34, -48), (24, 27, 20)), 24)
    # The brow, over a soft socket.
    d = join(d, limb(q, (12, 68, 21), (47, 52, 22), 7.5, 6.5), 14)
    socket = ellipsoid(q, (35, 83, 1), (25, 18, 16))
    d = -join(-d, socket, 12)
    # The nose: straight, with the family's broad round tip.
    d = join(d, chain(q, [(0, 68.5, 16), (0, 75, -5), (0, 81.5, -20)], [7.4, 8.4, 9.8], 5), 11)
    d = join(d, ellipsoid(q, (0, 83.5, -24.5), (13.8, 11.8, 11.2)), 8)
    d = join(d, ellipsoid(q, (16.0, 74.5, -28.5), (9.4, 11, 8.6)), 7)
    d = -join(-d, ellipsoid(q, (7.8, 82.5, -36.5), (4.4, 5.4, 3.3)), 3)
    # The groove from the nose to the lip, and the lips.
    d = -join(-d, limb(q, (0, 84, -38), (0, 82, -48), 2.4, 2.8), 5)
    x = q[..., 0]
    line = mouth_z(x)
    at = q.copy()
    at[..., 2] -= line + 56.0
    d = join(d, chain(at, [(0, 77.5, -50.9), (8.5, 77, -50.4), (18, 71, -52), (26, 62.5, -54.5)], [3.9, 4.5, 3.4, 1.4], 3), 4)
    d = join(d, chain(at, [(0, 74.9, -61.8), (11, 72.6, -61.8), (22, 65.4, -58.4)], [6.2, 5.6, 2.3], 3), 5.5)
    crease = np.abs(q[..., 2] - line)
    d = d + 1.2 * np.exp(-(crease / 2.0) ** 2) * smooth(MOUTH_HALF + 5, MOUTH_HALF - 3, x) * smooth(45, 60, q[..., 1])
    # The first of a fold from the nose to beside the mouth.
    fold = chain(q, [(23, 74, -27), (31, 66, -41), (35, 58, -57)], [0, 0, 0])
    d = d + 1.3 * np.exp(-(fold / 3.0) ** 2)
    d = join(d, neck(q), 15)
    lids = np.linalg.norm(q - vec(*EYE), axis=-1) - LID
    return join(d, lids, 5.0)


#           height above the eyes, and how far forward her hair starts there
HAIRLINE = ((-80, -64, -40, -22, 6, 22, 42, 58, 68, 75, 80), (-34, -34, -22, -16, 2, 22, 36, 50, 64, 80, 130))


def scalp(q):
    """Below nothing where her hair grows: how far past the hairline a point is."""
    return np.maximum(q[..., 1] - np.interp(q[..., 2], *HAIRLINE), -66.0 - q[..., 2])


SKIN, WARM, DEEP = rgb("a8653a"), rgb("c27d4a"), rgb("6d3a20")
base.skull, base.lid_edge, base.neck = skull, lid_edge, neck


def skin_tone(p, ao):
    """Skin anywhere on her, in world metres."""
    c = mix(np.broadcast_to(SKIN, p.shape), WARM, 0.55 * smooth(0.4, 0.75, fbm(p, 14)))
    c = mix(c, rgb("b05a36"), 0.38 * smooth(0.48, 0.74, fbm(p, 24, 3)))
    c = mix(c, rgb("9a6a3c"), 0.34 * smooth(0.48, 0.74, fbm(p, 20, 8)))
    return mix(c, DEEP, 0.55 * (1 - ao))


def paint():
    n = WIDE // 2
    u, w = flat_at(n)
    k = 8
    near = surface(u[k // 2::k, k // 2::k], w[k // 2::k, k // 2::k])
    far = np.linalg.norm(near - ray(w[k // 2::k, k // 2::k])[0], axis=-1)
    p = surface(u, w, np.repeat(np.repeat(far, k, 0), k, 1), 26).astype(np.float32)
    grow = lambda a: np.repeat(np.repeat(a, 2, 0), 2, 1)
    big = np.empty((WIDE, WIDE, 3), dtype=np.float32)
    at = np.clip((np.arange(WIDE) + 0.5) / 2 - 0.5, 0, n - 1.001)
    i = at.astype(int)
    fr = (at - i).astype(np.float32)
    row = p[i] * (1 - fr)[:, None, None] + p[i + 1] * fr[:, None, None]
    big[:] = row[:, i] * (1 - fr)[None, :, None] + row[:, i + 1] * fr[None, :, None]
    e = 2.0
    grad = np.stack([skull(p + vec(e, 0, 0)) - skull(p - vec(e, 0, 0)), skull(p + vec(0, e, 0)) - skull(p - vec(0, e, 0)),
                     skull(p + vec(0, 0, e)) - skull(p - vec(0, 0, e))], axis=-1)
    norm = grad / np.maximum(np.linalg.norm(grad, axis=-1, keepdims=True), 1e-6)
    ao = 0
    for h, share in ((4, 0.4), (10, 0.35), (22, 0.25)):
        ao = ao + share * np.clip(skull(p + norm * h) / h, 0, 1)
    ao, up, out_wards = grow(ao), grow(norm[..., 2]), grow(np.abs(norm[..., 0]))
    p = big
    q = p.copy()
    q[..., 0] = np.abs(q[..., 0])
    x, f, z = q[..., 0], q[..., 1], q[..., 2]
    face = smooth(10, 40, f)
    c = skin_tone(world(p), ao)
    c = mix(c, WARM, 0.35 * smooth(0.1, 0.8, up) * face)
    c = mix(c, DEEP, 0.30 * smooth(-0.15, -0.8, up))
    spot = lambda cx, cz, wide, high: np.exp(-((x - cx) / wide) ** 2 - ((z - cz) / high) ** 2) * face
    # Gold on the brow, olive round the mouth, shade under the cheekbones.
    c = mix(c, rgb("cc8c50"), 0.42 * spot(0, 46, 32, 17))
    c = mix(c, rgb("90613a"), 0.28 * spot(0, -72, 40, 22))
    c = mix(c, DEEP, 0.48 * smooth(0.62, 0.98, out_wards) * smooth(-30, 20, f))
    c = mix(c, rgb("7c3f27"), 0.30 * np.exp(-((z + 44 - 0.45 * (x - 48)) / 8) ** 2 - ((x - 53) / 15) ** 2) * face)
    c = mix(c, rgb("7c3f27"), 0.34 * spot(13, -15, 4.5, 15))
    c = mix(c, rgb("773c27"), 0.26 * spot(0, -76, 18, 3.4))
    c = mix(c, rgb("d8995f"), 0.24 * spot(0, -91, 17, 9))
    c = mix(c, rgb("d8995f"), 0.36 * spot(0, 4, 4.0, 21))
    # Rosy cheeks and nose, as all three of them have.
    rose = rgb("bb4a30")
    c = mix(c, rose, 0.58 * np.exp(-((x - 43) / 16) ** 2 - ((z + 25) / 11) ** 2) * face)
    c = mix(c, rose, 0.42 * np.exp(-(x / 13) ** 2 - ((z + 26) / 9) ** 2) * smooth(76, 86, f))
    c = mix(c, rgb("d8925f"), 0.5 * np.exp(-(x / 4.6) ** 2 - ((z + 19) / 7) ** 2) * smooth(76, 88, f))
    c = mix(c, rgb("d8925f"), 0.36 * np.exp(-((x - 44) / 13) ** 2 - ((z + 11) / 4.5) ** 2) * face)
    # Sockets and lids.
    c = mix(c, rgb("80412a"), 0.44 * np.exp(-((x - 35) / 19) ** 2 - ((z - 13) / 5.0) ** 2) * face)
    c = mix(c, DEEP, 0.55 * stroke(q, [(17.5, 70, 6), (26, 71, 14.2), (36, 71, 16.0), (48, 65, 13), (56, 56, 5.5)], 0.9) * face)
    c = mix(c, DEEP, 0.24 * stroke(q, [(21, 72, -11), (33, 73, -14.5), (46, 67, -12)], 1.0, 1.2) * face)
    # Broad soft dabs, laid before anything is drawn on them.
    row, column = np.mgrid[0:WIDE, 0:WIDE]
    at = np.stack([column, 0 * row, row], axis=-1) / WIDE
    whole, laid = c, 0.44 * c
    for seed, share, size in ((1, 0.32, 1.0), (2, 0.24, 0.55)):
        middle, load = dabs(at, 0.050 * size, 0.030 * size, seed)
        mr, mc = (np.clip((middle[..., k] * WIDE).astype(int), 0, WIDE - 1) for k in (2, 0))
        laid = laid + share * whole[mr, mc] * (0.95 + 0.10 * load)[..., None]
    c = laid
    # The dark line along the lids.
    s = np.clip((x - EYE[0]) / HALF, -1, 1)
    out_ = np.maximum(np.abs(x - EYE[0]) - HALF, 0)
    top_d = np.hypot(z - lid_edge(s, True), out_)
    low_d = np.hypot(z - lid_edge(s, False), out_)
    c = mix(c, rgb("1c1110"), 0.95 * (1 - smooth(0.7, 1.5, top_d)) * face)
    c = mix(c, rgb("4a2118"), 0.60 * (1 - smooth(0.3, 1.2, low_d)) * face)
    # Brows: straight and thick, the way Tess's and Dot's are.
    along = np.clip((x - 12.5) / 43, 0, 1)
    arch = 25.8 + 5.4 * np.sin(np.minimum(along / 0.70, 1) * math.pi / 2) ** 1.1 - 5.5 * np.maximum(along - 0.68, 0) ** 1.5 / 0.181
    thick = 4.8 * (1 - 0.60 * along ** 2.2) * (0.62 + 0.38 * smooth(0.0, 0.18, along))
    hairs = 0.5 + 0.5 * np.sin((x * 0.9 + (z - arch) * (0.7 + 1.6 * along)) * 2.2 + 3 * noise(q, 0.25))
    rag = noise(q * vec(1, 1, 0.4), 0.9) * 1.6
    brow = smooth(1.0, -0.6, np.abs(z - arch) - thick + rag * 0.8) * smooth(10, 13.5, x) * smooth(57, 52, x) * smooth(5, 15, f)
    c = mix(c, rgb("2f1c14"), brow * (0.90 + 0.10 * hairs))
    c = mix(c, rgb("6a4632"), brow * 0.16 * smooth(0.80, 1.0, hairs))
    # Lips.
    line = mouth_z(x)
    half = MOUTH_HALF + 1.0
    end = np.sqrt(np.clip(1 - (x / half) ** 2, 0, 1))
    top_lip = 6.6 * end ** 0.9 * (1 - 0.24 * np.exp(-(x / 5) ** 2))
    low_lip = 9.0 * end ** 1.1
    lip = np.where(z > line, smooth(top_lip + 0.8, top_lip - 0.8, z - line), smooth(low_lip + 1.0, low_lip - 1.2, line - z))
    lip = lip * (x < half) * face
    c = mix(c, rgb("95432f"), 0.84 * lip)
    c = mix(c, rgb("c6765c"), 0.55 * lip * np.exp(-((z - line + 5.3) / 2.2) ** 2) * smooth(22, 4, x))
    c = mix(c, rgb("3a1510"), 0.85 * np.exp(-((z - line) / 0.9) ** 2) * smooth(half + 3.5, half - 2, x) * face)
    # Fewer lines than Nell: the start of a smile's, a crow's foot and one furrow of concentration.
    line_dark = rgb("6f3520")
    seen = q * vec(1, 0.04, 1)
    lines = [([(25, 74, -30), (33, 66, -42), (37, 57, -57)], 1.4, 0.24), ([(27, 74, -32), (35, 66, -43), (38, 57, -55)], 3.6, 0.12),
             ([(57, 53, 1.0), (62, 48, 2.8), (66, 41, 6)], 0.8, 0.30), ([(57, 53, -3), (62, 47, -4), (66, 40, -4.5)], 0.8, 0.26),
             ([(21, 73, -12), (33, 73, -17), (45, 66, -14.5)], 1.2, 0.20),
             ([(0, 74, 48), (16, 71, 50), (32, 62, 47.5)], 0.9, 0.20),
             ([(5.0, 76, 21), (4.6, 76, 25), (5.4, 75, 30)], 0.8, 0.22),
             ([(0, 78, -76), (6, 77, -75.6), (11, 76, -74.5)], 1.5, 0.12)]
    for path, width, strength in lines:
        path = [(a, b * 0.04, h) for a, b, h in path]
        c = mix(c, line_dark, strength * stroke(seen, path, width, 1.0) * face)
        c = mix(c, rgb("d08a5c"), 0.40 * strength * stroke(seen + vec(0.8, 0, 2.2), path, width, 1.0) * face)
    c = mix(c, rgb("3a1610"), 0.85 * smooth(1.25, 0.6, np.linalg.norm((q - vec(7.6, 82, -34.5)) / vec(4.0, 8, 2.8), axis=-1)))
    # A beauty spot on her left cheek, so nobody mistakes her for her sister.
    c = mix(c, rgb("3d1d14"), 0.85 * smooth(1.9, 1.1, np.hypot(p[..., 0] - 37, z + 36.5)) * face)
    # Her scalp under the hair, and the short hairs at its edge.
    edge = scalp(q) + 5.0 * (noise(q * vec(1, 0.25, 0.5), 0.55) - 0.5) + 2.0 * (noise(q * vec(1, 0.2, 0.3), 1.6, 3) - 0.5)
    c = mix(c, rgb("33201a"), 0.96 * smooth(3.0, -3.0, edge))
    swatch = int(WIDE * 0.025)
    for k, code in enumerate(base.SWATCHES):
        c[:swatch, k * WIDE // 8:(k + 1) * WIDE // 8] = rgb(code)
    c[:swatch, 5 * WIDE // 8:6 * WIDE // 8] = base.teeth(swatch, WIDE // 8)
    return c


def pose(P, flat, skin, low, kind, want):
    """Her mouth moves less than Nell's, up or down: her jaw is narrower, and she is drier."""
    smile = want.get("smile", 0)
    want = dict(want, smile=smile * (0.72 if smile < 0 else 0.80))
    return base_pose(P, flat, skin, low, kind, want)


base_pose = base.pose
base.paint, base.pose = paint, pose
build = base.build
