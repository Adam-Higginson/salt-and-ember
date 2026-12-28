"""Builds the woodland bay's wildlife (#1154): models, bones and movements.

    "C:/Program Files/Blender Foundation/Blender 4.4/blender.exe" -b \
        --python tools/props/bay_creatures/build.py -- assets/placeholder/bay_life [name ...]

It writes a .glb for the game to [out], and beside this script a .blend to open and look at.
Then let Godot import the .glb. Sizes and places are measured off the painted model sheets.
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import numpy as np
from sculpt import Creature, hexed

ARGS = sys.argv[sys.argv.index("--") + 1:]
OUT, ONLY = os.path.abspath(ARGS[0]), ARGS[1:]
TAU = math.tau


def wave(t, turns=1, off=0.0):
    return math.sin(TAU * (t * turns + off))


def ease(t, a, b):
    t = min(1, max(0, (t - a) / (b - a)))
    return t * t * (3 - 2 * t)


def bump(t, a, b):
    """Up and back down between a and b."""
    return math.sin(math.pi * min(1, max(0, (t - a) / (b - a)))) ** 2


def mix(rgb, colour, share):
    share = np.clip(share, 0, 1)[:, None]
    return rgb * (1 - share) + hexed(colour) * share


def soft(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def eyes(c, bone, at, size, iris="1d120d", shine=True):
    f, s, u = at
    c.ball(bone, at, (size, size * .7, size), iris, skin="eye", k=1, both=True)
    if shine:
        c.ball(bone, (f + size * .35, s + size * .55, u + size * .42), (size * .27,) * 3, "fffdf4", skin="eye", k=.5, both=True)


def blink(t, *when):
    shut = max([bump(t, w, w + .05) for w in when] + [0])
    return {"z": (1, 1, 1 - .92 * shut)}


# ---------------------------------------------------------------- squirrel

RED, RUST, CREAM = "c8501f", "8f2f12", "f3d6a4"


def squirrel():
    c = Creature("Squirrel", .0014, 2.4, 11)
    c.stroke = (.55, 1.2, 1.0)
    c.bone("Root", (0, 0, 0), (0, 0, 20))
    c.bone("Hips", (-35, 0, 60), (20, 0, 82), "Root")
    c.bone("Chest", (20, 0, 82), (75, 0, 98), "Hips")
    c.bone("Head", (90, 0, 112), (150, 0, 130), "Chest")
    c.bone("Eyes", (128, 0, 138), (150, 0, 138), "Head")
    c.bone("Ear.L", (108, 20, 152), (96, 28, 205), "Head")
    c.bone("Thigh.L", (-15, 34, 60), (-22, 38, 14), "Hips")
    c.bone("Foot.L", (-22, 38, 12), (30, 40, 8), "Thigh.L")
    c.bone("Arm.L", (68, 24, 82), (72, 27, 30), "Chest")
    c.bone("Hand.L", (72, 27, 28), (98, 28, 8), "Arm.L")
    line = [(-52, 0, 34), (-98, 0, 78), (-118, 0, 150), (-102, 0, 214), (-50, 0, 252), (18, 0, 222)]
    girth = [16, 37, 49, 52, 43, 7]
    for i in range(5):
        c.bone("Tail%d" % (i + 1), line[i], line[i + 1], "Tail%d" % i if i else "Hips")
    c.ball("Hips", (-16, 0, 70), (56, 43, 54), RED, k=20)
    c.ball("Hips", (28, 0, 80), (52, 35, 38), RED, k=20)
    c.ball("Chest", (60, 0, 88), (36, 32, 40), RED, k=20)
    c.limb("Chest", (72, 0, 100), (108, 0, 124), 31, 29, RED, k=16)
    c.ball("Head", (122, 0, 132), (38, 34, 33), RED, k=12)
    c.ball("Head", (150, 0, 117), (22, 17, 14), CREAM, k=12)
    c.ball("Head", (138, 15, 114), (16, 12, 12), CREAM, k=10, both=True)
    c.ball("Head", (171, 0, 121), (5, 5.5, 4.5), "5a2418", k=2)
    c.limb("Ear.L", (108, 21, 150), (100, 27, 186), 14, 5, RED, k=7, wide=.55)
    c.limb("Ear.L", (100, 27, 184), (88, 30, 214), 6, 1.2, RUST, k=5)
    c.ball("Thigh.L", (-16, 33, 50), (46, 19, 43), RED, k=9)
    c.limb("Foot.L", (-34, 38, 10), (28, 41, 8), 10.5, 9, RED, k=9)
    c.limb("Arm.L", (68, 24, 78), (71, 27, 30), 17, 10, RED, k=9)
    c.limb("Hand.L", (71, 27, 24), (93, 28, 8), 10, 9, RED, k=8)
    for i in range(5):
        c.limb("Tail%d" % (i + 1), line[i], line[i + 1], girth[i], girth[i + 1], RED, k=26, wide=1.35)
    eyes(c, "Eyes", (134, 25, 140), 9.5)

    def markings(p, n, rgb):
        f, s, u = p.T
        body = soft(f, -75, -40)
        under = soft(-n[:, 2] * .8 + n[:, 0] * .55, .05, .45) * body * (u < 108) * (u > 20) * (np.abs(s) < 30)
        rgb = mix(rgb, CREAM, under * .95)
        # The plume: dark at its heart and its root, flame at the rim.
        tail = 1 - soft(f, -66, -48)
        tail = np.maximum(tail, (u > 185) * (f < 40))
        rgb = mix(rgb, RUST, tail * soft(n[:, 0], -.1, .9) * .75)
        rgb = mix(rgb, "e2702c", tail * soft(-n[:, 0] + n[:, 2] * .6, .3, 1.1) * .7)
        ear = (u > 158) * (f > 70)
        rgb = mix(rgb, "7a3620", ear * soft(n[:, 0], .3, .8) * .7)
        ring = np.linalg.norm(p - np.stack([np.full(len(p), 134.), np.sign(s) * 25, np.full(len(p), 140.)], 1), axis=1)
        rgb = mix(rgb, CREAM, (1 - soft(ring, 12, 15)) * .85)
        return mix(rgb, RUST, soft(-u, -16, -6) * .35)

    def tail(sway, curl, t, beat=1):
        return {"Tail%d" % (i + 1): {"p": curl * (.5 + i * .25), "r": sway * wave(t, beat, -i * .11) * (.5 + i * .2)} for i in range(5)}

    def sit(t):
        look = 26 * (ease(t, .15, .2) - ease(t, .42, .47)) - 30 * (ease(t, .6, .65) - ease(t, .86, .92))
        return {**tail(4, 0, t, 2), "Chest": {"p": 1.4 * wave(t, 4)}, "Head": {"y": look, "p": 6 * bump(t, .3, .5) + .8 * wave(t, 8)},
                "Ear.L": {"p": -14 * bump(t, .5, .56)}, "Ear.R": {"p": -14 * bump(t, .53, .59)}, "Eyes": blink(t, .1, .55)}

    def nibble(t):
        gnaw = 3.5 * wave(t, 12) * (.3 + .7 * (wave(t, 2) > -.4))
        arms = {"Arm." + s: {"p": 62, "y": -14 * k} for s, k in (("L", 1), ("R", -1))}
        hands = {"Hand." + s: {"p": 62 + gnaw * 2, "y": -16 * k} for s, k in (("L", 1), ("R", -1))}
        return {**tail(3, 0, t), **arms, **hands, "Hips": {"p": 34, "m": (-6, 0, 2)}, "Chest": {"p": 16 + 1.2 * wave(t, 3)},
                "Head": {"p": -40 + gnaw}, "Eyes": blink(t, .4),
                **{"Thigh." + s: {"p": -34} for s in "LR"}}

    def scold(t):
        flick = [22 * bump(t, a, a + .16) for a in (.02, .22, .42)]
        jerk = sum(flick)
        out = {"Tail%d" % (i + 1): {"p": jerk * (.35 + .28 * i)} for i in range(5)}
        return {**out, "Hips": {"p": -3 - jerk * .12}, "Chest": {"p": 6 + jerk * .1}, "Head": {"p": 5 - jerk * .25}}

    def bound(t):
        reach = wave(t)
        out = {"Hips": {"p": -13 * wave(t, 1, .08), "m": (0, 0, 24 * max(0, wave(t, 1, .12)) + 2)}, "Chest": {"p": 17 * wave(t, 1, .2)},
               "Head": {"p": -8 * wave(t, 1, .16)}}
        for s, lag in (("L", 0), ("R", .05)):
            out["Arm." + s] = {"p": 12 + 58 * wave(t, 1, lag)}
            out["Hand." + s] = {"p": -22 + 30 * wave(t, 1, lag + .1)}
            out["Thigh." + s] = {"p": 6 - 52 * wave(t, 1, lag)}
            out["Foot." + s] = {"p": -20 + 34 * wave(t, 1, lag + .3)}
        for i in range(5):
            out["Tail%d" % (i + 1)] = {"p": (10, 16, 20, 26, 22)[i] + 9 * wave(t, 1, -.12 * i)}
        return out

    c.clip("sit", 5.0, sit)
    c.clip("nibble", 3.0, nibble)
    c.clip("scold", 1.2, scold)
    c.clip("run", .4, bound)
    return c, markings


# ---------------------------------------------------------------- rabbit

def rabbit():
    brown, dark, pale = "a97a4b", "6f4a2b", "f4e6cc"
    c = Creature("Rabbit", .0014, 2.7, 23)
    c.stroke = (.5, 1.2, 1.0)
    c.bone("Root", (0, 0, 0), (0, 0, 20))
    c.bone("Hips", (-90, 0, 60), (-20, 0, 95), "Root")
    c.bone("Chest", (-20, 0, 95), (72, 0, 105), "Hips")
    c.bone("Head", (82, 0, 128), (150, 0, 150), "Chest")
    c.bone("Eyes", (122, 0, 174), (145, 0, 174), "Head")
    c.bone("Ear.L", (92, 14, 192), (58, 24, 258), "Head")
    c.bone("EarTip.L", (58, 24, 258), (26, 30, 316), "Ear.L")
    c.bone("Scut", (-120, 0, 45), (-150, 0, 50), "Hips")
    c.bone("Thigh.L", (-45, 42, 70), (-80, 46, 16), "Hips")
    c.bone("Foot.L", (-84, 46, 12), (18, 48, 10), "Thigh.L")
    c.bone("Arm.L", (58, 28, 88), (68, 30, 28), "Chest")
    c.bone("Hand.L", (68, 30, 26), (100, 31, 9), "Arm.L")
    c.ball("Hips", (-52, 0, 88), (76, 55, 74), brown, k=24)
    c.ball("Chest", (18, 0, 98), (60, 44, 52), brown, k=24)
    c.ball("Chest", (58, 0, 104), (38, 36, 46), brown, k=20)
    c.limb("Chest", (68, 0, 120), (100, 0, 146), 34, 32, brown, k=16)
    c.ball("Head", (114, 0, 162), (42, 34, 34), brown, k=12)
    c.ball("Head", (145, 0, 148), (22, 19, 17), pale, k=12)
    c.ball("Head", (134, 15, 144), (15, 12, 12), pale, k=10, both=True)
    c.ball("Head", (166, 0, 153), (5, 6.5, 4.5), "b9705c", k=2)
    c.limb("Ear.L", (92, 15, 188), (76, 20, 222), 12, 19, brown, k=9, wide=.62)
    c.limb("Ear.L", (76, 20, 222), (58, 25, 258), 19, 21, brown, k=12, wide=.62)
    c.limb("EarTip.L", (58, 25, 258), (28, 31, 314), 21, 7, brown, k=12, wide=.62)
    c.ball("Thigh.L", (-38, 42, 60), (58, 24, 52), brown, k=9)
    c.limb("Foot.L", (-86, 46, 12), (14, 49, 11), 13, 12, brown, k=9)
    c.limb("Arm.L", (56, 27, 86), (67, 30, 30), 21, 12, brown, k=9)
    c.limb("Hand.L", (67, 30, 26), (92, 31, 10), 12, 11, brown, k=9)
    c.ball("Scut", (-134, 0, 48), (26, 24, 27), "fff4e0", k=5)
    eyes(c, "Eyes", (124, 27, 174), 10.5)

    def markings(p, n, rgb):
        f, s, u = p.T
        under = soft(-n[:, 2] * .8 + n[:, 0] * .5, .1, .5) * (u < 128) * (u > 24) * (np.abs(s) < 36) * (f > -100)
        rgb = mix(rgb, pale, under * .95)
        back = soft(n[:, 2], .35, .9) * (f < 80) * (u > 95)
        rgb = mix(rgb, dark, back * .38)
        ear = soft(u, 196, 206)
        rgb = mix(rgb, "e59a86", ear * soft(n[:, 0] + .45 * n[:, 2], .3, .6) * .95)
        rgb = mix(rgb, dark, soft(u, 272, 312) * .6)
        ring = np.linalg.norm(p - np.stack([np.full(len(p), 124.), np.sign(s) * 27, np.full(len(p), 174.)], 1), axis=1)
        rgb = mix(rgb, pale, (1 - soft(ring, 13, 17)) * .85)
        return mix(rgb, "d9ab73", (1 - soft(u, 8, 26)) * .6)

    def ears(p, spread=0, tips=0):
        out = {}
        for s, k in (("L", 1), ("R", -1)):
            out["Ear." + s], out["EarTip." + s] = {"p": p, "r": spread * k}, {"p": tips}
        return out

    def graze(t):
        munch = 2.6 * wave(t, 10) * (.25 + .75 * (wave(t, 2, .1) > -.3))
        out = {**ears(54, 6, 10), "Hips": {"p": -7, "m": (0, 0, 5)}, "Chest": {"p": -13 + .8 * wave(t, 3)}, "Head": {"p": -46 + munch, "y": 9 * wave(t)},
               "Scut": {"p": 14 * bump(t, .6, .66)}, "Eyes": blink(t, .3, .8)}
        out["Ear.L"]["p"] -= 30 * bump(t, .45, .52)
        for s in "LR":
            out["Arm." + s], out["Hand." + s], out["Thigh." + s] = {"p": 62}, {"p": -42}, {"p": 7}
        return out

    def alert(t):
        rise = 1
        out = {**ears(-22, 3, -4), "Hips": {"p": 30 * rise, "m": (-10, 0, 4)}, "Chest": {"p": 26 + .9 * wave(t, 5)},
               "Head": {"p": -44 + .9 * wave(t, 14), "y": 24 * (ease(t, .2, .24) - ease(t, .5, .54)) - 24 * (ease(t, .6, .64) - ease(t, .9, .95))},
               "Eyes": blink(t, .55)}
        out["Ear.L"]["y"], out["Ear.R"]["y"] = 22 * wave(t, 1, .1), 16 * wave(t, 1, .4)
        for s in "LR":
            out["Arm." + s], out["Hand." + s], out["Thigh." + s] = {"p": -34}, {"p": -30}, {"p": -30}
        return out

    def hop(t):
        up = max(0, wave(t, 1, .1))
        out = {**ears(30 + 10 * wave(t, 1, -.1), 3, 12 + 10 * wave(t, 1, -.2)), "Hips": {"p": -15 * wave(t, 1, .1), "m": (0, 0, 40 * up + 3)},
               "Chest": {"p": 20 * wave(t, 1, .22)}, "Head": {"p": -10 * wave(t, 1, .16)}, "Scut": {"p": 22}}
        for s, lag in (("L", 0), ("R", .04)):
            out["Arm." + s] = {"p": 8 + 58 * wave(t, 1, lag)}
            out["Hand." + s] = {"p": -20 + 28 * wave(t, 1, lag + .1)}
            out["Thigh." + s] = {"p": 4 - 42 * wave(t, 1, lag)}
            out["Foot." + s] = {"p": -24 + 36 * wave(t, 1, lag + .3)}
        return out

    c.clip("graze", 5.0, graze)
    c.clip("alert", 4.0, alert)
    c.clip("hop", .42, hop)
    return c, markings


# ---------------------------------------------------------------- frog

def frog():
    green, pale, stripe, toe = "8fb322", "eef0b4", "4d2c1b", "e3b63f"
    c = Creature("Frog", .00105, 2.3, 31)
    c.stroke = (.6, 1, 1)
    c.bone("Root", (0, 0, 0), (0, 0, 15))
    c.bone("Body", (-70, 0, 55), (30, 0, 110), "Root")
    c.bone("Throat", (55, 0, 100), (85, 0, 100), "Body")
    c.bone("Head", (45, 0, 125), (120, 0, 138), "Body")
    c.bone("Eyes", (84, 0, 165), (105, 0, 165), "Head")
    c.bone("Thigh.L", (-72, 40, 48), (0, 74, 58), "Body")
    c.bone("Shin.L", (0, 74, 58), (-72, 78, 20), "Thigh.L")
    c.bone("Foot.L", (-72, 78, 16), (10, 92, 5), "Shin.L")
    c.bone("Arm.L", (42, 40, 88), (38, 62, 44), "Body")
    c.bone("Hand.L", (38, 62, 44), (74, 68, 8), "Arm.L")
    c.ball("Body", (-28, 0, 88), (86, 52, 50), green, pitch=30, k=20)
    c.ball("Body", (28, 0, 105), (50, 52, 48), green, k=20)
    c.ball("Throat", (58, 0, 104), (38, 38, 28), pale, k=16)
    c.ball("Head", (66, 0, 138), (54, 48, 31), green, pitch=6, k=16)
    c.ball("Head", (84, 32, 160), (21, 15, 19), green, k=8, both=True)
    c.limb("Thigh.L", (-68, 42, 48), (-2, 72, 56), 27, 18, green, k=9)
    c.limb("Shin.L", (-2, 76, 52), (-70, 78, 20), 16, 9, green, k=5)
    c.limb("Foot.L", (-72, 78, 11), (-20, 86, 7), 9, 6, green, k=6)
    for i, tip in enumerate([(18, 72, 5), (30, 92, 5), (14, 112, 5)]):
        c.limb("Foot.L", (-22, 86, 7), tip, 5.5, 3.6, toe, k=3)
        c.ball("Foot.L", tip, (7, 7, 5), toe, k=3)
    c.limb("Arm.L", (42, 40, 88), (38, 60, 46), 17, 12, green, k=9)
    c.limb("Hand.L", (38, 61, 44), (56, 66, 12), 11, 7, green, k=7)
    for tip in [(84, 50, 5), (92, 70, 5), (76, 90, 5)]:
        c.limb("Hand.L", (56, 66, 10), tip, 5.5, 3.4, toe, k=3)
        c.ball("Hand.L", tip, (6.5, 6.5, 5), toe, k=3)
    c.ball("Eyes", (87, 38, 163), (16, 11, 15), "eda51c", skin="eye", k=1, both=True)
    c.ball("Eyes", (90, 45, 163), (11, 5.5, 5), "17100c", skin="eye", k=.5, both=True)
    c.ball("Eyes", (95, 48, 168), (3.4, 3, 3.4), "fffdf4", skin="eye", k=.5, both=True)

    def markings(p, n, rgb):
        f, s, u = p.T
        trunk = (np.abs(s) < 56) * (f > -112) * (u > 40)
        rgb = mix(rgb, pale, soft(-n[:, 2], -.05, .35) * trunk * .95)
        line = 146 + (f - 85) * .5
        band = (1 - soft(np.abs(u - line), 8, 13)) * soft(np.abs(s), 22, 30) * (f < 118) * (f > -78) * (np.abs(n[:, 1]) > .3) * trunk
        rgb = mix(rgb, stripe, band * .95)
        edge = (1 - soft(np.abs(u - line - 16), 3, 6)) * soft(np.abs(s), 18, 28) * (f < 70) * (f > -78) * trunk
        rgb = mix(rgb, "d5dc6a", edge * .7)
        mouth = (1 - soft(np.abs(u - 127 - .06 * (f - 100)), 1.5, 3.4)) * (f > 66) * (n[:, 0] > -.2)
        return mix(rgb, "5b6b1c", mouth * .8)

    def sit(t):
        pulse = max(0, wave(t, 10)) * .10
        return {"Throat": {"z": 1 + pulse}, "Body": {"p": .8 * wave(t, 2)}, "Head": {"p": 3 * bump(t, .5, .8)}, "Eyes": blink(t, .2, .28, .7)}

    def croak(t):
        out = ease(t, .02, .14) * (1 - ease(t, .36, .48)) + ease(t, .52, .62) * (1 - ease(t, .84, .98))
        return {"Throat": {"z": 1 + .62 * out, "m": (5 * out, 0, -4 * out)}, "Body": {"p": 5 * out}, "Head": {"p": 5 * out}}

    def leap(t):
        push, fold = ease(t, .0, .22), ease(t, .62, 1.0)
        far = push * (1 - fold * .85)
        out = {"Body": {"p": 24 * push * (1 - ease(t, .4, .8)) - 26 * ease(t, .5, .85)}, "Eyes": blink(t, .8)}
        for s, k in (("L", 1), ("R", -1)):
            out["Thigh." + s] = {"p": -148 * far, "y": 14 * k * far}
            out["Shin." + s] = {"p": 146 * far}
            out["Foot." + s] = {"p": -166 * far}
            out["Arm." + s] = {"p": 60 * ease(t, .12, .4) * (1 - .3 * fold)}
            out["Hand." + s] = {"p": 24 * ease(t, .12, .4)}
        return out

    c.clip("sit", 4.0, sit)
    c.clip("croak", 1.4, croak)
    c.clip("leap", .7, leap)
    return c, markings


# ---------------------------------------------------------------- kingfisher

def kingfisher():
    teal, blue, orange, white, foot = "1b86a0", "2857a8", "ef8b1c", "fbf0da", "e0583a"
    c = Creature("Kingfisher", .00125, 2.0, 41)
    c.stroke = (.7, 1.1, .8)
    c.bone("Root", (0, 0, 0), (0, 0, 15))
    c.bone("Body", (-20, 0, 60), (30, 0, 115), "Root")
    c.bone("Head", (32, 0, 130), (80, 0, 158), "Body")
    c.bone("Eyes", (78, 0, 166), (95, 0, 166), "Head")
    c.bone("Tail", (-60, 0, 52), (-125, 0, 12), "Body")
    c.bone("Fold.L", (10, 40, 120), (-70, 36, 45), "Body")
    c.bone("Wing.L", (14, 22, 118), (14, 110, 118), "Body")
    c.bone("Tip.L", (14, 110, 118), (0, 205, 118), "Wing.L")
    c.bone("Legs", (12, 0, 28), (12, 0, 4), "Body")
    c.ball("Body", (4, 0, 82), (74, 45, 50), orange, pitch=44, k=18)
    c.ball("Body", (-14, 0, 88), (68, 40, 36), teal, pitch=44, k=16)
    c.limb("Body", (26, 0, 118), (46, 0, 145), 36, 36, orange, k=16)
    c.ball("Head", (52, 0, 160), (44, 39, 38), teal, k=12)
    for i, tip in enumerate([(-22, 0, 186), (-12, 0, 204), (-24, 0, 166)]):
        c.limb("Head", (28, 0, 176 - i * 4), tip, 17, 3, teal, k=9)
    c.limb("Head", (84, 0, 157), (190, 0, 151), 13, 1.6, "3b3440", k=4, wide=.8)
    c.limb("Tail", (-48, 0, 60), (-128, 0, 10), 21, 10, blue, k=14, wide=1.3)
    c.limb("Fold.L", (8, 33, 118), (-88, 26, 34), 25, 6, blue, k=5, wide=.62)
    c.limb("Legs", (8, 13, 34), (12, 15, 8), 6, 4.5, foot, k=5, both=True)
    for tip in [(34, 6, 5), (38, 16, 5), (32, 26, 5), (-10, 15, 5)]:
        c.limb("Legs", (12, 15, 6), tip, 5, 3, foot, k=3, both=True)
    eyes(c, "Eyes", (79, 30, 167), 9.5)
    # Seen from above the painted wing is 172 by 106; its root is at the picture's right edge.
    rows = []
    for v, f in ((1.0, 62), (.5, 4), (0.0, -54)):
        rows.append([((f, 18 + (1 - u) * 196, 118), (u, v)) for u in (1.0, .75, .5, .25, 0.0)])
    c.wing("Wing.L", [r[:3] for r in rows], OUT + "/kingfisher_wing.png")
    c.wing("Tip.L", [r[2:] for r in rows], OUT + "/kingfisher_wing.png")

    def markings(p, n, rgb):
        f, s, u = p.T
        head = u > 126
        side = np.abs(s)
        # Orange in front of the eye and behind it, then the white of its ear and its throat.
        rgb = mix(rgb, orange, head * (1 - soft(np.abs(u - 158), 9, 13)) * soft(side, 18, 24) * (f > 30) * (f < 92))
        rgb = mix(rgb, white, head * (1 - soft(np.abs(u - 142 - (30 - f) * .2), 8, 12)) * soft(side, 20, 26) * (f > -6) * (f < 40))
        rgb = mix(rgb, white, (1 - soft(np.abs(u - 133), 9, 14)) * soft(n[:, 0], .1, .5) * (f > 40) * (f < 88))
        rgb = mix(rgb, "42c4d4", soft(n[:, 2], .3, .9) * (f < 70) * soft(rgb[:, 2] - rgb[:, 0], .2, .5) * .45)
        return rgb

    folded = {"Wing.L": {"z": .01}, "Wing.R": {"z": .01}}
    flying = {"Fold.L": {"z": .3}, "Fold.R": {"z": .3}, "Legs": {"z": .25}}

    def perch(t):
        cock = 24 * (ease(t, .1, .13) - ease(t, .34, .37))
        turn = 34 * (ease(t, .4, .43) - ease(t, .62, .65)) - 30 * (ease(t, .7, .73) - ease(t, .93, .96))
        bob = bump(t, .22, .27) + bump(t, .28, .33)
        return {**folded, "Head": {"y": turn, "r": cock, "p": -14 * bump(t, .1, .36) + 7 * bob}, "Body": {"p": -7 * bob + .7 * wave(t, 5)},
                "Tail": {"p": -16 * bob}, "Eyes": blink(t, .05, .5)}

    def wings(t, up, down, beat=1):
        lift = (up + down) / 2 + (up - down) / 2 * wave(t, beat, .25)
        lag = 26 * wave(t, beat, .02)
        out = {}
        for s, k in (("L", 1), ("R", -1)):
            out["Wing." + s] = {"r": -k * lift, "p": 10 * wave(t, beat)}
            out["Tip." + s] = {"r": -k * lag}
        return out

    def fly(t):
        return {**flying, **wings(t, 62, -38), "Body": {"p": -42, "m": (0, 0, -5 * wave(t, 1, .25))}, "Head": {"p": 38}, "Tail": {"p": 9 + 5 * wave(t)}}

    def dive(t):
        out = {**flying, "Body": {"p": -84}, "Head": {"p": 4}, "Tail": {"p": 4}}
        for s, k in (("L", 1), ("R", -1)):
            out["Wing." + s] = {"y": 52 * k, "r": -16 * k + 2 * wave(t, 2)}
            out["Tip." + s] = {"y": 22 * k}
        return out

    c.clip("perch", 6.0, perch)
    c.clip("fly", .2, fly)
    c.clip("dive", .4, dive)
    return c, markings


# ---------------------------------------------------------------- hermit crab

def crab():
    red, deep, cream, rust = "e2603a", "b8401f", "f2dfb6", "b9623a"
    c = Creature("HermitCrab", .00085, 2.6, 53)
    c.bone("Root", (0, 0, 0), (0, 0, 20))
    c.bone("Shell", (20, 0, 90), (-70, 0, 90), "Root")
    c.bone("Body", (30, 0, 55), (85, 0, 60), "Root")
    c.bone("Eye.L", (82, 13, 72), (100, 16, 128), "Body")
    c.bone("Claw.L", (74, 28, 52), (112, 44, 36), "Body")
    c.bone("Pincer.L", (112, 44, 36), (160, 44, 18), "Claw.L")
    c.bone("LegA.L", (66, 34, 50), (112, 104, 2), "Body")
    c.bone("LegB.L", (44, 38, 48), (58, 116, 2), "Body")
    c.bone("LegC.L", (22, 36, 46), (4, 108, 2), "Body")
    # One tube wound round and shrinking as it goes: two bands of cream to one of rust.
    for i in range(78):
        turn, left = i * .30 + .6, math.exp(-i * .031)
        big, out = 58 * left, 45 * left
        c.ball("Shell", (8 - 128 * (1 - left), math.cos(turn) * out * .75 + 6 * (1 - left), 92 - 30 * (1 - left) + math.sin(turn) * out),
               (big * .74, big * .8, big * .8), rust if i % 5 < 2 else cream, k=3, skin="shell")
    c.ball("Body", (56, 0, 56), (44, 36, 30), red, k=12)
    c.ball("Body", (84, 0, 62), (20, 24, 20), red, k=12)
    c.limb("Eye.L", (84, 13, 72), (102, 17, 122), 6, 4.6, red, k=5)
    c.limb("Claw.L", (74, 28, 52), (112, 45, 38), 12, 12, red, k=7)
    c.ball("Pincer.L", (126, 46, 32), (28, 17, 23), red, pitch=-18, k=8)
    c.limb("Pincer.L", (140, 52, 32), (168, 42, 14), 11, 3, "f08a4a", k=5)
    c.limb("Pincer.L", (134, 36, 22), (158, 32, 8), 8, 2.5, "f08a4a", k=4)
    for bone, root, knee, tip in (("LegA.L", (66, 34, 50), (100, 78, 56), (122, 104, 2)), ("LegB.L", (44, 38, 48), (56, 86, 58), (64, 116, 2)),
                                  ("LegC.L", (22, 36, 46), (10, 80, 54), (0, 108, 2))):
        c.limb(bone, root, knee, 10, 9, red, k=6)
        c.limb(bone, knee, tip, 9, 2.4, "ec7a44", k=5)
    c.ball("Eye.L", (104, 18, 128), (9.5, 8, 11), "17100c", skin="eye", k=1)
    c.ball("Eye.L", (109, 22, 133), (3, 3, 3), "fffdf4", skin="eye", k=.5)

    def markings(p, n, rgb):
        rgb = mix(rgb, deep, soft(-n[:, 2], .1, .8) * .5)
        return mix(rgb, "f7a066", soft(n[:, 2], .6, 1.0) * .35)

    def legs(t, swing, lift):
        out = {}
        for s, k, off in (("L", 1, 0), ("R", -1, .5)):
            for i, leg in enumerate("ABC"):
                at = off + i * .33
                out["Leg%s.%s" % (leg, s)] = {"y": -k * swing * wave(t, 1, at), "r": -k * lift * max(0, wave(t, 1, at + .25))}
        return out

    def stalks(t, a=1.0):
        return {"Eye.L": {"p": a * 14 * wave(t, 1, .2), "r": a * 8 * wave(t, 2)}, "Eye.R": {"p": a * 14 * wave(t, 1, .55), "r": a * 8 * wave(t, 2, .4)}}

    def walk(t):
        return {**legs(t, 24, 20), **stalks(t, .5), "Shell": {"r": 5 * wave(t), "p": 3 * wave(t, 2), "m": (0, 0, 3 * abs(wave(t)))},
                "Body": {"m": (0, 0, 2 * wave(t, 2))}, "Claw.L": {"p": 6 * wave(t)}, "Claw.R": {"p": -6 * wave(t)}}

    def idle(t):
        lift = bump(t, .3, .7)
        return {**stalks(t), "Claw.L": {"p": 58 * lift, "y": 10 * lift}, "Pincer.L": {"p": 26 * lift + 14 * lift * wave(t, 6)},
                "Claw.R": {"p": 6 * wave(t, 2)}, "Body": {"p": 7 * lift}}

    def tucked(k):
        out = {"Shell": {"m": (0, 0, -34 * k), "p": 9 * k}, "Body": {"m": (-74 * k, 0, 4 * k), "z": 1 - .52 * k}}
        for s, side in (("L", 1), ("R", -1)):
            out["Eye." + s] = {"p": 70 * k}
            out["Claw." + s] = {"y": -30 * side * k}
            for leg in "ABC":
                out["Leg%s.%s" % (leg, s)] = {"y": -40 * side * k, "r": side * -30 * k}
        return out

    def hide(t):
        out = tucked(ease(t, 0, .55))
        out["Shell"]["r"] = 9 * wave(t, 2) * (1 - t) * ease(t, .3, .6)
        return out

    def peek(t):
        out = tucked(1 - .42 * bump(t, .1, .5) - ease(t, .62, 1))
        for s, k in (("L", 1), ("R", -1)):
            out["Eye." + s]["y"] = 28 * wave(t, 3) * bump(t, .15, .5) * k
        return out

    c.clip("walk", .55, walk)
    c.clip("idle", 4.0, idle)
    c.clip("hide", .5, hide)
    c.clip("peek", 2.6, peek)
    return c, markings


# ---------------------------------------------------------------- dragonfly and butterfly

def dragonfly():
    blue, dark = "2f7fdc", "1f3f94"
    c = Creature("Dragonfly", .0010, 1.7, 61)
    c.bone("Root", (0, 0, 0), (0, 0, 15))
    c.bone("Body", (0, 0, 0), (30, 0, 0), "Root")
    c.bone("Head", (30, 0, 2), (55, 0, 2), "Body")
    line = [(-14, 0, 0), (-70, 0, -2), (-130, 0, -3), (-192, 0, -2)]
    for i in range(3):
        c.bone("Tail%d" % (i + 1), line[i], line[i + 1], "Tail%d" % i if i else "Body")
        for j in range(3):
            a, b = np.array(line[i]) * (1 - j / 3) + np.array(line[i + 1]) * j / 3, np.array(line[i]) * (1 - (j + .8) / 3) + np.array(line[i + 1]) * (j + .8) / 3
            c.limb("Tail%d" % (i + 1), a, b, 8.4 - i, 8 - i, blue if j % 3 else dark, k=1.6)
    c.ball("Body", (8, 0, 3), (24, 16, 18), blue, k=5)
    c.ball("Body", (28, 0, 2), (14, 12, 14), dark, k=5)
    c.ball("Head", (46, 0, 3), (12, 14, 13), dark, k=4)
    c.ball("Head", (50, 13, 5), (14, 13, 16), "4fb0f4", skin="eye", k=1, both=True)
    c.ball("Head", (57, 19, 12), (4, 4, 4), "f4ffff", skin="eye", k=.5, both=True)
    for f in (14, 24, 32):
        c.limb("Body", (f, 7, -10), (f + 6, 18, -28), 2.2, 1.8, "1c2240", k=2, both=True)
        c.limb("Body", (f + 6, 18, -28), (f + 2, 22, -48), 1.8, 1.2, "1c2240", k=2, both=True)
    # The picture is 165 by 120, its root at the right; the fore wing is the top of it.
    for bone, low, high in (("Fore.L", .52, 1.0), ("Hind.L", 0.0, .52)):
        c.bone(bone, (18 if low else 4, 8, 14), (18 if low else 4, 160, 14), "Body")
        rows = [[(((v - .52) * 120 + 12, 6 + (1 - u) * 165, 14), (u, v)) for u in (1.0, .5, 0.0)] for v in (high, low)]
        c.wing(bone, rows, OUT + "/dragonfly_wing.png")

    def beat(t, up, down, turns):
        out = {}
        for s, k in (("L", 1), ("R", -1)):
            out["Fore." + s] = {"r": -k * ((up + down) / 2 + (up - down) / 2 * wave(t, turns))}
            out["Hind." + s] = {"r": -k * ((up + down) / 2 + (up - down) / 2 * wave(t, turns, .4))}
        return out

    def hover(t):
        return {**beat(t, 30, -16, 8), "Body": {"p": 7 + 2 * wave(t), "m": (0, 0, 3 * wave(t, 1, .2))},
                **{"Tail%d" % i: {"p": 2.5 * wave(t, 1, -.12 * i) - 2} for i in (1, 2, 3)}, "Head": {"r": 14 * wave(t)}}

    def rest(t):
        return {**beat(t, 9, 5, 2), "Body": {"p": 9}, "Head": {"r": 20 * wave(t)}, "Tail1": {"p": 4 + 2 * wave(t, 2)}}

    c.clip("fly", .5, hover)
    c.clip("rest", 3.0, rest)
    return c, None


def butterfly():
    brown = "6b4630"
    c = Creature("Butterfly", .00085, 1.5, 71)
    c.stroke = (1, 1, 1)
    c.bone("Root", (0, 0, 0), (0, 0, 15))
    c.bone("Body", (-40, 0, 0), (30, 0, 6), "Root")
    c.ball("Body", (14, 0, 4), (24, 11, 12), brown, k=6)
    c.ball("Body", (42, 0, 6), (12, 11, 11), brown, k=5)
    c.limb("Body", (4, 0, 2), (-72, 0, -5), 9, 4, "8a5c3c", k=6)
    c.limb("Body", (48, 5, 12), (92, 30, 34), 1.7, 1.5, "4a2f22", k=2, both=True)
    c.ball("Body", (93, 31, 35), (5, 4, 4), "4a2f22", k=2, both=True)
    for f in (4, 14, 24):
        c.limb("Body", (f, 6, -5), (f - 4, 18, -34), 1.7, 1.3, "4a2f22", k=2, both=True)
    c.ball("Body", (47, 8, 9), (5.5, 5, 6), "17100c", skin="eye", k=1, both=True)
    # 176 by 204, its root at the right and a little above the middle.
    c.bone("Wing.L", (12, 5, 10), (12, 150, 10), "Body")
    rows = [[(((v - .56) * 204 + 10, 4 + (1 - u) * 172, 10), (u, v)) for u in (1.0, .5, 0.0)] for v in (1.0, .5, 0.0)]
    c.wing("Wing.L", rows, OUT + "/butterfly_wing.png")

    def flap(t):
        lift = 28 + 50 * wave(t, 1, .25)
        return {"Wing.L": {"r": -lift, "p": 10 * wave(t)}, "Wing.R": {"r": lift, "p": 10 * wave(t)},
                "Body": {"p": 18 + 7 * wave(t, 1, .1), "m": (0, 0, -12 * wave(t, 1, .25))}}

    def rest(t):
        lift = 76 - 46 * bump(t, .1, .5) - 58 * bump(t, .55, .95)
        return {"Wing.L": {"r": -lift}, "Wing.R": {"r": lift}, "Body": {"p": 6}}

    c.clip("fly", .22, flap)
    c.clip("rest", 4.0, rest)
    return c, None


KINDS = dict(squirrel=squirrel, rabbit=rabbit, frog=frog, kingfisher=kingfisher, crab=crab, dragonfly=dragonfly, butterfly=butterfly)
for name, make in KINDS.items():
    if ONLY and name not in ONLY:
        continue
    creature, colouring = make()
    creature.build(colouring)
    creature.save(HERE + "/%s.blend" % name, OUT + "/%s.glb" % name)
    print("BUILT", name)
