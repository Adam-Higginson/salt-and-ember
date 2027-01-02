"""The garrison's clips on a seat (watch_clips.py): sitting, talking, eating, drinking, writing up the ledger,
Sarr's letter and Bram's nets."""

import math

from mathutils import Matrix, Vector

import watch_rig as rig
from watch_act import Act, mark
from watch_hands import (EDGE, HELD, L, R, ROOT, chair, clip, closed_on, face, grip, is_, lap, on_thigh, pick, pinching, rides, rise, seated, side, sit, sit_still, with_ends)
from watch_rig import Hold, P

TABLE, DESK = .752, .762
# The needle is held at (0, .006, .05) of its own, its point towards -Z; a hand's mark has the thumb up Y.
NEEDLE = Matrix.Rotation(math.pi / 2, 4, "X") @ Matrix.Translation((0, -.006, -.05))


@clip()
def Sitting_Enter(b):
    a = Act(b, "Sitting_Enter", 9)
    end = a.length = sit(a)
    for s in (L, R):
        a.hand(s, 0, a.start(s))
        rest = lap(a, s, end)
        if is_("bram"):
            # On his thighs while they're still going down, taking his weight.
            a.hand(s, .30, a.start(s)).hand(s, .92, on_thigh(a, s, .92, back=.12)).hand(s, 1.3, on_thigh(a, s, 1.3, back=.11)).hand(s, 2.1, rest)
        elif is_("sarr") and s == R:
            # Sweeps the skirt of her coat under her.
            a.hand(R, .18, a.start(R)).hand(R, .55, a.wrist(R, (-.235, -.16, .86), (.25, .05, -1), (.55, .85, .1), (-.5, -1, .2), grip(b, R, "flat")))
            a.hand(R, .88, a.wrist(R, (-.255, -.12, .66), (.1, .55, -1), (.7, .5, .2), (-.6, -1, .3), grip(b, R, "flat"))).hand(R, 1.5, rest)
        else:
            a.hand(s, end * .25, a.start(s)).hand(s, end * .60, a.wrist(s, side(s, .23, .02, .74), (0, .75, -.6), (0, -.5, -.8), side(s, .6, -1, .1), grip(b, s, "draped"))).hand(s, end * .93, rest)
    return chair(a, bench=True)


@clip()
def Sitting_Idle(b):
    a = Act(b, "Sitting_Idle", 9, True, breaths=pick(2, 2, 3), deep=pick(1.2, .8, 1.0))
    rest = sit_still(a)
    down, back = seated(b)
    for s in (L, R):
        a.hand(s, 0, rest[s])
    if is_("bram"):
        a.body(3.2, **dict(down, left=.012, roll=2)).body(6.2, **dict(down, left=-.008, roll=-1.2)).body(9, **dict(down, left=0, roll=0))
        a.back(3.0, bend=17, turn=3, side=-2).back(6.0, bend=14, turn=-2, side=1).back(9, **dict(back, turn=0, side=0))
        a.head(2.2, yaw=14, nod=4, tilt=2).head(4.4, yaw=15, nod=3, tilt=2).head(6.0, yaw=-7, nod=6, tilt=-1).head(7.6, yaw=-6, nod=5).head(9, yaw=0, nod=2, tilt=0)
    elif is_("sarr"):
        a.back(4.0, bend=2, turn=2).back(9, **dict(back, turn=0))
        a.head(3.0, yaw=0).head(3.7, yaw=17, nod=1).head(6.1, yaw=18, nod=1).head(7.0, yaw=0, nod=0).head(9, yaw=0)
    else:
        # Can't keep still: a heel that goes, and a look at everything.
        a.back(1.6, bend=4, turn=-3).back(4.6, bend=7, turn=4).back(7.0, bend=3, turn=0).back(9, **dict(back, turn=0))
        a.head(.9, yaw=0).head(1.3, yaw=-20, nod=2).head(2.6, yaw=-19, nod=3).head(3.1, yaw=16, nod=8).head(4.7, yaw=14, nod=10).head(5.3, yaw=2, nod=-2).head(7.4, yaw=-3, nod=0).head(9, yaw=0, nod=0)
        a.feet(4.75, right=dict(heel=0))
        for k in range(8):
            a.feet(4.9 + k * .24, right=dict(heel=10)).feet(5.02 + k * .24, right=dict(heel=3))
        a.feet(7.1, right=dict(heel=0)).feet(9, right=dict(heel=0))
        # The hand on that knee goes up and down with it.
        on = [on_thigh(a, R, 4.7 + k * .06, "flat", back=.07, out=-.01, inward=.12) for k in range(41)]
        for k, hold in enumerate(on):
            a.hand(R, 4.7 + k * .06, hold)
        a.hand(R, 9, rest[R])
    return chair(a, bench=True)


