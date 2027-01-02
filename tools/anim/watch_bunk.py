"""The garrison's clips in their bunks (watch_clips.py): getting in, asleep, and getting out.

They are made where the bed really is, with the sleeper sitting on its edge, and then the game's own
carrying of the body from the floor to the mattress (BedRest) is taken back out of every frame, so the two
together put the body exactly where it was made.

Bram gets in with the pillow on his right. Sarr and Wilf have their bunks the other way about, with the
pillow on their left: what is said here is said for Bram's side, and [Bed] and [over] turn it round for them.
"""

import math

import numpy as np
from mathutils import Matrix, Quaternion, Vector

import watch_rig as rig
from watch_act import Act
from watch_hands import BED, L, R, SEAT, bones, clip, front, grip, is_, on_body, on_thigh, pick, seated, side
from watch_rig import FOOT, P, smooth

# When the game carries them over, in shares of the clip (BedRest.SWING).
SWING = (.35, .8)
# How high the pillow lifts a head, and how far a body settles into the mattress.
SINK = .012
# How far the front of a coat comes down on the legs of somebody lying flat, in degrees.
FLAT = 11


def way():
    """One for a pillow on their right, minus one for a pillow on their left."""
    return 1 if is_("bram") else -1


def sides():
    """The hands and feet that do what is said here of the left and of the right."""
    return (L, R) if way() > 0 else (R, L)


def over(v):
    """A place or a direction, on the side they get in from."""
    return (v[0] * way(), *v[1:])


def turned(said):
    """The same for a part of the body or a foot."""
    return {k: v * way() if k in ("left", "yaw", "roll", "spin", "turn", "side", "tilt", "kl") else v for k, v in said.items()}


class Bed(Act):
    """An act written for a pillow on their right, done the way round their own bunk is. [drapes] says how far
    down on the legs the front of a long coat has sunk, in degrees from how it hangs."""
    drapes = None

    def pose(self, t, warn=None):
        now = super().pose(t, warn)
        for n in ("LeftSkirt", "RightSkirt", "LeftSkirtLow", "RightSkirtLow"):
            if self.drapes is not None and n in now:
                hinge = self.b.head[n]
                now[n] = now[n] @ Matrix.Translation(hinge) @ Matrix.Rotation(math.radians(self.drapes(t)), 4, "X") @ Matrix.Translation(-hinge)
        return now

    def body(self, t, **said):
        return super().body(t, **turned(said))

    def back(self, t, **said):
        return super().back(t, **turned(said))

    def head(self, t, **said):
        return super().head(t, **turned(said))

    def feet(self, t, left=None, right=None):
        said = [None if f is None else turned(f) for f in (left, right)]
        return super().feet(t, *(said if way() > 0 else said[::-1]))


def carried(share):
    """What the game does to the whole body by a share of getting in."""
    much = smooth(*SWING, share)
    return Matrix.Translation(P(0, -BED, SEAT) * much) @ Quaternion((0, 0, 1), math.radians(90 * way()) * much).to_matrix().to_4x4()


