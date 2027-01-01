"""The harbour garrison's own bodies, posed by what they do: the engine under watch_clips.py.

A clip is a few tracks of keys (the hips, the back, the head, each hand, each foot), said in metres and
degrees on that person's own bones, so nothing is stretched from one body to another. Places are
(left, ahead, up) from where they stand. Everything turns from the pose they really stand in, which the
game wrote down (watch_dump.gd), so a clip leaves their own idle and comes back to it.

- Hands are put where the thing they hold is, and bent there from the shoulder; the elbow is told a side.
  A hand can go with the head, the chest, the hips, or the other hand, as well as with the world.
- Fingers are closed joint by joint until their own flesh meets the thing, and the thumb is led round
  the other side (Grip). Each starts a little after the last.
- Feet stay where they stand unless a key lifts them, and roll about the ball or the heel.
- The hips go first and the head has keys of its own: no two parts of a move set off together.
"""

import json
import math

import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector

FPS = 30
SPINE = ("Spine02", "Spine01", "Spine")
FINGERS = ("Index", "Middle", "Ring", "Little")
JOINTS = ("Proximal", "Intermediate", "Distal")
THUMB = ("Metacarpal", "Proximal", "Distal")
# Seconds each finger is behind the hand.
LATE = {"Thumb": 0.0, "Index": 0.0, "Middle": .035, "Ring": .07, "Little": .10}
GAME = {"Spine02": "Spine", "Spine01": "Chest", "Spine": "UpperChest", "neck": "Neck"}
for _s in ("Left", "Right"):
    GAME.update({_s + "Arm": _s + "UpperArm", _s + "ForeArm": _s + "LowerArm", _s + "UpLeg": _s + "UpperLeg",
                 _s + "Leg": _s + "LowerLeg", _s + "ToeBase": _s + "Toes"})
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
BODY = dict(left=0, ahead=0, up=0, yaw=0, pitch=0, roll=0, spin=0)
BACK = dict(bend=0, turn=0, side=0, shrug=0)
HEAD = dict(yaw=0, nod=0, tilt=0, free=1)
FOOT = dict(left=0, ahead=0, lift=0, yaw=0, heel=0, toes=0, pitch=0, bend=0, kl=0, ka=1, ku=0, own=0)
GOES = {"chest": "Spine", "head": "Head", "hips": "Hips"}


def P(left, ahead, up):
    """A place or a way, said (left, ahead, up)."""
    return Vector((left, -ahead, up))


def turn(yaw, pitch, roll):
    """Left about the upright, then tipped ahead, then over to the left, in degrees."""
    return Quaternion(Z, math.radians(yaw)) @ Quaternion(X, math.radians(pitch)) @ Quaternion(Y, math.radians(roll))


def solid(place, facing):
    return Matrix.Translation(place) @ facing.to_matrix().to_4x4()


def axes(x, y):
    """A turn whose Y runs along [y] and whose X is as near [x] as it goes."""
    y = Vector(y).normalized()
    x = Vector(x)
    x = (x - y * x.dot(y)).normalized()
    return Matrix((x, y, x.cross(y))).transposed()


