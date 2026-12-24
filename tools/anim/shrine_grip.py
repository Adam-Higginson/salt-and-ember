"""Closes the hands on each other in the pull at the old stone (#977), here in Blender.

    blender -b --factory-startup --python tools/anim/shrine_grip.py -- OUT_FOLDER BOY.glb GIRL.glb

BOY.glb and GIRL.glb are assets/third_party/characters/twin_boy/approved/model.glb and twin_girl's.

OUT_FOLDER holds dump_boy.json and dump_girl.json (tools/anim/shrine_grip_dump.tscn: where every
arm bone is, frame by frame, with that twin as the player), and gets made_boy.json and
made_girl.json for `shrine_film.gd -- grip` to put into data/art/night/shrine_grip.res.

Each frame, each hand is turned so that its fingers cross the arm it has hold of, laid flat on it,
and closed joint by joint until the skin meets the other twin's own skin. Nothing is assumed about
where the grip is, so it follows the slip from the wrist to the fingers.
"""

import json
import math
import os
import random
import sys

import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector
from mathutils.bvhtree import BVHTree

FPS = 30
FINGERS = ("Index", "Middle", "Ring", "Little")
JOINTS = ("Proximal", "Intermediate", "Distal")
THUMB = ("Metacarpal", "Proximal", "Distal")
MOST = (80, 95, 65)  # how far each joint of a finger can bend, in degrees
STEP = (4.0, 5.0, 3.5)
SKIN = 0.002  # how far the skin gives where it's pressed, in metres
ACROSS = 55.0  # how far the fingers are turned across the arm they close on, in degrees
UNDER = 0.032  # how far the knuckles ride from the middle of the arm they're over, in metres
HOOKED = 0.011  # how far each hooked hand is from the line between them
HOOK = (30.0, 75.0, 55.0)  # how fingers bend to hook another's
SECOND = (38.0, 62.0, 45.0)  # and how the second hand is shaped before it's laid on
SWIVEL = 70.0  # how far the elbow may swing to keep the wrist straight
# What the twins' own files call the bones the game calls something else.
CALLED = {s + a: s + b for s in ("Left", "Right") for a, b in (("Arm", "UpperArm"), ("ForeArm", "LowerArm"))}
# The hands that hold, in the order they close.
GRIPS = (("Hero", "Left"), ("Clem", "Right"), ("Hero", "Right"))


def mat(flat):
    m = Matrix.Identity(4)
    for column in range(3):
        for row in range(3):
            m[row][column] = flat[column * 3 + row]
    for row in range(3):
        m[row][3] = flat[9 + row]
    return m


def smooth(x):
    x = min(1.0, max(0.0, x))
    return x * x * (3 - 2 * x)


class Body:
    """A twin's arm and hand skin, in the space Godot skins it in."""

    def __init__(self, path, bones):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=path)
        rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
        rig.animation_data_clear()
        self.heads = {CALLED.get(b.name, b.name): self.godot(rig.matrix_world @ b.head_local)
                      for b in rig.data.bones}
        points, weights, faces = [], [], []
        index = {n: i for i, n in enumerate(bones)}
        for thing in bpy.data.objects:
            if thing.type != "MESH" or thing.name.startswith("Icosphere"):
                continue
            names = {g.index: CALLED.get(g.name, g.name) for g in thing.vertex_groups}
            took = {}
            for v in thing.data.vertices:
                mine = {index[names[g.group]]: g.weight for g in v.groups if names[g.group] in index}
                if sum(mine.values()) < 0.5:
                    continue
                total = sum(mine.values())
                row = np.zeros(len(bones))
                for i, w in mine.items():
                    row[i] = w / total
                took[v.index] = len(points)
                points.append(self.godot(thing.matrix_world @ v.co))
                weights.append(row)
            thing.data.calc_loop_triangles()
            for tri in thing.data.loop_triangles:
                if all(i in took for i in tri.vertices):
                    faces.append([took[i] for i in tri.vertices])
        self.points = np.hstack([np.array(points), np.ones((len(points), 1))])
        self.weights = np.array(weights)
        self.faces = np.array(faces)
        self.most = self.weights.argmax(axis=1)

    @staticmethod
    def godot(v):
        return Vector((v.x, v.z, -v.y))