def asleep(a, t=0.0):
    """Lying down, on the mattress at nought: the body, back, head, feet and hands."""
    b = a.b
    if is_("wilf"):
        # Curled on his side, his face to the room.
        body, back, head = dict(pitch=-90, spin=-82, yaw=-15), dict(bend=17, turn=0, side=0), dict(nod=12, tilt=-4, yaw=0, free=0)
        feet = {L: dict(own=1, ahead=.13, lift=.33, left=-.13, pitch=24), R: dict(own=1, ahead=.05, lift=.25, left=-.01, pitch=30)}
    elif is_("sarr"):
        body, back, head = dict(pitch=-90), dict(bend=5, turn=0, side=0), dict(nod=13, tilt=0, yaw=0, free=0)
        feet = {s: dict(own=1, left=-.045 if s == L else .045, ahead=.005, lift=.012, pitch=26) for s in (L, R)}
    else:
        body, back, head = dict(pitch=-90), dict(bend=8, turn=0, side=0), dict(nod=15, tilt=7, yaw=12, free=0)
        feet = {L: dict(own=1, left=.02, ahead=.07, lift=.05, yaw=14, pitch=30, kl=.5), R: dict(own=1, left=-.02, ahead=.01, lift=.02, yaw=-16, pitch=30)}
    key = b.who + " lies"
    if key not in LIES:
        l, r = sides()
        c = dict(body=dict(rig.BODY, **turned(body)), back=dict(rig.BACK, **turned(back)), head=dict(rig.HEAD, **turned(head)),
                 feet={l: dict(FOOT, **turned(feet[L])), r: dict(FOOT, **turned(feet[R]))}, first=(l, r),
                 hands={s: (rig.Track([(0, dict(hold=b.hangs[s]))], {}, 1, False), 0) for s in (L, R)})
        # Sarr's skirts spread under her, so it's her back and her seat that are laid on the bed.
        under = bones(b, "Hips", "Spine", "Spine01", "Spine02", "Shoulder") & (b.points[:, 2] > b.head["LeftUpLeg"].z - .02)
        low = float(np.percentile(b.skin_at(b.solve(c))[under][:, 2], 1.5))
        LIES[key] = -low - SINK
        print("SAY", b.who, "lies with hips", round(b.stands["Hips"].z + LIES[key], 3), "over the mattress", flush=True)
    return dict(body, up=LIES[key]), back, head, feet


LIES = {}


def sleeping_hands(a):
    b = a.b
    waist = b.stands["Hips"].z
    l, r = sides()

    def lies(s, left, up, fingers, hand, pole, off=0.0):
        return on_body(a, s, left * way(), up, over(fingers), hand=hand, pole=pole, off=off)
    if is_("bram"):
        # Folded on the top of his belly.
        return {l: lies(l, .055, waist + .275, (-1, 0, -.12), "draped", (1, -.6, -.4)),
                r: lies(r, -.045, waist + .215, (1, 0, .05), "draped", (1, -.6, -.4), .004)}
    if is_("sarr"):
        return {l: lies(l, .035, waist + .195, (-1, 0, -.02), "flat", (1, -.5, -.3)),
                r: lies(r, -.035, waist + .205, (1, 0, -.02), "flat", (1, -.5, -.3), .024)}
    # The under hand up by his chin, the upper one fallen before his chest.
    up = b.stands["Spine"].z
    low = a.wrist(r, over((-.050, .245, up + .125)), over((.20, .10, 1)), over((.85, -.45, .1)), over((-.5, .55, -1)), grip(b, r, "draped"))
    top = a.wrist(l, over((.050, .270, up - .05)), over((-.55, .55, .55)), over((-.9, -.35, -.2)), over((.35, .7, -1)), grip(b, l, "draped"))
    m = b.idle["Spine"].inverted()
    return {s: h.but(at=m @ h.at, pole=m.to_3x3() @ h.pole, goes="chest") for s, h in ((l, top), (r, low))}


@clip()
def Sleep(b):
    n = pick(12.9, 13.2, 11.4)
    a = Bed(b, "Sleep", n, True, breaths=3, deep=pick(4.2, 2.8, 3.2))
    body, back, head, feet = asleep(a)
    a.body(0, **body).back(0, **back).head(0, **head).feet(0, feet[L], feet[R])
    for s, hold in sleeping_hands(a).items():
        a.hand(s, 0, hold)
    if is_("bram"):
        # His head goes over, a little, and comes back.
        a.head(4.6, yaw=12, tilt=7).head(6.4, yaw=5, tilt=3, nod=14).head(9.6, yaw=6, tilt=4).head(n, **head)
    elif is_("wilf"):
        a.feet(5.0, feet[L], feet[R]).feet(5.3, dict(feet[L], ahead=.115, lift=.315)).feet(5.8, dict(feet[L], ahead=.135, lift=.335)).feet(7.2, feet[L])
        a.head(5.1, **head).head(5.6, nod=15, tilt=-3).head(7.4, **head)
    a.drapes = lambda t: FLAT
    a.views = BED_VIEWS
    a.stage.append(("box", (.85, 2.0, .1), (0, 0, -.05), (.7, .65, .55, 1)))
    a.stage.append(("box", (.52, .36, .06), (0, -.74, .03), (.85, .82, .75, 1)))
    return a


