"""Commander Sarr's walk, her cap, and the peg it hangs on (watch_clips.py).

Her walk and her standing are the ones everybody has, as the game really plays them on her
(watch_dump.gd), with only the arms done again: her hands carried clear of her coat's skirts, and her cap
under her right arm, its open side to her ribs, its peak ahead, and her fingers round the front of it.
"""

import json
import math

import bpy
from mathutils import Matrix, Vector
from mathutils.kdtree import KDTree

import watch_rig as rig
from watch_act import Act, mark
from watch_hands import ART, L, R, clip, grip, side, with_the
from watch_rig import FINGERS, FPS, Grip, P

CAP = ART + "tripo/watch_cap/model.glb"
# The peg in the house, from where she stands to it, and how the cap lies on it.
PEG, LEANS = (0, .45, 1.382), .611
# How much bigger it is than it was modelled, here and on the peg (OfficersCap.SIZE).
SIZE = 1.12
# How much further out she carries each hand when she walks.
WIDER = .058
KEPT = {}


class Over(Act):
    """A clip the game already has, with other arms."""

    def __init__(self, body, name, was, arms):
        with open(body.moves, encoding="utf-8") as handle:
            said = json.load(handle)[was]
        self.had = [body.heard(f) for f in said]
        super().__init__(body, name, (len(said) - 1) / FPS, True)
        self.arms = arms

    def pose(self, t, warn=None):
        now = self.had[min(len(self.had) - 1, round(t * FPS))]
        holds = {}
        for s, arm in self.arms.items():
            hold = arm(now, t)
            if hold.goes != "world":
                m = now[rig.GOES[hold.goes]]
                hold = hold.but(at=m @ hold.at, pole=m.to_3x3() @ hold.pole, goes="world")
            holds[s] = hold
        out = self.b.rearm(now, holds, warn)
        for s in (L, R):
            if s not in holds and warn is not None:
                warn.append((s, 0, 0, 0))
        return out


def cap_points():
    """The cap's own skin, in its own space with Y up."""
    if "cap" not in KEPT:
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=CAP)
        new = [o for o in bpy.data.objects if o not in before]
        spots = [o.matrix_world @ v.co * SIZE for o in new if o.type == "MESH" for v in o.data.vertices]
        tree = KDTree(len(spots))
        for i, p in enumerate(spots):
            tree.insert((p.x, p.z, -p.y), i)
        tree.balance()
        for o in new:
            bpy.data.objects.remove(o)
        KEPT["cap"] = tree
    return KEPT["cap"]


def under_arm(a):
    """Her right hand, and the cap in it, as she stands: (hold, cap's mark)."""
    b = a.b
    if "arm" not in KEPT:
        # Upright at her hip, dipped forward so that its badge, its cord and its peak are what is seen of it,
        # her forearm round behind it and her hand under the peak.
        cap = mark((-.232, .158, 1.056), (-.10, .30, .95), (.16, 1, -.30))
        g = Grip(b, R)
        hold = a.wrist(R, (-.300, .166, .994), (.66, .74, .12), (-.10, -.12, 1), (-.95, -1, -.25))
        into = cap.inverted() @ hold.at
        tree = cap_points()

        def cloth(x, y, p):
            return tree.find(into @ Vector((x, y, p)))[2]
        # The peak lies along the fingers, which come up a little round its edge; the thumb is beside it.
        g.loosely(Index=(1, 5, 4, 2), Middle=(2, 10, 8), Ring=(5, 17, 12), Little=(10, 22, 14, -3))
        g.thumb((.058, g.long * .80, g.thick - .002), cloth)
        g.holds = hold.at.inverted() @ cap
        hold.fingers = g.fingers()
        KEPT["arm"] = (with_the(b, hold, "chest"), cap, g)
        print("SAY cap fingers", g.said, g.told, flush=True)
    return KEPT["arm"]


def wider(b, s, more=0.0):
    """That hand as the walk has it, carried further out."""
    def arm(now, t):
        hold = b.hand_of(s, now)
        k = 1 if s == L else -1
        return hold.but(at=Matrix.Translation(P(k * (WIDER + more), 0, .004)) @ hold.at)
    return arm


def capped(a):
    hold, _, g = under_arm(a)
    a.arms[R] = lambda now, t: hold
    a.holds(CAP, R, g, size=SIZE)
    return a


@clip("sarr")
def Walk(b):
    return Over(b, "Walk", "Walk", {s: wider(b, s) for s in (L, R)})


