"""The Hollow's attacks, animated in Blender.

hollow_moves.blend is the source: open it, pick an action on the Hollow armature and move
the c_ bones (hands, elbows, feet, knees) or the hip, chest, head and fingers. Then

    blender -b tools/anim/hollow/hollow_moves.blend --python tools/anim/hollow/hollow_moves.py \
        -- export hollow/hollow_moves.glb

writes what the game plays. The game draws the body itself, from where each bone is
(hollow/hollow.gd), so the plain limbs in the file are only there to animate against.

    blender -b --python tools/anim/hollow/hollow_moves.py -- make [--again]

made the file in the first place, from the key poses below. It won't write over the .blend
without --again, which throws away anything changed in it by hand. To put in a clip that has
been written below since, and touch nothing else:

    blender -b tools/anim/hollow/hollow_moves.blend --python tools/anim/hollow/hollow_moves.py \
        -- add CLIP ...

    blender -b tools/anim/hollow/hollow_moves.blend --python tools/anim/hollow/hollow_moves.py \
        -- sheet OUT_FOLDER [CLIP ...]

draws each clip as a row of pictures.

    blender -b tools/anim/hollow/hollow_moves.blend --python tools/anim/hollow/hollow_moves.py \
        -- steady CLIP ... [--to=OTHER.blend]

keeps the elbows from jumping. An arm that comes over the top passes straight through the way its
elbow is asked to point, and there the elbow changes sides in one frame, by two metres (#1006).
This swings it round over several frames, and keys the elbow on each. Places here are in the game's space: x its right, y up,
-z the way it faces; metres.
"""
import math
import os
import sys

import bpy
from mathutils import Euler, Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
BLEND = os.path.join(HERE, "hollow_moves.blend")
PARTS = os.path.normpath(os.path.join(HERE, "../../../hollow/hollow.glb"))
FPS = 30
SIDES = (("L", -1.0), ("R", 1.0))
FINGERS = range(5)
# An elbow that goes further round the arm than this in a frame has jumped, and how smooth it is made.
STEADY_OVER = math.radians(60)
STEADY_ROUNDS = 12


def B(x, y, z):
    """The game's space to Blender's."""
    return Vector((x, -z, y))


def step(a, b, x):
    x = min(max((x - a) / (b - a), 0.0), 1.0)
    return x * x * (3.0 - 2.0 * x)


# ---- The stance it fights from: the same one hollow.gd draws, unfolded and still. ----
HIP = (0.0, 0.45, 0.19)
CHEST = (0.0, 0.85, -0.35)
HEAD = (0.0, 0.93, -0.71)
ARM = 1.32
PITCH = 1.89    # of the hands: how far the fingers point down from straight up


def hand_at(s):
    return (s * (1.09 + s * 0.088), 0.18, -0.83 - s * 0.21)


def shoulder_at(s):
    return (s * 0.22, 0.85, -0.31)


def elbow_at(s):
    a, w = Vector(shoulder_at(s)), Vector(hand_at(s))
    axis = (w - a).normalized()
    pole = Vector((s * 0.41, 1.65, -0.6))
    pole = (pole - axis * pole.dot(axis)).normalized()
    return tuple((a + w) / 2 + pole * math.sqrt(ARM ** 2 - (a - w).length_squared / 4))


def ankle_at(s):
    return (s * 0.265, 0.075, 0.13)


def knee_at(s):
    return tuple(Vector(ankle_at(s)).lerp(Vector(HIP), 0.51) + Vector((s * 0.175, 0, -0.33)))


def finger_at(s, i):
    """The root, two knuckles, pad and claw tip of a planted finger."""
    forward = Vector((0, math.cos(PITCH), -math.sin(PITCH)))
    up = Vector((0, math.sin(PITCH), math.cos(PITCH)))
    across = Vector((s, 0, 0))
    fan = i - 2.0
    size = 1.0 - 0.069 * fan * fan
    root = Vector(hand_at(s)) + forward * 0.208 + across * fan * 0.065 - forward * fan * fan * 0.019
    ray = Matrix.Rotation(-s * fan * 0.45, 3, up) @ forward
    knuckle = root + ray * 0.165 * size + up * 0.076
    joint = knuckle + ray * 0.158 * size - up * 0.044
    pad = joint + ray * 0.126 * size - up * 0.072
    joint.y, pad.y = 0.088 + 0.013 * size, 0.026
    return [root, knuckle, joint, pad, pad + Vector((ray.x, max(ray.y, -0.24), ray.z)) * 0.063], up


# ---- The clips. ----
# Each control has its own keys: (frame, value). Hands, elbows and feet are places; `turn` is
# degrees of pitch, yaw and roll on top of the stance; `curl` closes the fingers, 1 a fist,
# below nothing stretched back. `strike` is the frame the blow lands, `open` the first frame it
# is spent; from there to the end is as long as the game's opening, and the last frames get up.
def still(s):
    return hand_at(s)


