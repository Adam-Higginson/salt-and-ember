"""Otter Nell's head. The lids, lips, teeth and seven face shapes are human
Nell's own machinery (../nell/head.py), laid over an otter's skull, so every
expression the game knows works on her unchanged.

Import this before anything else of Nell's: it takes the name `head`, so her
body and clothes are built round this neck."""
import importlib.util
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(1, os.path.join(HERE, "..", "nell"))
from shapes import chain, ellipsoid, fbm, join, limb, mix, noise, picture, rgb, smooth, vec

_spec = importlib.util.spec_from_file_location("human_head", os.path.join(HERE, "..", "nell", "head.py"))
human = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(human)
BIGGER, FROM = 1.22, np.array([0.0, -10.0, -115.0])  # her head beside human Nell's, grown from the nape
human_world, human_local = human.world, human.local


def world(p):
    return human_world(FROM + (np.asarray(p, dtype=np.float64) - FROM) * BIGGER)


def local(p):
    return FROM + (human_local(p) - FROM) / BIGGER


human.world, human.local, human.LASHES = world, local, 0.35
surface, flat_at, ray, aim = human.surface, human.flat_at, human.ray, human.aim

EYE = (36.0, 51.5, 0.0)
BALL, LID = 19.0, 20.4
HALF = 15.2
MOUTH_Z, MOUTH_HALF = -48.0, 42.0
NOSE = np.array([0, 97.0, -19.0])
WIDE = human.WIDE


def mouth_z(x):
    """An otter's mouth: down from the middle round each whisker pad, and up at the corner."""
    a = np.abs(x) / MOUTH_HALF
    return MOUTH_Z - 4.2 * np.maximum(np.sin(np.clip(a / 0.92, 0, 1) * math.pi), 0) ** 1.3 + 8.0 * np.minimum(a, 1.25) ** 2.8


def neck(p):
    return limb(p, (0, -10, -45), (0, -22, -150), 66, 62)


def skull(p):
    q = p.copy()
    q[..., 0] = np.abs(q[..., 0])
    x = q[..., 0]
    # Broad and low: a rounded crown, wide cheeks, and hardly any step to the neck.
    d = ellipsoid(q, (0, -18, 18), (81, 88, 62))
    d = join(d, ellipsoid(q, (33, 14, -32), (52, 52, 45)), 30)
    d = join(d, ellipsoid(q, (0, 26, -52), (54, 50, 37)), 22)
    d = join(d, neck(q), 28)
    d = join(d, ellipsoid(q, (0, 54, -24), (40, 36, 25)), 24)
    d = join(d, ellipsoid(q, (21, 68, -36), (27, 21, 16.5)), 11)
    d = join(d, ellipsoid(q, (0, 58, -65), (36, 25, 17)), 13)
    d = join(d, limb(q, (0, 60, 6), (0, 82, -12), 15, 14), 20)
    # Brows that have done a lot of listening, and cheeks full of laughing.
    d = join(d, limb(q, (18, 58, 21), (54, 41, 20), 9, 8), 17)
    d = join(d, ellipsoid(q, (51, 43, -21), (22, 19, 13)), 16)
    # The leather: a broad pad with a rolled wing each side.
    n = join(ellipsoid(q, (0, 87, -16), (16.3, 12, 10)), ellipsoid(q, (12.6, 83.5, -18.5), (10.0, 10.5, 8.2)), 6)
    n = -join(-n, ellipsoid(q, (11.7, 95.0, -21), (4.2, 6, 2.7)), 2.5)
    n = n + 0.9 * np.exp(-(x / 1.1) ** 2) * smooth(-14, -22, q[..., 2])
    d = join(d, n, 2.2)
    # The split under it.
    d = d + 2.0 * np.exp(-(x / 1.7) ** 2) * np.exp(-((q[..., 2] + 38) / 9) ** 2) * smooth(60, 78, q[..., 1])
    line = mouth_z(x)
    d = d + 2.0 * np.exp(-((q[..., 2] - line) / 2.4) ** 2) * smooth(MOUTH_HALF + 6, MOUTH_HALF - 4, x) * smooth(34, 50, q[..., 1])
    lids = np.linalg.norm(q - vec(*EYE), axis=-1) - LID
    return join(d, lids, 7.0)


