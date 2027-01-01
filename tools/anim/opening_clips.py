"""The opening film's own acting, made here in Blender: no bought clips, no generated ones.

    blender -b --factory-startup --python tools/anim/opening_clips.py -- MODEL_GLB POSES_JSON OUT_FOLDER [--film] [CLIP ...]

MODEL_GLB is the approved character, so a foot, a hand and a bench are where they are in the game.
POSES_JSON is that character's real poses, written by tools/anim/sample_poses.tscn, for the clips
to start and end on: Walk, Idle, Sitting_Idle, Bench_Nudge:3 (the twins) or Idle (the ringer), and
always Cal:0. `Cal` is the rig standing as its file has it (run with the clip name Cal to make one):
it says how Godot's retargeting turned each bone. One GLB comes out per clip, for clip.py:

    py tools/character/clip.py add twin_boy Arrive_Sit OUT_FOLDER/Arrive_Sit.glb --kind=meshy_fingers

--film also draws each clip as pictures, from two sides, in OUT_FOLDER/CLIP/.

    Arrive_Sit     the twin's last step to the bench, round past you, a look for the seat, down
    Follow_Me      off the last step of @walk cine_step_out: round to you, a big sweep of the arm
    Follow_Go      from there: down onto the back foot and away into the run
    Bench_Breath   you, alone: a long breath in, held, let go, then quiet
    Haul_Rope      the bell-ringer: both hands on the rope, knees and back in it (loops, 1.9 s:
                   one swing of BellTower, lowest 0.27 s after the shot begins)

Everything is said in the character's own space, in metres: +X their left, +Y up, +Z ahead. Each
channel has its own keys (seconds, value), so the parts of a move overlap. Angles are in degrees:
`face` turns the hips to their left, `bend` curls the back forward, `lean` tips it to their left,
`twist` turns the chest to their left, `nod` is down, `look` turns the head to their left of the
chest. A foot is where its ankle is and the way its toes point; between two footings it swings.
"""

import json
import math
import os
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "meshy"))
from retarget_import import MAPS  # noqa: E402

FPS = 30
UP, AHEAD, LEFT = Vector((0, 1, 0)), Vector((0, 0, 1)), Vector((1, 0, 0))
BACK = ("Spine", "Chest", "UpperChest")
FINGERS = ("Index", "Middle", "Ring", "Little")
# Godot's axes to Blender's.
STAND = Quaternion((1, 0, 0), math.radians(90))


def turned(axis, degrees):
    return Quaternion(axis, math.radians(degrees))


def ease(u):
    u = max(0.0, min(1.0, u))
    return u * u * (3 - 2 * u)


def curve(keys, t):
    """Through every key, never past one that is a turning point."""
    if not isinstance(keys, (list, tuple)):
        return keys
    if t <= keys[0][0]:
        return keys[0][1]
    if t >= keys[-1][0]:
        return keys[-1][1]
    i = max(k for k, key in enumerate(keys) if key[0] <= t)

    def slope(k):
        if k == 0 or k == len(keys) - 1:
            return 0.0
        (t0, a), (t1, b), (t2, c) = keys[k - 1:k + 2]
        m, n = (b - a) / (t1 - t0), (c - b) / (t2 - t1)
        return 0.0 if m * n <= 0 else 2 * m * n / (m + n)
    (t0, a), (t1, b) = keys[i], keys[i + 1]
    h = t1 - t0
    u = (t - t0) / h
    return ((2 * u ** 3 - 3 * u ** 2 + 1) * a + (u ** 3 - 2 * u ** 2 + u) * h * slope(i)
            + (3 * u ** 2 - 2 * u ** 3) * b + (u ** 3 - u ** 2) * h * slope(i + 1))


class Body:
    """A character's bones and the poses it really plays."""

    def __init__(self, said):
        self.parent = {n: b["parent"] for n, b in said["bones"].items()}
        depth = lambda n: 0 if not self.parent[n] else 1 + depth(self.parent[n])
        self.order = sorted(self.parent, key=depth)
        self.clips = {c: [self.read(f) for f in frames] for c, frames in said["clips"].items()}
        self.cal = self.clips["Cal"][0]
        self.offset = {n: self.local(self.cal, n)[0] for n in self.order}

    @staticmethod
    def read(frame):
        return {n: (Vector(v[:3]), Quaternion(v[3:]).normalized()) for n, v in frame.items()}

    def local(self, pose, n):
        p = self.parent[n]
        if not p:
            return pose[n]
        back = pose[p][1].inverted()
        return back @ (pose[n][0] - pose[p][0]), back @ pose[n][1]

    def locals_of(self, clip, at):
        frames = self.clips[clip]
        at = min(max(at * FPS, 0), len(frames) - 1)
        i = int(at)
        a, b = frames[i], frames[min(i + 1, len(frames) - 1)]
        return {n: self.local(a, n)[1].slerp(self.local(b, n)[1], at - i) for n in self.order}

    def upright(self, clip, at):
        """The clip's hips with their facing taken out."""
        return self.locals_of(clip, at)["Hips"]


