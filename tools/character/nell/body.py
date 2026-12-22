"""Nell's own body, under whatever she wears: arms, hands with fingers that
bend, and a plain linen shift for decency."""
import math

import numpy as np

from cloth import bake, fine, join, light
from head import local, skin_tone, skull
from shapes import box, chain, ellipsoid, fbm, join as melt, limb, mix, rgb, smooth, vec

SHOULDER, ELBOW, WRIST = (0.160, 0.0, 1.205), (0.378, 0.006, 1.192), (0.612, 0.0, 1.184)
HIP, KNEE, ANKLE = (0.108, 0.0, 0.830), (0.165, -0.022, 0.500), (0.200, 0.004, 0.135)
FINGERS = {
    "Index": [(0.706, -0.029, 1.184), (0.746, -0.032, 1.181), (0.770, -0.033, 1.177), (0.790, -0.0335, 1.172)],
    "Middle": [(0.710, -0.009, 1.186), (0.754, -0.010, 1.183), (0.781, -0.010, 1.179), (0.803, -0.010, 1.173)],
    "Ring": [(0.707, 0.011, 1.185), (0.748, 0.012, 1.182), (0.774, 0.0125, 1.178), (0.795, 0.013, 1.172)],
    "Little": [(0.700, 0.029, 1.182), (0.732, 0.032, 1.179), (0.753, 0.0335, 1.175), (0.770, 0.0345, 1.170)],
    "Thumb": [(0.634, -0.024, 1.179), (0.664, -0.051, 1.173), (0.692, -0.066, 1.170), (0.713, -0.074, 1.167)],
}
ROUND = {"Index": (.0100, .0092, .0085, .0072), "Middle": (.0102, .0095, .0088, .0075), "Ring": (.0100, .0090, .0084, .0071),
         "Little": (.0088, .0080, .0074, .0063), "Thumb": (.0150, .0125, .0110, .0088)}
#         z      half-width  half-depth  middle
TRUNK = [(0.78, 0.165, 0.128, 0.0), (0.90, 0.170, 0.135, -0.004), (1.00, 0.158, 0.128, -0.008), (1.10, 0.150, 0.118, -0.006),
         (1.18, 0.142, 0.102, 0.000), (1.225, 0.120, 0.080, 0.006), (1.26, 0.074, 0.062, 0.010), (1.30, 0.050, 0.050, 0.012)]


def barrel(p, table):
    """A body of ellipses, one above another."""
    t = np.array(table)
    z = p[..., 2]
    a, b, m = (np.interp(z, t[:, 0], t[:, i]) for i in (1, 2, 3))
    q = np.hypot(p[..., 0] / a, (p[..., 1] - m) / b)
    return (q - 1) * np.minimum(a, b) * 0.92


def mirrored(p):
    q = p.copy()
    q[..., 0] = np.abs(q[..., 0])
    return q


def trunk(p):
    q = mirrored(p)
    d = barrel(q, TRUNK)
    d = melt(d, ellipsoid(q, (0.064, -0.075, 1.085), (0.066, 0.056, 0.062)), 0.05)
    d = np.maximum(d, np.maximum(p[..., 2] - 1.31, 0.80 - p[..., 2]))
    legs = chain(q, [HIP, KNEE, ANKLE], [0.092, 0.056, 0.032], 0.03)
    legs = melt(legs, limb(q, ANKLE, (0.213, -0.065, 0.052), 0.030, 0.022), 0.03)
    d = melt(d, legs, 0.05)
    neck = skull(local(p).astype(np.float32)) / 1000 + 0.0010 + 0.004 * smooth(1.272, 1.280, p[..., 2])
    d = melt(d, np.maximum(neck, p[..., 2] - 1.292), 0.016)
    return d


def arm(p):
    q = mirrored(p)
    return chain(q, [(0.13, 0.004, 1.200), SHOULDER, ELBOW, WRIST], [0.040, 0.043, 0.036, 0.0245], 0.03)