L, R = hand_at(-1.0), hand_at(1.0)
CLIPS = {
    # One arm goes up, hangs there, and comes down on you.
    "Reach": {
        "strike": 36, "open": 44, "end": 84,
        "hip": [(0, HIP), (8, (0.02, 0.42, 0.24)), (24, (0.0, 0.62, 0.3)), (32, (0.0, 0.64, 0.34)),
                (36, (0.0, 0.42, 0.0)), (46, (0.0, 0.36, 0.02)), (72, (0.0, 0.38, 0.04)), (84, HIP)],
        "chest": [(0, CHEST), (8, (0.05, 0.76, -0.3)), (23, (-0.14, 1.16, -0.02)),
                  (32, (-0.17, 1.2, 0.04)), (36, (0.08, 0.7, -0.78)), (39, (0.09, 0.58, -0.82)),
                  (46, (0.08, 0.63, -0.78)), (58, (0.07, 0.57, -0.77)), (70, (0.06, 0.63, -0.74)),
                  (84, CHEST)],
        "head": [(0, HEAD), (9, (0.05, 0.8, -0.7)), (24, (-0.14, 1.33, -0.34)),
                 (33, (-0.18, 1.38, -0.3)), (37, (0.02, 0.86, -1.16)), (41, (-0.02, 0.56, -1.2)),
                 (48, (-0.02, 0.66, -1.17)), (60, (-0.02, 0.58, -1.17)), (71, (-0.01, 0.66, -1.12)),
                 (84, HEAD)],
        "head_turn": [(0, (0, 0, 0)), (9, (8, 0, -6)), (24, (-6, 4, 24)), (33, (-8, 5, 30)),
                      (37, (22, 0, 4)), (41, (30, -4, -32)), (60, (34, -4, -38)), (72, (24, 0, -26)),
                      (84, (0, 0, 0))],
        "hand.R": [(0, R), (7, (1.24, 0.13, -0.96)), (15, (1.3, 1.25, -0.72)), (23, (0.8, 2.3, -0.12)),
                   (32, (0.72, 2.42, 0.08)), (34, (0.6, 2.05, -0.75)), (36, (0.3, 0.2, -1.72)),
                   (39, (0.28, 0.13, -1.7)), (56, (0.29, 0.15, -1.68)), (72, (0.32, 0.14, -1.66)),
                   (78, (0.8, 0.42, -1.4)), (84, R)],
        "hand_turn.R": [(0, (0, 0, 0)), (15, (30, 0, 10)), (23, (-62, 0, 12)), (32, (-78, 0, 14)),
                        (34, (-50, 0, 6)), (36, (4, 8, 0)), (72, (2, 8, 0)), (78, (24, 4, 0)), (84, (0, 0, 0))],
        "curl.R": [(0, 0), (14, 0.7), (24, 0.35), (32, -0.25), (35, -0.4), (37, 0.0), (56, 0.1),
                   (72, 0.0), (77, 0.6), (84, 0)],
        "hand.L": [(0, L), (24, (-1.05, 0.18, -0.55)), (36, (-1.08, 0.18, -0.6)), (84, L)],
        "curl.L": [(0, 0), (20, 0.3), (32, 0.35), (37, -0.1), (60, 0.1), (84, 0)],
    },
    # The other arm drags out behind, and comes round flat.
    "Sweep": {
        "strike": 37, "open": 46, "end": 86,
        "hip": [(0, HIP), (8, (0.06, 0.45, 0.22)), (24, (0.1, 0.56, 0.24)), (33, (0.12, 0.58, 0.26)), (38, (0.0, 0.38, 0.02)),
                (44, (-0.1, 0.38, 0.02)), (74, (-0.08, 0.38, 0.04)), (86, HIP)],
        "chest": [(0, CHEST), (8, (0.06, 0.92, -0.3)), (24, (0.02, 1.06, -0.1)), (33, (-0.02, 1.1, -0.04)),
                  (37, (0.02, 0.68, -0.6)), (42, (-0.22, 0.6, -0.66)), (50, (-0.17, 0.64, -0.64)),
                  (62, (-0.18, 0.57, -0.64)), (74, (-0.14, 0.64, -0.6)), (86, CHEST)],
        "head": [(0, HEAD), (8, (0.02, 1.02, -0.68)), (24, (-0.12, 1.26, -0.46)), (33, (-0.18, 1.32, -0.4)), (38, (0.08, 0.74, -1.02)),
                 (44, (-0.18, 0.56, -1.12)), (52, (-0.12, 0.66, -1.1)), (63, (-0.13, 0.57, -1.1)),
                 (74, (-0.1, 0.66, -1.04)), (86, HEAD)],
        "head_turn": [(0, (0, 0, 0)), (24, (4, 22, -26)), (33, (6, 28, -36)), (38, (14, 0, 0)),
                      (45, (28, -14, 38)), (63, (32, -12, 42)), (74, (22, -6, 26)), (86, (0, 0, 0))],
        "hand.L": [(0, L), (6, (-1.35, 0.6, -0.55)), (14, (-1.95, 1.3, -0.1)), (24, (-2.05, 1.6, 0.3)),
                   (33, (-2.0, 1.66, 0.5)), (35, (-2.0, 1.05, -0.5)), (37, (-1.0, 0.4, -1.66)), (39, (0.35, 0.36, -1.98)),
                   (42, (1.3, 0.28, -1.5)), (47, (1.42, 0.17, -1.2)), (74, (1.36, 0.17, -1.24)),
                   (80, (0.1, 0.5, -1.25)), (86, L)],
        "hand_turn.L": [(0, (0, 0, 0)), (24, (6, 110, 0)), (33, (4, 125, 0)), (35, (0, 80, -20)),
                        (37, (0, 20, -40)), (39, (0, -30, -40)), (42, (0, -62, -16)), (47, (0, -66, 0)),
                        (74, (0, -62, 0)), (80, (20, -20, 0)), (86, (0, 0, 0))],
        "curl.L": [(0, 0), (12, 0.5), (24, -0.1), (33, -0.35), (39, -0.3), (44, 0.5), (60, 0.62),
                   (74, 0.4), (86, 0)],
        "elbow.L": [(0, None), (24, (-1.1, 2.7, 0.9)), (33, (-1.0, 2.7, 1.1)), (37, (-1.9, 1.3, -0.9)),
                    (40, (-0.6, 1.9, -1.5)), (47, (0.3, 2.0, -1.0)), (74, (0.3, 2.0, -1.0)), (86, None)],
        "hand.R": [(0, R), (24, (1.3, 0.18, -0.9)), (37, (1.3, 0.18, -0.8)), (46, (1.22, 0.18, -0.62)),
                   (74, (1.22, 0.18, -0.62)), (86, R)],
        "curl.R": [(0, 0), (24, 0.3), (37, 0.1), (50, 0.2), (86, 0)],
    },
    # It stands right up, both arms over it, and brings them down through the water.
    "Slam": {
        "strike": 44, "open": 52, "end": 106,
        "hip": [(0, HIP), (9, (0, 0.36, 0.22)), (28, (0, 0.8, 0.12)), (39, (0, 0.84, 0.14)),
                (44, (0, 0.44, -0.05)), (54, (0, 0.36, -0.04)), (90, (0, 0.38, 0.02)), (106, HIP)],
        "chest": [(0, CHEST), (9, (0, 0.66, -0.34)), (28, (0, 1.5, 0.0)), (39, (0, 1.58, 0.1)),
                  (44, (0, 0.74, -0.7)), (47, (0, 0.52, -0.74)), (56, (0, 0.6, -0.72)),
                  (68, (0.05, 0.72, -0.56)), (74, (0, 0.55, -0.7)), (86, (-0.05, 0.74, -0.52)),
                  (92, (0, 0.62, -0.62)), (106, CHEST)],
        "head": [(0, HEAD), (10, (0, 0.68, -0.72)), (29, (0, 1.86, -0.2)), (39, (0, 1.95, -0.08)),
                 (45, (0, 0.9, -1.08)), (49, (0, 0.5, -1.14)), (58, (0, 0.62, -1.1)),
                 (69, (0.06, 0.74, -0.96)), (76, (0, 0.54, -1.1)), (87, (-0.06, 0.76, -0.92)),
                 (94, (0, 0.64, -1.0)), (106, HEAD)],
        "head_turn": [(0, (0, 0, 0)), (10, (16, 0, 0)), (29, (-14, 0, 8)), (39, (-24, 0, 12)),
                      (45, (24, 0, 0)), (50, (36, 0, -18)), (69, (6, 10, -34)), (76, (34, 0, -20)),
                      (87, (6, -10, 30)), (94, (24, 0, 10)), (106, (0, 0, 0))],
        "hand.R": [(0, R), (8, (1.12, 0.14, -0.9)), (18, (1.45, 1.6, -0.55)), (28, (1.2, 2.45, -0.1)),
                   (39, (1.12, 2.62, 0.1)), (42, (0.75, 2.2, -1.1)), (44, (0.5, 0.1, -1.55)),
                   (48, (0.5, -0.04, -1.55)), (66, (0.52, 0.0, -1.5)), (74, (0.5, -0.04, -1.54)),
                   (92, (0.52, 0.0, -1.5)), (99, (0.95, 0.5, -1.25)), (106, R)],
        "hand.L": [(0, L), (9, (-0.95, 0.14, -0.6)), (20, (-1.45, 1.5, -0.5)), (30, (-1.2, 2.38, -0.1)),
                   (39, (-1.12, 2.56, 0.1)), (42, (-0.75, 2.15, -1.1)), (44, (-0.46, 0.1, -1.5)),
                   (48, (-0.46, -0.04, -1.5)), (84, (-0.48, 0.0, -1.46)), (91, (-0.9, 0.5, -1.1)),
                   (100, L), (106, L)],
        "hand_turn.R": [(0, (0, 0, 0)), (18, (20, 0, 0)), (28, (-70, 0, 0)), (39, (-86, 0, 0)),
                        (44, (4, 0, 0)), (92, (4, 0, 0)), (99, (24, 0, 0)), (106, (0, 0, 0))],
        "hand_turn.L": [(0, (0, 0, 0)), (20, (20, 0, 0)), (30, (-70, 0, 0)), (39, (-86, 0, 0)),
                        (44, (4, 0, 0)), (84, (4, 0, 0)), (91, (24, 0, 0)), (100, (0, 0, 0))],
        "curl.R": [(0, 0), (18, 0.75), (30, 0.2), (39, -0.35), (45, 0.05), (92, 0.05), (99, 0.7), (106, 0)],
        "curl.L": [(0, 0), (20, 0.75), (32, 0.2), (39, -0.35), (45, 0.05), (84, 0.05), (91, 0.7), (100, 0)],
        "elbow.R": [(0, None), (28, (1.9, 1.7, 0.9)), (39, (1.9, 1.7, 1.0)), (44, (1.7, 1.7, -0.5)),
                    (92, (1.7, 1.7, -0.4)), (106, None)],
        "elbow.L": [(0, None), (30, (-1.9, 1.7, 0.9)), (39, (-1.9, 1.7, 1.0)), (44, (-1.7, 1.7, -0.5)),
                    (84, (-1.7, 1.7, -0.4)), (100, None)],
    },
    # It goes flat on the water with its elbows up, and springs.
    "Pounce": {
        "strike": 34, "open": 50, "end": 92,
        "hip": [(0, HIP), (16, (0, 0.3, 0.42)), (30, (0, 0.26, 0.52)), (34, (0, 0.5, 0.3)),
                (41, (0, 0.74, 0.25)), (48, (0, 0.24, 0.3)), (54, (0, 0.27, 0.3)), (78, (0, 0.28, 0.28)), (92, HIP)],
        "chest": [(0, CHEST), (16, (0, 0.46, 0.02)), (30, (0, 0.38, 0.14)), (34, (0, 0.72, -0.4)),
                  (41, (0, 0.98, -0.56)), (47, (0, 0.36, -0.62)), (52, (0, 0.44, -0.6)),
                  (64, (0, 0.36, -0.6)), (77, (0, 0.45, -0.56)), (92, CHEST)],
        "head": [(0, HEAD), (17, (0, 0.5, -0.38)), (30, (0, 0.4, -0.27)), (35, (0, 0.78, -0.86)),
                 (41, (0, 1.05, -1.02)), (48, (0.04, 0.42, -1.04)), (54, (0.05, 0.5, -1.02)),
                 (65, (0.05, 0.42, -1.02)), (78, (0.03, 0.52, -0.98)), (92, HEAD)],
        "head_turn": [(0, (0, 0, 0)), (17, (-6, 0, 20)), (24, (-8, 0, 34)), (30, (-10, 0, -30)),
                      (35, (-6, 0, 0)), (41, (10, 0, 0)), (49, (34, 0, 44)), (66, (36, 0, 48)),
                      (78, (22, 0, 28)), (92, (0, 0, 0))],
        "hand.R": [(0, R), (14, (1.0, 0.18, -0.5)), (30, (0.92, 0.18, -0.36)), (34, (0.8, 0.7, -1.3)),
                   (40, (0.6, 0.95, -2.0)), (47, (0.72, 0.16, -1.9)), (54, (0.86, 0.15, -1.85)),
                   (78, (0.9, 0.16, -1.7)), (92, R)],
        "hand.L": [(0, L), (16, (-0.95, 0.18, -0.42)), (30, (-0.9, 0.18, -0.32)), (34, (-0.8, 0.75, -1.25)),
                   (40, (-0.6, 1.0, -2.0)), (47, (-0.8, 0.16, -1.8)), (54, (-1.0, 0.15, -1.7)),
                   (78, (-1.0, 0.16, -1.5)), (92, L)],
        "hand_turn.R": [(0, (0, 0, 0)), (30, (0, 0, 0)), (35, (-46, 0, 0)), (40, (-40, 0, 0)),
                        (47, (0, 10, 0)), (78, (0, 10, 0)), (92, (0, 0, 0))],
        "hand_turn.L": [(0, (0, 0, 0)), (30, (0, 0, 0)), (35, (-46, 0, 0)), (40, (-40, 0, 0)),
                        (47, (0, 24, 0)), (78, (0, 24, 0)), (92, (0, 0, 0))],
        "curl.R": [(0, 0), (20, 0.4), (30, 0.55), (35, -0.4), (42, -0.35), (48, 0.2), (66, 0.35), (92, 0)],
        "curl.L": [(0, 0), (22, 0.4), (30, 0.55), (35, -0.4), (42, -0.35), (48, 0.2), (68, 0.4), (92, 0)],
        "elbow.R": [(0, None), (18, (1.5, 2.4, 0.3)), (30, (1.4, 2.6, 0.4)), (40, (1.9, 1.2, -0.6)),
                    (50, (2.2, 1.0, -0.5)), (78, (2.0, 1.4, -0.5)), (92, None)],
        "elbow.L": [(0, None), (18, (-1.5, 2.4, 0.3)), (30, (-1.4, 2.6, 0.4)), (40, (-1.9, 1.2, -0.6)),
                    (50, (-2.2, 1.0, -0.5)), (78, (-2.0, 1.4, -0.5)), (92, None)],
        "foot.R": [(0, None), (30, (0.3, 0.075, 0.42)), (36, (0.26, 0.3, 0.75)), (41, (0.22, 0.42, 0.85)),
                   (48, (0.34, 0.08, 0.72)), (78, (0.32, 0.075, 0.5)), (92, None)],
        "foot.L": [(0, None), (30, (-0.3, 0.075, 0.42)), (36, (-0.26, 0.26, 0.78)), (41, (-0.22, 0.38, 0.9)),
                   (48, (-0.36, 0.08, 0.8)), (78, (-0.32, 0.075, 0.5)), (92, None)],
    },
    # Its blow turned: thrown up and back, then down on one arm with its face hanging.
    "Stagger": {
        "strike": 0, "open": 0, "end": 48,
        "hip": [(0, (0, 0.5, 0.05)), (5, (0, 0.62, 0.4)), (15, (0, 0.38, 0.32)), (38, (0, 0.38, 0.26)), (48, HIP)],
        "chest": [(0, (0.05, 0.86, -0.5)), (4, (0.1, 1.3, 0.12)), (9, (0.14, 1.24, 0.18)),
                  (16, (-0.16, 0.6, -0.32)), (22, (-0.14, 0.67, -0.34)), (31, (-0.15, 0.6, -0.36)),
                  (39, (-0.1, 0.68, -0.36)), (48, CHEST)],
        "head": [(0, (0.03, 1.0, -0.85)), (4, (0.18, 1.62, 0.0)), (10, (0.2, 1.5, 0.02)),
                 (18, (-0.18, 0.55, -0.78)), (24, (-0.15, 0.66, -0.8)), (32, (-0.16, 0.57, -0.8)),
                 (40, (-0.1, 0.68, -0.76)), (48, HEAD)],
        "head_turn": [(0, (0, 0, 0)), (4, (-46, 30, 26)), (10, (-34, 24, 34)), (18, (36, 0, -44)),
                      (32, (34, 0, -48)), (40, (22, 0, -28)), (48, (0, 0, 0))],
        "hand.R": [(0, (0.6, 0.9, -1.4)), (4, (1.6, 2.1, -0.1)), (10, (1.8, 1.8, 0.35)),
                   (17, (1.62, 0.16, 0.05)), (38, (1.55, 0.17, -0.1)), (43, (1.4, 0.4, -0.6)), (48, R)],
        "hand.L": [(0, L), (5, (-1.4, 1.1, -0.2)), (12, (-1.25, 0.18, -0.72)), (38, (-1.2, 0.18, -0.72)), (48, L)],
        "hand_turn.R": [(0, (-20, 0, 0)), (4, (-95, 0, 20)), (10, (-60, 0, 20)), (17, (0, -70, 0)),
                        (38, (0, -64, 0)), (48, (0, 0, 0))],
        "hand_turn.L": [(0, (0, 0, 0)), (5, (-50, 0, 0)), (12, (0, 8, 0)), (38, (0, 8, 0)), (48, (0, 0, 0))],
        "curl.R": [(0, -0.2), (4, -0.5), (11, 0.6), (18, 0.45), (38, 0.5), (48, 0)],
        "curl.L": [(0, 0), (5, -0.4), (13, 0.2), (38, 0.25), (48, 0)],
        "elbow.R": [(0, (1.7, 1.8, -0.4)), (6, (1.9, 1.2, 0.9)), (17, (1.7, 1.7, 0.5)), (38, (1.7, 1.7, 0.2)), (48, None)],
    },
    # Turned perfectly: it goes over backwards at the shoulders and comes down on its face.
    "Felled": {
        "strike": 0, "open": 0, "end": 90,
        "hip": [(0, (0, 0.5, 0.05)), (5, (0, 0.74, 0.42)), (12, (0, 0.6, 0.36)), (18, (0, 0.24, 0.22)),
                (72, (0, 0.25, 0.22)), (90, HIP)],
        "chest": [(0, (0.05, 0.86, -0.5)), (5, (0.12, 1.48, 0.3)), (12, (0.05, 1.42, 0.2)),
                  (19, (0, 0.3, -0.5)), (23, (0, 0.38, -0.49)), (28, (0, 0.31, -0.5)), (46, (0, 0.35, -0.5)),
                  (70, (0, 0.32, -0.5)), (80, (0, 0.62, -0.42)), (90, CHEST)],
        "head": [(0, (0.03, 1.0, -0.85)), (5, (0.24, 1.84, 0.24)), (12, (0.1, 1.7, 0.1)),
                 (19, (0.02, 0.3, -0.93)), (23, (0.03, 0.42, -0.92)), (28, (0.03, 0.34, -0.93)),
                 (46, (0.05, 0.37, -0.93)), (70, (0.03, 0.34, -0.92)), (81, (0, 0.6, -0.8)), (90, HEAD)],
        "head_turn": [(0, (0, 0, 0)), (5, (-62, 20, 10)), (12, (-40, 10, 0)), (19, (40, 0, 34)),
                      (28, (38, 0, 52)), (46, (36, 6, 46)), (70, (38, 0, 52)), (81, (18, 0, 20)), (90, (0, 0, 0))],
        "hand.R": [(0, (0.6, 0.9, -1.4)), (5, (1.5, 2.6, 0.3)), (12, (1.7, 2.2, 0.0)), (19, (1.75, 0.15, -1.2)),
                   (44, (1.75, 0.15, -1.2)), (48, (1.7, 0.2, -1.12)), (52, (1.72, 0.15, -1.18)),
                   (70, (1.7, 0.15, -1.15)), (78, (1.3, 0.3, -1.0)), (90, R)],
        "hand.L": [(0, L), (6, (-1.6, 2.3, 0.2)), (13, (-1.8, 1.9, 0.0)), (20, (-1.9, 0.15, -0.75)),
                   (58, (-1.9, 0.15, -0.75)), (62, (-1.84, 0.2, -0.7)), (66, (-1.86, 0.15, -0.74)),
                   (72, (-1.8, 0.15, -0.7)), (82, (-1.2, 0.3, -0.7)), (90, L)],
        "hand_turn.R": [(0, (-20, 0, 0)), (5, (-95, 0, 20)), (12, (-70, 0, 0)), (19, (0, -30, 0)),
                        (70, (0, -30, 0)), (90, (0, 0, 0))],
        "hand_turn.L": [(0, (0, 0, 0)), (6, (-95, 0, -20)), (13, (-70, 0, 0)), (20, (0, 46, 0)),
                        (72, (0, 46, 0)), (90, (0, 0, 0))],
        "curl.R": [(0, -0.2), (5, -0.5), (20, 0.3), (44, 0.35), (48, 0.75), (53, 0.3), (70, 0.35), (90, 0)],
        "curl.L": [(0, 0), (6, -0.5), (21, 0.3), (58, 0.35), (62, 0.75), (67, 0.3), (74, 0.35), (90, 0)],
        "elbow.R": [(0, None), (6, (1.9, 1.4, 1.0)), (19, (2.0, 1.2, -0.2)), (70, (2.0, 1.2, -0.2)), (90, None)],
        "elbow.L": [(0, None), (7, (-1.9, 1.4, 1.0)), (20, (-2.0, 1.2, 0.0)), (72, (-2.0, 1.2, 0.0)), (90, None)],
    },
    # At Nell's door, its head already right round and looking at you. The head stays where it is
    # and the body goes round underneath, the arms over the top, down on to its hands to scream.
    # It faces you from the first frame: its hands start behind it, on the door.
    "Snap": {
        "strike": 0, "open": 0, "end": 36,
        "hip": [(0, (0, 0.8, 0)), (7, (0, 0.86, 0.04)), (14, (0, 0.46, 0.22)), (27, (0, 0.5, 0.24)), (36, HIP)],
        "chest": [(0, (0, 1.42, 0)), (7, (0.05, 1.52, -0.06)), (14, (0, 0.92, -0.34)), (18, (0, 1.08, -0.28)),
                  (27, (0, 1.12, -0.26)), (36, CHEST)],
        "head": [(0, (0, 1.64, 0.17)), (8, (0, 1.65, 0.14)), (15, (0, 1.08, -0.86)), (19, (0, 1.24, -0.92)),
                 (28, (0, 1.26, -0.94)), (36, HEAD)],
        "head_turn": [(0, (0, 0, 24)), (9, (0, 0, 24)), (15, (-10, 0, -12)), (17, (-20, 7, 14)), (19, (-22, -7, -16)),
                      (21, (-20, 6, 12)), (23, (-22, -6, -18)), (25, (-20, 7, 10)), (28, (-18, 0, -14)), (36, (0, 0, 0))],
        "hand.R": [(0, (-0.42, 0.97, 0.73)), (4, (0.1, 2.1, 0.62)), (8, (1.15, 2.4, 0.1)), (11, (1.65, 1.5, -0.5)),
                   (14, (1.3, 0.14, -1.05)), (28, (1.3, 0.15, -1.02)), (36, R)],
        "hand.L": [(0, (0.32, 1.1, 0.7)), (5, (-0.1, 2.2, 0.58)), (10, (-1.2, 2.3, 0.0)), (13, (-1.6, 1.3, -0.45)),
                   (16, (-1.22, 0.14, -0.86)), (28, (-1.22, 0.15, -0.84)), (36, L)],
        "hand_turn.R": [(0, (-90, 0, 0)), (8, (-70, 0, 20)), (14, (0, 0, 0)), (36, (0, 0, 0))],
        "hand_turn.L": [(0, (-90, 0, 0)), (10, (-70, 0, -20)), (16, (0, 0, 0)), (36, (0, 0, 0))],
        "curl.R": [(0, 0.4), (8, -0.4), (14, 0.0), (20, 0.5), (28, 0.3), (36, 0)],
        "curl.L": [(0, 0.4), (10, -0.4), (16, 0.0), (22, 0.5), (28, 0.3), (36, 0)],
        "elbow.R": [(0, (-1.6, 1.4, -0.3)), (8, (1.6, 2.0, 0.9)), (14, (1.7, 1.9, 0.1)), (36, None)],
        "elbow.L": [(0, (1.6, 1.4, -0.3)), (10, (-1.6, 2.0, 0.9)), (16, (-1.7, 1.9, 0.1)), (36, None)],
    },
    # What brings it to you, over and over: hauled along by its arms, the legs only catching up.
    # The last frame is the first.
    "Charge": {
        "strike": 0, "open": 0, "end": 18,
        "hip": [(0, (0, 0.56, 0.16)), (5, (0.07, 0.42, 0.22)), (9, (0, 0.6, 0.12)), (14, (-0.07, 0.42, 0.22)), (18, (0, 0.56, 0.16))],
        "chest": [(0, (0.12, 0.7, -0.52)), (5, (0.06, 0.93, -0.4)), (9, (-0.12, 0.7, -0.52)), (14, (-0.06, 0.96, -0.4)),
                  (18, (0.12, 0.7, -0.52))],
        "head": [(0, (0.03, 0.88, -1.02)), (5, (0.0, 1.0, -0.98)), (9, (-0.03, 0.86, -1.04)), (14, (0.0, 1.02, -0.98)),
                 (18, (0.03, 0.88, -1.02))],
        "head_turn": [(0, (-6, 0, 18)), (4, (-6, 0, 22)), (6, (-4, 0, -36)), (13, (-4, 0, -30)), (15, (-6, 0, 24)), (18, (-6, 0, 18))],
        "hand.R": [(0, (0.62, 0.14, -2.0)), (8, (0.95, 0.14, -0.05)), (11, (1.3, 0.95, 0.1)), (15, (1.0, 1.35, -1.25)), (18, (0.62, 0.14, -2.0))],
        "hand.L": [(0, (-1.0, 0.3, 0.0)), (2, (-1.3, 0.95, 0.1)), (6, (-1.0, 1.35, -1.25)), (9, (-0.62, 0.14, -2.0)),
                   (17, (-0.95, 0.14, -0.05)), (18, (-1.0, 0.3, 0.0))],
        "hand_turn.R": [(0, (0, 0, 0)), (8, (0, 0, 0)), (11, (40, 0, 0)), (15, (-40, 0, 0)), (18, (0, 0, 0))],
        "hand_turn.L": [(0, (20, 0, 0)), (2, (40, 0, 0)), (6, (-40, 0, 0)), (9, (0, 0, 0)), (17, (0, 0, 0)), (18, (20, 0, 0))],
        "curl.R": [(0, -0.1), (8, 0.0), (11, 0.7), (15, -0.35), (18, -0.1)],
        "curl.L": [(0, 0.5), (2, 0.7), (6, -0.35), (9, -0.1), (17, 0.0), (18, 0.5)],
        "elbow.R": [(0, (1.5, 2.0, -0.6)), (9, (1.6, 2.3, 0.6)), (18, (1.5, 2.0, -0.6))],
        "elbow.L": [(0, (-1.6, 2.3, 0.6)), (9, (-1.5, 2.0, -0.6)), (18, (-1.6, 2.3, 0.6))],
        "foot.R": [(0, (0.26, 0.24, 0.72)), (4, (0.26, 0.3, 0.25)), (8, (0.28, 0.075, -0.1)), (14, (0.28, 0.075, 0.55)), (18, (0.26, 0.24, 0.72))],
        "foot.L": [(0, (-0.28, 0.075, -0.05)), (6, (-0.28, 0.075, 0.55)), (9, (-0.26, 0.24, 0.72)), (13, (-0.26, 0.3, 0.25)), (18, (-0.28, 0.075, -0.05))],
    },
    # The end of it: up off the ground with its arms wide, and the mask is all there is.
    "Take": {
        "strike": 0, "open": 0, "end": 16,
        "hip": [(0, (0, 0.5, 0.18)), (4, (0, 0.32, 0.36)), (9, (0, 0.95, 0.3)), (16, (0, 1.1, 0.3))],
        "chest": [(0, (0, 0.82, -0.42)), (4, (0, 0.52, -0.08)), (9, (0, 1.24, -0.34)), (16, (0, 1.34, -0.36))],
        "head": [(0, (0, 0.92, -1.0)), (4, (0, 0.62, -0.55)), (9, (0, 1.42, -0.82)), (16, (0, 1.5, -0.95))],
        "head_turn": [(0, (-6, 0, 18)), (4, (-12, 0, 26)), (9, (0, 0, 4)), (16, (0, 0, -8))],
        "hand.R": [(0, (0.95, 0.15, -1.2)), (4, (1.1, 0.18, -0.55)), (9, (1.6, 2.05, -0.95)), (16, (0.7, 1.75, -2.05))],
        "hand.L": [(0, (-1.0, 0.15, -0.9)), (4, (-1.1, 0.18, -0.45)), (10, (-1.6, 2.15, -0.9)), (16, (-0.75, 1.6, -2.0))],
        "hand_turn.R": [(0, (0, 0, 0)), (4, (0, 0, 0)), (9, (-70, 0, 10)), (16, (-50, 30, 0))],
        "hand_turn.L": [(0, (0, 0, 0)), (4, (0, 0, 0)), (10, (-70, 0, -10)), (16, (-50, -30, 0))],
        "curl.R": [(0, 0.1), (4, 0.5), (9, -0.45), (16, 0.3)],
        "curl.L": [(0, 0.1), (4, 0.5), (10, -0.45), (16, 0.3)],
        "elbow.R": [(0, None), (9, (2.0, 1.4, 0.5)), (16, (2.2, 1.4, -0.7))],
        "elbow.L": [(0, None), (10, (-2.0, 1.4, 0.5)), (16, (-2.2, 1.4, -0.7))],
    },
}


