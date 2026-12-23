"""What Jo wears behind the counter, a piece at a time on her own skeleton: a blue
striped shirt with its sleeves gartered up, a mustard neckerchief, a long canvas
shop apron with her order book in it, corduroy trousers, and clogs over wool socks."""
import math

import numpy as np

import cloth
from body import barrel, mirrored
from borrow import borrow
from cloth import bake, brushed, fine, join, light
from shapes import box, chain, ellipsoid, fbm, join as melt, limb, mix, noise, rgb, smooth, vec

nell = borrow("wardrobe")
front_of, buttons, leather, brass = nell.front_of, nell.buttons, nell.leather, nell.brass


def unspeckle(pixels, wide=3):
    """Only true misses, which come out near black, are painted over: left to itself
    this takes the darker stripes of a light shirt for specks."""
    before = pixels.copy()
    clean(pixels, wide)
    kept = before[..., :3].sum(axis=-1) > 0.45
    pixels[kept] = before[kept]


clean, cloth.unspeckle = cloth.unspeckle, unspeckle


def corner(dx, dz, r):
    """A flat panel with rounded corners, from how far past its sides a point is."""
    return np.hypot(np.maximum(dx + r, 0), np.maximum(dz + r, 0)) + np.minimum(np.maximum(dx + r, dz + r), 0) - r


def line(d, w=0.0011):
    return np.exp(-(d / w) ** 2)


# ---------------------------------------------------------------- shirt
#         z     half-width half-depth middle
SHIRT = [(0.96, 0.152, 0.126, -0.004), (1.05, 0.145, 0.124, -0.008), (1.12, 0.150, 0.134, -0.010), (1.19, 0.152, 0.136, -0.010),
         (1.255, 0.144, 0.114, -0.003), (1.305, 0.126, 0.090, 0.004), (1.340, 0.084, 0.070, 0.010), (1.368, 0.056, 0.056, 0.014), (1.43, 0.053, 0.053, 0.016)]
GARTER, CUFF = 0.292, 0.462
ARM_Z = 1.272


def shirt_plain(p):
    q = mirrored(p)
    d = barrel(p, SHIRT)
    s = chain(q, [(0.095, 0.0, 1.262), (0.185, 0.0, 1.276), (0.292, 0.003, 1.270), (0.385, 0.005, 1.266), (0.452, 0.002, 1.270)],
              [0.060, 0.061, 0.055, 0.061, 0.053], 0.03)
    s = s + 0.0100 * np.exp(-((q[..., 0] - GARTER) / 0.018) ** 2)
    roll = np.hypot(q[..., 1] - 0.001, q[..., 2] - 1.270) - 0.0515 - 0.0035 * np.cos((q[..., 0] - CUFF) / 0.0075)
    roll = np.maximum(roll, np.abs(q[..., 0] - CUFF) - 0.025)
    return melt(melt(d, s, 0.040), roll, 0.005)


def shirt_detail(p):
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    ax = np.abs(x)
    folds = fbm(p * vec(1, 1, 0.22), 19, 2) - 0.5
    lift = 0.0055 * folds * smooth(1.32, 1.24, z)
    arm = smooth(0.17, 0.22, ax) * smooth(0.440, 0.425, ax)
    # Gathers running out from the garter both ways.
    round_ = np.arctan2(y, z - ARM_Z)
    gather = np.sin(round_ * 11 + 2.2 * np.sin(round_ * 3) + np.sign(x)) * np.exp(-(np.abs(ax - GARTER) / 0.055))
    crush = fbm(p * vec(1.3, 0.5, 0.5), 38, 5) - 0.5
    lift = lift + arm * (1 - 0.8 * line(ax - GARTER, 0.016)) * (0.0060 * crush + 0.0032 * gather)
    top = 1.386 + 0.10 * (y - 0.016) - z
    placket = smooth(0.0165, 0.0150, ax) * (y < 0) * smooth(1.345, 1.335, z)
    lift = lift + placket * 0.0020
    return lift, top, folds + arm * (0.9 * crush + 0.35 * gather), placket


def shirt(p):
    plain = shirt_plain(p)
    lift, top, *_ = shirt_detail(p)
    d = np.maximum(plain - lift, -(plain + 0.005))
    d = -melt(-d, top, 0.004)
    return np.maximum(np.maximum(d, 1.00 - p[..., 2]), np.abs(p[..., 0]) - 0.487)


