"""A thumb round a flask, a jar or anything round, solved with the skin of the hand (#1006).

    py tools/anim/grip_thumb.py HANDS_JSON SIDE along,out FOOT_X,Y,Z RADIUS CURL_1,2,3 [OLD_1,2,3 AXIS_X,Y,Z]

HANDS_JSON is written by `motion.py check NAME --out=FOLDER`. The middle of the thing is `along` the
hand and `out` from the palm, in metres; FOOT is the way its length runs. Prints the thumb's three bends and
their axis, as HandHold and drink_clips.py take them: its pads lie on the thing if a thumb can get
there, and its skin and root come first. The solver before this one asked only for the touch, and tore
the thumb off.
"""

import sys

import numpy as np
from scipy.optimize import minimize

import hand_skin

# How far a thumb turns at its root and at its two outer joints, in degrees.
ROOT, OUTER = 45.0, (0.0, 45.0)
# How far round the thing from the fingers it should be, if its skin lets it.
OPPOSED = 110.0


def turned(axis, degrees):
    half = np.radians(degrees) / 2
    return np.append(axis / np.linalg.norm(axis) * np.sin(half), np.cos(half))


def times(a, b):
    x, y, z, w = a
    X, Y, Z, W = b
    return np.array([w * X + x * W + y * Z - z * Y, w * Y - x * Z + y * W + z * X,
                     w * Z + x * Y - y * X + z * W, w * W - x * X - y * Y - z * Z])


class Grip:
    def __init__(self, hand, middle, foot, radius, curl):
        self.hand, self.middle, self.foot, self.radius = hand, np.array(middle), foot / np.linalg.norm(foot), radius
        self.turns = hand.rest.copy()
        for finger in hand_skin.FINGERS:
            for part, bend in zip(("Proximal", "Intermediate", "Distal"), curl):
                i = hand.index[hand.side + finger + part]
                self.turns[i] = times(hand.rest[i], turned(np.array([1.0, 0, 0]), bend))
        self.tip = hand.index[hand.side + "MiddleDistal"]
        self.thumb = [hand.index[hand.side + "Thumb" + p] for p in ("Metacarpal", "Proximal", "Distal")]

    def held(self, bends, axis):
        """(gap from the thumb's end to the thing, how deep it goes in, its skin's pull, and how far round
        the thing it is from the middle fingertip, in degrees: without that it touches but holds nothing)."""
        turns = self.turns.copy()
        for i, bend in zip(self.thumb, bends):
            turns[i] = times(self.hand.rest[i], turned(axis, bend))
        skin, _ = self.hand.bend(turns[None])
        mine = skin[0][np.isin(self.hand.owner, self.thumb[1:])] - self.middle
        off = np.linalg.norm(mine - np.outer(mine @ self.foot, self.foot), axis=1) - self.radius
        tip = skin[0][self.hand.owner == self.thumb[2]] - self.middle
        near = np.linalg.norm(tip - np.outer(tip @ self.foot, self.foot), axis=1) - self.radius
        ends = [skin[0][self.hand.owner == i].mean(axis=0) - self.middle for i in (self.thumb[2], self.tip)]
        a, b = (e - self.foot * (e @ self.foot) for e in ends)
        round_it = np.degrees(np.arccos(np.clip(a @ b / np.linalg.norm(a) / np.linalg.norm(b), -1, 1)))
        return near.min(), min(0.0, off.min()), self.hand.pulled(skin)[0], round_it

    def cost(self, v):
        axis = v[:3] / max(np.linalg.norm(v[:3]), 1e-6)
        near, inside, pull, round_it = self.held(v[3:], axis)
        over = max(0, abs(v[3]) - ROOT) ** 2 + sum(max(0, OUTER[0] - b) ** 2 + max(0, b - OUTER[1]) ** 2 for b in v[4:])
        return (near * 1000) ** 2 * .05 + (inside * 1000) ** 2 * .5 + max(0, pull - .07) ** 2 * 4e4 + over * .5 + v[3] ** 2 * .002 \
            + max(0, OPPOSED - round_it) ** 2 * .02


def main(words):
    hand = hand_skin.load(words[0])[words[1]]
    number = [np.array([float(n) for n in w.split(",")]) for w in words[2:]]
    grip = Grip(hand, (0, number[0][0], number[0][1]), number[1], number[2][0], number[3])
    if len(number) > 5:
        print("was: gap %.1f mm, inside %.1f mm, skin %.0f%%, %.0f degrees round" % tuple(np.array(grip.held(number[4], number[5])) * (1000, 1000, 100, 1)))
    dice, best = np.random.default_rng(1), None
    for _ in range(24):
        start = np.concatenate([dice.normal(size=3), dice.uniform((10, 0, 0), (40, 30, 30))])
        found = minimize(grip.cost, start, method="Nelder-Mead", options=dict(maxiter=500, xatol=1e-3, fatol=1e-3))
        if best is None or found.fun < best.fun:
            best = found
    axis, bends = best.x[:3] / np.linalg.norm(best.x[:3]), best.x[3:]
    print("thumb (%.0f, %.0f, %.0f) about (%.3f, %.3f, %.3f)" % (*bends, *axis))
    print("now: gap %.1f mm, inside %.1f mm, skin %.0f%%, %.0f degrees round" % tuple(np.array(grip.held(bends, axis)) * (1000, 1000, 100, 1)))


if __name__ == "__main__":
    main(sys.argv[1:])
