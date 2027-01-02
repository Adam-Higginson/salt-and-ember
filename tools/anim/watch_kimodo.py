"""A whole-body move made by Kimodo (text to motion), put on one of the garrison's own bodies and fitted to
their bunk: a trial of it for getting out of bed.

Kimodo gives the body, the legs and the arms; it knows nothing of the bunk and has no fingers. So the clip sets
off from exactly how they sleep, ends in exactly how they stand, and in between the hips are laid on the
mattress, the boots are kept where they come down, and the hands are put flat where they push.

    WATCH_TAKE=FOLDER/take.bvh blender ... watch_clips.py -- bram Sleep_Up_Kimodo --idle IDLE.json --look FOLDER
"""

import math
import os
import re

import numpy as np
from mathutils import Matrix, Quaternion, Vector

import watch_rig as rig
from watch_bunk import Bed, carried, getting_in, over, room, sides, way
from watch_hands import BED, L, R, SEAT, clip, grip, on_thigh, seated
from watch_rig import BACK, FOOT, FPS, P, SPINE, Hold, Track, smooth

OTHER = {L: R, R: L}
TORSO = dict(zip(("Hips", *SPINE, "neck", "Head"), ("Hips", "Spine1", "Spine2", "Chest", "Neck1", "Head")))


# The take it is made from, kept with the private art.
TAKE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "third_party", "kimodo", "watch", "bram_sleep_up_take.bvh")


class Take:
    """A Kimodo take (.bvh), turned to face the way ours do. [flip] makes it the other way about."""

    def __init__(self, path, flip):
        with open(path, encoding="utf-8") as handle:
            text = handle.read()
        top, moved = text.split("MOTION")
        names, parents, offsets, kinds, stack = [], [], [], [], []
        for line in top.splitlines():
            word = line.split()
            if not word:
                continue
            if word[0] in ("ROOT", "JOINT"):
                names.append(word[1])
                parents.append(stack[-1] if stack else -1)
                offsets.append((0, 0, 0))
                kinds.append([])
                stack.append(len(names) - 1)
            elif word[0] == "End":
                stack.append(-2)
            elif word[0] == "OFFSET" and stack[-1] >= 0:
                offsets[stack[-1]] = tuple(map(float, word[1:4]))
            elif word[0] == "CHANNELS":
                kinds[stack[-1]] = word[2:]
            elif word[0] == "}":
                stack.pop()
        rows = np.array([list(map(float, r.split())) for r in moved.split("\n") if re.match(r"^\s*-?\d[\d.e+-]*\s+\S", r)])
        self.fps = 30.0
        turns, places, c = {}, {}, 0
        spun = lambda a, k: np.stack([np.array(Matrix.Rotation(math.radians(v), 3, k)) for v in a])  # noqa: E731
        for i, n in enumerate(names):
            at, r = np.tile(np.array(offsets[i]), (len(rows), 1)), np.tile(np.eye(3), (len(rows), 1, 1))
            for kind in kinds[i]:
                v = rows[:, c]
                c += 1
                if kind.endswith("position"):
                    at[:, "XYZ".index(kind[0])] = v
                else:
                    r = r @ spun(v, kind[0])
            p = parents[i]
            if p < 0:
                turns[n], places[n] = r, at
            else:
                up = names[p]
                turns[n] = turns[up] @ r
                places[n] = places[up] + np.einsum("tij,tj->ti", turns[up], at)
        size = .01 if np.ptp(places["Head"][:, 1]) > 10 else 1.0
        # Their left, how they face, and up, at the end of it: to our X, minus Y and Z.
        left = (places["LeftLeg"] - places["RightLeg"])[-1] * (1, 0, 1)
        left /= np.linalg.norm(left)
        ahead = np.cross(left, (0, 1, 0))
        to = np.stack([left, -ahead, (0, 1, 0)])
        mirror = np.diag((-1.0, 1.0, 1.0)) if flip else np.eye(3)
        said = lambda n: n.replace(L, "#").replace(R, L).replace("#", R) if flip else n  # noqa: E731
        self.at = {said(n): (p * size) @ to.T @ mirror for n, p in places.items()}
        flat = {said(n): mirror @ to @ r @ to.T @ mirror for n, r in turns.items()}
        # How far each part has turned from how it is when they stand at the end.
        self.off = {n: r @ r[-1].T for n, r in flat.items()}
        self.end = len(rows) - 1

    def _mix(self, s):
        f = min(max(s * self.fps, 0), self.end - 1e-4)
        return int(f), f - int(f)

    def place(self, n, s):
        i, u = self._mix(s)
        return Vector(self.at[n][i] * (1 - u) + self.at[n][i + 1] * u)

    def turn(self, n, s):
        i, u = self._mix(s)
        return Matrix(self.off[n][i]).to_quaternion().slerp(Matrix(self.off[n][i + 1]).to_quaternion(), u)