def shirt_ground(p, n):
    """The cream of the shirt, before its stripes."""
    _, _, folds, placket = shirt_detail(p)
    c = mix(np.broadcast_to(rgb("eadfc8"), p.shape), rgb("cbbb9f"), smooth(0.05, -0.28, folds))
    c = mix(c, rgb("f8f0df"), 0.6 * smooth(0.05, 0.25, folds))
    c = mix(c, rgb("a8926f"), 0.5 * line((placket - 0.5) / 0.25, 1.0))
    return mix(c, rgb("a8926f"), 0.6 * line(armhole(p), 0.0016) * (p[..., 2] > 1.18))


def shirt_paint(p, n):
    """Her stripes are laid over the brushwork, or it would smear them."""
    lift, top, folds, placket = shirt_detail(p)
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    ax = np.abs(x)
    c = brushed(p, n, shirt_ground)
    # Stripes run down her body, and along each sleeve from the shoulder.
    body = np.arctan2(x, -(y + 0.004)) * 0.150
    sleeve = np.arctan2(y, z - ARM_Z) * 0.056
    on_arm = ax > 0.160 + 0.10 * np.maximum(1.27 - z, 0)
    s = np.where(on_arm, sleeve, body)
    wide, gap = np.where(on_arm, 0.0058, 0.0060), np.where(on_arm, 0.056 * math.tau / 16, 0.150 * math.tau / 40)
    off = np.abs((s / gap - np.floor(s / gap)) - 0.5) * gap
    stripe = smooth(wide * 0.58, wide * 0.46, off + 0.0010 * (noise(p, 90) - 0.5))
    cuff = np.abs(ax - CUFF) < 0.0255
    # The cuff is turned back, and shows the plain wrong side.
    stripe = np.where(cuff, 0.0, stripe)
    blue = mix(np.broadcast_to(rgb("47697c"), p.shape), rgb("6d8f9c"), smooth(0.0, 0.3, folds))
    worn = 0.80 + 0.20 * fbm(p * vec(1, 1, 0.3), 45, 8)
    return mix(c, blue * (0.86 + 0.20 * smooth(-0.6, 0.8, n[..., 2]))[..., None], 0.95 * stripe * worn)


def armhole(p):
    return np.abs(p[..., 0]) - 0.160 - 0.10 * np.maximum(1.27 - p[..., 2], 0)


def garters(p):
    q = mirrored(p)
    ring = np.hypot(q[..., 1] - 0.003, q[..., 2] - 1.270) - 0.0530
    d = np.abs(ring) - 0.0022
    return -melt(-d, 0.0085 - np.abs(q[..., 0] - GARTER), 0.002)


def garter_paint(p, n):
    c = mix(np.broadcast_to(rgb("74312a"), p.shape), rgb("9a4a3c"), 0.7 * smooth(0.2, 0.9, n[..., 2]))
    return mix(c, rgb("4a1c18"), 0.6 * smooth(0.0, 0.8, np.sin((np.abs(p[..., 0]) - GARTER) * 1500)))


# ---------------------------------------------------------------- neckerchief
def leaf(p, a, b, narrow, wide, out, thick=0.0020, curl=0.0):
    """A flat end of cloth from a to b, its face turned out."""
    a, b, out = (np.array(v, dtype=np.float64) for v in (a, b, out))
    ab = b - a
    long = np.linalg.norm(ab)
    way = ab / long
    out = out - way * (out @ way)
    out /= np.linalg.norm(out)
    side = np.cross(way, out)
    w = p - a.astype(np.float32)
    t, s, u = (w @ v.astype(np.float32) for v in (way, side, out))
    k = np.clip(t / long, 0, 1)
    half = narrow + (wide - narrow) * k ** 0.7
    wave = curl * np.sin(s / wide * 2.6 + 0.8) * k
    q = np.stack([np.maximum(-t, t - long + 0.35 * (np.abs(s) - 0.3 * wide)), np.abs(s) - half, np.abs(u - wave) - thick], axis=-1)
    return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(axis=-1), 0) - 0.0008


KNOT = (0.010, -0.072, 1.343)


def neckerchief(p):
    x, y, z = p[..., 0], p[..., 1] - 0.012, p[..., 2]
    a = np.arctan2(x, -y)
    r = np.hypot(x, y * 1.02)
    rise = 1.371 - 0.022 * np.cos(a)
    folds = 0.0016 * np.sin((z - rise) * 420 + 3 * np.sin(a * 2) + a * 2)
    ring = np.hypot((r - 0.0610 - 0.006 * np.cos(a)) / 0.70, z - rise) * 0.80 - 0.0122 - folds
    knot = ellipsoid(p, KNOT, (0.0125, 0.0100, 0.0135))
    ends = np.minimum(leaf(p, KNOT, (0.046, -0.128, 1.286), 0.006, 0.019, (0.1, -1, 0.35), curl=0.004),
                      leaf(p, KNOT, (-0.022, -0.133, 1.276), 0.006, 0.018, (-0.1, -1, 0.35), curl=-0.004))
    return melt(melt(ring, knot, 0.006), ends, 0.004)


