"""Hand-made moves with real contacts (#995): Clem lighting the lamp on your belt, and
Nell taking the ring on the front door.

    blender -b --python tools/anim/story_clips.py -- data/art/story_moves.tres
    godot_console.exe --headless --path . -s res://tools/anim/save_story_moves.gd

Each character's rest skeleton is in `tools/anim/rigs/` (names and joint places only, dumped
from the game), so the arms, legs and fingers are solved here to the very point each must
touch, keyed as plain rotations. Nothing is posed by the engine.

    Lamp_Light, Lamp_Rest    Clem kneels, pinches at the wick, holds, draws back and watches
    Lamp_Rise                Clem pushes off their knee and stands
    Lamp_Show, Lamp_Wait     you hold your arm back from the lamp on your hip
    Door_Open                Nell takes the ring, turns it, pulls the door while stepping back

The door, the ring and Nell's steps back are moved by `scripts/night/door_pull.gd` in time
with Door_Open: the numbers marked (DoorPull) below are its numbers too.

Places are written in the character's own model space (x to their right, y up, -z ahead,
from their feet), in metres.
"""

import json
import math
import os
import sys

from mathutils import Matrix, Quaternion, Vector

FPS = 30
HERE = os.path.dirname(os.path.abspath(__file__))
UP = Vector((0, 1, 0))

# The lamp on the belt, in Clem's space as they kneel to it: its glass, and where the
# fingers meet on the side of it that faces them (lamp_lighting.gd puts the two there).
LAMP = Vector((0.06, 0.66, -0.31))
# Where its glass is seen to hang once they are both posed, a finger's end short of its middle.
WICK = Vector((0.02, 0.714, -0.266))

# The front door, from where Nell stands to take its ring (DoorPull).
STAND = Vector((-0.10, 0.02, -3.53))
RING = Vector((0.318, 1.0, -3.905))
RING_HANG = 0.055
HINGE = Vector((1.23, 0.0, -4.01))
PULL_FROM, PULL_TO = 1.45, 2.45
PULL_ANGLE = math.radians(28.0)
STEP_BACK = Vector((0.10, 0.0, 0.40))
LIFT, TWIST = math.radians(34.0), math.radians(24.0)
DOOR_LENGTH = 3.2


def smooth(a, b, x):
    x = min(1.0, max(0.0, (x - a) / (b - a)))
    return x * x * (3 - 2 * x)


def lerp(a, b, t):
    return a + (b - a) * t


def curve(keys, t):
    """Eases from one (time, value) key to the next."""
    if t <= keys[0][0]:
        return keys[0][1]
    for (t0, a), (t1, b) in zip(keys, keys[1:]):
        if t <= t1:
            return lerp(a, b, smooth(t0, t1, t))
    return keys[-1][1]


def turn(axis, degrees):
    return Quaternion(Vector(axis), math.radians(degrees))


def frame(one, two):
    """A square frame whose first axis is `one` and whose second leans to `two`."""
    x = one.normalized()
    y = (two - x * two.dot(x)).normalized()
    return Matrix((x, y, x.cross(y))).transposed()


def delta(one, two, to_one, to_two):
    """The turn that takes one pair of directions to another."""
    return (frame(to_one, to_two) @ frame(one, two).transposed()).to_quaternion()


class Rig:
    def __init__(self, name):
        with open(os.path.join(HERE, "rigs", name + ".json")) as file:
            data = json.load(file)
        self.scale = data["motion_scale"]
        self.offset = Vector(data["xform"][9:12])
        self.names, self.parent, self.local, self.rest, self.place = [], {}, {}, {}, {}
        for row in data["bones"]:
            bone, parent = row[0], row[1]
            at, q = Vector(row[2:5]), Quaternion((row[8], row[5], row[6], row[7]))
            self.names.append(bone)
            self.parent[bone] = parent
            self.local[bone] = at
            if parent is None:
                self.rest[bone], self.place[bone] = q.normalized(), at
            else:
                self.rest[bone] = (self.rest[parent] @ q).normalized()
                self.place[bone] = self.place[parent] + self.rest[parent] @ at

    def of(self, model):
        """A place in model space, in the skeleton's: it faces the other way."""
        p = model - self.offset
        return Vector((-p.x, p.y, -p.z))

    def way(self, model):
        return Vector((-model.x, model.y, -model.z))


