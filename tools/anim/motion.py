"""Does a movement flow like a living body, or does it glitch and go through the motions? (#1006)

    py tools/anim/motion.py check NAME [CLIP ...] [--out=FOLDER]     # numbers, joint by joint
    py tools/anim/motion.py film NAME [CLIP ...] --out=FOLDER        # pictures to judge by eye
    py tools/anim/motion.py strip NAME CLIP SECONDS --out=FOLDER     # every frame round one moment
    py tools/anim/motion.py video NAME CLIP --out=FILE.mp4 [--was=PARTS.tres] [--at=SECONDS]
                       [--close=LeftHand,RightHand] [--thing=...]    # see scripts/art/motion_film.gd
    py tools/anim/motion.py played FOLDER                            # what the running game did
    py tools/anim/motion.py creature BODY MOVES [CLIP ...] --out=FOLDER [--turn=180] [--set=NAME:NUMBER]
    py tools/anim/motion.py audit [NAME ...] --out=FOLDER            # check and film a whole cast

NAME is a cast file (data/characters/cast/NAME.tres) or a path to a parts .tres. Every bone is
read on every frame, from the character as the game fits it and after the code that relaxes the
fingers (scripts/art/motion_sampler.gd). --raw reads the clip alone.

`video` is a phone-shaped film, front beside side: twice at full speed, then a quarter speed
round --at. --was is the character with the clip as it was: BEFORE goes above AFTER.

`played` reads what the live game wrote down (py tools/live/live.py send 'bodies {"path":
"<folder>", "seconds": 8}'): everybody on screen as drawn, after the blends, grips and foot
planting that no clip has in it. It names the clip that was playing at each fault.

`creature` films and checks what isn't a person: BODY is the scene or model it is seen in and
MOVES the file its clips are in, as res:// paths (scripts/art/creature_film.gd). Only the checks that
hold for any body are made: snaps, shakes and loops that don't meet.

`check` exits 1 if a clip FAILS. A fail is a glitch: a joint jumps in a single frame. A warning
is a sign of stiff or careless movement, for your eye: no number can say a move is believable.
What each one means, and what to do, is in the animation-artist skill.
"""

import contextlib
import json
import os
import re
import struct
import subprocess
import sys
import tempfile

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hand_skin  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "quiet"))
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "turn"))
import godot as quiet  # noqa: E402
import turn as turns  # noqa: E402

GODOT = os.environ.get("GODOT", "C:/Godot/godot_console.exe")
BLENDER = os.environ.get("BLENDER", "C:/Program Files/Blender Foundation/Blender 4.4/blender.exe")
SAMPLE = "res://scenes/tools/motion_sample.tscn"
FILM = "res://scenes/tools/motion_film.tscn"

# A joint turning this many degrees in one frame, and this many times faster than in the frame
# before and the frame after, has jumped: a real joint speeds up and slows down.
JUMP, JUMP_TIMES = 15.0, 2.2
# The same over two frames together.
SNAP, SNAP_TIMES = 30.0, 3.0
# Below this (degrees a frame) a joint is stock still: even a held pose breathes.
STILL = 0.02
# How long (seconds) the whole body may be stock still.
FROZEN = 0.4
# A joint that goes from rest to most of its top speed in a frame starts like a machine.
MOVING, REST = 6.0, 0.5
# Left and right this alike, frame for frame, are copies.
TWINNED = 0.985
# The furthest (degrees) a limb swings in one frame outside a blow.
WHIP = 90
# How far (degrees) a wrist bends from the line of the forearm before it looks broken.
WRIST = 80.0
# Planted feet: how near the clip's lowest (metres), and how far from where they were put down.
PLANTED, SLIDE = 0.03, 0.05
# Degrees a frame the body turns either side of a frame it holds still for, to call that a hitch.
STALL = 1.5
LOOP = 10.0
# Fingers: total curl (degrees) under which every finger is straight, and how far one bends back.
FLAT, BACK_KNUCKLE, BACK_MIDDLE = 15.0, 40.0, 12.0
# The angle between the shin's line and the foot's: 0 is a foot in line with the shin.
POINTED, FLEXED = 25.0, 115.0
SUNK = 0.02
OFF_THE_GROUND = 0.25  # metres
# A flat foot held still this far (metres) above where it stands, for this long (seconds), is standing on nothing.
HOVERS, HOVERS_FOR, HOVERS_STILL = 0.03, 0.35, 0.003

# Set on 25 December 2026 against Sword_Idle's fist, a good one on the twins' own hands (7%, 0.24,
# 1.11), and Drink_Flask's, which Adam sent back (24%, 0.01, 1.55). The thumb's skin past its own
# length, as a share of the hand; a fingertip's and a thumb's place, 0 at the wrist, 1 at the knuckles.
TORN = 0.135
BURIED = 0.12
THUMB_OUT = 1.3
SIDES = ("Left", "Right")
LIMBS = ("UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot")
MIDDLE = ("Hips", "Spine", "Chest", "UpperChest", "Neck", "Head")
BODY = tuple(s + l for s in SIDES for l in LIMBS) + MIDDLE
FINGERS = ("Thumb", "Index", "Middle", "Ring", "Little")