class Pose:
    def __init__(self, body, turns, hips, facing):
        self.b, self.at = body, {}
        for n in body.order:
            p = body.parent[n]
            self.at[n] = (hips.copy(), facing.copy()) if not p else \
                (self.at[p][0] + self.at[p][1] @ body.offset[n], self.at[p][1] @ turns[n])

    def below(self, top):
        out = {top}
        for n in self.b.order:
            if self.b.parent[n] in out:
                out.add(n)
        return out

    def turn(self, top, q):
        """Turns a bone, and all it carries, about its own joint."""
        pivot = self.at[top][0].copy()
        for n in self.below(top):
            p, r = self.at[n]
            self.at[n] = (pivot + q @ (p - pivot), (q @ r).normalized())

    def set_turn(self, n, q):
        self.turn(n, q @ self.at[n][1].inverted())

    def limb(self, upper, lower, end, goal, pole, share=1.0):
        """Bends a limb so its end is at `goal`, the joint towards `pole`."""
        s, e, h = (self.at[n][0].copy() for n in (upper, lower, end))
        goal = h.lerp(goal, share)
        a, b = (e - s).length, (h - e).length
        line = goal - s
        far = min(line.length, (a + b) * .998)
        way = line.normalized()
        old = (e - s) - way * (e - s).dot(way)
        new = pole - way * pole.dot(way)
        side = (old.normalized().lerp(new.normalized(), share)).normalized() if old.length > .005 else new.normalized()
        along = (a * a - b * b + far * far) / (2 * far)
        joint = s + way * along + side * math.sqrt(max(a * a - along * along, 0))
        self.turn(upper, (e - s).rotation_difference(joint - s))
        self.turn(lower, (self.at[end][0] - joint).rotation_difference(s + way * far - joint))
        return (goal - self.at[end][0]).length


def footing(keys, t):
    """Where an ankle is, the way the toes point, how far the heel is up. Keys: (land, x, y, z, yaw,
    heel), and before one, the lift-off time and how high it is carried: (leave, height). Or a function
    of the time that says all three."""
    if callable(keys):
        return keys(t)
    now = keys[0]
    for (leave, high), key in zip(keys[1::2], keys[2::2]):
        if t >= key[0]:
            now = key
            continue
        if t <= leave:
            break
        u = (t - leave) / (key[0] - leave)
        v = ease(u)
        x, y, z, yaw, heel = (now[k] + (key[k] - now[k]) * v for k in range(1, 6))
        # Peels off its toes and lands on its heel or flat.
        return Vector((x, y + high * math.sin(math.pi * u ** .85), z)), yaw, heel + 24 * math.sin(math.pi * min(u * 1.5, 1))
    return Vector(now[1:4]), now[4], now[5]


def seat_foot(body, side):
    """A seated foot as (x, y, z, yaw, heel), read off the clip it hands over to."""
    n = side + "Foot"
    p, r = body.clips["Bench_Nudge"][0][n]
    q = r @ body.cal[n][1].inverted()
    way = q @ AHEAD
    return p.x, p.y, p.z, math.degrees(math.atan2(way.x, way.z)), math.degrees(math.asin(max(-1, min(1, -way.y))))


