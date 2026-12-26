"""The hands of the climb over the rail (#993). The body, legs and head are Climb_Over's own, from
climb_clips.py; the arms, wrists and fingers are said again here, on each twin's own bones.

    godot_console.exe --headless --path . res://tools/anim/sample_poses.tscn -- \
        res://data/characters/cast/twin_boy.tres POSES_JSON Cal Climb_Over Idle
    blender -b --factory-startup --python tools/anim/rail_clips.py -- MODEL_GLB POSES_JSON OUT_FOLDER
    blender -b --factory-startup --python tools/anim/mend_pops.py -- OUT_FOLDER/Climb_Over.glb MENDED_GLB Climb_Over
    py tools/character/clip.py add twin_boy Climb_Over MENDED_GLB --kind=meshy_fingers

The mending is not optional: laying the hands on the rail leaves one-frame jumps in the arms and fingers.

Cal is not among the approved clips: make it first (run opening_clips.py with the clip name Cal
and clip.py add it), and sample with that candidate's parts, or the hands come out turned about.

It can be run again on its own result: only what it says itself is changed.

From the rungs each hand comes up onto the rail and lies flat on top, where it stays while the body
is pushed up past it. The twins' arms are 33 cm long and the body goes on to stand on the rail, so
the hands leave it at about three quarters of a second: out for balance, and down to their sides.

Places on the rail are said as the game has them: metres inboard of the rail's middle and above its
top, which is flat from 35 cm outboard to 10 cm inboard. OVER is where the body's feet are, and must
say the same as ladder_climb.gd's OVER_PATH.
"""

import json
import math
import os
import sys

from mathutils import Quaternion, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import opening_clips as O  # noqa: E402
from climb_clips import OVER, along  # noqa: E402
from drink_clips import LOOSE, share_turn  # noqa: E402

LENGTH = 92 / 30
SIDES = {"Left": 1, "Right": -1}
# The game starts the body this far outboard of OVER's first place, where it hung on the ladder,
# and brings it on to the path by these times: (seconds, how much of the way is done).
HANGS_OUT = 0.28
JOINS = [(0.0, 0.0), (0.033, 0.04), (0.067, 0.25), (0.1, 0.55), (0.133, 0.82), (0.2, 1.0)]
# Where each wrist is on its way up from the rungs, as it is seen: seconds, inboard, above, and out
# from the middle of the body, wide on the way so no arm crosses the face. The last is where it
# lies, a palm's thickness over the rail. The right hand is on the higher rung and goes first.
REACH = {
    "Right": [(0.0, -0.40, -0.33, 0.135), (0.13, -0.40, 0.07, 0.235),
              (0.28, -0.235, 0.034, 0.135)],
    "Left": [(0.0, -0.45, -0.61, 0.135), (0.14, -0.45, -0.20, 0.23),
             (0.28, -0.40, 0.07, 0.235), (0.42, -0.235, 0.034, 0.135)],
}
# How much further out the elbow goes while the hand is in the air on the way up.
ELBOW_WIDE = 0.8
# The fingers are open again this soon after leaving the rung.
OPENED = 0.12
# When each hand begins to leave the rail, and how long it takes to be free of it.
LEAVES = {"Right": 0.70, "Left": 0.76}
PEEL = 0.34
# The most a wrist is bent back under the body's weight, in degrees. Past it the heel of the hand
# comes up off the wood and the weight goes on to the knuckles.
BENT_BACK = 72.0
ELBOW_ON_RAIL = Vector((0.2, -0.3, -1.0))
# How a hand lies on the rung it starts from, as ladder_climb.gd has it: the way its fingers and
# its palm point, how much it is shut round it, and for how long any of that lasts.
RUNG_FINGERS, RUNG_PALM = Vector((0, 1, 0.35)), Vector((0, -0.35, 1))
RUNG_SHUT = (50.0, 70.0, 40.0)
ON_RUNG = 0.22
# Free of the rail, the wrist from the shoulder: seconds, outwards, up, ahead. The two are not a
# pair: the right is later and keeps in closer. Both float up as the body drops to the deck.
FREE = {
    "Left": [(0.7, 0.09, -0.25, 0.14), (1.05, 0.13, -0.23, 0.08), (1.45, 0.15, -0.22, 0.03),
             (1.8, 0.14, -0.21, 0.03), (2.1, 0.16, -0.15, 0.05), (2.45, 0.11, -0.26, 0.07),
             (3.07, 0.07, -0.31, 0.04)],
    "Right": [(0.7, 0.08, -0.25, 0.14), (1.1, 0.10, -0.25, 0.09), (1.55, 0.12, -0.24, 0.04),
              (1.9, 0.11, -0.23, 0.02), (2.2, 0.13, -0.17, 0.04), (2.55, 0.09, -0.27, 0.06),
              (3.07, 0.07, -0.31, 0.04)],
}
# Then it becomes Idle's own arm, so nothing moves when the clip is over.
SETTLES = (2.35, 3.0)
# The thumb, as fingers are in LOOSE: it lies easy beside them.
EASY = dict(LOOSE, Thumb=(8, 10, 8))


