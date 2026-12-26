"""Lays a twin's hands on top of their own trousers, measured against their skin (#1068).

    py tools/anim/lap_solve.py DUMP OUT.npz

DUMP is what tools/anim/skin_dump.gd wrote of one twin's clips as the game plays them now. OUT.npz
holds, for each clip and frame, how far each arm and finger bone turns from where it was, for
tools/anim/lap_fit.py to write into the clips in Blender. Nothing else of a clip moves.

The hand's shape is worked out once, on a still sitting frame: its pitch and roll on the thigh, and
each finger bent until its pad rests on the cloth, within what a resting hand does. Every frame then
puts that hand on its thigh wherever the thigh is, bends the arm to reach it, and lifts it by what
a fold of cloth asks for.
"""

import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from skin_room import SIDES, Dump, Surface, samples  # noqa: E402

FPS = 30.0
UP = np.array([0.0, 1.0, 0.0])
# Where each hand lies: how far from hip to knee the wrist is, and the fingers' aim, how far
# inwards they turn, and how long one small stir takes, in seconds. Not alike, so the two
# never move as one.
LAP = {"Left": (0.44, 0.80, 0.03, 4.3), "Right": (0.40, 0.76, 0.07, 5.7)}
# How far the hand creeps along the thigh and back, as a share of the thigh.
STIR = 0.02
# How far the wrist may lie to the outside or inside of its thigh, in metres.
ASIDE = (-0.012, 0.022)
# How each finger of a resting hand is bent, in degrees at its three joints: more each, index to
# little, and never alike.
CURL = {"Index": (6.0, 16.0, 9.0), "Middle": (9.0, 20.0, 11.0),
        "Ring": (12.0, 24.0, 13.0), "Little": (15.0, 26.0, 15.0)}
THUMB = (3.0, 7.0, 9.0)
JOINTS = ("Proximal", "Intermediate", "Distal")
THUMB_JOINTS = ("Metacarpal", "Proximal", "Distal")
# How much further a knuckle may bend or lift to find the cloth, in degrees.
FIND = (-18.0, 18.0)
# How deep a hand may press, and how high it may ride, before it is moved, in metres.
PRESS, RIDE = 0.0015, 0.0030
# The share of a turn of the hand that the forearm takes, so the wrist doesn't wring.
FOREARM = 0.6
# How deep the solver believes a corner is inside without checking, in metres.
SURE = 0.03
# The farthest an arm reaches, as a share of its length: never locked straight.
REACH = 0.985


def unit(v):
    return v / np.linalg.norm(v)


def about(axis, degrees):
    x, y, z = unit(axis)
    c, s = np.cos(np.radians(degrees)), np.sin(np.radians(degrees))
    k = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]])
    return np.eye(3) * c + k * s + np.outer([x, y, z], [x, y, z]) * (1 - c)


def between(a, b):
    """The least turn that takes direction a to direction b."""
    a, b = unit(a), unit(b)
    axis = np.cross(a, b)
    size = np.linalg.norm(axis)
    if size < 1e-9:
        return np.eye(3)
    return about(axis, np.degrees(np.arctan2(size, a @ b)))


def twist_about(turn, axis):
    """The part of a turn that is about axis, in degrees."""
    w = np.sqrt(max(1.0 + np.trace(turn), 0.0)) / 2.0
    if w < 1e-6:
        return 180.0
    v = np.array([turn[2, 1] - turn[1, 2], turn[0, 2] - turn[2, 0], turn[1, 0] - turn[0, 1]]) / (4 * w)
    return np.degrees(2 * np.arctan2(v @ unit(axis), w))


def turn_of(m):
    u, _, vt = np.linalg.svd(m[:3, :3])
    return u @ vt


def toward(a, b, part):
    """Part of the way from turn a to turn b."""
    d = b @ a.T
    angle = np.arccos(np.clip((np.trace(d) - 1) / 2, -1, 1))
    if angle < 1e-6:
        return b
    axis = np.array([d[2, 1] - d[1, 2], d[0, 2] - d[2, 0], d[1, 0] - d[0, 1]])
    return about(axis, np.degrees(angle) * part) @ a


def eased(low, high, value):
    part = min(max((value - low) / (high - low), 0.0), 1.0)
    return part * part * (3 - 2 * part)


def hand_frame(fingers, back):
    """Axes of a hand: across, along the fingers, and out of the back of it."""
    y = unit(fingers)
    z = unit(back - y * (back @ y))
    return np.stack([np.cross(y, z), y, z], 1)


