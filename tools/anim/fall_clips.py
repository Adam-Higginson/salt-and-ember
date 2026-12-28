"""How a twin goes down when their hearts run out (#1006): struck, the knees give, a hand goes out and the
elbow folds under them, and they come to rest on their side with an arm under their head.

    blender -b --factory-startup --python tools/anim/fall_clips.py -- OUT [CLIP ...]

Also `Hit_Chest`, a blow that knocks them back and leaves them on their feet, and `Drop_Down`, falling off something high: the arms wheel and the legs tread, round and round until
there is ground, and `Land_Crouch`, which takes the drop on both feet, down into a crouch and up again.
And `Ledge_Low`, `Ledge_Mid` and `Ledge_High`, getting up onto something.

Go_Down is made to what is seen of it: the fog starts closing 0.75 s after the blow (GameOver.fall_seconds) and has
closed by 1.6 s, so they are on their knees by 0.45 and lying down by 1.1. Everything is said in the body's
space at the start: +x their left, -y in front of them, +z up, in metres and degrees. A hand is where its wrist
is, which way its fingers point and which way its palm faces; a foot is where its ankle is and which way it points.
"""
import math
import os
import sys

import bpy
from mathutils import Quaternion, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import climb_clips as C  # noqa: E402
import grave_clips as G  # noqa: E402
import lost_ship_clips as L  # noqa: E402

FLAT_L, FLAT_R = (0.13, -0.8, -0.55), (-0.13, -0.8, -0.55)
START = dict(la=(0.205, -0.045, 0.76), lf=(0.10, -0.25, -1), lb=(-1, 0, -0.1), le=(0.6, 1, -0.4),
             ra=(-0.205, -0.045, 0.76), rf=(-0.10, -0.25, -1), rb=(1, 0, -0.1), re=(-0.6, 1, -0.4),
             lt=(0.10, 0.0, 0.121), lo=FLAT_L, rt=(-0.10, 0.0, 0.121), ro=FLAT_R,
             bend=2, lean=0, twist=0, tip=0, roll=0, yaw=0, nod=2, turn=0, loll=0, hips=(0, 0, -0.012))
# How far each part is behind the keys, in seconds: the hips drop first and the head and the arms are left behind.
LATE = dict(hips=-.02, nod=.05, turn=.05, loll=.05, bend=.02, la=.03, lf=.05, lb=.05)

# How far off the floor the middle of a knee is when it's resting on it.
KNEE = 0.045