@clip()
def Sitting_Talking(b):
    a = Act(b, "Sitting_Talking", pick(7.0, 6.4, 5.6), True, breaths=2)
    rest = sit_still(a)
    back, n = seated(b)[1], a.length
    for s in (L, R):
        a.hand(s, 0, rest[s])
    if is_("bram"):
        # Opens a hand as if the thing were in it, and lets it drop.
        a.back(1.2, bend=11, turn=-4).back(3.4, bend=17, turn=3).back(5.4, bend=13).back(n, **dict(back, turn=0))
        a.head(.8, nod=-3, tilt=3, yaw=-4).head(1.6, nod=5, tilt=3).head(2.6, nod=-1, yaw=4, tilt=0).head(3.8, nod=7, yaw=3).head(5.2, nod=0, tilt=-3, yaw=0).head(n, nod=2, tilt=0)
        up = a.wrist(R, (-.20, .04, .76), (.25, 1, .35), (.35, -.25, 1), (-.8, -.6, -.5), grip(b, R, "draped"))
        out = a.wrist(R, (-.27, .07, .78), (-.15, 1, .25), (.25, -.15, 1), (-.8, -.6, -.5), grip(b, R, "flat"))
        a.hand(R, .5, rest[R]).hand(R, 1.15, up).hand(R, 1.75, out).hand(R, 2.5, out).hand(R, 3.1, up).hand(R, 3.9, rest[R])
        a.hand(L, 3.4, rest[L]).hand(L, 4.0, a.wrist(L, (.21, .05, .75), (-.35, 1, .3), (-.5, -.2, .9), (.8, -.6, -.5), grip(b, L, "draped")))
        a.hand(L, 4.7, a.wrist(L, (.25, .05, .74), (-.1, 1, .15), (-.4, -.1, .95), (.8, -.6, -.5), grip(b, L, "flat"))).hand(L, 5.7, rest[L])
    elif is_("sarr"):
        # One small turn of the hand, and back where it was.
        a.back(1.6, bend=5).back(3.6, bend=2, turn=-2).back(n, **dict(back, turn=0))
        a.head(.7, nod=4).head(1.3, nod=0).head(2.9, nod=1, yaw=-5).head(3.5, nod=6, yaw=-4).head(4.3, nod=0, yaw=0).head(n, nod=0)
        up = a.wrist(R, (-.15, .03, .735), (.45, 1, .25), (.6, -.1, .6), (-.8, -.7, -.3), grip(b, R, "draped"))
        a.hand(R, .6, rest[R]).hand(R, 1.25, up).hand(R, 1.75, a.wrist(R, (-.18, .05, .73), (.2, 1, .1), (.35, -.05, .9), (-.8, -.7, -.3), grip(b, R, "flat")))
        a.hand(R, 2.7, up).hand(R, 3.5, rest[R])
    else:
        # Both hands at once, then remembers them and puts them back.
        a.back(.5, bend=9).back(1.8, bend=6, turn=4).back(3.0, bend=1).back(n, **dict(back, turn=0))
        a.head(.4, nod=6).head(.75, nod=-2).head(1.2, nod=5, yaw=8).head(1.6, nod=-1, yaw=5).head(2.5, nod=4, yaw=-6).head(3.1, nod=-3, yaw=0).head(4.2, nod=2).head(n, nod=0)
        for s in (L, R):
            k, late = (1, .07) if s == L else (-1, 0)
            lift = a.wrist(s, side(s, .17, .09, .80), (-.55 * k, 1, .45), (-k, -.2, .2), side(s, .8, -.7, -.3), grip(b, s, "draped"))
            wide = a.wrist(s, side(s, .25, .11, .79), (-.05 * k, 1, .35), (-.8 * k, -.1, .6), side(s, .8, -.7, -.3), grip(b, s, "flat"))
            for t, hold in ((.25, rest[s]), (.72, lift), (1.15, wide), (1.55, lift), (1.95, wide), (2.5, wide), (3.0, rest[s])):
                a.hand(s, t + late, hold)
    return chair(a, bench=True)