class Arm:
    """One twin's arm and hand on one side, with what it needs to be posed."""

    def __init__(self, dump, side):
        self.dump, self.side = dump, side
        self.sign = 1.0 if side == "Left" else -1.0
        self.upper, self.lower, self.hand = (dump.index[side + n] for n in ("UpperArm", "LowerArm", "Hand"))
        self.thigh, self.shin = (dump.index[side + n] for n in ("UpperLeg", "LowerLeg"))
        self.other = dump.index[("Right" if side == "Left" else "Left") + "UpperLeg"]
        self.chains = {f: [dump.index[side + f + j] for j in JOINTS] for f in CURL}
        self.chains["Thumb"] = [dump.index[side + "Thumb" + j] for j in THUMB_JOINTS]
        rest = {b: dump.rest(dump.bones[b]) for b in [self.hand] + sum(self.chains.values(), [])}
        self.rest = rest
        # Each finger joint against the one before it, as the skin was bound.
        self.local = {b: np.linalg.inv(rest[dump.parent[b]]) @ rest[b] for b in sum(self.chains.values(), [])}
        at = {b: rest[b][:3, 3] for b in rest}
        along = at[self.chains["Middle"][0]] - at[self.hand]
        back = np.cross(at[self.chains["Index"][0]] - at[self.chains["Little"][0]], along)
        # The hands were bound palm down.
        if back @ UP < 0:
            back = -back
        self.bind_frame = hand_frame(along, back)
        self.bind_turn = turn_of(rest[self.hand])
        self.corners, self.triangles = dump.patch(side)
        owner = dump.owner[self.corners]
        self.part = {f: np.array([f in o for o in owner]) for f in self.chains}
        self.tip = {f: np.array([f in o and not o.endswith(("Proximal", "Metacarpal")) for o in owner])
                    for f in self.chains}
        self.palm = np.array([o == side + "Hand" for o in owner])

    def thigh_frame(self, pose):
        """The hip, the way down the thigh, the way up off it, the way out, and its length."""
        hip, knee = pose[self.thigh][:3, 3], pose[self.shin][:3, 3]
        length = np.linalg.norm(knee - hip)
        along = (knee - hip) / length
        up = unit(UP - along * (UP @ along))
        out = np.cross(along, up)
        if out @ (hip - pose[self.other][:3, 3]) < 0:
            out = -out
        return hip, along, up, out, length

    def place(self, pose, aside, stir, height, pitch, roll):
        """Where the wrist goes and how the hand turns, to lie on its thigh."""
        wrist_at, aim_at, inward, _ = LAP[self.side]
        hip, along, up, out, length = self.thigh_frame(pose)
        wrist = hip + along * (wrist_at + stir) * length + out * aside + up * height
        aim = hip + along * (aim_at + stir) * length + out * aside
        aim += (pose[self.other][:3, 3] - hip) * inward * 0.5
        heading = aim - wrist
        heading = unit(heading - up * (heading @ up))
        fingers = about(np.cross(up, heading), pitch) @ heading
        back = about(fingers, roll * self.sign) @ up
        turn = hand_frame(fingers, back) @ self.bind_frame.T @ self.bind_turn
        return wrist, turn

    def posed(self, pose, wrist, turn, fingers):
        """pose with the arm bent to put the hand there. fingers is each finger bone's own turn."""
        new = pose.copy()
        shoulder, elbow, old = (pose[b][:3, 3] for b in (self.upper, self.lower, self.hand))
        a, b = np.linalg.norm(elbow - shoulder), np.linalg.norm(old - elbow)
        line = wrist - shoulder
        reach = min(np.linalg.norm(line), (a + b) * REACH)
        way = unit(line)
        was = unit(old - shoulder)
        # The elbow keeps the side of the arm it was on: the nudge still swings it out.
        out = elbow - shoulder - was * ((elbow - shoulder) @ was)
        out = between(was, way) @ out
        out = unit(out - way * (out @ way))
        along = (a * a - b * b + reach * reach) / (2 * reach)
        joint = shoulder + way * along + out * np.sqrt(max(a * a - along * along, 0.0))
        first = between(elbow - shoulder, joint - shoulder)
        end = shoulder + way * reach
        second = between(first @ (old - elbow), end - joint) @ first
        # What the hand turns beyond its forearm's swing, shared with the forearm.
        extra = turn @ (second @ turn_of(pose[self.hand])).T
        second = about(end - joint, twist_about(extra, end - joint) * FOREARM) @ second
        for bone, spin, at in ((self.upper, first, shoulder), (self.lower, second, joint),
                               (self.hand, turn @ turn_of(pose[self.hand]).T, end)):
            new[bone] = pose[bone].copy()
            new[bone][:3, :3] = spin @ pose[bone][:3, :3]
            new[bone][:3, 3] = at
        for chain in self.chains.values():
            for bone in chain:
                own = np.eye(4)
                own[:3, :3] = fingers[bone]
                local = self.local[bone].copy()
                local[:3, :3] = local[:3, :3] @ own[:3, :3]
                new[bone] = new[self.dump.parent[bone]] @ local
        return new

    def fingers(self, extra, life=None):
        """Each finger bone's own turn: its resting curl, plus what was found for that finger."""
        out = {}
        for name, chain in self.chains.items():
            curl = THUMB if name == "Thumb" else CURL[name]
            more = extra.get(name, 0.0) + (life or {}).get(name, 0.0)
            for i, bone in enumerate(chain):
                # The knuckle finds the cloth; the joints beyond it follow a little.
                share = (1.0, 0.35, 0.15)[i]
                out[bone] = about(np.array([1.0, 0.0, 0.0]), curl[i] + more * share)
        return out

    def skin(self, pose):
        return self.dump.skin(pose, self.corners)

    def distances(self, surface, pose):
        skin = self.skin(pose)
        # Only a deep find is checked against the whole of the clothes: it costs a lot.
        return (surface.signed(samples(skin, self.triangles), doubt=SURE),
                surface.signed(skin, doubt=SURE))