def solve(body, spec, t):
    """The whole body at one moment."""
    say = {k: curve(v, t) for k, v in spec["say"].items()}
    get = lambda k, other=0.0: say.get(k, other)
    # What it is made of: the poses the character really plays, mixed bone by bone.
    mix, turns = 0.0, None
    for clip, when, share in spec["from"]:
        w = curve(share, t)
        if w <= 0:
            continue
        there = body.locals_of(clip, when + t if when is not None else 0.0) if when != "loop" else \
            body.locals_of(clip, t % ((len(body.clips[clip]) - 1) / FPS))
        mix += w
        turns = there if turns is None else {n: turns[n].slerp(there[n], w / mix) for n in turns}
    face = turned(UP, get("face"))
    # A walking or seated pose has some facing of its own: keep only its tilt.
    own = turns["Hips"]
    ahead = own @ AHEAD
    own = turned(UP, -math.degrees(math.atan2(ahead.x, ahead.z))) @ own
    sway = turned(face @ LEFT, get("tip")) @ turned(face @ AHEAD, -get("roll"))
    rest = body.cal["Hips"][0]
    hips = Vector((rest.x + get("x"), get("y", rest.y), rest.z + get("z")))
    pose = Pose(body, turns, hips, sway @ face @ own)
    for n in BACK:
        pose.turn(n, turned(UP, get("twist") / 3) @ turned(face @ LEFT, get("bend") / 3)
                  @ turned(face @ AHEAD, -get("lean") / 3))
    chest = turned(UP, get("face") + get("twist"))
    if get("swell"):
        pose.turn("UpperChest", turned(chest @ LEFT, -get("swell")))
    for side, way in (("Left", 1), ("Right", -1)):
        up = get("shrug") + get("shrug_" + side[0])
        if up:
            pose.turn(side + "Shoulder", turned(chest @ AHEAD, way * up))
        out = get("out_" + side[0])
        swing = get("swing_" + side[0])
        if out or swing:
            pose.turn(side + "UpperArm", turned(chest @ LEFT, -swing) @ turned(chest @ AHEAD, way * out))
        if get("elbow_" + side[0]):
            fore = side + "LowerArm"
            along = pose.at[side + "Hand"][0] - pose.at[fore][0]
            pose.turn(fore, turned(along.cross(chest @ AHEAD).normalized(), get("elbow_" + side[0])))
    # The head is said outright, so it stays level however the back goes.
    held = get("held", 1.0)
    if held > 0:
        goal = turned(UP, get("face") + get("twist") + get("look")) @ turned(LEFT, get("nod")) \
            @ turned(AHEAD, -get("tilt"))
        for n, share in (("Neck", .5), ("Head", 1.0)):
            pose.set_turn(n, pose.at[n][1].slerp(goal @ body.cal[n][1], held * share))
    missed = {}
    for side in ("Left", "Right"):
        if side + "Foot" in spec:
            where, yaw, heel = footing(spec[side + "Foot"], t)
            flat = turned(UP, yaw) @ body.cal[side + "Foot"][1]
            knee = turned(UP, yaw * .6 + get("face") * .4 if abs(yaw - get("face")) < 180 else yaw) @ AHEAD
            if side + "Knee" in spec:
                # A high step needs the knee above the ledge before the foot lands.
                knee = Vector([curve(k, t) for k in spec[side + "Knee"]])
            missed[side + "Foot"] = pose.limb(side + "UpperLeg", side + "LowerLeg", side + "Foot", where, knee)
            pose.set_turn(side + "Foot", turned(turned(UP, yaw) @ LEFT, heel) @ flat)
            # The toes stay on the ground as the heel comes up.
            pose.set_turn(side + "Toes", turned(turned(UP, yaw) @ LEFT, min(heel, heel * .25))
                          @ turned(UP, yaw) @ body.cal[side + "Toes"][1])
        hand = spec.get(side + "Hand")
        if hand:
            share = curve(hand["held"], t)
            if share > 0:
                # A hand carried round with the body is said in the chest's own frame.
                wrist = Vector([curve(k, t) for k in hand["wrist"]])
                kept = hand.get("turn")
                fingers = Vector([curve(k, t) for k in hand.get("fingers", (0, 0, 1))])
                palm = Vector([curve(k, t) for k in hand.get("palm", (0, -1, 0))])
                pole = Vector([curve(k, t) for k in hand.get("elbow", (0, -1, 0))])
                if hand.get("elbow_at"):
                    # An elbow that is put down somewhere, however the shoulder moves over it.
                    pole = Vector([curve(k, t) for k in hand["elbow_at"]]) - pose.at[side + "UpperArm"][0]
                if hand.get("carried"):
                    wrist = pose.at["UpperChest"][0] + chest @ wrist
                    fingers, palm, pole = chest @ fingers, chest @ palm, chest @ pole
                missed[side + "Hand"] = pose.limb(side + "UpperArm", side + "LowerArm", side + "Hand", wrist, pole, share)
                pose.set_turn(side + "Hand", pose.at[side + "Hand"][1].slerp(
                    kept or hand_turn(body, side, fingers, palm), share))
            grip = curve(hand.get("grip", 0), t)
            if grip or "grip" in hand:
                close(body, pose, side, grip, share, curve(hand.get("point", 0), t))
    return pose, missed


def hand_turn(body, side, fingers, palm):
    """The hand's turn with its fingers and its palm the ways said."""
    wrist = body.cal[side + "Hand"][0]
    along = (body.cal[side + "MiddleProximal"][0] - wrist).normalized()
    across = body.cal[side + "IndexProximal"][0] - body.cal[side + "LittleProximal"][0]
    out = along.cross(across) * (1 if side == "Left" else -1)
    was = basis(along, out)
    return basis(fingers, palm) @ was.inverted() @ body.cal[side + "Hand"][1]


def basis(y, z):
    y = y.normalized()
    z = (z - y * z.dot(y)).normalized()
    return Matrix((y.cross(z), y, z)).transposed().to_quaternion()


def close(body, pose, side, grip, share, point=0.0):
    """Closes the fingers towards the palm: 0 open, 1 a fist. `point` keeps the first finger out of it."""
    turn = pose.at[side + "Hand"][1] @ body.cal[side + "Hand"][1].inverted()
    along = body.cal[side + "MiddleProximal"][0] - body.cal[side + "Hand"][0]
    across = body.cal[side + "IndexProximal"][0] - body.cal[side + "LittleProximal"][0]
    out = along.cross(across) * (1 if side == "Left" else -1)
    axis = (turn @ along.cross(out)).normalized()
    for finger in FINGERS:
        for part, most in (("Proximal", 62), ("Intermediate", 88), ("Distal", 50)):
            n = side + finger + part
            if n in pose.at:
                total = {"Proximal": 62, "Intermediate": 150, "Distal": 200}[part] * grip * (1 - point if finger == "Index" else 1)
                goal = turned(axis, total) @ turn @ body.cal[n][1]
                pose.set_turn(n, pose.at[n][1].slerp(goal, share))


