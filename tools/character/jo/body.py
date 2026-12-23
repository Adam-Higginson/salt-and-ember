"""Jo's body under her clothes: Nell's hands on longer arms, narrow shoulders, a
straight back, and a plain linen shift for decency.

She stands about nine centimetres over Nell, nearly all of it leg and neck."""
import math

import numpy as np

from borrow import borrow
from cloth import bake, fine, join, light
from head import HEAD_SIZE, local, skin_tone, skull
from shapes import chain, ellipsoid, fbm, join as melt, limb, mix, rgb, smooth, vec

nell = borrow("body")
barrel, mirrored = nell.barrel, nell.mirrored
SHOULDER, ELBOW, WRIST = (0.148, 0.0, 1.290), (0.382, 0.006, 1.276), (0.628, 0.0, 1.268)
HIP, KNEE, ANKLE = (0.094, 0.0, 0.895), (0.126, -0.020, 0.530), (0.146, 0.004, 0.125)
TOE, TOE_END = (0.158, -0.090, 0.034), (0.166, -0.150, 0.032)
# Her hands are Nell's, carried to the ends of Jo's longer arms.
CARRY = np.array([WRIST[0] - nell.WRIST[0], 0.0, WRIST[2] - nell.WRIST[2]])
FINGERS = {name: [tuple(np.add(joint, CARRY)) for joint in joints] for name, joints in nell.FINGERS.items()}
#         z      half-width  half-depth  middle
TRUNK = [(0.84, 0.146, 0.112, 0.0), (0.95, 0.150, 0.118, -0.002), (1.06, 0.130, 0.104, -0.006), (1.17, 0.130, 0.104, -0.005),
         (1.26, 0.126, 0.092, 0.000), (1.31, 0.106, 0.074, 0.006), (1.345, 0.064, 0.056, 0.010), (1.39, 0.042, 0.042, 0.013)]


def to_nell(p):
    """Where a point on Jo's arm or hand lies on Nell's."""
    q = p.copy()
    q[..., 0] = np.sign(p[..., 0]) * (np.abs(p[..., 0]) - CARRY[0])
    q[..., 2] = p[..., 2] - CARRY[2]
    return q.astype(np.float32)


def trunk(p):
    q = mirrored(p)
    d = barrel(q, TRUNK)
    d = melt(d, ellipsoid(q, (0.056, -0.066, 1.175), (0.056, 0.046, 0.054)), 0.05)
    d = np.maximum(d, np.maximum(p[..., 2] - 1.400, 0.87 - p[..., 2]))
    legs = chain(q, [HIP, KNEE, ANKLE], [0.082, 0.050, 0.031], 0.03)
    legs = melt(legs, limb(q, ANKLE, (0.157, -0.065, 0.050), 0.030, 0.022), 0.03)
    d = melt(d, legs, 0.05)
    neck = skull(local(p).astype(np.float32)) * HEAD_SIZE / 1000 + 0.0010 + 0.004 * smooth(1.367, 1.375, p[..., 2])
    return melt(d, np.maximum(neck, p[..., 2] - 1.387), 0.016)


def arm(p):
    q = mirrored(p)
    return chain(q, [(0.12, 0.004, 1.286), SHOULDER, ELBOW, WRIST], [0.036, 0.039, 0.0325, 0.0235], 0.03)


def skin(p, n):
    return nell.skin(to_nell(p), n)


def shift(p, n):
    """The skin of her chest and neck, and the linen below it."""
    c = skin(p, n)
    x, z = np.abs(p[..., 0]), p[..., 2]
    linen = mix(np.broadcast_to(rgb("e4d8c2"), p.shape), rgb("c4b096"), smooth(0.35, 0.7, fbm(p * vec(1, 1, 0.3), 30)))
    neckline = 1.225 + 0.55 * np.maximum(x - 0.04, 0)
    return mix(c, linen, smooth(neckline + 0.002, neckline - 0.002, z) * smooth(0.40, 0.402, z) * (x < 0.3))


def build():
    trunk_high = fine("Trunk", trunk, (-0.24, -0.16, 0.0), (0.24, 0.16, 1.395), 0.0035, shift, 0.25)
    highs, lows = [trunk_high], [light(trunk_high, 4200, lambda p: p[:, 2] > 1.376)]
    arms = fine("Arms", lambda p: np.maximum(arm(p), np.abs(p[..., 0]) - 0.430), (-0.445, -0.07, 1.20), (0.445, 0.07, 1.35), 0.003, skin, 0.25)
    highs.append(arms)
    lows.append(light(arms, 1500))
    hands = fine("Hands", lambda p: np.maximum(melt(nell.hand(to_nell(p)), arm(p), 0.02), 0.423 - np.abs(p[..., 0])),
                 (-0.846, -0.10, 1.21), (0.846, 0.06, 1.315), 0.0015, skin, 0.25)
    highs.append(hands)
    lows.append(light(hands, 8600))
    made = bake(highs, join(lows, "Body"), "jo_body", 2048, crease=0.012, reach=0.004, dark=0.5)
    # Her ribs sit in from her clothes under the arms, so a swinging arm can't
    # push the linen out through a sleeve.
    for v in made.data.vertices:
        x, y, z = v.co
        side = float(smooth(0.065, 0.105, abs(x)) * smooth(0.195, 0.165, abs(x)) * smooth(1.06, 1.14, z) * smooth(1.310, 1.280, z))
        v.co.x -= math.copysign(0.026, x) * side
        v.co.y -= math.copysign(0.014, y) * side * float(smooth(0.0, 0.03, abs(y)))
    return made