def lid_edge(s, upper, shut=0.0, wide=0.0, low=0.0):
    """Soft and a little heavy: the top lid's high point sits toward her nose, and
    the outer corner lifts."""
    s = np.asarray(s, dtype=np.float64)
    lean = 0.6 * s
    top = 9.3 * (1 - np.abs(s + 0.12 * (1 - s * s)) ** 2.3) * (1 + 0.42 * wide)
    bottom = -5.4 * (1 - np.abs(s) ** 2.0) * (1 - low)
    meet = -3.0 * (1 - np.abs(s) ** 2.0)
    return lean + (top + (meet - top) * shut if upper else bottom + (meet - bottom) * shut)


# At rest she is already glad to see you.
REST = dict(low=0.38, cheek=0.55, brow=0.8, inner=1.0, outer=-0.8, smile=0.20)
# The looks, as human Nell's build() asks for them.
FIELDS = {
    "Fcl_EYE_Close": dict(REST, shut=1.0),
    "Fcl_ALL_Joy": dict(shut=0.92, happy=1.0, smile=1.0, jaw=0.42, brow=2.5, cheek=1.0, sly=0.4),
    "Fcl_ALL_Fun": dict(shut=0.16, low=0.55, smile=0.90, brow=1.2, cheek=0.9, sly=1.0),
    "Fcl_ALL_Sorrow": dict(shut=0.30, smile=-0.85, inner=7.0, outer=-3.5, pout=0.4),
    "Fcl_ALL_Angry": dict(shut=0.2, low=0.35, smile=-0.75, inner=-6.5, outer=2.0, knit=1.0, press=1.0),
    "Fcl_ALL_Surprised": dict(shut=-0.05, wide=1.0, brow=7.5, jaw=0.5, round=0.7, smile=-0.45),
    "Fcl_MTH_A": dict(REST, jaw=1.0),
}
for _name in ("EYE", "BALL", "LID", "HALF", "MOUTH_Z", "MOUTH_HALF", "mouth_z", "neck", "skull", "lid_edge", "REST"):
    setattr(human, _name, globals()[_name])


# ---------------------------------------------------------------- the coat
def flow(p, n):
    """Which way her fur lies: back from the nose, over the cheeks, down the neck. Millimetres."""
    v = p - NOSE
    v = v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-6)
    down = smooth(-58, -108, p[..., 2])[..., None]
    v = v * (1 - down) + np.array([0, -0.10, -1.0]) * down
    v = v - n * (v * n).sum(-1, keepdims=True)
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-6)


def eye_at(q):
    s = np.clip((q[..., 0] - EYE[0]) / HALF, -1, 1)
    past = np.maximum(np.abs(q[..., 0] - EYE[0]) - HALF, 0)
    up = np.hypot(np.maximum(q[..., 2] - lid_edge(s, True), 0), past)
    low = np.hypot(np.maximum(lid_edge(s, False) - q[..., 2], 0), past)
    return np.maximum(up, low), q[..., 2] > 0


def leather(q):
    """1 on the nose pad, 0 off it."""
    r = np.sqrt((q[..., 0] / 22.6) ** 2 + ((q[..., 2] + 17.0 - 1.4 * np.cos(q[..., 0] / 7)) / 10.4) ** 2)
    return smooth(1.05, 0.97, r) * smooth(70, 77, q[..., 1])


def brow_at(q):
    x, z = q[..., 0], q[..., 2]
    t = np.clip((x - 17) / 46, 0, 1)
    arch = 17.0 + 9.5 * np.sin(t ** 0.8 * math.pi * 0.92)
    return np.exp(-((z - arch) / (7.0 - 2.8 * t)) ** 2) * smooth(13, 22, x) * smooth(67, 55, x) * smooth(8, 25, q[..., 1])


# How long the fur of her throat and chest is.
CHEST = 0.84


