"""The twins' dodges, on their own bones: the roll, the sidehop and the backflip, and their jumps (#1006).

    blender -b --factory-startup --python tools/anim/dodge_clips.py -- MODEL.glb POSES.json OUT_FOLDER twin_boy

POSES.json is from sample_poses.gd (Cal and Jog_Fwd). The library's roll dives flat through the air and
lands on the head. This one drops into a ball: hands down, over the right shoulder, along the back, and up
on to the leading foot at a run. Whatever is lowest is on the ground, all the way through.

The game plays it, start to finish, in the half second a roll lasts (data/combat/roll.tres),
and lets them break out of it three quarters of the way, so they are on their feet by then.

The sidehop (`NinjaJump_Start`, the name the game asks for) pushes off, opens its arms and lands on bent
knees; in the air CharacterModel leads with the knee on the side they go. The backflip is only the shape:
swing, tuck, open, reach for the ground. CharacterModel turns the body over about its hips, and the game
lifts it. Both are a second long here and are played in the time the dodge takes.

The jumps: `Leap_Up` from a stand, and `Leap_Left` and `Leap_Right` from a run, named for the knee that
leads. A leap pushes off the other foot, opens into a stride and comes down on the foot that led.
"""

import json
import math
import os
import sys

from mathutils import Quaternion, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import drink_clips as D  # noqa: E402
import opening_clips as O  # noqa: E402
import knife_run as K  # noqa: E402
import run_clips as R  # noqa: E402

LENGTH = 1.1
# How far each joint is from the skin that would touch the ground, in metres. The head's is from its middle.
SKIN = {"Head": .125, "Neck": .075, "UpperChest": .115, "Chest": .115, "Spine": .11, "Hips": .125,
        "LeftUpperArm": .075, "RightUpperArm": .075, "LeftLowerArm": .05, "RightLowerArm": .05,
        "LeftHand": .035, "RightHand": .035, "LeftLowerLeg": .075, "RightLowerLeg": .075}