class Stop(Exception):
    pass


class Clip:
    """One clip on one character: `at` is frames x bones x 3, `turn` frames x bones x 4."""

    def __init__(self, name, bones, at, turn, fps=30.0, loops=False, times=None):
        self.name, self.bones, self.fps, self.loops = name, bones, fps, loops
        self.at, self.turn = np.asarray(at, float), np.asarray(turn, float)
        self.index = {b: i for i, b in enumerate(bones)}
        dots = np.abs(np.sum(self.turn[1:] * self.turn[:-1], axis=2)).clip(0, 1)
        # Degrees each joint turns between a frame and the next: frames - 1 x bones.
        self.speed = np.degrees(2 * np.arccos(dots))
        self.speed[self.speed < 0.01] = 0.0
        self.times, self.playing, self.skin = None, None, None
        if times is not None:
            # Frames as the game drew them, none quite as long as the next: the turn each would
            # make in a thirtieth of a second, so a long frame isn't taken for a fast joint.
            self.times = np.asarray(times, float) - times[0]
            self.speed /= np.maximum(np.diff(self.times), 1e-3)[:, None] * 30.0

    def of(self, bone):
        return self.speed[:, self.index[bone]] if bone in self.index else np.zeros(len(self.speed))

    def seconds(self, frame):
        return round(float(self.times[frame]) if self.times is not None else frame / self.fps, 2)


def note(level, kind, what, fix, at=None, bone=""):
    return {"level": level, "kind": kind, "what": what, "fix": fix, "at": at, "bone": bone}


# ------------------------------------------------------------------ the checks
def jumps(clip):
    found = []
    for bone in clip.bones:
        v = clip.of(bone)
        n = len(v)
        for i in np.nonzero(v > JUMP)[0]:
            beside = max(v[i - 1] if i else 0.0, v[i + 1] if i + 1 < n else 0.0)
            # The first and last steps have one neighbour: a clip may start or end in motion.
            if (i == 0 or i == n - 1) and beside > 0:
                continue
            if v[i] > JUMP_TIMES * max(beside, 1.0):
                found.append((v[i], i, bone))
        for i in range(1, n - 2):
            pair, beside = v[i:i + 2], max(v[i - 1], v[i + 2])
            if pair.min() > SNAP and pair.min() > SNAP_TIMES * max(beside, 1.0):
                found.append((pair.sum(), i, bone))
    found.sort(reverse=True)
    # One fault moves a chain of joints: say each moment once, by its worst joint.
    said, out = [], []
    for size, i, bone in found:
        if any(abs(i - j) <= 1 for j in said):
            continue
        said.append(i)
        others = sorted({b for s, j, b in found if abs(i - j) <= 1 and b != bone})
        out.append(note("fail", "jump", "%s jumps %.0f degrees at %.2f s (frame %d)%s" % (
            bone, size, clip.seconds(i), i, ", with " + ", ".join(others[:3]) if others else ""),
            "Usually an IK knee or elbow flipping, a key too few, or a pose taken from another clip. "
            "Look at the frames: motion.py strip.", clip.seconds(i), bone))
    return out


def whips(clip):
    """A limb thrown right round in a frame. `jumps` lets it by when the frames beside it are fast too."""
    out = []
    for side in SIDES:
        for limb, end in (("UpperArm", "LowerArm"), ("LowerArm", "Hand"), ("UpperLeg", "LowerLeg"), ("LowerLeg", "Foot")):
            if side + limb not in clip.index or side + end not in clip.index or len(clip.at) < 2:
                continue
            way = clip.at[:, clip.index[side + end]] - clip.at[:, clip.index[side + limb]]
            size = np.linalg.norm(way, axis=1)
            swing = np.degrees(np.arccos((np.sum(way[1:] * way[:-1], axis=1)
                                          / np.maximum(size[1:] * size[:-1], 1e-9)).clip(-1, 1)))
            swing[np.minimum(size[1:], size[:-1]) < 1e-6] = 0
            i = int(swing.argmax())
            if swing[i] > WHIP:
                out.append(note("warn", "whip", "%s swings %.0f degrees in one frame, at %.2f s" % (
                    side + limb, swing[i], clip.seconds(i)),
                    "Right in a sword cut. Elsewhere the arm has let go of one goal before it takes the next: "
                    "fold it straight across (CROSSES in drink_clips.py).", clip.seconds(i), side + limb))
    return out


