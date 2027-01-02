"""The garrison's clips on their feet (watch_clips.py): the lookout, the lamp, the flags, the stove, and what
they do for one another at the relief.

What they stand at, from their marks: a stove's middle .80 ahead and .79 high; a handrail .40 ahead and 1.04
high; the signal lamp .60 ahead with its shutter handle to their left; a telescope's eyepiece .30 ahead.
"""

import math

from mathutils import Matrix, Vector

import watch_rig as rig
from watch_rig import P
from watch_act import UPRIGHT, Act, mark
from watch_hands import (ART, CRATE, HELD, ON_SCOPE, SCOPE, UNDER_CRATE, L, R, clip, closed_on, face, front, grip, is_, laid, on_body, pick, pinching, rear, rides, side, with_ends, with_the)

RAIL, RAIL_TOP = .40, 1.04
LAMP, LAMP_UP = .60, 1.31
STOVE, STOVE_TOP = .80, .79
EYEPIECE = (.30, 1.385)
LAMP_MODEL = ART + "tripo/watch_signal_lamp/watch_signal_lamp.glb"
SPYGLASS = ART + "tripo/summit_spyglass/model.glb"
LADLE = ART + "tripo/fireside_ladle/fireside_ladle.glb"


def drum(a, at, size, colour=(.35, .35, .38, 1)):
    a.stage.append(("box", size, at, colour))


def small_of_back(a, s, across=.0, off=.0):
    """A hand held behind the back, its palm outward, as somebody of rank stands."""
    b, sgn = a.b, 1 if s == L else -1
    up = b.stands["Spine02"].z + .01
    hold = a.wrist(s, (sgn * .085, -rear(b, sgn * .06, up) - .030 - off, up), (-sgn, -.12, .10 + across), (0, -1, .1), side(s, 1, -.75, -.1), grip(b, s, "draped"))
    return with_the(b, hold, "chest")


def on_hip(a, s):
    b, sgn = a.b, 1 if s == L else -1
    up = b.stands["Hips"].z + .09
    hold = a.wrist(s, (sgn * (pick(.245, .205, .205)), -.02, up + .05), (-sgn * .25, .75, -.6), (-sgn, -.25, -.1), side(s, 1, -.55, 0), grip(b, s, "draped"))
    return with_the(b, hold, "hips")


# ---------------------------------------------------------------- at the stove
@clip()
def Warm_Hands(b):
    n = pick(8.4, 8.0, 6.6)
    a = Act(b, "Warm_Hands", n, True, breaths=2, sways=1, deep=.8)
    lean = pick(10, 3, 12)
    a.back(0, bend=lean).head(0, nod=pick(13, 9, 14))
    near, up = pick(.40, .40, .42), pick(1.02, 1.05, 1.03)
    lift = pick(.18, .15, 0)

    def out(s, ahead=0.0, high=0.0, apart=.17, tip=0.0):
        k = 1 if s == L else -1
        return a.wrist(s, side(s, apart, near + ahead, up + high), (-.10 * k, .93, lift + tip), (-.1 * k, lift + tip * .6, -.93), side(s, .9, -.6, -.7), grip(b, s, "flat"))
    if is_("bram"):
        # Stiff fingers: held out, shut and opened again, one hand and then the other, never near each other.
        for s, late in ((L, .35), (R, 0)):
            shut = out(s, -.035, .025, .175, .08).but(fingers=grip(b, s, "curled").fingers())
            a.hand(s, 0, out(s)).hand(s, 2.2 + late, out(s, .01, .005))
            a.hand(s, 3.0 + late, shut).hand(s, 3.5 + late, shut).hand(s, 4.3 + late, out(s, .015, 0))
            a.hand(s, 5.0 + late, shut).hand(s, 5.5 + late, shut).hand(s, 6.4 + late, out(s, .01, .01))
        a.head(2.6, nod=14, yaw=-4).head(4.4, nod=17, yaw=3, tilt=3).head(6.0, nod=13, tilt=2).head(7.2, nod=8, tilt=0, yaw=5)
        a.back(3.2, bend=lean + 1, turn=-1.5).back(5.2, bend=lean + 3, turn=1.5).back(7.0, bend=lean, turn=0)
    elif is_("sarr"):
        # One hand, its palm to the heat throughout, the fingers let close on it once; the other stays behind her.
        held = out(R, -.020, .030, .145, .05).but(fingers=grip(b, R, "loose").fingers())
        a.hand(R, 0, out(R, 0, 0, .15)).hand(R, 3.6, out(R, .008, .004, .15)).hand(R, 4.5, held).hand(R, 6.4, held).hand(R, 7.3, out(R, 0, 0, .15))
        a.hand(L, 0, small_of_back(a, L))
        a.head(3.3, nod=8).head(4.6, nod=12).head(6.2, nod=3, yaw=7).head(7.4, nod=8, yaw=0)
    else:
        # Too near, too hot, and a shake of the fingers.
        for s, late in ((L, .04), (R, 0)):
            a.hand(s, 0, out(s, -.02, 0)).hand(s, 1.9 + late, out(s, .035, -.02)).hand(s, 2.35 + late, out(s, .04, -.02))
            a.hand(s, 2.58 + late, out(s, -.070, .075, .19, .16)).hand(s, 3.5 + late, out(s, -.060, .055, .18, .10)).hand(s, 4.7 + late, out(s, -.02, 0))
            a.extra[s] = lambda t, k=(1 if s == L else -1): (k * .012 * rig.smooth(2.6, 2.75, t) * (1 - rig.smooth(3.1, 3.5, t)) * math.sin(2 * math.pi * (t - 2.6) / .2), 0, 0)
        a.back(1.9, bend=lean + 4).back(2.3, bend=lean + 5).back(2.65, bend=1).back(3.6, bend=4).back(4.8, bend=lean)
        a.body(2.3, ahead=.012).body(2.65, ahead=-.02).body(3.7, ahead=-.01).body(4.8, ahead=0)
        a.head(2.0, nod=17).head(2.65, nod=6, tilt=-5).head(3.6, nod=10, tilt=0).head(4.9, nod=14)
    drum(a, (0, STOVE, STOVE_TOP / 2), (.50, .50, STOVE_TOP))
    drum(a, (0, STOVE, STOVE_TOP + .09), (.2, .2, .18), (.5, .5, .55, 1))
    return with_ends(b, a, pick(1.2, 1.0, .7), pick(1.1, .9, .65))


@clip()
def Stir_Pot(b):
    n = pick(6.9, 6.6, 5.4)
    a = Act(b, "Stir_Pot", n, True, breaths=2, sways=1, deep=.8)
    lean = pick(13, 9, 13)
    a.head(0, nod=pick(20, 17, 20), yaw=-3).head(n * .55, nod=pick(23, 18, 22), yaw=-4)
    g, rounds, pot = grip(b, R, "ladle"), 5, Vector((-.05, STOVE - .10, STOVE_TOP + .07))
    for i in range(rounds * 8):
        t, q = n * i / (rounds * 8), 2 * math.pi * i / 8
        foot = pot + Vector((.012 * math.cos(q) - .006, .012 * math.sin(q) + .010, .020))
        # The hand is one ladle's length (.375) up from the middle of the scoop.
        top = pot + Vector((-.13 + .042 * math.cos(q), -.13 + .042 * math.sin(q), .330))
        a.hand(R, t, a.grasp(R, mark(top, top - foot, (0, 1, 0)), (-.9, -.4, -.1), g))
        if i % 2 == 0:
            # It goes into the pot from the shoulders.
            a.back(t, bend=lean + 1 + 1.6 * math.sin(q), turn=4.5 - 2.2 * math.cos(q))
    a.suit(R, g)
    # The ladle's length is its own Z, its scoop at the near end. Its handle slopes up as it goes back, so it's the
    # handle's own line that is laid along the grip, and it's held well up it.
    laid = Matrix.Rotation(math.radians(74.7), 4, "X") @ Matrix.Translation((0, -.042, .170)) @ Matrix.Diagonal((.25, .32, .46, 1))
    a.hand(L, 0, on_hip(a, L) if not is_("sarr") else small_of_back(a, L))
    drum(a, (0, STOVE, STOVE_TOP / 2), (.50, .50, STOVE_TOP))
    drum(a, (-.05, STOVE - .10, STOVE_TOP + .07), (.25, .25, .14), (.45, .3, .2, 1))
    return with_ends(b, a, pick(1.1, .95, .75), pick(1.0, .9, .7), held=[(LADLE, R, "ladle", .3, .7, dict(turned=laid))])


