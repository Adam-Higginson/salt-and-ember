"""The twins' jog and sprint, each on that twin's own bones (#1006).

    godot_console.exe --headless --path . res://tools/anim/sample_poses.tscn -- \
        PARTS_TRES POSES_JSON Cal Jog_Fwd Sprint
    blender -b --factory-startup --python tools/anim/run_clips.py -- MODEL_GLB POSES_JSON OUT_FOLDER twin_boy

PARTS_TRES is a trial copy of the twin's cast file with `Cal` in it (rail_clips.py says how to make it)
and Sprint pointing at ual1.glb, listed in whole_from_packs. What is changed, and why:
- The library's sprinter runs head down, watching the ground. Here they look where they're going.
- His right leg twists 85 degrees between two frames, and smoothing that out slowed its foot to half the
  left one's. His left leg is clean, so both legs run on its foot's path, the right half a stride later.
- His toes go through the floor as they push off. Here they stay on it.
- He points a finger, and the bought jog has no fingers at all. Here both have a runner's hand.
"""

import json
import math
import os
import sys

import numpy as np
from mathutils import Quaternion, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import drink_clips as D  # noqa: E402
import opening_clips as O  # noqa: E402

# How far the face comes up, in degrees, at the neck and then at the head.
LIFT = {"Neck": 10.0, "Head": 22.0}
# A runner's hand is softly shut: this much of the twin's own fist (drink_clips.FISTS, whose knuckles line
# up) with the arm swung back, and forward. The thumb goes further, or it points where they are going.
SHUT = (0.50, 0.68)
THUMB = (0.85, 1.0)
# The sprint starts this many frames later than the library's, for its left foot to land where the jog's
# does in the clip: whatever is keyed to the jog (the knife arm, the change of pace) then fits both.
LATER = 4
# How low the toes' joint may come, in metres: flat on the ground it is at .121.
SOLE = 0.115
# How many waves of the foot's path are kept: the library's hangs still as it lands and then snaps back.
WAVES = 3
# And of the joints' own turns, once the legs have been set on that path.
JOINT_WAVES = 5
# How much of its length a leg may use. A straight one snaps out of it.
REACH = 0.95
# How far the jogger's elbow opens as the hand comes forward, and the forearm turns the thumb in, with
# the arm back and forward, in degrees.
OPENS = 26.0
THUMB_IN = (15.0, 50.0)
# Those fists are right hands. A left thumb folds about the mirror image of the right one's axis, and
# the girl's left knuckles sit elsewhere: hers are said again.
LEFT = {"twin_boy": {}, "twin_girl": dict(Middle=(52, 112, 45), Ring=(56, 103, 45), Little=(74, 112, 45))}


def fist_of(who, side):
    fist = dict(D.FISTS[who], **(LEFT[who] if side == "Left" else {}))
    axis = fist.pop("axis").normalized()
    if side == "Left":
        axis.y, axis.z = -axis.y, -axis.z
    return fist, axis


def across(degrees):
    return Quaternion((1, 0, 0), math.radians(degrees))


def mirrored(q):
    return Quaternion((q.w, q.x, -q.y, -q.z))


def smoothed(values, waves):
    """A value that goes round, once a cycle, as its slowest few waves: no stutter, and no seam."""
    waved = np.fft.rfft(np.array(values), axis=0)
    waved[waves + 1:] = 0
    return np.fft.irfft(waved, n=len(values), axis=0)


def smoothed_turns(qs, waves):
    for before, q in zip(qs, qs[1:]):
        if before.dot(q) < 0:
            q.negate()
    return [Quaternion(q).normalized() for q in smoothed(qs, waves)]


def footpath(body, frames):
    """The left foot's way round, frame by frame: where its ankle is, and how the foot and toes are turned."""
    frames = frames[:-1]
    at = [Vector(p) for p in smoothed([f["LeftFoot"][0] for f in frames], WAVES)]
    turns = {n: smoothed_turns([f["Left" + n][1] @ body.cal["Left" + n][1].inverted() for f in frames], WAVES)
             for n in ("Foot", "Toes")}
    return at, turns


