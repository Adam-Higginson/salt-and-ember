"""Gives clips written as poses (grave_clips.py) what makes them look alive (#1006): the body's
parts arrive one after another, not all on one frame, and feet that are down stay down.

    keys = overlap.settle(keys, loops, feet, overlap.PULLED)

`keys` is a clip's list of (frame, change). `feet` says what each foot does, by "l" or "r": a list
of (frame, pose_frame), "by this frame it stands where the pose at that frame has it". One entry
keeps it there throughout, and None for the pose leaves it free until then. A foot that isn't
named goes where its thigh and shin point.
The last says which part leads: the hips, when the body does the work (DRIVEN, the default), or
the hands, when something else has hold of them; or AFLOAT.
"""

import math

from mathutils import Vector

import grave_clips as G

# How many frames after the hands each part arrives. The hips start a move and the hands and
# head finish it. The arms keep their time, because the game acts on them: the net under the
# fish, the chain hauled in.
DRIVEN = {"hips": -2.0, "tip": -2.0, "roll": -2.0, "yaw": -2.0,
          "lt": -2.0, "ls": -1.5, "lo": -1.0, "rt": -1.6, "rs": -1.1, "ro": -0.6,
          "bend": -1.2, "lean": -1.2, "twist": -1.0,
          "la": 0.0, "ra": 0.0, "lf": 0.4, "rf": 0.4, "lh": 1.2, "rh": 1.2,
          "nod": 1.5, "turn": 1.0, "loll": 2.0}
# Hauled along by the hands: they go first, then the back, and the legs are left behind.
PULLED = {"la": -1.5, "ra": -1.5, "lf": -1.5, "rf": -1.5, "lh": -1.0, "rh": -1.0,
          "bend": -0.5, "lean": -0.3, "twist": -0.5, "nod": 1.0, "turn": 0.8, "loll": 1.2,
          "hips": 0.0, "tip": 0.0, "roll": 0.0, "yaw": 0.0,
          "lt": 1.0, "ls": 1.8, "lo": 2.4, "rt": 1.4, "rs": 2.2, "ro": 2.8}
# In water everything drags: each limb whips from its root to its end, and no two limbs go together.
AFLOAT = {"hips": -1.0, "tip": -1.0, "roll": -1.0, "yaw": -1.0, "bend": -1.0, "lean": -0.6, "twist": -0.8,
          "la": 0.0, "lf": 1.2, "lh": 2.6, "ra": 1.0, "rf": 2.2, "rh": 3.6,
          "lt": 0.0, "ls": 1.6, "lo": 3.2, "rt": 0.8, "rs": 2.4, "ro": 4.0,
          "nod": 1.5, "turn": 1.0, "loll": 2.2}
LIFT = 0.06  # how high a foot comes up as it steps, in metres


def curve(frames, values, at, loops):
    """A smooth line through the keys that never swings past one."""
    if loops:
        at = frames[0] + (at - frames[0]) % (frames[-1] - frames[0])
    at = min(max(at, frames[0]), frames[-1])
    i = max(k for k in range(len(frames) - 1) if frames[k] <= at)
    span = [b - a for a, b in zip(frames, frames[1:])]
    rise = [(b - a) / s for a, b, s in zip(values, values[1:], span)]

    def slope(k):
        if 0 < k < len(rise):
            before, after = rise[k - 1], rise[k]
        elif loops:
            before, after = rise[-1], rise[0]
        else:
            return 0.0
        return 0.0 if before * after <= 0 else 2 * before * after / (before + after)

    s = (at - frames[i]) / span[i]
    return ((1 + 2 * s) * (1 - s) ** 2 * values[i] + s * (1 - s) ** 2 * span[i] * slope(i)
            + s * s * (3 - 2 * s) * values[i + 1] - s * s * (1 - s) * span[i] * slope(i + 1))


def leg(pose, side):
    """Where one leg's hip, knee and ankle are, and which way its foot points."""
    way, hips = G.solve(pose)
    name = {"l": "Left", "r": "Right"}[side]
    middle = Vector(G.BONES["Hips"][1])
    joint = Vector(G.BONES[name + "UpLeg"][1])
    hip = middle + hips + way["Hips"] @ (joint - middle)
    bones = [name + "UpLeg", name + "Leg", name + "Foot"]
    spans = [way[b] @ (Vector(G.BONES[b][2]) - Vector(G.BONES[b][1])) for b in bones]
    return hip, hip + spans[0], hip + spans[0] + spans[1], spans[2].normalized()


def stand(pose, side, ankle, foot):
    """The pose with that leg bent so its ankle is at `ankle` and its foot points along `foot`."""
    hip = leg(pose, side)[0]
    name = {"l": "Left", "r": "Right"}[side]
    thigh, shin = (
        (Vector(G.BONES[name + b][2]) - Vector(G.BONES[name + b][1])).length for b in ("UpLeg", "Leg"))
    line = ankle - hip
    far = min(line.length, (thigh + shin) * 0.995)
    line.normalize()
    ankle = hip + line * far
    along = (thigh ** 2 - shin ** 2 + far ** 2) / (2 * far)
    # Always the way a knee goes, or it would snap through as the thigh and the line cross.
    out = Vector((0.18 if side == "l" else -0.18, -1, 0.5))
    out -= line * out.dot(line)
    knee = hip + line * along + out.normalized() * math.sqrt(max(thigh ** 2 - along ** 2, 0.0))
    whole = G.solve(pose)[0]["Hips"].inverted()
    return dict(pose, **{side + "t": tuple(whole @ (knee - hip)), side + "s": tuple(whole @ (ankle - knee)),
                         side + "o": tuple(whole @ foot)})


def settle(keys, loops, feet=None, lag=None):
    full, pose = [], dict(G.REST)
    for frame, change in keys:
        pose = dict(pose, **(change or {}))
        full.append((frame, pose))
    frames = [f for f, _ in full]
    first, last = frames[0], frames[-1]

    def at(frame):
        made = {}
        for name in G.REST:
            late = (lag or DRIVEN)[name]
            if not loops:
                # It still starts and ends as one, where other moves join it.
                late *= math.sin(math.pi * (frame - first) / (last - first))
            values = [p[name] for _, p in full]
            if isinstance(values[0], (tuple, list)):
                made[name] = tuple(curve(frames, [v[i] for v in values], frame - late, loops)
                                   for i in range(3))
            else:
                made[name] = curve(frames, values, frame - late, loops)
        return made

    said = dict(full)
    out = []
    for frame in range(first, last + 1):
        now = at(frame)
        for side, stands in (feet or {}).items():
            places = [(f, leg(now if k is None else said[k], side)[2:]) for f, k in stands]
            before = [p for p in places if p[0] <= frame] or places[:1]
            after = places[len(before):]
            ankle, foot = before[-1][1]
            if after:
                s = max(0.0, (frame - before[-1][0]) / (after[0][0] - before[-1][0]))
                s = s * s * (3 - 2 * s)
                step = (after[0][1][0] - ankle).length
                ankle = ankle.lerp(after[0][1][0], s)
                ankle.z += LIFT * 4 * s * (1 - s) * min(1.0, step / 0.1)
                foot = foot.lerp(after[0][1][1], s).normalized()
            now = stand(now, side, ankle, foot)
        out.append((frame, now))
    return out