# ---------------------------------------------------------------- on the lookout
def _looking(a, n, far):
    """Slow sweeps from one side to the other, the head leading and the hips hardly going."""
    nod = pick(1, 0, -1)
    for share, yaw in ((0, 0), (.20, -far), (.33, -far * .92), (.62, far), (.78, far * .9), (1, 0)):
        a.head(n * share, yaw=yaw, nod=nod)
        a.back(min(n, n * share + .10) if 0 < share < 1 else n * share, turn=yaw * .30).body(n * share, yaw=yaw * .22)


@clip()
def Spyglass(b):
    n = pick(10.0, 10.0, 8.0)
    a = Act(b, "Spyglass", n, True, breaths=3, deep=.6)
    _looking(a, n, pick(15, 13, 19))
    a.back(0, bend=pick(-2, -3, 1))
    eye = rides(a, 0, "Head", face(b)["eye"])
    way, tip = Vector((.02, 1, -.02)).normalized(), eye + Vector((0, .006, 0))
    right, left = grip(b, R, "glass"), grip(b, L, "under")
    at_r, at_l = tip + way * .058, tip + way * pick(.175, .180, .185)
    near = a.grasp(R, mark(at_r, -way, (.25, 0, -1)), (-.8, -.25, -.9), right)
    a.hand(R, 0, near)
    a.suit(R, right, range(-60, 61, 10))
    a.keys[R] = [(0, {"hold": a.stick(near, "head")})]
    far_ = a.grasp(L, mark(at_l, way, (0, 0, 1)), (.45, .1, -1), left)
    a.keys[L] = [(0, {"hold": a.stick(far_, "head")})]
    a.made = None
    a.held.append(dict(thing=HELD + "spyglass.glb", side=R, at=right.holds @ Matrix.Translation((0, .058 - .168, 0)), since=-1, until=1e9, size=1, turned=Matrix()))
    low = a.wrist(R, (-.20, .23, 1.12), (.50, .55, .65), (.60, .05, -.80), (-.8, -.6, -.7), right)
    meet = a.wrist(L, (.07, .30, 1.16), (-.5, .75, .35), (-.2, -.3, 1), (.7, -.3, -.9), grip(b, L, "draped"))
    to, loop, off = with_ends(b, a, pick(1.7, 1.25, 1.1), pick(1.6, 1.2, 1.0), via={R: [(.45, low)], L: [(.55, meet)]}, away={R: [(.45, low)], L: [(.40, meet)]})
    to.holds(HELD + "spyglass.glb", R, right, since=to.length * .22)
    off.holds(HELD + "spyglass.glb", R, right, until=off.length * .72)
    for end in (to, off):
        end.held[0]["at"] = a.held[0]["at"]
    return [to, loop, off]


def _stooped(a, target):
    """Bends them, hips back and knees soft, till their eye is at the eyepiece."""
    best = None
    want = Vector(target)
    for pitch in range(0, 46, 3):
        for bend in range(0, 40, 3):
            for back in (-.22, -.19, -.16, -.12, -.08, -.04, 0):
                for drop in (-.18, -.14, -.10, -.05, -.02):
                    said = dict(pitch=pitch, ahead=back, up=drop)
                    a.keys["body"], a.keys["back"], a.keys["head"] = [(0, said)], [(0, dict(bend=bend))], [(0, dict(nod=2))]
                    a.made = None
                    miss = (rides(a, 0, "Head", face(a.b)["eye"]) - want)
                    cost = (Vector((0, miss.y, miss.z)).length * 1000) + .12 * pitch + .16 * abs(bend - 14) + 170 * abs(drop + .02) + abs(back + pitch * .004) * 60
                    if best is None or cost < best[0]:
                        best = (cost, said, bend, Vector((0, miss.y, miss.z)).length)
    a.keys["body"], a.keys["back"], a.keys["head"] = [(0, best[1])], [(0, dict(bend=best[2]))], [(0, dict(nod=2))]
    a.made = None
    print("SAY", a.b.who, "stoops", best[1], best[2], f"misses by {best[3] * 1000:.0f}mm", flush=True)


@clip()
def Telescope(b):
    n = pick(9.6, 9.0, 7.8)
    a = Act(b, "Telescope", n, True, breaths=3, deep=.35)
    _stooped(a, (0, EYEPIECE[0] - pick(.012, .012, .018), EYEPIECE[1]))
    miss = rides(a, 0, "Head", face(b)["eye"]).x
    body, back = dict(a.keys["body"][0][1], left=-miss), dict(a.keys["back"][0][1])
    a.keys["body"], a.keys["back"] = [(0, body)], [(0, back)]
    # The right hand, round the tube behind the collar, turns the focus; the eye stays where it is.
    brass = grip(b, R, "barrel")
    sits = pick(188, 190, 190)

    def round_it(turned=0.0, off=0.0, name="barrel"):
        """The palm on the tube so far round it (0 their left, 90 the top), or held so far off it."""
        way = math.radians(sits + turned)
        out = (math.cos(way), 0, math.sin(way))
        at = (SCOPE["left"] + out[0] * off, ON_SCOPE["ahead"], SCOPE["up"] + out[2] * off)
        return a.grasp(R, mark(at, (0, 1, 0), (-out[0], 0, -out[2])), (-.9, -.5, -.8), grip(b, R, name) if name != "barrel" else brass)
    focus, turned, off = round_it(), round_it(pick(9, 7, 11)), round_it(off=.07, name="off_barrel")
    a.hand(R, 0, focus)
    for t in pick((2.4, 5.8), (3.0, 6.0), (1.4, 2.6, 5.0)):
        a.hand(R, t, focus).hand(R, t + .5, turned).hand(R, t + 1.1, focus)
    if is_("sarr"):
        back = small_of_back(a, L)
        back = back.but(at=a.frame_of(back.goes, a.pose(0)) @ back.at, pole=a.frame_of(back.goes, a.pose(0)).to_3x3() @ back.pole, goes="world")
        a.hand(L, 0, a.stick(laid(a, L, back, 0, wraps=False, off=tuple(back.at.to_3x3().col[2] * Vector((-1, 1, -1)))), "chest"))
    else:
        now = a.pose(0)
        knee = now["LeftLeg"] @ b.head["LeftLeg"]
        hip = now["LeftUpLeg"] @ b.head["LeftUpLeg"]
        at = hip.lerp(knee, .55)
        a.hand(L, 0, laid(a, L, a.palm(L, (at.x + .01, -at.y + pick(.088, 0, .070), at.z), (-.35, .25, -1), (0, -1, -.1), (1, -.5, .2), grip(b, L, "draped")), 0))
    a.stage.append((SPYGLASS, Matrix.Translation(P(0, 1.04, .81)) @ Matrix.Rotation(math.pi, 4, "Z") @ UPRIGHT @ Matrix.Scale(1.62, 4)))
    return with_ends(b, a, pick(1.5, 1.2, 1.0), pick(1.4, 1.1, .9), via={R: [(.45, rising(a)), (.78, off)]}, away={R: [(.2, off), (.55, rising(a))]})