@clip()
def Sitting_Exit(b):
    a = Act(b, "Sitting_Exit", 9)
    rest = sit_still(a)
    a.keys["body"], a.keys["back"], a.keys["head"] = [], [], []
    end = a.length = rise(a, 0)
    for s in (L, R):
        a.hand(s, 0, rest[s])
        if is_("bram"):
            a.hand(s, .40, on_thigh(a, s, .40, back=.10)).hand(s, .78, on_thigh(a, s, .78, back=.13)).hand(s, 1.15, on_thigh(a, s, 1.15, back=.17)).hand(s, end - .15, a.start(s))
        else:
            a.hand(s, end * .18, on_thigh(a, s, end * .18, back=.12))
            a.hand(s, end * .55, a.wrist(s, side(s, .24, .05, .84), (0, .5, -.9), side(s, -.6, -.6, -.3), side(s, .6, -1, .1), grip(b, s, "draped"))).hand(s, end * .92, a.start(s))
    return chair(a, bench=True)


@clip()
def Sitting_Eat(b):
    n = pick(6.4, 6.4, 5.2)
    a = Act(b, "Sitting_Eat", n, True, breaths=2, deep=.6)
    down = seated(b)[0]
    bowl = Vector((0, EDGE + .165, TABLE))
    lean, low = pick(27, 9, 24), pick(20, 10, 22)
    a.body(0, **dict(down, pitch=down["pitch"] + pick(7, 3, 9))).back(0, bend=lean).head(0, nod=low)
    bites = pick([(0, 6.4)], [(0, 6.4)], [(0, 2.5), (2.5, 2.7)])
    right = grip(b, R, "spoon")

    def spoon(tip, way, up):
        way = Vector(way).normalized()
        return a.grasp(R, mark(Vector(tip) + way * .100, way, up), pick((-.75, -.55, -.75), (-.42, -.5, -1), (-.75, -.55, -.75)), right)
    for at, much in bites:
        # Down for it, up to meet it, and sat back to chew.
        dip, lift, in_, out, over = (at + much * k for k in (.09, .22, .32, .40, .56))
        a.back(lift, bend=lean + pick(6, 1, 4)).back(in_, bend=lean + pick(8, 2, 6)).back(over, bend=lean - pick(7, 3, 2)).back(at + much, bend=lean)
        a.head(lift, nod=pick(13, 7, 12)).head(in_, nod=pick(5, 4, 5)).head(out, nod=pick(7, 5, 6)).head(over, nod=pick(4, 0, 15), yaw=pick(5, 0, 0)).head(at + much, nod=low, yaw=0)
        mouth = rides(a, in_, "Head", face(b)["mouth"]) + Vector((0, .012, -.002))
        in_bowl = spoon(bowl + Vector((-.012, -.012, .062)), (-.55, -.34, .74), (.2, .6, .5))
        a.hand(R, at, in_bowl).hand(R, dip, spoon(bowl + Vector((.006, .004, .066)), (-.55, -.15, .62), (0, .2, 1)))
        a.hand(R, dip * .55 + lift * .45, spoon(bowl + Vector((0, -.02, .135)), (-.68, .10, .40), (0, 0, 1)))
        a.hand(R, lift, spoon(mouth + Vector((-.01, .10, -.055)), (-.75, .52, .22), (0, 0, 1)))
        a.hand(R, in_, spoon(mouth, (-.66, .74, .10), (0, 0, 1)))
        a.hand(R, out, spoon(mouth + Vector((-.012, .075, .006)), (-.70, .66, .24), (0, 0, 1)))
        a.hand(R, over, spoon(bowl + Vector((-.02, -.01, .115)), (-.50, -.08, .72), (.1, .4, .8)))
        if at + much == n:
            a.hand(R, n, in_bowl)
    if is_("bram"):
        # An arm round the bowl.
        a.hand(L, 0, a.palm(L, (.125, EDGE + .115, TABLE), (-.75, .8, -.02), (0, 0, -1), (.9, -.5, -.3), grip(b, L, "draped"), off=-.002))
    elif is_("sarr"):
        a.hand(L, 0, a.palm(L, (.165, EDGE + .085, TABLE), (-.30, 1, -.03), (0, 0, -1), (.7, -.9, -.2), grip(b, L, "flat"), off=-.002))
    else:
        # Holding on to it.
        a.hand(L, 0, a.wrist(L, (.160, EDGE + .075, TABLE + .050), (-.52, .85, -.05), (-.75, -.45, .1), (.8, -.7, -.3), grip(b, L, "draped")))
    a.suit(R, right)
    a.stage.append((HELD + "stew.glb", mark(bowl, (0, 0, 1), (0, 1, 0))))
    chair(a)
    return with_ends(b, a, 1.1, .9, seat=True, held=[(HELD + "spoon.glb", R, "spoon", .75, .25)])