# ---- Building the file. ----
def bone(edit, name, head, tail, parent=None, z=None, deform=True):
    made = edit.new(name)
    made.head, made.tail = B(*head), B(*tail)
    if parent:
        made.parent = edit[parent]
    if z is not None:
        made.align_roll(B(*z))
    made.use_deform = deform
    return made


def pole_angle(rig, base, tip, pole):
    """What makes a two-bone IK's rest match the rest pose."""
    first, last, aim = rig.data.bones[base], rig.data.bones[tip], rig.data.bones[pole]
    axis = last.tail_local - first.head_local
    side = axis.cross(aim.head_local - first.head_local).cross(first.tail_local - first.head_local)
    x = first.matrix_local.to_3x3().col[0]
    angle = x.angle(side)
    return -angle if x.cross(side).angle(first.tail_local - first.head_local) < 1 else angle


def build_rig():
    rig = bpy.data.objects.new("Hollow", bpy.data.armatures.new("Hollow"))
    bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    edit = rig.data.edit_bones
    back = (0, 0, 1)
    bone(edit, "hip", HIP, (0, 0.65, 0.19), None, back)
    bone(edit, "chest", CHEST, (0, 1.05, -0.35), "hip", back)
    bone(edit, "head", HEAD, (0, 1.13, -0.71), "chest", back)
    for n, s in SIDES:
        hand, elbow, knee, ankle = hand_at(s), elbow_at(s), knee_at(s), ankle_at(s)
        fingers = [finger_at(s, i) for i in FINGERS]
        up = tuple(fingers[0][1])
        forward = (0, math.cos(PITCH), -math.sin(PITCH))
        palm = tuple(Vector(hand) + Vector(forward) * 0.208)
        bone(edit, "upper." + n, shoulder_at(s), elbow, "chest", up)
        bone(edit, "fore." + n, elbow, hand, "upper." + n, up).use_connect = True
        bone(edit, "hand." + n, hand, palm, "fore." + n, up)
        for i in FINGERS:
            parent = "hand." + n
            for j, part in enumerate("abcd"):
                name = "f%d%s.%s" % (i, part, n)
                bone(edit, name, fingers[i][0][j], fingers[i][0][j + 1], parent, up)
                parent = name
        bone(edit, "thigh." + n, HIP, knee, "hip", back)
        bone(edit, "shin." + n, knee, ankle, "thigh." + n, back).use_connect = True
        bone(edit, "foot." + n, ankle, tuple(Vector(ankle) + Vector((0, -0.03, -0.21))), "shin." + n, (0, 1, 0))
        bone(edit, "c_hand." + n, hand, palm, None, up, False)
        bone(edit, "c_elbow." + n, elbow_pole(s), tuple(Vector(elbow_pole(s)) + Vector((0, 0.15, 0))), None, None, False)
        bone(edit, "c_foot." + n, ankle, tuple(Vector(ankle) + Vector((0, -0.03, -0.21))), None, (0, 1, 0), False)
        bone(edit, "c_knee." + n, knee_pole(s), tuple(Vector(knee_pole(s)) + Vector((0, 0.15, 0))), None, None, False)
    bpy.ops.object.mode_set(mode="POSE")
    for n, _ in SIDES:
        for tip, base, goal, pole, end in (("fore.", "upper.", "c_hand.", "c_elbow.", "hand."),
                                           ("shin.", "thigh.", "c_foot.", "c_knee.", "foot.")):
            ik = rig.pose.bones[tip + n].constraints.new("IK")
            ik.target, ik.subtarget = rig, goal + n
            ik.pole_target, ik.pole_subtarget = rig, pole + n
            ik.chain_count, ik.use_stretch = 2, False
            ik.pole_angle = pole_angle(rig, base + n, tip + n, pole + n)
            turn = rig.pose.bones[end + n].constraints.new("COPY_ROTATION")
            turn.target, turn.subtarget = rig, goal + n
    for posed in rig.pose.bones:
        posed.rotation_mode = "XYZ" if posed.name.startswith("f") and posed.name[1].isdigit() else "QUATERNION"
    controls = rig.data.collections.new("Controls")
    for made in rig.data.bones:
        if made.name.startswith("c_") or made.name in ("hip", "chest", "head"):
            controls.assign(made)
            made.color.palette = "THEME04" if made.name.endswith(".L") else "THEME01"
    bpy.ops.object.mode_set(mode="OBJECT")
    return rig