@clip()
def Rail_Lean(b):
    n = pick(11.0, 10.0, 7.5)
    a = Act(b, "Rail_Lean", n, True, breaths=pick(3, 3, 3), deep=pick(1.7, 1.3, 1.6))
    if is_("bram"):
        # On his forearms, one boot forward, his hands loose together out over the drop.
        a.body(0, ahead=-.045, up=-.022, pitch=17, left=.01, roll=1).back(0, bend=27).head(0, nod=-2, yaw=6, tilt=2)
        a.body(4.2, left=-.012, roll=-1, ahead=-.043).body(8.0, left=.012, roll=1)
        a.back(4.4, bend=28, side=-1).back(8.3, bend=26, side=1)
        a.head(2.8, yaw=16, nod=-1).head(4.0, yaw=15, nod=-1).head(6.6, yaw=-15, nod=1, tilt=-2).head(8.2, yaw=-12, nod=4).head(9.4, yaw=2, nod=-1, tilt=2)
        a.feet(0, dict(ahead=.07, left=.02, yaw=6), dict(ahead=-.12, left=-.03, yaw=-8))
        over = RAIL_TOP + .072
        a.hand(R, 0, a.wrist(R, (-.085, RAIL + .125, over), (.72, .62, -.30), (-.05, -.35, -1), (-1, -.9, .15), grip(b, R, "draped")))
        a.hand(L, 0, a.wrist(L, (.095, RAIL + .125, over + .012), (-.80, .52, -.18), (.05, -.3, -1), (1, -.9, .15), grip(b, L, "draped")))
    elif is_("sarr"):
        # Upright, both hands laid on it.
        a.body(0, ahead=.012, pitch=3).back(0, bend=1).head(0, nod=1, yaw=-3)
        a.head(2.5, yaw=-20, nod=1).head(4.2, yaw=-19).head(6.4, yaw=20).head(8.6, yaw=18, nod=3)
        a.back(2.7, turn=-4).back(4.4, turn=-4).back(6.7, turn=4).back(8.8, turn=4)
        for s in (L, R):
            k = 1 if s == L else -1
            a.hand(s, 0, a.palm(s, (k * .20, RAIL + .005, RAIL_TOP), (-.28 * k, 1, 0), (0, 0, -1), (k * .8, -1, -.2), grip(b, s, "flat"), along=.72))
    else:
        # Holding on to it, and right out over it to see.
        a.body(0, ahead=.02, pitch=8).back(0, bend=10).head(0, nod=8, yaw=0)
        a.body(1.6, ahead=.045, pitch=13).body(2.9, ahead=.045, pitch=13).body(3.8, ahead=.0, pitch=5).body(6.6, ahead=.02, pitch=8)
        a.back(1.5, bend=14, turn=-4).back(2.9, bend=14, turn=-5).back(3.9, bend=6, turn=0).back(5.2, bend=8, turn=5).back(6.8, bend=10, turn=0)
        a.head(1.3, nod=15, yaw=-12).head(2.7, nod=13, yaw=-15).head(3.5, nod=-3, yaw=-4).head(4.7, nod=-2, yaw=22).head(5.9, nod=0, yaw=19).head(6.9, nod=8, yaw=0)
        a.feet(0, {}, {}).feet(1.0, {}, {})
        a.feet(1.6, dict(heel=16), dict(heel=18)).feet(2.9, dict(heel=16), dict(heel=18)).feet(3.7, dict(heel=0), dict(heel=0))
        for s in (L, R):
            g = grip(b, s, "rail")
            a.hand(s, 0, a.wrist(s, side(s, .25, RAIL - .060, RAIL_TOP + g.thick), (0, 1, 0), (0, 0, -1), side(s, .8, -1, .05), g))
    a.stage.append(("box", (1.6, .11, .075), (0, RAIL, RAIL_TOP - .0375), (.55, .4, .28, 1)))
    way = {}
    if is_("bram"):
        # The palm turns over on the way, not on arriving.
        way = {s: [(.5, a.wrist(s, side(s, .24, .22, 1.16), side(s, -.35, .7, -.6), side(s, -.65, -.15, -.7), side(s, 1, -.6, 0), grip(b, s, "draped")))] for s in (L, R)}
    made = with_ends(b, a, pick(1.6, 1.1, .8), pick(1.5, 1.0, .75), via=way, away=way)
    if is_("bram"):
        # Each boot is picked up to where it goes.
        for act, there, when in ((made[0], 1, (.35, .75)), (made[2], 0, (.25, .70))):
            act.keys["fLeft"], act.keys["fRight"] = [], []
            for s, share in ((L, when[0]), (R, when[1])):
                end = a.tracks()["f" + s].at(0)
                was, now = (dict(rig.FOOT), end) if there else (end, dict(rig.FOOT))
                mid = {k: (was[k] + now[k]) / 2 for k in was}
                t = act.length * share
                act._key("f" + s, t - .24, was)._key("f" + s, t, dict(mid, lift=.030, heel=6))._key("f" + s, t + .24, now)
    return made


# ---------------------------------------------------------------- the signal lamp
# Where the lamp's parts are, from its own model: its middle, what its lever turns about, the lever's wooden
# grip (which slopes in as it goes up), and the knob on the other side.
AXLE, LEVER, LEANS = 1.295, Vector((.290, LAMP - .049, 1.183)), (-.32, 0, .95)
KNOB = Vector((-.288, LAMP + .014, 1.290))


def lamp_there(a):
    a.stage.append((LAMP_MODEL, Matrix.Translation(rig.P(0, LAMP, 0)) @ Matrix.Rotation(-math.pi / 2, 4, "Z") @ UPRIGHT))


def casing(x, ahead, up):
    """How far a place is from the lamp's body: a drum lying along, with a wider band behind its rim."""
    r = math.hypot(x, up - AXLE)
    drums = []
    for radius, near, far in ((.196, LAMP - .195, LAMP + .195), (.212, LAMP - .145, LAMP - .105)):
        dr, da = r - radius, max(near - ahead, ahead - far)
        drums.append(math.hypot(max(dr, 0), max(da, 0)) + min(max(dr, da), 0))
    return min(drums)