CLIPS = {"Go_Down": [
    (0.0, dict(START)),
    # The blow: the middle goes back and everything else is left where it was.
    (0.10, dict(hips=(0.0, 0.07, -0.05), bend=22, tip=4, nod=-4, twist=-8,
                la=(0.24, -0.22, 0.78), ra=(-0.25, -0.20, 0.80))),
    # The knees give.
    (0.26, dict(hips=(0.0, -0.05, -0.17), bend=20, tip=2, nod=14, twist=-3,
                la=(0.27, -0.16, 0.70), lf=(0.3, -0.6, -0.7), ra=(-0.27, -0.14, 0.70), rf=(-0.3, -0.6, -0.7),
                lt=(0.10, -0.02, 0.145), lo=(0.10, -0.68, -0.72), rt=(-0.10, -0.03, 0.150), ro=(-0.10, -0.62, -0.78))),
    # Down on them.
    (0.44, dict(hips=(-0.005, -0.27, -0.36), bend=10, tip=-2, nod=6,
                la=(0.28, -0.30, 0.52), lf=(0.3, -0.5, -0.8), ra=(-0.28, -0.30, 0.50), rf=(-0.3, -0.5, -0.8),
                lt=(0.10, -0.045, 0.162), lo=(0.08, -0.38, -0.92), rt=(-0.10, -0.045, 0.162), ro=(-0.08, -0.38, -0.92))),
    # The jolt goes up them, and what's left goes out of them.
    (0.56, dict(hips=(-0.015, -0.24, -0.395), bend=30, tip=8, nod=30, lean=-3, roll=-3,
                la=(0.25, -0.36, 0.34), ra=(-0.27, -0.42, 0.36), rf=(-0.2, -0.9, -0.4), rb=(0.5, -0.4, -0.75))),
    # Over they go, and a hand goes out.
    (0.72, dict(hips=(-0.03, -0.30, -0.41), bend=26, tip=34, nod=2, lean=-4, roll=-12, turn=10,
                la=(0.20, -0.56, 0.26), lf=(0.1, -0.8, -0.6), ra=(-0.24, -0.72, 0.10), rf=(-0.2, -1, 0.1), rb=(0, 0, -1),
                lt=(0.10, -0.045, 0.162), lo=(0.07, -0.18, -0.98), rt=(-0.10, -0.04, 0.16), ro=(-0.07, -0.05, -1))),
    (0.82, dict(hips=(-0.04, -0.35, -0.47), bend=20, tip=52, nod=-6, roll=-22, turn=16,
                la=(0.22, -0.72, 0.16), ra=(-0.22, -0.80, 0.035), re=(-1, 0.4, 0.3),
                lt=(0.10, -0.03, 0.155), lo=(0.06, 0.10, -1), rt=(-0.10, -0.02, 0.145), ro=(-0.06, 0.30, -0.95))),
    # The elbow folds, the shoulder comes down and the hand slides out ahead.
    (1.00, dict(hips=(-0.04, -0.42, -0.62), bend=14, tip=76, nod=6, roll=-48, turn=6, loll=-4,
                la=(0.26, -0.74, 0.06), lf=(0.3, -0.9, -0.1), lb=(0, 0, -1),
                ra=(-0.13, -1.03, 0.035), rf=(0.1, -1, 0.0), rb=(0.3, 0, -1), re=(-1, 0.2, 0.2),
                lt=(0.14, -0.10, 0.13), lo=(0.1, 0.45, -0.88),
                rt=(-0.02, -0.04, 0.09), ro=(0.0, 0.72, -0.68))),
    (1.14, dict(hips=(-0.03, -0.44, -0.665), bend=20, tip=86, nod=8, roll=-58, turn=0, loll=4,
                la=(0.27, -0.72, 0.035), ra=(-0.07, -1.06, 0.035), rf=(0.25, -1, 0.0),
                lt=(0.16, -0.10, 0.10), lo=(0.35, 0.80, -0.35), rt=(0.03, -0.04, 0.055), ro=(0.25, 0.9, -0.15))),
    # A breath out, and the last of it settles.
    (1.32, dict(hips=(-0.025, -0.44, -0.675), bend=24, nod=13, roll=-61, loll=6,
                la=(0.28, -0.70, 0.035), lt=(0.17, -0.10, 0.095), rt=(0.04, -0.04, 0.055))),
    (1.7, dict(bend=25, nod=15, roll=-62, loll=5))]}

# One round of the arms and legs, in seconds, and how it goes: out for balance, the two arms never level,
# the legs feeling for the ground, the eyes on where they'll come down.
ROUND = 0.6
CLIPS["Drop_Down"] = []
for step in range(3 * 8 + 1):
    turn = step / 8 * 2 * math.pi
    s, c, s2, c2 = math.sin(turn), math.cos(turn), math.sin(turn + 2.5), math.cos(turn + 2.5)
    CLIPS["Drop_Down"].append((step / 8 * ROUND, dict(
        START, hips=(0.006 * s, 0.0, 0.02), bend=10, tip=-5 + 3 * c, nod=24, twist=7 * s, lean=4 * c, turn=-5 * s,
        la=(0.325 + 0.02 * c, -0.03 - 0.10 * c, 1.12 + 0.11 * s), lf=(0.8, -0.35, 0.55 + 0.3 * s), lb=(0.45, -0.5, -0.8),
        le=(0.3, 0.8, -0.7),
        ra=(-0.325 - 0.02 * c2, -0.05 - 0.09 * c2, 1.02 + 0.10 * s2), rf=(-0.8, -0.35, 0.45 + 0.3 * s2),
        rb=(-0.45, -0.5, -0.8), re=(-0.3, 0.8, -0.7),
        lt=(0.135, -0.13 - 0.12 * c, 0.27 + 0.075 * s), lo=(0.2, -0.76, -0.55 - 0.2 * c),
        rt=(-0.125, -0.06 + 0.12 * c, 0.235 - 0.075 * s), ro=(-0.2, -0.72, -0.62 + 0.2 * c))))