def hand(p):
    q = mirrored(p)
    d = limb(q, (0.560, 0.0, 1.186), (0.625, 0, 1.184), 0.0285, 0.0235)
    palm = box(q, (0.668, 0.000, 1.183), (0.046, 0.0385, 0.0145), 0.0125)
    d = melt(d, palm, 0.030)
    d = melt(d, ellipsoid(q, (0.652, -0.026, 1.176), (0.027, 0.017, 0.0135)), 0.012)
    d = melt(d, ellipsoid(q, (0.655, 0.024, 1.176), (0.030, 0.013, 0.012)), 0.012)
    each = None
    for name, joints in FINGERS.items():
        f = chain(q, joints, ROUND[name], 0.004)
        for k in (1, 2):
            f = melt(f, ellipsoid(q, joints[k], (ROUND[name][k] * 1.02, ROUND[name][k] * 1.10, ROUND[name][k] * 1.06)), 0.004)
        # Knuckles on the back of the hand.
        f = melt(f, ellipsoid(q, np.add(joints[0], (0, 0, 0.003)), (0.011, 0.0095, 0.010)), 0.006) if name != "Thumb" else f
        each = f if each is None else melt(each, f, 0.0022)
    return melt(d, each, 0.009)


def skin(p, n):
    q = mirrored(p)
    c = skin_tone(p, np.ones(p.shape[:-1]))
    dark = rgb("7a3f25")
    c = mix(c, rgb("c17a4e"), 0.30 * smooth(0.0, 0.9, n[..., 2]))
    c = mix(c, dark, 0.28 * smooth(-0.2, -0.9, n[..., 2]))
    # Knuckles, creases and nails.
    for name, joints in FINGERS.items():
        for k in (0, 1, 2):
            away = np.linalg.norm(q - vec(*joints[k]), axis=-1) / ROUND[name][k]
            c = mix(c, dark, 0.40 * np.exp(-((away - 0.9) / 0.35) ** 2) * smooth(0.2, 0.8, n[..., 2]) * smooth(0.05, 0.0, np.abs(q[..., 0] - joints[k][0]) / 0.1))
        tip, before = np.array(joints[3]), np.array(joints[2])
        way = (tip - before) / np.linalg.norm(tip - before)
        at = tip + way * 0.0035 + np.array([0, 0, ROUND[name][3] * 0.9])
        nail = np.linalg.norm((q - at.astype(np.float32)) / vec(0.0062, 0.0050, 0.0048), axis=-1)
        c = mix(c, rgb("8a4c33"), 0.7 * smooth(1.25, 1.05, nail))
        c = mix(c, rgb("dba685"), 0.9 * smooth(1.02, 0.88, nail))
    return c


def shift(p, n):
    """The skin of her chest and neck, and the linen below it."""
    c = skin(p, n)
    x, z = np.abs(p[..., 0]), p[..., 2]
    # Collar bones and the hollow of her throat.
    linen = mix(np.broadcast_to(rgb("e4d8c2"), p.shape), rgb("c4b096"), smooth(0.35, 0.7, fbm(p * vec(1, 1, 0.3), 30)))
    neckline = 1.135 + 0.55 * np.maximum(x - 0.04, 0)
    return mix(c, linen, smooth(neckline + 0.002, neckline - 0.002, z) * smooth(0.40, 0.402, z) * (x < 0.3))


def build():
    trunk_high = fine("Trunk", trunk, (-0.27, -0.17, 0.0), (0.27, 0.17, 1.30), 0.0035, shift, 0.25)
    highs, lows = [trunk_high], [light(trunk_high, 4200, lambda p: p[:, 2] > 1.281)]
    arms = fine("Arms", lambda p: np.maximum(arm(p), np.abs(p[..., 0]) - 0.425), (-0.44, -0.07, 1.12), (0.44, 0.07, 1.27), 0.003, skin, 0.25)
    highs.append(arms)
    lows.append(light(arms, 1500))
    hands = fine("Hands", lambda p: np.maximum(melt(hand(p), arm(p), 0.02), 0.418 - np.abs(p[..., 0])), (-0.83, -0.10, 1.13), (0.83, 0.06, 1.23), 0.0015, skin, 0.25)
    highs.append(hands)
    lows.append(light(hands, 8600))
    low = join(lows, "Body")
    made = bake(highs, low, "nell_body", 2048, crease=0.012, reach=0.004, dark=0.5)
    # Her ribs sit in from her clothes under the arms, where every outfit covers
    # them, so a swinging arm can't push the linen out through a sleeve.
    for v in made.data.vertices:
        x, y, z = v.co
        side = float(smooth(0.075, 0.115, abs(x)) * smooth(0.205, 0.175, abs(x)) * smooth(0.98, 1.06, z) * smooth(1.225, 1.195, z))
        v.co.x -= math.copysign(0.030, x) * side
        v.co.y -= math.copysign(0.016, y) * side * float(smooth(0.0, 0.03, abs(y)))
    return made
