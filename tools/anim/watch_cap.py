"""Commander Sarr's walk, her cap, and the peg it hangs on (watch_clips.py).

Her walk and her standing are the ones everybody has, as the game really plays them on her
(watch_dump.gd), with only the arms done again: her hands carried clear of her coat's skirts, and her cap
under her right arm, its open side to her ribs, its peak ahead, and her fingers round the front of it.
"""

import json
import math

import bpy
from mathutils import Euler, Matrix, Quaternion, Vector
from mathutils.bvhtree import BVHTree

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


class Skin:
    """The cap's own skin, in its own space with Y up."""

    def __init__(self):
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=CAP)
        new = [o for o in bpy.data.objects if o not in before]
        spots, faces = [], []
        for o in new:
            # Anything a metre across is a marker that came with the file.
            if o.type == "MESH" and max((v.co.length for v in o.data.vertices), default=9) < .5:
                first = len(spots)
                for v in o.data.vertices:
                    p = o.matrix_world @ v.co * SIZE
                    spots.append((p.x, p.z, -p.y))
                faces += [[first + i for i in f.vertices] for f in o.data.polygons]
        self.tree = BVHTree.FromPolygons(spots, faces)
        for o in new:
            bpy.data.objects.remove(o)

    def find(self, p):
        """(nearest place, which face, how far)."""
        at, _, face, far = self.tree.find_nearest(p)
        return at, face, far


def cap_points():
    if "cap" not in KEPT:
        KEPT["cap"] = Skin()
    return KEPT["cap"]


# The peak's own section, measured off the model: how far round from its middle (degrees), its rim and where it meets
# the band (out from the cap's middle, and up), in metres at the size it is worn.
PEAK = ((0, .162, .022, .129, .084), (15, .157, .023, .126, .080), (30, .141, .026, .121, .075), (45, .125, .032, .115, .070), (60, .108, .044, .106, .066))
HALF = .0035
# How far along the hand the rim sits, a share of the way from the wrist to the knuckles.
SEAT = .90
# Where her left hand has the peak: how far round from the front, and how far across it the hand slants.
LEFT_ON = (30, 0)
# How far (degrees) the palm is tipped off the leather, for the fingers to close on it.
TIPS = 20
# Where the cap is as it goes from hand to hand, before her with its hollow away from her. Of some eighty
# thousand ways tried, the one easiest on both her wrists that turns the cap least on its way to the peg.
PASSED = Matrix(((-.0369, -.2352, .9713, -.0683), (-.2989, .9300, .2138, -.3543), (-.9536, -.2824, -.1046, 1.115), (0, 0, 0, 1)))


# How she has it at her hip.
HIP = dict(round=62, fingers=(.60, .79, .08), palm=(-.10, -.12, 1), web=.044, along=.84)