class Said:
    """A whole pose, in what can be mixed with another: turns of the trunk, where the hips, ankles and hands are."""

    def __init__(self, q, hips, legs, hands):
        self.q, self.hips, self.legs, self.hands = q, hips, legs, hands

    @classmethod
    def of(cls, b, now):
        q = {n: now[n].to_quaternion() for n in TORSO}
        legs = {}
        for s in (L, R):
            a, k, f = (now[s + n] @ b.head[s + n] for n in ("UpLeg", "Leg", "Foot"))
            legs[s] = (f, now[s + "Foot"].to_quaternion(), bend_of(a, k, f))
        return cls(q, now["Hips"] @ b.head["Hips"], legs, {s: b.hand_of(s, now) for s in (L, R)})

    def mixed(self, other, u, arms=None):
        v = u if arms is None else arms
        q = {n: near(a, other.q[n]).slerp(other.q[n], u) for n, a in self.q.items()}
        legs = {s: (a[0].lerp(c[0], u), near(a[1], c[1]).slerp(c[1], u), a[2].lerp(c[2], u)) for s in (L, R) for a, c in [(self.legs[s], other.legs[s])]}
        return Said(q, self.hips.lerp(other.hips, u), legs, {s: met(self.hands[s], other.hands[s], v) for s in (L, R)})


def near(a, b):
    return a if a.dot(b) >= 0 else -a


def bend_of(a, k, f):
    line = (f - a).normalized()
    out = (k - a) - line * (k - a).dot(line)
    return out.normalized() if out.length > 1e-4 else Vector((0, -1, 0))


def met(a, b, u):
    """Between two holds, both said in the room."""
    qa, qb = a.at.to_quaternion(), b.at.to_quaternion()
    at = Matrix.Translation(a.at.translation.lerp(b.at.translation, u)) @ near(qa, qb).slerp(qb, u).to_matrix().to_4x4()
    return Hold(at, a.pole.normalized().lerp(b.pole.normalized(), u), {n: near(q, b.fingers[n]).slerp(b.fingers[n], u) for n, q in a.fingers.items()})


def built(b, said, warn=None):
    """The bones of a [Said]."""
    q, at = dict(said.q), {"Hips": said.hips.copy()}
    for n in (*SPINE, "neck", "Head"):
        p = b.up[n]
        at[n] = at[p] + q[p] @ (b.head[n] - b.head[p])
    now = {n: rig.solid(at[n], q[n]) @ Matrix.Translation(-b.head[n]) for n in q}
    for s in (R, L) if way() > 0 else (L, R):
        b._arm(s, q, at, now, dict(back=dict(BACK), hands={s: (Track([(0, dict(hold=said.hands[s]))], {}, 1, False), 0)}), warn)
    for s in (L, R):
        ankle, facing, pole = said.legs[s]
        b._ankle = lambda side, f, q, at, a=ankle, t=facing: (a, t, t)
        b._leg(s, q, at, dict(FOOT, kl=pole.x - (.10 if s == L else -.10), ka=-pole.y, ku=pole.z))
        del b._ankle
    for n in b.order:
        if n not in q:
            p = b.up[n]
            q[n] = q[p] @ b.own[n]
            at[n] = at[p] + q[p] @ (b.head[n] - b.head[p])
        now[n] = rig.solid(at[n], q[n]) @ Matrix.Translation(-b.head[n])
    return now