# A boot is flat, not round: the corners of its sole from the ankle, and from the toes' joint.
SOLE = {"Foot": [(0, -.121, -.06), (0, -.121, .03)], "Toes": [(0, -.115, 0), (0, -.105, .07)]}
SAY = dict(
    # Head over heels, in degrees, and the slant that takes them over a shoulder and not the crown.
    pitch=[(0, 12), (.12, 38), (.26, 92), (.40, 160), (.54, 232), (.68, 300), (.82, 352), (.96, 372), (1.1, 372)],
    slant=[(0, 0), (.14, 10), (.32, 38), (.46, 34), (.68, 8), (.84, 0)],
    yaw=[(0, 0), (.14, -8), (.34, -26), (.54, -18), (.74, -4), (.86, 0)],
    bend=[(0, 6), (.12, 34), (.26, 66), (.40, 84), (.54, 82), (.68, 66), (.82, 40), (.96, 16), (1.1, 8)],
    tuck=[(0, 0), (.12, 24), (.26, 68), (.42, 76), (.56, 56), (.70, 18), (.84, -14), (1.0, -10), (1.1, -6)],
    # The left leg pushes off last and comes round first, to land on.
    thigh_L=[(0, 58), (.12, 74), (.26, 66), (.40, 92), (.54, 116), (.68, 122), (.82, 98), (.96, 56), (1.1, 34)],
    knee_L=[(0, 62), (.12, 92), (.26, 62), (.40, 92), (.54, 124), (.68, 128), (.82, 104), (.96, 66), (1.1, 36)],
    thigh_R=[(0, -8), (.12, 30), (.26, 20), (.40, 62), (.54, 104), (.68, 112), (.82, 62), (.96, 14), (1.1, -14)],
    knee_R=[(0, 34), (.12, 66), (.26, 30), (.40, 58), (.54, 112), (.68, 128), (.82, 112), (.96, 82), (1.1, 56)],
    toe_L=[(0, 0), (.14, 14), (.28, 38), (.45, 24), (.62, 0), (.82, -4), (1.1, 0)],
    toe_R=[(0, 10), (.14, 28), (.28, 44), (.48, 26), (.66, 6), (.82, 14), (1.1, 24)],
    # Hands: on the ground in front of them, then at the shins, then swung for the run.
    down=[(0, 0), (.13, 1), (.30, 1), (.42, 0)],
    hold=[(.28, 0), (.44, 1), (.66, 1), (.82, 0)],
    # How much of the right arm is as a run carries the knife (knife_run.py), low with the blade ahead.
    knife=[(0, 1), (.12, 0), (.64, 0), (.84, 1)],
)
HOP = dict(
    pitch=[(0, 8), (.2, 2), (.55, 4), (1, 10)],
    bend=[(0, 14), (.2, 0), (.5, 10), (.8, 6), (1, 18)],
    tuck=[(0, -12), (.2, -2), (.55, -12), (1, -18)],
    thigh_L=[(0, 52), (.18, 6), (.5, 50), (.8, 22), (1, 46)],
    knee_L=[(0, 72), (.18, 8), (.5, 84), (.8, 24), (1, 62)],
    thigh_R=[(0, 44), (.2, 4), (.55, 40), (.82, 16), (1, 40)],
    knee_R=[(0, 64), (.2, 8), (.55, 74), (.82, 20), (1, 56)],
    toe_L=[(0, 12), (.18, 44), (.5, 24), (.8, 14), (1, 6)],
    toe_R=[(0, 12), (.2, 46), (.55, 28), (.82, 14), (1, 6)],
    open=[(0, 0), (.3, 1), (.7, 1), (1, .35)],
    knife=[(0, 1), (1, 1)],
)
LEAVES, LANDS = .18, .82
# From the ground to the shins the roll's arms fold straight across, in this long. Let go of the one before
# taking hold of the other, and they whip round past the ears in a single frame.
FOLDS = (.18, .54)
UP = dict(
    pitch=[(0, 6), (.14, 0), (.5, 5), (1, 9)],
    bend=[(0, 10), (.14, -4), (.5, 12), (.8, 8), (1, 14)],
    tuck=[(0, -6), (.14, 4), (.5, -4), (.8, -18), (1, -16)],
    thigh_L=[(0, 24), (.13, 2), (.48, 58), (.8, 28), (1, 26)],
    knee_L=[(0, 36), (.13, 4), (.48, 84), (.8, 26), (1, 32)],
    thigh_R=[(0, 20), (.15, -4), (.52, 34), (.82, 18), (1, 20)],
    knee_R=[(0, 32), (.15, 8), (.52, 66), (.82, 22), (1, 26)],
    toe_L=[(0, 10), (.13, 44), (.5, 28), (.82, 20), (1, 8)],
    toe_R=[(0, 10), (.15, 46), (.52, 32), (.82, 22), (1, 8)],
    swing_L=[(0, .1), (.2, .95), (.55, .7), (1, .45)],
    swing_R=[(0, .2), (.22, .8), (.55, .6), (1, .5)],
    wide=[(0, 0), (.22, .7), (.5, 1.9), (.8, 1.8), (1, 1)],
    knife=[(0, 1), (1, 1)],
)
# The left knee leads and the right foot pushes off; Leap_Right is this with the legs and arms changed over.
STRIDE = dict(
    pitch=[(0, 9), (.2, 5), (.6, 7), (1, 10)],
    bend=[(0, 4), (.2, -3), (.55, 6), (1, 8)],
    tuck=[(0, -8), (.2, -2), (.6, -10), (1, -14)],
    thigh_L=[(0, 38), (.2, 72), (.45, 74), (.8, 40), (1, 28)],
    knee_L=[(0, 78), (.2, 92), (.45, 78), (.8, 20), (1, 20)],
    thigh_R=[(0, -14), (.12, -24), (.45, -22), (.8, 2), (1, 16)],
    knee_R=[(0, 14), (.12, 8), (.45, 46), (.8, 72), (1, 84)],
    toe_L=[(0, 8), (.3, 14), (.8, 2), (1, 2)],
    toe_R=[(0, 34), (.12, 46), (.5, 36), (1, 22)],
    swing_L=[(0, .25), (.25, 0), (.55, .1), (1, .45)],
    swing_R=[(0, .7), (.25, 1), (.55, .9), (1, .5)],
    wide=[(0, 0), (.3, .5), (.65, .8), (1, .2)],
    knife=[(0, 1), (1, 1)],
)
OTHER = {k: {"_L": "_R", "_R": "_L"}.get(k[-2:], "") and k[:-1] + {"L": "R", "R": "L"}[k[-1]] for k in STRIDE}
STRIDE_RIGHT = {OTHER[k] or k: v for k, v in STRIDE.items()}
FLIP = dict(
    pitch=[(0, 14), (.16, -6), (.4, 0), (.8, 4), (1, 16)],
    bend=[(0, 24), (.15, -16), (.34, 40), (.58, 52), (.76, 14), (1, 22)],
    # The head leads it round, then tucks.
    tuck=[(0, -20), (.15, -34), (.34, 16), (.58, 20), (.76, -26), (1, -24)],
    thigh_L=[(0, 66), (.15, 0), (.34, 104), (.58, 118), (.78, 40), (1, 50)],
    knee_L=[(0, 88), (.15, 8), (.34, 118), (.58, 128), (.78, 38), (1, 62)],
    thigh_R=[(0, 58), (.17, -6), (.36, 96), (.58, 112), (.78, 28), (1, 40)],
    knee_R=[(0, 80), (.17, 10), (.36, 110), (.58, 124), (.78, 30), (1, 54)],
    toe_L=[(0, 8), (.16, 42), (.5, 30), (.8, 12), (1, 0)],
    toe_R=[(0, 8), (.18, 44), (.5, 30), (.8, 14), (1, 0)],
    # How high the hips are carried in the clip, above where they stand.
    lift=[(0, -.14), (.16, .02), (.4, .05), (.7, .04), (1, -.08)],
    # Which way the arms point, in degrees above straight ahead: one swing up and over on to the shins, and off
    # them again. Letting go of the swing halfway drops them behind the back for a frame.
    arc=[(0, -84), (.19, 52), (.36, -30), (.6, -34), (.8, -40), (1, -60)],
    hold=[(.26, 0), (.42, 1), (.56, 1), (.8, 0)],
    open=[(.66, 0), (.9, 1), (1, .8)],
    knife=[(0, 1), (.14, 0), (.7, 0), (.95, 1)],
)