class Pose:
    """One frame: every bone's turn away from rest, in the skeleton's space."""

    def __init__(self, rig, hips=Vector((0, 0, 0)), lean=0.0, twist=0.0, nod=0.0, look=0.0,
                 breathe=0.0, sink=None):
        self.rig = rig
        self.turns = {}
        self.at = {}
        # Skeleton space faces +z: a turn about x by + tips forward, about y by + turns left.
        self.hips_at = rig.place["Hips"] + rig.way(hips)
        pelvis = turn((0, 1, 0), twist * 0.35) @ turn((1, 0, 0), lean * 0.45)
        chest = turn((0, 1, 0), twist) @ turn((1, 0, 0), lean - breathe * 1.6)
        self.turns["Hips"] = pelvis
        for name, share in (("Spine", 0.35), ("Chest", 0.7), ("UpperChest", 1.0)):
            self.turns[name] = pelvis.slerp(chest, share)
        head = turn((0, 1, 0), look) @ turn((1, 0, 0), nod)
        self.turns["Neck"] = chest.slerp(head, 0.5)
        self.turns["Head"] = head
        self.breathe = breathe
        # How far out of reach each limb's end was asked to go, and how far a touch misses.
        self.short = {}
        self.miss = None

    def joint(self, name):
        """Where a joint is now."""
        if name == "Hips":
            return self.hips_at
        parent = self.rig.parent[name]
        return self.joint(parent) + self.turn_of(parent) @ (self.rig.place[name] - self.rig.place[parent])

    def turn_of(self, name):
        if name in self.turns:
            return self.turns[name]
        parent = self.rig.parent[name]
        return self.turn_of(parent) if parent else Quaternion()

    def limb(self, upper, lower, end, target, pole, rest_pole):
        """Reaches a two-bone limb to `target`, its middle joint towards `pole`."""
        rig = self.rig
        start = self.joint(upper)
        one = (rig.place[lower] - rig.place[upper]).length
        two = (rig.place[end] - rig.place[lower]).length
        line = target - start
        long = max(abs(one - two) + 0.01, min(line.length, (one + two) * 0.998))
        self.short[end] = max(0.0, line.length - (one + two))
        way = line.normalized()
        out = (pole - way * pole.dot(way)).normalized()
        along = (one * one - two * two + long * long) / (2 * long)
        middle = start + way * along + out * math.sqrt(max(0.0, one * one - along * along))
        tip = start + way * long
        for bone, child, a, b in ((upper, lower, start, middle), (lower, end, middle, tip)):
            old = rig.place[child] - rig.place[bone]
            self.turns[bone] = delta(old, rest_pole, b - a, out)

    def arm(self, side, wrist, pole, shrug=0.0):
        s = 1 if side == "Right" else -1
        chest = self.turns["UpperChest"]
        rig = self.rig
        lift = shrug + self.breathe * 1.5
        # Model right is the skeleton's -x.
        self.turns[side + "Shoulder"] = chest @ turn((0, 0, 1), -s * lift)
        self.limb(side + "UpperArm", side + "LowerArm", side + "Hand", rig.of(wrist),
                  rig.way(pole), Vector((0, 0, -1)))

    def hand_frame(self, side):
        rig = self.rig
        along = (rig.place[side + "MiddleProximal"] - rig.place[side + "Hand"]).normalized()
        across = rig.place[side + "LittleProximal"] - rig.place[side + "IndexProximal"]
        palm = along.cross(across).normalized()
        if palm.y > 0:
            palm.negate()
        return along, palm

    def hand(self, side, fingers, palm, curls, thumb=None):
        """Turns a hand so its fingers lie along `fingers` with the palm to `palm`, and curls them."""
        rig = self.rig
        along, face = self.hand_frame(side)
        whole = delta(along, face, rig.way(fingers), rig.way(palm))
        self.turns[side + "Hand"] = whole
        # The forearm takes half the roll, or the wrist wrings like a cloth.
        lower = self.turns[side + "LowerArm"]
        axis = (lower @ (rig.place[side + "Hand"] - rig.place[side + "LowerArm"])).normalized()
        spare = whole @ lower.inverted()
        swing = Vector((spare.x, spare.y, spare.z)).dot(axis)
        roll = 2 * math.atan2(swing, spare.w)
        roll = (roll + math.pi) % (2 * math.pi) - math.pi
        self.turns[side + "LowerArm"] = Quaternion(axis, roll * 0.55) @ lower
        hinge = along.cross(face).normalized()
        for finger, bends in zip(("Index", "Middle", "Ring", "Little"), curls):
            total = 0.0
            for part, bend in zip(("Proximal", "Intermediate", "Distal"), bends):
                total += bend
                self.turns[side + finger + part] = whole @ Quaternion(hinge, math.radians(total))
        if thumb is not None:
            self.thumb(side, thumb)

    def tip(self, side, finger):
        """The very end of a finger, which has no joint of its own."""
        rig = self.rig
        last = side + finger + "Distal"
        before = side + finger + ("Proximal" if finger == "Thumb" else "Intermediate")
        return self.joint(last) + self.turn_of(last) @ ((rig.place[last] - rig.place[before]) * 0.9)

    def thumb(self, side, target):
        """Bends the thumb until its tip is at `target` (skeleton space)."""
        parts = [side + "Thumb" + p for p in ("Metacarpal", "Proximal", "Distal")]
        base = self.turns[side + "Hand"]
        bent = [Quaternion()] * 3
        for _ in range(24):
            for i in (2, 1, 0):
                for j in range(3):
                    self.turns[parts[j]] = bent[j] @ base
                at = self.joint(parts[i])
                now, want = self.tip(side, "Thumb") - at, target - at
                if now.length < 1e-5 or want.length < 1e-5:
                    continue
                step = now.rotation_difference(want)
                step = Quaternion().slerp(step, 0.5)
                for j in range(i, 3):
                    bent[j] = step @ bent[j]
                    # No further than a thumb goes.
                    if bent[j].angle > math.radians(75 if j == 0 else 95):
                        bent[j] = Quaternion(bent[j].axis, math.radians(75 if j == 0 else 95))
        for j in range(3):
            self.turns[parts[j]] = bent[j] @ base

    def leg(self, side, ankle, pole=Vector((0, 0, -1)), flat=True):
        rig = self.rig
        self.limb(side + "UpperLeg", side + "LowerLeg", side + "Foot", rig.of(ankle),
                  rig.way(pole), Vector((0, 0, 1)))
        self.turns[side + "Foot"] = Quaternion() if flat else self.turns[side + "LowerLeg"]
        self.turns[side + "Toes"] = self.turns[side + "Foot"]

    def baked(self):
        """Each bone's own turn from its parent, and the hips' place, as Godot keys them."""
        rig = self.rig
        world = {n: self.turn_of(n) @ rig.rest[n] for n in rig.names}
        own = {}
        for name in rig.names:
            parent = rig.parent[name]
            own[name] = world[name] if parent is None else world[parent].inverted() @ world[name]
        root = rig.parent["Hips"]
        at = self.hips_at if root is None else rig.rest[root].inverted() @ (self.hips_at - rig.place[root])
        return own, at / rig.scale