def jitter(clip):
    out = []
    for bone in ("LeftHand", "RightHand", "LeftFoot", "RightFoot", "Head", "Hips"):
        if bone not in clip.index or len(clip.at) < 6:
            continue
        step = np.diff(clip.at[:, clip.index[bone]], axis=0)
        far = np.linalg.norm(step, axis=1)
        back = (np.sum(step[1:] * step[:-1], axis=1) < 0) & (np.minimum(far[1:], far[:-1]) > 0.004)
        runs = [i for i in range(len(back) - 1) if back[i] and back[i + 1]]
        if runs:
            out.append(note("warn", "jitter", "%s shakes back and forth, frame by frame, at %.2f s" % (
                bone, clip.seconds(runs[0])), "Smooth its curve, or steady what it follows.",
                clip.seconds(runs[0]), bone))
    return out


def stretches(still):
    """(start, length) of each run of True."""
    out, start = [], None
    for i, each in enumerate(list(still) + [False]):
        if each and start is None:
            start = i
        elif not each and start is not None:
            out.append((start, i - start))
            start = None
    return out


def frozen(clip):
    bones = [b for b in BODY if b in clip.index]
    if not bones or len(clip.speed) < 3:
        return []
    all_of_it = np.max([clip.of(b) for b in bones], axis=0)
    out = []
    long = [r for r in stretches(all_of_it < STILL) if r[1] / clip.fps >= FROZEN]
    if long and all_of_it.max() < STILL:
        return [note("warn", "frozen", "Nothing moves in the whole clip", "A held pose still needs breath and weight.", 0.0)]
    if long:
        start, size = max(long, key=lambda r: r[1])
        out.append(note("warn", "frozen", "The whole body is stock still for %.1f s from %.2f s" % (
            size / clip.fps, clip.seconds(start)), "Keep breath, weight and the head alive through a hold.",
            clip.seconds(start)))
    dead = []
    for part, names in (("the back", ("Spine", "Chest", "UpperChest")), ("the head", ("Neck", "Head")),
                        ("the left arm", ("LeftUpperArm", "LeftLowerArm", "LeftHand")),
                        ("the right arm", ("RightUpperArm", "RightLowerArm", "RightHand"))):
        if sum(clip.of(b).sum() for b in names) < 0.5 and all_of_it.max() > 2.0:
            dead.append(part)
    if dead:
        out.append(note("warn", "dead part", "%s never move%s, while the rest does" % (
            " and ".join(dead).capitalize(), "s" if len(dead) == 1 else ""),
            "An arm doesn't move alone: let the back, head and free hand answer."))
    return out


def machine_starts(clip):
    found = []
    for bone in BODY:
        v = clip.of(bone)
        if not len(v) or v.max() < MOVING:
            continue
        for i in range(2, len(v) - 1):
            if v[i - 2:i].max() < REST and v[i] > MOVING and v[i] > 0.6 * v[i:i + 6].max():
                found.append((i, bone, "starts"))
            if v[i - 1] > MOVING and v[i:i + 2].max() < REST and v[i - 1] > 0.6 * v[max(0, i - 6):i].max():
                found.append((i, bone, "stops"))
    if not found:
        return []
    i, bone, how = found[0]
    return [note("warn", "no ease", "%s %s dead at %.2f s, with no ease (%d such in the clip)" % (
        bone, how, clip.seconds(i), len(found)),
        "Anticipate before, settle after: 3 to 6 frames each way.", clip.seconds(i), bone)]


def together(clip):
    """Limbs that all set off on the same frame."""
    offs = {}
    for part in ("LeftUpperArm", "RightUpperArm", "LeftUpperLeg", "RightUpperLeg", "Spine", "Head", "Hips"):
        v = clip.of(part)
        if len(v) > 6 and v.max() > 2.0:
            offs[part] = [i for i in range(3, len(v)) if v[i - 3:i].max() < 0.15 * v.max() and v[i] >= 0.15 * v.max()]
    marks = [i for starts in offs.values() for i in starts]
    for i in sorted(set(marks)):
        who = [p for p, starts in offs.items() if i in starts]
        if len(who) >= 4:
            return [note("warn", "together", "%s all set off on one frame, at %.2f s" % (", ".join(who), clip.seconds(i)),
                         "Lead with the hips or the eyes and let the rest follow 2 to 4 frames apart.", clip.seconds(i))]
    return []


def twinned(clip):
    out = []
    for limb, parts in (("arms", ("UpperArm", "LowerArm")), ("legs", ("UpperLeg", "LowerLeg"))):
        a, b = (np.concatenate([clip.of(s + p) for p in parts]) for s in SIDES)
        if len(a) < 10 or min(a.max(), b.max()) < 1.5 or a.std() < 1e-6 or b.std() < 1e-6:
            continue
        if np.corrcoef(a, b)[0, 1] > TWINNED and abs(a.sum() - b.sum()) < 0.1 * a.sum():
            out.append(note("warn", "twinned", "The %s move as mirror copies, on the same frames" % limb,
                            "Offset one by 2 to 4 frames and make it a little smaller."))
    return out