class Arms:
    """One twin's arms at one moment: every bone's place from the foot of the stone."""

    def __init__(self, body, said, frame, bones):
        self.body, self.bones, self.said = body, bones, said
        rig = mat(frame["rig"])
        self.at = {n: rig @ mat(frame["pose"][n]) for n in bones}
        self.bind = {n: mat(said["bind"][n]) for n in bones}
        self.rest = {n: mat(said["rest"][n]) for n in bones}
        self.parent = said["parent"]
        self.under = {}
        for n in bones:
            p = n
            while True:
                self.under.setdefault(p, []).append(n)
                p = self.parent.get(p)
                if p not in self.at:
                    break

    def skin(self, names):
        """Where the skin mostly moved by these bones is now."""
        keep = np.isin(self.body.most, [self.bones.index(n) for n in names])
        return self.moved(keep)

    def moved(self, keep=slice(None)):
        points, weights = self.body.points[keep], self.body.weights[keep]
        out = np.zeros((len(points), 4))
        for i in np.flatnonzero(weights.any(axis=0)):
            used = weights[:, i] > 0
            deform = np.array(self.at[self.bones[i]] @ self.bind[self.bones[i]])
            out[used] += weights[used, i:i + 1] * (points[used] @ deform.T)
        return out[:, :3]

    def joint(self, name):
        return self.at[name].translation.copy()

    def chain(self, names):
        """Puts each bone of a chain on the one before, keeping its own turn."""
        for n in names:
            local = self.parent_of(n).inverted() @ self.at[n]
            yield n, local

    def parent_of(self, n):
        return self.at[self.parent[n]]

    def turn_under(self, root, turn, about):
        """Turns `root` and everything on it by `turn` (from the stone) about a point."""
        move = Matrix.Translation(about) @ turn.to_matrix().to_4x4() @ Matrix.Translation(-about)
        for n in self.under[root]:
            self.at[n] = move @ self.at[n]

    def set_local(self, name, turn):
        """Gives one finger bone a turn in its parent; its place there stays the rest's."""
        local = self.parent_of(name).inverted() @ self.at[name]
        _, _, scale = local.decompose()
        move = self.parent_of(name) @ Matrix.LocRotScale(local.translation, turn, scale) \
            @ self.at[name].inverted()
        for n in self.under[name]:
            self.at[n] = move @ self.at[n]

    def locals(self, names):
        return {n: (self.parent_of(n).inverted() @ self.at[n]).to_quaternion() for n in names}


class Held:
    """What a hand closes on: skin with its outward faces, to ask how far in a point is."""

    def __init__(self, parts):
        points, faces = [], []
        for arms, sides in parts:
            names = [n for n in arms.bones if n.startswith(sides) and not n.endswith(("Shoulder", "UpperArm"))]
            keep = np.isin(arms.body.most, [arms.bones.index(n) for n in names])
            number = -np.ones(len(keep), dtype=int)
            number[keep] = np.arange(keep.sum()) + len(points)
            points += [Vector(p) for p in arms.moved(keep)]
            faces += [list(f) for f in number[arms.body.faces] if (f >= 0).all()]
        self.tree = BVHTree.FromPolygons(points, faces)

    def into(self, point):
        where, normal, _, far = self.tree.find_nearest(point, 0.05)
        if where is None:
            return -0.05
        return far if (point - where).dot(normal) < 0 else -far

    def deepest(self, points):
        return max((self.into(Vector(p)) for p in points), default=-0.05)


