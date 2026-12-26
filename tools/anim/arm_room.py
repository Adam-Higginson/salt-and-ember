"""Do a person's arms go through their own body? And how far must they open to miss it? (#1006)

    py tools/anim/arm_room.py look NAME [CLIP ...]              # how deep, clip by clip
    py tools/anim/arm_room.py fit NAME [CLIP ...] --out=X.tres  # a trial copy of the cast file
    py tools/anim/arm_room.py fit NAME [CLIP ...] --write       # into data/characters/cast/NAME.tres

The islanders share one walk and one set of gestures, and they aren't all the same width. `fit`
finds the least each arm must open to clear this person's own clothes, for each clip, and writes it
down as `left_arm_room` and `right_arm_room` (scripts/data/character_parts.gd). The game opens the
arm as the clip is brought in (CharacterModel.open_arm), so the shared clip stays as it is.

Only clips with free hands are fitted unless you name others: opening an arm that holds a broom
takes its hand off the broom. The part of the forearm a sleeve covers isn't looked at.

The numbers propose and your eye decides. A touch of 2 to 4 cm is cloth on cloth. Film before and
after (motion.py video NAME CLIP --was=...): an arm opened too far walks like a penguin.
Give NAME the path of a trial .tres to `look` at it. `look --sleeves` counts the part of the forearm
the sleeve covers too: Kit mended her net with an elbow 11 cm inside her shirt, and nothing said so.
"""

import json
import os
import re
import subprocess
import sys
import tempfile

import numpy as np

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
GODOT = os.environ.get("GODOT", "C:/Godot/godot_console.exe")
# Clips whose hands hold and touch nothing.
FREE = re.compile(r"Idle$|Idle_\d|Walk|Jog|Take_Up|Wave|Hello|Talk|React|Male_Bend")
SIDES = {"L": "Left", "R": "Right"}
ROOM = re.compile(r"(left|right)_arm_room = Dictionary\[StringName, Vector3\]\(\{(.*?)\}\)\r?\n", re.S)
# Metres of overlap that are only cloth on cloth, and how deep it must be to be worth moving an arm.
TOUCH, DEEP = 0.012, 0.025
# The share of the forearm, from the elbow, that a sleeve hides.
SLEEVE = 0.4
# How much shallower (metres) an arm must go for each degree it is turned, or it isn't turned.
EARNS = 0.0005


def parts_of(name):
    path = name if name.endswith(".tres") else "data/characters/cast/%s.tres" % name
    return path if os.path.isabs(path) else os.path.join(ROOT, path)


def free_clips(text):
    clips = re.search(r"whole_clips = .*?\{(.*?)\}\)", text, re.S)
    pairs = re.findall(r'&"([^"]+)": "([^"]+)"', clips.group(1)) if clips else []
    # A clip made for this person was made round their own body.
    return [name for name, path in pairs if "/clips/approved/" not in path and FREE.match(name)]


def turn(axis, degrees):
    angle = np.radians(degrees)
    x, y, z = axis / np.linalg.norm(axis)
    cross = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]])
    return np.eye(3) + np.sin(angle) * cross + (1 - np.cos(angle)) * cross @ cross


def smoothstep(low, high, value):
    share = np.clip((value - low) / (high - low), 0, 1)
    return share * share * (3 - 2 * share)


def winding(points, faces):
    """How many times the skin goes round each point: about 1 inside, 0 outside, holes and all."""
    out = np.zeros(len(points))
    for i, point in enumerate(points):
        a, b, c = (faces[:, k] - point for k in range(3))
        la, lb, lc = (np.sqrt((side * side).sum(1)) for side in (a, b, c))
        out[i] = np.arctan2((a * np.cross(b, c)).sum(1), la * lb * lc + (a * b).sum(1) * lc
                            + (b * c).sum(1) * la + (c * a).sum(1) * lb).sum() / (2 * np.pi)
    return out