def neckerchief_paint(p, n):
    c = mix(np.broadcast_to(rgb("cb932c"), p.shape), rgb("9c661b"), smooth(0.42, 0.8, fbm(p, 42)))
    c = mix(c, rgb("ecc364"), 0.5 * smooth(0.2, 0.9, n[..., 2] - 0.3 * n[..., 1]))
    return c


def neckerchief_spots(p, n):
    """Cream spots, dyed over the brushwork so they stay round."""
    c = brushed(p, n, neckerchief_paint)
    cell = np.floor(p / 0.0130)
    middle = (cell + 0.5) * 0.0130
    keep = (cell.sum(axis=-1) % 2) == 0
    return mix(c, rgb("f6ead0"), 0.85 * smooth(0.0052, 0.0040, np.linalg.norm(p - middle, axis=-1)) * keep)


# ---------------------------------------------------------------- apron
SHEET = [(0.50, 0.232, 0.190, 0.000), (0.62, 0.224, 0.186, 0.000), (0.80, 0.212, 0.178, -0.001), (0.92, 0.192, 0.166, -0.004), (1.02, 0.160, 0.144, -0.008),
         (1.06, 0.157, 0.140, -0.010), (1.12, 0.161, 0.147, -0.012), (1.19, 0.163, 0.149, -0.012), (1.255, 0.155, 0.128, -0.004), (1.305, 0.134, 0.100, 0.003),
         (1.345, 0.092, 0.079, 0.009), (1.375, 0.064, 0.065, 0.013)]
APRON_HEM, TIE = 0.560, 1.036
POUCH = (0.0, 0.862, 0.128, 0.072)


def sheet(p):
    """How far off the apron's cloth a point is. Over her shoulders the straps lie on her shirt."""
    return mix_field(barrel(p, SHEET), shirt_plain(p) - 0.0060, smooth(1.235, 1.285, p[..., 2]))


def mix_field(a, b, t):
    return a + (b - a) * t


def apron_parts(p):
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    ax = np.abs(x)
    angle = np.abs(np.arctan2(x, -y))
    skirt = np.maximum(np.maximum((angle - 2.20 - 0.25 * smooth(0.95, 0.60, z)) * 0.18, z - 1.045), APRON_HEM - z)
    bib = np.maximum(np.maximum(ax - np.interp(z, [1.03, 1.225], [0.118, 0.086]), z - 1.226), np.maximum(1.02 - z, y + 0.02))
    tie = np.abs(z - TIE) - 0.0165
    lean = np.interp(z, [1.20, 1.30, 1.35], [0.076, 0.087, 0.080])
    strap = np.maximum(np.abs(ax - lean) - 0.0125, 1.185 - z)
    # They cross between her shoulder blades.
    cross = np.interp(z, [1.04, 1.195, 1.34], [-0.092, 0.0, 0.084])
    back = np.maximum(np.minimum(np.abs(x - cross), np.abs(x + cross)) * 0.86 - 0.0125, 1.035 - z)
    return skirt, bib, tie, np.where(y > 0, back, strap)


def pouch_edges(p):
    x, z = p[..., 0], p[..., 2]
    whole = corner(np.abs(x - POUCH[0]) - POUCH[2], np.abs(z - POUCH[1]) - POUCH[3], 0.018)
    return np.where(p[..., 1] < 0, whole, 9.0)