@clip()
def Lamp_Signal(b):
    n = pick(7.2, 7.0, 6.4)
    a = Act(b, "Lamp_Signal", n, True, breaths=2, deep=.5)
    lean = pick(9, 4, 8)
    a.body(0, yaw=-6, ahead=.01, pitch=3).back(0, bend=lean, turn=-4).head(0, nod=pick(3, 1, 4), yaw=2)
    g = grip(b, L, "handle")

    def lever(down):
        """The left hand on the lever, squeezed [down] degrees about its grip, and drawn a little down it: the
        lamp is one piece, so its lever never leaves the hand."""
        m = Matrix.Translation(P(*LEVER) - P(*LEANS) * .011 * down / 24) @ Matrix.Rotation(math.radians(-down), 4, "X") @ Matrix.Translation(-P(*LEVER))
        hold = a.grasp(L, m @ mark(LEVER, LEANS, (-1, 0, -.3)), (.9, -.5, -.6), g)
        hold.free = (g.holds.copy(), "Y", 60)
        return hold
    # Long and short, by a clack of the shutter: down in three frames, held for its beat, and let up. The elbow
    # and the shoulder go first and the body answers after. Then watching for the answer.
    code = (1, 0, 1, 1, 0, 0, 1)
    much = pick(15, 13, 17)
    up, down = lever(0), lever(much)
    past = lever(-4)
    pulls, t = [], .4
    for long in code:
        last = pick(.62, .52, .50) if long else pick(.22, .18, .16)
        pulls.append((t, t + last))
        t += last + pick(.26, .22, .20)
    a.hand(L, 0, up)
    for i, (p, q) in enumerate(pulls):
        a.hand(L, p - .02, past if i == 0 else up).hand(L, p + .10, down).hand(L, q, down).hand(L, q + .13, up)
        hard = 1.0 if q - p > .3 else .6
        a.back(p - .05, turn=-5.5, bend=lean, side=0, shrug=0).back(p + .13, turn=-5.5 + pick(4.5, 3.0, 5.5) * hard, bend=lean + pick(2.4, 1.2, 2.8) * hard, side=-1.6 * hard, shrug=-pick(3, 2, 4) * hard)
        a.back(q + .02, turn=-5.5 + pick(4.0, 2.8, 4.5) * hard, bend=lean + pick(2, 1, 2) * hard, side=-1.4 * hard, shrug=-pick(3, 2, 3) * hard)
        a.head(p, nod=pick(3, 1, 4), yaw=2).head(p + .17, nod=pick(3, 1, 4) + pick(2.5, 1, 3) * hard, yaw=3)
    a.back(t + .15, turn=-5, bend=lean, side=0, shrug=0).back(t + .75, turn=-3, bend=lean + pick(5, 3, 7)).back(n - .5, turn=-3, bend=lean + pick(5, 3, 7)).back(n, turn=-4, bend=lean)
    a.body(t).body(t + .6, ahead=pick(.0, .005, -.005), pitch=pick(4, 3, 5), yaw=-2).body(n - .5, yaw=-2).body(n, ahead=.01, pitch=3, yaw=-6)
    a.head(t, nod=pick(3, 1, 4), yaw=2).head(t + .55, nod=-5, yaw=-6).head(n - .6, nod=-5, yaw=pick(-7, -5, 6)).head(n, nod=pick(3, 1, 4), yaw=2)
    # The other hand steadies it by the knob it tilts on.
    k = grip(b, R, "knob")
    steady = a.grasp(R, mark(KNOB, (1, 0, 0), (0, .45, -1)), (-.9, -.6, -.7), k)
    steady.free = (k.holds.copy(), "Y", 75)
    a.hand(R, 0, steady)
    lamp_there(a)
    return with_ends(b, a, pick(1.1, .9, .75), pick(1.0, .85, .7))


@clip()
def Lamp_Oil(b):
    n = pick(8.0, 7.6, 6.0)
    a = Act(b, "Lamp_Oil", n, True, breaths=2, sways=1, deep=.6)
    a.body(0, ahead=-.055, pitch=3).back(0, bend=pick(6, 4, 6), turn=3).head(0, nod=pick(13, 12, 16), yaw=pick(-4, 0, 0), tilt=0)
    glass, rag = LAMP - .215, grip(b, R, "rag")
    rounds = pick(6, 6, 8)
    last = n * .74

    def wiping(t):
        # Round and round, working over the glass from one side to the other.
        q = 2 * math.pi * rounds * t / last
        x, z = -.085 + .09 * t / last + .050 * math.cos(q), LAMP_UP - .010 + .050 * math.sin(q)
        return a.palm(R, (x, glass, z), (.38, .50, .78), (-.1, .84, -.55), (-.75, -.35, -1), rag, along=1.40, off=.012, free=45)
    for i in range(rounds * 6 + 1):
        a.hand(R, last * i / (rounds * 6), wiping(last * i / (rounds * 6)))
    # Back from it, to see whether that will do.
    off = a.wrist(R, (-.15, .27, LAMP_UP - .13), (.60, .50, .55), (.35, .55, -.75), (-.9, -.5, -.7), rag)
    a.hand(R, n * .84, off).hand(R, n * .91, off)
    a.back(last, bend=pick(7, 5, 8), turn=1).back(n * .85, bend=pick(2, 2, 0), turn=3).back(n * .92, bend=pick(2, 2, 0), turn=3)
    a.head(last, nod=pick(13, 12, 17), yaw=pick(4, 3, 4)).head(n * .84, nod=pick(7, 7, 8), tilt=pick(7, 0, -6)).head(n * .92, nod=pick(7, 7, 8), tilt=pick(7, 0, -6))
    # The other hand holds on by the rim, its fingers over the top of the band and the thumb round its near edge.
    q = math.radians(pick(50, 44, 47))
    way, out_ = Vector((math.sin(q), 0, math.cos(q))), Vector((math.cos(q), 0, -math.sin(q)))
    edge = Vector((0, LAMP - .152, AXLE)) + way * .212
    rim = a.wrist(L, (0, 0, 0), -out_ * .85 + Vector((0, .55, 0)), -way, (.9, -.5, -.6))
    rim.at.translation = P(*(edge - way * .004)) - rim.at.to_3x3() @ Vector((0, b.hand[L]["long"] * .95, -b.hand[L]["thick"]))
    closed_on(b, L, rim, casing, start=(-4, 24, 16), thumb=edge - way * .030 - out_ * .010 + Vector((0, -.052, 0)))
    a.hand(L, 0, rim)
    lamp_there(a)
    lifted = a.wrist(R, (-.24, .24, 1.13), (.35, .75, .5), (.5, .1, -.85), (-.9, -.6, -.7), rag)
    return with_ends(b, a, pick(1.1, .95, .8), pick(1.0, .9, .7), via={R: [(.45, lifted)]}, away={R: [(.5, lifted)]}, held=[(HELD + "rag.glb", R, "rag", .2, .75)])


# ---------------------------------------------------------------- flags
# Where each arm points for a letter, in eighths of a turn from straight down, over the signaller's right.
LETTERS = {"S": (2, 7), "U": (3, 5), "R": (2, 6), "E": (0, 5)}