def elbow_pole(s):
    middle = (Vector(shoulder_at(s)) + Vector(hand_at(s))) / 2
    return tuple(middle + (Vector(elbow_at(s)) - middle).normalized() * 1.9)


def knee_pole(s):
    middle = (Vector(HIP) + Vector(ankle_at(s))) / 2
    return tuple(middle + (Vector(knee_at(s)) - middle).normalized() * 1.0)


def dress(rig):
    """Plain limbs to animate against, and the real mask."""
    paint = {}
    for name, colour in (("Smoke", (0.03, 0.035, 0.07, 1)), ("Bone", (0.42, 0.33, 0.27, 1)), ("Mask", (0.8, 0.72, 0.6, 1))):
        paint[name] = bpy.data.materials.new(name)
        paint[name].diffuse_color = colour

    def hang(ob, name, colour):
        ob.data.materials.clear()
        ob.data.materials.append(paint[colour])
        world = ob.matrix_world.copy()
        ob.parent, ob.parent_type, ob.parent_bone = rig, "BONE", name
        bpy.context.view_layer.update()
        ob.matrix_world = world

    thick = {"upper": 0.13, "fore": 0.115, "hand": 0.12, "thigh": 0.1, "shin": 0.07, "foot": 0.06}
    for made in rig.data.bones:
        kind = made.name.split(".")[0]
        if made.name.startswith("c_") or kind in ("hip", "chest", "head"):
            continue
        a, b = made.head_local, made.tail_local
        bpy.ops.mesh.primitive_cone_add(vertices=10, radius1=thick.get(kind, 0.042),
                                        radius2=thick.get(kind, 0.036) * 0.75, depth=(b - a).length * 1.05)
        ob = bpy.context.object
        ob.name = "stand_" + made.name
        ob.matrix_world = Matrix.LocRotScale((a + b) / 2, (b - a).to_track_quat("Z", "Y"), None)
        bpy.context.view_layer.update()
        hang(ob, made.name, "Bone" if kind not in ("upper", "thigh", "shin", "foot") else "Smoke")
    for name, at, size in (("chest", CHEST, (0.36, 0.34, 0.3)), ("hip", HIP, (0.24, 0.24, 0.24)), ("head", HEAD, (0.36, 0.33, 0.42))):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=12)
        ob = bpy.context.object
        ob.name = "stand_" + name
        ob.matrix_world = Matrix.LocRotScale(B(*at), None, Vector(size))
        bpy.context.view_layer.update()
        hang(ob, name, "Smoke")
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=PARTS)
    for ob in set(bpy.data.objects) - before:
        if ob.type == "MESH" and ob.name.startswith("Mask"):
            ob.parent = None
            ob.name = "stand_mask"
            ob.matrix_world = Matrix.LocRotScale(B(HEAD[0], HEAD[1], HEAD[2] - 0.39), None, Vector((1.08,) * 3))
            bpy.context.view_layer.update()
            hang(ob, "head", "Mask")
        else:
            bpy.data.objects.remove(ob)