def surface_at(dump, pose, arm):
    hip, along, _, _, length = arm.thigh_frame(pose)
    return Surface(dump.skin(pose), dump.body, hip + along * length * 0.5, 0.2)


def settle(arm, pose, surface, aside, pitch, roll, curl):
    """The height that rests the palm on the cloth, and each finger's knuckle that rests its pad there."""
    height, extra = 0.10, {}

    def measure():
        wrist, turn = arm.place(pose, aside, 0.0, height, pitch, roll)
        return arm.distances(surface, arm.posed(pose, wrist, turn, arm.fingers(extra)))

    for _ in range(5):
        _, at = measure()
        height -= float(at[arm.palm].min()) + PRESS * 0.5
    for name in curl:
        tries = []
        for more in np.arange(FIND[0], FIND[1] + 1, 3.0):
            extra[name] = float(more)
            _, at = measure()
            low = float(at[arm.part[name]].min())
            # A finger in the cloth is worse than one a little off it.
            tries.append((abs(low) + 3.0 * max(-low - PRESS, 0.0) + 0.00004 * abs(more), float(more)))
        extra[name] = min(tries)[1]
    for _ in range(4):
        every, _ = measure()
        if every.min() >= -PRESS:
            break
        height -= float(every.min()) + PRESS * 0.5
    every, at = measure()
    gaps = sum(max(float(at[arm.tip[n]].min()), 0.0) for n in curl)
    cost = gaps + 2.0 * max(float(at[arm.palm].min()), 0.0) + 2.0 * max(-float(every.min()) - PRESS, 0.0)
    return height, extra, cost, at


def shape(arm, pose):
    """The still hand: where it lies, how it turns and how each finger bends."""
    surface = surface_at(arm.dump, pose, arm)
    hip, _, _, out, _ = arm.thigh_frame(pose)
    aside = float(np.clip((pose[arm.hand][:3, 3] - hip) @ out, *ASIDE))
    names = ["Index", "Middle", "Ring", "Little", "Thumb"]
    best = None
    for pitch in (-6.0, -1.0, 4.0, 9.0, 14.0):
        for roll in (-12.0, -4.0, 4.0, 12.0):
            height, extra, cost, at = settle(arm, pose, surface, aside, pitch, roll, names)
            wrist, turn = arm.place(pose, aside, 0.0, height, pitch, roll)
            new = arm.posed(pose, wrist, turn, arm.fingers(extra))
            bend = wrist_bend(arm, new)
            cost += sum(abs(v) for v in extra.values()) * 0.00005 + abs(roll) * 0.00008 \
                + max(bend - 35.0, 0.0) * 0.0006
            if best is None or cost < best[0]:
                best = (cost, pitch, roll, height, extra, aside)
    cost, pitch, roll, height, extra, aside = best
    print("SHAPE %s pitch %.0f roll %.0f wrist %.1f cm over the thigh bone, fingers %s" % (
        arm.side, pitch, roll, height * 100, {k: int(v) for k, v in extra.items()}))
    return dict(pitch=pitch, roll=roll, height=height, extra=extra, aside=aside)