CLIPS["Land_Crouch"] = [
    (0.0, dict(START, hips=(0, 0, -0.05), bend=12, tip=4, nod=16,
               la=(0.32, -0.10, 1.02), lf=(0.8, -0.45, 0.1), lb=(0.1, -0.35, -1), le=(0.6, 1, -0.4),
               ra=(-0.32, -0.10, 0.96), rf=(-0.8, -0.45, 0.1), rb=(-0.1, -0.35, -1), re=(-0.6, 1, -0.4),
               lt=(0.12, -0.105, 0.121), rt=(-0.115, 0.075, 0.128), ro=(-0.13, -0.76, -0.60))),
    # The legs take it, one a moment before the other; the arms are still up in the air.
    (0.08, dict(hips=(0.004, 0.045, -0.22), bend=26, tip=8, nod=8, lean=2, la=(0.335, -0.13, 0.86),
                ra=(-0.335, -0.10, 0.82), rt=(-0.115, 0.075, 0.142), ro=(-0.12, -0.62, -0.74))),
    # As low as they go,
    (0.18, dict(hips=(0.004, 0.05, -0.34), bend=38, tip=12, nod=-2, lean=1, la=(0.335, -0.27, 0.60),
                lf=(0.6, -0.7, -0.35), ra=(-0.335, -0.14, 0.62), rf=(-0.65, -0.65, -0.35),
                rt=(-0.115, 0.075, 0.158), ro=(-0.11, -0.50, -0.84))),
    # and the arms arrive after them.
    (0.27, dict(hips=(0, 0.045, -0.33), bend=40, nod=-12, lean=0, la=(0.33, -0.31, 0.46), lf=(0.5, -0.75, -0.45),
                ra=(-0.32, -0.16, 0.52), rf=(-0.5, -0.7, -0.5))),
    # Up through the knees, the back after them and the head last.
    (0.45, dict(hips=(0, 0.01, -0.13), bend=22, tip=6, nod=-4, la=(0.28, -0.16, 0.62), lf=(0.25, -0.5, -0.8),
                lb=(-0.7, 0, -0.6), ra=(-0.27, -0.12, 0.68), rf=(-0.25, -0.5, -0.85),
                rb=(0.7, 0, -0.6), rt=(-0.115, 0.075, 0.132), ro=(-0.13, -0.74, -0.62))),
    (0.60, dict(hips=(0, 0, -0.04), bend=8, tip=1, nod=0, la=(0.235, -0.10, 0.705), ra=(-0.235, -0.08, 0.715))),
    (0.76, dict(START, lb=(-0.8, 0, -0.5), rb=(0.8, 0, -0.5), lt=(0.12, -0.105, 0.121), rt=(-0.115, 0.075, 0.121)))]
# Struck in the middle. The game throws the body back a metre and a half in a third of a second, fast at first, and
# holds the clip under the hips: a boot that stays where it lands comes forward under them here. The middle goes
# first and the head and arms are left behind; one boot flies back to catch them, the other is dragged after it.
CLIPS["Hit_Chest"] = [
    (0.0, dict(START, lt=(0.12, -0.105, 0.121), rt=(-0.115, 0.075, 0.121))),
    (0.05, dict(hips=(0, 0.03, -0.05), bend=26, tip=6, nod=-14, twist=-8,
                la=(0.24, -0.34, 0.80), lf=(0.1, -0.7, -0.7), ra=(-0.26, -0.30, 0.75), rf=(-0.1, -0.7, -0.75),
                lt=(0.12, -0.26, 0.15), lo=(0.13, -0.9, 0.05), rt=(-0.12, 0.02, 0.18), ro=(-0.13, -0.62, -0.75))),
    (0.12, dict(hips=(0, 0.02, -0.10), bend=36, tip=18, nod=0, twist=-10,
                la=(0.29, -0.40, 0.79), lf=(0.15, -1, -0.25), ra=(-0.32, -0.34, 0.72), rf=(-0.15, -1, -0.35),
                lt=(0.125, -0.29, 0.17), lo=(0.13, -0.92, 0.12), rt=(-0.13, 0.33, 0.20), ro=(-0.13, -0.60, -0.78))),
    # Caught, on the ball of that boot; the head comes down after the rest and the arms go out.
    (0.18, dict(hips=(0, 0, -0.17), bend=36, tip=22, nod=14, lean=-3, la=(0.33, -0.38, 0.77), lf=(0.25, -0.92, -0.25),
                ra=(-0.36, -0.30, 0.70), rf=(-0.25, -0.92, -0.35), lt=(0.125, -0.25, 0.135), lo=(0.13, -0.86, -0.25),
                rt=(-0.13, 0.36, 0.165), ro=(-0.13, -0.60, -0.78))),
    (0.25, dict(hips=(0, 0, -0.18), bend=32, tip=18, nod=14, la=(0.34, -0.31, 0.74), lf=(0.35, -0.8, -0.45),
                ra=(-0.36, -0.22, 0.69), rf=(-0.35, -0.8, -0.5), lt=(0.12, -0.19, 0.121), lo=FLAT_L,
                rt=(-0.125, 0.17, 0.140), ro=(-0.13, -0.68, -0.68))),
    (0.35, dict(hips=(0, 0, -0.14), bend=24, tip=11, nod=10, lean=-1, twist=-4, la=(0.33, -0.22, 0.66), lf=(0.4, -0.6, -0.7),
                ra=(-0.34, -0.14, 0.65), rf=(-0.4, -0.6, -0.7), lt=(0.12, -0.115, 0.121),
                rt=(-0.115, 0.080, 0.122), ro=FLAT_R)),
    # A breath, and up.
    (0.54, dict(hips=(0, 0, -0.045), bend=9, tip=2, nod=4, lean=0, twist=-1, la=(0.245, -0.10, 0.66), ra=(-0.245, -0.08, 0.66),
                lb=(-0.8, 0, -0.5), rb=(0.8, 0, -0.5))),
    (0.72, dict(START, la=(0.205, -0.045, 0.69), ra=(-0.205, -0.045, 0.69), hips=(0, 0, -0.035), lb=(-0.9, 0, -0.3), rb=(0.9, 0, -0.3),
                lt=(0.12, -0.105, 0.112), rt=(-0.115, 0.075, 0.112)))]