def place(rig, name, where):
    """Where a control's own location must be for it to stand at `where`, its parent allowed for."""
    rest = rig.data.bones[name]
    if rest.parent:
        raise ValueError(name)
    return rest.matrix_local.inverted() @ B(*where)


def key_clip(rig, name, clip):
    action = bpy.data.actions.new(name)
    action.use_fake_user = True
    rig.animation_data_create()
    rig.animation_data.action = action
    for posed in rig.pose.bones:
        posed.matrix_basis = Matrix.Identity(4)
    end = clip["end"]
    action["strike"], action["open"], action["end"] = clip["strike"], clip["open"], end
    frames = {"hip": HIP, "chest": CHEST, "head": HEAD}
    # hip, chest and head are given in the world but are each other's children, so sample them.
    tracks = {}
    for part in ("hip", "chest", "head", "head_turn"):
        tracks[part] = curve(clip.get(part, [(0, frames.get(part, (0, 0, 0)))]))
    for frame in sorted({f for part in ("hip", "chest", "head", "head_turn") for f, _ in clip.get(part, [])}):
        above = Matrix.Identity(4)
        for part in ("hip", "chest", "head"):
            turned = tracks["head_turn"](frame) if part == "head" else (0, 0, 0)
            want = Matrix.Translation(B(*tracks[part](frame))) @ turn(turned) @ rig.data.bones[part].matrix_local.to_3x3().to_4x4()
            rest = rig.data.bones[part]
            up = rest.parent.matrix_local if rest.parent else Matrix.Identity(4)
            local = (above @ up.inverted() @ rest.matrix_local) if rest.parent else rest.matrix_local
            posed = rig.pose.bones[part]
            posed.matrix_basis = local.inverted() @ want
            posed.keyframe_insert("location", frame=frame)
            if part == "head":
                posed.keyframe_insert("rotation_quaternion", frame=frame)
            above = want
    for n, s in SIDES:
        for kind, rest_at in (("hand", hand_at(s)), ("elbow", elbow_pole(s)), ("foot", ankle_at(s))):
            posed = rig.pose.bones["c_%s.%s" % (kind, n)]
            for frame, where in clip.get("%s.%s" % (kind, n), [(0, None), (end, None)]):
                posed.location = place(rig, posed.name, where or rest_at)
                posed.keyframe_insert("location", frame=frame)
        posed = rig.pose.bones["c_hand." + n]
        rest = posed.bone.matrix_local.to_3x3()
        last = None
        for frame, angles in clip.get("hand_turn." + n, [(0, (0, 0, 0)), (end, (0, 0, 0))]):
            q = (rest.inverted() @ turn(angles).to_3x3() @ rest).to_quaternion()
            if last is not None and q.dot(last) < 0:
                q.negate()
            last = q
            posed.rotation_quaternion = q
            posed.keyframe_insert("rotation_quaternion", frame=frame)
        for i in FINGERS:
            for j, part in enumerate("abc"):
                posed = rig.pose.bones["f%d%s.%s" % (i, part, n)]
                for frame, curl in clip.get("curl." + n, [(0, 0), (end, 0)]):
                    # Little finger first, and the tips last.
                    late = 0 if frame in (0, end) else round((4 - i) * 0.5 + j * 0.5)
                    amount = curl * (0.85, 1.1, 0.8)[j] if curl > 0 else curl * (0.75, 0.3, 0.2)[j]
                    posed.rotation_euler = (-amount, 0, 0)
                    posed.keyframe_insert("rotation_euler", index=0, frame=min(frame + late, end))
    for fcurve in action.fcurves:
        for key in fcurve.keyframe_points:
            key.interpolation = "BEZIER"
            key.handle_left_type = key.handle_right_type = "AUTO_CLAMPED"
        fcurve.update()
    return action