@clip("bram", "wilf")
def Flag_Signal(b):
    hold, move = pick(.95, 0, .78), pick(.62, 0, .30)
    word = "SURE"
    n = round((len(word) + 1) * (hold + move), 2)
    a = Act(b, "Flag_Signal", n, True, breaths=2, deep=.5)
    a.body(0).back(0, bend=pick(1, 0, -3)).head(0, nod=pick(1, 0, -4))
    g = {s: grip(b, s, "staff") for s in (L, R)}
    reach = pick(.90, 0, .945)

    def arm(s, place):
        q = math.radians(45 * place)
        way = Vector((-math.sin(q), .16, -math.cos(q)))
        if place == 0:
            # Both flags down, crossed in front of the knees.
            way = Vector((-.20 if s == L else .20, .38, -1))
        way.normalize()
        k = 1 if s == L else -1
        h = b.hand[s]
        root = Vector((k * abs(b.stands[s + "Arm"].x) * 1.02, -b.stands[s + "Arm"].y, b.stands[s + "Arm"].z))
        at = root + way * ((h["upper"] + h["lower"]) * reach + g[s].long * .60)
        across = (-way.x * k > .1)
        if across:
            # Over their own front: further out, or it goes through their face.
            at += Vector((0, .13, 0))
        return a.grasp(s, mark(at, way, (0, 1, 0) if place else (-k, .5, 0)), (k * .5, -.6, -.7 if place in (0, 1, 7) else -.35), g[s])
    t = 0
    for letter in word + ".":
        r, l = LETTERS.get(letter, (0, 0))
        for s, place in ((L, l), (R, r)):
            late = pick(.07, 0, .015) if s == L else 0
            a.hand(s, t + late if t else 0, arm(s, place)).hand(s, t + hold, arm(s, place))
        # Wilf snaps to each and bounces; Bram gets there.
        lean = (r in (1, 2, 3)) * 1.0 - (l in (5, 6, 7)) * 1.0 + (l == 5 and r == 0) * -1.0
        a.back(t, side=lean * 1.5, turn=pick(2, 0, 1) * lean).back(t + hold, side=lean * 1.5, turn=pick(2, 0, 1) * lean)
        if letter != ".":
            a.head(t + .1, nod=pick(1, 0, -4) + (-2 if r == 3 else 1)).head(t + hold, nod=pick(1, 0, -4))
        t += hold + move
    for s in (L, R):
        a.suit(s, g[s])
    end = len(word) * (hold + move)
    a.head(end, yaw=0).head(end + .25, yaw=pick(9, 0, 6), nod=pick(2, 0, -5)).head(end + hold, yaw=pick(7, 0, 4)).head(n, yaw=0, nod=pick(1, 0, -4))
    staff = {s: HELD + "flag.glb" for s in (L, R)}
    return with_ends(b, a, pick(1.1, 0, .6), pick(1.0, 0, .6), held=[(staff[L], L, "staff", .25, .75), (staff[R], R, "staff", .25, .75)])


# ---------------------------------------------------------------- a crate
# How each of them is when the crate is on the floor: how far ahead it stands, and their squat.
LIFTS = {
    "bram": dict(floor=.46, up=-.60, ahead=-.21, pitch=47, bend=25, nod=8, knees=.35, toes=8),
    "sarr": dict(floor=.46, up=-.65, ahead=-.25, pitch=51, bend=28, nod=8, knees=.60, toes=14),
    "wilf": dict(floor=.45, up=-.66, ahead=-.24, pitch=50, bend=27, nod=8, knees=.35, toes=8),
}


@clip()
def Carry_Crate(b):
    n = pick(5.2, 5.0, 4.4)
    a = Act(b, "Carry_Crate", n, True, breaths=pick(2, 2, 2), sways=1, deep=pick(1.4, .8, 1.5))
    size, low = (.44, .30, .26), pick(.97, 1.01, 1.04)
    out = front(b, 0, low + .15, .12) + .165
    mid = Vector((0, out, low + size[2] / 2))

    def under(s, at):
        k = 1 if s == L else -1
        g, lean = grip(b, s, "under_crate"), math.radians(UNDER_CRATE["lean"])
        spot = at + Vector((k * UNDER_CRATE["out"], UNDER_CRATE["ahead"], CRATE["under"]))
        return a.palm(s, spot, (-math.sin(lean) * k, math.cos(lean), 0), (0, 0, 1), side(s, .9, -.8, -.5), g, along=g.point[1] / g.long, off=g.point[2] - g.thick)
    a.body(0, ahead=-.018, pitch=-4, up=-.012).back(0, bend=pick(-3, -2, -6)).head(0, nod=pick(5, 3, 6), yaw=0)
    hitch = n * .58
    a.body(hitch, up=-.012, pitch=-4).body(hitch + .18, up=-.030, pitch=-3).body(hitch + .38, up=.0, pitch=-5).body(hitch + .7, up=-.012, pitch=-4)
    a.head(n * .3, yaw=pick(7, 0, -9), nod=2).head(hitch + .2, nod=pick(9, 5, 11), yaw=0)
    for s in (L, R):
        a.hand(s, 0, under(s, mid))
    lift = lambda t: (0, 0, -.018 * rig.smooth(hitch, hitch + .18, t) * (1 - rig.smooth(hitch + .2, hitch + .4, t)) + .022 * rig.smooth(hitch + .2, hitch + .4, t) * (1 - rig.smooth(hitch + .42, hitch + .75, t)))  # noqa: E731
    a.extra = {L: lift, R: lift}
    crate = {"size": size}

    def ends(name, much, up):
        """Down to it, hold of it, and up by the legs; or the other way about."""
        e = Act(b, name, much)
        # Stood on its runners, which leave room for the hands.
        low = LIFTS[b.who]
        floor = Vector((0, low["floor"], -CRATE["runner"][2]))
        knee = Vector((0, pick(.46, .55, .45), pick(.66, .72, .72)))
        q = (lambda share: much * share) if up else (lambda share: much * (1 - share))
        keys = [(0, {}, {}, {}), (.18, dict(up=-.12, ahead=-.08, pitch=18), dict(bend=14), dict(nod=18)),
                (.38, dict(up=low["up"], ahead=low["ahead"], pitch=low["pitch"]), dict(bend=low["bend"]), dict(nod=low["nod"])),
                (.49, dict(up=low["up"], ahead=low["ahead"], pitch=low["pitch"]), dict(bend=low["bend"]), dict(nod=low["nod"] - 3)),
                (.68, dict(up=-.33, ahead=pick(-.17, -.23, -.17), pitch=pick(25, 38, 25)), dict(bend=pick(14, 18, 14)), dict(nod=6)),
                (.79, dict(up=-.14, ahead=-.085, pitch=10), dict(bend=5), dict(nod=6)),
                (.88, dict(up=-.01, ahead=-.025, pitch=-5), dict(bend=-5), dict(nod=6)), (1, *[first[k] for k in ("body", "back", "head")])]
        for share, body, back, head in sorted(keys, key=lambda k: q(k[0])):
            e.body(q(share), **dict(rig.BODY, **body)).back(q(share), **dict(rig.BACK, **back)).head(q(share), **dict(rig.HEAD, **head))
        feet = {L: dict(rig.FOOT, kl=low["knees"], yaw=low["toes"]), R: dict(rig.FOOT, kl=-low["knees"], yaw=-low["toes"])}
        for s in (L, R):
            e.hand(s, q(0), e.start(s))
            reach = e.wrist(s, side(s, pick(.30, .345, .30), .27, .66), (-.25 if s == L else .25, .6, -.8), (-1 if s == L else 1, 0, .2), side(s, .9, -.7, 0), grip(b, s, "draped"))
            e.hand(s, q(.27), reach)
            if is_("sarr"):
                # Straight in from the side, so that her cuff clears the crate's edge.
                e.hand(s, q(.36), under(s, floor + Vector(side(s, .06, 0, 0))))
            for share, at in ((.41, floor), (.50, floor), (.68, knee), (.90, mid), (1, mid)):
                e.hand(s, q(share), under(s, at))
        e.stage = a.stage
        e.carries = [(q(x), p) for x, p in ((.50, floor), (.68, knee), (.90, mid), (1, mid))]
        return e
    first = {k: dict(v.around(0)[0][1]) for k, v in a.tracks().items()}
    a.crate = crate
    to, off = ends("Carry_Crate_Down", pick(2.5, 2.2, 1.9), True), ends("Carry_Crate_Up", pick(2.4, 2.1, 1.8), False)
    # It rides on both hands; it is hung from the right.
    where = under(R, mid).at.inverted() @ mark(mid, (0, 0, 1), (0, 1, 0))
    for act, since, until in ((to, to.length * .45, 1e9), (a, -1, 1e9), (off, -1, off.length * .55)):
        act.held.append(dict(thing=HELD + "crate.glb", side=R, at=where, since=since, until=until, size=1, turned=Matrix()))
    return [to, a, off]