BED_VIEWS = [((0, -.2, .15), 1.0, 0, 80), ((0, -.2, .15), 1.0, -90, 8)]
ROOM_VIEWS = [((0, -.35, .8), 1.05, 15, 15), ((0, -.35, .8), 1.05, -75, 15)]


def room(a):
    a.stage.append(("box", (2.0, .85, .1), (0, -BED, SEAT - .05), (.7, .65, .55, 1)))
    a.stage.append(("box", (2.0, .035, .44), (0, -BED + .48, .26), (.5, .3, .2, 1)))
    a.stage.append(("box", (.06, .99, .70), (1.0 * way(), -BED, .37), (.5, .3, .2, 1)))
    a.stage.append(("box", (.36, .52, .06), (-.74 * way(), -BED, SEAT + .03), (.85, .82, .75, 1)))
    a.views = ROOM_VIEWS
    return a


def getting_in(b, n):
    """In the room's own space, [n] seconds long: sat on the edge, legs up and round, and down."""
    a = Bed(b, "Sleep_Down", n)
    down = seated(b)[0]["up"]
    body, back, head, feet = asleep(a)
    rest = sleeping_hands(a)
    hips = b.stands["Hips"]
    lies = carried(1.0) @ Vector((hips.x, hips.y, hips.z + body["up"]))
    at = dict(left=(lies.x - hips.x) * way(), ahead=-(lies.y - hips.y), up=lies.z - hips.z)
    spin, askew = body.get("spin", 0), 90 + body.get("yaw", 0)
    edge = dict(up=down + .004, ahead=-.36)

    def k(share):
        return share * n
    a.body(0).body(k(.05), up=-.015, pitch=4).body(k(.15), up=down * .5, ahead=-.20, pitch=24).body(k(.255), **edge, pitch=5).body(k(.34), **edge, pitch=-3)
    a.body(k(.47), left=at["left"] * .35, ahead=-.46, up=edge["up"] + .02, yaw=34, pitch=-19, roll=-5).body(k(.60), left=at["left"] * .8, ahead=at["ahead"] + .05, up=at["up"] * .6 + edge["up"] * .4 + .015, yaw=72, pitch=-46, roll=-4)
    a.body(k(.74), **at, yaw=90, pitch=-78, roll=0).body(k(.84), **at, yaw=(90 + askew) / 2, pitch=-90, spin=spin * .5).body(k(.94), **at, yaw=askew, pitch=-90, spin=spin)
    a.back(0).back(k(.07), bend=10).back(k(.17), bend=20).back(k(.28), bend=pick(18, 6, 12)).back(k(.36), bend=pick(20, 10, 14), side=-9).back(k(.50), bend=26, side=-16).back(k(.66), bend=26, side=-5).back(k(.82), bend=16, side=0).back(k(.95), **back)
    a.head(0, free=1).head(k(.08), nod=14, yaw=-10).head(k(.26), nod=10, yaw=0).head(k(.33), nod=14, yaw=-28).head(k(.40), nod=10, yaw=-12, free=1).head(k(.52), nod=14, yaw=0, tilt=0, free=0).head(k(.78), nod=20).head(k(.93), **head)
    for s in (L, R):
        late = 0 if s == L else .035
        side_ = feet[s]
        a.feet(k(.33 + late), **{"left" if s == L else "right": dict(FOOT)})
        for share, f in ((.39, dict(own=1, left=0, ahead=.40, lift=.38, pitch=8)), (.49, dict(own=1, left=0, ahead=.42, lift=.60, pitch=14)),
                         (.61, dict(own=1, ahead=.40, lift=.56, pitch=18)), (.77, dict(own=1, ahead=.20, lift=.16, pitch=26)), (.90, dict(FOOT, **side_))):
            a.feet(k(share + late), **{"left" if s == L else "right": f})
    l, r = sides()
    for s in (l, r):
        stay = .27 if s == l else .22
        a.hand(s, 0, a.start(s)).hand(s, k(.05), a.start(s)).hand(s, k(.17), on_thigh(a, s, k(.17), back=.14)).hand(s, k(stay), on_thigh(a, s, k(stay), back=.14))
    # The right hand goes down on the mattress behind, and lets them down by it.
    off = a.wrist(r, over((-.40, -.12, SEAT + .24)), over((-.45, .7, -.5)), over((-.3, 0, -1)), over((-.5, -1, .1)), grip(b, r, "draped"))
    a.hand(r, k(.275), off).hand(r, k(.335), a.palm(r, over((-.34, -.30, SEAT + .042)), over((-.85, .5, -.42)), over((-.42, 0, -.9)), over((-.4, -1, .2)), grip(b, r, "flat")))
    a.hand(r, k(.41), a.palm(r, over((-.30, -.35, SEAT + .042)), over((-.85, .3, -.42)), over((-.42, 0, -.9)), over((-.3, -1, .25)), grip(b, r, "flat")))
    a.hand(r, k(.51), a.palm(r, over((-.34, -.43, SEAT + .042)), over((-1, .2, -.42)), over((-.42, 0, -.9)), over((-.2, -1, .2)), grip(b, r, "flat")))
    for share in (.33, .36, .39, .42, .45, .48):
        a.hand(l, k(share), on_thigh(a, l, k(share), back=.14))
    # Off the mattress and over their own front, not straight through themselves.
    across = a.wrist(r, over((-.19, front(b, -.1, b.stands["Spine01"].z) + .13, b.stands["Spine01"].z - .04)), over((.75, .55, .1)), over((.35, -.9, -.1)), over((-1, -.3, -.5)), grip(b, r, "draped"))
    m = b.idle["Spine"].inverted()
    beside = a.wrist(r, over((-.33, .02, b.stands["Spine01"].z - .10)), over((-.10, .90, -.10)), over((.80, -.1, -.6)), over((-.8, -1, -.2)), grip(b, r, "draped"))
    a.hand(r, k(.65), beside.but(at=m @ beside.at, pole=m.to_3x3() @ beside.pole, goes="chest"))
    a.hand(r, k(.77), across.but(at=m @ across.at, pole=m.to_3x3() @ across.pole, goes="chest"))
    # And the other up over the knees as they come by, and down to where it sleeps.
    for share, off in ((.62, (0, -.12, .05)), (.78, (0, -.06, .02))):
        a.hand(l, k(share), rest[l].but(at=Matrix.Translation(off) @ rest[l].at))
    a.hand(l, k(.90), rest[l]).hand(r, k(.89), rest[r])
    a.drapes = lambda t: FLAT * smooth(.42, .80, t / n)
    return room(a)