def length(p):
    """How long the coat is, 0 to 1: velvet on the muzzle and lids, deep at the cheeks and throat."""
    q = p.copy()
    q[..., 0] = np.abs(q[..., 0])
    x, f, z = q[..., 0], q[..., 1], q[..., 2]
    long = 0.42 + 0.50 * smooth(34, 72, x) * smooth(6, -28, z) + 0.45 * smooth(-60, -95, z) + 0.22 * brow_at(q)
    long = long * (1 - 0.70 * np.exp(-(np.linalg.norm(q - [0, 88, -28], axis=-1) / 44) ** 2))
    eye, _ = eye_at(q)
    long = long * (0.10 + 0.90 * smooth(1.0, 17, np.where(f > 25, eye, 99)))
    lip = np.exp(-((z - mouth_z(x)) / 2.6) ** 2) * smooth(MOUTH_HALF + 5, MOUTH_HALF - 3, x) * smooth(30, 48, f)
    # As long as her chest's where they meet, so the last of it hangs down over the join.
    long = long + (CHEST - long) * smooth(-88, -108, z)
    return np.clip(long * (1 - 0.92 * lip) * (1 - leather(q)), 0, 1)


def strokes(p, seed=0):
    """Fur laid on with a brush: tapering strokes that follow the coat, -1 to 1."""
    v = p - NOSE
    s = np.linalg.norm(v, axis=-1)
    a = np.arctan2(v[..., 0], v[..., 1])
    # Round the nose is one way across the coat, up and down is the other.
    b = np.arctan2(v[..., 2], np.hypot(v[..., 0], v[..., 1]))
    down = smooth(-58, -108, p[..., 2])
    out = 0
    for fine, share in ((26, 0.40), (55, 0.36), (110, 0.24)):
        round_ = noise(np.stack([a * fine, b * fine, s * 0.030 * (fine / 40) ** 0.5], -1), 1.0, seed + fine)
        fall = noise(np.stack([p[..., 0] * fine / 62, p[..., 1] * fine / 62, p[..., 2] * 0.030 * (fine / 40) ** 0.5], -1), 1.0, seed + fine + 1)
        out = out + share * (round_ * (1 - down) + fall * down)
    return (out - 0.5) * 2