class Raised(Bed):
    """Getting up by a take. [when] says which second of the take each second of the clip is."""

    def __init__(self, b, name, take, when, down, rises):
        super().__init__(b, name, when[-1][0])
        self.take, self.when, self.down, self.rises = take, Track([(t, {"s": s}) for t, s in when], {"s": 0}, when[-1][0], False), down, rises
        self.when_ends, self.time = when[-1][0], None
        whole = getting_in(b, 4.6).ease()
        self.lies = Said.of(b, whole.pose(whole.length))
        self.stood = Said.of(b, b.solve(Act_still(b)))
        self.size = b.stands["Hips"].z / take.at["Hips"][-1][2]
        sat = seated(b)[0]["up"]
        self.seat = b.stands["Hips"] + P(0, -.36, sat + .004)
        lies = take.place("Chest", when[2][1]) - take.place("Hips", when[2][1])
        pillow = Vector((-way(), 0))
        self.aslant = -math.atan2(lies.x * pillow.y - lies.y * pillow.x, lies.xy.dot(pillow)) * -1
        print("SAY", b.who, "lies aslant by", round(math.degrees(self.aslant)), flush=True)
        self.lift = None
        self.plants, self.bares, self.poles = {L: [], R: []}, {}, {}
        self.settle()
        self.bares = {}

    def s(self, t):
        return self.when.at(t)["s"]

    def raw(self, t):
        b, k, s = self.b, self.take, self.s(t)
        # A take may lie aslant: along the bunk to begin with, and its own way by the time they sit.
        y = Quaternion((0, 0, 1), self.aslant * (1 - smooth(*self.pivots, t)))
        q = {n: y @ k.turn(m, s) @ b.turn0[n] for n, m in TORSO.items()}
        # A head comes round more slowly than the take throws it.
        for n in ("neck", "Head"):
            every = [k.turn(TORSO[n], self.s(min(max(t + d * .05, 0), self.when_ends))) for d in range(-5, 6)]
            every = [near(x, every[5]) for x in every]
            mean = sum((Vector((x.w, x.x, x.y, x.z)) * math.exp(-(d / 2.5) ** 2) for d, x in zip(range(-5, 6), every)), Vector((0, 0, 0, 0)))
            q[n] = y @ Quaternion(mean).normalized() @ b.turn0[n]
        mine = lambda w: b.stands["Hips"] + (k.place("Hips", w) - Vector(k.at["Hips"][-1])) * self.size  # noqa: E731
        # Kimodo's bed is not ours: from where each lies, sits and stands to where ours do.
        sat = smooth(*self.rises[:2], t)
        up = smooth(*self.rises[2:], t)
        off = (self.lies.hips - mine(self.s(0))).lerp(self.seat - mine(self.s(self.rises[1])), sat).lerp(Vector(), up)
        hips = mine(s) + off
        if self.lift is not None:
            hips.z += float(np.interp(t, np.arange(len(self.lift)) / FPS, self.lift))
        legs = {}
        for side in (L, R):
            a = hips + q["Hips"] @ (b.head[side + "UpLeg"] - b.head["Hips"])
            at = [y @ k.place(side + n, s) for n in ("Leg", "Shin", "Foot")]
            long = [(b.head[side + y] - b.head[side + x]).length for x, y in (("UpLeg", "Leg"), ("Leg", "Foot"))]
            knee = a + (at[1] - at[0]).normalized() * long[0]
            foot = knee + (at[2] - at[1]).normalized() * long[1]
            facing = y @ k.turn(side + "Foot", s) @ b.turn0[side + "Foot"]
            # Over the bed a boot is never higher than a bent knee would have it: nothing holds it up there.
            over_bed = smooth(.20, .42, foot.y)
            low = SEAT + (.115 if side == sides()[0] else .100)
            foot.z -= over_bed * max(0, foot.z - low) * .9
            # Lying on their side the upper leg is bent at the knee, as anybody's is.
            if side == sides()[0]:
                foot = a + (foot - a) * (1 - .075 * smooth(1.05, 1.45, t) * (1 - smooth(2.0, 2.5, t)))
            # A boot comes down where they will be standing, and stays there.
            on = smooth(*self.down[side], t)
            there, flat, _ = self.stood.legs[side]
            legs[side] = (foot.lerp(there, on), near(facing, flat).slerp(flat, on), bend_of(a, knee, foot))
        hands = {}
        said = Said(q, hips, legs, {s_: b.hangs[s_] for s_ in (L, R)})
        chest = hips.copy()
        for n in SPINE:
            chest = chest + q[b.up[n]] @ (b.head[n] - b.head[b.up[n]])
        for side in (L, R):
            shoulder = chest + q["Spine"] @ (b.head[side + "Arm"] - b.head["Spine"])
            at = [y @ k.place(side + n, s) for n in ("Arm", "ForeArm", "Hand")]
            size = b.hand[side]
            elbow = shoulder + (at[1] - at[0]).normalized() * size["upper"]
            wrist = elbow + (at[2] - at[1]).normalized() * size["lower"]
            turned = y @ k.turn(side + "Hand", s) @ b.turn0[side + "Hand"]
            hold = Hold(Matrix.Translation(wrist) @ (turned.to_matrix() @ size["frame"]).to_4x4(), bend_of(shoulder, elbow, wrist), grip(b, side, "draped").fingers())
            hands[side] = hold
        said.hands = hands
        return said

    def wholly(self, t):
        said = self.raw(t)
        for side in (L, R):
            said.hands[side] = self.planted(side, t, said.hands[side])
        wakes, done = self.wakes, self.done
        said = self.lies.mixed(said, smooth(*wakes[:2], t), smooth(*wakes[2:], t))
        said = said.mixed(self.stood, smooth(*done, t), smooth(done[0] - .25, done[1], t))
        # On their feet they are no higher than both legs reach, and come up to that gently.
        if t > self.rises[1]:
            for side in (L, R):
                hip = lambda w: w.hips + w.q["Hips"] @ (b.head[side + "UpLeg"] - b.head["Hips"])  # noqa: E731, B023
                b = self.b
                most = (self.stood.legs[side][0] - hip(self.stood)).length
                out = hip(said) - said.legs[side][0]
                top = math.sqrt(max(most * most - out.x ** 2 - out.y ** 2, 0))
                over = (out.z - top) / .008
                said.hips.z -= .008 * (math.log1p(math.exp(min(over, 40))) if over < 40 else over) * (1 - smooth(4.75, 5.05, t))
        return said

    pivots = (1.7, 3.1)
    wakes, done = (.15, 1.15, .25, 1.2), (4.4, 5.05)

    def swung(self, side, hold, t, degrees):
        """The same hold with the elbow swung about the line from the shoulder to the wrist."""
        now = self.bare(t)
        line = (hold.at.translation - now[side + "Arm"] @ self.b.head[side + "Arm"]).normalized()
        return hold.but(pole=Matrix.Rotation(math.radians(degrees), 3, line) @ hold.pole.normalized())

    def bare(self, t):
        """The body without its hands put anywhere."""
        f = round(t * FPS)
        if f not in self.bares:
            self.bares[f] = built(self.b, self.raw(t))
        return self.bares[f]

    def cost(self, side, hold, t):
        """What a hold asks of an arm: a folded wrist, a wrung forearm, a reach too far, an elbow in the ribs."""
        said, warn = self.raw(t), []
        said.hands[side] = hold
        now = built(self.b, said, warn)
        w = next(w for w in warn if w[0] == side)
        elbow = now["Spine"].inverted() @ now[side + "ForeArm"] @ self.b.head[side + "ForeArm"]
        inside = max(0, .20 - abs(elbow.x)) * 400 if elbow.y > -.16 else 0
        return (max(0, w[1] - 45) / 3) ** 2 + (max(0, w[2] - 55) / 4) ** 2 + w[3] * 1500 + inside

    def easiest(self, side, makes, times, step=15, after=None):
        """Of the ways a hand could lie ([makes]: each says the hold at a time), the one the arm finds easiest over all
        of [times], with the elbow free to travel, but not to jump. Gives back the hold as it goes with time."""
        best = None
        ways = list(range(-120, 121, step))
        for make in makes:
            costs = [[self.cost(side, self.swung(side, make(t), t, d), t) for d in ways] for t in times]
            if after:
                # And on the way there from the last hold.
                for i, d in enumerate(ways):
                    for u, t in ((.25, 2.03), (.5, 2.1), (.75, 2.17)):
                        costs[0][i] += self.cost(side, met(after(t), self.swung(side, make(t), t, d), u), t)
            # The cheapest way through them all.
            run, back = list(costs[0]), []
            for row in costs[1:]:
                froms = [min(range(len(ways)), key=lambda k, i=i: run[k] + abs(ways[k] - ways[i]) * .5) for i in range(len(ways))]
                back.append(froms)
                run = [run[k] + abs(ways[k] - ways[i]) * .5 + row[i] for i, k in enumerate(froms)]
            end = min(range(len(ways)), key=run.__getitem__)
            total, path = run[end], [end]
            for froms in reversed(back):
                path.append(froms[path[-1]])
            if best is None or total < best[0]:
                best = (total, make, [ways[i] for i in reversed(path)])
        total, make, swings = best
        print("SAY", self.b.who, side, "elbow", swings, "strain", round(total), flush=True)
        swing = Track([(t, {"d": d}) for t, d in zip(times, swings)], {"d": 0}, self.length, False)
        return lambda t: self.swung(side, make(t), t, swing.at(min(max(t, times[0]), times[-1]))["d"])

    def thigh(self, side, times, rest, backs):
        """A hand on its own knee: laid there once, its fingers closed on it, and going where the leg goes."""
        leg = side + "UpLeg"

        def legs(t):
            mine, self.plants = self.plants, {L: [], R: []}
            now = built(self.b, self.wholly(t))[leg]
            self.plants = mine
            return now

        def rides(hold):
            kept, was = {}, legs(rest).inverted()

            def there(t):
                f = round(t * 960)
                if f not in kept:
                    by = legs(f / 960) @ was
                    kept[f] = hold.but(at=by @ hold.at, pole=by.to_3x3() @ hold.pole)
                return kept[f]
            return there

        mine, self.plants = self.plants, {L: [], R: []}
        ways = [rides(on_thigh(self, side, rest, back=back, inward=inward)) for back in backs for inward in (-.1, .2, .5, .8)]
        lap = self.easiest(side, ways, times)
        self.plants = mine
        return lap

    def planted(self, side, t, hold):
        """The hand as the take has it, or where it is put: [plants] is (from, there, until, gone, hold)."""
        mine = self.plants[side]
        for i, (a, b_, c, d, to) in enumerate(mine):
            if t < a or t > d:
                continue
            gone = 0 if i + 1 < len(mine) and mine[i + 1][0] < d else smooth(c, d, t)
            hold = met(hold, to(t) if callable(to) else to, smooth(a, b_, t) * (1 - gone))
            if 0 < smooth(a, b_, t) < 1 and i:
                # Lifted over, not dragged.
                u = smooth(a, b_, t)
                hold = hold.but(at=Matrix.Translation((0, 0, .05 * math.sin(math.pi * u))) @ hold.at)
        return hold

    def settle(self):
        """Lays them on the mattress: the hips up or down until what is over the bed just sinks in."""
        b = self.b
        n = round(self.length * FPS) + 1
        under = np.isin(b.main, [i for m, i in b.col.items() if m in ("Hips", *SPINE) or m.endswith("UpLeg")])
        self.lift = np.zeros(n)
        for _ in range(3):
            want = np.zeros(n)
            for i in range(0, n, 3):
                t = i / FPS
                p = b.skin_at(built(b, self.wholly(t)), under)
                p = p[(p[:, 1] > BED - .40)]
                if len(p) > 60:
                    want[i:i + 3] = SEAT - .010 - np.percentile(p[:, 2], 1.0)
            ease = np.array([1 - smooth(self.rises[2] - .1, self.rises[2] + .3, i / FPS) for i in range(n)])
            want = np.clip(want, -.25, .25) * ease
            wide = np.exp(-(np.arange(-9, 10) / 4.0) ** 2)
            self.lift += np.convolve(np.pad(want, 9, mode="edge"), wide / wide.sum(), "valid")
        print("SAY", b.who, "laid on the bed by", np.round(self.lift[::8], 3), flush=True)

    def steady(self, wide=3.5):
        """Lets no elbow flip between two holds: how far each has swung round the line from shoulder to wrist is
        followed through the whole move, and eased."""
        b, n = self.b, round(self.length * FPS) + 1
        every = [built(b, self.wholly(i / FPS)) for i in range(n)]
        for side in (L, R):
            refs, swung, line, ref = [], [], None, None
            for now in every:
                a, k, f = (now[side + m] @ b.head[side + m] for m in ("Arm", "ForeArm", "Hand"))
                new, out = (f - a).normalized(), bend_of(a, k, f)
                ref = out if line is None else line.rotation_difference(new) @ ref
                ref = (ref - new * ref.dot(new)).normalized()
                line = new
                refs.append((ref.copy(), new))
                swung.append(math.atan2(new.dot(ref.cross(out)), ref.dot(out)))
            swung = np.unwrap(swung)
            far = round(wide * 3)
            bell = np.exp(-(np.arange(-far, far + 1) / wide) ** 2 / 2)
            eased = np.convolve(np.pad(swung, far, mode="edge"), bell / bell.sum(), "valid")
            print("SAY", b.who, side, "elbow swings", np.round(np.degrees(eased[::6])), "most in a frame", round(float(np.degrees(np.abs(np.diff(eased)).max())), 1), flush=True)
            self.poles[side] = [Matrix.Rotation(float(x), 3, new) @ ref for x, (ref, new) in zip(eased, refs)]

    def pace(self, points):
        """The same move at another pace: [points] are (second of the clip, second of the move)."""
        x, y = (np.array(v, float) for v in zip(*points))
        h, d = np.diff(x), np.diff(y) / np.diff(x)
        m = np.zeros(len(x))
        for i in range(1, len(x) - 1):
            a, b = 2 * h[i] + h[i - 1], h[i] + 2 * h[i - 1]
            m[i] = (a + b) / (a / d[i - 1] + b / d[i])
        m[0], m[-1] = d[0], d[-1]

        def at(t):
            i = int(np.clip(np.searchsorted(x, t, "right") - 1, 0, len(h) - 1))
            u = min(max((t - x[i]) / h[i], 0), 1)
            return float(y[i] * (1 + 2 * u) * (1 - u) ** 2 + m[i] * h[i] * u * (1 - u) ** 2 + y[i + 1] * u * u * (3 - 2 * u) + m[i + 1] * h[i] * u * u * (u - 1))
        self.time, self.length = at, points[-1][0]

    def pose(self, t, warn=None):
        t = self.time(t) if self.time else t
        said = self.wholly(t)
        for side, poles in self.poles.items():
            i = min(max(t * FPS, 0), len(poles) - 1)
            j = int(i)
            pole = poles[j].lerp(poles[min(j + 1, len(poles) - 1)], i - j)
            said.hands[side] = said.hands[side].but(pole=pole)
        return built(self.b, said, warn)

    def ease(self, most=70):
        return self