def turn(angles):
    """Pitch (face down), yaw (to its left) and roll, in degrees, as a turn in Blender's space."""
    pitch, yaw, roll = (math.radians(a) for a in angles)
    return (Matrix.Rotation(yaw, 4, "Z") @ Matrix.Rotation(roll, 4, "Y") @ Matrix.Rotation(-pitch, 4, "X"))


def curve(keys):
    """A plain way to read a track between its keys, for parts that hang from each other."""
    def at(frame):
        if frame <= keys[0][0]:
            return keys[0][1]
        for (f0, v0), (f1, v1) in zip(keys, keys[1:]):
            if frame <= f1:
                t = step(f0, f1, frame)
                return tuple(a + (b - a) * t for a, b in zip(v0, v1))
        return keys[-1][1]
    return at


def check(rig):
    """Every arm must reach its hand, and no fingertip may go far under the water."""
    wrong = 0
    for name in CLIPS:
        action = bpy.data.actions[name]
        rig.animation_data.action = action
        gap, low = 0.0, 1.0
        for frame in range(0, int(action["end"]) + 1):
            bpy.context.scene.frame_set(frame)
            for n, _ in SIDES:
                gap = max(gap, (rig.pose.bones["hand." + n].head - rig.pose.bones["c_hand." + n].head).length)
                low = min([low] + [rig.pose.bones["f%dd.%s" % (i, n)].tail.z for i in FINGERS])
        fine = gap < 0.03 and low > -0.3
        wrong += not fine
        print("%-8s %3d frames, strike %d, open %d; hand off by %.3f, lowest fingertip %.3f %s" % (
            name, action["end"], action["strike"], action["open"], gap, low, "" if fine else "<-- LOOK"))
    return wrong