# ---------------------------------------------------------------------- the clips
def arrive(body):
    """From the walk's last frame, their back to the sea, to Bench_Nudge's first."""
    # They turn on through 360, not back to 0: said as 0, each foot swung round the wrong way and
    # the right knee flipped over at half a second (#1006).
    left, right = (foot[:3] + (foot[3] + 360,) + foot[4:] for foot in (seat_foot(body, "Left"), seat_foot(body, "Right")))
    seat = body.clips["Bench_Nudge"][0]["Hips"][0] - body.cal["Hips"][0]
    down = body.clips["Bench_Nudge"][0]["Hips"][0].y
    flat = .121
    say = dict(
        # Round to their left, past you: the head goes first, the hips chase it.
        face=[(0, 175), (.12, 184), (.30, 218), (.62, 284), (.95, 340), (1.18, 359), (1.4, 364), (1.85, 361), (2.2, 360)],
        x=[(0, 0), (.2, -.01), (.46, -.045), (.78, -.10), (1.08, -.045), (1.35, -.005), (1.8, -.03), (2.4, seat.x)],
        z=[(0, 0), (.16, .015), (.42, .075), (.75, .055), (1.1, .035), (1.45, .035), (1.75, -.035), (2.05, -.15), (2.34, seat.z - .012), (2.7, seat.z)],
        y=[(0, .815), (.15, .765), (.36, .785), (.52, .755), (.72, .782), (.9, .757), (1.12, .775), (1.42, .785),
           (1.62, .755), (1.88, .66), (2.12, .54), (2.33, down - .012), (2.42, down - .018), (2.62, down + .008), (2.85, down)],
        bend=[(0, 2), (.18, 7), (.5, 1), (.95, 4), (1.25, 9), (1.5, 6), (1.85, 27), (2.12, 33), (2.36, 20), (2.6, -1), (2.95, 7)],
        lean=[(0, 0), (.42, 5), (.75, -5), (1.1, 3), (1.4, 5), (1.9, 0), (2.42, -3), (2.7, 1), (3, 0)],
        twist=[(0, 0), (.2, 14), (.6, 6), (.95, -8), (1.2, 16), (1.45, 24), (1.8, 6), (2.2, 0)],
        look=[(0, 0), (.2, 46), (.45, 10), (.72, -40), (.94, -44), (1.18, 30), (1.38, 42), (1.55, 38), (1.92, 4), (2.3, 0)],
        nod=[(0, 6), (.2, 12), (.6, 10), (.94, 10), (1.18, 30), (1.4, 36), (1.6, 30), (1.95, 12), (2.3, 4), (2.42, 11), (2.68, 1), (3, 7)],
        tilt=[(0, 0), (.6, -5), (.9, -9), (1.2, 5), (1.45, 7), (1.9, 0)],
        out_L=[(0, 0), (.35, 13), (.8, 17), (1.2, 8), (1.6, 0)],
        out_R=[(0, 0), (.35, 16), (.8, 10), (1.2, 5), (1.7, 9), (2.3, 0)],
        swing_L=[(0, 0), (.4, -14), (.85, 12), (1.2, -6), (1.6, 0)],
        swing_R=[(0, 0), (.4, 16), (.8, -10), (1.15, 5), (1.6, 0), (1.95, 16), (2.3, 0)],
    )
    return dict(length=3.4, seat=True, say=say, **{
        "from": [("Walk", None, [(0, 1), (.4, 0)]), ("Idle", None, [(0, 0), (.4, 1), (1.55, 1), (2.35, 0)]),
                 ("Bench_Nudge", -2.5, [(1.55, 0), (2.35, 1)])],
        # Four small steps round, each foot landing turned a little past the hips, never more than
        # about 35 degrees from them, or the knee points one way and the toes another. They stand and
        # sit with their feet under their hips; once they are down, each foot shuffles out to its place.
        "LeftFoot": [(0, -.065, .235, .06, 185, 22), (-.12, .02), (.27, -.075, flat, .135, 248, 0),
                     (.62, .05), (.93, .085, flat, .055, 352, 0), (2.42, .045), (2.72,) + left],
        "RightFoot": [(0, .071, flat + .02, .022, 188, 14), (.28, .06), (.60, -.165, flat, -.005, 312, 0),
                      (.96, .035), (1.22, -.105, flat, .03, 353, 0), (2.64, .04), (2.96,) + right],
        # Feels for the plank behind and takes some weight, then the lap (Bench_Nudge has it there).
        "LeftHand": dict(held=[(1.2, 0), (1.9, 1), (2.75, 1), (3.3, .55)],
                         wrist=([(1.2, .27), (3, .245)], [(1.2, .60), (1.7, .50), (2.1, .455), (2.4, .445), (3, .45)], [(1.2, -.12), (1.9, -.22), (3, -.245)]),
                         fingers=(.55, -.55, -.35), palm=(0, -1, .1), elbow=(.7, .1, -1)),
    })