def apron_lift(p):
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    skirt, bib, tie, strap = apron_parts(p)
    angle = np.arctan2(x, -y)
    out = smooth(0.35, 0.95, np.abs(angle))
    pleat = (0.0065 * np.sin(angle * 11 + 0.7 * np.sin(z * 9)) * (0.25 + 0.75 * out) + 0.003 * np.sin(angle * 5 + z * 4)) * smooth(1.00, 0.72, z)
    crumple = 0.0040 * (fbm(p * vec(1, 1, 0.5), 17, 4) - 0.5) * smooth(1.10, 1.0, np.abs(z - 1.13) + 1)
    lift = pleat + crumple + 0.0035 * smooth(0.0, -0.004, tie) + 0.0030 * smooth(0.0, -0.003, strap)
    pouch = smooth(0.0010, -0.0010, pouch_edges(p))
    # The pouch hangs open a little at the top, with a seam down the middle.
    sag = smooth(POUCH[1] + 0.02, POUCH[1] + POUCH[3], z) * (1 - (np.abs(x) / 0.064 - 1) ** 2)
    flat = lift
    lift = lift + pouch * (0.0045 + 0.0125 * np.clip(sag, 0, 1) - 0.0030 * line(x, 0.0030))
    # A turned hem all round.
    hem = np.minimum(np.abs(skirt + 0.012), 1) * (z < 0.99)
    return lift - 0.0012 * line(hem, 0.0016) * (np.minimum(skirt, 0) < 0), pouch, flat


def apron(p):
    skirt, bib, tie, strap = apron_parts(p)
    lift, _, flat = apron_lift(p)
    whole = sheet(p)
    # The pouch is solid behind, so its edge can't come away from the cloth.
    d = np.maximum(whole - lift, -(whole - flat + 0.005))
    where = np.minimum(np.minimum(skirt, bib), np.minimum(tie, strap))
    return -melt(-d, -where, 0.003)


def apron_paint(p, n):
    skirt, bib, tie, strap = apron_parts(p)
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    base, dark, pale = rgb("a67a49"), rgb("6d4627"), rgb("cfa873")
    c = mix(np.broadcast_to(base, p.shape), dark, smooth(0.45, 0.78, fbm(p * vec(1, 1, 0.3), 22)) * 0.55)
    angle = np.arctan2(x, -y)
    ridge = np.sin(angle * 11 + 0.7 * np.sin(z * 9)) * smooth(1.00, 0.78, z) * (0.25 + 0.75 * smooth(0.35, 0.95, np.abs(angle)))
    c = mix(c, pale, 0.40 * smooth(0.3, 1, ridge))
    c = mix(c, dark, 0.45 * smooth(-0.3, -1, ridge))
    # Worn pale where she leans on the counter.
    c = mix(c, pale, 0.40 * np.exp(-((z - 0.965) / 0.030) ** 2) * smooth(0.40, 0.62, fbm(p, 30, 6)) * (y < 0) * smooth(0.16, 0.08, np.abs(x)))
    _, pouch, _ = apron_lift(p)
    edge = pouch_edges(p)
    c = mix(c, base * 0.90, 0.45 * pouch)
    c = mix(c, dark * 0.8, 0.75 * line(edge, 0.0018))
    c = mix(c, dark * 0.8, 0.55 * line(x, 0.0014) * pouch)
    dash = smooth(-0.3, 0.1, np.sin((x + z) * 720))
    thread = rgb("ead8b0")
    panel = np.minimum(skirt, bib)
    c = mix(c, thread, 0.75 * line(panel + 0.0090) * dash * (np.minimum(tie, strap) > 0.001))
    c = mix(c, thread, 0.75 * line(edge + 0.0070) * dash * pouch)
    c = mix(c, thread, 0.65 * np.maximum(line(x - 0.0045), line(x + 0.0045)) * dash * pouch)
    # Straps and tie are a darker webbing.
    web = np.maximum(smooth(0.0, -0.002, tie), smooth(0.0, -0.002, strap) * (1 - smooth(0.0, -0.004, bib)))
    weave = 0.5 + 0.5 * np.sin((z - 0.25 * np.abs(x)) * 1100)
    c = mix(c, mix(np.broadcast_to(rgb("6a4026"), p.shape), rgb("8a5a38"), weave * 0.6), web)
    return c * (1 - 0.10 * smooth(0, -0.9, n[..., 2]))[..., None]


def bow(p):
    """Tied behind her, with two long ends."""
    y = 0.143
    at = (0.0, y, TIE)
    d = ellipsoid(p, at, (0.0130, 0.0105, 0.0135))
    for s in (1, -1):
        for lift, back in ((0.012, 0.011), (-0.010, 0.001)):
            d = melt(d, leaf(p, at, (s * 0.074, y + 0.004 + back, TIE + lift - 0.010), 0.005, 0.0145, (0, 1, -0.35 * np.sign(lift)), 0.0022), 0.003)
        d = melt(d, leaf(p, at, (s * 0.034 + 0.006, y + 0.034, TIE - 0.165 - 0.02 * s), 0.006, 0.0135, (0.1 * s, 1, 0.15), 0.0021, 0.003), 0.003)
    return d