def make(again):
    if os.path.exists(BLEND) and not again:
        sys.exit("hollow_moves.blend is already there; --again throws away what was changed in it.")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = FPS
    rig = build_rig()
    dress(rig)
    for name, clip in CLIPS.items():
        key_clip(rig, name, clip)
    check(rig)
    rig.animation_data.action = bpy.data.actions["Reach"]
    bpy.context.scene.frame_end = CLIPS["Reach"]["end"]
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=BLEND, compress=True)


def add(names):
    """Makes clips written above since the file was made, and leaves every other one as it is."""
    rig = bpy.data.objects["Hollow"]
    for name in names:
        if name in bpy.data.actions:
            sys.exit("%s is already in the file: open it and change it there." % name)
        key_clip(rig, name, CLIPS[name])
    rig.animation_data.action = bpy.data.actions["Reach"]
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=BLEND, compress=True)


def steady(names, to):
    """Keys the elbows on every frame of these clips, going round where they jumped across."""
    rig = bpy.data.objects["Hollow"]
    for name in names:
        action = bpy.data.actions[name]
        rig.animation_data.action = action
        end = int(action["end"])
        for n, _ in SIDES:
            lines = []
            for frame in range(end + 1):
                bpy.context.scene.frame_set(frame)
                bpy.context.view_layer.update()
                lines.append([rig.pose.bones[b + n].head.copy() for b in ("upper.", "fore.", "hand.")])
            axes = [(hand - shoulder).normalized() for shoulder, _, hand in lines]
            sides = [((e - a) - x * (e - a).dot(x)).normalized() for (a, e, _), x in zip(lines, axes)]
            # The way out carried along with the arm, and how far round from that the elbow is.
            carried, angles = [sides[0]], [0.0]
            for i in range(1, end + 1):
                with_arm = axes[i - 1].rotation_difference(axes[i]) @ carried[-1]
                with_arm = (with_arm - axes[i] * with_arm.dot(axes[i])).normalized()
                carried.append(with_arm)
                angle = math.atan2(axes[i].dot(with_arm.cross(sides[i])), with_arm.dot(sides[i]))
                angles.append(angle + math.tau * round((angles[-1] - angle) / math.tau))
            worst = max(abs(b - a) for a, b in zip(angles, angles[1:]))
            if worst < STEADY_OVER:
                continue
            smooth = list(angles)
            for _ in range(STEADY_ROUNDS):
                smooth = [smooth[0]] + [(a + 2 * b + c) / 4 for a, b, c in zip(smooth, smooth[1:], smooth[2:])] + [smooth[-1]]
            posed = rig.pose.bones["c_elbow." + n]
            for curve_ in [c for c in action.fcurves if c.data_path == posed.path_from_id("location")]:
                action.fcurves.remove(curve_)
            for i, angle in enumerate(smooth):
                out = Matrix.Rotation(angle, 3, axes[i]) @ carried[i]
                pole = (lines[i][0] + lines[i][2]) / 2 + out * 1.9
                posed.location = posed.bone.matrix_local.inverted() @ pole
                posed.keyframe_insert("location", frame=i)
            print("STEADIED %s %s: %.0f degrees in a frame, now %.0f" % (name, n, math.degrees(worst), math.degrees(
                max(abs(b - a) for a, b in zip(smooth, smooth[1:])))))
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=to, compress=True)


