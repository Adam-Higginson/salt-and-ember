"""The twins' jog and sprint, each on that twin's own bones (#1006).

    godot_console.exe --headless --path . res://tools/anim/sample_poses.tscn -- \
        PARTS_TRES POSES_JSON Cal Jog_Fwd Sprint
    blender -b --factory-startup --python tools/anim/run_clips.py -- MODEL_GLB POSES_JSON OUT_FOLDER twin_boy

PARTS_TRES is a trial copy of the twin's cast file with `Cal` in it (rail_clips.py says how to make it)
and Sprint pointing at ual1.glb, listed in whole_from_packs. What is changed, and why:
- The library's sprinter is bent double with his elbows in. Here only his stride is kept, under the jog's
  taller body and wider arms (TIP and the rest, below).
- His right leg twists 85 degrees between two frames, and smoothing that out slowed its foot to half the
  left one's. His left leg is clean, so both legs run on its foot's path, the right half a stride later.
- His toes go through the floor as they push off. Here they stay on it.
- His feet, and the jogger's, slow down and speed up under him while they are on the ground, which slides
  them 2 to 4 cm at every step. Here a foot that is down goes back at one pace, the ground's.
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

# The library's sprinter is bent double (32 degrees), his elbows clamped, sinking 12 cm at each step: on a
# child that is a dash for the toilet. Only his stride is kept. From the hips up it is the jog, tipped this
# much further forward, with the face kept up and the arms swung this much further each way, in degrees.
TIP = 7.0
ARMS = 16.0
# How much of his rise and fall is kept, and how much taller the hips ride, in metres.
BOUNCE, TALLER = 0.55, 0.015
# How far from the middle an ankle is, in metres, on the ground and at its highest. The library's lands
# 25 cm from the other one, which is a waddle: a runner's feet land almost on one line.
NARROW = (0.030, 0.055)
# A runner's hand is softly shut, and firmer in a sprint: this much of the twin's own fist
# (drink_clips.FISTS, whose knuckles line up) with the arm swung back, and forward. The thumb goes
# further, or it points where they are going.
SHUT = {"Jog_Fwd": (0.50, 0.68), "Sprint": (0.76, 0.90)}
THUMB = {"Jog_Fwd": (0.85, 1.0), "Sprint": (1.0, 1.0)}
# How much of the wrist's own bend is taken out: cocked back beside the chin, a hand looks like a paw.
STRAIGHT = 0.7
# The sprint starts this many frames later than the library's, for its left foot to land where the jog's
# does in the clip: whatever is keyed to the jog (the knife arm, the change of pace) then fits both.
LATER = 4
# How low the toes' joint may come, in metres: flat on the ground it is at .121.
SOLE = 0.115
# How many waves of the foot's path are kept: the library's hangs still as it lands and then snaps back.
WAVES = 3
# And of the joints' own turns, once the legs have been set on that path.
JOINT_WAVES = 5
# A foot is down while its toes are within this many metres of their lowest (as CharacterModel measures
# the pace of a run), and what holds it there is let go over this many frames after. LANDS is how much
# of it the frame before has: all of it would throw the foot out onto a knee snapped straight.
DOWN, LET_GO, LANDS = 0.02, 4, 0.5
# How much of its length a leg may use. A straight one snaps out of it.
REACH = 0.95
# How far the jogger's elbow opens as the hand comes forward, and the forearm turns the thumb in, with
# the arm back and forward, in degrees.
OPENS = {"Jog_Fwd": 12.0, "Sprint": 30.0}
THUMB_IN = (8.0, 24.0)
# Those fists are right hands. A left thumb folds about the mirror image of the right one's axis, and
# the girl's left knuckles sit elsewhere: hers are said again.
LEFT = {"twin_boy": {}, "twin_girl": dict(Middle=(52, 112, 45), Ring=(56, 103, 45), Little=(74, 112, 45))}

# The sprint's fingers aren't as tight as the fist those thumbs were folded over, and the tip stood out
# past the knuckles. These lie across the first fingers, at both ends of the swing, each hand its own.
SPRINT_THUMB = {
    "twin_boy": dict(Left=(8, 68, 65), Right=(8, 92, 34)),
    "twin_girl": dict(Left=(35, 55, 65), Right=(26, 68, 65)),
}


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
        low, high = min(p.y for p in at), max(p.y for p in at)
        out = NARROW[0] + (NARROW[1] - NARROW[0]) * (goal.y - low) / (high - low)
        goal.x = middle + (out if side == "Left" else -out)
        if side == "Right":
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


def easy_arm(body, pose, side, ahead, opens):
    """The jog's hands swing up to the chin, thumbs up: a knife in one stands like a torch. The elbow
    opens as the hand comes forward, and the forearm turns the thumb in."""
    fore, hand = side + "LowerArm", side + "Hand"
    pose.turn(fore, across(opens * ahead))
    along = (pose.at[hand][0] - pose.at[fore][0]).normalized()
    pose.turn(fore, Quaternion(along, math.radians((THUMB_IN[0] + (THUMB_IN[1] - THUMB_IN[0]) * ahead)
                                                   * (1 if side == "Left" else -1))))
    own = body.local(pose.at, hand)[1]
    pose.set_turn(hand, pose.at[fore][1] @ own.slerp(body.rests[hand], STRAIGHT))


def swung(body, side, share):
    """How far forward the jog's hand is that far through its stride, from 0 to 1. The sprint's arms are his."""
    jog = body.clips["Jog_Fwd"]
    ways = [f[side + "Hand"][0].z - f["Hips"][0].z for f in jog]
    at = share * (len(jog) - 1)
    low = min(int(at), len(jog) - 2)
    way = ways[low] + (ways[low + 1] - ways[low]) * (at - low)
    return (way - min(ways)) / (max(ways) - min(ways))


def sprinting(body, i):
    """The sprint before its legs are set: the jog's body at that point of the stride, on his hips' path."""
    frames, jog = body.clips["Sprint"], body.clips["Jog_Fwd"]
    share = i / (len(frames) - 1)
    turns = body.locals_of("Jog_Fwd", share * (len(jog) - 1) / O.FPS)
    path = smoothed([f["Hips"][0] for f in frames[:-1]], 2)
    hips, level = Vector(path[i % len(path)]), path[:, 1].mean()
    hips.x = path[:, 0].mean()
    hips.y = level + (hips.y - level) * BOUNCE + TALLER
    pose = O.Pose(body, turns, hips, turns["Hips"])
    pose.turn("Hips", across(TIP))
    pose.turn("Neck", across(-TIP * 0.7))
    for side in ("Left", "Right"):
        pose.turn(side + "UpperArm", across(-ARMS * (2 * swung(body, side, share) - 1)))
    return pose


def legs(body, frames):
    """Every leg joint's own turn, frame by frame, for the sprint."""
    path = footpath(body, frames)
    middle = sum(f["Hips"][0].x for f in frames[:-1]) / (len(frames) - 1)
    found = {side + n: [] for side in ("Left", "Right") for n in ("UpperLeg", "LowerLeg", "Foot", "Toes")}
    for i in range(len(frames) - 1):
        pose = sprinting(body, i)
        stride(body, pose, path, middle, i)
        for n, own in found.items():
            own.append(body.local(pose.at, n)[1])
    return {n: smoothed_turns(own, JOINT_WAVES) for n, own in found.items()}