def foot(rig, side):
    """Where an ankle rests, in model space."""
    p = rig.place[side + "Foot"]
    return Vector((-p.x, p.y, -p.z)) + rig.offset


def wrist_for(pose, side, fingers, palm, curls, spot, point, thumb_off):
    """The wrist that puts the hand's `point` on `spot`: found by posing the hand once."""
    wrist = spot - fingers.normalized() * 0.09
    for _ in range(3):
        pose.arm(side, wrist, Vector((1 if side == "Right" else -1, -0.7, 0.3)))
        pose.hand(side, fingers, palm, curls)
        held = pose.joint(side + point)
        here = Vector((-held.x, held.y, -held.z)) + pose.rig.offset
        wrist += spot + thumb_off - here
    return wrist


RELAXED = [(12, 16, 10), (16, 20, 12), (20, 24, 14), (24, 28, 16)]


def hang(pose, side):
    """An arm at the side, the hand relaxed."""
    s = 1 if side == "Right" else -1
    shoulder = pose.joint(side + "UpperArm")
    at = Vector((-shoulder.x, shoulder.y, -shoulder.z)) + pose.rig.offset
    long = (pose.rig.place[side + "Hand"] - pose.rig.place[side + "UpperArm"]).length
    return at + Vector((s * 0.07, -long * 0.93, -0.02))