def bow_paint(p, n):
    weave = 0.5 + 0.5 * np.sin((p[..., 2] - 0.25 * np.abs(p[..., 0])) * 1100)
    return mix(np.broadcast_to(rgb("6a4026"), p.shape), rgb("8f5e3b"), 0.6 * weave)


# ---------------------------------------------------------------- what she carries
def tilt(p, at, lean, turn):
    """A point in the frame of a thing set down at `at`, leant over and turned."""
    w = p - vec(*at)
    a, b = math.radians(lean), math.radians(turn)
    x = w[..., 0] * math.cos(b) - w[..., 1] * math.sin(b)
    y = w[..., 0] * math.sin(b) + w[..., 1] * math.cos(b)
    return np.stack([x * math.cos(a) + w[..., 2] * math.sin(a), y, w[..., 2] * math.cos(a) - x * math.sin(a)], axis=-1)


# Below this they are out of sight in the pouch, and not made.
IN_POUCH = 0.924
BOOK_AT = (-0.064, -0.1610, 0.944)


def order_book(p):
    w = tilt(p, BOOK_AT, 7, 15)
    cover = np.maximum(np.abs(np.abs(w[..., 1]) - 0.0075) - 0.0014, np.maximum(np.abs(w[..., 0]) - 0.0375, np.abs(w[..., 2]) - 0.052))
    spine = np.maximum(np.maximum(np.abs(w[..., 1]) - 0.0089, np.abs(w[..., 0] - 0.0370) - 0.0016), np.abs(w[..., 2]) - 0.052)
    pages = box(w, (0.001, 0, 0), (0.0350, 0.0068, 0.0495), 0.001)
    return np.maximum(np.minimum(np.minimum(cover, spine), pages) - 0.0006, IN_POUCH + 0.009 - p[..., 2])


def order_book_paint(p, n):
    w = tilt(p, BOOK_AT, 7, 15)
    c = np.broadcast_to(rgb("2f5a4c"), p.shape) * (0.92 + 0.16 * fbm(p, 40))[..., None]
    pages = (np.abs(w[..., 1]) < 0.0062) & (w[..., 0] < 0.0350)
    leaves = mix(np.broadcast_to(rgb("efe2c4"), p.shape), rgb("c9b48c"), smooth(-0.2, 0.9, np.sin(w[..., 1] * 3200)))
    c = np.where(pages[..., None], leaves, c)
    label = smooth(0.0010, 0.0, np.maximum(np.abs(w[..., 0]) - 0.020, np.abs(w[..., 2] - 0.030) - 0.0095)) * (w[..., 1] < -0.004)
    c = mix(c, rgb("ecdcb6"), label)
    ink = np.maximum(line(w[..., 2] - 0.0325, 0.0010), line(w[..., 2] - 0.0275, 0.0010)) * (np.abs(w[..., 0] + 0.002) < 0.013)
    return mix(c, rgb("4a3524"), 0.8 * ink * label)


STRING_AT = (0.060, -0.1600, 0.950)


def string_ball(p):
    w = (p - vec(*STRING_AT)) / 0.0265
    r = np.linalg.norm(w, axis=-1)
    wound = winding(w / np.maximum(r, 1e-6)[..., None])
    return np.maximum((r - 1 - 0.045 * wound) * 0.0265 * 0.9, IN_POUCH - p[..., 2])


def winding(u):
    """Turns of string laid across one another, 0 to 1."""
    best = 0
    for k, way in enumerate(((0.3, 0.2, 1), (1, 0.4, -0.2), (-0.5, 1, 0.5), (0.8, -0.7, 0.6))):
        way = np.array(way) / np.linalg.norm(way)
        h = u @ way.astype(np.float32)
        lane = smooth(0.62, 0.50, np.abs(h)) * (0.55 + 0.15 * k)
        best = np.maximum(best, lane * (0.55 + 0.45 * np.abs(np.sin(h * 19))))
    return best


def string_paint(p, n):
    w = (p - vec(*STRING_AT)) / 0.0265
    h = winding(w / np.maximum(np.linalg.norm(w, axis=-1), 1e-6)[..., None])
    return mix(np.broadcast_to(rgb("8a6a40"), p.shape), rgb("e6cf9c"), smooth(0.30, 0.85, h))