def held(poses):
    """How far each ankle moves, frame by frame, for a foot that is down to go straight back at the one
    pace: {side: [(sideways, along), ...]}. The poses are one time round."""
    count, downs, toes = len(poses), {}, {}
    for side in ("Left", "Right"):
        at = np.array([pose.at[side + "Toes"][0] for pose in poses])
        low = at[:, 1] < at[:, 1].min() + DOWN
        first = next(i for i in range(count) if low[i] and not low[i - 1])
        run = [first + k for k in range(count) if all(low[(first + j) % count] for j in range(k + 1))]
        # From the frame before, for it to come down already going back with the ground.
        downs[side] = [first - 1] + run
        toes[side] = at
    # The pace that asks least of the legs.
    paces = []
    for side, run in downs.items():
        share = [LANDS] + [1.0] * (len(run) - 1)
        paces.append(np.polyfit(range(len(run)), toes[side][[i % count for i in run], 2], 1, w=share)[0])
    pace, out = np.mean(paces), {}
    for side, run in downs.items():
        at = toes[side][[i % count for i in run]]
        along = pace * np.arange(len(run))
        along += np.mean(at[1:, 2] - along[1:])
        move = np.stack([at[1:, 0].mean() - at[:, 0], along - at[:, 2]], axis=1)
        move[0, 1] *= LANDS
        out[side] = np.zeros((count, 2))
        for k in range(len(run) + LET_GO):
            gone = 1 - max(k - len(run) + 1, 0) / (LET_GO + 1)
            out[side][(run[0] + k) % count] = move[min(k, len(run) - 1)] * gone * gone * (3 - 2 * gone)
    return out


def hold(body, pose, moves, i):
    """Moves both ankles by that, each foot turned and each knee pointing as it was."""
    for side, move in moves.items():
        aside, along = move[i % len(move)]
        turns = {n: pose.at[side + n][1].copy() for n in ("Foot", "Toes")}
        hip, knee, ankle = (pose.at[side + n][0].copy() for n in ("UpperLeg", "LowerLeg", "Foot"))
        out = knee - hip.lerp(ankle, (knee - hip).length / ((knee - hip).length + (ankle - knee).length))
        pose.limb(side + "UpperLeg", side + "LowerLeg", side + "Foot", ankle + Vector((aside, 0, along)), out)
        for n, q in turns.items():
            pose.set_turn(side + n, q)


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

        def running(at, i, t, frames=frames, name=name):
            turns = at.locals_of(name, t)
            if name == "Jog_Fwd":
                return O.Pose(at, turns, frames[i]["Hips"][0], turns["Hips"])
            pose = sprinting(at, i)
            turns = {n: at.local(pose.at, n)[1] for n in at.order}
            turns.update({n: qs[i % len(qs)] for n, qs in run.items()})
            return O.Pose(at, turns, pose.at["Hips"][0], pose.at["Hips"][1])

        moves = held([running(body, i, i / O.FPS) for i in range(len(frames) - 1)])

        def solve(at, _spec, t, frames=frames, name=name, running=running, moves=moves):
            i = min(int(round(t * O.FPS)), len(frames) - 1)
            pose = running(at, i, t)
            hold(at, pose, moves, i)
            for side in ("Left", "Right"):
                ahead = swung(at, side, i / (len(frames) - 1))
                easy_arm(at, pose, side, ahead, OPENS[name])
                fist, axis = fist_of(who, side)
                if name == "Sprint":
                    fist["Thumb"] = SPRINT_THUMB[who][side]
                shut = {}
                for finger, bends in fist.items():
                    low, high = (THUMB if finger == "Thumb" else SHUT)[name]
                    shut[finger] = [bend * (low + (high - low) * ahead) for bend in bends]
                D.bend_fingers(at, pose, side, shut, axis)
            return pose, {}

        O.solve = solve
        O.CLIPS[name] = lambda _body, frames=frames: dict(
            length=(len(frames) - 1) / O.FPS, views=(), loops=True)
        O.make(name, body, model, folder, False)


if __name__ == "__main__":
    main()