def stride(body, pose, path, middle, i):
    """Both legs on that path: the knees follow, always bending ahead."""
    at, turned = path
    for side in ("Left", "Right"):
        now = (i + (0 if side == "Left" else len(at) // 2)) % len(at)
        goal, turns = at[now].copy(), {n: qs[now] for n, qs in turned.items()}
        if side == "Right":
            goal.x = 2 * middle - goal.x
            turns = {n: mirrored(q) for n, q in turns.items()}
        hip, knee, ankle = (pose.at[side + n][0].copy() for n in ("UpperLeg", "LowerLeg", "Foot"))
        most = ((knee - hip).length + (ankle - knee).length) * REACH
        for _again in range(2):
            if (goal - hip).length > most:
                goal = hip + (goal - hip).normalized() * most
            pose.limb(side + "UpperLeg", side + "LowerLeg", side + "Foot", goal, O.AHEAD)
            for n, q in turns.items():
                pose.set_turn(side + n, q @ body.cal[side + n][1])
            goal.y += max(0.0, SOLE - pose.at[side + "Toes"][0].y)


def easy_arm(pose, side, ahead):
    """The jog's hands swing up to the chin, thumbs up: a knife in one stands like a torch. The elbow
    opens as the hand comes forward, and the forearm turns the thumb in."""
    fore, hand = side + "LowerArm", side + "Hand"
    pose.turn(fore, across(OPENS * ahead))
    along = (pose.at[hand][0] - pose.at[fore][0]).normalized()
    pose.turn(fore, Quaternion(along, math.radians((THUMB_IN[0] + (THUMB_IN[1] - THUMB_IN[0]) * ahead)
                                                   * (1 if side == "Left" else -1))))


def legs(body, frames):
    """Every leg joint's own turn, frame by frame, for the sprint."""
    path = footpath(body, frames)
    middle = sum(f["Hips"][0].x for f in frames[:-1]) / (len(frames) - 1)
    found = {side + n: [] for side in ("Left", "Right") for n in ("UpperLeg", "LowerLeg", "Foot", "Toes")}
    for i, frame in enumerate(frames[:-1]):
        turns = body.locals_of("Sprint", i / O.FPS)
        pose = O.Pose(body, turns, frame["Hips"][0], turns["Hips"])
        stride(body, pose, path, middle, i)
        for n, own in found.items():
            own.append(body.local(pose.at, n)[1])
    return {n: smoothed_turns(own, JOINT_WAVES) for n, own in found.items()}


def main():
    words = sys.argv[sys.argv.index("--") + 1:]
    model, said, folder = os.path.abspath(words[0]), words[1], os.path.abspath(words[2])
    os.makedirs(folder, exist_ok=True)
    with open(said, encoding="utf-8") as handle:
        read = json.load(handle)
    body = O.Body(read)
    rest = {n: Quaternion(b["rest"][3:]).normalized() for n, b in read["bones"].items()}
    body.rests = {n: rest[p].inverted() @ rest[n] if (p := body.parent[n]) else rest[n] for n in rest}
    who = words[3]
    round_ = body.clips["Sprint"][:-1]
    round_ = round_[-LATER:] + round_[:-LATER]
    body.clips["Sprint"] = round_ + round_[:1]
    run = legs(body, body.clips["Sprint"])
    for name in ("Jog_Fwd", "Sprint"):
        frames = body.clips[name]

        def solve(at, _spec, t, frames=frames, name=name):
            turns = at.locals_of(name, t)
            i = min(int(round(t * O.FPS)), len(frames) - 1)
            if name == "Sprint":
                turns.update({n: qs[i % len(qs)] for n, qs in run.items()})
            pose = O.Pose(at, turns, frames[i]["Hips"][0], turns["Hips"])
            if name == "Sprint":
                for n, up in LIFT.items():
                    pose.turn(n, across(-up))
            for side in ("Left", "Right"):
                ways = [f[side + "Hand"][0].z - f["Hips"][0].z for f in frames]
                ahead = (ways[i] - min(ways)) / (max(ways) - min(ways))
                if name == "Jog_Fwd":
                    easy_arm(pose, side, ahead)
                fist, axis = fist_of(who, side)
                shut = {}
                for finger, bends in fist.items():
                    low, high = THUMB if finger == "Thumb" else SHUT
                    shut[finger] = [bend * (low + (high - low) * ahead) for bend in bends]
                D.bend_fingers(at, pose, side, shut, axis)
            return pose, {}

        O.solve = solve
        O.CLIPS[name] = lambda _body, frames=frames: dict(
            length=(len(frames) - 1) / O.FPS, views=(), loops=True)
        O.make(name, body, model, folder, False)


if __name__ == "__main__":
    main()
