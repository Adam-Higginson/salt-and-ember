"""The twins' dodge roll, on their own bones (#1006).

    blender -b --factory-startup --python tools/anim/dodge_clips.py -- MODEL.glb POSES.json OUT_FOLDER twin_boy

POSES.json is from sample_poses.gd (Cal and Jog_Fwd). The library's roll dives flat through the air and
lands on the head. This one drops into a ball: hands down, over the right shoulder, along the back, and up
on to the leading foot at a run. Whatever is lowest is on the ground, all the way through.

The game plays it from FROM for LENGTH seconds, in the half second a roll lasts (data/combat/roll.tres),
and lets them break out of it three quarters of the way, so they are on their feet by then.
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


def ball(body, t):
    say = {k: O.curve(v, t) for k, v in SAY.items()}
    jog = body.locals_of("Jog_Fwd", 0.0)
    turns = {n: body.local(body.cal, n)[1] for n in body.order}
    for n in body.order:
        if "Arm" in n or "Shoulder" in n or "Hand" in n:
            turns[n] = jog[n]
    face = O.turned(O.UP, say["yaw"]) @ O.turned(O.LEFT, say["pitch"]) @ O.turned(O.AHEAD, say["slant"])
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
    settle(pose)
    for side, way in (("Left", 1), ("Right", -1)):
        arm = [side + n for n in ("UpperArm", "LowerArm", "Hand")]
        shoulder = pose.at[arm[0]][0]
        if say["down"] > 0:
            ground = Vector((shoulder.x + way * .05, .05, shoulder.z + .16))
            pose.limb(*arm, ground, Vector((way, .2, -.4)), say["down"])
        if say["hold"] > 0:
            knee, ankle = pose.at[side + "LowerLeg"][0], pose.at[side + "Foot"][0]
            # The right hand may have the knife in it: it stays outside the leg.
            out = left * way * (.075 if side == "Left" else .15)
            pose.limb(*arm, knee.lerp(ankle, .38) + out + face @ O.AHEAD * .05, left * way + face @ O.UP * -.3, say["hold"])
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


def main():
    model, said, folder, who = sys.argv[sys.argv.index("--") + 1:]
    os.makedirs(folder, exist_ok=True)
    with open(said, encoding="utf-8") as handle:
        read = json.load(handle)
    body = O.Body(read)
    rest = {n: Quaternion(b["rest"][3:]).normalized() for n, b in read["bones"].items()}
    body.rests = {n: rest[p].inverted() @ rest[n] if (p := body.parent[n]) else rest[n] for n in rest}

    def solve(at, _spec, t):
        pose = ball(at, t)
        for side in ("Left", "Right"):
            fist, axis = R.fist_of(who, side)
            shut = .22 + .4 * max(0, 1 - O.curve(SAY["down"], t))
            D.bend_fingers(at, pose, side, {f: [b * shut for b in bends] for f, bends in fist.items()}, axis)
        return pose, {}

    O.solve = solve
    O.CLIPS["Roll"] = lambda _body: dict(length=LENGTH, views=(), loops=False)
    O.make("Roll", body, os.path.abspath(model), os.path.abspath(folder), False)


if __name__ == "__main__":
    main()
