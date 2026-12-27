"""A cook's hold on the kitchen knife at a chopping board, solved on a twin's own hand (#1006).

    py tools/anim/board_grip.py HANDS_JSON FIX_X,Y,Z;X,Y,Z;X,Y,Z ACROSS [OUT.png]

HANDS_JSON is written by `motion.py check NAME CLIP --out=FOLDER`. FIX is the three columns of the turn from the
hand's bone to the hand the game hangs things from (CharacterModel._hand_fixes). The handle lies slantwise across the
palm, from the foot of the index finger to the heel, the blade out past the index: each finger is bent joint by joint
until its skin meets the handle, and the thumb is led round the other side. ACROSS is how far up the palm the handle's
middle lies, as a share of the way to the middle knuckle: 0.66 for the boy, 0.78 for the girl. Prints where the handle's middle lies in
the hand (CharacterParts.board_palm) and each bone's turn from rest, for data/art/player_layers.tres.
"""

import os
import sys

import numpy as np
from scipy.optimize import minimize

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hand_skin  # noqa: E402
from grip_thumb import times, turned  # noqa: E402

# How the hand is held over the board: its back, its fingers' way and its index side, in the board's frame (right,
# up, towards the cook). The same as CharacterModel.BOARD_HAND.
SLANT, ROLL = 60.0, -20.0
# The handle, from its middle: half its width and height, its two ends, and how round its edges are.
WIDE, TALL, FRONT, BACK, ROUND = 0.0085, 0.0145, 0.050, 0.045, 0.006
# The blade ahead of it: half its thickness, how far it goes under and over the handle's middle, and its length.
BLADE, UNDER, OVER, LONG = 0.002, 0.054, 0.036, 0.20
# How far towards the thumb the palm counts, as a share of the same, and how far the handle presses into it.
PALM, PRESS = 0.15, 0.002
# How far a joint bends at most, in degrees.
MOST = (88.0, 105.0, 65.0)


def hand_in_board():
    s, r = np.radians(SLANT), np.radians(ROLL)
    back = np.array([np.cos(r), np.sin(r), 0])
    ahead = np.array([np.sin(s) * np.sin(r), -np.sin(s) * np.cos(r), -np.cos(s)])
    return np.stack([back, ahead, np.cross(back, ahead)], 1)


def box(p, low, high, soft):
    """How far points are from a box with rounded edges: less than nothing inside it."""
    middle, half = (low + high) / 2, (high - low) / 2 - soft
    q = np.abs(p - middle) - half
    return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(axis=1), 0) - soft