class Hand:
    """One hand closing on what another is holding out."""

    def __init__(self, arms, side):
        self.arms, self.side = arms, side
        self.name = lambda finger, joint: side + finger + joint

    def frame(self):
        """Wrist, the way the fingers point, across the knuckles, out of the palm."""
        a = self.arms
        wrist = a.joint(self.side + "Hand")
        middle = a.joint(self.name("Middle", "Proximal"))
        along = (middle - wrist).normalized()
        across = a.joint(self.name("Index", "Proximal")) - a.joint(self.name("Little", "Proximal"))
        across = (across - along * across.dot(along)).normalized()
        out = across.cross(along) if self.side == "Right" else along.cross(across)
        return wrist, along, across, out

    def centre(self):
        wrist = self.arms.joint(self.side + "Hand")
        return wrist.lerp(self.arms.joint(self.name("Middle", "Proximal")), 0.72)

    def flat(self):
        """Every finger straight, as the rest has it."""
        for finger in FINGERS:
            for joint in JOINTS:
                n = self.name(finger, joint)
                self.arms.set_local(n, self.arms.rest[n].to_quaternion())
        for joint in THUMB:
            n = self.name("Thumb", joint)
            self.arms.set_local(n, self.arms.rest[n].to_quaternion())

    def shape(self, angles):
        self.flat()
        for finger in FINGERS:
            self.bend(finger, angles)

    def reach(self, wrist, turn):
        """The wrist to `wrist` and the hand turned by `turn`, the elbow swung to suit."""
        a, side = self.arms, self.side
        upper, lower, hand = side + "UpperArm", side + "LowerArm", side + "Hand"
        shoulder, elbow, tip = a.joint(upper), a.joint(lower), a.joint(hand)
        long, short = (elbow - shoulder).length, (tip - elbow).length
        to = wrist - shoulder
        far = max(abs(long - short) + 0.001, min(to.length, long + short - 0.001))
        way = to.normalized()
        wrist = shoulder + way * far
        _, along, _, _ = self.frame()
        along = turn @ along
        want = turn @ a.at[hand].to_quaternion()
        bend = math.acos(max(-1, min(1, (long * long + far * far - short * short) / (2 * long * far))))
        pole = elbow - shoulder
        pole = pole - way * pole.dot(way)
        if pole.length < 0.02:
            # A straight arm: the elbow gives way down and out towards the camera.
            pole = Vector((0, -1, 0.4))
            pole -= way * pole.dot(way)
        pole.normalize()
        best = None
        for step in range(-14, 15):
            swung = Quaternion(way, math.radians(SWIVEL * step / 14)) @ pole
            there = shoulder + (way * math.cos(bend) + swung * math.sin(bend)) * long
            worth = (wrist - there).normalized().dot(along) - 0.2 * (step / 14) ** 2
            if best is None or worth > best[0]:
                best = (worth, there)
        there = best[1]
        a.turn_under(upper, (elbow - shoulder).rotation_difference(there - shoulder), shoulder)
        elbow = a.joint(lower)
        tip = a.joint(hand)
        a.turn_under(lower, (tip - elbow).rotation_difference(wrist - elbow), elbow)
        held = a.at[hand].to_quaternion()
        # Half of the wrist's twist belongs to the forearm, as with its two bones.
        axis = (a.joint(hand) - elbow).normalized()
        off = want @ held.inverted()
        twist = 2 * math.atan2(Vector((off.x, off.y, off.z)).dot(axis), off.w)
        twist = (twist + math.pi) % (2 * math.pi) - math.pi
        a.turn_under(lower, Quaternion(axis, twist * 0.5), elbow)
        now = a.at[hand].to_quaternion()
        a.turn_under(hand, want @ now.inverted(), a.joint(hand))

    def bend(self, finger, angles):
        """Curls a finger's joints by `angles`, towards the palm."""
        a = self.arms
        for joint, angle in zip(JOINTS, angles):
            n = self.name(finger, joint)
            a.set_local(n, a.rest[n].to_quaternion())
        _, _, _, out = self.frame()
        first = a.joint(self.name(finger, "Proximal"))
        axis = (a.joint(self.name(finger, "Intermediate")) - first).normalized().cross(out).normalized()
        for joint, angle in zip(JOINTS, angles):
            n = self.name(finger, joint)
            a.turn_under(n, Quaternion(axis, math.radians(angle)), a.joint(n))

    def curl(self, finger, held, start=(0.0, 0.0, 0.0)):
        angles, stopped = list(start), [False] * 3
        while not all(stopped):
            for i in range(3):
                if stopped[i]:
                    continue
                angles[i] += STEP[i]
                self.bend(finger, angles)
                touching = [held.deepest(self.arms.skin([self.name(finger, j)])) > SKIN for j in JOINTS]
                if angles[i] >= MOST[i] or any(touching[i:]):
                    last = max([j for j in range(i, 3) if touching[j]], default=i)
                    if any(touching[i:]):
                        angles[i] -= STEP[i]
                    for j in range(last + 1):
                        stopped[j] = True
        if not any(held.deepest(self.arms.skin([self.name(finger, j)])) > -0.004 for j in JOINTS):
            angles = [45.0, 55.0, 40.0]  # nothing there to meet: closed, not clawed
        self.bend(finger, angles)
        return angles

    def thumb(self, held, start):
        """Leads the thumb round the other side: touching, and into nothing."""
        a = self.arms
        random.seed(977)
        _, along, across, out = self.frame()

        def pose(values):
            for joint in THUMB:
                n = self.name("Thumb", joint)
                a.set_local(n, a.rest[n].to_quaternion())
            first = self.name("Thumb", "Metacarpal")
            sign = 1 if self.side == "Right" else -1
            a.turn_under(first, Quaternion(along, math.radians(values[0] * sign)), a.joint(first))
            a.turn_under(first, Quaternion(out, math.radians(values[1] * sign)), a.joint(first))
            for joint, value in zip(THUMB, values[2:]):
                n = self.name("Thumb", joint)
                way = a.joint(self.name("Thumb", "Distal")) - a.joint(n)
                if way.length < 0.001:
                    way = a.joint(n) - a.joint(self.name("Thumb", "Proximal"))
                axis = way.normalized().cross(out).normalized()
                a.turn_under(n, Quaternion(axis, math.radians(value)), a.joint(n))

        low, high = [-50, -45, -10, 0, 0], [70, 45, 55, 60, 75]

        def cost(values):
            pose(values)
            skins = [a.skin([self.name("Thumb", j)]) for j in THUMB]
            worst = [held.deepest(s) for s in skins[1:]]
            into = sum(max(0.0, w - SKIN) for w in worst)
            gap = abs(worst[-1] - SKIN) + 0.5 * abs(worst[0] - SKIN)
            # Held near the last frame's, or it leaps between two ways that are as good.
            strain = sum((v - s) ** 2 for v, s in zip(values, start)) * 8e-6
            return gap + into * 6 + strain

        best, least, wide = list(start), cost(start), 18.0
        for _ in range(130):
            tried = [min(h, max(l, v + random.gauss(0, wide))) for v, l, h in zip(best, low, high)]
            worth = cost(tried)
            if worth < least:
                best, least = tried, worth
            wide = max(2.0, wide * 0.97)
        pose(best)
        return best