def film_views(spec):
    return [(Vector((3.0, 1.7, -1.5)), 26), (Vector((-1.0, 1.1, 3.4)), 26)] if spec.get("seat") and "views" not in spec else \
        [(Vector(v), 30) for v in spec.get("views", ((2.4, 1.3, 2.4), (0, 1.3, -3.4)))]


def follow(body):
    """Off the last step of the walk (heading 108), round to their right to you (-56)."""
    flat = .121
    beat = lambda at, low, high, n, gap: [(at + k * gap / 2, high if k % 2 else low) for k in range(n)]
    say = dict(
        face=[(0, 108), (.1, 100), (.36, 30), (.62, -36), (.86, -62), (1.05, -52), (1.5, -86), (1.9, -80), (2.6, -72), (4, -74), (5.2, -70), (8, -74)],
        x=[(0, 0), (.2, -.03), (.42, -.045), (.66, -.01), (.95, -.02), (1.45, .0), (2.1, .005), (3, 0), (8, 0)],
        z=[(0, 0), (.25, .015), (.5, .04), (.95, .085), (1.42, -.055), (1.9, -.02), (3, .005), (4.4, -.018), (6, .005), (8, 0)],
        y=[(0, .80), (.14, .757), (.34, .782), (.5, .757), (.72, .776), (.92, .725), (1.26, .79), (1.55, .752), (1.95, .768)]
          + beat(2.4, .757, .772, 18, .62) + [(8, .765)],
        bend=[(0, 2), (.2, 7), (.6, 3), (.92, 14), (1.28, -7), (1.6, -2), (2.1, 3), (4, 5), (6, 3), (8, 4)],
        lean=[(0, 0), (.36, -5), (.7, 2), (.92, 6), (1.35, -9), (1.8, -5), (3, -2), (5, -4), (8, -2)],
        twist=[(0, 0), (.2, -16), (.6, -4), (.92, 20), (1.38, -26), (1.8, -18), (2.6, -6), (8, -6)],
        # Never takes their eyes off you once they have found you.
        look=[(0, 0), (.18, -42), (.45, -50), (.7, -22), (.92, -22), (1.4, 48), (1.6, 46), (1.95, 36), (2.6, 20), (4, 24), (8, 20)],
        nod=[(0, 4), (.4, 9), (.92, 15), (1.25, 3), (1.6, 9), (2.1, 6), (4, 8), (8, 7)],
        tilt=[(0, 0), (.7, 4), (.95, -7), (1.4, 9), (1.9, 6), (3, 3), (4.3, 7), (6, 2), (8, 5)],
        shrug_R=[(.8, 0), (1.15, 14), (1.6, 7), (2.3, 0)],
        out_L=[(0, 0), (.4, 14), (.9, 8), (1.35, 24), (1.9, 6), (2.6, -2), (8, -2)],
        swing_L=[(0, 0), (.4, 14), (.92, -14), (1.4, 22), (1.9, 8), (2.6, 2), (8, 2)],
        elbow_L=[(.8, 0), (1.3, 30), (2.4, 12), (8, 12)],
    )
    return dict(length=8.0, say=say, views=((-2.6, 1.3, -1.6), (-1.7, 1.2, 1.7)), **{
        "from": [("Walk", None, [(0, 1), (.35, 0)]), ("Idle", None, [(0, 0), (.35, 1)])],
        # Opens the right, brings the left round, then steps out on the right as the arm goes over.
        "RightFoot": [(0, .05, flat, .057, 100, 4), (.06, .05), (.34, -.075, flat, .02, 8, 0),
                      (1.0, .06), (1.3, -.035, flat, -.085, -92, 0)],
        "LeftFoot": [(0, -.06, .17, .02, 108, 20), (.32, .055), (.68, .055, flat, .125, -42, 0)],
        # Low in front, up towards you, over the top and out along the way they mean to go.
        "RightHand": dict(carried=True, held=[(.62, 0), (.92, 1), (1.6, 1), (2.3, 0)],
                          wrist=([(.7, -.10), (.92, .02), (1.1, -.10), (1.28, -.27), (1.46, -.40), (1.75, -.41), (2.4, -.24)],
                                 [(.7, -.28), (.92, -.24), (1.1, .08), (1.28, .24), (1.46, .10), (1.75, .04), (2.4, -.28)],
                                 [(.7, .16), (.92, .27), (1.1, .33), (1.28, .16), (1.46, -.03), (1.75, .02), (2.4, .05)]),
                          fingers=([(.7, 0), (.92, .5), (1.1, .2), (1.28, -.5), (1.46, -1), (2.4, -.3)],
                                   [(.7, -1), (.92, -.6), (1.1, .8), (1.28, .8), (1.46, .15), (2.4, -1)],
                                   [(.7, .3), (.92, .8), (1.1, .6), (1.28, .1), (1.46, 0), (2.4, .2)]),
                          palm=([(.7, 1), (.92, 0), (1.28, .3), (1.46, 0), (2.4, 1)], [(.7, 0), (.92, 1), (1.28, .2), (1.46, .5), (2.4, 0)],
                                [(.7, 0), (.92, .3), (1.28, 1), (1.46, 1), (2.4, .3)]),
                          elbow=(-.6, -1, -.2), grip=[(.6, .3), (1.1, .1), (1.4, 0), (2.4, .3)]),
    })