def mug_shape(x, y):
    """How far a place is from a mug stood on the table with its handle to the left."""
    def far(left, ahead, up):
        over = max(up - TABLE - .1, 0)
        cup = math.hypot(max(math.hypot(left - x, ahead - y) - .046, 0), over) or math.hypot(left - x, ahead - y) - .046
        ear = [left - x - .0785, x + .04 - left, abs(ahead - y) - .0075, up - TABLE - .086, TABLE + .014 - up]
        outside = math.hypot(max(ear[0], ear[1], 0), max(ear[2], 0), max(ear[3], ear[4], 0))
        return min(cup, outside or max(ear), up - TABLE)
    return far


def mug_holds(a, right):
    """A mug in the right hand: anywhere, and at the lips at a moment."""
    b = a.b

    def mug(mid, tip, aside=0):
        # Its upright tipped back towards the face, its middle at [mid], coming from [aside] of straight ahead.
        t, q = math.radians(tip), math.radians(aside)
        hold = a.grasp(R, mark(mid, (math.sin(q) * math.sin(t), -math.cos(q) * math.sin(t), math.cos(t)), (.55, .5, 0)), (-.6, -.35, -1), right)
        # Round is round: the hand has it from whichever side suits the arm.
        hold.free = (right.holds.copy(), "Y", 105)
        return hold

    def drinking(t, tip):
        q, aside = math.radians(tip), math.radians(28)
        lips = rides(a, t, "Head", face(b)["mouth"]) + Vector((0, .002, -.004))
        ahead = Vector((-math.sin(aside), math.cos(aside), 0))
        up, near = Vector((0, 0, math.cos(q))) - ahead * math.sin(q), Vector((0, 0, -math.sin(q))) - ahead * math.cos(q)
        return mug(lips - up * .048 - near * .043, tip, 28)
    return mug, drinking


@clip()
def Sitting_Drink(b):
    n = pick(9.0, 8.0, 7.0)
    a = Act(b, "Sitting_Drink", n, True, breaths=2, deep=.8)
    down = seated(b)[0]
    bend, sip = pick(13, 3, 7), pick(3.2, 2.8, 2.2)
    a.body(0, **down).back(0, bend=bend).head(0, nod=pick(10, 6, 12))
    a.back(sip - 1, bend=bend).back(sip, bend=bend - pick(6, 2, 4)).back(sip + 1.1, bend=bend - pick(8, 3, 5)).back(sip + 2.4, bend=bend - pick(1, 0, 0)).back(n, bend=bend)
    a.head(sip - 1.1, nod=pick(9, 5, 10)).head(sip - .1, nod=-2).head(sip + .9, nod=pick(-9, -6, -9)).head(sip + 1.6, nod=0)
    a.head(sip + 2.6, nod=pick(2, 1, 4), yaw=pick(11, 0, -12)).head(n - 1.2, nod=pick(3, 2, 7), yaw=pick(9, 0, -8)).head(n, nod=pick(10, 6, 12), yaw=0)
    right = grip(b, R, "mug")

    mug, drinking = mug_holds(a, right)
    rest = mug((-.085, EDGE + pick(.072, .115, .125), TABLE + .052), 0)
    a.hand(R, 0, rest).hand(R, sip - 1.1, rest).hand(R, sip - .55, mug((-.06, EDGE + .10, TABLE + .19), 4)).hand(R, sip, drinking(sip, 12)).hand(R, sip + .9, drinking(sip + .9, pick(30, 26, 30)))
    a.hand(R, sip + 1.35, drinking(sip + 1.35, 16)).hand(R, sip + 2.0, mug((-.06, EDGE + .09, TABLE + .17), 4)).hand(R, sip + 2.9, rest)
    if is_("wilf"):
        # Both hands round it, for the warmth, the left one over the handle.
        mx, my = -.085, EDGE + .125
        h = a.palm(L, (mx + .084, my - .004, TABLE + .052), (-.30, 1, .04), (-1, -.30, 0), (.7, -.6, -.8), along=.78)
        closed_on(b, L, h, mug_shape(mx, my), start=(14, 16, 8), thumb=(mx + .050, my - .042, TABLE + .088), gap=.015)
        on = a.palm(L, (.155, EDGE + .07, TABLE), (-.5, 1, -.03), (0, 0, -1), (.7, -.8, -.3), grip(b, L, "draped"))
        clear = h.but(at=Matrix.Translation(P(.065, -.03, .004)) @ h.at, fingers=grip(b, L, "draped").fingers())
        a.hand(L, 0, h).hand(L, sip - 1.0, h).hand(L, sip - .75, clear).hand(L, sip - .2, on).hand(L, sip + 2.3, on).hand(L, sip + 2.95, clear).hand(L, sip + 3.25, h)
        either = {L: [(.80, clear)]}, {L: [(.20, clear)]}
    else:
        a.hand(L, 0, on_thigh(a, L, 0, back=.12, out=.005))
        either = {}, {}
    chair(a)
    laid = Matrix.Translation((0, -.050, 0)) @ Matrix.Rotation(math.radians(-84), 4, "Y")
    a.ease()
    if is_("wilf"):
        # However the arm had it in the end, the handle is to their left.
        at = rest.at @ right.holds
        out = (at.inverted().to_3x3() @ P(1, -.06, 0)).normalized()
        laid = Matrix.Translation((0, -.050, 0)) @ Matrix.Rotation(math.atan2(-out.z, out.x), 4, "Y")
    # The mug isn't the hand's until it has it: an open hand comes to it along the way its palm faces, the thumb
    # already round its near side, and closes the fingers on it where it stands.
    fingers = dict(grip(b, R, "draped").fingers())
    fingers.update({k: v for k, v in right.fingers().items() if "Thumb" in k})
    open_ = rest.but(at=rest.at @ Matrix.Translation((0, -.012, -.055)), fingers=fingers, free=None)
    return with_ends(b, a, 1.15, 1.0, seat=True, via={R: [(.74, open_)], **either[0]}, away={R: [(.26, open_)], **either[1]}, held=[(HELD + "mug.glb", R, "mug", .97, .03, dict(turned=laid))])