def clem_lamp(rig, t):
    """Kneeling to the lamp: down and reaching, pinch at 1.0, the flame at 1.35, back at 1.8."""
    down = curve([(0.0, 0.0), (0.85, 1.0)], t)
    reach = curve([(0.15, 0.0), (0.95, 1.0), (1.5, 1.0), (2.1, 0.35)], t)
    pinch = curve([(0.8, 0.0), (1.1, 1.0), (1.5, 1.0), (1.85, 0.15)], t)
    breathe = math.sin(math.tau * t / 2.4) * smooth(1.0, 1.6, t)
    pose = Pose(rig, hips=Vector((0.0, -0.21 * down, 0.04 * down)), lean=20 * down,
                twist=4 * down, nod=26 * down, look=-4 * down, breathe=breathe)
    for side, ahead in (("Left", -0.13), ("Right", 0.10)):
        rest = foot(rig, side)
        # The foot comes off the ground as it steps.
        lift = Vector((0.0, 0.05 * math.sin(math.pi * smooth(0.0, 0.7, t)), 0.0))
        pose.leg(side, rest + lift + Vector((0.0, 0.0, ahead * smooth(0.0, 0.7, t))))
    start = hang(pose, "Right")
    fingers = Vector((-0.1, -0.22, -1.0)).normalized()
    palm = Vector((-1.0, 0.1, 0.0))
    curls = [[lerp(a, b, pinch) for a, b in zip(one, two)] for one, two in zip(
        [(8, 10, 8), (26, 30, 20), (36, 40, 28), (44, 48, 32)],
        [(30, 34, 24), (52, 62, 40), (66, 74, 48), (72, 80, 52)])]
    end = wrist_for(pose, "Right", fingers, palm, curls, WICK, "IndexDistal", Vector((0.012, 0, 0)))
    wrist = start.lerp(end, reach) + Vector((0, 0.05, 0)) * math.sin(math.pi * reach)
    pose.arm("Right", wrist, Vector((0.8, -0.8, 0.2)))
    way = Vector((0.1, -1, -0.1)).normalized().lerp(fingers, reach).normalized()
    face = Vector((-1.0, 0.0, 0.1))
    spread = 0.035 * (1 - pinch) + 0.001
    pose.hand("Right", way, face.lerp(palm, reach), curls)
    index = pose.tip("Right", "Index")
    # The thumb comes to the forefinger's end from the near side of it.
    pose.thumb("Right", index + rig.way(Vector((-spread, -0.004, 0.0))))
    pose.miss = (index - rig.of(WICK)).length, (pose.tip("Right", "Thumb") - index).length
    # Then that hand comes to rest on its own thigh.
    rest = smooth(1.7, 2.35, t)
    if rest > 0:
        lay(rig, pose, "Right", wrist, way, face.lerp(palm, reach), curls, rest, 0.3)
    # The other hand rests on the knee.
    left = hang(pose, "Left").lerp(on_leg(rig, pose, "Left", 0.8), down)
    pose.arm("Left", left, Vector((-1.0, -0.3, 0.4)))
    pose.hand("Left", Vector((0.15, -0.55, -0.8)), Vector((0.2, -0.85, 0.5)), RELAXED,
              rig.of(left + Vector((0.05, -0.03, -0.03))))
    return pose


def on_leg(rig, pose, side, along):
    """Where a wrist rests on its own leg: `along` the thigh, 1 at the knee."""
    s = 1 if side == "Right" else -1
    top, knee = pose.joint(side + "UpperLeg"), pose.joint(side + "LowerLeg")
    at = top.lerp(knee, along)
    at = Vector((-at.x, at.y, -at.z)) + rig.offset
    return at + Vector((s * 0.01, 0.07, 0.05))