# Up onto a ledge, for each height in metres of the game's that one is made for. The game lifts the body and then
# carries it over (Player3D._mantle_step), so what a hand or a boot is on is said where it is in the world and
# taken from that. The model makes up what the ledge is over or under (CharacterModel.CLIMBS).
LEDGES = {"Ledge_Low": 0.42, "Ledge_Mid": 0.72, "Ledge_High": 1.0}
LIFTED, ACROSS, CLEAR, EDGE = 0.34, 0.96, 0.08, 0.41


HIPS = G.BONES["Hips"][1][2]


def climb(rise):
    """The keys of a climb onto a ledge that high: a step up if it is low, hands and then a boot if not."""
    def ease(a, b, x):
        x = max(0.0, min(1.0, (x - a) / (b - a)))
        return x * x * (3 - 2 * x)

    def lifted(t):
        """Where the game has the body: how far up and how far on."""
        fallen = CLEAR * ease(LIFTED, LIFTED + 0.025, t)
        return (rise + CLEAR) * ease(0, 0.56, t / LIFTED) - fallen, ACROSS * ease(0.47, 1, t / LIFTED)

    # Everything here is said in the world, in the game's metres: across, how far on, how high.
    left, right, flat = 0.105, -0.075, 0.121
    step, end, hands = EDGE + 0.06, ACROSS + 0.105, rise > 0.6
    toe, stand = (-0.13, -0.45, -0.9), HIPS - 0.012
    first = dict(START, hips=(0, 0.0, stand), lt=(0.12, left, flat), rt=(-0.115, right, flat),
                 la=(0.205, 0.045, 0.69), ra=(-0.205, 0.045, 0.69))
    keys = [(0.0, first)]
    if hands:
        def palms(high=0.035, far=EDGE + 0.06):
            return dict(la=(0.18, far, rise + high), lf=(-0.15, -1, -0.05), lb=(0, 0, -1), le=(1, 0.6, 0.2),
                        ra=(-0.18, far, rise + high), rf=(0.15, -1, -0.05), rb=(0, 0, -1), re=(-1, 0.6, 0.2))
        keys += [
            # Down into it, hands up on to the edge.
            (0.05, dict(palms(0.05), hips=(0, 0.02, stand - 0.04), bend=14, tip=8, nod=-10,
                        lt=(0.10, left, flat), rt=(-0.10, right, flat + 0.03), ro=toe)),
            # Off the ground; the arms take it and a knee comes up.
            (0.10, dict(palms(), hips=(0, 0.02, max(stand - 0.03, rise + 0.02)), bend=20, tip=18, nod=-8,
                        lt=(0.10, left - 0.06, flat + rise * 0.16), lo=(0.13, -0.3, -0.95),
                        rt=(-0.11, 0.08, rise - 0.46), ro=(-0.13, -0.75, -0.65))),
            (0.15, dict(palms(), hips=(0, 0.12, max(stand + 0.02, rise + 0.26)), bend=30, tip=36, nod=-12,
                        lt=(0.09, -0.04, rise - 0.36), lo=(0.13, 0.0, -1),
                        rt=(-0.11, 0.32, rise + 0.06), ro=(-0.13, -0.85, -0.5))),
            # A boot up beside them, and the hands peel off, fingertips last.
            (0.20, dict(palms(0.07), lf=(-0.10, -0.8, -0.6), rf=(0.10, -0.8, -0.6), lb=(-0.3, 0.3, -0.7), rb=(0.3, 0.3, -0.7),
                        hips=(0, 0.28, rise + 0.44), bend=32, tip=40, nod=-10,
                        lt=(0.09, 0.08, rise - 0.08), lo=(0.13, 0.1, -1),
                        rt=(-0.11, step, rise + flat), ro=FLAT_R)),
            # Over it, and the other one through.
            (0.24, dict(la=(0.23, 0.58, rise + 0.24), lf=(0.0, -0.5, -0.9), lb=(-0.7, 0.2, -0.4),
                        ra=(-0.23, 0.60, rise + 0.26), rf=(0.0, -0.5, -0.9), rb=(0.7, 0.2, -0.4),
                        hips=(0, 0.47, rise + 0.55), bend=26, tip=28, nod=-4,
                        lt=(0.10, 0.36, rise + 0.10), lo=(0.13, -0.2, -0.97), rt=(-0.11, step, rise + flat)))]
    else:
        keys += [
            (0.05, dict(hips=(0, 0.03, stand - 0.05), bend=10, tip=8, nod=-4, la=(0.22, 0.12, 0.77), ra=(-0.23, -0.02, 0.73),
                        lt=(0.10, left, flat), rt=(-0.10, 0.02, flat + 0.12), ro=(-0.13, -0.7, -0.7))),
            # A boot goes up on it, and the other one pushes.
            (0.10, dict(hips=(0, 0.10, stand + rise * 0.05), bend=14, tip=14, nod=-2,
                        la=(0.23, 0.28, 0.90), lf=(0.05, -0.8, -0.6), ra=(-0.26, -0.02, 0.77), rf=(-0.1, -0.1, -1),
                        lt=(0.10, left, flat), rt=(-0.11, EDGE - 0.10, rise + flat + 0.05), ro=(-0.13, -0.9, -0.35))),
            (0.14, dict(hips=(0, 0.20, stand + rise * 0.30), bend=18, tip=18, nod=-2,
                        la=(0.24, 0.40, 0.95 + rise * 0.3), ra=(-0.27, 0.02, 0.76 + rise * 0.3),
                        lt=(0.10, left, flat + 0.10), lo=(0.13, -0.35, -0.94),
                        rt=(-0.11, step, rise + flat), ro=FLAT_R)),
            (0.20, dict(hips=(0, 0.38, stand + rise * 0.76), bend=16, tip=16, nod=0,
                        la=(0.23, 0.52, 0.84 + rise * 0.8), ra=(-0.26, 0.28, 0.74 + rise * 0.8),
                        lt=(0.10, 0.24, rise + 0.08), lo=(0.13, 0.05, -1), rt=(-0.11, step, rise + flat)))]
    down = dict(lf=(0.10, -0.35, -1), lb=(-1, 0, -0.1), le=(0.6, 1, -0.4),
                rf=(-0.10, -0.35, -1), rb=(1, 0, -0.1), re=(-0.6, 1, -0.4))
    stood = [(name, (at[0], at[1] + ACROSS, at[2] + rise)) for name, at in first.items() if name in ("la", "ra", "lt", "rt", "hips")]
    keys += [
        (0.28, dict(down, hips=(0, 0.70, stand + rise - 0.12), bend=16, tip=14, nod=2,
                    la=(0.25, 0.66, rise + 0.66), ra=(-0.25, 0.82, rise + 0.68),
                    lt=(0.10, 0.84, rise + flat + 0.05), lo=(0.13, -0.85, -0.4),
                    rt=(-0.11, step + 0.01, rise + flat + 0.03), ro=(-0.13, -0.55, -0.83))),
        (LIFTED, dict(hips=(0, 0.92, stand + rise - 0.08), bend=9, tip=5, nod=4,
                      la=(0.23, 0.92, rise + 0.62), ra=(-0.23, 1.02, rise + 0.63),
                      lt=(0.10, end, rise + flat), lo=FLAT_L,
                      rt=(-0.11, step + 0.08, rise + flat + 0.08), ro=(-0.13, -0.3, -0.95))),
        # The other one comes in, and up.
        (0.42, dict(hips=(0, 0.955, stand + rise - 0.045), bend=6, tip=2, nod=4,
                    la=(0.215, 0.97, rise + 0.66), ra=(-0.215, 1.0, rise + 0.66),
                    rt=(-0.10, 0.78, rise + flat + 0.05), ro=(-0.13, -0.65, -0.75))),
        (0.50, dict(stood, hips=(0, ACROSS, stand + rise - 0.015), bend=3, tip=0, nod=3, ro=FLAT_R)),
        (0.62, dict(first, **dict(stood)))]
    whole, full = {}, []
    for at, change in keys:
        whole = dict(whole, **change)
        full.append((at, whole))
    # Every frame of it, taken from where the game has the body by then.
    said = []
    for frame in range(round(full[-1][0] * 60) + 1):
        t, now = frame / 60, {}
        up, over = lifted(t)
        for name, value in full[0][1].items():
            many = isinstance(value, tuple)
            got = C.along([(at,) + (tuple(p[name]) if many else (p[name],)) for at, p in full], t)
            now[name] = tuple(got) if many else got[0]
        for name in ("la", "ra", "lt", "rt", "hips"):
            x, far, high = now[name]
            now[name] = (x, over - far, high - up - (HIPS if name == "hips" else 0.0))
        said.append((t, now))
    return said