def arm_bones(side):
    return [side + "UpperArm", side + "LowerArm", side + "Hand"] \
        + [side + f + j for f in FINGERS for j in JOINTS] + [side + "Thumb" + j for j in THUMB]


def held_line(arms, side, point):
    """The nearest point of the held arm's middle line to `point`, and which way it runs there."""
    names = [side + "LowerArm", side + "Hand", side + "MiddleProximal", side + "MiddleDistal"]
    best = None
    for a, b in zip(names, names[1:]):
        start, end = arms.joint(a), arms.joint(b)
        along = end - start
        share = max(0, min(1, (point - start).dot(along) / along.length_squared))
        near = start + along * share
        if best is None or (point - near).length < best[0]:
            best = ((point - near).length, near, along.normalized())
    return best[1], best[2]


def clasp(pair, gone):
    """Where each wrist goes and how each hand lies. Whole, each one's knuckles ride over the
    other's wrist, their fingers crossing opposite ways. `gone` is how far the recording has
    dragged them apart: the arms are out straight by then, so the wrists stay as recorded and
    the hands turn along the arms, palm to palm, with only the fingers hooked."""
    mine, theirs = pair["Hero"].joint("LeftHand"), pair["Clem"].joint("RightHand")
    middle = mine.lerp(theirs, 0.5)
    long = (pair["Hero"].joint("LeftMiddleProximal") - mine).length
    turn = math.radians(ACROSS)
    # +X is towards Clem, +Z towards the camera.
    fingers = Vector((math.cos(turn), 0, -math.sin(turn)))
    apart = fingers * long - Vector((0, UNDER, 0))
    slid = smooth((gone - 0.012) / 0.045)
    out = {}
    for key, at, sign in ((("Hero", "Left"), mine, -1), (("Clem", "Right"), theirs, 1)):
        # A little to one side, so the fingers go between each other's.
        hooked = Vector((at.x, middle.y - sign * HOOKED, middle.z - sign * 0.006))
        way = (fingers * -sign).lerp(Vector((-sign, 0, 0)), slid).normalized()
        out[key] = ((middle + apart * 0.5 * sign).lerp(hooked, slid), way, Vector((0, sign, 0)))
    return out, slid


