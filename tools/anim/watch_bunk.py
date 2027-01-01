"""The garrison's clips in their bunks (watch_clips.py): getting in, asleep, and getting out.

They are made where the bed really is, with the sleeper sitting on its edge, and then the game's own
carrying of the body from the floor to the mattress (BedRest) is taken back out of every frame, so the two
together put the body exactly where it was made.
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


def carried(share):
    """What the game does to the whole body by a share of getting in."""
    over = smooth(*SWING, share)
    return Matrix.Translation(P(0, -BED, SEAT) * over) @ Quaternion((0, 0, 1), math.radians(90) * over).to_matrix().to_4x4()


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
        c = dict(body=dict(rig.BODY, **body), back=dict(rig.BACK, **back), head=dict(rig.HEAD, **head), feet={s: dict(FOOT, **f) for s, f in feet.items()}, first=(L, R),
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
    if is_("bram"):
        # Folded on the top of his belly.
        return {L: on_body(a, L, .055, waist + .275, (-1, 0, -.12), hand="draped", pole=(1, -.6, -.4)),
                R: on_body(a, R, -.045, waist + .215, (1, 0, .05), hand="draped", pole=(1, -.6, -.4), off=.004)}
    if is_("sarr"):
        return {L: on_body(a, L, .035, waist + .195, (-1, 0, -.02), hand="flat", pole=(1, -.5, -.3)),
                R: on_body(a, R, -.035, waist + .205, (1, 0, -.02), hand="flat", pole=(1, -.5, -.3), off=.024)}
    # Both hands up by his chin, in the crook of himself.
    up = b.stands["Spine"].z
    low = a.wrist(R, (-.035, .205, up + .07), (.25, .28, 1), (1, -.15, .1), (-.5, .55, -1), grip(b, R, "draped"))
    top = a.wrist(L, (.055, .215, up + .03), (-.35, .25, 1), (-1, -.2, .1), (.35, .7, -1), grip(b, L, "draped"))
    m = b.idle["Spine"].inverted()
    return {s: h.but(at=m @ h.at, pole=m.to_3x3() @ h.pole, goes="chest") for s, h in ((L, top), (R, low))}


@clip()
def Sleep(b):
    n = pick(12.9, 13.2, 11.4)
    a = Act(b, "Sleep", n, True, breaths=3, deep=pick(3.2, 1.6, 2.0))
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
    a.views = BED_VIEWS
    a.stage.append(("box", (.85, 2.0, .1), (0, 0, -.05), (.7, .65, .55, 1)))
    a.stage.append(("box", (.52, .36, .06), (0, -.74, .03), (.85, .82, .75, 1)))
    return a


BED_VIEWS = [((0, -.2, .15), 1.0, 0, 80), ((0, -.2, .15), 1.0, -90, 8)]
ROOM_VIEWS = [((0, -.35, .8), 1.05, 15, 15), ((0, -.35, .8), 1.05, -75, 15)]


def room(a):
    a.stage.append(("box", (2.0, .85, .1), (0, -BED, SEAT - .05), (.7, .65, .55, 1)))
    a.stage.append(("box", (2.0, .035, .44), (0, -BED + .48, .26), (.5, .3, .2, 1)))
    a.stage.append(("box", (.06, .99, .70), (1.0, -BED, .37), (.5, .3, .2, 1)))
    a.stage.append(("box", (.36, .52, .06), (-.74, -BED, SEAT + .03), (.85, .82, .75, 1)))
    a.views = ROOM_VIEWS
    return a


def getting_in(b, n):
    """In the room's own space, [n] seconds long: sat on the edge, legs up and round, and down."""
    a = Act(b, "Sleep_Down", n)
    down = seated(b)[0]["up"]
    body, back, head, feet = asleep(a)
    rest = sleeping_hands(a)
    hips = b.stands["Hips"]
    lies = carried(1.0) @ Vector((hips.x, hips.y, hips.z + body["up"]))
    at = dict(left=lies.x - hips.x, ahead=-(lies.y - hips.y), up=lies.z - hips.z)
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
    for s in (L, R):
        stay = .27 if s == L else .22
        a.hand(s, 0, a.start(s)).hand(s, k(.05), a.start(s)).hand(s, k(.17), on_thigh(a, s, k(.17), back=.14)).hand(s, k(stay), on_thigh(a, s, k(stay), back=.14))
    # The right hand goes down on the mattress behind, and lets them down by it.
    a.hand(R, k(.41), a.palm(R, (-.28, -.35, SEAT), (-.85, .3, -.05), (0, 0, -1), (-.3, -1, .25), grip(b, R, "flat")))
    a.hand(R, k(.51), a.palm(R, (-.32, -.43, SEAT), (-1, .2, -.05), (0, 0, -1), (-.2, -1, .2), grip(b, R, "flat")))
    a.hand(L, k(.36), on_thigh(a, L, k(.36), back=.14))
    # Off the mattress and over their own front, not straight through themselves.
    over = a.wrist(R, (-.19, front(b, -.1, b.stands["Spine01"].z) + .13, b.stands["Spine01"].z - .04), (.75, .55, .1), (.35, -.9, -.1), (-1, -.3, -.5), grip(b, R, "draped"))
    m = b.idle["Spine"].inverted()
    beside = a.wrist(R, (-.33, .02, b.stands["Spine01"].z - .10), (-.10, .90, -.10), (.80, -.1, -.6), (-.8, -1, -.2), grip(b, R, "draped"))
    a.hand(R, k(.65), beside.but(at=m @ beside.at, pole=m.to_3x3() @ beside.pole, goes="chest"))
    a.hand(R, k(.77), over.but(at=m @ over.at, pole=m.to_3x3() @ over.pole, goes="chest"))
    a.hand(L, k(.90), rest[L]).hand(R, k(.89), rest[R])
    return room(a)


@clip()
def Sleep_Down(b):
    a = getting_in(b, pick(4.6, 4.0, 3.1))
    a.carried = carried
    return a


@clip()
def Sleep_Up(b):
    """The way they got in, the other way about, with a while spent sat on the edge before standing."""
    whole = getting_in(b, pick(4.6, 4.0, 3.1))
    a = Act(b, "Sleep_Up", pick(4.9, 3.8, 3.0))

    def back_to(t):
        # A slow start, and a stop sitting on the edge of the bed.
        u = t / a.length
        marks = ((0, 1), (.10, .965), (.38, .62), (.56, .355), (pick(.72, .64, .62), .30), (1, 0))
        for (u0, s0), (u1, s1) in zip(marks, marks[1:]):
            if u <= u1:
                i = marks.index((u1, s1))
                before, after = marks[max(0, i - 2)], marks[min(len(marks) - 1, i + 1)]
                return rig.between((before[0] if i > 1 else None, u0, u1, after[0] if i < len(marks) - 1 else None), (before[1], s0, s1, after[1]), (u - u0) / (u1 - u0)) * whole.length
        return 0.0
    a.pose = lambda t, warn=None: whole.pose(back_to(t), warn)
    a.carried = lambda share: carried(1 - share)
    return room(a)