CLIPS.update({name: climb(rise) for name, rise in LEDGES.items()})
# These go round: only the middle one of the three is kept, so the end runs into the start.
ROUNDS = {"Drop_Down": ROUND}


def above_ground(body, side, ankle, pole, floor=0.0):
    """How far a knee has to go round the leg to keep it out of the floor, in radians."""
    way, hips = G.solve(dict(G.REST, **body))
    top = C.places(way, hips)[side + "UpLeg"]
    long = [(Vector(G.BONES[side + n][2]) - Vector(G.BONES[side + n][1])).length for n in ("UpLeg", "Leg")]
    along = (ankle - top).normalized()

    def knee(angle):
        thigh, _ = C.bent(top, ankle, long[0], long[1], Quaternion(along, angle) @ pole)
        return top + thigh.normalized() * long[0]

    # Always the way the body is rolling, or it changes its mind halfway over.
    up = 1 if knee(0.05).x > knee(-0.05).x else -1
    angle = 0.0
    while knee(up * angle).z < floor + KNEE and angle < math.pi / 2:
        angle += 0.01
    return up * angle


def eased(wanted):
    """The knees' turns, frame by frame, begun early enough to be there in time and with no jerk."""
    most = [max(wanted[max(0, i - 4):i + 5], key=abs) for i in range(len(wanted))]
    weights = [math.exp(-(k / 2.5) ** 2) for k in range(-5, 6)]
    last = len(most) - 1
    return [sum(w * most[min(last, max(0, i + k - 5))] for k, w in enumerate(weights)) / sum(weights)
            for i in range(len(most))]