def go(body):
    """Down onto the back foot and away: they turn on round to their right, to 166 (-194), which is how nells_way sets off."""
    flat = .121
    say = dict(
        face=[(0, -74), (.12, -84), (.3, -145), (.46, -188), (.6, -194)],
        x=[(0, 0), (.16, .01), (.34, .03), (.6, .08)],
        z=[(0, 0), (.16, .03), (.34, -.05), (.6, -.24)],
        y=[(0, .765), (.17, .69), (.36, .74), (.52, .80), (.6, .79)],
        bend=[(0, 4), (.17, 17), (.4, 14), (.6, 9)],
        lean=[(0, -2), (.2, -9), (.42, -6), (.6, 0)],
        twist=[(0, -6), (.2, -22), (.42, -10), (.6, 8)],
        look=[(0, 20), (.12, 26), (.34, 8), (.6, 0)],
        nod=[(0, 7), (.2, 12), (.6, 4)],
        out_L=[(0, 7), (.2, 20), (.6, 8)], out_R=[(0, 0), (.2, 18), (.6, 6)],
        swing_L=[(0, 2), (.2, -24), (.5, 40), (.6, 42)], swing_R=[(0, 0), (.2, 28), (.5, -38), (.6, -42)],
        elbow_L=[(0, 12), (.25, 60), (.6, 70)], elbow_R=[(0, 0), (.25, 60), (.6, 70)],
    )
    return dict(length=.6, say=say, views=((-2.6, 1.3, -1.6), (-1.7, 1.2, 1.7)), **{
        "from": [("Idle", None, 1)],
        # The left drives; the right opens towards the run and takes the first stride.
        "LeftFoot": [(0, .055, flat, .125, -42, 0), (.30, .09), (.62, -.02, flat + .06, -.26, -194, 20)],
        "RightFoot": [(0, -.035, flat, -.085, -92, 0), (.12, .06), (.36, .07, flat, -.19, -186, 0)],
    })


def breath(body):
    """Bench_Nudged's own start, breathing: the piano's accent is 1.1 s in, and lands on the top of it."""
    start = body.clips["Sitting_Idle"][0]["Hips"][0]
    rest = body.cal["Hips"][0]
    say = dict(
        face=0, x=start.x - rest.x, z=start.z - rest.z,
        y=[(0, start.y), (.95, start.y + .006), (1.25, start.y + .006), (3.1, start.y - .003), (4.4, start.y)],
        tip=[(0, 0), (1.0, -3), (1.35, -3), (3.0, 2), (4.6, 0)],
        # In through the back first, then the chest, then the shoulders; out the other way about.
        bend=[(0, 0), (.14, 2), (.95, -9), (1.35, -9), (2.5, 2), (3.3, 5), (4.6, 1), (5.8, -1), (7.2, 2), (7.75, 0), (8.0, -6), (8.7, -3), (11, -1)],
        swell=[(0, 0), (.16, -1), (1.08, 11), (1.42, 10), (2.6, 1), (3.4, -2), (4.6, 0), (5.7, 3.5), (7.2, 0), (7.95, 6), (9, 1), (11, 0)],
        shrug=[(0, 0), (.22, -1), (1.13, 12), (1.45, 11), (2.2, 2), (3.1, -4), (4.6, 0), (5.7, 3), (7.2, 0), (7.98, 7), (8.8, 0), (11, 0)],
        # The chin comes up last, and is last to come down.
        nod=[(0, 5), (.3, 6), (1.22, -9), (1.75, -8), (3.2, 7), (4.4, 6), (6.0, 1), (7.6, 1), (8.1, -2), (11, 1)],
        tilt=[(0, 0), (1.3, 2), (3.3, -3), (5.5, -4), (7.6, -2), (8.2, 0)],
        look=[(0, 0), (1.3, 0), (3.4, 3), (6, -2), (7.6, 0)],
        # The chest follows the head round to the footsteps, late and only part of the way.
        twist=[(0, 0), (7.85, 0), (8.6, -13), (9.4, -11), (11, -11)],
    )
    # The hands stay in the lap while the back goes up behind them.
    lap = {}
    for side in ("Left", "Right"):
        first = body.clips["Sitting_Idle"][0]
        wrist, turn = first[side + "Hand"]
        lap[side + "Hand"] = dict(held=1, wrist=tuple(wrist), turn=turn,
                                  elbow=tuple(first[side + "LowerArm"][0] - first[side + "UpperArm"][0]))
    return dict(length=11.0, seat=True, say=say, lap=True, **lap, **{"from": [("Sitting_Idle", "loop", 1)],
                "LeftFoot": [(0,) + seat_foot(body, "Left")], "RightFoot": [(0,) + seat_foot(body, "Right")]})