@clip("bram")
def Bench_Drink(b):
    """Out on the bench with a mug and no table: it is in his hand the whole time, stood on his thigh between sips."""
    n, sip = 11.0, 4.2
    a = Act(b, "Bench_Drink", n, True, breaths=2, deep=1.0)
    a.body(0, **seated(b)[0]).back(0, bend=12, turn=-1).head(0, nod=6)
    # A sip, a swallow with his head back level, and then the sea for a while.
    a.back(sip - 1.1, bend=13).back(sip, bend=8).back(sip + 1.1, bend=5).back(sip + 2.6, bend=9, turn=2).back(sip + 4.6, bend=10, turn=2).back(n, bend=12, turn=-1)
    a.head(1.2, nod=4, yaw=-5).head(sip - 1.5, nod=5, yaw=-4).head(sip - .9, nod=10, yaw=0).head(sip - .1, nod=-2).head(sip + .9, nod=-9).head(sip + 1.6, nod=0)
    a.head(sip + 2.7, nod=-2, yaw=13).head(sip + 4.9, nod=-1, yaw=16).head(n - .8, nod=7, yaw=2).head(n, nod=6, yaw=0)
    right = grip(b, R, "mug")
    mug, drinking = mug_holds(a, right)
    now = a.pose(0)
    hip, knee = (now[R + k] @ b.head[R + k] for k in ("UpLeg", "Leg"))
    at = hip.lerp(knee, .66)
    left, ahead = at.x - .005, -at.y
    top = max(a.highest(now, left, ahead + d, .03, .3) or 0 for d in (-.03, 0, .03))
    rest = mug((left, ahead, top + .050), 0)
    a.hand(R, 0, rest).hand(R, sip - 1.25, rest).hand(R, sip - .6, mug((left + .05, ahead + .03, top + .24), 4)).hand(R, sip, drinking(sip, 12)).hand(R, sip + .9, drinking(sip + .9, 30))
    a.hand(R, sip + 1.35, drinking(sip + 1.35, 16)).hand(R, sip + 2.1, mug((left + .04, ahead + .04, top + .22), 4)).hand(R, sip + 3.1, rest)
    a.hand(L, 0, on_thigh(a, L, 0, back=.12, out=.005))
    chair(a, bench=True)
    laid = Matrix.Translation((0, -.050, 0)) @ Matrix.Rotation(math.radians(-84), 4, "Y")
    to, a, off = with_ends(b, a, .9, .7, seat=True, held=[(HELD + "mug.glb", R, "mug", 0, 1, dict(turned=laid))])
    for act in (to, off):
        act.held[0].update(since=-1.0, until=1e9)
        act.keys[R] = []
    # Brought low at his side and level, out in front of him as he lets himself down by the other hand.
    low = mug((-.315, .17, .85), 0)
    to.hand(R, 0, low).hand(R, .25, low).hand(R, .62, mug((-.28, .27, .80), 2)).hand(R, 1.0, mug((-.235, .31, .76), 3)).hand(R, 1.45, mug((left - .03, ahead + .05, top + .15), 2)).hand(R, to.length - .25, rest).hand(R, to.length, rest)
    off.hand(R, 0, rest).hand(R, .25, rest).hand(R, .75, mug((left - .03, ahead + .08, top + .14), 2)).hand(R, 1.22, mug((-.25, .36, .78), 3)).hand(R, 1.62, mug((-.27, .34, .82), 3)).hand(R, 2.1, mug((-.295, .22, .82), 2)).hand(R, off.length - .25, low).hand(R, off.length, low)
    return [to, a, off]