class Cook:
    def __init__(self, hand, fix, up_palm):
        self.hand, self.side = hand, hand.side
        # From the hand's bone to the board's frame.
        self.turn = hand_in_board() @ fix.T
        self.fix = fix
        knuckle = hand.bend(hand.rest[None])[1][0][hand.index[self.side + "MiddleProximal"]]
        long = np.linalg.norm(knuckle)
        self.back = fix[:, 0]
        middle = knuckle * up_palm
        palm = hand.flat[np.isin(hand.owner, [0])]
        # The ball of the thumb stands proud of the palm and gives: only the rest of it stops the handle.
        across = (palm - middle) @ fix[:, 2]
        near = palm[(np.linalg.norm(palm - middle, axis=1) < long * .75) & (across < long * PALM)]
        # From well off the palm inwards: started inside the hand it can lie between the skin's points.
        out = 0.060
        while out > 0 and self.off(near, middle - self.back * (out - 0.0005)).min() > -PRESS:
            out -= 0.0005
        self.middle = middle - self.back * out
        print("hand %.0f mm to the knuckle, the handle %.0f mm out" % (long * 1000, out * 1000))
        self.turns = hand.rest.copy()

    def off(self, points, middle):
        p = (points - middle) @ self.turn.T
        handle = box(p, np.array([-WIDE, -TALL, -FRONT]), np.array([WIDE, TALL, BACK]), ROUND)
        blade = box(p, np.array([-BLADE, -UNDER, -FRONT - LONG]), np.array([BLADE, OVER, -FRONT]), 0.001)
        return np.minimum(handle, blade)

    def bent(self, name, degrees, axis=(1.0, 0, 0)):
        i = self.hand.index[self.side + name]
        self.turns[i] = times(self.hand.rest[i], turned(np.array(axis), degrees))

    def curl(self, finger):
        """The three bends that lay a finger on the handle, its end pressing the face away from the palm."""
        parts = [finger + p for p in ("Proximal", "Intermediate", "Distal")]
        mine = [self.hand.owner == self.hand.index[self.side + p] for p in parts]

        def held(v):
            for part, degrees in zip(parts, v):
                self.bent(part, degrees)
            skin = self.hand.bend(self.turns[None])[0][0]
            return [self.off(skin[m], self.middle).min() for m in mine], \
                (skin[mine[2]].mean(axis=0) - self.middle) @ self.turn.T

        def cost(v):
            gaps, end = held(v)
            gaps = np.array(gaps) * 1000
            over = sum(max(0, -b) ** 2 + max(0, b - most) ** 2 for b, most in zip(v, MOST))
            return (np.maximum(gaps, 0) ** 2 @ (.02, .15, 1.0)) + (np.minimum(gaps + 0.8, 0) ** 2).sum() * 3 + over * .5 \
                + (v[2] - v[1] * .5) ** 2 * .003 + max(0, end[0] + WIDE + 0.003) ** 2 * 2e4 + max(0, abs(end[1]) - .008) ** 2 * 2e4

        starts = [(a, b, c) for a in (10, 40, 70) for b in (40, 80) for c in (20, 45)]
        best = min((minimize(cost, s, method="Nelder-Mead", options=dict(maxiter=300, xatol=.05, fatol=1e-3)) for s in starts),
                   key=lambda f: f.fun)
        gaps, end = held(best.x)
        self.total = getattr(self, "total", 0) + best.fun
        print("%-7s bends %s  gaps %s mm  end %s  cost %.2f" % (finger, np.round(best.x), np.round(np.array(gaps) * 1000, 1),
                                                            np.round(end * 1000), best.fun))

    def thumb(self):
        names = ["Thumb" + p for p in ("Metacarpal", "Proximal", "Distal")]
        ids = [self.hand.index[self.side + n] for n in names]
        fingers = [self.hand.index[self.side + f + p] for f in ("Index", "Middle") for p in ("Intermediate", "Distal")]

        def held(v):
            axis = v[:3] / max(np.linalg.norm(v[:3]), 1e-6)
            for n, b in zip(names, v[3:]):
                self.bent(n, b, axis)
            skin, _ = self.hand.bend(self.turns[None])
            mine = skin[0][np.isin(self.hand.owner, ids[1:])]
            tip = skin[0][self.hand.owner == ids[2]]
            others = skin[0][np.isin(self.hand.owner, fingers)]
            clash = 0.009 - np.linalg.norm(mine[:, None, ::1] - others[None], axis=2).min()
            place = (tip.mean(axis=0) - self.middle) @ self.turn.T
            return self.off(tip, self.middle).min(), min(0, self.off(mine, self.middle).min()), \
                self.hand.pulled(skin)[0], max(0, clash), place

        def cost(v):
            near, inside, pull, clash, place = held(v)
            over = max(0, abs(v[3]) - 45) ** 2 + sum(max(0, -b) ** 2 + max(0, b - 50) ** 2 for b in v[4:])
            # On the near face of the handle, well forward, pointing at the blade.
            aim = max(0, place[0] + WIDE + 0.004) ** 2 + max(0, place[2] + 0.030) ** 2
            return (near * 1000) ** 2 * .05 + (inside * 1000) ** 2 * .5 + max(0, pull - .07) ** 2 * 4e4 + over * .5 \
                + v[3] ** 2 * .002 + (clash * 1000) ** 2 * .3 + aim * 1e6 * .05

        dice, best = np.random.default_rng(1), None
        for _ in range(16):
            found = minimize(cost, np.concatenate([dice.normal(size=3), dice.uniform((-10, 0, 0), (40, 30, 30))]),
                             method="Nelder-Mead", options=dict(maxiter=450, xatol=1e-3, fatol=1e-3))
            if best is None or found.fun < best.fun:
                best = found
        near, inside, pull, clash, place = held(best.x)
        print("thumb gap %.1f, inside %.1f, skin %.0f%%, clash %.1f, at" % (near * 1000, inside * 1000, pull * 100, clash * 1000),
              np.round(place * 1000), "bends", np.round(best.x[3:]), "cost %.2f" % best.fun)


def main(words):
    hand = hand_skin.load(words[0])["Right"]
    fix = np.array([[float(n) for n in v.split(",")] for v in words[1].split(";")]).T
    cook = Cook(hand, fix, float(words[2]))
    for finger in hand_skin.FINGERS:
        cook.curl(finger)
    print("FINGERS %.2f" % cook.total)
    cook.thumb()
    print("PALM", ", ".join("%.4f" % n for n in fix.T @ cook.middle))
    for finger, parts in [(f, ("Proximal", "Intermediate", "Distal")) for f in hand_skin.FINGERS] \
            + [("Thumb", ("Metacarpal", "Proximal", "Distal"))]:
        for part in parts:
            i = hand.index["Right" + finger + part]
            x, y, z, w = hand.rest[i] / np.linalg.norm(hand.rest[i])
            print("TURN Right%s%s %.6f %.6f %.6f %.6f" % (finger, part, *times(np.array([-x, -y, -z, w]), cook.turns[i])))
    if len(words) > 3:
        picture(cook, words[3])