def second(pair):
    """The player's other hand, clamped over the first from the camera's side, where the
    recording has it: it can't reach further up Clem's arm than that."""
    hand = Hand(pair["Hero"], "Right")
    _, fingers, _, palm = hand.frame()
    return hand.arms.joint("RightHand"), fingers, palm


def lay(hand, held, wrist, fingers, palm, weight, room=0.012, whole=False):
    """Puts a hand there, `weight` of the way from where it was, then in or out until the roots
    of its fingers (or with `whole`, all of them) only just press what it holds."""
    _, along, _, out = hand.frame()
    now = Matrix((along, out, along.cross(out))).transposed()
    want = Matrix((fingers, palm, fingers.cross(palm))).transposed()
    turn = Quaternion().slerp((want @ now.inverted()).to_quaternion(), weight)
    at = hand.arms.joint(hand.side + "Hand").lerp(wrist, weight)
    hand.reach(at, turn)
    hand.shape(SECOND if whole else (0.0, 0.0, 0.0))
    roots = [hand.name(f, j) for f in FINGERS for j in (JOINTS if whole else JOINTS[:1])]
    push = 0.0
    for _ in range(round(room / 0.003) * 2):
        deep = held.deepest(hand.arms.skin(roots))
        if deep > SKIN * 2 and push > -room:
            step = -0.003
        elif deep < -0.003 and push < room:
            step = 0.003
        else:
            break
        push += step
        hand.reach(hand.arms.joint(hand.side + "Hand") + palm * step * weight, Quaternion())
    if whole:
        # Off a little, so the fingers have somewhere to bend before they meet it.
        hand.reach(hand.arms.joint(hand.side + "Hand") - palm * 0.006 * weight, Quaternion())


def weight_of(shot, t):
    if shot.startswith("catch"):
        return smooth((t - 0.22) / 0.18)
    if shot == "free":
        return 1 - smooth((t - 0.40) / 0.12)
    return 1.0


def slack(shot, t):
    """How much the fingers give at each jerk."""
    if not shot.startswith("hold"):
        return 1.0
    return 1 - 0.18 * sum(math.exp(-((t - w) / 0.05) ** 2) for w in (1.45, 2.09))