def rail_point(t, inboard, above, sideways):
    """A place on the rail, in the character's own space at this moment."""
    feet, height = along(OVER, t)
    return Vector((sideways, above - height, inboard - feet))


def aim(pose, bone, child, way):
    """Turns a bone so that the joint after it lies that way."""
    now = pose.at[child][0] - pose.at[bone][0]
    pose.turn(bone, now.rotation_difference(way))


def relaxed(body, pose, side):
    """The fingers as a resting hand has them: a little curled, more towards the last."""
    turn = pose.at[side + "Hand"][1] @ body.cal[side + "Hand"][1].inverted()
    wrist = body.cal[side + "Hand"][0]
    ahead = body.cal[side + "MiddleProximal"][0] - wrist
    across = body.cal[side + "IndexProximal"][0] - body.cal[side + "LittleProximal"][0]
    out = ahead.cross(across) * SIDES[side]
    axis = (turn @ ahead.cross(out)).normalized()
    for finger in O.FINGERS:
        total = 0.0
        for part, angle in zip(("Proximal", "Intermediate", "Distal"), EASY[finger]):
            total += angle
            name = side + finger + part
            pose.set_turn(name, O.turned(axis, total) @ turn @ body.cal[name][1])
    for part in ("Metacarpal", "Proximal", "Distal"):
        name = side + "Thumb" + part
        pose.set_turn(name, turn @ body.cal[name][1])


def shut(body, pose, side, weight):
    """The fingers still hooked over the rung they are leaving."""
    if weight <= 0:
        return
    turn = pose.at[side + "Hand"][1] @ body.cal[side + "Hand"][1].inverted()
    wrist = body.cal[side + "Hand"][0]
    ahead = body.cal[side + "MiddleProximal"][0] - wrist
    across = body.cal[side + "IndexProximal"][0] - body.cal[side + "LittleProximal"][0]
    out = ahead.cross(across) * SIDES[side]
    axis = (turn @ ahead.cross(out)).normalized()
    for finger in O.FINGERS:
        total = 0.0
        for part, angle in zip(("Proximal", "Intermediate", "Distal"), RUNG_SHUT):
            total += angle
            name = side + finger + part
            goal = O.turned(axis, total) @ turn @ body.cal[name][1]
            pose.set_turn(name, pose.at[name][1].slerp(goal, weight))


def flat(pose, side, weight):
    """The fingers laid along the top of the rail, the thumb beside them and in towards the other."""
    if weight <= 0:
        return
    out = SIDES[side]
    for index, finger in enumerate(O.FINGERS):
        splay = out * (index - 1.2) * 0.05
        for part, child, down in (("Proximal", "Intermediate", 0.02), ("Intermediate", "Distal", 0.3)):
            bone, after = side + finger + part, side + finger + child
            now = (pose.at[after][0] - pose.at[bone][0]).normalized()
            aim(pose, bone, after, now.slerp(Vector((splay, -down, 1)).normalized(), weight))
    # Mostly from its outer joint: its root turned that far drags the skin of the palm with it.
    for bone, child, share in ((side + "ThumbMetacarpal", side + "ThumbProximal", 0.3),
                               (side + "ThumbProximal", side + "ThumbDistal", 0.6)):
        now = (pose.at[child][0] - pose.at[bone][0]).normalized()
        aim(pose, bone, child, now.slerp(Vector((-out * 0.75, -0.12, 0.65)).normalized(), weight * share))


def on_rail(body, pose, side, t):
    """The arm with its hand on the rail, or on the way up to it: (wrist, elbow's way, hand's turn)."""
    out = SIDES[side]
    inboard, above, wide = along(REACH[side], min(t, REACH[side][-1][0]))
    lands = REACH[side][-1][0]
    lay = O.ease((t - (lands - 0.14)) / 0.14)
    short_of_path = HANGS_OUT * (1.0 - O.curve(JOINS, t))
    goal = rail_point(t, inboard + short_of_path, above, out * wide)
    # Tried on a copy: how far the heel of the hand has to come up for the wrist to be a real one.
    shoulder = pose.at[side + "UpperArm"][0]
    elbow_out = ELBOW_ON_RAIL.x + ELBOW_WIDE * (1.0 - lay)
    pole = Vector((out * elbow_out, ELBOW_ON_RAIL.y, ELBOW_ON_RAIL.z))
    tip = 0.0
    while True:
        lifted = goal + Vector((0, math.sin(math.radians(tip)) * 0.07, 0)) * lay
        trial = O.Pose.__new__(O.Pose)
        trial.b, trial.at = body, dict(pose.at)
        trial.limb(side + "UpperArm", side + "LowerArm", side + "Hand", lifted, pole)
        fore = (trial.at[side + "Hand"][0] - trial.at[side + "LowerArm"][0]).normalized()
        # Mostly ahead, and a little the way the forearm comes from, or the wrist cocks sideways.
        ahead = Vector((out * 0.12, 0, 1)).normalized()
        heading = ahead.lerp(Vector((fore.x, 0, fore.z)), 0.55).normalized()
        fingers = heading * math.cos(math.radians(tip)) + Vector((0, -math.sin(math.radians(tip)), 0))
        if math.degrees(fore.angle(fingers)) <= BENT_BACK or tip >= 40:
            break
        tip += 2.5
    # Coming up, the hand carries on in the line of the arm; it lies flat as it arrives.
    easy = fore.slerp(fingers, lay)
    palm = Vector((-out * 0.6 * (1 - lay), -1 * lay - 0.2 * (1 - lay), (1 - lay) * 0.6))
    # And at the start it is still the hand that held the rung.
    held = 1.0 - O.ease(t / ON_RUNG)
    if held > 0:
        rung = RUNG_FINGERS.normalized()
        bend = math.degrees(fore.angle(rung))
        easy = easy.slerp(fore.slerp(rung, min(1.0, BENT_BACK / max(bend, 1))), held)
        palm = palm.lerp(RUNG_PALM, held)
    return lifted, pole, O.hand_turn(body, side, easy, palm), (shoulder - lifted).length