def in_reach(root, goal, long):
    """A goal no further than a limb goes, slowing as it gets there: one that is locked straight snaps when it bends."""
    line, easy = goal - root, long * 0.88
    if line.length <= easy:
        return goal
    return root + line.normalized() * (easy + (long * 0.985 - easy) * (1 - math.exp((easy - line.length) / (long * 0.985 - easy))))


def pose_at(keys, t, turned=None, rounds=None, floor=0.0):
    """A pose at a moment; without rounds, how far each knee would have to go round instead."""
    full, whole = [], {}
    for at, change in keys:
        whole = dict(whole, **change)
        full.append((at, whole))
    said = {}
    for name, first in full[0][1].items():
        many = isinstance(first, tuple)
        line = [(at,) + (tuple(p[name]) if many else (p[name],)) for at, p in full]
        behind = (LATE.get(name, 0.0) if floor == 0 else 0.0) * min(1.0, t / .15, (full[-1][0] - t) / .15)
        got = C.along(line, max(0.0, t - behind))
        said[name] = got if many else got[0]
    # Nothing goes into the ground.
    for limb, least in (("la", .033), ("ra", .033), ("lt", .05), ("rt", .05)):
        said[limb] = (said[limb][0], said[limb][1], max(floor + least, said[limb][2]))
    goals = {limb: Vector(said[limb]) for limb in ("la", "ra", "lt", "rt")}
    poles = {"la": Vector(said["le"]), "ra": Vector(said["re"])}
    body = {k: said[k] for k in ("bend", "lean", "twist", "tip", "roll", "yaw", "nod", "turn", "loll")}
    # The knees point the way the hips do, all the way over.
    facing = G.solve(dict(G.REST, **body))[0]["Hips"]
    poles.update(lt=facing @ Vector((0.4, -1, 0.1)), rt=facing @ Vector((-0.4, -1, 0.1)))
    if floor < 0:
        # Folded over an edge the hips face the ground, and a knee still comes up in front.
        poles.update(lt=Vector((0.25, -1, 0.5)), rt=Vector((-0.25, -1, 0.5)))
        at = C.places(*G.solve(dict(G.REST, **dict(body, hips=said["hips"]))))
        for limb, goal in goals.items():
            long = sum((Vector(G.BONES[n][2]) - Vector(G.BONES[n][1])).length for n in C.CHAINS[limb][:2])
            # Standing at either end is as it is everywhere else in the game.
            goals[limb] = goal.lerp(in_reach(at[C.CHAINS[limb][0]], goal, long),
                                    min(1.0, C.smooth(t / 0.07), C.smooth((full[-1][0] - t) / 0.2)))
    whole, needed = dict(body, hips=said["hips"]), {}
    for leg, side in (("lt", "Left"), ("rt", "Right")):
        if rounds is None:
            needed[leg] = above_ground(whole, side, goals[leg], poles[leg], floor)
        else:
            top = C.places(*G.solve(dict(G.REST, **whole)))[side + "UpLeg"]
            poles[leg] = Quaternion((goals[leg] - top).normalized(), rounds[leg]) @ poles[leg]
    if rounds is None:
        return needed
    pose = C.reach(whole, goals, poles)
    pose["held"] = L.lying(1, said["lf"], said["lb"])
    pose["held_right"] = L.lying(-1, said["rf"], said["rb"])
    pose["turned"] = turned
    way, _ = G.solve(dict(pose, turned=dict(turned)))
    hips = way["Hips"].inverted()
    for side in "lr":
        pose[side + "o"] = tuple(hips @ Vector(said[side + "o"]).normalized())
    return pose