class Body:
    """A person's skin, and where their bones are on every frame of some clips."""

    def __init__(self, folder):
        with open(os.path.join(folder, "said.json"), encoding="utf-8") as said:
            self.said = json.load(said)
        self.names = self.said["names"]
        bones = len(self.names)
        self.pose = np.fromfile(os.path.join(folder, "pose.bin"), "<f4").reshape(-1, bones, 3, 4).astype(float)
        self.up, self.ahead = np.array(self.said["up"]), np.array(self.said["ahead"])
        points, bone_of, weights, faces, count = [], [], [], [], 0
        for i, mesh in enumerate(self.said["meshes"]):
            n, each = mesh["points"], mesh["each"]
            if n < 500:  # The eyes.
                continue
            with open(os.path.join(folder, "skin_%d.bin" % i), "rb") as file:
                raw = file.read()
            at = np.frombuffer(raw, "<f4", n * 3).reshape(n, 3)
            bind = np.frombuffer(raw, "<i4", n * each, n * 12).reshape(n, each)
            weight = np.frombuffer(raw, "<f4", n * each, n * 12 + n * each * 4).reshape(n, each)
            index = np.frombuffer(raw, "<i4", mesh["index"], n * 12 + n * each * 8).reshape(-1, 3)
            order = np.argsort(-weight, 1)[:, :4]
            weight, bind = np.take_along_axis(weight, order, 1), np.take_along_axis(bind, order, 1)
            holds = np.array(mesh["holds"]).reshape(-1, 3, 4)
            points.append(np.einsum("nkij,nj->nki", holds[bind], np.c_[at, np.ones(n)]))
            bone_of.append(np.array(mesh["binds"])[bind])
            weights.append(weight / weight.sum(1, keepdims=True))
            faces.append(index + count)
            count += n
        self.points = np.concatenate(points)
        self.points = np.concatenate([self.points, np.ones(self.points.shape[:2] + (1,))], 2)
        self.bone_of, self.weights = np.concatenate(bone_of), np.concatenate(weights)
        faces = np.concatenate(faces)
        lead = self.bone_of[np.arange(count), self.weights.argmax(1)]
        part = np.full(count, "body", dtype="<U8")
        for s, side in SIDES.items():
            for label, bones in (("arm", {self.bone(side + "UpperArm")}), ("fore", {self.bone(side + "LowerArm")}),
                                 ("hand", self.under(side + "Hand")), ("leg", self.under(side + "UpperLeg"))):
                part[np.isin(lead, list(bones))] = s + label
        self.arm = {s: sorted(self.under(side + "UpperArm")) for s, side in SIDES.items()}
        # The trunk and the legs: what an arm mustn't be inside.
        solid = np.isin(part, ["body", "Lleg", "Rleg"])
        faces = faces[solid[faces].all(1)]
        self.solid, self.faces = np.unique(faces, return_inverse=True)
        self.faces = self.faces.reshape(-1, 3)
        rng = np.random.default_rng(1)
        self.looked = {}
        for s in SIDES:
            fore, hand = np.where(part == s + "fore")[0], np.where(part == s + "hand")[0]
            fore = fore[self.along(s, fore) > SLEEVE]
            self.looked[s] = np.concatenate([rng.choice(fore, min(40, len(fore)), False),
                                             rng.choice(hand, min(50, len(hand)), False)])
        around = self.skin(self.pose[0], self.solid)
        inside = self.pose[0][self.bone("Spine"), :, 3][None]
        self.sign = np.sign(winding(inside, around[self.faces])[0]) or 1

    def bone(self, name):
        return self.names.index(name)

    def under(self, name):
        found = {self.bone(name)}
        for i, parent in enumerate(self.said["parents"]):
            if parent in found:
                found.add(i)
        return found

    def skin(self, pose, which):
        return np.einsum("nk,nkij,nkj->ni", self.weights[which], pose[self.bone_of[which]], self.points[which])

    def along(self, s, which):
        """How far down the forearm each point is, in shares of its length."""
        elbow, wrist = (self.pose[0][self.bone(SIDES[s] + part), :, 3] for part in ("LowerArm", "Hand"))
        return (self.skin(self.pose[0], which) - elbow) @ (wrist - elbow) / ((wrist - elbow) @ (wrist - elbow))

    def opened(self, pose, s, room):
        """The pose with one arm opened, just as CharacterModel.open_arm does it."""
        upper, lower = self.bone(SIDES[s] + "UpperArm"), self.bone(SIDES[s] + "LowerArm")
        chest = pose[self.bone("Chest"), :, :3]
        chest = chest / np.linalg.norm(chest, axis=0)
        up, ahead, out = chest @ self.up, chest @ self.ahead, 1 if s == "L" else -1
        arm = pose[lower, :, 3] - pose[upper, :, 3]
        share = smoothstep(0.25, 0.75, -(arm @ up) / np.linalg.norm(arm)) * out
        done = pose.copy()
        whole = turn(ahead, room[0] * share) @ turn(up, room[1] * share)
        elbow = turn(ahead, room[2] * share)
        for bone in self.arm[s]:
            done[bone, :, :3] = whole @ pose[bone, :, :3]
            done[bone, :, 3] = whole @ (pose[bone, :, 3] - pose[upper, :, 3]) + pose[upper, :, 3]
        hinge = done[lower, :, 3].copy()
        for bone in self.arm[s]:
            if bone != upper:
                done[bone, :, :3] = elbow @ done[bone, :, :3]
                done[bone, :, 3] = elbow @ (done[bone, :, 3] - hinge) + hinge
        return done

    def frames(self, clip):
        """Up to nine moments of a clip, each with the body's skin ready to be measured against."""
        from scipy.spatial import cKDTree
        start = clip["start"] // (len(self.names) * 12)
        ready = []
        for frame in np.unique(np.linspace(0, clip["frames"] - 1, min(9, clip["frames"])).astype(int)):
            pose = self.pose[start + frame]
            solid = self.skin(pose, self.solid)
            ready.append((frame, pose, solid, cKDTree(solid)))
        return ready

    def depth(self, ready, s, room=(0, 0, 0)):
        """How far in the arm is: on average past a touch, at worst, and on which frame."""
        total, worst, when = 0.0, 0.0, 0
        for frame, pose, solid, tree in ready:
            points = self.skin(self.opened(pose, s, room), self.looked[s])
            deep, _ = tree.query(points)
            near = np.where((deep > TOUCH) & ((points > solid.min(0)) & (points < solid.max(0))).all(1))[0]
            if len(near):
                near = near[winding(points[near], solid[self.faces]) * self.sign > 0.6]
            if len(near):
                total += (deep[near] - TOUCH).sum() / len(points)
                if deep[near].max() > worst:
                    worst, when = deep[near].max(), frame
        return total / len(ready), worst, when