def wrist_bend(arm, pose):
    fore = unit(pose[arm.hand][:3, 3] - pose[arm.lower][:3, 3])
    along = unit(pose[arm.chains["Middle"][0]][:3, 3] - pose[arm.hand][:3, 3])
    return float(np.degrees(np.arccos(np.clip(fore @ along, -1, 1))))


def weights(arm, name, poses):
    """How much of each frame is the hand on the thigh, and how much the clip's own."""
    count = len(poses)
    if name.startswith("Arrive_Sit"):
        length = (count - 1) / FPS
        return np.array([eased(length - 1.5, length - 0.5, i / FPS) for i in range(count)])
    if name.startswith("Sitting_Exit"):
        # On the thigh as it starts, and let go as the clip's own hand leaves where it began.
        hips = arm.dump.index["Hips"]
        first = poses[0][arm.hand][:3, 3] - poses[0][hips][:3, 3]
        moved = [np.linalg.norm(p[arm.hand][:3, 3] - p[hips][:3, 3] - first) for p in poses]
        return 1.0 - np.array([eased(0.015, 0.11, m) for m in np.maximum.accumulate(moved)])
    return np.ones(count)


def smoothed(values, loops, wide=4, soft=3.0):
    """Never less than what was asked anywhere near, and without a step."""
    n = len(values)
    mode = "wrap" if loops else "edge"
    pad = wide + int(soft * 3)
    spread = np.pad(values[:-1] if loops else values, pad, mode=mode)
    high = np.array([spread[max(i - wide, 0):i + wide + 1].max() for i in range(len(spread))])
    bell = np.exp(-0.5 * (np.arange(-int(soft * 3), int(soft * 3) + 1) / soft) ** 2)
    out = np.convolve(high, bell / bell.sum(), "same")[pad:len(spread) - pad]
    return np.append(out, out[0]) if loops else out[:n]


def solve_clip(arm, name, poses, still, loops):
    count = len(poses)
    length = (count - 1) / FPS
    on = weights(arm, name, poses)
    period = LAP[arm.side][3]
    period = length / max(1, round(length / period)) if length > 2 else period
    surfaces = {}

    def surface(i):
        # The legs barely move: one surface serves the frames around it.
        legs = tuple(np.round(poses[i][[arm.thigh, arm.shin, arm.dump.index["Hips"]], :3, 3], 3).ravel())
        if legs not in surfaces:
            surfaces[legs] = surface_at(arm.dump, poses[i], arm)
        return surfaces[legs]

    def build(i, lift, aside=0.0):
        pose = poses[i]
        seconds = i / FPS
        stir = np.sin(seconds * 2 * np.pi / period) * STIR
        # The fingers are never quite still, each in its own time.
        life = {f: 1.6 * np.sin(seconds * 2 * np.pi / (period * 0.5) + k * 1.7)
                for k, f in enumerate(("Index", "Middle", "Ring", "Little"))} if length > 2 else {}
        wrist, turn = arm.place(pose, still["aside"], stir, still["height"], still["pitch"], still["roll"])
        part = on[i]
        own = pose[arm.hand]
        wrist = own[:3, 3] * (1 - part) + wrist * part
        turn = toward(turn_of(own), turn, part) if part < 1 else turn
        hip, along, up, out, _ = arm.thigh_frame(pose)
        wrist = wrist + up * lift + unit(out + along) * aside
        fingers = arm.fingers(still["extra"], life)
        if part < 1:
            for chain in arm.chains.values():
                for bone in chain:
                    had = np.linalg.inv(arm.local[bone][:3, :3]) @ turn_of(
                        np.linalg.inv(pose[arm.dump.parent[bone]]) @ pose[bone])
                    fingers[bone] = toward(had, fingers[bone], part)
        return arm.posed(pose, wrist, turn, fingers)

    lift, aside = np.zeros(count), np.zeros(count)

    def lowest(i, up, side):
        every, _ = arm.distances(surface(i), build(i, up, side))
        return float(every.min())

    for i in range(count):
        for _ in range(3 if on[i] > 0.999 else 9):
            low = lowest(i, lift[i], aside[i])
            if low < -PRESS:
                step = -low - PRESS * 0.5
                # Lifting clears the thigh. A hand still on its way down can be in the belly
                # instead, where lifting goes further in: that one goes out and forward.
                if on[i] > 0.999 or lowest(i, lift[i] + step, aside[i]) > lowest(
                        i, lift[i], aside[i] + step) + 0.003:
                    lift[i] += step
                else:
                    aside[i] += step
            elif low > RIDE and on[i] > 0.999:
                lift[i] -= low - RIDE * 0.5
            else:
                break
    # Where the clip is on its way somewhere the finds are narrow, and more is not safer.
    narrow = {} if on.min() > 0.999 else dict(wide=1, soft=1.0)
    lift, aside = smoothed(lift, loops, **narrow), smoothed(aside, loops, **narrow)
    return [build(i, lift[i], aside[i]) for i in range(count)], on