def shape(body, say):
    """The back, the head and the legs, from the hips out. The arms are the jog's, to start with."""
    jog = body.locals_of("Jog_Fwd", 0.0)
    turns = {n: body.local(body.cal, n)[1] for n in body.order}
    for n in body.order:
        if "Arm" in n or "Shoulder" in n or "Hand" in n:
            turns[n] = jog[n]
    face = O.turned(O.UP, say.get("yaw", 0)) @ O.turned(O.LEFT, say["pitch"]) \
        @ O.turned(O.AHEAD, say.get("slant", 0))
    pose = O.Pose(body, turns, Vector((0, 1, 0)), face @ body.cal["Hips"][1])
    left = face @ O.LEFT
    for n, share in (("Spine", .3), ("Chest", .36), ("UpperChest", .34)):
        pose.turn(n, O.turned(left, say["bend"] * share))
    for n, share in (("Neck", .5), ("Head", .5)):
        pose.turn(n, O.turned(left, say["tuck"] * share))
    for side in ("Left", "Right"):
        k = side[0]
        pose.turn(side + "UpperLeg", O.turned(face @ O.AHEAD, 5 if side == "Left" else -5)
                  @ O.turned(left, -say["thigh_" + k]))
        pose.turn(side + "LowerLeg", O.turned(left, say["knee_" + k]))
        pose.turn(side + "Foot", O.turned(left, say["toe_" + k]))
    return pose, face