def free(body, pose, side, t):
    """The arm in the air: the same three, for a hand that goes where the forearm does."""
    out = SIDES[side]
    x, y, z = along(FREE[side], t)
    goal = pose.at[side + "UpperArm"][0] + Vector((out * x, y, z))
    # Coming down, the elbows go back rather than out round the knees.
    pole = Vector((out * (0.45 - 0.3 * O.ease((t - 1.8) / 0.4)), -0.35, -1.0))
    trial = O.Pose.__new__(O.Pose)
    trial.b, trial.at = body, dict(pose.at)
    trial.limb(side + "UpperArm", side + "LowerArm", side + "Hand", goal, pole)
    fore = (trial.at[side + "Hand"][0] - trial.at[side + "LowerArm"][0]).normalized()
    inward = Vector((-out, 0.1, 0))
    # A touch of a bend towards the palm, as a loose hand hangs.
    fingers = fore.slerp(inward.normalized(), 0.1)
    return goal, pole, O.hand_turn(body, side, fingers, inward)


def solve(body, spec, t):
    turns = body.locals_of("Climb_Over", t)
    frames = body.clips["Climb_Over"]
    at = min(max(t * O.FPS, 0), len(frames) - 1)
    i = int(at)
    hips = frames[i]["Hips"][0].lerp(frames[min(i + 1, len(frames) - 1)]["Hips"][0], at - i)
    pose = O.Pose(body, turns, hips, turns["Hips"])
    missed = {}
    idle = body.locals_of("Idle", 0)
    for side in SIDES:
        lands, leaves = REACH[side][-1][0], LEAVES[side]
        gone = O.ease((t - leaves) / PEEL)
        if gone <= 0:
            wrist, pole, turn, far = on_rail(body, pose, side, t)
            # The fingers open out as the hand reaches, before it gets there.
            weight = O.ease((t - (lands - 0.2)) / 0.16)
        else:
            wrist, pole, turn = free(body, pose, side, t)
            weight = 0.0
            if gone < 1:
                was_wrist, was_pole, was_turn, _ = on_rail(body, pose, side, t)
                wrist = was_wrist.lerp(wrist, gone)
                wrist.y += 0.05 * math.sin(math.pi * gone)
                pole = was_pole.lerp(pole, gone)
                turn = was_turn.slerp(turn, gone)
                # The fingers are the last to leave the wood.
                weight = 1.0 - O.ease((t - leaves) / (PEEL * 0.6))
        short = pose.limb(side + "UpperArm", side + "LowerArm", side + "Hand", wrist, pole)
        if t > lands and gone <= 0:
            missed[side + "Hand"] = short
        pose.set_turn(side + "Hand", turn)
        share_turn(body, pose, side, 0.75)
        relaxed(body, pose, side)
        shut(body, pose, side, 1.0 - O.ease(t / OPENED))
        flat(pose, side, weight)
        settle = O.ease((t - SETTLES[0]) / (SETTLES[1] - SETTLES[0]))
        if settle > 0:
            for name in [side + part for part in ("Shoulder", "UpperArm", "LowerArm", "Hand")] \
                    + [n for n in body.order if n.startswith(side) and n != side + "Hand"
                       and any(f in n for f in O.FINGERS + ("Thumb",))]:
                up = pose.at[body.parent[name]][1]
                now = up.inverted() @ pose.at[name][1]
                pose.set_turn(name, up @ now.slerp(idle[name], settle))
    return pose, missed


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
    O.CLIPS["Climb_Over"] = lambda b: dict(length=LENGTH, views=())
    O.make("Climb_Over", body, model, folder, False)


if __name__ == "__main__":
    main()