@clip()
def Write(b):
    n = pick(9.6, 9.0, 8.4)
    a = Act(b, "Write", n, True, breaths=2, deep=.7)
    down = seated(b)[0]
    lean, nod = pick(28, 17, 27), pick(26, 24, 30)
    a.body(0, **dict(down, pitch=down["pitch"] + pick(10, 7, 11))).back(0, bend=lean, turn=3).head(0, nod=nod, yaw=3, tilt=pick(0, 0, 5))
    pen, page = grip(b, R, "pen"), DESK + .040
    ink = Vector((-.20, EDGE + .33, DESK + .050))

    def nib(at, way=(-.38, -.30, .87)):
        way = Vector(way).normalized()
        return a.grasp(R, mark(Vector(at) + way * .042, way, (0, 1, 0)), (-.8, -.55, -.5), pen)
    lines = [(0, pick(3.4, 3.0, 2.7), .118), (pick(3.8, 3.4, 3.0), pick(6.8, 6.2, 5.4), .100)]
    left, right = .110, -.085
    for i, (t0, t1, ahead) in enumerate(lines):
        for k in range(4):
            # A word, and a lift to the next.
            x0, x1, x2 = (left + (right - left) * (k + q) / 4 for q in (0, .78, 1))
            s0, s1, s2 = (t0 + (t1 - t0) * (k + q) / 4 for q in (0, .8, .9))
            a.hand(R, s0 + .02 * (k > 0), nib((x0, EDGE + ahead, page))).hand(R, s1, nib((x1, EDGE + ahead, page))).hand(R, s2, nib(((x1 + x2) / 2, EDGE + ahead, page + .007)))
        if i == 0:
            a.hand(R, t1 + .2, nib((.03, EDGE + ahead - .01, page + .018)))
    t = lines[1][1]
    a.back(t, bend=lean, turn=3).back(t + .7, bend=lean + pick(9, 8, 9), turn=7).back(t + 1.25, bend=lean + pick(8, 7, 8), turn=7).back(n, bend=lean, turn=3)
    a.head(1.2, yaw=3).head(lines[0][1], yaw=-3).head(lines[1][0], yaw=3).head(t, yaw=-3, nod=nod).head(t + .45, yaw=-16, nod=nod - 6).head(t + 1.3, yaw=-14, nod=nod - 5).head(n, yaw=3, nod=nod)
    over = ink + Vector((0, 0, .050))
    a.hand(R, t + .25, nib((-.07, EDGE + .14, page + .045))).hand(R, t + .68, nib(over, (-.22, -.35, .9))).hand(R, t + .92, nib(ink + Vector((0, 0, -.012)), (-.18, -.32, .93)))
    a.hand(R, t + 1.12, nib(ink + Vector((.012, 0, .012)), (-.2, -.34, .92))).hand(R, t + 1.35, nib(over, (-.24, -.35, .9))).hand(R, n - .35, nib((.05, EDGE + .125, page + .030)))

    def strokes(now):
        for t0, t1, _ in lines:
            k = (now - t0) / (t1 - t0) * 4
            if 0 < k < 4 and k % 1 < .78:
                on = math.sin(math.pi * (k % 1) / .78) ** .5
                return (.0018 * on * math.sin(now * 23), .0060 * on * math.sin(now * 29 + math.sin(now * 7)), 0)
        return (0, 0, 0)
    a.suit(R, pen)
    a.extra[R] = strokes
    a.hand(L, 0, a.palm(L, (.175, EDGE + .085, page - .002), (-.42, 1, -.02), (0, 0, -1), (.8, -.7, -.25), grip(b, L, "flat"), off=-.001))
    a.stage.append(("box", (.52, .34, .038), (.0, EDGE + .20, DESK + .019), (.9, .85, .72, 1)))
    a.stage.append(("box", (.05, .05, .055), (ink.x, ink.y, DESK + .0275), (.1, .12, .2, 1)))
    chair(a, desk=True)
    return with_ends(b, a, 1.3, 1.0, seat=True, held=[(HELD + "quill.glb", R, "pen", .72, .22)],
                     via={R: [(.55, nib(ink + Vector((-.02, -.02, .09)), (-.25, -.35, .9))), (.74, nib(ink, (-.18, -.32, .93)))]},
                     away={R: [(.24, nib(ink + Vector((-.02, 0, .02)), (-.2, -.34, .92)))]})