def lay(rig, pose, side, wrist, fingers, palm, curls, much, along):
    """Brings a hand `much` of the way from where it is to lie on its thigh."""
    s = 1 if side == "Right" else -1
    to = wrist.lerp(on_leg(rig, pose, side, along), much)
    pose.arm(side, to, Vector((s * 1.0, -0.3, 0.4)))
    way = fingers.normalized().lerp(Vector((-s * 0.15, -0.55, -0.8)).normalized(), much)
    face = palm.normalized().lerp(Vector((-s * 0.2, -0.85, 0.5)).normalized(), much)
    soft = [[lerp(a, b, much) for a, b in zip(one, two)] for one, two in zip(curls, RELAXED)]
    pose.hand(side, way, face, soft, rig.of(to + Vector((-s * 0.05, -0.03, -0.03))))


def clem_rise(rig, t):
    """Up off one knee: weight over the front foot, a push on it, hips, and the head last."""
    down = 1 - smooth(0.2, 0.82, t)
    over = smooth(0.0, 0.3, t) * (1 - smooth(0.35, 0.82, t))
    head = 1 - smooth(0.45, 0.9, t)
    pose = Pose(rig, hips=Vector((-0.02 * over, -0.21 * down, 0.04 * down - 0.07 * over)),
                lean=20 * down + 16 * over, twist=4 * down, nod=26 * head, look=-4 * head)
    # The front foot (their left) bears the weight, so it is the last to come back.
    for side, ahead, lifts, lands in (("Right", 0.10, 0.35, 0.65), ("Left", -0.13, 0.62, 0.9)):
        back = smooth(lifts, lands, t)
        lift = Vector((0.0, 0.04 * math.sin(math.pi * back), 0.0))
        pose.leg(side, foot(rig, side) + lift + Vector((0.0, 0.0, ahead * (1 - back))))
    for side, leaves, hangs, along in (("Left", 0.45, 0.85, 0.8), ("Right", 0.1, 0.55, 0.3)):
        free = smooth(leaves, hangs, t)
        s = 1 if side == "Right" else -1
        lay(rig, pose, side, hang(pose, side), Vector((0.0, -1.0, -0.1)),
            Vector((-s * 1.0, 0.0, 0.0)), RELAXED, 1 - free, along)
    return pose


def you_show(rig, t, wait=False):
    """Your left arm drawn back off your hip, your eyes on the lamp."""
    up = 1.0 if wait else smooth(0.0, 0.6, t)
    breathe = math.sin(math.tau * t / 2.4) * (1.0 if wait else up)
    pose = Pose(rig, lean=3 * up, twist=-5 * up, nod=24 * up, look=24 * up, breathe=breathe)
    for side in ("Left", "Right"):
        pose.leg(side, foot(rig, side))
    # Down behind the hip, the elbow kept in: out wide it lands on Clem's face.
    left = hang(pose, "Left").lerp(Vector((-0.18, 0.65, 0.28)), up)
    pose.arm("Left", left, Vector((-0.3, 0.0, 1.0)))
    curls = [[lerp(a, a * 1.6, up) for a in finger] for finger in RELAXED]
    pose.hand("Left", Vector((-0.05, -0.9, 0.3)), Vector((1.0, 0.0, -0.1)), curls,
              rig.of(left + Vector((0.04, -0.04, -0.01))))
    right = hang(pose, "Right")
    pose.arm("Right", right, Vector((1.0, -0.3, 0.6)))
    pose.hand("Right", Vector((0.0, -1.0, -0.1)), Vector((-1.0, 0.0, 0.0)), RELAXED,
              rig.of(right + Vector((-0.03, -0.05, -0.04))))
    return pose


def pulled(t):
    return smooth(PULL_FROM, PULL_TO, t)