def smooth(a, b, x):
    t = min(1, max(0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def slope(ta, a, tb, b, tc, c):
    """How fast a value goes through its middle key: nothing where it turns round."""
    if (b - a) * (c - b) <= 0:
        return 0.0
    m = (c - a) / (tc - ta)
    return math.copysign(min(abs(m), 2.6 * abs(b - a) / (tb - ta), 2.6 * abs(c - b) / (tc - tb)), m)


def between(times, values, u):
    """The value a share [u] of the way from the second key to the third, flowing through all four."""
    (ta, tb, tc, td), (a, b, c, d) = times, values
    dt = tc - tb
    m0 = slope(ta, a, tb, b, tc, c) * dt if ta is not None else 0
    m1 = slope(tb, b, tc, c, td, d) * dt if td is not None else 0
    u2, u3 = u * u, u * u * u
    return (2 * u3 - 3 * u2 + 1) * b + (u3 - 2 * u2 + u) * m0 + (-2 * u3 + 3 * u2) * c + (u3 - u2) * m1


class Track:
    """Keys of one part. Each key keeps what the one before said, where it says nothing."""

    def __init__(self, keys, usual, length, loops):
        self.keys, last = [], dict(usual)
        for at, said in keys:
            last = dict(last, **said)
            self.keys.append((at, last))
        self.length, self.loops = length, loops
        if loops and self.keys[-1][0] < length - 1e-6:
            self.keys.append((length, self.keys[0][1]))

    def around(self, t):
        """The four keys about a moment, their times, and how far it is from the second to the third."""
        keys, n = self.keys, len(self.keys)
        if self.loops:
            t = t % self.length
        if n == 1 or t <= keys[0][0]:
            return [keys[0][1]] * 4, (None, 0.0, 1.0, None), 0.0
        if t >= keys[-1][0]:
            return [keys[-1][1]] * 4, (None, 0.0, 1.0, None), 0.0
        i = max(k for k in range(n) if keys[k][0] <= t)
        b, c = keys[i], keys[i + 1]
        round_ = self.loops and n > 2
        a = keys[i - 1] if i else (keys[-2] if round_ else None)
        d = keys[i + 2] if i + 2 < n else (keys[1] if round_ else None)
        ta = None if a is None else (a[0] if i else a[0] - self.length)
        td = None if d is None else (d[0] if i + 2 < n else d[0] + self.length)
        return [(a or b)[1], b[1], c[1], (d or c)[1]], (ta, b[0], c[0], td), (t - b[0]) / (c[0] - b[0])

    def at(self, t):
        four, times, u = self.around(t)
        return {k: between(times, [q[k] for q in four], u) for k in four[1]}


def mixed_turn(times, four, u, ways=None, segment=None):
    """Turns flowed through as numbers, which is smooth and never the long way round. Where the two are
    nearly opposite, and one of them is moving, the short way can change from frame to frame: [ways]
    remembers which way each [segment] set off."""
    b = four[1]
    a = -four[0] if four[0].dot(b) < 0 else four[0]
    c = -four[2] if four[2].dot(b) < 0 else four[2]
    if ways is not None:
        about = c @ b.inverted()
        axis = Vector((about.x, about.y, about.z))
        if segment in ways and axis.dot(ways[segment]) < 0 and abs(about.w) < .6:
            c, axis = -c, -axis
        if axis.length > .05:
            ways[segment] = axis
    d = -four[3] if four[3].dot(c) < 0 else four[3]
    return Quaternion([between(times, (a[i], b[i], c[i], d[i]), u) for i in range(4)]).normalized()


class Hold:
    """A hand somewhere: its wrist and how it is turned ([at], thumb X, fingers Y), what it goes with, which
    way the elbow points, and how each finger joint is turned."""

    def __init__(self, at, pole, fingers, goes="world"):
        self.at, self.pole, self.fingers, self.goes = at, Vector(pole), fingers, goes
        # Another way it could be had: a place in the hand, the axis there, and how far round, in degrees.
        self.free, self.eased = None, False

    def but(self, **other):
        made = Hold(self.at, self.pole, self.fingers, self.goes)
        made.free = self.free
        for k, v in other.items():
            setattr(made, k, v)
        return made


class Body:
    def __init__(self, who, path, idle, landmarks):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.context.scene.render.fps = FPS
        bpy.ops.import_scene.gltf(filepath=path)
        self.who, self.marks, self.ways = who, landmarks, None
        self.rig = next(o for o in bpy.context.scene.objects if o.type == "ARMATURE")
        self.rig.animation_data_clear()
        bones = self.rig.data.bones
        self.order = sorted((b.name for b in bones), key=lambda n: len(bones[n].parent_recursive))
        self.rest = {n: bones[n].matrix_local.copy() for n in self.order}
        self.head = {n: bones[n].head_local.copy() for n in self.order}
        self.up = {n: bones[n].parent.name if bones[n].parent else None for n in self.order}
        self.tail = {n: bones[n].tail_local.copy() for n in self.order}
        with open(idle, encoding="utf-8") as handle:
            said = json.load(handle)["Idle"][0]
        # The game has Y up and faces +Z; here Z is up and they face -Y.
        over = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
        self.idle = {}
        for n in self.order:
            d = said.get(GAME.get(n, n))
            if d:
                self.idle[n] = over @ Matrix((d[0:4], d[4:8], d[8:12], (0, 0, 0, 1))) @ over.inverted()
            else:
                self.idle[n] = self.idle[self.up[n]].copy() if self.up[n] else Matrix()
        self.turn0 = {n: self.idle[n].to_quaternion() for n in self.order}
        self.own = {n: (self.turn0[self.up[n]].inverted() @ self.turn0[n]) if self.up[n] else self.turn0[n] for n in self.order}
        self.stands = {n: self.idle[n] @ self.head[n] for n in self.order}
        self._skin()
        self._straighten_legs()
        self.hand, self.flesh, self.hangs, self.still = {}, {}, {}, {}
        for side in ("Left", "Right"):
            self._measure(side)
            self.still[side] = {n: self.own[n] for n in self.order if n.startswith(side) and any(f in n for f in FINGERS + ("Thumb",))}
            self.hangs[side] = self._hanging(side)

    # ------------------------------------------------------------ the skin
    def _skin(self):
        points, bones, weights, self.faces = [], [], [], []
        col = {n: i for i, n in enumerate(self.order)}
        for ob in bpy.context.scene.objects:
            if ob.type != "MESH" or not ob.vertex_groups:
                continue
            names = {g.index: col.get(g.name, 0) for g in ob.vertex_groups}
            m = self.rig.matrix_world.inverted() @ ob.matrix_world
            self.faces += [[len(points) + i for i in f.vertices] for f in ob.data.polygons]
            for v in ob.data.vertices:
                top = sorted(((g.weight, names[g.group]) for g in v.groups), reverse=True)[:4]
                top += [(0, 0)] * (4 - len(top))
                points.append(m @ v.co)
                bones.append([b for _, b in top])
                weights.append([w for w, _ in top])
        self.points = np.array(points)
        self.bones_of, self.weights = np.array(bones), np.array(weights)
        self.weights /= np.maximum(self.weights.sum(1, keepdims=True), 1e-6)
        self.col = col
        # A coat's front goes by the leg it lies on.
        goes = np.array([col[self.up[n]] if "Skirt" in n else i for n, i in col.items()])
        self.main = goes[self.bones_of[:, 0]]

    def _straighten_legs(self):
        """What the bending of a leg gets wrong about its roll, so standing still is exactly their own idle."""
        self.leg_own = {}
        q, at = {"Hips": self.turn0["Hips"]}, {"Hips": self.stands["Hips"]}
        for side in ("Left", "Right"):
            self._leg(side, q, at, FOOT)
            for n in (side + "UpLeg", side + "Leg"):
                self.leg_own[n] = q[n].inverted() @ self.turn0[n]

    def skin_at(self, pose, which=None):
        """The skin's points in a pose, all of them or those [which] picks."""
        pick = np.arange(len(self.points)) if which is None else np.nonzero(which)[0]
        mats = np.array([pose[n] for n in self.order])
        p = np.c_[self.points[pick], np.ones(len(pick))]
        out = np.zeros((len(pick), 3))
        for k in range(4):
            m = mats[self.bones_of[pick, k]]
            out += self.weights[pick, k][:, None] * np.einsum("nij,nj->ni", m[:, :3, :], p)
        return out

    def _measure(self, side):
        """A hand's own axes at rest (towards the thumb, along the fingers, out of the palm) and how thick it is."""
        at = lambda n: self.head[side + n]  # noqa: E731
        y = (at("MiddleProximal") + at("RingProximal")) / 2 - at("Hand")
        frame = axes(at("IndexProximal") - at("LittleProximal"), y)
        palm = frame.col[2] * (1 if side == "Right" else -1)
        self.hand[side] = dict(frame=frame, palm=palm.copy(), wrist=at("Hand").copy(), long=y.length)
        mine = self.points[self.main == self.col[side + "Hand"]] - np.array(at("Hand"))
        along, out, across = (mine @ np.array(v) for v in (frame.col[1], palm, frame.col[0]))
        near = (along > y.length * .72) & (along < y.length * 1.1) & (np.abs(across) < .03)
        self.hand[side]["thick"] = float(np.percentile(out[near], 90)) if near.any() else .014
        for finger in FINGERS + ("Thumb",):
            for part in THUMB if finger == "Thumb" else JOINTS:
                n = side + finger + part
                a, b = np.array(self.head[n]), np.array(self.tail[n])
                ab = b - a
                q = self.points[self.main == self.col[n]]
                t = (q - a) @ ab / (ab @ ab)
                q, t = q[(t > .25) & (t < .8)], t[(t > .25) & (t < .8)]
                d = np.linalg.norm(q - a - t[:, None] * ab, axis=1)
                self.flesh[n] = float(np.median(d)) if len(d) > 3 else .008

    def _hanging(self, side):
        """The arm as it hangs when they stand, gone with the chest."""
        w = self.idle[side + "Hand"]
        at = Matrix.Translation(w @ self.head[side + "Hand"]) @ (w.to_3x3() @ self.hand[side]["frame"]).to_4x4()
        a, b, c = (self.stands[side + n] for n in ("Arm", "ForeArm", "Hand"))
        line = (c - a).normalized()
        pole = b - a
        pole = (pole - line * pole.dot(line)).normalized()
        self.hand[side].update(upper=(b - a).length, lower=(c - b).length)
        # Places are said where the body was made, before it stands as it does.
        back = self.idle["Spine"].inverted()
        return Hold(back @ at, back.to_3x3() @ pole, self.still[side], "chest")

    # ------------------------------------------------------------ a whole pose
    def solve(self, c, warn=None):
        """Every bone's turn and place for what the tracks say at one moment, as the move of its skin."""
        q, at = {}, {}
        b, k, h = c["body"], c["back"], c["head"]
        q["Hips"] = turn(b["yaw"], b["pitch"], b["roll"]) @ Quaternion(Z, math.radians(b["spin"])) @ self.turn0["Hips"]
        at["Hips"] = self.stands["Hips"] + P(b["left"], b["ahead"], b["up"])
        at["Hips"].z -= self._too_far(q, at, c)
        for n, share in zip(SPINE, (.30, .35, .35)):
            p = self.up[n]
            q[n] = q[p] @ turn(k["turn"] * share, k["bend"] * share, k["side"] * share) @ self.own[n]
            at[n] = at[p] + q[p] @ (self.head[n] - self.head[p])
        looks = turn(h["yaw"], h["nod"], h["tilt"])
        carried = q["Spine"] @ self.own["neck"]
        with_it = q["Spine"] @ self.turn0["Spine"].inverted() @ looks @ self.turn0["Head"]
        q["Head"] = with_it.slerp(looks @ self.turn0["Head"], h["free"])
        q["neck"] = Quaternion().slerp(q["Head"] @ (carried @ self.own["Head"]).inverted(), .5) @ carried
        at["neck"] = at["Spine"] + q["Spine"] @ (self.head["neck"] - self.head["Spine"])
        at["Head"] = at["neck"] + q["neck"] @ (self.head["Head"] - self.head["neck"])
        now = {n: solid(at[n], q[n]) @ Matrix.Translation(-self.head[n]) for n in q}
        for side in c["first"]:
            self._arm(side, q, at, now, c, warn)
        for side in ("Left", "Right"):
            self._leg(side, q, at, c["feet"][side])
        for n in self.order:
            if n not in q:
                p = self.up[n]
                q[n] = q[p] @ self.own[n]
                at[n] = at[p] + q[p] @ (self.head[n] - self.head[p])
            now[n] = solid(at[n], q[n]) @ Matrix.Translation(-self.head[n])
        return now

    def heard(self, said):
        """A frame the game wrote down (watch_dump.gd), as the move of this body's own skin."""
        over = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
        now = {}
        for n in self.order:
            d = said.get(GAME.get(n, n))
            now[n] = over @ Matrix((d[0:4], d[4:8], d[8:12], (0, 0, 0, 1))) @ over.inverted() if d else now.get(self.up[n], Matrix()).copy()
        return now

    def hand_of(self, side, now):
        """Where a hand is in a pose, as a Hold would say it: its wrist, its elbow's side, its fingers."""
        at = Matrix.Translation(now[side + "Hand"] @ self.head[side + "Hand"]) @ (now[side + "Hand"].to_3x3() @ self.hand[side]["frame"]).to_4x4()
        a, b, c = (now[side + n] @ self.head[side + n] for n in ("Arm", "ForeArm", "Hand"))
        way = (c - a).normalized()
        pole = (b - a) - way * (b - a).dot(way)
        fingers = {n: now[self.up[n]].to_quaternion().inverted() @ now[n].to_quaternion() for n in self.still[side]}
        return Hold(at, pole.normalized(), fingers)

    def rearm(self, now, hands, warn=None):
        """The same pose with other arms: [hands] is a hold for each side that changes."""
        now = {n: m.copy() for n, m in now.items()}
        q, at = {n: m.to_quaternion() for n, m in now.items()}, {n: m @ self.head[n] for n, m in now.items()}
        for side, hold in hands.items():
            c = dict(back=dict(BACK), hands={side: (Track([(0, dict(hold=hold))], {}, 1, False), 0)})
            self._arm(side, q, at, now, c, warn)
            for n in self.order:
                if n.startswith(side) and n in hold.fingers:
                    now[n] = solid(at[n], q[n]) @ Matrix.Translation(-self.head[n])
        return now

    def _ankle(self, side, f, q, at):
        """Where a foot is, and how it is turned: about the ball with the heel up, about the heel with the toes up."""
        foot, ball = side + "Foot", side + "ToeBase"
        ankle = self.stands[foot]
        yaw = Quaternion(Z, math.radians(f["yaw"]))
        base = solid(ankle + P(f["left"], f["ahead"], f["lift"]), yaw) @ Matrix.Translation(-ankle) @ self.idle[foot]
        m = base

        def tip(m, w, degrees):
            about = yaw @ Quaternion(X, math.radians(degrees)) @ yaw.inverted()
            return solid(w, about) @ Matrix.Translation(-w) @ m
        if abs(f["heel"]) > 1e-4:
            m = tip(m, base @ self.head[ball], f["heel"])
        if abs(f["toes"]) > 1e-4:
            m = tip(m, base @ (self.head[foot] + Vector((0, .04, -self.head[foot].z))), -f["toes"])
        if abs(f["pitch"]) > 1e-4:
            m = tip(m, m @ self.head[foot], f["pitch"])
        ankle, facing, flat = m @ self.head[foot], m.to_quaternion(), base.to_quaternion()
        if f["own"] > 0:
            # Legs up off the floor go with the hips: the same place, said from there.
            rides = q["Hips"] @ self.turn0["Hips"].inverted()
            ankle = ankle.lerp(at["Hips"] + rides @ (ankle - self.stands["Hips"]), f["own"])
            facing, flat = facing.slerp(rides @ facing, f["own"]), flat.slerp(rides @ flat, f["own"])
        return ankle, facing, flat

    def _too_far(self, q, at, c):
        """How much the hips must come down for both feet to reach where they are."""
        most = 0.0
        for side in ("Left", "Right"):
            if c["feet"][side]["own"] > 0:
                continue
            thigh, shin, foot = (self.head[side + n] for n in ("UpLeg", "Leg", "Foot"))
            reach = ((shin - thigh).length + (foot - shin).length) * .9985
            d = at["Hips"] + q["Hips"] @ (thigh - self.head["Hips"]) - self._ankle(side, c["feet"][side], q, at)[0]
            flat = math.hypot(d.x, d.y)
            if d.length > reach and flat < reach and d.z > 0:
                most = max(most, d.z - math.sqrt(reach * reach - flat * flat))
        return most

    def _leg(self, side, q, at, f):
        thigh, shin, foot, ball = (side + n for n in ("UpLeg", "Leg", "Foot", "ToeBase"))
        at[thigh] = at["Hips"] + q["Hips"] @ (self.head[thigh] - self.head["Hips"])
        ankle, facing, flat = self._ankle(side, f, q, at)
        out = .10 if side == "Left" else -.10
        pole = Quaternion(Z, math.radians(f["yaw"])) @ P(f["kl"] + out, f["ka"], f["ku"])
        if f["own"] > 0:
            pole = pole.lerp(q["Hips"] @ self.turn0["Hips"].inverted() @ pole, f["own"])
        joint, end = bent(at[thigh], ankle, (self.head[shin] - self.head[thigh]).length, (self.head[foot] - self.head[shin]).length, pole)
        hinge = pole.cross(end - at[thigh])
        full = (self.head[shin] - self.head[thigh]).length + (self.head[foot] - self.head[shin]).length
        for n, a, b, tail in ((thigh, at[thigh], joint, shin), (shin, joint, end, foot)):
            q[n] = (axes(hinge, b - a) @ axes(X, self.head[tail] - self.head[n]).inverted()).to_quaternion() @ self.leg_own.get(n, Quaternion())
            # Their own idle has the leg a little straighter than can be solved. Once it is bent each bone points
            # where it was worked out to, or the boots go through the floor and the game lifts all of them up again.
            off = (q[n] @ (self.head[tail] - self.head[n])).rotation_difference(b - a)
            q[n] = Quaternion().slerp(off, smooth(.003, .02, 1 - (end - at[thigh]).length / full)) @ q[n]
        at[shin], at[foot] = joint, end
        q[foot] = facing
        at[ball] = end + facing @ (self.head[ball] - self.head[foot])
        # The toes stay flat on the floor as the heel comes up.
        q[ball] = facing.slerp(flat, smooth(0, 12, f["heel"])) @ Quaternion(X, math.radians(-f["bend"]))

    def _wanted(self, side, c, now):
        """A hand's place between its keys, each taken from where what it goes with is now."""
        track, t = c["hands"][side]
        four, times, u = track.around(t)
        placed, turned, poles = [], [], []
        for key in four:
            hold = key["hold"]
            m = Matrix()
            if hold.goes == "other":
                other = "Right" if side == "Left" else "Left"
                h = self.hand[other]
                m = now[other + "Hand"] @ Matrix.Translation(h["wrist"]) @ h["frame"].to_4x4()
            elif hold.goes != "world":
                m = now[GOES[hold.goes]]
            w = m @ hold.at
            placed.append(w.translation)
            turned.append(w.to_quaternion())
            poles.append((m.to_3x3() @ hold.pole).normalized())
        place = Vector([between(times, [p[i] for p in placed], u) for i in range(3)])
        place += P(*c.get("extra", {}).get(side, (0, 0, 0)))
        pole = Vector([between(times, [p[i] for p in poles], u) for i in range(3)])
        fingers = {}
        for n in four[1]["hold"].fingers:
            late = next(v for f, v in LATE.items() if f in n)
            own, own_times, v = track.around(t - late if track.loops else max(0, t - late))
            fingers[n] = mixed_turn(own_times, [k["hold"].fingers[n] for k in own], v)
        return place, mixed_turn(times, turned, u, self.ways, (side, times[1], times[2])), pole, fingers

    def _arm(self, side, q, at, now, c, warn):
        collar, upper, lower, hand = (side + n for n in ("Shoulder", "Arm", "ForeArm", "Hand"))
        wrist, facing, pole, fingers = self._wanted(side, c, now)
        chest = q["Spine"]
        at[collar] = at["Spine"] + chest @ (self.head[collar] - self.head["Spine"])
        up = -c["back"]["shrug"] if side == "Left" else c["back"]["shrug"]
        q[collar] = chest @ Quaternion(Y, math.radians(up)) @ self.own[collar]
        shoulder = at[collar] + q[collar] @ (self.head[upper] - self.head[collar])
        # The shoulder goes a little after the hand, up and forward.
        hung = chest @ self.turn0["Spine"].inverted() @ (self.stands[hand] - self.stands[upper])
        goes = hung.normalized().rotation_difference((wrist - shoulder).normalized())
        if goes.angle > 1e-4:
            q[collar] = Quaternion(goes.axis, min(goes.angle * .16, math.radians(20))) @ q[collar]
        at[upper] = at[collar] + q[collar] @ (self.head[upper] - self.head[collar])
        size = self.hand[side]
        joint, end = bent(at[upper], wrist, size["upper"], size["lower"], pole, soft=.04)
        a, b, d = (self.stands[n] for n in (upper, lower, hand))
        was = (d - a).cross(b - a)
        hinge = (end - at[upper]).cross(joint - at[upper])
        q[upper] = (axes(hinge, joint - at[upper]) @ axes(was, b - a).inverted()).to_quaternion() @ self.turn0[upper]
        q[lower] = (axes(hinge, end - joint) @ axes(was, d - b).inverted()).to_quaternion() @ self.turn0[lower]
        q[hand] = (facing.to_matrix() @ size["frame"].inverted()).to_quaternion()
        # The forearm turns the palm over, or the wrist would wring.
        way = (end - joint).normalized()
        roll = q[hand] @ (q[lower] @ self.own[hand]).inverted()
        twist = Quaternion((roll.w, *(way * Vector((roll.x, roll.y, roll.z)).dot(way)))).normalized()
        if twist.w < 0:
            twist.negate()
        q[lower] = Quaternion().slerp(twist, .6) @ q[lower]
        at[lower], at[hand] = joint, end
        if warn is not None:
            short = (wrist - at[upper]).length - (size["upper"] + size["lower"]) * .9985
            warn.append((side, math.degrees((facing @ Y).angle(way)), math.degrees(twist.angle), max(0, short)))
        for n in self.order:
            if n in fingers:
                p = self.up[n]
                q[n] = q[p] @ fingers[n]
                at[n] = at[p] + q[p] @ (self.head[n] - self.head[p])
        for n in (collar, upper, lower, hand):
            now[n] = solid(at[n], q[n]) @ Matrix.Translation(-self.head[n])


def bent(a, c, upper, lower, pole, soft=0.0):
    """Where the middle joint goes, and the end, short of the place if it can't be reached. With [soft], the
    last of the reach is come to gently: a limb pulled straight at a steady speed snaps its middle joint."""
    line, most = c - a, (upper + lower) * .9985
    far = line.length
    if soft and far > most * (1 - soft):
        room = most * soft
        far = most - room * math.exp(-(far - most + room) / room)
    far = max(min(far, most), abs(upper - lower) + .01)
    way = line.normalized()
    side = pole - way * pole.dot(way)
    side = side.normalized() if side.length > 1e-5 else way.orthogonal().normalized()
    along = (upper * upper - lower * lower + far * far) / (2 * far)
    return a + way * along + side * math.sqrt(max(upper * upper - along * along, 0)), a + way * far


# ---------------------------------------------------------------- closing a hand on something
class Grip:
    """A hand closed on a shape. Places are in the hand's own space: [x] towards the thumb, [y] along the
    fingers, [p] out of the palm, in metres from the wrist."""

    def __init__(self, body, side):
        self.body, self.side = body, side
        h = body.hand[side]
        self.frame, self.palm, self.wrist, self.long, self.thick = h["frame"], h["palm"], h["wrist"], h["long"], h["thick"]
        self.turns, self.said, self.told, self.holds = {}, {}, {}, None

    def way(self, x, y, p):
        return self.frame.col[0] * x + self.frame.col[1] * y + self.palm * p

    def to(self, x, y, p):
        """From the hand's own space to where the body was made."""
        return self.wrist + self.way(x, y, p)

    def local(self, v):
        v = v - self.wrist
        return v.dot(self.frame.col[0]), v.dot(self.frame.col[1]), v.dot(self.palm)

    def names(self, finger):
        return [self.side + finger + p for p in (THUMB if finger == "Thumb" else JOINTS)]

    def chain(self, finger, turns):
        """Where each joint of a finger and its tip come to."""
        b, names = self.body, self.names(finger)
        q, at, out = Quaternion(), b.head[names[0]].copy(), []
        for n, t in zip(names, turns):
            q = q @ t
            end = at + q @ (b.tail[n] - b.head[n])
            out.append((at, end, q.copy()))
            at = end
        return out

    def hinge(self, finger):
        n = self.names(finger)[0]
        d = (self.body.tail[n] - self.body.head[n]).normalized()
        return d.cross(self.palm).normalized()

    def rests_bent(self, finger):
        """How far each joint is already bent in the pose the hand was made in, in degrees."""
        b, hinge = self.body, self.hinge(finger)
        ways = [self.frame.col[1]] + [(b.tail[n] - b.head[n]).normalized() for n in self.names(finger)]
        out = []
        for a, c in zip(ways, ways[1:]):
            a, c = (v - hinge * v.dot(hinge) for v in (a, c))
            out.append(math.degrees(math.atan2(a.cross(c).dot(hinge), a.dot(c))))
        return out

    def bends(self, finger, degrees, spread=0.0):
        """A finger's turns for how far each joint is bent from straight, [spread] towards the thumb."""
        hinge, had = self.hinge(finger), self.rests_bent(finger)
        turns = [Quaternion(hinge, math.radians(w - h)) for w, h in zip(degrees, had)]
        apart = self.frame.col[1].cross(self.frame.col[0])
        turns[0] = Quaternion(apart, math.radians(spread)) @ turns[0]
        return turns

    def loosely(self, **degrees):
        """Fingers bent as told, each (near, middle, end, and how far apart) from straight."""
        for finger, much in degrees.items():
            self.turns[finger] = self.bends(finger, much[:3], much[3] if len(much) > 3 else 0)
        return self

    def wrap(self, shape, fingers=FINGERS, start=(0, 4, 2), most=(88, 104, 70), gap=0.0, spread=None):
        """Bends each joint till the stretch beyond it touches [shape], a distance from a place in the hand."""
        for finger in fingers:
            names, have, aside = self.names(finger), list(start), (spread or {}).get(finger, 0)
            for k in range(3):
                while have[k] < most[k]:
                    a, e, _ = self.chain(finger, self.bends(finger, have, aside))[k]
                    near = min(shape(*self.local(a.lerp(e, u))) for u in (.4, .6, .8, 1.0))
                    if near <= self.body.flesh[names[k]] + gap:
                        break
                    have[k] += 1.5
            self.turns[finger] = self.bends(finger, have, aside)
            self.said[finger] = [round(v) for v in have]
        return self

    def pad(self, finger, turns, along=.6):
        """The middle of a fingertip's pad, and the way it faces."""
        a, e, q = self.chain(finger, turns)[2]
        n = self.names(finger)[2]
        d = (e - a).normalized()
        if finger == "Thumb":
            out = q @ self.way(-.62, 0, .78)
        else:
            out = (q @ self.hinge(finger)).cross(d)
        out = (out - d * out.dot(d)).normalized()
        return a.lerp(e, along) + out * self.body.flesh[n] * .9, out

    @staticmethod
    def descend(cost, start, step, least):
        """Feels its way down to the cheapest numbers, a smaller step each time nothing is better."""
        v, now = list(start), cost(start)
        while step > least:
            better = False
            for i in range(len(v)):
                for d in (step, -step):
                    w = list(v)
                    w[i] += d
                    c = cost(w)
                    if c < now:
                        v, now, better = w, c, True
            if not better:
                step /= 2
        return now, v

    def thumb(self, goal, shape=None, face=None):
        """Brings the thumb's pad to [goal] (x, y, p), its flesh off [shape] and off the other fingers."""
        b, names = self.body, self.names("Thumb")
        line = (b.tail[names[0]] - b.head[names[0]]).normalized()
        flex = line.cross(self.way(-.62, 0, .78)).normalized()
        # Round in front of the palm, and along towards the fingers.
        swing, lift = self.frame.col[0].cross(self.palm), self.frame.col[0].cross(self.frame.col[1])
        target = self.to(*goal)
        others = [(a, e, b.flesh[n]) for f in self.turns if f != "Thumb" for (a, e, _), n in zip(self.chain(f, self.turns[f]), self.names(f))]

        def turns(v):
            return [Quaternion(lift, math.radians(v[2])) @ Quaternion(swing, math.radians(v[0])) @ Quaternion(flex, math.radians(v[1])),
                    Quaternion(flex, math.radians(v[3])), Quaternion(flex, math.radians(v[4]))]

        def cost(v):
            t = turns(v)
            pad, out = self.pad("Thumb", t, .55)
            total = ((pad - target).length * 1000) ** 2
            if face is not None:
                total += 60 * (1 - out.dot(self.way(*face).normalized()))
            for (a, e, _), n in zip(self.chain("Thumb", t), names):
                for u in (.35, .7, 1.0):
                    p = a.lerp(e, u)
                    if shape is not None and n != names[0]:
                        total += (max(0, b.flesh[n] * .92 - shape(*self.local(p))) * 1000) ** 2 * 2
                    for oa, oe, r in others:
                        ab = oe - oa
                        w = min(1, max(0, (p - oa).dot(ab) / ab.dot(ab)))
                        total += (max(0, (b.flesh[n] + r) * .86 - (p - oa - ab * w).length) * 1000) ** 2
            # The joints a thumb has, bent no further than it must.
            total += sum(max(0, lo - x, x - hi) ** 2 for x, lo, hi in zip(v, (-15, -25, -28, -12, -18), (58, 34, 28, 55, 62)))
            return total + .004 * sum(x * x for x in v)
        now, v = min(self.descend(cost, s, 12.0, .4) for s in ((25, 5, 0, 15, 15), (45, 0, 0, 25, 30), (10, 10, 10, 10, 10), (50, 15, -10, 5, 5)))
        self.turns["Thumb"] = turns(v)
        self.told = dict(thumb=[round(x) for x in v], misses=round((self.pad("Thumb", self.turns["Thumb"], .55)[0] - target).length * 1000, 1))
        return self

    def touch(self, finger, goal, start=(40, 35, 15), spread=0.0):
        """Brings one fingertip's pad to a place."""
        target = self.to(*goal)

        def cost(v):
            pad, _ = self.pad(finger, self.bends(finger, v[:3], v[3]))
            total = ((pad - target).length * 1000) ** 2
            total += sum(max(0, lo - x, x - hi) ** 2 for x, lo, hi in zip(v, (-8, 2, 0, -12), (88, 100, 60, 12)))
            return total + .01 * (v[2] - v[1] * .55) ** 2 + .02 * v[3] ** 2
        _, v = self.descend(cost, [*start, spread], 10.0, .3)
        self.turns[finger] = self.bends(finger, v[:3], v[3])
        self.said[finger] = [round(x) for x in v]
        return self

    def place(self, x, y, p, along, out):
        """Where a held thing's mark is in the hand: its Y along [along], its Z out [out]."""
        up = self.way(*along)
        mark = Matrix.Translation(self.to(x, y, p)) @ axes(up.cross(self.way(*out)), up).to_4x4()
        self.holds = (Matrix.Translation(self.wrist) @ self.frame.to_4x4()).inverted() @ mark
        return self

    def fingers(self):
        out = dict(self.body.still[self.side])
        for finger, turns in self.turns.items():
            out.update(zip(self.names(finger), turns))
        return out


def bar(y, p, r, oblique=0.0):
    """How far a place in the hand is from a round bar across the palm, its thumb end further up the fingers."""
    c, s = math.cos(math.radians(oblique)), math.sin(math.radians(oblique))
    return lambda px, py, pp: math.hypot(-px * s + (py - y) * c, pp - p) - r


def table(p):
    """How far a place is above something flat under the palm."""
    return lambda px, py, pp: p - pp


def fist(body, side, r, y=None, oblique=10.0, thumb="round", gap=-.0015):
    """A whole hand round a bar [r] thick, lying across the roots of the fingers."""
    g = Grip(body, side)
    y = g.long * 1.02 if y is None else y
    p = g.thick * .92 + r
    shape = bar(y, p, r, oblique)
    g.wrap(shape, start=(6, 4, 2), gap=gap)
    c, s = math.cos(math.radians(oblique)), math.sin(math.radians(oblique))
    wide = g.local(body.head[side + "IndexProximal"])[0]
    if thumb == "round":
        # Over the bar's far side, against the first finger.
        x = wide + .010
        g.thumb((x * c, y + x * s + r * .25, p + r * .97), shape, (0, .1, -1))
    elif thumb == "along":
        x = wide + .034
        g.thumb((x * c, y + x * s - r * .55, p - r * .35), shape, (0, .6, .8))
    return g.place(0, y, p, (c, s, 0), (0, 0, 1))


# ---------------------------------------------------------------- writing it down
def write(body, name, frames, path):
    """One clip on this body's bones, keyed on every frame, with a speck of skin so the game sees a skeleton."""
    rig, rest = body.rig, body.rest
    if rig.animation_data is None:
        rig.animation_data_create()
    action = bpy.data.actions.new(name)
    rig.animation_data.action = action
    before = {}
    for frame, now in enumerate(frames):
        posed = {n: now[n] @ rest[n] for n in body.order}
        for n in body.order:
            bone, up = rig.pose.bones[n], body.up[n]
            stands = rest[n] if up is None else posed[up] @ rest[up].inverted() @ rest[n]
            place, facing, _ = (stands.inverted() @ posed[n]).decompose()
            if n in before and before[n].dot(facing) < 0:
                facing.negate()
            before[n] = facing
            bone.rotation_mode = "QUATERNION"
            bone.rotation_quaternion = facing
            bone.keyframe_insert("rotation_quaternion", frame=frame)
            if up is None:
                bone.location = place
                bone.keyframe_insert("location", frame=frame)
    scene = bpy.context.scene
    scene.frame_start, scene.frame_end = 0, len(frames) - 1
    if path:
        mesh = bpy.data.meshes.new("speck")
        mesh.from_pydata([(0, 0, .8), (.01, 0, .8), (0, .01, .8)], [], [(0, 1, 2)])
        skin = bpy.data.objects.new("speck", mesh)
        scene.collection.objects.link(skin)
        skin.parent = rig
        for n in body.order:
            skin.vertex_groups.new(name=n)
        skin.vertex_groups["Hips"].add([0, 1, 2], 1.0, "REPLACE")
        skin.modifiers.new("Armature", "ARMATURE").object = rig
        bpy.ops.object.select_all(action="DESELECT")
        rig.select_set(True)
        skin.select_set(True)
        bpy.context.view_layer.objects.active = rig
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_animations=True, export_frame_range=True,
                                  export_force_sampling=True, export_animation_mode="ACTIVE_ACTIONS", export_yup=True)
        bpy.data.objects.remove(skin)
    return action