def rope(body):
    """The rope hangs 0.352 m ahead of cine_ringer. Down for 0.85 s, up for the rest."""
    whole, low, top = 1.9, .27, 1.30
    hang, flat = Vector((0, 0, .352)), .139
    wrap = lambda keys: [(t - whole, v) for t, v in keys] + list(keys) + [(t + whole, v) for t, v in keys]
    height = wrap([(low, 1.10), (.50, 1.13), (.95, 1.56), (top, 1.745), (1.48, 1.715), (1.8, 1.37)])

    def hand(side, above):
        way = 1 if side == "Left" else -1
        fingers, palm = Vector((-way * .55, .12, 1)), Vector((-way, 0, -.55))
        # From the wrist to where the rope runs through the fist.
        back = fingers.normalized() * .078 + palm.normalized() * .028
        return dict(held=1, wrist=(hang.x - back.x, [(t, y + above - back.y) for t, y in height], hang.z - back.z),
                    fingers=tuple(fingers), palm=tuple(palm), elbow=(way * 1.0, -.75, -.25), grip=.92)
    say = dict(
        face=0, x=wrap([(low, .012), (top, -.012)]),
        z=wrap([(low, -.01), (.75, .035), (top, .085), (1.55, .06)]),
        y=wrap([(low + .03, .845), (.62, .885), (1.05, .965), (top, .988), (1.5, .96), (1.84, .87)]),
        tip=wrap([(low, 9), (top, 4)]),
        bend=wrap([(low + .06, 24), (.65, 19), (1.1, 0), (top, -7), (1.5, -4), (1.82, 15)]),
        lean=wrap([(low, 2), (top, -2)]),
        shrug=wrap([(low + .05, -5), (.8, 2), (top, 16), (1.55, 9)]),
        look=0, twist=wrap([(low, 3), (top, -3)]),
        # Eyes up the rope to the bell as it lifts them.
        nod=wrap([(low + .1, 15), (.8, -8), (top + .05, -26), (1.6, -14)]), tilt=0,
    )
    # Godot puts a clip's first frame over the character's own spot.
    for k in "xz":
        off = curve(say[k], 0.0)
        say[k] = [(t, v - off) for t, v in say[k]]
    return dict(length=whole, loops=True, say=say, views=((2.6, 1.6, 2.2), (.6, 1.6, -3.6)), hang=hang, **{
        "from": [("Idle", None, 1)],
        "LeftFoot": [(0, .155, flat, .05, 12, 0)], "RightFoot": [(0, -.155, flat, -.09, -16, 0)],
        "LeftHand": hand("Left", .095), "RightHand": hand("Right", 0.0),
    })


CLIPS = {"Arrive_Sit": arrive, "Follow_Me": follow, "Follow_Go": go, "Bench_Breath": breath, "Haul_Rope": rope}
MADE_FOR = {"Haul_Rope": "ringer"}

# CharacterModel lifts the forearms of every Bench_ clip off the lap (_rest_hands) and moves it back
# onto the seat (_align_sitting_clips). The poses here were read after that, so it is taken out again.
LAP = {"LeftLowerArm": Vector((.867, .096, .488)), "RightLowerArm": Vector((.613, -.307, -.729))}
SEATED_LIFT = 12.0


def lap_undone(body, pose):
    out = Pose.__new__(Pose)
    out.b, out.at = body, dict(pose.at)
    for n, axis in LAP.items():
        out.set_turn(n, pose.at[n][1] @ turned(axis.normalized(), -SEATED_LIFT))
    return out.at