def ring_at(t):
    """The bottom of the ring as the hand is solved against it: lifted off the door, turned,
    and gone with it. In the game the ring now follows the fingers as built instead
    (DoorPull.turn_ring): they fall a little short of these numbers, which left it out of
    the hand. The clip was approved as made from them, so they stay."""
    lift = LIFT * curve([(0.95, 0.0), (1.2, 1.0), (2.5, 1.0), (2.8, 0.0)], t)
    twist = TWIST * curve([(1.18, 0.0), (1.42, 1.0), (2.5, 1.0), (2.8, 0.0)], t)
    hang_from = RING + Vector((0, RING_HANG, 0))
    drop = Vector((0, -RING_HANG * 2 + 0.01, 0))
    drop = Quaternion((1, 0, 0), -lift) @ drop
    drop = Quaternion((0, 0, 1), twist) @ drop
    point = hang_from + drop
    swung = Quaternion((0, 1, 0), PULL_ANGLE * pulled(t)) @ (point - HINGE) + HINGE
    return swung, twist


def nell_door(rig, t):
    # Where she has stepped back to: the clip keys her body from there.
    root = STAND + STEP_BACK * pulled(t)
    spot, twist = ring_at(min(t, 2.5))
    spot = spot - root
    # Her eyes go first, her shoulder after them, then the hand.
    eyes = curve([(0.0, 0.0), (0.4, 1.0), (2.4, 1.0), (2.9, 0.0)], t)
    shoulder = curve([(0.15, 0.0), (0.7, 1.0), (1.45, 1.0), (2.45, 0.45), (2.95, 0.0)], t)
    reach = curve([(0.3, 0.0), (0.98, 1.0), (2.45, 1.0), (2.9, 0.0)], t)
    hook = curve([(0.85, 0.0), (1.12, 1.0), (2.45, 1.0), (2.65, 0.0)], t)
    breathe = math.sin(math.tau * t / 2.6)
    pose = Pose(rig, hips=Vector((0.07 * shoulder, -0.03 * shoulder, -0.04 * shoulder)),
                lean=13 * shoulder - 5 * pulled(t) * reach, twist=-20 * shoulder,
                nod=20 * eyes, look=-24 * eyes, breathe=breathe)
    for side, lifts, lands in (("Left", 1.55, 1.95), ("Right", 2.0, 2.4)):
        stride = smooth(lifts, lands, t)
        stands = STAND + foot(rig, side) + STEP_BACK * stride
        stands.y += 0.05 * math.sin(math.pi * stride)
        pose.leg(side, stands - root)
    start = hang(pose, "Right")
    fingers = Vector((0.25, -0.72, -0.62)).normalized()
    palm = Vector((0.05, -0.55, 0.85))
    palm = Quaternion((0, 0, 1), twist) @ palm
    fingers = Quaternion((0, 0, 1), twist * 0.6) @ fingers
    curls = [[lerp(a, b, hook) for a, b in zip(one, two)] for one, two in zip(
        [(10, 14, 8), (14, 18, 10), (22, 26, 16), (28, 32, 20)],
        [(20, 80, 55), (24, 86, 60), (50, 80, 55), (58, 84, 55)])]
    held = wrist_for(pose, "Right", fingers, palm, curls, spot, "MiddleIntermediate",
                     Vector((0.0, -0.008, -0.006)))
    wrist = start.lerp(held, reach) + Vector((0, 0.07, 0.03)) * math.sin(math.pi * reach)
    pose.arm("Right", wrist, Vector((0.9, -0.8, 0.45)), shrug=5 * shoulder)
    way = Vector((0.05, -1, -0.1)).normalized().lerp(fingers, reach).normalized()
    face = Vector((-1.0, 0.0, 0.0)).lerp(palm, reach)
    pose.hand("Right", way, face, curls)
    # The thumb closes over the ring from the room's side.
    over = pose.rig.of(spot + Vector((-0.012, 0.0, 0.018)))
    index = pose.tip("Right", "Index")
    pose.thumb("Right", index.lerp(over, hook) + rig.way(Vector((-0.03 * (1 - hook), 0, 0.02))))
    pose.miss = (pose.joint("RightMiddleIntermediate") - rig.of(spot)).length, \
        (pose.tip("Right", "Thumb") - over).length
    # The other holds the lantern, out to the side: the game holds that arm there.
    # High enough to hang clear of the window seat, and back far enough to be off the wall.
    # Its elbow drops at the end, into the way the game holds that arm as she walks off.
    walking = smooth(2.65, DOOR_LENGTH, t)
    left = Vector((-0.42, 1.14, -0.06)).lerp(Vector((-0.37, 1.13, -0.08)), walking)
    pose.arm("Left", left, Vector((-1.0, -0.05, 0.35)).lerp(Vector((-0.6, -1.0, 0.35)), walking))
    pose.hand("Left", Vector((0.1, -0.45, -0.9)), Vector((1.0, 0.0, 0.0)),
              [(50, 70, 45)] * 4, rig.of(left + Vector((0.01, 0.0, -0.08))))
    return pose