# ---------------------------------------------------------------- to one another
def brow(a, t, hand, fingers, palm, out=0.0, grown=(0, 0, 0)):
    """The right hand with its first fingertip at the brow, as the head is then."""
    b = a.b
    g = grip(b, R, hand)
    tip = g.local(g.chain("Index", g.turns["Index"])[2][1])
    hold = a.wrist(R, (0, 0, 0), fingers, palm, (-1, -.15, -.45), hand)
    hold.fingers = g.fingers()
    turned = hold.at.to_3x3()
    at = rides(a, t, "Head", face(b)["brow"]) + Vector((-.022 - out, .006, .004)) + Vector(grown)
    hold.at = Matrix.Translation(rig.P(*at) - turned @ Vector(tip)) @ turned.to_4x4()
    return hold


def rising(a):
    """On its way up in front of the shoulder, so the palm turns over the way a wrist does."""
    return a.wrist(R, (-pick(.33, .30, .31), .19, pick(1.14, 1.18, 1.22)), (.30, .62, .72), (.78, .12, -.55), (-.9, -.6, -.6), grip(a.b, R, "draped"))


@clip()
def Salute(b):
    a = Act(b, "Salute", pick(2.1, 1.9, 2.5), breaths=0)
    end = a.length
    a.hand(L, 0, a.start(L)).hand(R, 0, a.start(R))
    if is_("bram"):
        # Two fingers to the edge of his hat and off again, and a nod with it.
        a.head(.25).head(.75, nod=6, tilt=-4, yaw=-3).head(1.15, nod=9, tilt=-4).head(1.7, nod=0, tilt=0, yaw=0)
        a.back(.2).back(.8, bend=3, turn=-3).back(1.5, bend=1).back(end, bend=0, turn=0)
        a.hand(R, .12, a.start(R)).hand(R, .42, rising(a)).hand(R, .72, brow(a, .72, "two", (.50, .22, .82), (.78, .15, -.45), .006, (0, -.008, .004)))
        a.hand(R, .92, brow(a, .92, "two", (.50, .22, .82), (.78, .15, -.45), .006, (0, -.008, .004))).hand(R, 1.22, brow(a, 1.2, "two", (.25, .55, .80), (.5, .75, -.5), .10, (0, .13, .01)))
        a.hand(R, 1.58, rising(a)).hand(R, 2.05, a.start(R))
    elif is_("sarr"):
        # Up by the shortest way, held, and down.
        a.head(.1).head(.42, nod=-1).head(1.3, nod=-1).head(end, nod=0)
        a.back(.05).back(.4, bend=-2).back(1.25, bend=-2).back(end, bend=0)
        up = brow(a, .5, "straight", (.68, .44, .58), (.62, .05, -.78), .018, (0, -.014, .010))
        a.hand(R, .06, a.start(R)).hand(R, .42, up).hand(R, 1.22, up).hand(R, 1.72, a.start(R))
    else:
        # Everything to attention at once, past the mark and back, and held until somebody lets him stop.
        a.body(.04).body(.22, up=-.012).body(.34, up=.004).body(.5, up=0)
        a.back(.05).back(.30, bend=-7, shrug=3).back(2.0, bend=-6, shrug=2).back(end, bend=0, shrug=0)
        a.head(.05).head(.34, nod=-8).head(1.9, nod=-6).head(1.45, yaw=0).head(1.62, yaw=-9).head(1.8, yaw=0).head(end, nod=0)
        at = ((.66, .42, .60), (.66, .05, -.75))
        peak = (.024, (0, -.014, .022))
        a.hand(R, .03, a.start(R)).hand(R, .23, rising(a)).hand(R, .37, brow(a, .37, "straight", *at, .024, (.010, -.010, .040))).hand(R, .50, brow(a, .50, "straight", *at, *peak)).hand(R, 1.95, brow(a, 1.95, "straight", *at, *peak)).hand(R, 2.14, rising(a)).hand(R, 2.40, a.start(R))
        a.hand(L, .05, a.start(L)).hand(L, .30, a.wrist(L, (b.stands["LeftHand"].x - .01, -b.stands["LeftHand"].y - .005, b.stands["LeftHand"].z - .018), (-.02, .02, -1), (-1, 0, 0), (.6, -1, .1), grip(b, L, "straight"))).hand(L, 1.9, a.wrist(L, (b.stands["LeftHand"].x - .01, -b.stands["LeftHand"].y - .005, b.stands["LeftHand"].z - .018), (-.02, .02, -1), (-1, 0, 0), (.6, -1, .1), grip(b, L, "straight"))).hand(L, 2.35, a.start(L))
    return a


# The log book goes over at [GIVEN], with both of them holding it from a little before to a little after: the
# giver's Report and the taker's Receive begin together, and they stand [APART] from one another.
APART, GIVEN, BOOK = .96, 3.12, HELD + "log_book.glb"
OVER_AT, OVER_UP = .055, 1.10


def over(a, s, grip_, ahead=0.0, up=0.0, pole=(.7, -.8, -.5)):
    """The hand on the book where it changes hands, halfway between them."""
    k = 1 if s == L else -1
    along = (0, 1, 0) if grip_.holds.to_3x3().col[1].y > 0 else (0, -1, 0)
    return a.grasp(s, mark((k * OVER_AT, APART / 2 + ahead, OVER_UP + up), along, (0, 0, 1)), side(s, *pole), grip_)


def hip_pocket(a, s, grip_):
    """The hand behind the hip, palm to it, where the log is kept in the back of the belt."""
    b, k = a.b, 1 if s == L else -1
    up = b.stands["Hips"].z + .07
    hold = a.wrist(s, (k * .165, -rear(b, k * .12, up - .08) - .072, up), (-k * .35, .02, -1), (-k * .25, 1, .05), side(s, .9, -1, .2), grip_)
    return with_the(b, hold, "hips")


def round_the_side(a, s, grip_):
    k = 1 if s == L else -1
    return a.wrist(s, side(s, pick(.365, .345, .325), .02, .96), (.02 * k, .62, -.78), (-k, .25, .45), side(s, .8, -1, .1), grip_)


def past_the_hip(a, s, grip_):
    """Between the two, clear of the hip and whatever hangs on it."""
    b, k = a.b, 1 if s == L else -1
    up = b.stands["Hips"].z + .07
    return a.wrist(s, side(s, pick(.370, .355, .325), -.11, up + .02), (.10 * k, .20, -1), (-k, .55, .20), side(s, .9, -1, .15), grip_)


def at_the_belt(a, s, grip_, up=0.0):
    """Carried flat before them, ready."""
    b, k = a.b, 1 if s == L else -1
    ahead = front(b, 0, 1.03, .10)
    return a.wrist(s, side(s, pick(.205, .190, .185), ahead + .010, 1.03 + up), (-.62 * k, .78, .06), (-.10 * k, -.16, 1), side(s, .8, -.9, -.2), grip_)