def make(name, body, model, folder, film):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = FPS
    bpy.ops.import_scene.gltf(filepath=model)
    rig = next(o for o in scene.objects if o.type == "ARMATURE")
    names = {ours: theirs for ours, theirs in MAPS["meshy_graft"].items() if theirs in rig.data.bones}
    world = rig.matrix_world.copy()
    size = world.to_scale().x
    bones = rig.data.bones
    stands = {n: (world @ bones[b].matrix_local).to_quaternion() for n, b in names.items()}
    order = [b.name for b in sorted(bones, key=lambda b: len(b.parent_recursive))]
    ours = {theirs: n for n, theirs in names.items()}
    # Where the rig's own joints are at rest, for a clip that must measure what it will export.
    if body is not None:  # `Cal` is made before there is a body to know
        body.rig = {n: STAND.inverted() @ (world @ bones[b].head_local) for n, b in names.items()}
    spec = None if name == "Cal" else CLIPS[name](body)
    length = 15 if spec is None else int(round(spec["length"] * FPS))
    rig.animation_data_create()
    action = bpy.data.actions.new(name)
    before, worst, back = {}, {}, world.to_quaternion().inverted()
    for old in list(bpy.data.actions):
        if old is not action:
            bpy.data.actions.remove(old)
    rig.animation_data.action = action
    for frame in range(length + 1):
        turns, hips = {}, None
        if spec is not None:
            t = frame / FPS
            pose, missed = solve(body, spec, 0.0 if spec.get("loops") and frame == length else t)
            for n, far in missed.items():
                if far > worst.get(n, (0, 0))[0]:
                    worst[n] = (far, t)
            at = lap_undone(body, pose) if spec.get("lap") else pose.at
            hips = STAND @ at["Hips"][0]
            for n in names:
                if n in at:
                    turns[names[n]] = STAND @ (at[n][1] @ body.cal[n][1].inverted()) @ STAND.inverted() @ stands[n]
        done = {}
        for b in order:
            bone, up = rig.pose.bones[b], bones[b].parent
            rest = bones[b].matrix_local.to_quaternion()
            own = rest if up is None else done[up.name] @ bones[up.name].matrix_local.to_quaternion().inverted() @ rest
            done[b] = back @ turns[b] if b in turns else own
            q = own.inverted() @ done[b]
            if spec is None:
                q = turned((1, 0, 0), 2 * frame / 15)
            # Godot drops a track that never moves, and the last clip's pose would show through.
            q = q @ turned((1, 0, 0), .15 * math.sin(2 * math.pi * frame / max(length, 1)))
            if b in before and before[b].dot(q) < 0:
                q.negate()
            before[b] = q
            bone.rotation_mode = "QUATERNION"
            bone.rotation_quaternion = q
            bone.keyframe_insert("rotation_quaternion", frame=frame)
            if up is None:
                place = Vector((0, 0, 0)) if hips is None else \
                    bones[b].matrix_local.inverted() @ (world.inverted() @ hips)
                bone.location = place if spec else (0, .05 / size * frame / 1500, 0)
                bone.keyframe_insert("location", frame=frame)
    scene.frame_start, scene.frame_end = 0, length
    print("CLIP", name, length, "frames", " ".join("%s short by %.3f at %.2f" % (n, *v) for n, v in worst.items() if v[0] > .004))
    if film and spec is not None:
        draw(name, spec, scene, length, folder)
    for o in list(scene.objects):
        if o is not rig:
            bpy.data.objects.remove(o)
    bpy.ops.export_scene.gltf(filepath=os.path.join(folder, name + ".glb"), export_format="GLB",
                              export_animations=True, export_frame_range=True, export_force_sampling=True,
                              export_animation_mode="ACTIVE_ACTIONS", export_yup=True)


def draw(name, spec, scene, length, folder):
    """Quick pictures: the body, and the bench, the rope or the table it meets."""
    if "props" in spec:
        spec["props"]()
    elif spec.get("seat"):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(-.21, .37, .335))
        bpy.context.object.scale = (1.6, .30, .05)
    if "hang" in spec:
        bpy.ops.mesh.primitive_cylinder_add(radius=.022, depth=3.6, location=STAND @ (spec["hang"] + UP * 2.2))
    bpy.ops.mesh.primitive_plane_add(size=6)
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "TEXTURE"
    scene.display.shading.show_cavity = True
    scene.render.resolution_x, scene.render.resolution_y = 400, 400
    scene.render.image_settings.file_format = "JPEG"
    height = 1.05 if "hang" in spec else spec.get("aim", .72)
    for v, (eye, wide) in enumerate(film_views(spec)):
        camera = bpy.data.objects.new("Eye", bpy.data.cameras.new("Eye"))
        scene.collection.objects.link(camera)
        camera.location = STAND @ eye
        aim = STAND @ Vector((0, height, 0)) - camera.location
        camera.rotation_euler = aim.to_track_quat("-Z", "Y").to_euler()
        camera.data.angle = math.radians(wide + (10 if "hang" in spec else 0))
        scene.camera = camera
        for frame in range(0, length + 1, 2):
            scene.frame_set(frame)
            scene.render.filepath = os.path.join(folder, name, "v%d_%03d.jpg" % (v, frame))
            bpy.ops.render.render(write_still=True)


def main():
    words = sys.argv[sys.argv.index("--") + 1:]
    film = "--film" in words
    words = [w for w in words if w != "--film"]
    model, said, folder = (os.path.abspath(w) for w in words[:3])
    os.makedirs(folder, exist_ok=True)
    wanted = words[3:]
    body = None
    if wanted != ["Cal"]:
        with open(said, encoding="utf-8") as handle:
            body = Body(json.load(handle))
        seated = "Bench_Nudge" in body.clips
        wanted = wanted or [c for c in CLIPS if (MADE_FOR.get(c) == "ringer") != seated]
    for name in wanted:
        make(name, body, model, folder, film)


if __name__ == "__main__":
    main()