def slides(clip):
    out = []
    for side in SIDES:
        if side + "Foot" not in clip.index:
            continue
        at = clip.at[:, clip.index[side + "Foot"]]
        down = at[:, 1] - at[:, 1].min() <= PLANTED
        # How far from where it was put down, not every small stir added up.
        total = max((float(np.linalg.norm(at[a:a + n][:, [0, 2]] - at[a, [0, 2]], axis=1).max())
                     for a, n in stretches(down)), default=0.0)
        if total > SLIDE:
            out.append(note("warn", "slide", "The %s foot travels %.0f cm while it is down" % (side.lower(), total * 100),
                            "Right for a walk on the spot, wrong for a stance. Pin it with IK in Blender."))
    return out


def wrists(clip):
    out = []
    for side in SIDES:
        names = (side + "LowerArm", side + "Hand", side + "MiddleProximal")
        if not all(n in clip.index for n in names):
            continue
        elbow, wrist, knuckle = (clip.at[:, clip.index[n]] for n in names)
        fore, hand = wrist - elbow, knuckle - wrist
        size = np.linalg.norm(fore, axis=1) * np.linalg.norm(hand, axis=1)
        bend = np.degrees(np.arccos((np.sum(fore * hand, axis=1) / np.maximum(size, 1e-9)).clip(-1, 1)))
        i = int(bend.argmax())
        if bend[i] > WRIST:
            out.append(note("warn", "wrist", "The %s wrist bends %.0f degrees at %.2f s" % (side.lower(), bend[i], clip.seconds(i)),
                            "Past what a wrist does. Turn the forearm and raise the elbow instead.", clip.seconds(i), side + "Hand"))
    return out


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def between(a, b):
    return np.degrees(np.arccos(np.sum(unit(a) * unit(b), axis=-1).clip(-1, 1)))


def fingers_of(clip, side):
    """For each finger, frames x 3 joints: how far it curls at the knuckle, the middle joint and
    the last, in degrees, towards the palm. Below 0 it bends backwards. None without the bones."""
    names = [side + "LowerArm", side + "Hand"] + [side + f + "Proximal" for f in ("Index", "Middle", "Little")]
    if not all(n in clip.index for n in names):
        return None
    place = lambda n: clip.at[:, clip.index[n]]
    wrist = place(side + "Hand")
    along = place(side + "MiddleProximal") - wrist
    across = place(side + "IndexProximal") - place(side + "LittleProximal")
    palm = unit(np.cross(along, across)) * (1 if side == "Left" else -1)
    out = {}
    for finger in FINGERS[1:]:
        chain = [side + finger + part for part in ("Proximal", "Intermediate", "Distal")]
        if not all(n in clip.index for n in chain):
            continue
        a, b, c = (place(n) for n in chain)
        first, second = b - a, c - b
        lift = np.degrees(np.arcsin(np.sum(unit(first) * palm, axis=1).clip(-1, 1)))
        # The middle joint is a hinge across the hand. The hand's own line gives it, not the
        # finger's: in a fist the finger already points along the palm's way.
        hinge = np.cross(unit(along), palm)
        inward = np.sign(np.sum(np.cross(first, second) * hinge, axis=1))
        middle = between(first, second) * np.where(inward < 0, -1, 1)
        out[finger] = np.stack([lift, middle], axis=1)
    return out or None