def towel(p):
    """A shop cloth tucked under the tie at her left hip, folded long."""
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    angle = np.arctan2(x, -y)
    s = (angle - 1.28) * 0.172
    fold = 0.0030 * np.sin(s * 210 + 4 * z) * smooth(1.03, 0.92, z)
    lift, _, _ = apron_lift(p)
    d = sheet(p) - lift - 0.0050 - fold
    front = np.maximum(np.maximum(d - 0.0032, -(d + 0.0020)), corner(np.abs(s) - np.interp(z, [0.80, 1.0], [0.040, 0.029]), np.maximum(z - 1.024, np.where(s > 0, 0.795, 0.807) - z), 0.004))
    return front


def towel_paint(p, n):
    angle = np.arctan2(p[..., 0], -p[..., 1])
    s, z = (angle - 1.28) * 0.172, p[..., 2]
    c = mix(np.broadcast_to(rgb("ece0c6"), p.shape), rgb("cdbc9b"), smooth(0.4, 0.8, fbm(p * vec(1, 1, 0.4), 34)))
    for at in (0.822, 0.838, 0.846):
        c = mix(c, rgb("9a4038"), 0.85 * smooth(0.0032, 0.0022, np.abs(z - at) * (1.0 if at < 0.84 else 1.6)))
    return mix(c, rgb("9a4038"), 0.75 * smooth(0.0018, 0.0010, np.abs(np.abs(s) - 0.024)))


# ---------------------------------------------------------------- trousers
WAIST = [(0.76, 0.130, 0.110, 0.004), (0.84, 0.158, 0.136, 0.002), (0.92, 0.160, 0.142, -0.001), (1.00, 0.147, 0.132, -0.006), (1.06, 0.140, 0.122, -0.008)]
LEG = [(0.090, 0.0, 0.895), (0.121, -0.012, 0.560), (0.146, 0.004, 0.170)]
TROUSER_HEM = 0.150


def leg_axis(p):
    q = mirrored(p)
    cx = np.interp(q[..., 2], [0.17, 0.56, 0.895], [0.146, 0.121, 0.090])
    return q[..., 0] - cx, q[..., 1] - np.interp(q[..., 2], [0.17, 0.56, 0.895], [0.004, -0.012, 0.0])


def trousers_plain(p):
    q = mirrored(p)
    d = -melt(-barrel(p, WAIST), p[..., 2] - 0.82, 0.05)
    d = melt(d, ellipsoid(q, (0.066, 0.062, 0.915), (0.074, 0.076, 0.080)), 0.05)
    legs = chain(q, LEG, [0.084, 0.077, 0.075], 0.04)
    legs = np.maximum(legs, TROUSER_HEM - p[..., 2])
    legs = np.maximum(legs, 0.008 - q[..., 0] - 9 * np.maximum(p[..., 2] - 0.815, 0))
    return melt(d, legs, 0.085)


def trousers_folds(p):
    dx, y = leg_axis(p)
    z = p[..., 2]
    a = np.arctan2(dx, -y)
    side = np.sign(p[..., 0])
    warp = 1.3 * noise(p, 9, 3)
    low = np.sin(z * 85 + 1.6 * np.cos(a) + 5 * warp + side) * smooth(0.34, 0.22, z)
    knee = np.sin(z * 60 + 2.2 * np.sin(a) + 4 * warp + 2 * side) * np.exp(-((z - 0.56) / 0.09) ** 2)
    hang = np.sin(a * 5 + 5 * warp + side) * smooth(0.40, 0.62, z) * smooth(0.98, 0.86, z)
    return 0.40 * low + 0.35 * knee + 0.5 * hang


def trousers(p):
    plain = trousers_plain(p)
    z = p[..., 2]
    hem = 0.0030 * smooth(TROUSER_HEM + 0.030, TROUSER_HEM + 0.027, z)
    outer = plain - 0.0050 * trousers_folds(p) - hem
    return np.maximum(np.maximum(outer, -(plain + 0.007)), z - 1.050)


def trousers_paint(p, n):
    h = trousers_folds(p)
    z = p[..., 2]
    dx, ly = leg_axis(p)
    c = mix(np.broadcast_to(rgb("4d2f3a"), p.shape), rgb("2c1a24"), smooth(0.05, -0.7, h) * 0.85)
    c = mix(c, rgb("744d57"), 0.60 * smooth(0.15, 0.85, h))
    c = mix(c, rgb("7f5a60"), 0.35 * smooth(0.55, 0.8, fbm(p * vec(1, 1, 0.35), 24, 4)))
    # The cords of the corduroy, rubbed smooth over the knees.
    cord = 0.5 + 0.5 * np.sin(np.arctan2(dx, -ly) * 44)
    rubbed = 1 - 0.6 * np.exp(-((z - 0.55) / 0.07) ** 2) * (ly < 0)
    c = mix(c, c * 0.72, 0.65 * smooth(0.55, 0.05, cord) * rubbed)
    c = mix(c, rgb("23141c"), 0.6 * line(ly, 0.0022) * (dx > 0) * (z < 0.98))
    return mix(c, rgb("23141c"), 0.6 * line(z - TROUSER_HEM - 0.0285, 0.0016))