def lap_name(clip):
    """X_Thigh is written as X_Lap, and any other clip X as X_Lap."""
    return (clip[:-len("_Thigh")] if clip.endswith("_Thigh") else clip) + "_Lap"


def correct(trial, solved):
    """Takes out of [param solved]'s turns what was lost on the way through Blender and the import:
    [param trial] is a dump of the clips written from it. A bone the clip had at rest, or that the
    game curls by itself, doesn't start where the file says."""
    dump = Dump(trial)
    said = dict(np.load(solved))
    worst = 0.0
    for c in dump.clips:
        source = next(k[:-len("|pose")] for k in said if k.endswith("|pose") and lap_name(k[:-5]) == c["clip"])
        got = dump.frames[c["first"]:c["first"] + c["frames"]]
        want = said[source + "|pose"]
        for key in [k for k in said if k.startswith(source + "|") and not k.endswith("|pose")]:
            bone = dump.index[key.split("|")[1]]
            for i in range(len(got)):
                off = turn_of(want[i, bone]) @ turn_of(got[i, bone]).T
                worst = max(worst, np.degrees(np.arccos(np.clip((np.trace(off) - 1) / 2, -1, 1))))
                said[key][i] = off @ said[key][i]
        print("CORRECTED", c["clip"], flush=True)
    print("the furthest any bone was out: %.0f degrees" % worst)
    np.savez_compressed(solved, **said)


def main():
    if sys.argv[1] == "--correct":
        correct(sys.argv[2], sys.argv[3])
        return
    folder, out = sys.argv[1], sys.argv[2]
    only = sys.argv[3].split(",") if len(sys.argv) > 3 else None
    dump = Dump(folder)
    by = {c["clip"]: dump.frames[c["first"]:c["first"] + c["frames"]] for c in dump.clips}
    arms = {side: Arm(dump, side) for side in SIDES}
    still = {side: shape(arm, by["Bench_Sit_Thigh"][0]) for side, arm in arms.items()}
    said = {}
    for name, poses in by.items():
        if only and name not in only:
            continue
        loops = name.startswith(("Bench_Sit", "Bench_Rest"))
        new = [p.copy() for p in poses]
        for side, arm in arms.items():
            solved, on = solve_clip(arm, name, poses, still[side], loops)
            bones = [arm.upper, arm.lower, arm.hand] + sum(arm.chains.values(), [])
            for i, pose in enumerate(solved):
                new[i][bones] = pose[bones]
            bends = [wrist_bend(arm, p) for p in solved]
            reach = [np.linalg.norm(p[arm.hand][:3, 3] - p[arm.upper][:3, 3])
                     / (np.linalg.norm(p[arm.lower][:3, 3] - p[arm.upper][:3, 3])
                        + np.linalg.norm(p[arm.hand][:3, 3] - p[arm.lower][:3, 3])) for p in solved]
            print("SOLVED %s %s wrist bend %.0f at most, arm reach %.2f at most" % (
                name, side, max(bends), max(reach)), flush=True)
            for bone in bones:
                said["%s|%s" % (name, dump.bones[bone])] = np.array(
                    [turn_of(new[i][bone]) @ turn_of(poses[i][bone]).T for i in range(len(poses))])
        said[name + "|pose"] = np.array(new)[:, :, :3, :]
    said["bones"] = np.array(dump.bones)
    np.savez_compressed(out, **said)


if __name__ == "__main__":
    main()