@clip()
def Sleep_Down(b):
    a = getting_in(b, pick(4.6, 4.0, 3.1))
    a.carried = carried
    return a


@clip()
def Sleep_Up(b):
    """The way they got in, the other way about, with a while spent sat on the edge before standing."""
    whole = getting_in(b, pick(4.6, 4.0, 3.1)).ease()
    a = Bed(b, "Sleep_Up", pick(4.9, 3.8, 3.0))

    def back_to(t):
        # A slow start, and a stop sitting on the edge of the bed. Their boots come down only once the game has
        # all but finished carrying them off it: any sooner, it takes them for sunk in the floor and lifts them.
        u = t / a.length
        marks = ((0, 1), (.10, .965), (.42, .62), (.63, .362), (pick(.72, .72, .71), .30), (1, 0))
        for (u0, s0), (u1, s1) in zip(marks, marks[1:]):
            if u <= u1:
                i = marks.index((u1, s1))
                before, after = marks[max(0, i - 2)], marks[min(len(marks) - 1, i + 1)]
                return rig.between((before[0] if i > 1 else None, u0, u1, after[0] if i < len(marks) - 1 else None), (before[1], s0, s1, after[1]), (u - u0) / (u1 - u0)) * whole.length
        return 0.0
    a.pose = lambda t, warn=None: whole.pose(back_to(t), warn)
    a.carried = lambda share: carried(1 - share)
    return room(a)
