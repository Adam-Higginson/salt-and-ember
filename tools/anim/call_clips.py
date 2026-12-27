"""Nell calls the twins up for supper, leaning on the rail above the jetty (#1006).

    godot_console.exe --headless --path . res://tools/anim/sample_poses.tscn -- \
        PARTS_WITH_CAL.tres POSES_JSON Cal Call_Out
    blender -b --factory-startup --python tools/anim/call_clips.py -- MODEL_GLB POSES_JSON OUT_FOLDER

Her lean, her legs and the arm on the rail are the bought Call_Out's own. What it did with the
other hand read as mopping her brow. Here it cups her mouth for the shout, goes up, and beckons
twice, the second time smaller. The film (opening_cinematic.dlg, `dinner_bell`) shows her from 0.25 s
to 2.25 s, so all of it is over by then, and it comes round to where it began.

Always give it the poses of the bought clip, or the lean is taken from its own last result.
Places are metres in her own space: x to her left, y up, z ahead.
"""

import json
import math
import os
import sys

from mathutils import Quaternion, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import opening_clips as O  # noqa: E402
from drink_clips import share_turn  # noqa: E402
from rail_clips import relaxed  # noqa: E402

LENGTH = 3.0
# Her lips from the head's joint, in the head's own upright space.
LIPS = Vector((0, .035, .125))
SIDE = "Right"
# How much of the cupped hand there is: the rest is the beckoning one.
CUP = [(0, 1), (.98, 1), (1.36, 0), (2.36, 0), (2.8, 1), (3.0, 1)]
# How far the arm is drawn in, 0 to 1. It is thrown out past where it will hang, and comes in quicker.
DRAWN = [(0, .3), (1.0, .3), (1.42, 0), (1.72, 1), (1.98, .18), (2.22, .9), (2.5, .6), (3.0, .3)]
# The breath in, the shout, and what is left of it: degrees back in the chest and the chin.
CHEST = [(0, 0), (.16, -4), (.38, 3), (.85, 2), (1.4, -4), (1.72, 1), (2.0, -2), (2.3, .5), (3.0, 0)]
CHIN = [(0, -3), (.16, -2), (.36, -13), (.84, -11), (1.2, -5), (1.72, -10), (2.0, -6), (2.24, -9), (3.0, -3)]
TILT = [(0, 0), (.9, 0), (1.5, 6), (2.2, 4), (3.0, 0)]


def between(one, two, u):
    return tuple(a.lerp(b, u) for a, b in zip(one, two))


def cup(pose, shake):
    """The hand a wall beside the mouth, edge-on from in front: the film looks up at her, and a palm
    turned any further round hid her whole face."""
    at, turn = pose.at["Head"][0], pose.at["Head"][1] @ pose.b.cal["Head"][1].inverted()
    wrist = at + turn @ (LIPS + Vector((-.112, -.130 + shake, -.005)))
    return wrist, turn @ Vector((.06, .93, .30)), turn @ Vector((1, -.05, .05)), Vector((-1, -.75, .15))


def beckon(pose, drawn):
    """Out over the rail to them with the palm up, and in to her shoulder with it turned to her."""
    shoulder = pose.at[SIDE + "UpperArm"][0]
    out = (shoulder + Vector((-.13, .30, .27)), Vector((-.18, .88, .55)), Vector((.25, .45, -.75)), Vector((-1, -.55, .1)))
    drawn_in = (shoulder + Vector((-.13, .14, .16)), Vector((.12, .95, -.18)), Vector((.25, .1, -.95)), Vector((-.8, -1, .2)))
    wrist, fingers, palm, pole = between(out, drawn_in, drawn)
    # Up and over on the way, never straight there and back.
    wrist.y += .05 * math.sin(math.pi * min(1, max(0, drawn)))
    return wrist, fingers, palm, pole


def solve(body, spec, t):
    frames = body.clips["Call_Out"]
    # A held lean, breathing with a little of the clip's own sway.
    lean = 0.12 + 0.10 * math.sin(math.tau * t / LENGTH)
    turns = body.locals_of("Call_Out", lean)
    pose = O.Pose(body, turns, frames[int(lean * O.FPS)]["Hips"][0], turns["Hips"])
    left = {n: pose.at[n] for n in ("LeftHand", "LeftLowerArm")}
    pose.turn("Chest", O.turned((1, 0, 0), O.curve(CHEST, t)))
    # The hand on the rail stays on it while she breathes.
    pose.limb("LeftUpperArm", "LeftLowerArm", "LeftHand", left["LeftHand"][0], left["LeftLowerArm"][0] - pose.at["LeftUpperArm"][0])
    pose.set_turn("LeftHand", left["LeftHand"][1])
    pose.turn("Neck", O.turned((1, 0, 0), O.curve(CHIN, t - .03) * .4))
    pose.turn("Head", O.turned((1, 0, 0), O.curve(CHIN, t) * .6) @ O.turned((0, 0, 1), O.curve(TILT, t)))
    share = O.curve(CUP, t)
    # The wrist arrives first and the fingers trail it.
    late = O.curve(CUP, t - .05)
    held, beck = cup(pose, .004 * math.sin(math.tau * 3 * t)), beckon(pose, O.curve(DRAWN, t))
    trail = beckon(pose, O.curve(DRAWN, max(0, t - .05)))
    wrist, pole = beck[0].lerp(held[0], share), beck[3].lerp(held[3], share)
    # From mouth to air the hand goes round in front of the shoulder, not through the face.
    wrist += Vector((-.06, 0, .05)) * math.sin(math.pi * min(1, max(0, share)))
    short = pose.limb(SIDE + "UpperArm", SIDE + "LowerArm", SIDE + "Hand", wrist, pole)
    one, two = (O.hand_turn(body, SIDE, each[1], each[2]) for each in (trail, held))
    pose.set_turn(SIDE + "Hand", one.slerp(two, min(1, max(0, late))))
    share_turn(body, pose, SIDE, .7)
    relaxed(body, pose, SIDE)
    beckoning = .10 + .32 * O.curve(DRAWN, max(0, t - .08))
    O.close(body, pose, SIDE, beckoning * (1 - late) + .13 * late, 1.0)
    return pose, {SIDE + "Hand": short}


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
    O.CLIPS["Call_Out"] = lambda b: dict(length=LENGTH, loops=True, views=())
    O.make("Call_Out", body, model, folder, False)


if __name__ == "__main__":
    main()