def cost(room):
    """A small opening costs next to nothing. Past 14 degrees a person starts to look like a
    penguin, and a forearm that hangs back in is how a broad person really carries it."""
    out, roll, elbow = room
    hang = elbow * 3e-5 if elbow > 0 else max(-elbow - out * 0.6, 0) * 1e-3 + elbow * 2e-5
    return out * 4e-5 + max(out - 14, 0) ** 2 * 1.2e-5 + abs(roll) * 2e-5 + hang


def fit_arm(body, ready, s):
    """The least room that clears this arm: (room, how deep it was, how deep it is)."""
    average, was, _ = body.depth(ready, s)
    best = [average, (0, 0, 0), was]
    if was <= DEEP:
        return best[1], was, was

    def attempt(out, roll, elbow):
        room = (min(max(out, 0), 30), roll, round(elbow))
        average, worst, _ = body.depth(ready, s, room)
        if average + cost(room) < best[0] - 1e-6:
            best[:] = [average + cost(room), room, worst]

    for out in (5, 10, 15, 20, 25, 30):
        attempt(out, 0, 0)
    for roll in (-24, -12, 12, 24):
        attempt(best[1][0], roll, 0)
    out = best[1][0]
    for near in (out - 3, out + 3):
        attempt(near, best[1][1], 0)
    out = best[1][0]
    for elbow in (-0.6 * out, -0.3 * out, 10, 20, 30):
        attempt(out, best[1][1], elbow)
    for near in (out - 10, out - 5, out + 4):
        attempt(near, *best[1][1:])
    room, now = earned(body, ready, s, best[1], best[2])
    return room, was, now