def coat(p, ao=None):
    """The painted colour of her, anywhere on head or neck."""
    q = p.copy()
    q[..., 0] = np.abs(q[..., 0])
    x, f, z = q[..., 0], q[..., 1], q[..., 2]
    face = smooth(5, 40, f)
    c = np.broadcast_to(rgb("765040"), p.shape).copy()
    c = mix(c, rgb("8f5c42"), 0.65 * smooth(0.40, 0.72, fbm(p, 0.030)))
    c = mix(c, rgb("5a3628"), 0.60 * smooth(0, -70, f) + 0.25 * smooth(0.5, 0.8, fbm(p, 0.045, 5)))
    spot = lambda cx, cz, w, h: np.exp(-((x - cx) / w) ** 2 - ((z - cz) / h) ** 2) * face
    c = mix(c, rgb("a3684a"), 0.45 * spot(0, 30, 26, 24))
    c = mix(c, rgb("6a4030"), 0.40 * spot(0, 6, 12, 14))
    # Warm lids and under-eyes, where the fur is thinnest.
    c = mix(c, rgb("a5694a"), 0.62 * spot(40, 10, 20, 9) + 0.42 * spot(43, -13, 19, 7))
    # Cream underneath, frosting over the muzzle, and silver where the years show first.
    # Under her chin the cream narrows to a fawn throat, with chestnut coming round the sides.
    # That runs on down her chest, narrower and browner, with no line where the head leaves off.
    low, chest = smooth(-84, -150, z), smooth(-110, -250, z)
    under = smooth(-42, -66, z + 0.10 * x) * smooth(74 - 22 * low, 40 - 34 * low, x) * smooth(-25, 5, f)
    c = mix(c, mix(np.broadcast_to(rgb("d8bda0"), p.shape), rgb("b08d70"), low), (0.90 * (1 - 0.45 * chest)) * under)
    c = mix(c, rgb("ead9c4"), 0.75 * np.exp(-(x / 30) ** 2 - ((z + 74) / 12) ** 2) * face)
    c = mix(c, rgb("b59883"), 0.62 * np.exp(-((x - 66) / 20) ** 2 - ((z + 34) / 24) ** 2) * smooth(-10, 30, f))
    pad = smooth(1.28, 0.70, np.sqrt(((x - 20) / 31) ** 2 + ((z + 37) / 17) ** 2)) * smooth(44, 60, f)
    c = mix(c, rgb("e9ddcf"), 0.90 * pad)
    c = mix(c, rgb("9a7462"), 0.55 * np.exp(-(x / 15) ** 2 - ((z + 34) / 6) ** 2) * face)
    stroke = strokes(p)
    frost = smooth(-0.6, 0.6, stroke)
    c = mix(c, rgb("c2bcb8"), (0.62 + 0.30 * frost) * brow_at(q))
    temple = np.exp(-((x - 70) / 17) ** 2 - ((z - 6) / 26) ** 2) * smooth(-22, 8, f)
    c = mix(c, rgb("c9c0b8"), (0.34 + 0.46 * frost) * temple)
    # Painted fur: soft long strokes, light over dark, never lines ruled across her.
    lift = (0.35 + 0.65 * smooth(0.02, 0.4, length(p)))[..., None]
    c = c * (1 + 0.17 * stroke[..., None] * lift)
    # Laughter lines, and the soft fold under each eye.
    seen = (q * vec(1, 0.04, 1)).astype(np.float32)
    for path, width, strength in LINES:
        path = [(a, 2.4, h) for a, _, h in path]
        c = mix(c, rgb("4c2a1d"), strength * human.stroke(seen, path, width, 1.3) * face)
    # Lash line and rims.
    eye, above = eye_at(q)
    eye = np.where(f > 25, eye, 99)
    c = mix(c, rgb("3f271d"), 0.42 * smooth(1.4, 0.3, eye) * above + 0.36 * smooth(1.3, 0.2, eye) * ~above)
    # Lips, and freckles where the whiskers grow.
    lip = np.exp(-((z - mouth_z(x)) / 1.5) ** 2) * smooth(MOUTH_HALF + 2, MOUTH_HALF - 9, x) * smooth(30, 48, f)
    c = mix(c, rgb("4a2720"), 0.88 * lip)
    c = mix(c, rgb("a06a54"), 0.55 * np.exp(-(x / 10) ** 2 - ((z - MOUTH_Z + 3.4) / 2.4) ** 2) * face)
    c = mix(c, rgb("6a463a"), 0.75 * np.exp(-(x / 1.5) ** 2 - ((z + 38) / 8) ** 2) * smooth(66, 74, f))
    for ax, az in PORES:
        c = mix(c, rgb("6d5044"), 0.55 * smooth(1.7, 0.5, np.hypot(x - ax, (z - az) * 1.2)) * (f > 45))
    # The nose: worn dark leather, pebbled, paler where the light sits on it.
    pebble = 0.6 * noise(p, 0.75) + 0.4 * noise(p, 1.5, 3)
    pad_ = mix(np.broadcast_to(rgb("33272c"), p.shape), rgb("55454b"), 0.8 * smooth(-22, -9, z)) * (0.93 + 0.14 * pebble)[..., None]
    pad_ = mix(pad_, rgb("170d0c"), smooth(1.25, 0.7, np.linalg.norm((q - vec(11.7, 93, -21.2)) / vec(4.4, 9, 2.8), axis=-1)))
    c = mix(c, pad_, leather(q))
    c = mix(c, (c @ np.array([0.30, 0.59, 0.11]))[..., None] * np.array([1.03, 1.0, 0.97]), np.full(c.shape[:-1], 0.42) * (1 - leather(q)))
    if ao is not None:
        c = c * (0.66 + 0.34 * np.clip(ao, 0, 1))[..., None]
    return np.clip(c, 0, 1)