@clip()
def Report(b):
    """What the night was, and the log held out for the next to take."""
    a = Act(b, "Report", pick(5.2, 4.7, 4.6), breaths=pick(2, 1, 2), deep=.8)
    end, book = a.length, grip(b, L, "book")
    # The left hand has the log: out of the back of the belt, held ready, held out, and let go.
    begins, out_, ready, offers, there = pick((.15, .62, 1.55, 2.25, 2.95), (.08, .46, 1.10, 2.45, 2.92), (.04, .34, .84, 2.20, 2.66))
    a.hand(L, 0, a.start(L)).hand(L, begins, a.start(L)).hand(L, out_, hip_pocket(a, L, book)).hand(L, out_ + .12, hip_pocket(a, L, book))
    a.hand(L, out_ + .12 + (ready - out_ - .12) * .26, past_the_hip(a, L, book)).hand(L, out_ + .12 + (ready - out_ - .12) * .54, round_the_side(a, L, book)).hand(L, ready, at_the_belt(a, L, book)).hand(L, offers, at_the_belt(a, L, book, -.01))
    if is_("wilf"):
        # Too far, and back to where it can be reached.
        a.hand(L, there, over(a, L, book, .035, .020)).hand(L, there + .20, over(a, L, book))
    else:
        a.hand(L, there, over(a, L, book))
    a.hand(L, 3.30, over(a, L, book))
    away = over(a, L, book, -.050, -.035)
    a.hand(L, pick(3.62, 3.52, 3.46), away.but(fingers=grip(b, L, "flat").fingers())).hand(L, end - pick(.25, .25, .35), a.start(L))
    if is_("wilf"):
        # Round the satchel on the way down, not through it.
        a.hand(L, 3.86, a.wrist(L, (.335, .13, .97), (-.05, .55, -.85), (-1, 0, -.1), (.9, -.8, -.2), grip(b, L, "draped")))
    a.holds(BOOK, L, book, since=out_ + .06, until=GIVEN + .04)
    a.hand(R, 0, a.start(R))
    if is_("bram"):
        # A loose hand at the sea, as it was all night, and a shrug for the rest.
        sea = a.wrist(R, (-.36, .27, 1.16), (-.42, .85, .18), (.62, .10, -.75), (-.5, -.7, -1), grip(b, R, "draped"))
        swept = a.wrist(R, (-.45, .19, 1.15), (-.74, .62, .10), (.45, .30, -.80), (-.4, -.7, -1), grip(b, R, "draped"))
        a.hand(R, .45, a.start(R)).hand(R, 1.05, sea).hand(R, 1.65, swept).hand(R, 1.95, swept).hand(R, 2.85, a.start(R))
        a.head(.2).head(.55, nod=8, yaw=5).head(1.0, yaw=-22, nod=-2).head(1.85, yaw=-26).head(2.45, yaw=0, nod=8).head(2.95, nod=5, tilt=4).head(3.6, nod=7, tilt=4).head(4.5, tilt=0, nod=0)
        a.back(.2).back(.6, turn=7, bend=3).back(1.2, turn=-8, bend=1).back(1.9, turn=-9, shrug=0).back(2.3, turn=-2, shrug=5).back(2.95, turn=-7, bend=8, shrug=0).back(3.3, turn=-7, bend=8).back(4.3, turn=0, bend=0)
        a.body(.3).body(1.2, left=-.018, roll=-1, yaw=-4).body(2.0, left=-.018, roll=-1, yaw=-4).body(2.95, left=.0, roll=0, yaw=0, ahead=.014, pitch=2).body(3.4, ahead=.014, pitch=2).body(end, left=0, ahead=0, pitch=0)
    elif is_("sarr"):
        # The other hand behind, three facts, and a nod to finish.
        round_ = with_the(b, a.wrist(R, (-.30, -.09, 1.0), (.25, -.5, -.85), (.4, -.9, .3), (-1, -.4, 0), grip(b, R, "draped")), "chest")
        a.hand(R, .20, a.start(R)).hand(R, .50, round_).hand(R, .90, small_of_back(a, R)).hand(R, 3.55, small_of_back(a, R)).hand(R, 3.95, round_).hand(R, 4.45, a.start(R))
        a.head(.3, yaw=0).head(.95, nod=7, yaw=3).head(1.25, nod=-1, yaw=0).head(1.55, nod=3).head(1.8, nod=-1).head(2.15, yaw=-9).head(2.55, yaw=0, nod=-1).head(3.0, nod=6).head(3.4, nod=4).head(3.85, nod=-1).head(4.15, nod=6).head(end, nod=0)
        a.back(.2).back(.8, bend=-3, turn=3).back(2.4, bend=-3, turn=0).back(2.92, bend=3, turn=-4).back(3.35, bend=3, turn=-4).back(end, bend=0, turn=0)
        a.body(.3).body(2.4).body(2.92, ahead=.010, pitch=1).body(3.35, ahead=.010, pitch=1).body(end, ahead=0, pitch=0)
    else:
        # Each item chopped off with a stiff hand, and one remembered late.
        def chop(up, ahead=0.0):
            return a.wrist(R, (-.20, .29 + ahead, up), (.06, 1, .30), (1, 0, 0), (-.7, -.8, -.6), grip(b, R, "straight"))
        a.hand(R, .50, a.start(R)).hand(R, .84, chop(1.18))
        for t in (1.00, 1.36, 1.72):
            a.hand(R, t, chop(1.08, .03)).hand(R, t + .07, chop(1.095, .03)).hand(R, t + .22, chop(1.18))
        finger = a.wrist(R, (-.20, .25, 1.19), (.08, .45, 1), (.85, .55, -.3), (-.7, -.8, -.6), grip(b, R, "point"))
        a.hand(R, 2.20, finger).hand(R, 2.42, finger).hand(R, 2.98, a.start(R))
        a.back(.05).back(.4, bend=-4, turn=4).back(1.0, bend=-6, turn=0).back(2.2, bend=-5).back(2.66, bend=9, turn=-5).back(3.3, bend=6, turn=-4).back(3.9, bend=-5, turn=0).back(end, bend=0)
        a.head(.3, nod=8, yaw=8).head(.8, nod=-6, yaw=0).head(1.02, nod=-1).head(1.2, nod=-6).head(1.38, nod=-1).head(1.56, nod=-6).head(1.74, nod=-1).head(1.96, nod=-9, yaw=10).head(2.2, nod=-3, yaw=0).head(2.66, nod=8).head(3.0, nod=-2).head(3.3, nod=6).head(3.8, nod=-5).head(end, nod=0)
        a.body(.2).body(2.05, up=0).body(2.2, up=.006).body(2.66, up=0, ahead=.018, pitch=3).body(3.3, ahead=.010, pitch=2).body(3.8, ahead=0, pitch=0)
    return a