@clip("sarr")
def Read_Letter(b):
    n = 9.5
    a = Act(b, "Read_Letter", n, True, breaths=2, deep=.8)
    a.body(0, **seated(b)[0]).back(0, bend=7).head(0, nod=19, yaw=4)
    # Down the lines, then up from the page, with the letter let sink, and back to one of them.
    for k in range(3):
        a.head(.9 + k * 1.3, nod=20 + k * 1.8, yaw=-8).head(1.25 + k * 1.3, nod=20.8 + k * 1.8, yaw=7)
    a.head(4.9, nod=23, yaw=-3).head(5.7, nod=2, yaw=-9).head(7.3, nod=1, yaw=-10).head(8.3, nod=20, yaw=3).head(n, nod=19, yaw=4)
    a.back(4.9, bend=8).back(5.9, bend=3).back(7.3, bend=3).back(8.5, bend=7)

    def sheet(at, tip):
        # Leant back from upright by [tip], its writing to her.
        t = math.radians(tip)
        return mark(at, (0, math.sin(t), math.cos(t)), (0, -math.cos(t), math.sin(t)))

    def held(s, at, tip):
        # The fingers behind the sheet and the thumb on its face.
        return a.grasp(s, sheet(at, tip), side(s, .55, -.5, -1), grip(b, s, "letter"))
    high, sunk = ((0, EDGE + .10, 1.045), 38), ((0, EDGE + .08, .955), 62)
    for s in (L, R):
        up, low = held(s, *high), held(s, *sunk)
        a.hand(s, 0, up).hand(s, 5.0, up).hand(s, 5.9, low).hand(s, 7.4, low).hand(s, 8.4, up)
    chair(a)
    # It lies well in on the table, clear of her as she sits and gets up. Her right palm, on top of it all the way,
    # draws it back until half is out over the edge (watch_things.gd, HEAPS). Her left hand takes that half from the
    # side before the palm lets go, and the right comes round to the other side. Only then is it lifted.
    down, up = 3.55, 4.0
    there, taken, laid, left = EDGE + .125, 2.80, .58, 1.44
    here = EDGE - .050

    def flat(centre, over=0.0):
        return a.palm(R, (-.020, centre + .055, TABLE + .028 + over), (.30, 1, -.20), (0, -.20, -1), (-.8, -.9, .2), grip(b, R, "flat"), off=.001)
    clear = a.wrist(R, (-.185, EDGE - .05, TABLE + .09), (.45, 1, -.2), (.3, 0, -1), (-.8, -.9, -.2), grip(b, R, "draped"))
    lying, rising = ((0, here, TABLE + .022), 90), ((0, EDGE + .045, .93), 62)

    def beside(s):
        (_, ahead, high_), tip = lying
        return held(s, (.085 if s == L else -.085, ahead, high_), tip)
    way, off = {R: [], L: []}, {R: [], L: []}

    def put(where, much, late, s, keys):
        where[s] = [((t - late) / (much - late), hold) for t, hold in keys]
    # Out past its side before the hand turns over, and only then down and in under it.
    under = held(L, (0, here, TABLE + .018), 90)
    wide = held(R, (-.165, here - .01, TABLE + .063), 90)
    put(way, down - .04, 0, R, [(1.30, flat(there, .04)), (1.40, flat(there)), (1.78, flat(here)), (2.02, flat(here)), (2.12, flat(here, .05)),
                                (2.26, clear), (2.46, wide), (2.63, beside(R)), (taken, held(R, *lying)), (3.18, held(R, *rising))])
    put(way, down - .04, .06, L, [(1.72, beside(L)), (1.96, held(L, *lying)), (taken, held(L, *lying)), (3.18, held(L, *rising))])
    put(off, up, 0, R, [(.30, held(R, *rising)), (laid, held(R, *lying)), (.75, beside(R)), (.92, wide), (1.12, clear), (1.26, flat(here, .05)),
                        (1.36, flat(here)), (left, flat(here)), (1.80, flat(there)), (1.90, flat(there, .04))])
    put(off, up + .05, .05, L, [(.30, held(L, *rising)), (laid - .03, under), (1.38, under), (1.60, beside(L))])
    return with_ends(b, a, down, up, seat=True, via=way, away=off, held=[(HELD + "letter.glb", R, "letter", taken / down, laid / up)])