LINES = [([(54, 0, 1), (62, 0, 5), (70, 0, 11)], 1.2, .34), ([(55, 0, -2), (64, 0, -1), (73, 0, 2)], 1.1, .34), ([(54, 0, -5), (62, 0, -9), (70, 0, -12)], 1.0, .28),
         ([(25, 0, -9), (39, 0, -14.5), (54, 0, -9)], 1.7, .50), ([(27, 0, -13), (40, 0, -19), (54, 0, -14)], 1.3, .20),
         ([(27, 0, 10.5), (40, 0, 14.5), (54, 0, 8)], 1.4, .42), ([(46, 0, -36), (53, 0, -42), (55, 0, -52)], 2.0, .26)]
PORES = ((25, -30), (33, -31), (41, -33), (28, -36), (36, -38), (43, -40), (23, -41), (31, -43), (39, -45))


def skin_tone(p, ao):
    """Her body's skin, in world metres, for the parts of her clothes never quite hide."""
    return coat(local(p).astype(np.float32), ao)


human.skin_tone = skin_tone


def relief(p, stroke, long):
    """What stands up or sinks in, in millimetres: the lie of the fur, laughter lines, the nose's grain."""
    q = p.copy()
    q[..., 0] = np.abs(q[..., 0])
    h = 0.30 * stroke * np.clip(long * 2.2, 0.12, 1)
    seen = (q * vec(1, 0.04, 1)).astype(np.float32)
    for path, width, strength in LINES:
        h = h - 1.5 * strength * human.stroke(seen, [(a, 2.4, b) for a, _, b in path], width, 1.6) * smooth(5, 40, q[..., 1])
    pad = leather(q)
    return h * (1 - pad) + pad * (0.09 * noise(p, 0.75) + 0.05 * noise(p, 1.5, 3))


def maps(name, p, n, shade, long_of, stroke_of, relief_of, flow_of=None, bare=0, whole=False, bare_of=None):
    """Writes the two pictures the fur is grown from, beside the colour. NAME_coat: which way it
    is combed (red, green), how long it is, and how high each brushed lock stands. NAME_form:
    the surface's own small shapes, how much is shaded, and how smooth it is."""
    flow_of = flow_of or flow
    tu, tv = np.gradient(p, axis=1), np.gradient(p, axis=0)
    lu, lv = (np.maximum(np.linalg.norm(t, axis=-1), 1e-7 if whole else 1e-4) for t in (tu, tv))
    rows = [slice(None)] if whole else [slice(r, r + 256) for r in range(0, p.shape[0], 256)]
    stroke = np.concatenate([stroke_of(p[r]) for r in rows])
    long = np.concatenate([long_of(p[r]) for r in rows])
    comb = np.concatenate([flow_of(p[r], n[r]) for r in rows])
    high = np.concatenate([relief_of(p[r], stroke[r], long[r]) for r in rows])
    # The strip the lips, teeth and lashes take their colours from grows nothing.
    long[:bare], stroke[:bare], high[:bare] = 0, 0, 0
    a, b = (comb * tu).sum(-1) / lu, (comb * tv).sum(-1) / lv
    write(name + "_coat", np.stack([a * 0.5 + 0.5, b * 0.5 + 0.5, long, np.clip(stroke * 0.62 + 0.5, 0, 1)], -1))
    su, sv = np.clip(np.gradient(high, axis=1) / lu, -1.2, 1.2), np.clip(np.gradient(high, axis=0) / lv, -1.2, 1.2)
    up = 1 / np.sqrt(1 + su * su + sv * sv)
    q = p.copy()
    q[..., 0] = np.abs(q[..., 0])
    write(name + "_form", np.stack([-su * up * 0.5 + 0.5, -sv * up * 0.5 + 0.5, np.clip(np.where(np.arange(len(p))[:, None] < bare, 1, shade), 0, 1), np.where(np.arange(len(p))[:, None] < bare, 0, leather(q) if bare_of is None else bare_of)], -1))