def earned(body, ready, s, room, now):
    """The room without any turn that hardly clears anything: an arm swung wide for a few millimetres
    spoils the gesture and still goes in. Each moment is held against itself: the worst one is often a
    raised arm, which no turn moves, and says nothing about the others."""
    def deep(turned):
        return [body.depth([moment], s, turned)[1] for moment in ready]

    here = deep(room)
    for part in (2, 1, 0):
        if not room[part]:
            continue
        without = tuple(0 if i == part else turned for i, turned in enumerate(room))
        there = deep(without)
        if max(b - a for a, b in zip(here, there)) < EARNS * abs(room[part]):
            room, here, now = without, there, max(there)
    return room, now


def without_uid(text):
    """For a copy: two files can't have one uid."""
    return re.sub(r' uid="uid://[^"]*"', "", text, count=1)


def write_room(text, rooms):
    """The cast file's text with these clips' room in it. Clips that weren't fitted keep theirs."""
    end = "\r\n" if "\r\n" in text else "\n"
    rows = ""
    had = {side: dict(re.findall(r'&"([^"]+)": (Vector3\([^)]*\))', block)) for side, block in ROOM.findall(text)}
    text = ROOM.sub("", text)
    for s, side in (("L", "left"), ("R", "right")):
        kept = had.get(side, {})
        for clip, arms in rooms.items():
            kept.pop(clip, None)
            if any(arms[s]):
                kept[clip] = "Vector3(%g, %g, %g)" % tuple(arms[s])
        if kept:
            rows += "%s_arm_room = Dictionary[StringName, Vector3]({%s%s%s})%s" % (
                side, end, ("," + end).join('&"%s": %s' % pair for pair in kept.items()), end, end)
    at = re.search(r"^whole = ", text, re.M).start()
    return text[:at] + rows + text[at:]


def main(words):
    global SLEEVE
    flags = [word for word in words if word.startswith("--")]
    words = [word for word in words if not word.startswith("--")]
    if len(words) < 2 or words[0] not in ("look", "fit"):
        print(__doc__)
        return 2
    if "--sleeves" in flags:
        SLEEVE = 0.0
    path = parts_of(words[1])
    with open(path, encoding="utf-8", newline="") as file:
        text = file.read()
    clips = words[2:] or free_clips(text)
    with tempfile.TemporaryDirectory() as folder:
        if words[0] == "fit":
            # From the clips as they were made, or a second fit would undo the first.
            path_read = os.path.join(folder, "unopened.tres")
            with open(path_read, "w", encoding="utf-8", newline="") as file:
                file.write(without_uid(ROOM.sub("", text)))
        else:
            path_read = path
        said = subprocess.run([GODOT, "--headless", "--path", ROOT, "-s", "res://tools/anim/arm_room.gd", "--",
                               path_read.replace("\\", "/"), folder.replace("\\", "/"), ",".join(clips)],
                              capture_output=True, text=True, errors="replace", timeout=600, check=False)
        if not os.path.isfile(os.path.join(folder, "said.json")):
            print("Godot wrote nothing:\n" + (said.stdout + said.stderr)[-1500:])
            return 2
        body = Body(folder)
    rooms = {}
    for clip in body.said["clips"]:
        ready = body.frames(clip)
        for s, side in SIDES.items():
            if words[0] == "look":
                _, worst, when = body.depth(ready, s)
                if worst > DEEP:
                    print("%-28s %-5s %4.1f cm in at frame %d" % (clip["clip"], side, worst * 100, when), flush=True)
                continue
            room, was, now = fit_arm(body, ready, s)
            rooms.setdefault(clip["clip"], {})[s] = room
            if any(room) or was > DEEP:
                print("%-28s %-5s was %4.1f cm in, now %4.1f  (out %d, roll %d, elbow %d)" % (
                    clip["clip"], side, was * 100, now * 100, *room), flush=True)
    out = path if "--write" in flags else next((flag[6:] for flag in flags if flag.startswith("--out=")), "")
    if words[0] == "fit" and out:
        done = write_room(text, rooms)
        if out != path:
            done = without_uid(done)
        with open(out, "w", encoding="utf-8", newline="") as file:
            file.write(done)
        print("wrote " + out)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
