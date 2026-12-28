"""Nell calls up to the oak. Sample Cal and Idle as for call_clips.py.
Run in Blender with -- MODEL_GLB POSES_JSON OUT_FOLDER.
"""
import json
import os
import sys

from mathutils import Quaternion, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import opening_clips as O  # noqa: E402
from drink_clips import share_turn  # noqa: E402

LENGTH = 3.4


def ease(t):
    u = max(0, min(t, 1))
    return u * u * (3 - 2 * u)


def solve(body, spec, t):
    turns = body.locals_of("Idle", 0)
    pose = O.Pose(body, turns, body.clips["Idle"][0]["Hips"][0], turns["Hips"])
    # She draws breath before the hand reaches her cheek, then holds their gaze.
    look = ease(t / .78) * ease((LENGTH - t) / .86)
    breath = ease(t / .85) * ease((1.6 - t) / .65)
    pose.turn("Chest", O.turned((1, 0, 0), -8 * look - 4 * breath))
    pose.turn("Neck", O.turned((1, 0, 0), -15 * look))
    pose.turn("Head", O.turned((1, 0, 0), -26 * look - 3 * breath))
    head, q = pose.at["Head"]
    q = q @ body.cal["Head"][1].inverted()
    for side, amount, wrist, fingers, palm, pole in (
            ("Right", ease((t - .14) / .82) * ease((2.57 - t) / .93),
             head + q @ Vector((-.12, -.095, .12)), q @ Vector((.06, .93, .3)),
             q @ Vector((1, -.05, .05)), Vector((-1, -.75, .15))),
            ("Left", ease(t / .76) * ease((3.32 - t) / .9),
             pose.at["Hips"][0] + Vector((.205, .09, .06)),
             Vector((-.35, -.9, .35)), Vector((-1, .4, .2)), Vector((1, -.25, -.6)))):
        hand = side + "Hand"
        upper, lower = side + "UpperArm", side + "LowerArm"
        pose.limb(upper, lower, hand, wrist, pole)
        pose.set_turn(hand, O.hand_turn(body, side, fingers, palm))
        share_turn(body, pose, side, .72)
        # Interpolate in joint space so the wrist follows the elbow through the lift.
        for bone in (upper, lower, hand):
            parent = pose.at[body.parent[bone]][1]
            local = parent.inverted() @ pose.at[bone][1]
            pose.set_turn(bone, parent @ turns[bone].slerp(local, amount))
        if amount > 0:
            O.close(body, pose, side, .13, amount)
    return pose, {}


def main():
    words = sys.argv[sys.argv.index("--") + 1:]
    model, said, folder = os.path.abspath(words[0]), words[1], os.path.abspath(words[2])
    os.makedirs(folder, exist_ok=True)
    with open(said, encoding="utf-8") as handle:
        read = json.load(handle)
    body = O.Body(read)
    rest = {n: Quaternion(b["rest"][3:]).normalized() for n, b in read["bones"].items()}
    body.rests = {n: rest[p].inverted() @ rest[n] if (p := body.parent[n]) else rest[n] for n in rest}
    O.solve = solve
    O.CLIPS["Oak_Call"] = lambda b: dict(length=LENGTH, loops=False, views=())
    O.make("Oak_Call", body, model, folder, False)


if __name__ == "__main__":
    main()