def Act_still(b):
    """Standing as they stand, as the solver is told it."""
    still = {s: (Track([(0, dict(hold=b.hangs[s]))], {}, 1, False), 0) for s in (L, R)}
    return dict(body=dict(rig.BODY), back=dict(BACK), head=dict(rig.HEAD), feet={L: dict(FOOT), R: dict(FOOT)}, hands=still, first=(L, R))


@clip("bram")
def Sleep_Up_Kimodo(b):
    take = Take(os.environ.get("WATCH_TAKE", TAKE), way() > 0)
    when = [(0, 1.25), (.6, 1.6), (1.9, 2.95), (3.15, 4.08), (4.1, 5.35), (5.05, 6.35)]
    a = Raised(b, "Sleep_Up_Kimodo", take, when, {R: (2.35, 3.15), L: (2.6, 3.2)}, (1.5, 3.2, 3.9, 4.7))
    a.carried = lambda share: carried(1 - share)
    a.drapes = None
    l, r = sides()
    # Propped on the elbow with the forearm along the mattress, then up off that hand set by the edge. Which way
    # the fingers point is left to the arm.
    def lying(x, y, among, tilts=(0,)):
        for d in among:
            for tilt in tilts:
                # Tilted, the heel of the hand is down and the knuckles a little up, the fingers curling to the cloth.
                c, up = math.cos(math.radians(tilt)), math.sin(math.radians(tilt))
                along = Vector((math.cos(math.radians(d)), math.sin(math.radians(d)), 0))
                hold = a.palm(r, over((x, y, SEAT + .010 + .03 * up)), over((*(along * c).xy, up)), over((*(along * up).xy, -c)), over((-.6, -.6, -.1)), grip(b, r, "draped" if tilt else "flat"))
                yield lambda t, hold=hold: hold
    first = a.easiest(r, [h for y in (-.37, -.41) for h in lying(-.06, y, range(0, 61, 15), (7,))], (1.4, 1.7, 2.0))
    then = a.easiest(r, [h for x in (-.64, -.56, -.48, -.40) for y in (-.38, -.44) for h in lying(x, y, range(15, 196, 20), (7,))], (2.3, 2.6, 2.9), step=20, after=first)
    laps = {s: a.thigh(s, (3.3, 3.6, 3.9, 4.2), 3.6, backs) for s, backs in ((l, (.06, .10)), (r, (.02, .05)))}
    a.plants[r] = [(1.05, 1.5, 1.9, 2.3, first), (1.9, 2.3, 2.8, 3.35, then), (2.75, 3.35, 4.2, 4.85, laps[r])]
    a.plants[l] = [(2.6, 3.2, 4.15, 4.85, laps[l])]
    a.steady()
    # He doesn't lie waiting on his side, and he is a heavy old man to get upright.
    a.pace([(0, 0), (1.3, 1.3), (1.52, 1.88), (2.05, 2.35), (2.8, 3.05), (3.2, 3.4), (3.95, 4.05), (4.35, 4.25), (5.0, 4.68), (5.45, 5.05)])
    if "WATCH_SAY" in os.environ:
        was = None
        for f in range(round(a.length * FPS) + 1):
            warn = []
            now = a.pose(f / FPS, warn)
            at = {n: now[n] @ b.head[n] for n in ("LeftFoot", "RightFoot", "LeftHand", "RightHand", "Hips", "Head", "LeftForeArm", "RightForeArm")}
            if was and f % 3 == 0:
                print("SAY %.2f" % (f / FPS), "boots %.2f %.2f" % (at["LeftFoot"].z, at["RightFoot"].z), "m/s", " ".join("%s %.1f" % (n.replace("Left", "L").replace("Right", "R"), (at[n] - was[n]).length * FPS) for n in at),
                      "| wrist, roll", " ".join("%s %d %d" % (w[0][0], w[1], w[2]) for w in sorted(warn)), flush=True)
            was = at
            if f % 6 == 0:
                skin = b.skin_at(now)
                under = [round(float(np.percentile(skin[np.isin(b.main, [i for n, i in b.col.items() if n in (side + "Foot", side + "ToeBase")]), 2], 1)) - SEAT, 3) for side in (L, R)]
                print("SAY under the boots %.2f" % (f / FPS), *under, flush=True)
                print("SAY sunk %.2f body %.3f arm %.3f board %d" % (f / FPS, *sunk(b, now)), flush=True)
        whole = getting_in(b, 4.6).ease()
        print("SAY sitting before, board", sunk(b, whole.pose(1.4))[2], "asleep", sunk(b, whole.pose(4.6)), flush=True)
    return room(a)


def sunk(b, now):
    """How deep the skin goes into the mattress and into the board along the front of the bunk."""
    p = b.skin_at(now)
    arm = np.isin(b.main, [i for n, i in b.col.items() if any(w in n for w in ("Arm", "Hand", "Thumb", *rig.FINGERS))])
    bed = (p[:, 1] > BED - .42) & (np.abs(p[:, 0]) < .97)
    board = (np.abs(p[:, 1] - (BED - .48)) < .0175) & (p[:, 2] < .48) & (p[:, 2] > .04) & (np.abs(p[:, 0]) < .97)
    deep = lambda w: max(0.0, float(SEAT - np.percentile(p[w, 2], .5))) if w.sum() > 20 else 0.0  # noqa: E731
    return deep(bed & ~arm), deep(bed & arm), int(board.sum())