def section(round_):
    """The peak at so many degrees round: (rim, band), each (out, up)."""
    q = min(59.9, abs(round_))
    i = int(q // 15)
    u = q / 15 - i
    rim_out, rim_up, band_out, band_up = (m + (n - m) * u for m, n in zip(PEAK[i][1:], PEAK[i + 1][1:]))
    return Vector((rim_out, rim_up)), Vector((band_out, band_up))


def off_peak(v):
    """How far a place in the cap's own space is from the middle of the peak's leather (or of the band over it):
    less than nothing inside the cap, more outside it."""
    rim, band = section(math.degrees(math.atan2(-v.x, v.z)))
    p, best = Vector((math.hypot(v.x, v.z), v.y)), None
    for a, c in ((rim, band), (band, band + Vector((0, .03)))):
        way = c - a
        u = min(1, max(0, (p - a).dot(way) / way.dot(way)))
        d = p - a - way * u
        s = d.length * (1 if d.dot(Vector((way.y, -way.x))) >= 0 else -1)
        if best is None or abs(s) < abs(best):
            best = s
    return best


def thumb_over(g, on, k):
    """Lays the thumb's pad on the outside of the peak, pressing on it, none of the thumb through it."""
    b, names = g.body, g.names("Thumb")
    line = (b.tail[names[0]] - b.head[names[0]]).normalized()
    flex = line.cross(g.way(-.62, 0, .78)).normalized()
    swing, lift = g.frame.col[0].cross(g.palm), g.frame.col[0].cross(g.frame.col[1])
    others = [(a, e, b.flesh[n]) for f in g.turns for (a, e, _), n in zip(g.chain(f, g.turns[f]), g.names(f))]

    def turns(v):
        return [Quaternion(lift, math.radians(v[2])) @ Quaternion(swing, math.radians(v[0])) @ Quaternion(flex, math.radians(v[1])),
                Quaternion(flex, math.radians(v[3])), Quaternion(flex, math.radians(v[4]))]

    def placed(v):
        x, y, p = g.local(v)
        return on @ Vector((x, y, p * k))

    thick = b.flesh[names[2]] * .92 + HALF

    def tip(t):
        a, e, _ = g.chain("Thumb", t)[2]
        return placed(a.lerp(e, .6)), placed(e)

    def cost(v):
        t = turns(v)
        pad, out = g.pad("Thumb", t, .55)
        at, end = tip(t)
        # Its flesh on the leather, its end a little nearer, and its pad turned that way as far as it goes.
        total = ((off_peak(at) - thick) * 1000) ** 2 * 3 + ((off_peak(end) - thick * .9) * 1000) ** 2
        total += 25 * (1 + out.dot(g.palm))
        deep = in_from_rim(at) * 1000
        total += (max(0, 16 - deep) ** 2 + max(0, deep - 44) ** 2)
        for (a, e, _), n in zip(g.chain("Thumb", t), names):
            for u in (.35, .7, 1.0):
                p = a.lerp(e, u)
                if n != names[0]:
                    # The soft root of it gives where the rim presses in.
                    give = .4 if n == names[1] else .85
                    q = placed(p)
                    if in_from_rim(q) > 0:
                        total += (max(0, b.flesh[n] * give + HALF - off_peak(q)) * 1000) ** 2 * 2
                for oa, oe, r in others:
                    ab = oe - oa
                    w = min(1, max(0, (p - oa).dot(ab) / ab.dot(ab)))
                    total += (max(0, (b.flesh[n] + r) * .86 - (p - oa - ab * w).length) * 1000) ** 2
        total += sum(max(0, lo - x, x - hi) ** 2 * 3 for x, lo, hi in zip(v, (-15, -25, -28, -12, -18), (58, 34, 28, 55, 62)))
        return total + .006 * sum(x * x for x in v)
    now, v = min(g.descend(cost, s, 12.0, .5) for s in ((25, 5, 0, 15, 15), (45, 0, 0, 25, 30), (0, 0, 10, 10, 10), (50, 15, -10, 5, 5), (10, -15, 20, 30, 30)))
    g.turns["Thumb"] = turns(v)
    at, _ = tip(g.turns["Thumb"])
    g.told = dict(thumb=[round(x) for x in v], cost=round(now, 1), gap=round((off_peak(at) - thick) * 1000, 1), deep=round(in_from_rim(at) * 1000))


def in_from_rim(v):
    """How far in from the peak's rim that place is, measured up the peak: less than nothing if it is off it."""
    rim, band = section(math.degrees(math.atan2(-v.x, v.z)))
    return (Vector((math.hypot(v.x, v.z), v.y)) - rim).dot((band - rim).normalized())


def pressing(g, on, k, f):
    """Whether the end of that finger is on the underside of the peak."""
    at, end, _ = g.chain(f, g.turns[f])[2]
    for u in (.3, .6, .9):
        x, y, p = g.local(at.lerp(end, u))
        v = on @ Vector((x, y, p * k))
        rim, band = section(math.degrees(math.atan2(-v.x, v.z)))
        if (band - rim).length > .015 and in_from_rim(v) > .004 and -off_peak(v) - HALF - g.body.flesh[g.names(f)[2]] < .005:
            return True
    return False


def on_peak(b, s, round_, slants):
    """A hand with the peak's rim seated in the web of its thumb, [round_] from the peak's middle towards the cap's
    own right: the fingers closed up under it, [slants] from straight in, and the thumb over the top.
    (where the hand is on the cap, the grip)."""
    if ("on", s, round_, slants) in KEPT:
        return KEPT["on", s, round_, slants]
    g, k = Grip(b, s), 1 if s == R else -1
    q, w = math.radians(round_), math.radians(slants) * -k
    rim, band = section(round_)
    out, up = Vector((-math.sin(q), 0, math.cos(q))), Vector((0, 1, 0))
    in_ = (out * (band.x - rim.x) + up * (band.y - rim.y)).normalized()
    palm = (out - in_ * out.dot(in_)).normalized()
    fingers = in_ * math.cos(w) + palm.cross(in_) * math.sin(w)
    across = fingers.cross(palm * k)
    first = Matrix((across, fingers, across.cross(fingers))).transposed()
    web = Vector((.036, g.long * SEAT, k * (g.thick + HALF)))
    spot = out * rim.x + up * rim.y
    flesh = b.flesh

    def put(v):
        """[v]: off the leather (mm), and turned (degrees) about the hand's width and its length."""
        turned = first @ Matrix.Rotation(math.radians(v[1]), 3, "X") @ Matrix.Rotation(math.radians(v[2]), 3, "Y")
        return Matrix.Translation(spot - palm * v[0] * .001 - turned @ web) @ turned.to_4x4()
    spots = []
    for f in FINGERS:
        line = g.chain(f, g.bends(f, (4, 8, 5)))
        for (at, end, _), n in zip(line, g.names(f)):
            spots += [(Vector(g.local(at.lerp(end, u))) * 1, flesh[n]) for u in (.15, .6, 1)]
    spots = [(Vector((v.x, v.y, v.z * k)), r) for v, r in spots]

    def cost(v):
        on, total = put(v), .25 * v[0] ** 2 + .02 * (v[1] ** 2 + v[2] ** 2)
        for at, r in spots:
            gap = -off_peak(on @ at) - HALF - r
            total += (gap * 1000) ** 2 * (4 if gap < 0 else .15)
        return total
    _, v = Grip.descend(cost, (4, 0, 0), 6.0, .3)
    on = put(v)
    # Tipped back about the web, so that the fingers have to close on the leather, not lie along it.
    at = Matrix.Translation(web)
    on = on @ at @ Matrix.Rotation(math.radians(-k * TIPS), 4, "X") @ at.inverted()

    def under(x, y, p):
        return -off_peak(on @ Vector((x, y, p * k))) - HALF
    # Each finger curls as one until some part of it meets the leather.
    for f, aside in zip(FINGERS, (-3, 0, 3, 7)):
        for curl in range(0, 101, 2):
            have = [lo + (hi - lo) * curl / 100 for lo, hi in ((3, 46), (8, 62), (5, 38))]
            line = g.chain(f, g.bends(f, have, aside))
            if min(under(*g.local(at.lerp(end, u))) - flesh[n] for (at, end, _), n in zip(line, g.names(f)) for u in (.4, .7, 1)) <= 0:
                break
        g.turns[f], g.said[f] = g.bends(f, have, aside), [round(v) for v in have]
    thumb_over(g, on, k)
    g.told["under"] = [f for f in FINGERS if pressing(g, on, k, f)]
    g.holds = on.inverted()
    KEPT["on", s, round_, slants] = on, g
    return on, g


def under_arm(a):
    """Her right hand, and the cap in it, as she stands: (hold, cap's mark)."""
    b = a.b
    if "arm" not in KEPT:
        # Upright at her hip, dipped forward so that its badge, its cord and its peak are what is seen of it,
        # her forearm round behind it and her hand under the peak.
        cap = mark((-.232, .158, 1.056), (-.10, .30, .95), (.16, 1, -.30))
        # Its rim, where the peak ends on her side, sits in the web of her thumb: her fingers are curled up into the
        # hollow of it and her thumb is up the outside.
        g, round_ = Grip(b, R), HIP["round"]
        rim, band = section(round_)
        way = Vector((-math.sin(math.radians(round_)), 0, math.cos(math.radians(round_))))
        seat = cap @ (way * rim.x + Vector((0, rim.y, 0)))
        hold = a.wrist(R, (0, 0, 0), HIP["fingers"], HIP["palm"], (-.95, -1, -.25))
        web = Vector((HIP["web"], g.long * HIP["along"], g.thick + .001))
        hold.at = Matrix.Translation(seat - hold.at.to_3x3() @ web) @ hold.at.to_3x3().to_4x4()
        into = cap.inverted() @ hold.at
        tree = cap_points()

        def cloth(x, y, p):
            return tree.find(into @ Vector((x, y, p)))[2]
        for f, aside, least in zip(FINGERS, (0, 0, 2, 3), ((22, 30, 18), (26, 36, 22), (30, 40, 24), (34, 42, 24))):
            for curl in range(0, 41, 2):
                have = [v + curl for v in least]
                line = g.chain(f, g.bends(f, have, aside))
                if min(cloth(*g.local(at.lerp(end, u))) - b.flesh[n] for (at, end, _), n in zip(line, g.names(f)) for u in (.5, 1)) <= .001:
                    break
            g.turns[f], g.said[f] = g.bends(f, have, aside), [round(v) for v in have]
        up = rim + (band - rim).normalized() * .020
        goal = into.inverted() @ (way * (up.x + HALF) + Vector((0, up.y, 0)))
        face = into.to_3x3().inverted() @ -way
        g.thumb(tuple(goal), cloth, tuple(face))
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
    # Her left hand has it by the peak, the rim in the web of it: the thumb over it, the fingers under.
    hand_on_cap, h = on_peak(b, L, *LEFT_ON)
    print("SAY cap left", h.said, h.told, flush=True)
    offer = rig.Hold(PASSED @ g.holds.inverted(), P(-1, -.2, -.3), arm.fingers)
    arm.eased = offer.eased = True
    cap, q_take, q_hang = PASSED, (1, .2, -.2), (.5, -.1, -1)

    def between(u):
        where = cap.translation.lerp(hung.translation, u) + Vector((0, -.05 * math.sin(math.pi * u), 0))
        # Turned a little over on the way, which keeps her wrist straight.
        over = Euler([math.radians(v * math.sin(math.pi * u)) for v in (-14, -6, -11)]).to_quaternion()
        return Matrix.LocRotScale(where, cap.to_quaternion().slerp(hung.to_quaternion(), u) @ over, None)

    # Out from her side first, and only then round, or the crown goes through her coat.
    hip = b.idle["Spine"] @ arm.at @ g.holds
    out = Matrix.LocRotScale(hip.translation.lerp(cap.translation, .5) + Vector((-.03, -.13, .02)), hip.to_quaternion().slerp(cap.to_quaternion(), .22), None)
    clear = rig.Hold(out @ g.holds.inverted(), P(-.95, -.45, -.35), arm.fingers)
    clear.eased = True

    def left(where, pole):
        return rig.Hold(where @ hand_on_cap, P(*pole), h.fingers())
    a.took, a.hangs = .84, 1.82
    a.hand(R, 0, arm).hand(R, .08, arm).hand(R, .42, clear).hand(R, a.took - .06, offer)
    a.hand(L, 0, a.start(L)).hand(L, .04, a.start(L))
    a.hand(L, .58, left(Matrix.Translation(P(.07, -.02, -.05)) @ cap, q_take)).hand(L, a.took, left(cap, q_take))
    a.hand(L, 1.16, left(between(.35), (1, .2, -.3))).hand(L, 1.46, left(between(.72), (.65, .2, -.9))).hand(L, a.hangs, left(hung, q_hang))
    off = left(Matrix.Translation(P(.03, -.05, -.05)) @ hung, q_hang)
    off.fingers = grip(b, L, "draped").fingers()
    leave = a.wrist(L, (.29, .13, .98), (-.15, .5, -.8), (-.9, -.2, .1), (.7, -1, 0), grip(b, L, "draped"))
    off.at = Matrix.LocRotScale(off.at.translation, off.at.to_quaternion().slerp(leave.at.to_quaternion(), .25), None)
    a.hand(L, a.hangs + .1, left(hung, q_hang)).hand(L, a.hangs + .30, off)
    a.hand(L, 2.46, leave).hand(L, 2.95, a.start(L))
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