def export(out):
    """Bakes what the controls do on to the bones, and writes only those."""
    rig = bpy.data.objects["Hollow"]
    for ob in list(bpy.data.objects):
        if ob != rig:
            bpy.data.objects.remove(ob)
    bpy.context.view_layer.objects.active = rig
    rig.select_set(True)
    names = [a.name for a in bpy.data.actions if "end" in a]
    bpy.ops.object.mode_set(mode="POSE")
    bpy.ops.pose.select_all(action="SELECT")
    for name in names:
        action = bpy.data.actions[name]
        end = int(action["end"])
        rig.animation_data.action = action
        bpy.ops.nla.bake(frame_start=0, frame_end=end, only_selected=False, visual_keying=True,
                         clear_constraints=False, use_current_action=False, bake_types={"POSE"})
        baked = rig.animation_data.action
        bpy.data.actions.remove(action)
        baked.name = name
    for posed in rig.pose.bones:
        for constraint in list(posed.constraints):
            posed.constraints.remove(constraint)
    bpy.ops.object.mode_set(mode="EDIT")
    for made in list(rig.data.edit_bones):
        if made.name.startswith("c_"):
            rig.data.edit_bones.remove(made)
    bpy.ops.object.mode_set(mode="OBJECT")
    for name in names:
        for fcurve in list(bpy.data.actions[name].fcurves):
            if '"c_' in fcurve.data_path:
                bpy.data.actions[name].fcurves.remove(fcurve)
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_animations=True,
                              export_animation_mode="ACTIONS", export_force_sampling=True,
                              export_optimize_animation_size=True, export_yup=True,
                              export_def_bones=False, export_rest_position_armature=True)
    print("wrote", out, "with", ", ".join(names))


def sheet(folder, only):
    rig = bpy.data.objects["Hollow"]
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "MATERIAL"
    scene.display.shading.show_shadows = True
    scene.display.shading.background_type = "VIEWPORT"
    scene.display.shading.background_color = (0.32, 0.32, 0.38)
    scene.render.resolution_x, scene.render.resolution_y = 300, 260
    bpy.ops.mesh.primitive_plane_add(size=9)
    floor = bpy.data.materials.new("Floor")
    floor.diffuse_color = (0.2, 0.2, 0.26, 1)
    bpy.context.object.data.materials.append(floor)
    # The child it's after, two metres off.
    bpy.ops.mesh.primitive_cylinder_add(radius=0.16, depth=1.35, location=B(0, 0.675, -1.9))
    mark = bpy.data.materials.new("Child")
    mark.diffuse_color = (0.75, 0.35, 0.15, 1)
    bpy.context.object.data.materials.append(mark)
    lens = bpy.data.objects.new("Eye", bpy.data.cameras.new("Eye"))
    scene.collection.objects.link(lens)
    scene.camera = lens
    lens.data.lens = 34
    for name in only or CLIPS:
        action = bpy.data.actions[name]
        rig.animation_data.action = action
        s, o, e = action["strike"], action["open"], action["end"]
        frames = [0, s * 0.4, s * 0.7, s - 4, s - 1, s, s + (o - s) * 0.5, o, o + (e - o) * 0.4, e - 6] if s else \
            ([0, 4, 9, 13, 18, 24, e * 0.5, e * 0.7, e - 8, e] if e > 40 else [e * i / 9 for i in range(10)])
        for view, eye, aim in (("front", (1.5, 1.75, -5.6), (0, 0.95, -0.7)), ("side", (6.2, 1.5, -1.6), (0, 0.95, -0.9))):
            lens.location = B(*eye)
            lens.rotation_euler = (B(*aim) - lens.location).to_track_quat("-Z", "Y").to_euler()
            for i, frame in enumerate(frames):
                scene.frame_set(int(frame))
                scene.render.filepath = os.path.join(folder, "%s_%s_%02d.png" % (name, view, i))
                bpy.ops.render.render(write_still=True)


args = sys.argv[sys.argv.index("--") + 1:]
if args[0] == "make":
    make("--again" in args)
elif args[0] == "export":
    export(os.path.abspath(args[1]))
elif args[0] == "steady":
    other = [a[5:] for a in args if a.startswith("--to=")]
    steady([a for a in args[1:] if not a.startswith("--")], os.path.abspath(other[0]) if other else BLEND)
elif args[0] == "add":
    add(args[1:])
elif args[0] == "check":
    sys.exit(check(bpy.data.objects["Hollow"]))
elif args[0] == "sheet":
    sheet(os.path.abspath(args[1]), args[2:])