def make(name, out):
    keys, straight = CLIPS[name], dict(G.BONES)
    L.true_joints()
    rig = G.build_rig()
    rig.animation_data_create()
    rig.animation_data.action = bpy.data.actions.new(name)
    lasts, begins, turned = ROUNDS.get(name, keys[-1][0]), ROUNDS.get(name, 0.0), {}
    length = round(lasts * G.FPS)
    times = [begins + min(frame / G.FPS, lasts) for frame in range(length + 1)]
    # There is no floor to keep out of beside a ledge.
    floor = -9.0 if name in LEDGES else 0.0
    wanted = [pose_at(keys, t, floor=floor) for t in times]
    legs = {leg: eased([each[leg] for each in wanted]) for leg in ("lt", "rt")}
    for frame, t in enumerate(times):
        # Halfway up a ledge the floor is not where the body thinks it is.
        settled = max(1.0 - C.smooth(t / 0.12), C.smooth((t - 0.25) / 0.13)) if name in LEDGES else True
        G.key(rig, frame, pose_at(keys, t, turned, {leg: legs[leg][frame] for leg in legs}, floor), settled=settled)
    for bone in rig.pose.bones:
        if "last" in bone:
            del bone["last"]
    scene = bpy.context.scene
    scene.frame_start, scene.frame_end = 0, length
    path = os.path.join(out, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_animations=True,
                              export_frame_range=True, export_force_sampling=True,
                              export_animation_mode="ACTIONS", export_yup=True)
    G.BONES.update(straight)
    print("CLIP", name, length, "frames", path)


if __name__ == "__main__":
    words = sys.argv[sys.argv.index("--") + 1:]
    folder = os.path.abspath(words[0])
    os.makedirs(folder, exist_ok=True)
    for each in words[1:] or CLIPS:
        make(each, folder)