CLIPS = {
    "Lamp_Light": ("clem", 3.6, False, lambda r, t: clem_lamp(r, t)),
    # One breath, going on from where Lamp_Light stops.
    "Lamp_Rest": ("clem", 2.4, True, lambda r, t: clem_lamp(r, 3.6 + t if t < 1.2 else 1.2 + t)),
    "Lamp_Rise": ("clem", 0.9, False, lambda r, t: clem_rise(r, t)),
    "Lamp_Show": ("player", 0.9, False, lambda r, t: you_show(r, t)),
    "Lamp_Wait": ("player", 2.4, True, lambda r, t: you_show(r, 0.9 + t, True)),
    "Door_Open": ("nell", DOOR_LENGTH, False, lambda r, t: nell_door(r, t)),
}


def write(path, clips):
    out = ['[gd_resource type="AnimationLibrary" format=3]', "",
           "; Made by tools/anim/story_clips.py in Blender. Change it there and run it again.", ""]
    for name, (rig, length, loops, keys) in clips.items():
        out += ['[sub_resource type="Animation" id="%s"]' % name, 'resource_name = "%s"' % name,
                "length = %s" % length, "loop_mode = %d" % loops, "step = %s" % (1 / FPS)]
        tracks = [("position_3d", "Hips", [tuple(at) for _, at in keys])]
        tracks += [("rotation_3d", n, [(q.x, q.y, q.z, q.w) for q in (k[0][n] for k in keys)])
                   for n in rig.names if not n.startswith(("head", "LeftEye", "RightEye"))]
        for i, (kind, bone, values) in enumerate(tracks):
            text = ", ".join("%g, 1, %s" % (min(f / FPS, length), ", ".join("%.5f" % v for v in value))
                             for f, value in enumerate(values))
            out += ['tracks/%d/type = "%s"' % (i, kind), "tracks/%d/imported = false" % i,
                    "tracks/%d/enabled = true" % i, 'tracks/%d/path = NodePath("%%GeneralSkeleton:%s")' % (i, bone),
                    "tracks/%d/interp = 1" % i, "tracks/%d/loop_wrap = true" % i,
                    "tracks/%d/keys = PackedFloat32Array(%s)" % (i, text)]
        out.append("")
    out += ["[resource]", "_data = {"]
    out += [",\n".join('&"%s": SubResource("%s")' % (n, n) for n in clips), "}", ""]
    with open(path, "w", newline="\n") as file:
        file.write("\n".join(out))


def main():
    words = sys.argv[sys.argv.index("--") + 1:]
    rigs = {n: Rig(n) for n in ("clem", "player", "nell")}
    made = {}
    for name, (who, length, loops, move) in CLIPS.items():
        rig = rigs[who]
        keys, last = [], {}
        for f in range(int(round(length * FPS)) + 1):
            posed = move(rig, f / FPS)
            own, at = posed.baked()
            if f % 6 == 0 and posed.miss:
                print("TOUCH %s %.2f miss %.3f thumb %.3f short %s" % (name, f / FPS, *posed.miss,
                      {k: round(v, 3) for k, v in posed.short.items() if v > 0.005}))
            for bone, q in own.items():
                if bone in last and last[bone].dot(q) < 0:
                    q.negate()
                last[bone] = q
            keys.append((own, at))
        made[name] = (rig, length, int(loops), keys)
        print("CLIP", name)
    write(os.path.abspath(words[0]), made)


main()