def hands(clip):
    out = []
    for side in SIDES:
        curls = fingers_of(clip, side)
        if not curls:
            continue
        low = side.lower()
        total = np.stack([c.sum(axis=1) for c in curls.values()], axis=1)
        flat = np.abs(total).max(axis=1) < FLAT
        longest = max(stretches(flat), key=lambda r: r[1], default=(0, 0))
        if longest[1] / clip.fps >= FROZEN or flat.all():
            out.append(note("warn", "paddle", "The %s hand is a flat paddle for %.1f s from %.2f s" % (
                low, longest[1] / clip.fps, clip.seconds(longest[0])),
                "A hand at rest curls, more towards the little finger. Give the clip fingers.",
                clip.seconds(longest[0]), side + "Hand"))
        worst = None
        for finger, c in curls.items():
            for joint, limit, label in ((0, BACK_KNUCKLE, "knuckle"), (1, BACK_MIDDLE, "middle joint")):
                i = int(c[:, joint].argmin())
                if c[i, joint] < -limit and (worst is None or -c[i, joint] - limit > worst[0]):
                    worst = (-c[i, joint] - limit, i, finger, label, -c[i, joint])
        if worst:
            _, i, finger, label, size = worst
            out.append(note("warn", "backwards", "The %s %s finger bends back %.0f degrees at the %s, at %.2f s" % (
                low, finger.lower(), size, label, clip.seconds(i)),
                "No finger goes there. Its curl is turned about the wrong axis, or it was pushed by a contact.",
                clip.seconds(i), side + finger + "Proximal"))
        bones = [b for b in clip.bones if b.startswith(side) and any(f in b for f in FINGERS)]
        moved = np.array([clip.of(b) for b in bones])
        travel = np.ptp(clip.at[:, clip.index[side + "Hand"]], axis=0).max()
        if moved.sum() < 1.0 and travel > 0.25:
            out.append(note("warn", "dead fingers", "The %s hand travels %.0f cm and its fingers never move" % (low, travel * 100),
                            "Fingers trail a moving hand and open before they take hold.", None, side + "Hand"))
        elif len(total) > 6 and np.ptp(total, axis=0).min() > 40:
            pace = np.diff(total, axis=0)
            if min(np.corrcoef(pace[:, 0], pace[:, k])[0, 1] for k in range(1, pace.shape[1])) > 0.995:
                out.append(note("warn", "mitten", "The %s fingers all close as one" % low,
                                "Little finger first or index first, 1 to 2 frames apart, and not all as far.", None, side + "Hand"))
    return out


def skin(clip):
    """What the joints can't say: a torn thumb, a finger in the palm, a fist with its thumb out."""
    out = []
    for side, hand in (clip.skin or {}).items():
        low = side.lower()
        points, at = hand.bend(clip.turn[:, [clip.index[b] for b in hand.bones]])
        pulled = hand.pulled(points)
        i = int(pulled.argmax())
        if pulled[i] > TORN:
            out.append(note("fail", "torn", "The %s thumb is wrenched until its skin tears, at %.2f s (%.0f%% of the hand; a good fist is 7%%)" % (
                low, clip.seconds(i), pulled[i] * 100), "Turn the thumb less at its root and bend its two outer joints more.",
                clip.seconds(i), side + "ThumbMetacarpal"))
        reach = hand.reach(points, at)
        fingers = np.stack([reach[f] for f in hand_skin.FINGERS], axis=1)
        i, k = np.unravel_index(int(fingers.argmin()), fingers.shape)
        if fingers[i, k] < BURIED:
            out.append(note("warn", "buried", "The %s %s finger curls through the palm to the wrist, at %.2f s" % (
                low, hand_skin.FINGERS[k].lower(), clip.seconds(i)), "A fist's fingertips stop in the middle of the palm.",
                clip.seconds(i), side + hand_skin.FINGERS[k] + "Proximal"))
        out_of_it = np.where((fingers.max(axis=1) < 1.0) & (reach["Thumb"] > THUMB_OUT), reach["Thumb"], 0)
        i = int(out_of_it.argmax())
        if out_of_it[i]:
            out.append(note("warn", "thumb out", "The %s hand is shut with its thumb sticking up out of it, at %.2f s" % (low, clip.seconds(i)),
                            "The thumb folds across the first two fingers. If the hand is empty, does it need a fist at all?",
                            clip.seconds(i), side + "ThumbProximal"))
    return out