@clip()
def Receive(b):
    """Hears them out, takes the log as it is held out, has a look at it, and puts it in the back of the belt."""
    a = Act(b, "Receive", pick(6.0, 5.6, 5.3), breaths=2, sways=1, deep=.8)
    end, book = a.length, grip(b, R, "taken")
    begins, near, looks, kept = pick((2.15, 4.00, 4.60, 5.25), (2.35, 3.85, 4.35, 4.92), (1.95, 3.62, 4.15, 4.68))
    under = over(a, R, book, -.055, -.040).but(fingers=grip(b, R, "flat").fingers())
    a.hand(L, 0, a.start(L)).hand(R, 0, a.start(R)).hand(R, begins, a.start(R)).hand(R, 2.72, under).hand(R, 2.98, over(a, R, book)).hand(R, 3.34, over(a, R, book))
    a.hand(R, near, at_the_belt(a, R, book, .05)).hand(R, looks, at_the_belt(a, R, book, .05)).hand(R, looks + (kept - looks) * .46, round_the_side(a, R, book)).hand(R, looks + (kept - looks) * .74, past_the_hip(a, R, book)).hand(R, kept, hip_pocket(a, R, book)).hand(R, kept + .10, hip_pocket(a, R, book)).hand(R, end - .05, a.start(R))
    a.holds(BOOK, R, book, since=GIVEN, until=kept + .06)
    lean = pick(8, 4, 11)
    a.back(begins - .1).back(2.90, bend=lean, turn=6).back(3.34, bend=lean, turn=6).back(near, bend=pick(4, 2, 0), turn=0).back(looks, bend=pick(4, 2, 2)).back(kept, bend=pick(-2, -2, -4), turn=-7).back(end, bend=0, turn=0)
    a.body(begins).body(2.92, ahead=pick(.020, .010, .022), pitch=2).body(3.34, ahead=pick(.020, .010, .022), pitch=2).body(near, ahead=0, pitch=0)
    if is_("bram"):
        # Nods along, slowly; the weight goes over while he listens.
        a.head(.5).head(.95, nod=7, tilt=2).head(1.4, nod=0, tilt=3).head(1.9, nod=6).head(2.9, nod=10, tilt=0).head(3.35, nod=8).head(4.0, nod=17, yaw=3).head(4.55, nod=16).head(5.0, nod=0, yaw=0).head(5.3, nod=6).head(end, nod=0)
    elif is_("sarr"):
        a.head(1.2, nod=0).head(1.45, nod=5).head(1.75, nod=0).head(2.4, nod=0).head(2.95, nod=6).head(3.3, nod=2).head(3.9, nod=18, yaw=4).head(4.35, nod=18, yaw=4).head(4.75, nod=-1, yaw=0).head(end, nod=0)
    else:
        # A nod for every item; then both hands for it, and a bow.
        a.head(.3, nod=-5).head(1.05, nod=5).head(1.2, nod=-4).head(1.42, nod=5).head(1.57, nod=-4).head(1.78, nod=5).head(1.95, nod=-4).head(2.75, nod=8).head(3.1, nod=14).head(3.4, nod=-2).head(3.75, nod=16, yaw=3).head(4.15, nod=15).head(4.5, nod=-5, yaw=0).head(end, nod=0)
        palm = a.palm(L, (.050, front(b, 0, 1.03, .10) + .135, 1.03 + .05 + .004), (-.75, .66, .04), (0, -.05, 1), (.8, -.8, -.3), grip(b, L, "flat"), along=1.1)
        a.hand(L, 3.20, a.start(L)).hand(L, near + .05, palm).hand(L, looks - .08, palm).hand(L, looks + .55, a.start(L))
    return a


# ---------------------------------------------------------------- habits
@clip("wilf")
def Tug_Jacket(b):
    a = Act(b, "Tug_Jacket", 1.9)
    # Measured on him: the hem's edge is .822 up, and 14 cm out from his middle its front is 104 mm ahead, facing out
    # and ahead, 13 mm thick, with 33 mm between it and his trousers for his fingers.
    for s, late in ((L, .03), (R, 0)):
        k = 1 if s == L else -1
        g = grip(b, s, "hem")

        def hem(down, off=0.0, open_=False):
            at = (k * (.140 + .6 * off), .104 + .8 * off, .822 - down)
            # Open, the hand is upright in front of the cloth, or its fingers would go through it.
            c, n = (.72, .69) if open_ else (1, 0)
            along, out = (-k * .22 * c + k * .6 * n, .05 * c + .8 * n, -c), (-.6 * k * c - k * .22 * n, -.8 * c, -n)
            hold = a.grasp(s, mark(at, along, out), side(s, 1, -.9, .1), g)
            return hold.but(fingers=grip(b, s, "draped").fingers()) if open_ else hold
        # Open and ahead of it, closed on it, a sharp pull down, held, a little given back, and again.
        a.hand(s, 0, a.start(s)).hand(s, .05 + late, a.start(s)).hand(s, .36 + late, hem(.020, .032, True)).hand(s, .52 + late, hem(.002, .003)).hand(s, .64 + late, hem(.002, .003))
        a.hand(s, .76 + late, hem(.034, .003)).hand(s, .84 + late, hem(.034, .003)).hand(s, .98 + late, hem(.006, .003)).hand(s, 1.06 + late, hem(.006, .003)).hand(s, 1.18 + late, hem(.036, .003)).hand(s, 1.27 + late, hem(.036, .003))
        a.hand(s, 1.45 + late, hem(.040, .030, True)).hand(s, 1.84 + late, a.start(s))
    a.head(.05).head(.35, nod=15).head(.55, nod=13).head(.95, nod=-7).head(1.2, nod=-7, yaw=0).head(1.35, yaw=7).head(1.55, yaw=0, nod=-3).head(1.9, nod=0)
    # His shoulders go down with each pull, since the cloth can't.
    a.back(.1).back(.42, bend=7).back(.64, bend=7, shrug=1).back(.77, bend=9, shrug=-8).back(.86, bend=9, shrug=-8).back(1.0, bend=7, shrug=-1).back(1.07, bend=7, shrug=-1).back(1.19, bend=9, shrug=-9).back(1.34, bend=8, shrug=-9).back(1.62, bend=-3, shrug=0).back(1.9, bend=0)
    a.body(.1).body(.5, up=-.003).body(.64, up=-.003).body(.76, up=-.015).body(.86, up=-.015).body(1.0, up=-.004).body(1.07, up=-.004).body(1.19, up=-.017).body(1.30, up=-.017).body(1.65, up=0)
    return a


@clip("sarr")
def Check_Compass(b):
    a = Act(b, "Check_Compass", 4.8, breaths=1, deep=.6)
    g = grip(b, R, "compass")
    pocket = (-.155, front(b, -.155, .93, .03), .93)
    at_it = a.wrist(R, (pocket[0] - .035, pocket[1] + .030, pocket[2] + .085), (.30, -.05, -1), (.25, -1, 0), (-1, -.7, .1), grip(b, R, "draped"))
    out = a.wrist(R, (pocket[0] - .03, pocket[1] + .085, pocket[2] + .11), (.45, .5, -.6), (.6, -.5, .5), (-1, -.7, -.1), g)
    read = a.wrist(R, (-.100, .250, 1.205), (.62, .78, .10), (-.05, -.40, 1), (-.85, -.65, -.75), g)
    turned = a.wrist(R, (-.080, .262, 1.205), (.48, .87, .10), (-.05, -.40, 1), (-.85, -.65, -.75), g)
    a.hand(R, 0, a.start(R)).hand(R, .15, a.start(R)).hand(R, .55, at_it).hand(R, .80, at_it).hand(R, 1.05, out).hand(R, 1.55, read).hand(R, 2.3, read).hand(R, 2.75, turned).hand(R, 3.35, turned)
    a.hand(R, 3.80, out).hand(R, 4.02, at_it).hand(R, 4.18, at_it).hand(R, 4.68, a.start(R))
    a.hand(L, 0, a.start(L))
    a.head(.1).head(.5, nod=9, yaw=-4).head(1.0, nod=14, yaw=-5).head(1.6, nod=35, yaw=-5).head(2.2, nod=35, yaw=-4)
    # Up along the bearing, and down once more to be sure of it.
    a.head(2.65, nod=-1, yaw=9).head(3.05, nod=-1, yaw=10).head(3.35, nod=33, yaw=-4).head(3.7, nod=13).head(4.1, nod=0, yaw=0)
    a.back(.1).back(.6, turn=-3, bend=1).back(1.55, turn=0, bend=5).back(2.3, bend=5).back(2.75, bend=0, turn=3).back(3.4, bend=3, turn=0).back(4.3, bend=0)
    a.held.append(dict(thing=HELD[:-len("watch_props/")] + "watch_house/compass.glb", side=R, at=g.holds.copy(), since=.95, until=3.95, size=1, turned=Matrix()))
    return a