@clip("sarr")
def Walk_Cap(b):
    return capped(Over(b, "Walk_Cap", "Walk", {L: wider(b, L, .018)}))


@clip("sarr")
def Idle_Cap(b):
    return capped(Over(b, "Idle_Cap", "Idle", {}))


def _hanging(b, name):
    """Across to her left hand by its peak, up to the peg, on it, and let go."""
    a = Act(b, name, 3.2)
    arm, cap, g = under_arm(a)
    up, ahead = math.cos(LEANS), math.sin(LEANS)
    hung = mark(PEG, (0, -ahead, up), (0, -up, -ahead))
    # Her left hand has it by the peak, as you would hang a cap: the fingers under it, the thumb on top.
    h = Grip(b, L)
    held = b.idle["Spine"] @ arm.at
    lies = (held @ g.holds).translation
    mine = (cap.inverted() @ held).translation

    def left_on(round_, lifts, slants):
        """Where the left hand is on the cap: [round_] from the middle of the peak towards the cap's own right,
        the fingers going in under it, [lifts] up and [slants] from straight in."""
        q, e, w = (math.radians(v) for v in (round_, lifts, slants))
        out = Vector((-math.sin(q), 0, math.cos(q)))
        along_ = Vector((0, 1, 0)).cross(out)
        level = -out * math.cos(w) + along_ * math.sin(w)
        fingers = level * math.cos(e) + Vector((0, 1, 0)) * math.sin(e)
        palm = Vector((0, 1, 0)) * math.cos(e) - level * math.sin(e)
        x_ = fingers.cross(-palm).normalized()
        turned = Matrix((x_, fingers, x_.cross(fingers))).transposed()
        on = (out * .122 + Vector((0, .027, 0))) * SIZE
        return Matrix.Translation(on - turned @ Vector((0, h.long * 1.16, -(h.thick + .007)))) @ turned.to_4x4()

    def offered(yaw, tip, roll, place):
        """The cap brought round in front of her in her right hand."""
        m = Matrix.Rotation(math.radians(yaw), 4, "Z") @ Matrix.Rotation(math.radians(tip), 4, "X") @ Matrix.Rotation(math.radians(roll), 4, "Y")
        return Matrix.Translation(P(*place)) @ m @ Matrix.Translation(-lies) @ held

    if "best" not in KEPT:
        # Of all the ways there are, the one that suits both her wrists, as she takes it and as she hangs it.
        trial, best = Act(b, "trial", 1), None

        def strains(right_, left_):
            trial.keys[L], trial.keys[R] = [(0, dict(hold=left_))], [(0, dict(hold=right_))]
            trial.made = None
            warn = []
            trial.pose(0, warn)
            return {w[0]: w[1] + .3 * max(0, w[2] - 70) + w[3] * 2500 for w in warn}
        poles = ((.5, -.5, -1), (.8, -.4, -1), (.9, -.2, -.6))
        rests = ((-.9, -.7, -.4), (-.8, -.5, -1), (-1, -.2, -.3))
        offers = []
        for yaw, tip, roll in ((y, x, r) for y in range(-30, 151, 30) for x in (-35, -15, 0, 15, 35) for r in (-30, 0, 30)):
            for place in ((l, d, u) for l in (-.08, .0, .07) for d in (.25, .33) for u in (1.06, 1.15, 1.24)):
                at = offered(yaw, tip, roll, place)
                for w in rests:
                    hard = strains(rig.Hold(at, P(*w), {}), b.hangs[L])[R]
                    if hard < 70:
                        offers.append((hard, yaw, tip, roll, place, w))
        offers = sorted(offers, key=lambda o: o[0])
        # A spread of them, not forty of a kind.
        offers = offers[::max(1, len(offers) // 220)]
        hangs = []
        for on_ in ((k, e, w) for k in (10, 30, 50, 70, 90) for e in (32, 46) for w in (-50, -25, 0, 25, 50)):
            on = left_on(*on_)
            if (on.translation - mine).length > .11:
                hangs.append(min((strains(arm, rig.Hold(hung @ on, P(*q), {}))[L], q) for q in poles) + (on_,))
        for hard, q_hangs, on_ in sorted(hangs)[:24]:
            on = left_on(*on_)
            for r, yaw, tip, roll, place, w in offers:
                at = offered(yaw, tip, roll, place)
                for q in poles:
                    s = strains(rig.Hold(at, P(*w), {}), rig.Hold(at @ g.holds @ on, P(*q), {}))
                    worst = max(s[L], s[R], hard) + .2 * (s[L] + s[R] + hard)
                    if best is None or worst < best[0]:
                        best = (worst, on_, (yaw, tip, roll), place, q, q_hangs, w, s, hard)
        KEPT["best"] = best
        print("SAY cap passed", best, flush=True)
    _, on_, way, place, q_take, q_hang, q_rest = KEPT["best"][:7]
    skew = on_[0]
    hand_on_cap = left_on(*on_)
    h.holds = hand_on_cap.inverted()
    tree = cap_points()

    def side_of(x, y, p):
        return tree.find(hand_on_cap @ Vector((x, y, -p)))[2]
    # Its fingers up under the peak and inside the band, closed on them, and the thumb laid over the top.
    h.wrap(side_of, start=(0, 8, 5), most=(20, 38, 24), spread=dict(Index=-5, Ring=4, Little=9))
    h.thumb((.024, h.long * 1.16, h.thick + .024), side_of)
    print("SAY cap left", h.said, h.told, flush=True)
    offer = rig.Hold(offered(*way, place), P(*q_rest), arm.fingers)
    arm.eased = offer.eased = True
    cap = offer.at @ g.holds
    half = cap.to_quaternion().slerp(hung.to_quaternion(), .5).to_matrix().to_4x4()
    most = cap.to_quaternion().slerp(hung.to_quaternion(), .9).to_matrix().to_4x4()
    ready, lifted = Matrix.Translation(P(.0, .38, 1.25)) @ half, Matrix.Translation(P(.0, .40, 1.42)) @ most
    mean = tuple((m + n) / 2 for m, n in zip(q_take, q_hang))

    def left(where, pole):
        return rig.Hold(where @ hand_on_cap, P(*pole), h.fingers())
    a.took, a.hangs = .84, 1.82
    a.hand(R, 0, arm).hand(R, .08, arm).hand(R, a.took - .1, offer)
    a.hand(L, 0, a.start(L)).hand(L, .04, a.start(L))
    a.hand(L, .58, left(Matrix.Translation(P(.07, -.02, -.05)) @ cap, q_take)).hand(L, a.took, left(cap, q_take))
    a.hand(L, 1.20, left(ready, mean)).hand(L, 1.58, left(lifted, q_hang)).hand(L, a.hangs, left(hung, q_hang))
    off = left(Matrix.Translation(P(.03, -.07, -.05)) @ hung, q_hang)
    off.fingers = grip(b, L, "draped").fingers()
    a.hand(L, a.hangs + .1, left(hung, q_hang)).hand(L, a.hangs + .38, off).hand(L, 2.85, a.start(L))
    a.hand(R, a.took + .05, offer).hand(R, a.took + .50, a.wrist(R, (-.30, .10, .95), (.15, .45, -.85), (.9, -.2, .1), (-.7, -1, 0), grip(b, R, "draped"))).hand(R, 1.75, a.start(R))
    a.head(.1).head(.55, nod=17, yaw=-6).head(.95, nod=8, yaw=-8).head(1.35, nod=0, yaw=0).head(1.75, nod=-3, yaw=0).head(2.2, nod=-3).head(2.9, nod=0)
    a.back(.1).back(.65, turn=-2, bend=5).back(1.2, turn=-2, bend=2).back(1.75, turn=-4, bend=2).back(2.2, turn=-3, bend=1).back(3.0, turn=0, bend=0)
    a.body(.6).body(1.75, ahead=.03, pitch=2).body(2.2, ahead=.025, pitch=2).body(3.0, ahead=0, pitch=0)
    a.hung = hung
    a.holds(CAP, R, g, until=a.took, size=SIZE).holds(CAP, L, h, since=a.took + .001, until=a.hangs, size=SIZE)
    a.stage.append((CAP, hung)) if name == "peg" else None
    a.stage.append(("box", (.6, .04, .1), (0, PEG[1] + .18, 1.45), (.6, .5, .4, 1)))
    return a


@clip("sarr")
def Cap_Hang(b):
    return _hanging(b, "Cap_Hang")


@clip("sarr")
def Cap_Take(b):
    """The other way about, a little quicker off the peg."""
    was = _hanging(b, "Cap_Take")
    a = Act(b, "Cap_Take", 2.9)
    share = was.length / a.length
    a.pose = lambda t, warn=None: was.pose(max(0, was.length - t * share), warn)
    for h in was.held:
        a.held.append(dict(h, since=(was.length - h["until"]) / share if h["until"] < 99 else -1, until=(was.length - h["since"]) / share if h["since"] > 0 else 1e9))
    a.stage = was.stage
    return a