def leap(body, said, t, air=(LEAVES, LANDS)):
    """The sidehop, the backflip and the jumps: shapes in the air, which the game carries and turns."""
    say = {k: O.curve(v, t) for k, v in said.items()}
    pose, face = shape(body, say)
    if "lift" in say or air[0] < t < air[1]:
        # In the air the hips keep their height and the feet come up to them, never the other way about.
        high = body.cal["Hips"][0].y + say["lift"] if "lift" in say else \
            O.curve([(at, stands(body, said, at)) for at in air], t)
        rise = high - pose.at["Hips"][0].y
        for n, (p, q) in pose.at.items():
            pose.at[n] = (p + Vector((0, rise, 0)), q)
    else:
        settle(pose)
    left = face @ O.LEFT
    chest = O.turned(face @ O.LEFT, say["bend"]) @ face
    for side, way in (("Left", 1), ("Right", -1)):
        arm = [side + n for n in ("UpperArm", "LowerArm", "Hand")]
        shoulder = pose.at[arm[0]][0].copy()
        if say.get("up", 0) > 0:
            pose.limb(*arm, shoulder + chest @ Vector((way * (.10 if side == "Left" else .30), .34 if side == "Left" else .16, .20)), chest @ Vector((way, 0, .3)), say["up"])
        if "arc" in say:
            at, sure = math.radians(say["arc"]), 1.0 if side == "Left" else 1.0 - say["knife"]
            reach = Vector((way * (.10 if side == "Left" else .18), .34 * math.sin(at), .34 * math.cos(at)))
            pose.limb(*arm, shoulder + chest @ reach,
                      chest @ Vector((way, 0, .3)).lerp(Vector((way * .5, -.2, -1)), .5 - .5 * math.sin(at)), sure)
        if say.get("hold", 0) > 0:
            shin(pose, side, way, face, say["hold"])
        if say.get("open", 0) > 0:
            # Out for balance, never level with each other.
            goal = Vector((way * .30, -.16 if side == "Left" else -.24, .10 if side == "Left" else .16))
            pose.limb(*arm, shoulder + chest @ goal, chest @ Vector((way * .3, -.4, -1)), say["open"])
        if "swing_L" in say and side == "Left":
            goal = BACK.lerp(FORWARD, say["swing_L"]) + Vector((OUT * say["wide"], .02 * say["wide"], 0))
            pose.limb(*arm, shoulder + chest @ goal, chest @ Vector((.45, -.3, -1)))
    if say["knife"] > 0:
        lower(body, pose, say["knife"] * (1 - .55 * say.get("open", 0)), say.get("swing_R", .55))
    return pose


# The empty hand from the shoulder, at the two ends of its swing, and how much further out for balance.
BACK, FORWARD, OUT = Vector((.12, -.27, -.17)), Vector((.05, -.13, .27)), .11


def stands(body, said, t):
    """How high the hips are with the feet on the ground, in the shape of that moment."""
    pose = shape(body, {k: O.curve(v, t) for k, v in said.items()})[0]
    settle(pose)
    return pose.at["Hips"][0].y


def shin(pose, side, way, face, share):
    left = face @ O.LEFT
    knee, ankle = pose.at[side + "LowerLeg"][0], pose.at[side + "Foot"][0]
    # The right hand may have the knife in it: it stays outside the leg.
    out = left * way * (.075 if side == "Left" else .15)
    pose.limb(side + "UpperArm", side + "LowerArm", side + "Hand", knee.lerp(ankle, .38) + out + face @ O.AHEAD * .05,
              left * way + face @ O.UP * -.3, share)


def ball(body, t):
    """The roll."""
    pose = tumble(body, t)
    if FOLDS[0] < t < FOLDS[1]:
        ends = [tumble(body, at) for at in FOLDS]
        u = O.ease((t - FOLDS[0]) / (FOLDS[1] - FOLDS[0]))
        for side in ("Left", "Right"):
            for n in (side + "Shoulder", side + "UpperArm", side + "LowerArm", side + "Hand"):
                a, b = (body.local(end.at, n)[1] for end in ends)
                if a.dot(b) < 0:
                    b.negate()
                pose.set_turn(n, pose.at[body.parent[n]][1] @ a.slerp(b, u))
        settle(pose)
    return pose