# ---------------------------------------------------------------- clogs and socks
TURN = math.radians(6)


def shoe_frame(p):
    """Along the foot: across, forward, up, from under the ankle."""
    q = mirrored(p)
    x, y = q[..., 0] - 0.146, -(q[..., 1] - 0.004)
    return np.stack([x * math.cos(TURN) - y * math.sin(TURN), y * math.cos(TURN) + x * math.sin(TURN), q[..., 2]], axis=-1)


def foot(b):
    d = chain(b, [(0, -0.022, 0.066), (0.0, 0.050, 0.062), (0.003, 0.100, 0.057)], [0.039, 0.039, 0.043], 0.03)
    return melt(d, ellipsoid(b, (0.004, 0.104, 0.053), (0.049, 0.050, 0.041)), 0.02)


def socks(p):
    b = shoe_frame(p)
    shaft = chain(b, [(0, -0.006, 0.240), (0, -0.006, 0.150), (0, -0.002, 0.080)], [0.046, 0.041, 0.040], 0.02)
    d = melt(shaft, foot(b) + 0.0035, 0.035)
    # Inside the clog it keeps to her foot.
    rim = mouth_of(b)
    d = np.maximum(d, foot(b) + 0.0015 - 0.05 * smooth(rim - 0.002, rim + 0.010, b[..., 2]))
    a = np.arctan2(b[..., 0], b[..., 1] + 0.006)
    slouch = 0.0022 * np.sin(b[..., 2] * 260 + 1.5 * np.sin(a * 2)) * smooth(0.085, 0.11, b[..., 2])
    return np.maximum(np.maximum(d - slouch - 0.0009 * np.cos(a * 30), b[..., 2] - 0.225), 0.042 - b[..., 2])


def sock_paint(p, n):
    b = shoe_frame(p)
    a = np.arctan2(b[..., 0], b[..., 1] + 0.006)
    c = mix(np.broadcast_to(rgb("ddcfb0"), p.shape), rgb("a8957a"), smooth(0.3, -0.7, np.cos(a * 30)))
    return c * (0.90 + 0.2 * fbm(p, 40))[..., None]


def mouth_of(b):
    """Where the clog is cut away for her foot: high at the heel, low at the sides."""
    f = b[..., 1]
    return np.interp(f, [-0.07, -0.045, 0.0, 0.035, 0.058, 0.080], [0.104, 0.100, 0.082, 0.086, 0.108, 0.130])


def clogs(p):
    b = shoe_frame(p)
    d = foot(b) - 0.0035
    d = -melt(-d, mouth_of(b) - b[..., 2], 0.004)
    d = d - 0.0030 * line(mouth_of(b) - b[..., 2] - 0.005, 0.0040)
    return np.maximum(d, 0.036 - b[..., 2])


def clog_paint(p, n):
    b = shoe_frame(p)
    c = leather("7a4526")(p, n)
    c = mix(c, rgb("b9774a"), 0.40 * smooth(0.55, 0.8, fbm(p, 34, 6)) + 0.35 * smooth(0.3, 0.95, n[..., 2]) * (b[..., 1] > 0.05))
    c = mix(c, rgb("3c1f12"), 0.6 * line(mouth_of(b) - b[..., 2] - 0.0105, 0.0014))
    return mix(c, rgb("3c1f12"), 0.5 * smooth(0.046, 0.038, b[..., 2]))


def soles(p):
    b = shoe_frame(p)
    q = b * vec(1, 1, 0)
    out = chain(q, [(0, -0.026, 0), (0, 0.045, 0), (0.004, 0.103, 0)], [0.044, 0.042, 0.053], 0.03)
    f, z = b[..., 1], b[..., 2]
    d = np.maximum(out, np.maximum(z - 0.0385, -z))
    # Cut from one block of wood: a heel, and a rocker under the toe.
    d = -melt(-d, z - 0.016 * smooth(0.075, 0.150, f) + 0.0, 0.003)
    heel = np.maximum(np.maximum(0.014 - f, f - 0.048), z - 0.015)
    return -melt(-d, heel, 0.005)