def solve(shot, t, pair, last, apart):
    """One moment: every hand placed, then closed. `pair` is who's who, `apart` how far the
    wrists are along the stone when the grip is whole."""
    weight = weight_of(shot, t)
    gone = max(-0.01, pair["Clem"].joint("RightHand").x - pair["Hero"].joint("LeftHand").x - apart)
    goals, slid = clasp(pair, gone)
    weights = {("Hero", "Left"): weight, ("Clem", "Right"): weight}
    near, _ = held_line(pair["Clem"], "Right", Hand(pair["Hero"], "Right").centre())
    # The second hand, clamped under the first until the first slip tears it off.
    again = weight * smooth((0.11 - (Hand(pair["Hero"], "Right").centre() - near).length) / 0.04)
    if shot.startswith("hold"):
        again *= 1 - smooth((t - 1.40) / 0.14)
    if again > 0.001:
        goals[("Hero", "Right")] = second(pair)
        weights[("Hero", "Right")] = again
    hands = [(who, side, Hand(pair[who], side)) for who, side in GRIPS if (who, side) in goals]

    def holds(who, side):
        parts = [(pair["Clem"], "Right")] if who == "Hero" else [(pair["Hero"], "Left")]
        if (who, side) == ("Hero", "Right"):
            parts = [(pair["Clem"], "Right"), (pair["Hero"], "Left")]
        return Held(parts)

    for who, side, hand in hands:
        lay(hand, holds(who, side), *goals[(who, side)], weights[(who, side)],
            *((0.045, True) if (who, side) == ("Hero", "Right") else (0.012, False)))
    give = slack(shot, t)
    for who, side, hand in hands:
        held = holds(who, side)
        hand.flat()
        for finger in FINGERS:
            if (who, side) == ("Hero", "Right"):
                angles = hand.curl(finger, held, SECOND)
            else:
                angles = [a + (b - a) * slid for a, b in zip(hand.curl(finger, held), HOOK)]
            hand.bend(finger, [a * weights[(who, side)] * give for a in angles])
        start = last.get((who, side), [10, 0, 20, 25, 25])
        last[(who, side)] = hand.thumb(held, start)


def smoothed(track, wide=1.1):
    reach = math.ceil(wide * 2)
    out = []
    for i in range(len(track)):
        total = np.zeros(4)
        mine = np.array(track[i])
        for d in range(-reach, reach + 1):
            q = np.array(track[min(max(i + d, 0), len(track) - 1)])
            total += q * math.exp(-0.5 * (d / wide) ** 2) * (1 if q.dot(mine) >= 0 else -1)
        out.append([round(float(v), 5) for v in total / np.linalg.norm(total)])
    return out


def main():
    words = sys.argv[sys.argv.index("--") + 1:]
    folder, paths = words[0], {"boy": words[1], "girl": words[2]}
    only = words[3:]  # for trying: a twin, then any shots
    for name in ("boy", "girl"):
        if only and name != only[0]:
            continue
        with open(os.path.join(folder, "dump_%s.json" % name)) as file:
            dump = json.load(file)
        bones = dump["bones"]
        other = "girl" if name == "boy" else "boy"
        bodies = {"Hero": Body(paths[name], bones), "Clem": Body(paths[other], bones)}
        for who, body in bodies.items():
            bind = dump["who"][who]["bind"]
            off = max((mat(bind[n]).inverted().translation - body.heads[n]).length for n in bones)
            print(name, who, "rest joints differ by at most", round(off, 4), flush=True)
            assert off < 0.01, "the mesh is not in the space Godot skins it in"
        made = {}
        whole = dump["shots"]["brace"][18]
        arms = {who: Arms(bodies[who], dump["who"][who], whole[who], bones) for who in bodies}
        apart = arms["Clem"].joint("RightHand").x - arms["Hero"].joint("LeftHand").x
        for shot, frames in dump["shots"].items():
            if len(only) > 1 and shot not in only[1:]:
                continue
            tracks, last = {}, {}
            for i, frame in enumerate(frames):
                t = i / FPS
                pair = {who: Arms(bodies[who], dump["who"][who], frame[who], bones) for who in bodies}
                if weight_of(shot, t) > 0.001:
                    solve(shot, t, pair, last, apart)
                for who, side in GRIPS:
                    for bone, turn in pair[who].locals(arm_bones(side)).items():
                        tracks.setdefault("%s:%s" % (who, bone), []).append(
                            [turn.w, turn.x, turn.y, turn.z])
                if i % 10 == 0:
                    print(name, shot, i, "of", len(frames), flush=True)
            made[shot] = {"length": (len(frames) - 1) / FPS,
                          # A thumb has no one place to be, so it's steadied more than the fingers.
                          "tracks": {k: smoothed(v, 3.0 if "Thumb" in k else 1.1) for k, v in tracks.items()}}
        with open(os.path.join(folder, "made_%s.json" % name), "w") as file:
            json.dump(made, file)
        print("MADE", name, ", ".join(made), flush=True)


if __name__ == "__main__":
    main()