def tumble(body, t):
    """The roll, but for how its arms get from the ground to the shins."""
    say = {k: O.curve(v, t) for k, v in SAY.items()}
    pose, face = shape(body, say)
    settle(pose)
    for side, way in (("Left", 1), ("Right", -1)):
        arm = [side + n for n in ("UpperArm", "LowerArm", "Hand")]
        shoulder = pose.at[arm[0]][0]
        if say["down"] > 0:
            ground = Vector((shoulder.x + way * .05, .05, shoulder.z + .16))
            pose.limb(*arm, ground, Vector((way, .2, -.4)), say["down"])
        if say["hold"] > 0:
            shin(pose, side, way, face, say["hold"])
    if say["knife"] > 0:
        lower(body, pose, say["knife"], O.curve([(0, .3), (.7, .2), (1.1, .7)], t))
    settle(pose)
    return pose


def lower(body, pose, share, ahead):
    was = {n: body.local(pose.at, n)[1] for n in K.ARM}
    K.carried(body, pose, ahead)
    goal = {n: body.local(pose.at, n)[1] for n in K.ARM}
    for n in K.ARM:
        pose.set_turn(n, pose.at[body.parent[n]][1] @ was[n].slerp(goal[n], share))


def settle(pose):
    """Puts whatever is lowest on the ground."""
    low = 9.0
    for n, thick in SKIN.items():
        p, q = pose.at[n]
        if n == "Head":
            p = p + q @ pose.b.cal["Head"][1].inverted() @ Vector((0, .10, .01))
        low = min(low, p.y - thick)
    for side in ("Left", "Right"):
        for part, corners in SOLE.items():
            p, q = pose.at[side + part]
            q = q @ pose.b.cal[side + part][1].inverted()
            low = min([low] + [(p + q @ Vector(c)).y for c in corners])
    for n, (p, q) in pose.at.items():
        pose.at[n] = (p - Vector((0, low, 0)), q)


CLIPS = {"Roll": (LENGTH, ball), "NinjaJump_Start": (1.0, lambda b, t: leap(b, HOP, t)),
         "Backflip": (1.0, lambda b, t: leap(b, FLIP, t)),
         "Leap_Up": (1.0, lambda b, t: leap(b, UP, t, (.13, .9))),
         "Leap_Left": (1.0, lambda b, t: leap(b, STRIDE, t, (.12, .95))),
         "Leap_Right": (1.0, lambda b, t: leap(b, STRIDE_RIGHT, t, (.12, .95)))}


def main():
    model, said, folder, who = sys.argv[sys.argv.index("--") + 1:]
    os.makedirs(folder, exist_ok=True)
    with open(said, encoding="utf-8") as handle:
        read = json.load(handle)
    body = O.Body(read)
    rest = {n: Quaternion(b["rest"][3:]).normalized() for n, b in read["bones"].items()}
    body.rests = {n: rest[p].inverted() @ rest[n] if (p := body.parent[n]) else rest[n] for n in rest}

    def solve(at, spec, t):
        pose = CLIPS[spec["clip"]][1](at, t)
        for side in ("Left", "Right"):
            fist, axis = R.fist_of(who, side)
            shut = .22 + .4 * max(0, 1 - O.curve(SAY["down"], t)) if spec["clip"] == "Roll" else .45
            D.bend_fingers(at, pose, side, {f: [b * shut for b in bends] for f, bends in fist.items()}, axis)
        return pose, {}

    O.solve = solve
    for name, (length, _posed) in CLIPS.items():
        O.CLIPS[name] = lambda _body, name=name, length=length: dict(length=length, views=(), loops=False, clip=name)
        O.make(name, body, os.path.abspath(model), os.path.abspath(folder), False)


if __name__ == "__main__":
    main()