def sole_paint(p, n):
    b = shoe_frame(p)
    grain = 0.5 + 0.5 * np.sin(b[..., 2] * 900 + 6 * noise(p * vec(1, 0.3, 1), 40))
    c = mix(np.broadcast_to(rgb("c1925c"), p.shape), rgb("946637"), 0.6 * grain)
    return mix(c, rgb("4e3520"), smooth(0.010, 0.004, b[..., 2]))


def nails(p):
    """Brass tacks holding the leather to the wood."""
    b = shoe_frame(p)
    d = 9.0
    for a in np.radians(np.arange(-150, 151, 25)):
        way = (math.sin(a), math.cos(a))
        f0 = 0.090 if math.cos(a) > 0 else -0.020
        t = 0.070
        for _ in range(40):
            t -= 0.8 * float(foot(np.array([[0.002 + way[0] * t, f0 + way[1] * t, 0.0440]], dtype=np.float32))[0] - 0.0040)
        d = np.minimum(d, np.linalg.norm(b - vec(0.002 + way[0] * t, f0 + way[1] * t, 0.0440), axis=-1) - 0.0028)
    return d


# ---------------------------------------------------------------- pieces
def apron_top():
    """Everything above her trousers, as one piece."""
    shut, lo, hi, colour = buttons([(0.0, 1.262), (0.0, 1.302)], 0.0060, shirt, "7d5a3a")
    studs, slo, shi, _ = buttons([(0.078, 1.205), (-0.078, 1.205)], 0.0085, apron, "c08a35")
    highs = [fine("Shirt", shirt, (-0.495, -0.18, 0.99), (0.495, 0.16, 1.415), 0.0023, shirt_paint, None),
             fine("Apron", apron, (-0.245, -0.215, 0.55), (0.245, 0.205, 1.37), 0.0021, apron_paint),
             fine("Neckerchief", neckerchief, (-0.090, -0.150, 1.255), (0.090, 0.095, 1.415), 0.0015, neckerchief_spots, None),
             fine("Garters", garters, (-0.31, -0.06, 1.20), (0.31, 0.066, 1.335), 0.0014, garter_paint),
             fine("Bow", bow, (-0.095, 0.135, 0.84), (0.095, 0.210, 1.075), 0.0014, bow_paint),
             fine("Towel", towel, (0.08, -0.13, 0.785), (0.235, 0.06, 1.07), 0.0016, towel_paint, None),
             fine("Book", order_book, (-0.125, -0.205, 0.87), (-0.010, -0.145, 1.00), 0.0010, order_book_paint, None),
             fine("String", string_ball, (0.030, -0.205, 0.905), (0.095, -0.135, 0.972), 0.0010, string_paint, 0.4),
             fine("Buttons", shut, lo, hi, 0.0008, colour),
             fine("Studs", studs, slo, shi, 0.0009, brass)]
    # Under the bib and the skirt nobody sees the shirt: only where it could show.
    lows = [light(highs[0], 7600, lambda p: shirt_plain(p) < -0.0043), light(highs[1], 7600), light(highs[2], 1900), light(highs[3], 420), light(highs[4], 900),
            light(highs[5], 800), light(highs[6], 260), light(highs[7], 420), light(highs[8], 80), light(highs[9], 120)]
    return bake(highs, join(lows, "Apron"), "jo_apron", 2048, crease=0.02, reach=0.005, dark=0.32)


def trouser_legs():
    highs = [fine("Trousers", trousers, (-0.25, -0.17, 0.14), (0.25, 0.17, 1.055), 0.0024, trousers_paint)]
    lows = [light(highs[0], 9000, lambda p: trousers_plain(p) < -0.0045)]
    return bake(highs, join(lows, "Trousers"), "jo_trousers", 2048, crease=0.03, reach=0.006, dark=0.35)


def shoes_feet():
    lo, hi = (-0.225, -0.175, -0.004), (0.225, 0.085, 0.235)
    highs = [fine("Clogs", clogs, lo, (0.225, 0.085, 0.125), 0.0018, clog_paint), fine("Soles", soles, lo, (0.225, 0.085, 0.045), 0.0016, sole_paint),
             fine("Socks", socks, lo, hi, 0.0018, sock_paint), fine("Nails", nails, lo, (0.225, 0.085, 0.052), 0.0010, brass)]
    lows = [light(highs[0], 3000, lambda p: p[:, 2] < 0.0365), light(highs[1], 1800), light(highs[2], 3200), light(highs[3], 900)]
    return bake(highs, join(lows, "Shoes"), "jo_shoes", 1024, crease=0.015, reach=0.004, dark=0.35)