def picture(cook, path):
    """The hand and the knife from the cook's side, from the left, from above, from ahead and from the right."""
    from PIL import Image
    import hand_picture as P
    skin, _ = cook.hand.bend(cook.turns[None])
    ends = (np.array([-WIDE, -TALL, -FRONT]), np.array([WIDE, TALL, BACK])), \
        (np.array([-BLADE, -UNDER, -FRONT - LONG * .45]), np.array([BLADE, OVER, -FRONT]))
    corners, faces = [], []
    for low, high in ends:
        at = len(corners)
        corners += [np.where([i & 1, i & 2, i & 4], high, low) for i in range(8)]
        faces += [(at + a, at + b, at + c) for a, b, c in ((0, 1, 3), (0, 3, 2), (4, 5, 7), (4, 7, 6), (0, 1, 5), (0, 5, 4),
                                                         (2, 3, 7), (2, 7, 6), (0, 2, 6), (0, 6, 4), (1, 3, 7), (1, 7, 5))]
    points = np.concatenate([(skin[0] - cook.middle) @ cook.turn.T, np.array(corners)])
    def shade(bone):
        name = cook.hand.bones[bone]
        return next((c for f, c in P.COLOURS.items() if f and f in name), P.COLOURS[""])
    tint = [shade(o) for o in cook.hand.owner] + [(90, 60, 45)] * 8 + [(150, 165, 185)] * 8
    triangles = np.concatenate([cook.hand.triangles, np.array(faces) + len(skin[0])])
    sheet = Image.new("RGB", (400 * 6, 400), "white")
    views = [((0, 0, 1), (0, 1, 0)), ((-1, 0, 0.001), (0, 1, 0)), ((0, 1, 0), (0, 0, -1)), ((0, 0, -1), (0, 1, 0)),
             ((1, 0, 0), (0, 1, 0)), ((0, -1, 0), (0, 0, -1))]
    for n, (view, up) in enumerate(views):
        sheet.paste(render(points, triangles, tint, np.array(view, float), np.array(up, float)), (400 * n, 0))
    sheet.save(path)


def render(points, triangles, tint, view, up, size=400, close=2300.0):
    from PIL import Image
    right = np.cross(up, view)
    right /= np.linalg.norm(right)
    seen = np.stack([points @ right * close + size / 2, size / 2 - points @ np.cross(view, right) * close, points @ view], 1)
    depth, pixels = np.full((size, size), -1e9), np.full((size, size, 3), 235, np.uint8)
    for a, b, c in triangles:
        p = seen[[a, b, c]]
        low = np.maximum(np.floor(p[:, :2].min(0)).astype(int), 0)
        high = np.minimum(np.ceil(p[:, :2].max(0)).astype(int) + 1, size)
        if (high <= low).any():
            continue
        area = (p[1, 0] - p[0, 0]) * (p[2, 1] - p[0, 1]) - (p[2, 0] - p[0, 0]) * (p[1, 1] - p[0, 1])
        if abs(area) < 1e-9:
            continue
        xs, ys = np.meshgrid(np.arange(low[0], high[0]) + .5, np.arange(low[1], high[1]) + .5)
        u = ((p[1, 0] - xs) * (p[2, 1] - ys) - (p[2, 0] - xs) * (p[1, 1] - ys)) / area
        v = ((p[2, 0] - xs) * (p[0, 1] - ys) - (p[0, 0] - xs) * (p[2, 1] - ys)) / area
        z = u * p[0, 2] + v * p[1, 2] + (1 - u - v) * p[2, 2]
        part = np.s_[low[1]:high[1], low[0]:high[0]]
        hit = (u >= 0) & (v >= 0) & (u + v <= 1) & (z > depth[part])
        way = np.cross(points[b] - points[a], points[c] - points[a])
        light = 0.55 + 0.45 * abs(way @ (view + up * .5)) / max(np.linalg.norm(way) * 1.12, 1e-12)
        depth[part][hit] = z[hit]
        pixels[part][hit] = np.clip(np.array(tint[a]) * light, 0, 255)
    return Image.fromarray(pixels)


if __name__ == "__main__":
    main(sys.argv[1:])