@clip("bram")
def Mend_Net_Seated(b):
    beat = 2.5
    n = beat * 4
    a = Act(b, "Mend_Net_Seated", n, True, breaths=2, deep=1.0)
    a.body(0, **seated(b)[0]).back(0, bend=24, turn=-2).head(0, nod=27, tilt=3, yaw=4)
    a.back(beat * 1.5, bend=25, turn=1).back(beat * 3, bend=22, turn=-1).back(n, bend=24, turn=-2)
    a.head(beat, nod=28, tilt=3, yaw=3).head(beat * 2.1, nod=26, tilt=-2, yaw=5).head(beat * 2.9, nod=27, tilt=0, yaw=4)
    # Once in four he looks up to see who that is, and goes on by feel.
    a.head(beat * 3.15, nod=27, yaw=4).head(beat * 3.42, nod=4, yaw=-14).head(beat * 3.72, nod=4, yaw=-13).head(n, nod=27, tilt=3, yaw=4)
    work, needle = Vector((.015, .02, .735)), grip(b, R, "needle")

    def at_knot(off=(0, 0, 0)):
        return pinching(b, L, work + Vector(off), (-.72, .55, -.30), (-.45, -.65, .35), (.85, -.55, -.45))

    def thread(off, way):
        return a.grasp(R, mark(work + Vector(off), way, (0, -.3, 1)), (-.85, -.5, -.45), needle)
    for i in range(4):
        t, w = i * beat, (1, .92, 1.06, .97)[i]
        # Point through the mesh, under the knot, drawn out to the side, and pulled tight.
        a.hand(R, t, thread((-.088, -.050, .022), (.76, .62, -.20)))
        a.hand(R, t + .50 * w, thread((-.052, -.034, .004), (.60, .78, .10))).hand(R, t + .86 * w, thread((-.046, -.022, .038), (.40, .66, .62)))
        a.hand(R, t + 1.40 * w, thread((-.175, .030, .120), (.86, -.05, .25))).hand(R, t + 1.66 * w, thread((-.215, .020, .105), (.92, -.05, .1)))
        a.hand(R, t + 1.84 * w, thread((-.200, .022, .100), (.92, -.02, .08)))
        a.hand(L, t, at_knot()).hand(L, t + .8 * w, at_knot((.002, .004, .006))).hand(L, t + 1.66 * w, at_knot((.018, -.002, .004))).hand(L, t + 2.0 * w, at_knot((.004, 0, 0)))
    a.suit(R, needle)
    a.stage.append((HELD + "lap_net.glb", mark((0, 0, 0), (0, 0, 1), (0, 1, 0))))
    chair(a, bench=True)
    # The needle lives in his belt. The net is a heap at his boots until he draws it up over his knees with both
    # hands, and is pushed off them again before he gets up (watch_things.gd, HEAPS).
    belt = a.wrist(R, (-.245, -.16, .70), (.25, .35, -.9), (.9, -.1, .1), (-.8, -.8, -.1), needle)

    def knees(s, ahead, up):
        return a.wrist(s, side(s, .135, ahead, up), side(s, -.15, .75, -.65), (0, -.4, -1), side(s, .9, -.6, -.2), grip(b, s, "draped"))
    down, up = 2.9, 2.1
    way = {s: [(.17, knees(s, .20, .585)), (.24, knees(s, .20, .575)), (.42, knees(s, .09, .69))] for s in (L, R)}
    off = {s: [(.30, knees(s, .08, .69)), (.44, knees(s, .165, .625))] for s in (L, R)}
    way[R] += [(.62, belt), (.66, belt)]
    off[R] = [(.13, belt), (.17, belt)] + off[R]
    to, a, off_ = with_ends(b, a, down, up, seat=True, via=way, away=off, held=[(ROOT + "/assets/placeholder/households/netting_needle.glb", R, "needle", .64, .15, dict(turned=NEEDLE))])
    # Down to it, and back up with it.
    t = to.length - down
    to.keys["body"], to.keys["back"], to.keys["head"] = ([q for q in to.keys[k] if q[0] <= t + .1] for k in ("body", "back", "head"))
    sat, back = seated(b)
    to.body(t + .15, **dict(sat, pitch=4)).body(t + .60, **dict(sat, pitch=17)).body(t + 1.35, **sat).body(to.length, **sat)
    to.back(t + .15, bend=18).back(t + .58, bend=33, turn=0).back(t + .75, bend=33).back(t + 1.4, bend=17).back(to.length, bend=24, turn=-2)
    to.head(t + .55, nod=18).head(t + 1.3, nod=20).head(t + 1.85, nod=16, yaw=-9).head(to.length, nod=27, tilt=3, yaw=4)
    for k in ("body", "back"):
        off_.keys[k] = [q for q in off_.keys[k] if q[0] < .1 or q[0] > 1.3]
    off_.body(.80, **dict(sat, pitch=14)).back(.30, bend=24, turn=-1).back(.86, bend=34, turn=0)
    return [to, a, off_]