def write(name, c):
    """A PNG of numbers, first row at the bottom as Blender lays pictures out."""
    import struct
    import zlib
    c = (np.clip(c, 0, 1) * 255 + 0.5).astype(np.uint8)[::-1]
    h, w, k = c.shape
    raw = np.concatenate([np.zeros((h, 1), np.uint8), c.reshape(h, -1)], axis=1).tobytes()
    chunk = lambda tag, d: struct.pack(">I", len(d)) + tag + d + struct.pack(">I", zlib.crc32(tag + d))
    with open(os.path.join(os.environ["OTTER_OUT"], name + ".png"), "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, {3: 2, 4: 6}[k], 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(raw, 6)) + chunk(b"IEND", b""))


def paint():
    n = WIDE // 2
    u, w = flat_at(n)
    k = 4
    near = surface(u[k // 2::k, k // 2::k], w[k // 2::k, k // 2::k])
    far = np.linalg.norm(near - ray(w[k // 2::k, k // 2::k])[0], axis=-1)
    p = surface(u, w, np.repeat(np.repeat(far, k, 0), k, 1), 18).astype(np.float32)
    e = 2.0
    grad = np.stack([skull(p + vec(*(e * d))) - skull(p - vec(*(e * d))) for d in np.eye(3)], axis=-1)
    norm = grad / np.maximum(np.linalg.norm(grad, axis=-1, keepdims=True), 1e-6)
    ao = sum(s * np.clip(skull(p + norm * h) / h, 0, 1) for h, s in ((4, 0.4), (10, 0.35), (22, 0.25)))
    # Painted at the picture's full size, from points spread smoothly between those found.
    at = np.clip((np.arange(WIDE) + 0.5) / 2 - 0.5, 0, n - 1.001)
    i = at.astype(int)
    fr = (at - i).astype(np.float32)

    def grow(a):
        a = a.reshape(n, n, -1)
        row = a[i] * (1 - fr)[:, None, None] + a[i + 1] * fr[:, None, None]
        return row[:, i] * (1 - fr)[None, :, None] + row[:, i + 1] * fr[None, :, None]
    big, shade = grow(p), grow(ao)[..., 0]
    c = np.concatenate([coat(big[r:r + 256], shade[r:r + 256]) for r in range(0, WIDE, 256)])
    maps("otter_head", big, grow(norm), shade, length, strokes, relief, bare=int(WIDE * 0.029))
    swatch = int(WIDE * 0.025)
    for j, code in enumerate(("3a201a", "1c1110", "4e2822", "4a201c", "35130f", "e0cfb0", "8f4640", "7b4d38")):
        c[:swatch, j * WIDE // 8:(j + 1) * WIDE // 8] = rgb(code)
    c[:swatch, 5 * WIDE // 8:6 * WIDE // 8] = mix(human.teeth(swatch, WIDE // 8), rgb("ecdfc6"), 0.45)
    return c


human.paint = paint


def build():
    face, eyes = human.build()
    face.data.materials[0].name = "Fur head"
    # The turn of the lip is lip all over: left to stretch from the skin's place in the
    # picture to the lip's, it would show a line of her cream chin.
    layer = face.data.uv_layers[0].data
    lip = human.SWATCH["lip"]
    for f in face.data.polygons:
        at = [layer[i].uv for i in f.loop_indices]
        if min(a[1] for a in at) < 0.026 < 0.029 < max(a[1] for a in at) and any(abs(a[0] - lip[0]) < 0.01 and a[1] < 0.026 for a in at):
            for i in f.loop_indices:
                if layer[i].uv[1] > 0.026:
                    layer[i].uv = lip
    for eye in eyes.values():
        eye.data.materials[0].name = "Eye brown"
    return face, eyes


_pose = human.pose


def pose(P, flat, skin, low, kind, want):
    """Human Nell's face muscles, with the teeth and tongue moved up and out to an otter's mouth."""
    P = P.copy()
    inner = np.array([k in ("tooth", "tongue") for k in kind])
    P[inner] = P[inner] * [0.86, 1, 1] + np.array([0, 2.0, 10.0])
    # Her tongue lies broad and low behind the lip, or she seems to pant.
    tongue = np.array([k == "tongue" for k in kind])
    if tongue.any():
        middle = P[tongue].mean(0)
        P[tongue] = middle + (P[tongue] - middle) * [1.45, 1.0, 0.55] + np.array([0, -6.0, -6.5])
    P[np.array([k == "tooth" for k in kind]) & low, 2] -= 2.0
    P[np.array([k == "tooth" for k in kind]) & low, 2] -= 9.0
    held = np.array([k in ("tooth", "tongue", "mouth", "deep") for k in kind])
    room = np.array([{"tooth": 4.0, "tongue": 7.0, "deep": 5.0}.get(k, 1.4) for k in np.array(kind, dtype=object)[held]])
    for _ in range(14 if held.any() else 0):
        # Whatever would stand out through her chin or lip is drawn back into her mouth.
        q = P[held].astype(np.float32)
        out = np.maximum(skull(q) + room, 0)
        way = np.stack([skull(q + vec(*d)) - skull(q - vec(*d)) for d in np.eye(3)], -1)
        way = way / np.maximum(np.linalg.norm(way, axis=-1, keepdims=True), 1e-6) * [1, 1, 0.3]
        P[held] -= out[:, None] * way * 0.8
    # A crooked brow and mouth look like a scheme on a muzzle: her amusement is fonder than that.
    want = dict(want, sly=want.get("sly", 0) * 0.15)
    if want.get("smile", 0) < 0:
        want = dict(want, smile=want["smile"] * 0.85)
    want = dict(want, inner=want.get("inner", 0) * (1.45 if want.get("inner", 0) > 2 else 1))
    if want["inner"] > 5:
        # Heavy lids look bored: hurt eyes stay open, brimming a little from below.
        want.update(shut=0.08, low=0.22)
    # Eyes shut with laughing are arches.
    want["happy"] = want.get("happy", 0) * 2.2
    if want.get("jaw", 0) > 0.9:
        want["jaw"] = want["jaw"] * 1.25
    made = _pose(P, flat, skin, low, kind, want)
    if want["inner"] > 5:
        # Sorrow: her brows tent, the outer lids and cheeks sink, and her lower lip comes up.
        ax, z, on = np.abs(P[:, 0]), P[:, 2], smooth(-5, 45, P[:, 1])
        near = lambda cx, cz, r, rz: np.exp(-((ax - cx) / r) ** 2 - ((z - cz) / rz) ** 2) * on
        made[:, 2] += 9.5 * near(22, 25, 13, 11) - 6.0 * near(56, 22, 13, 13) + 2.2 * near(25, 7, 8, 7) - 2.6 * near(52, 4, 11, 9) - 2.5 * near(44, -24, 17, 12)
        made[:, 1] += 1.8 * near(20, 25, 9, 9)
        made[:, 2] += 3.0 * near(0, MOUTH_Z - 7, 17, 8)
        # A lid that sinks still goes round the eye, never through it.
        for side in (1, -1):
            v = made - np.array([side * EYE[0], EYE[1], EYE[2]])
            r = np.linalg.norm(v, axis=1)
            into = skin & (r < LID - 0.2) & (v[:, 1] > 0)
            made[into] += v[into] * ((LID / np.maximum(r[into], 1e-6)) - 1)[:, None]
        made[:, 2] -= 3.0 * near(MOUTH_HALF, MOUTH_Z + 4, 14, 12)
    ax, z, on = np.abs(P[:, 0]), P[:, 2], smooth(-5, 45, P[:, 1])
    near = lambda cx, cz, r, rz: np.exp(-((ax - cx) / r) ** 2 - ((z - cz) / rz) ** 2) * on
    if want["inner"] < -3:
        # Crossness is the other way about: brows down hard to the middle, and a shut, straight mouth.
        made[:, 2] += -5.0 * near(20, 24, 14, 10) + 3.0 * near(54, 25, 13, 11) - 2.5 * near(MOUTH_HALF, MOUTH_Z + 4, 14, 12)
        made[:, 1] += 2.5 * near(18, 20, 11, 9)
    if want.get("wide", 0) > 0.5:
        # An "oh" is narrower than a laugh.
        made[:, 0] -= np.sign(P[:, 0]) * 6.5 * near(MOUTH_HALF, MOUTH_Z + 2, 20, 16)
    # What the scarf lies on stays put, so raised brows push up to it and no further.
    import scarf
    held = smooth(-5, 1, scarf.inside(P))[:, None]
    return made + (P - made) * held


human.pose = pose