def feet(clip):
    out = []
    for side in SIDES:
        names = [side + n for n in ("LowerLeg", "Foot", "Toes")]
        if not all(n in clip.index for n in names):
            continue
        low = side.lower()
        knee, ankle, toes = (clip.at[:, clip.index[n]] for n in names)
        bend = between(ankle - knee, toes - ankle)
        for i, wrong in ((int(bend.argmin()), bend.min() < POINTED), (int(bend.argmax()), bend.max() > FLEXED)):
            if wrong:
                out.append(note("warn", "ankle", "The %s ankle is at %.0f degrees at %.2f s" % (low, 180 - bend[i], clip.seconds(i)),
                                "Past what an ankle does (about 70 to 150). Move the knee or lift the heel.",
                                clip.seconds(i), side + "Foot"))
        # Where the toes stand when the foot is flat: anything well below is through the floor.
        ground = np.median(np.sort(toes[:, 1])[:max(3, len(toes) // 5)])
        i = int(toes[:, 1].argmin())
        # A clip that spends most of its time off the ground never shows where the floor is.
        flies = np.median(toes[:, 1]) - toes[:, 1].min() > OFF_THE_GROUND
        if ground - toes[i, 1] > SUNK and not flies:
            out.append(note("warn", "sinks", "The %s toes go %.0f cm through the floor at %.2f s" % (
                low, (ground - toes[i, 1]) * 100, clip.seconds(i)), "Keep the ball of the foot down and bend the toes.",
                clip.seconds(i), side + "Toes"))
        # Both ends of the foot up by as much, and neither going anywhere: a step would be moving.
        # Counted from the first pose, so a clip that starts on a stool or a rung is not asked.
        up = np.minimum(ankle[:, 1] - ankle[0, 1], toes[:, 1] - toes[0, 1])
        level = abs((ankle - toes)[:, 1] - (ankle - toes)[0, 1]) < 0.02
        still = np.append(np.linalg.norm(np.diff(ankle, axis=0), axis=1) < HOVERS_STILL * 30 / clip.fps, True)
        held = max(stretches((up > HOVERS) & level & still), key=lambda s: s[1], default=(0, 0))
        if held[1] / clip.fps >= HOVERS_FOR:
            out.append(note("warn", "hovers", "The %s foot hangs %.0f cm off the floor for %.1f s, from %.2f s" % (
                low, np.median(up[held[0]:sum(held)]) * 100, held[1] / clip.fps, clip.seconds(held[0])),
                "Unless it stands on something. A clip made for other legs does this: see tools/anim/react/plant_clips.py.",
                clip.seconds(held[0]), side + "Foot"))
        # Rolling off the ball of the foot bends the toes; a stiff boot tips on its point.
        raised = ankle[:, 1] - ankle[:, 1].min() > 0.05
        rolling = raised & (toes[:, 1] - toes[:, 1].min() < 0.015)
        if rolling.sum() >= 4 and np.ptp(ankle[:, 1]) > 0.06 and clip.of(side + "Toes").sum() < 1.0:
            out.append(note("warn", "stiff toes", "The %s heel lifts and the toes never bend" % low,
                            "Bend the toes back as the heel comes up, 15 to 30 degrees.",
                            clip.seconds(int(np.argmax(rolling))), side + "Toes"))
    return out


def seam(clip):
    if not clip.loops or len(clip.turn) < 3:
        return []
    ends = np.degrees(2 * np.arccos(np.abs(np.sum(clip.turn[0] * clip.turn[-1], axis=1)).clip(0, 1)))
    i = int(ends.argmax())
    # The last frame may be one step before the first: allow it the clip's own pace there.
    pace = max(clip.speed[0, i], clip.speed[-1, i])
    if ends[i] > LOOP and ends[i] > JUMP_TIMES * max(pace, 1.0):
        return [note("warn", "loop", "%s is %.0f degrees off where it goes round" % (clip.bones[i], ends[i]),
                     "Match the last pose to the first, or play it once.", clip.seconds(len(clip.turn) - 1), clip.bones[i])]
    return []


def stalls(clip):
    """A clip whose first pose sits a frame late holds still for it every time round: a hitch in every stride."""
    if not clip.loops or len(clip.speed) < 6:
        return []
    fastest = clip.speed.max(axis=1)
    for at, near in ((0, fastest[1:3]), (len(fastest) - 1, fastest[-3:-1])):
        if near.min() > STALL and fastest[at] < near.min() * 0.1:
            return [note("fail", "stall", "Everything stops for a frame where it goes round",
                         "Its first pose is a frame late (Meshy's always are): start_at_zero.py moves it.",
                         clip.seconds(at))]
    return []


def judge(clip):
    out = []
    for check in (jumps, whips, jitter, frozen, machine_starts, together, twinned, slides, wrists, hands, skin, feet, seam, stalls):
        out += check(clip)
    return out


# --------------------------------------------------------------------- reading
def read(folder):
    """The clips MotionSampler wrote in `folder`, and the names it could not find."""
    with open(os.path.join(folder, "motion.json"), encoding="utf-8") as f:
        said = json.load(f)
    data = np.fromfile(os.path.join(folder, "motion.bin"), dtype="<f4")
    bones, clips, missing = [b["name"] for b in said["bones"]], [], []
    hands_file = os.path.join(folder, "hands.json")
    skin_of = hand_skin.load(hands_file) if os.path.isfile(hands_file) else None
    for each in said["clips"]:
        if not each["found"]:
            missing.append(each["clip"])
            continue
        size = each["frames"] * len(bones) * 7
        block = data[int(each["start"]):int(each["start"]) + size].reshape(-1, len(bones), 7)
        times = said.get("times")
        rate = (len(times) - 1) / (times[-1] - times[0]) if times else said["fps"]
        clip = Clip(each["clip"], bones, block[:, :, :3], block[:, :, 3:], rate, each["loops"], times)
        clip.playing, clip.skin = said.get("playing"), skin_of
        clips.append(clip)
    return clips, missing


def played(folder):
    """What each person did in the running game: 1 if anybody glitched."""
    failed = False
    for name in sorted(os.listdir(folder)):
        if not os.path.isfile(os.path.join(folder, name, "motion.json")):
            continue
        for clip in read(os.path.join(folder, name))[0]:
            notes = judge(clip)
            for each in notes:
                if each["at"] is not None and clip.playing:
                    k = int(np.searchsorted(clip.times, each["at"]).clip(0, len(clip.playing) - 1))
                    near = clip.playing[max(0, k - 5):k + 3]
                    each["what"] += " (in %s)" % " into ".join(dict.fromkeys(near))
            failed = say(clip, notes) == "FAIL" or failed
    return 1 if failed else 0


def parts_of(name):
    if name.endswith(".tres"):
        return name if name.startswith("res://") else "res://" + os.path.relpath(name, ROOT).replace("\\", "/")
    if not os.path.isfile(os.path.join(ROOT, "data/characters/cast", name + ".tres")):
        raise Stop("nobody called %s in data/characters/cast" % name)
    return "res://data/characters/cast/%s.tres" % name


def other_bones(glb):
    """The body parts a clip's import settings look for under a name its file hasn't got. Settings left
    behind by the file it replaced do this, and the person stands frozen instead of moving."""
    if not os.path.isfile(glb) or not os.path.isfile(glb + ".import"):
        return []
    with open(glb + ".import", encoding="utf-8") as f:
        asked = re.findall(r'"bone_map/(\w+)":&"([^"]+)"', f.read())
    with open(glb, "rb") as f:
        size = struct.unpack("<5I", f.read(20))[3]
        nodes = {re.sub(r"[:/.]", "_", n.get("name", "")) for n in json.loads(f.read(size)).get("nodes", [])}
    return [part for part, bone in asked if part in ("Hips", "Spine", "LeftUpperArm", "RightUpperArm", "LeftFoot")
            and re.sub(r"[:/.]", "_", bone) not in nodes]


def misread(name, wanted=()):
    """Which of a person's clips are read by another skeleton's bones, as (clip, file)."""
    with open(os.path.join(ROOT, parts_of(name)[len("res://"):]), encoding="utf-8") as f:
        clips = re.findall(r'&"(\w+)": "res://([^"#]+\.glb)', f.read())
    return [(clip, path) for clip, path in clips
            if (not wanted or clip in wanted) and other_bones(os.path.join(ROOT, path))]


def godot(words, seconds):
    # Filming draws, so it waits for the graphics card. Reading poses doesn't.
    card = contextlib.nullcontext() if "--headless" in words else turns.take("filming a clip", queue=turns.CARD)
    try:
        with card:
            done = subprocess.run(quiet.command([GODOT, "--path", "."] + words), cwd=ROOT, capture_output=True,
                                  text=True, errors="replace", timeout=seconds)
    except subprocess.TimeoutExpired:
        raise Stop("Godot did not finish in %d s" % seconds)
    if done.returncode != 0:
        lines = [l for l in (done.stdout + done.stderr).splitlines() if "ERROR" in l or "motion_" in l]
        raise Stop("Godot could not do it:\n  " + "\n  ".join(lines[:8]))


def sample(name, clips=(), folder=None, raw=False):
    """Plays the clips on the character, headless, and returns (clips, missing)."""
    keep = folder or tempfile.mkdtemp(prefix="motion_")
    os.makedirs(keep, exist_ok=True)
    godot(["--headless", SAMPLE, "--", parts_of(name), keep.replace("\\", "/")] + ([",".join(clips)] if clips else [])
          + (["--raw"] if raw else []), 280)
    clips, missing = read(keep)
    if not clips:
        raise Stop("%s has no body to play on: is the art here (tools/art/art.py check) and imported?" % name)
    return clips, missing


def film(name, clips, folder, at=None):
    os.makedirs(folder, exist_ok=True)
    godot([FILM, "--", parts_of(name), os.path.abspath(folder).replace("\\", "/"), ",".join(clips)]
          + (["--at=%s" % at] if at is not None else []), 580)


def creature(body, moves, clips, out, extra=()):
    """Every clip of a creature, filmed and read from its own bones."""
    out = os.path.abspath(out).replace("\\", "/")
    os.makedirs(out, exist_ok=True)
    godot(["res://scenes/tools/creature_film.tscn", "--", body, out, moves]
          + ([",".join(clips)] if clips else []) + list(extra), 900)
    return read(out)[0]


def slowly(count, fps, at=None):
    """The frames a film shows, in order: the clip twice, then slowly (all of it, or round `at`)."""
    frames = list(range(count))
    slow = frames
    if at is not None:
        middle = int(round(at * fps))
        slow = [f for f in frames if abs(f - middle) <= 12] or frames
    hold = [frames[-1]] * int(fps / 3)
    return (frames + hold) * 2 + [f for f in slow for _ in range(4)] + hold


def video(name, clip, out, was=None, at=None, extra=()):
    from PIL import Image, ImageDraw, ImageFont
    with tempfile.TemporaryDirectory() as work:
        rows = []
        for label, parts in ((("BEFORE", was),) if was else ()) + (("AFTER" if was else "", name),):
            folder = os.path.join(work, label or "clip")
            os.makedirs(folder)
            godot([FILM, "--", parts_of(parts), folder.replace("\\", "/"), clip, "--every", *extra], 280)
            shots = sorted(os.listdir(os.path.join(folder, clip)))
            rows.append((label, [os.path.join(folder, clip, s) for s in shots]))
        count = max(len(shots) for _, shots in rows)
        reel, font = os.path.join(work, "reel"), ImageFont.load_default(56)
        os.makedirs(reel)
        made = {}
        for number, frame in enumerate(slowly(count, 30, at)):
            if frame not in made:
                pictures = [Image.open(shots[min(frame, len(shots) - 1)]) for _, shots in rows]
                whole = Image.new("RGB", (pictures[0].width, sum(p.height for p in pictures)))
                draw, top = ImageDraw.Draw(whole), 0
                for (label, _), picture in zip(rows, pictures):
                    whole.paste(picture, (0, top))
                    draw.text((28, top + 20), label, font=font, fill="white", stroke_width=4, stroke_fill="black")
                    top += picture.height
                made[frame] = whole
            made[frame].save(os.path.join(reel, "%05d.png" % number), compress_level=1)
        os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
        done = subprocess.run([BLENDER, "-b", "--factory-startup", "--python", os.path.join(ROOT, "tools/anim/encode_video.py"),
                               "--", reel, os.path.abspath(out), "30"], capture_output=True, text=True, errors="replace", timeout=280)
        if done.returncode != 0 or not os.path.isfile(out):
            raise Stop("Blender could not make the film: %s" % (done.stdout + done.stderr)[-500:])


def say(clip, notes):
    worst = "FAIL" if any(n["level"] == "fail" for n in notes) else "warn" if notes else "ok"
    print("%-5s %s (%.2f s)" % (worst, clip.name, clip.seconds(len(clip.turn) - 1)))
    for each in notes:
        print("      %s: %s\n            %s" % (each["level"], each["what"], each["fix"]))
    return worst


def main(words):
    options = dict(w[2:].split("=", 1) for w in words if w.startswith("--") and "=" in w)
    plain = [w for w in words if not w.startswith("--")]
    if not plain or plain[0] not in ("check", "film", "strip", "video", "played", "creature", "audit") or (plain[0] != "audit" and len(plain) < 2):
        print(__doc__)
        return 2
    what, rest, out = plain[0], plain[1:], options.get("out")
    if what in ("film", "strip", "video", "creature", "audit") and not out:
        raise Stop("%s needs --out=FOLDER, outside the repo" % what)
    if what == "strip":
        film(rest[0], [rest[1]], out, float(rest[2]))
        print("pictures in %s" % out)
        return 0
    if what == "video":
        video(rest[0], rest[1], out, options.get("was"), float(options["at"]) if "at" in options else None,
              ["--%s=%s" % (k, options[k]) for k in ("close", "thing") if k in options])
        print("film: %s" % out)
        return 0
    if what == "played":
        return played(rest[0])
    failed = False
    if what == "creature":
        if len(rest) < 2:
            raise Stop("creature needs a BODY and its MOVES")
        extra = ["--%s=%s" % (k, options[k]) for k in ("turn", "set") if k in options]
        for clip in creature(rest[0], rest[1], rest[2:], out, extra):
            failed = say(clip, jumps(clip) + jitter(clip) + seam(clip)) == "FAIL" or failed
        return 1 if failed else 0
    names = rest[:1] if what != "audit" else rest or sorted(
        f[:-5] for f in os.listdir(os.path.join(ROOT, "data/characters/cast")) if f.endswith(".tres"))
    wanted = rest[1:] if what != "audit" else []
    report = {}
    for name in names:
        label = os.path.basename(name).replace(".tres", "")
        folder = os.path.join(out, label) if out else None
        clips, missing = sample(name, wanted, folder, "--raw" in words)
        print("== %s: %d clips%s" % (label, len(clips), ", no such, or not made for these bones: " + ", ".join(missing) if missing else ""))
        report[label] = {c.name: judge(c) for c in clips}
        for clip in clips:
            failed = say(clip, report[label][clip.name]) == "FAIL" or failed
        for clip, path in misread(name, wanted):
            print("FAIL  %s is read by another skeleton's bones, so it doesn't play\n            Copy the bone map "
                  "from the .import of a clip made on the same rig into %s.import, and import again." % (clip, path))
            failed = True
        failed = failed or bool(missing and wanted)
        if what in ("film", "audit"):
            film(name, [c.name for c in clips], folder)
    if out:
        with open(os.path.join(out, "report.json"), "w", encoding="utf-8") as f:
            json.dump(report, f, indent=1)
    return 1 if failed else 0


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv[1:]))
    except Stop as wrong:
        print("motion: %s" % wrong)
        sys.exit(2)
