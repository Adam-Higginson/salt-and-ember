"""Supper at Nell's: three people who are alive while they listen. Made here in Blender, on their own rigs.

    blender -b --factory-startup --python tools/anim/table_clips.py -- MODEL_GLB POSES_JSON WHO OUT_FOLDER [--film] [CLIP ...]

WHO is nell, twin_boy or twin_girl. POSES_JSON is from tools/anim/sample_poses.tscn and needs Cal:0
and Sitting_Idle:0 (see opening_clips.py, whose body, curves and hands these are). Then, for each:

    py tools/character/clip.py add nell Bench_Bowl OUT_FOLDER/Bench_Bowl.glb --kind=meshy_fingers

    Nell    Bench_Bowl        both hands round her bowl, a breath, her weight from one side to the other (loops)
            Bench_Light       her right hand finds the little gold light and follows it in
            Bench_Light_Down  the hand opens, with nothing in it, and goes back to the bowl
    twins   Bench_Listen      one hand by the bowl and one round it (loops)
            Bench_Lean        in over the table on an elbow, to hear
            Bench_Lean_Hold   and staying there (loops)
            Bench_Stir        a slow, absent stir that stops and starts (loops)

The loops are all different lengths, so nobody at the table breathes in time with anybody else.
They are called Bench_ because CharacterModel sits everything of that name on the seat where
Sitting_Idle has it. It also moves a clip so that its first frame is over the seat, so the hips are
always at the same x and z on the first frame. A left hand that eats is moved by the game.
"""

import json
import math
import os
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import opening_clips as O  # noqa: E402

# Where each one's bowl stands and how far this side of it the table ends, as the game has them.
# `turn` is how the table lies to the body: a twin faces the bowl from a little to one side.
SEATS = {
    "nell": dict(bowl=Vector((0, .712, .39)), edge=.176, turn=0),
    "twin_boy": dict(bowl=Vector((-.005, .640, .168)), edge=.228, turn=0),
    "twin_girl": dict(bowl=Vector((-.002, .647, .180)), edge=.228, turn=0),
}
RIM, ROUND = .09, .117


# ---------------------------------------------------------------------- moving
def sampled(length, *parts):
    """Keys for the sum of `parts`: functions of the time, or keys."""
    count = int(round(length * 10))
    return [(k * length / count, sum(p(k * length / count) if callable(p) else O.curve(p, k * length / count)
                                     for p in parts)) for k in range(count + 1)]


def breath(length, count, high, late=0.0):
    """In quicker than out, with a rest at the bottom. `late` is seconds behind the first of it."""
    def at(t):
        u = ((t - late) / length * count) % 1.0
        return high * (O.ease(u / .40) if u < .40 else 1 - O.ease((u - .40) / .48))
    return at


def sway(length, *waves):
    """Slow drifts that come round with the loop: (how many, how far, where in it)."""
    return lambda t: sum(far * math.sin(2 * math.pi * (many * t / length + where)) for many, far, where in waves)


def wrap(length, keys):
    """Keys that go round."""
    out = {}
    for off in (-length, 0, length):
        for t, v in keys:
            out[round(t + off, 4)] = v
    return sorted(out.items())


def seated(body, length, say, **more):
    """A clip in the seat: hips where Sitting_Idle has them, feet where they are."""
    first, rest = body.clips["Sitting_Idle"][0], body.cal
    hips = first["Hips"][0]
    said = dict(face=0, x=0, z=0, y=0)
    said.update(say)
    for name, at in (("x", hips.x - rest["Hips"][0].x), ("z", hips.z - rest["Hips"][0].z), ("y", hips.y)):
        keys = sampled(length, said[name] if isinstance(said[name], list) else [(0, said[name])])
        off = keys[0][1] if name != "y" else 0
        said[name] = [(t, v - off + at) for t, v in keys]
    feet = {}
    for side in ("Left", "Right"):
        p, r = first[side + "Foot"]
        q = r @ rest[side + "Foot"][1].inverted()
        way = q @ O.AHEAD
        feet[side + "Foot"] = [(0, p.x, p.y, p.z, math.degrees(math.atan2(way.x, way.z)),
                                math.degrees(math.asin(max(-1, min(1, -way.y)))))]
    return dict(length=length, seat=True, say=said, **feet, **more, **{"from": [("Sitting_Idle", None, 1)]})


def by(bowl, x, y, z):
    """A place said from the middle of the foot of the bowl; any of the three may be keys."""
    return tuple([(t, v + off) for t, v in k] if isinstance(k, list) else k + off for k, off in zip((x, y, z), bowl))


# ---------------------------------------------------------------------- Nell
NELL_ROUND = {
    # Low on the bowl's sides, thumbs up, the fingers going on round the front of it.
    "Left": dict(at=(.146, .056, -.062), fingers=(-.42, .06, .9), palm=(-.9, -.12, -.42), elbow=(1, -.34, -.45), grip=.24),
    "Right": dict(at=(-.146, .050, -.074), fingers=(.36, .08, .93), palm=(.93, -.12, -.36), elbow=(-1, -.42, -.5), grip=.27),
}


def round_bowl(bowl, side, length=None, rub=0.0, where=0.0):
    """One of Nell's hands on her bowl, a thumb and fingers moving on the warm side of it."""
    h = NELL_ROUND[side]
    x, y, z = h["at"]
    grip = h["grip"]
    if rub:
        z = [(t, z + v) for t, v in sampled(length, sway(length, (2, rub, where), (3, rub * .5, where + .3)))]
        grip = [(t, grip + v) for t, v in sampled(length, sway(length, (2, .035, where + .2), (5, .02, where)))]
    return dict(held=1, wrist=by(bowl, x, y, z), fingers=h["fingers"], palm=h["palm"], elbow=h["elbow"], grip=grip)


def nell_at_rest(length, count):
    """What her back and shoulders do between one thing and the next: always breathing."""
    return dict(bend=[(0, 9)], swell=breath(length, count, 5.0, .12), shrug=breath(length, count, 3.4, .28),
                back=breath(length, count, -2.2))


def nell_bowl(body):
    length, bowl = 10.4, SEATS["nell"]["bowl"]
    r = nell_at_rest(length, 4)
    # Sat a little to her left; at 3.4 s she lifts, moves over, and lets herself down on the other side.
    over = lambda left, right: wrap(length, [(0, left), (3.3, left * .9), (4.25, right * 1.18), (5.0, right), (8.1, right * .9),
                                             (9.2, left * 1.12), (10.0, left)])
    say = dict(
        x=sampled(length, over(.010, -.012)),
        y=sampled(length, wrap(length, [(0, 0), (3.2, 0), (3.7, .007), (4.3, -.003), (5, 0), (8.0, 0), (8.6, .005), (9.2, -.002), (9.9, 0)])),
        tip=sampled(length, [(0, 3)], sway(length, (1, .8, .1))),
        roll=sampled(length, over(1.8, -2.0)),
        bend=sampled(length, r["bend"], r["back"], wrap(length, [(0, 0), (3.2, 0), (3.75, -4), (4.7, 2.2), (6, 0), (10.4, 0)])),
        lean=sampled(length, over(-2.6, 3.0), sway(length, (2, .5, .4))),
        twist=sampled(length, over(3.5, -4.0), sway(length, (3, .5, .15))),
        swell=sampled(length, r["swell"], wrap(length, [(0, 0), (3.2, 0), (3.8, 3), (4.9, -1), (6, 0), (10.4, 0)])),
        shrug=sampled(length, r["shrug"], wrap(length, [(0, 0), (3.3, 0), (3.95, 4), (5.1, -1.6), (6.4, 0), (10.4, 0)])),
        shrug_L=sampled(length, sway(length, (1, 1.2, .6))), shrug_R=sampled(length, sway(length, (1, 1.4, .15))),
        look=sampled(length, over(-2, 3)), nod=sampled(length, [(0, 5)], sway(length, (2, 1.5, .3))),
        tilt=sampled(length, over(2.5, -3.5)),
    )
    return seated(body, length, say, loops=True, LeftHand=round_bowl(bowl, "Left", length, .004, .1),
                  RightHand=round_bowl(bowl, "Right", length, .005, .55))


def nell_light(body):
    """`A little gold light, just ahead of us.` The hand is late off the bowl, goes up past the place
    and settles back to it, then follows the light as the boat brings them in."""
    length, bowl = 11.0, SEATS["nell"]["bowl"]
    first, h = nell_at_rest(length, 4), NELL_ROUND["Right"]
    x, y, z = h["at"]
    say = dict(
        tip=[(0, 3), (.5, 1), (1.3, 5), (2.2, 4.5), (11, 6)],
        roll=[(0, 1.6), (.45, 2.6), (1.2, -1.6), (2.4, -1), (7, -1.8), (11, -1)],
        x=[(0, 0), (.45, .006), (1.3, -.010), (11, -.012)],
        # Down and in before the hand goes up.
        bend=sampled(length, first["back"], [(0, 9), (.42, 13), (1.15, 4), (1.7, 6), (6, 9), (11, 11)]),
        lean=[(0, -2.3), (.45, -4), (1.25, 3), (2.2, 2), (6.5, 3), (11, 1.5)],
        twist=[(0, 3), (.45, 6), (1.25, -7), (2.1, -5), (6, -8), (11, -6)],
        swell=sampled(length, first["swell"], [(0, 0), (.4, 0), (1.1, 4), (2.4, 0), (11, 0)]),
        shrug=sampled(length, first["shrug"]),
        shrug_R=[(0, 0), (.4, -3), (1.1, 9), (1.7, 5), (3, 3), (11, 2)],
        look=0, nod=[(0, 5), (.5, 9), (1.3, -2), (11, 1)], tilt=[(0, 2), (1.3, -4), (6, -2), (11, -4)],
    )
    way = lambda *keys: [(t, v) for t, v in keys]
    right = dict(
        held=1, elbow=way_of((0, h["elbow"]), (.6, (-1, -.7, -.3)), (11, (-1, -.8, -.2))),
        # Off the bowl round its near side, never over it.
        wrist=by(bowl, way((0, x), (.34, x - .006), (.7, -.245), (1.12, -.238), (1.5, -.252), (3.2, -.240), (5.6, -.224), (8.2, -.232), (11, -.220)),
                 way((0, y), (.34, y - .004), (.7, .115), (1.12, .196), (1.5, .174), (3.2, .181), (5.6, .166), (8.2, .170), (11, .158)),
                 way((0, z), (.34, z - .004), (.7, -.085), (1.12, -.100), (1.5, -.114), (3.2, -.108), (5.6, -.126), (8.2, -.124), (11, -.136))),
        # The wrist leads and the fingers trail it up, then they open towards the place.
        fingers=way_of((0, h["fingers"]), (.4, h["fingers"]), (.8, (.35, -.25, .9)), (1.22, (.28, .90, .35)), (1.6, (.32, .70, .64)), (5.6, (.36, .64, .68)), (11, (.34, .60, .72))),
        palm=way_of((0, h["palm"]), (.4, h["palm"]), (.8, (.9, -.4, -.3)), (1.3, (.9, -.2, -.3)), (11, (.88, -.16, -.3))),
        grip=way((0, h["grip"]), (.4, .32), (.8, .42), (1.3, .26), (2.2, .34), (5.5, .27), (8, .34), (11, .29)),
        point=way((0, 0), (.6, .1), (1.35, .7), (5, .55), (11, .62)),
    )
    return seated(body, length, say, LeftHand=round_bowl(bowl, "Left"), RightHand=right)


def nell_light_down(body):
    """`There wasn't even a candle in it.` The same hand turns over, open and empty, and comes down."""
    length, bowl = 5.6, SEATS["nell"]["bowl"]
    first, h = nell_at_rest(length, 2), NELL_ROUND["Right"]
    x, y, z = h["at"]
    say = dict(
        tip=[(0, 5), (1.0, 2), (2.4, 2), (3.5, 5), (5.6, 3)],
        roll=[(0, -1.4), (.9, 1), (3.4, 2.4), (5.6, 1.6)],
        x=[(0, 0), (1, .006), (3.4, .012), (5.6, .010)],
        bend=sampled(length, first["back"], [(0, 9), (.35, 11), (1.05, 3), (2.4, 4), (3.5, 14), (4.5, 8), (5.6, 9)]),
        lean=[(0, 2.4), (1, -1), (2.4, -.5), (3.5, -3.6), (5.6, -2.3)],
        twist=[(0, -7), (1, -1), (2.4, -2), (3.5, 5), (5.6, 3)],
        swell=sampled(length, first["swell"], [(0, 0), (1.1, 3), (2.4, 2), (3.4, -3), (4.6, 0), (5.6, 0)]),
        # Up with the turning hand, held, and let go all at once.
        shrug=sampled(length, first["shrug"], [(0, 0), (.4, 0), (1.15, 7), (2.3, 6), (3.2, -4), (4.4, 0), (5.6, 0)]),
        shrug_R=[(0, 3), (1.1, 6), (2.4, 4), (3.3, -2), (4.4, 0), (5.6, 0)],
        look=0, nod=[(0, 1), (1.1, -3), (2.4, 0), (3.5, 9), (5.6, 5)], tilt=[(0, -3), (1.2, 5), (2.6, 4), (5.6, 2)],
    )
    way = lambda *keys: list(keys)
    right = dict(
        held=1, elbow=way_of((0, (-1, -.75, -.25)), (2.5, (-1, -.7, -.3)), (3.6, h["elbow"]), (5.6, h["elbow"])),
        wrist=by(bowl, way((0, -.228), (.35, -.216), (.95, -.236), (1.3, -.228), (2.4, -.234), (3.0, -.214), (3.45, x - .012), (3.8, x), (5.6, x)),
                 way((0, .168), (.35, .180), (.95, .176), (1.3, .190), (2.4, .180), (3.0, .112), (3.45, y - .006), (3.8, y), (5.6, y)),
                 way((0, -.120), (.35, -.128), (.95, -.080), (1.3, -.092), (2.4, -.096), (3.0, -.110), (3.45, z - .016), (3.8, z), (5.6, z))),
        fingers=way_of((0, (.32, .76, .55)), (.35, (.36, .85, .4)), (1.0, (.42, .16, .9)), (1.35, (.46, .28, .85)), (2.4, (.44, .20, .87)), (3.0, (.2, -.2, .95)), (3.6, h["fingers"]), (5.6, h["fingers"])),
        palm=way_of((0, (.88, -.16, -.3)), (.35, (.9, 0, -.4)), (1.0, (.24, .9, -.36)), (2.4, (.28, .88, -.36)), (3.0, (.95, .1, -.2)), (3.6, h["palm"]), (5.6, h["palm"])),
        grip=way((0, .30), (.35, .42), (1.05, .10), (1.4, .16), (2.4, .2), (3.0, .12), (3.55, .16), (3.95, h["grip"] + .03), (4.6, h["grip"]), (5.6, h["grip"])),
        point=way((0, .64), (.6, .2), (1.1, 0), (5.6, 0)),
    )
    return seated(body, length, say, LeftHand=round_bowl(bowl, "Left"), RightHand=right)


def way_of(*keys):
    """Keyed directions as three lists of keys."""
    return tuple([(t, v[k]) for t, v in keys] for k in range(3))


# ---------------------------------------------------------------------- the twins
# The table comes up to their ribs, so to have their hands on it they sit forward,
# from the hips: a round back takes their faces down behind the bowls.
FORWARD = dict(tip=15, bend=4)


def twin_listen(body, who):
    boy = who == "twin_boy"
    length, bowl = (9.1, 8.3)[boy], SEATS[who]["bowl"]
    count = (4, 4)[boy]
    ease_over = lambda a, b: wrap(length, [(0, a), (2.2, a), (3.1, b * 1.2), (3.9, b), (6.6, b * .9), (7.7, a * 1.15), (length, a)])
    say = dict(
        x=sampled(length, ease_over(-.004, .007)),
        y=sampled(length, wrap(length, [(0, 0), (2.1, 0), (2.6, .005), (3.2, -.002), (4, 0), (length, 0)])),
        tip=sampled(length, [(0, FORWARD["tip"])], sway(length, (1, 1.0, .3))),
        roll=sampled(length, ease_over(-1.2, 1.8)),
        bend=sampled(length, [(0, FORWARD["bend"])], breath(length, count, -2.0), ease_over(1.2, -1.2)),
        lean=sampled(length, ease_over(3.2, -.5), sway(length, (2, .6, .2))),
        twist=sampled(length, ease_over(-9, -5), sway(length, (3, .7, .5))),
        swell=sampled(length, breath(length, count, 5.0, .1)),
        shrug=sampled(length, [(0, 3)], breath(length, count, 3.6, .22)),
        shrug_R=sampled(length, sway(length, (1, 1.6, .7))), shrug_L=sampled(length, sway(length, (1, 1.3, .2))),
        look=-14, nod=sampled(length, [(0, 3)], sway(length, (2, 2, .1))), tilt=sampled(length, ease_over(5, -3)),
    )
    # The left lies by the bowl and its fingers are never quite still; the right is round it.
    tap = sampled(length, [(0, .20)], sway(length, (2, .05, .4)),
                  wrap(length, [(0, 0), (5.0, 0), (5.14, .15), (5.34, 0), (5.5, .11), (5.75, 0), (length, 0)]))
    left = dict(held=1, wrist=by(bowl, .150, .044, sampled(length, [(0, -.116)], ease_over(.004, -.006))),
                fingers=(-.42, -.02, .9), palm=(0, -1, -.05), elbow=(1, -.3, -.35), grip=tap)
    right = dict(held=1, wrist=by(bowl, -.142, .046, sampled(length, [(0, -.088)], sway(length, (2, .003, .3)))),
                 fingers=(.30, .10, .95), palm=(.95, -.15, -.3), elbow=(-1, -.35, -.4), grip=.26)
    return seated(body, length, say, loops=True, LeftHand=left, RightHand=right)


# Leaning in: chest over the table's edge, the left elbow down on it and that hand up by the jaw,
# the right forearm along the edge.
LEAN = dict(tip=20, bend=2, lean=2, twist=-15, shrug_L=9, shrug_R=2, elbow=(.196, .034, -.185),
            left=(.090, .126, -.088), right=(-.020, .030, -.142))


def twin_lean(body, who):
    boy, bowl = who == "twin_boy", SEATS[who]["bowl"]
    length = (2.3, 2.0)[boy]
    s = length / 2.0
    k = lambda *keys: [(t * s, v) for t, v in keys]
    a = LEAN
    say = dict(
        # A small breath back and up first; the chest goes, then the shoulder, and the head last.
        tip=k((0, 15), (.28, 12), (1.05, a["tip"] + 1.6), (1.5, a["tip"]), (2, a["tip"])),
        bend=k((0, 4), (.32, 0), (1.15, a["bend"] + 2.5), (1.6, a["bend"]), (2, a["bend"])),
        lean=k((0, 3), (.4, 5), (1.2, a["lean"] - 1), (2, a["lean"])),
        twist=k((0, -9), (.35, -5), (1.15, a["twist"] - 2), (2, a["twist"])),
        y=k((0, 0), (.3, .005), (1.0, -.002), (2, 0)),
        swell=k((0, 0), (.4, 5), (1.3, 0), (2, 0)),
        shrug=k((0, 3), (.4, 6), (1.2, 2), (2, 3)),
        shrug_L=k((0, 0), (.45, 2), (1.1, a["shrug_L"] + 3), (1.6, a["shrug_L"]), (2, a["shrug_L"])),
        shrug_R=k((0, 0), (2, a["shrug_R"])),
        look=-14, nod=k((0, 3), (.5, 6), (1.4, -4), (2, -2)), tilt=k((0, 5), (1.3, -5), (2, -4)),
    )
    e, l, r = a["elbow"], a["left"], a["right"]
    key = lambda i, *rows: [(t * s, v[i]) for t, v in rows]
    lw = ((0, (.150, .044, -.112)), (.35, (.152, .050, -.116)), (.75, (.172, .100, -.080)), (1.2, (.094, .134, -.082)), (1.6, l), (2, l))
    rw = ((0, (-.142, .046, -.088)), (.45, (-.146, .050, -.094)), (.85, (-.110, .056, -.150)), (1.3, (-.016, .032, -.146)), (2, r))
    left = dict(held=1, wrist=by(bowl, *(key(i, *lw) for i in range(3))),
                elbow_at=by(bowl, *(key(i, (0, (.30, .02, -.24)), (.5, (.26, .03, -.20)), (1.05, e), (2, e)) for i in range(3))),
                fingers=way_of(*((t * s, v) for t, v in ((0, (-.42, -.02, .9)), (.4, (-.4, -.3, .85)), (.85, (-.4, .5, .75)), (1.3, (-.62, .62, .1)), (2, (-.62, .62, .1))))),
                palm=way_of(*((t * s, v) for t, v in ((0, (0, -1, -.1)), (.45, (-.2, -.9, -.4)), (.95, (-.6, -.3, -.75)), (1.35, (-.7, -.5, -.6)), (2, (-.7, -.5, -.6))))),
                grip=k((0, .22), (.6, .35), (1.3, .74), (2, .70)))
    right = dict(held=1, wrist=by(bowl, *(key(i, *rw) for i in range(3))),
                 fingers=way_of(*((t * s, v) for t, v in ((0, (.30, .10, .95)), (.45, (.3, .1, .95)), (.95, (.75, -.1, .6)), (1.4, (1, -.05, .12)), (2, (1, -.05, .12))))),
                 palm=way_of(*((t * s, v) for t, v in ((0, (.95, -.15, -.3)), (.5, (.8, -.5, -.3)), (1.1, (0, -1, 0)), (2, (0, -1, 0))))),
                 elbow=way_of(*((t * s, v) for t, v in ((0, (-1, -.35, -.4)), (1.2, (-1, -.15, -.2)), (2, (-1, -.15, -.2))))),
                 grip=k((0, .26), (.6, .12), (1.4, .25), (2, .22)))
    return seated(body, length, say, LeftHand=left, RightHand=right)


def twin_lean_hold(body, who):
    boy, bowl, a = who == "twin_boy", SEATS[who]["bowl"], LEAN
    length = (7.9, 6.9)[boy]
    count = 3
    # Starts and ends as twin_lean does. The elbow stays put and everything above it moves on it.
    zero = lambda keys: wrap(length, [(0, 0)] + keys + [(length, 0)])
    drift = zero([(1.6, -.8), (3.3, 1), (length - 2.0, .3)])
    d = lambda far: [(t, v * far) for t, v in drift]
    say = dict(
        tip=sampled(length, [(0, a["tip"])], d(3.4)),
        bend=sampled(length, [(0, a["bend"])], breath(length, count, -2.4), d(-1.6)),
        lean=sampled(length, [(0, a["lean"])], d(4.2)),
        twist=sampled(length, [(0, a["twist"])], d(-4.6)),
        swell=sampled(length, breath(length, count, 4.6, .1)),
        shrug=sampled(length, [(0, 3)], breath(length, count, 3.0, .2)),
        shrug_L=sampled(length, [(0, a["shrug_L"])], d(-3)), shrug_R=sampled(length, [(0, a["shrug_R"])], d(2)),
        look=-14, nod=sampled(length, [(0, -2)], d(2.6)), tilt=sampled(length, [(0, -4)], d(5)),
    )
    l, r = a["left"], a["right"]
    left = dict(held=1, wrist=by(bowl, sampled(length, [(0, l[0])], d(.013)), sampled(length, [(0, l[1])], d(-.010), breath(length, count, .003, .15)),
                                 sampled(length, [(0, l[2])], d(.017))),
                elbow_at=by(bowl, *a["elbow"]), fingers=(-.62, .62, .1), palm=(-.7, -.5, -.6),
                grip=sampled(length, [(0, .70)], d(.05)))
    right = dict(held=1, wrist=by(bowl, *r), fingers=(1, -.05, .12), palm=(0, -1, 0), elbow=(-1, -.15, -.2),
                 grip=sampled(length, [(0, .22)], zero([(2.2, .02), (2.35, .14), (2.6, 0), (4.4, .05)])))
    return seated(body, length, say, loops=True, LeftHand=left, RightHand=right)


# Where the fist is over the bowl; the game puts the bowl of the spoon where the fist sends it.
FIST = (.122, .128, -.100)
CIRCLE = .020


def twin_stir(body, who):
    boy, bowl = who == "twin_boy", SEATS[who]["bowl"]
    length = (12.7, 11.7)[boy]
    count = (5, 5)[boy]
    # Round twice, slower and slower, a long stop, then once more without thinking.
    turns = [(0, 0), (.5, 0), (1.7, .62), (2.9, 1.25), (4.5, 1.86), (5.6, 2.0), (8.2, 2.0), (9.3, 2.42), (10.7, 2.95), (11.3, 3.0), (length, 3.0)]
    round_x = lambda far, late=0.0: lambda t: far * math.cos(2 * math.pi * O.curve(turns, max(t - late, 0)) + .6)
    round_z = lambda far, late=0.0: lambda t: far * math.sin(2 * math.pi * O.curve(turns, max(t - late, 0)) + .6)
    slump = wrap(length, [(0, 0), (5.4, 0), (6.6, 1), (8.0, 1), (8.8, 0), (length, 0)])
    d = lambda far: [(t, v * far) for t, v in slump]
    say = dict(
        x=sampled(length, d(.006)),
        y=sampled(length, d(-.003)),
        tip=sampled(length, [(0, FORWARD["tip"])], round_z(-.7, .1)),
        roll=sampled(length, d(-1.8)),
        bend=sampled(length, [(0, FORWARD["bend"])], breath(length, count, -1.9), d(3.5)),
        lean=sampled(length, [(0, -2.5)], round_x(.9, .12), d(3)),
        twist=sampled(length, [(0, 7)], round_z(-1.4, .06), d(3)),
        swell=sampled(length, breath(length, count, 5.0, .1)),
        shrug=sampled(length, [(0, 3)], breath(length, count, 3.4, .22), d(-3)),
        shrug_L=sampled(length, [(0, 4)], round_x(1.4, .05)), shrug_R=0,
        look=14, nod=sampled(length, [(0, 6)], d(4)), tilt=sampled(length, [(0, -4)], d(-4)),
    )
    left = dict(held=1, wrist=by(bowl, sampled(length, [(0, FIST[0])], round_x(CIRCLE)),
                                 sampled(length, [(0, FIST[1])], round_z(.004, .1), d(-.010)),
                                 sampled(length, [(0, FIST[2])], round_z(CIRCLE))),
                fingers=(-.62, -.12, .78), palm=(-.62, -.62, -.55), elbow=(.8, -.75, -.3), grip=.74)
    right = dict(held=1, wrist=by(bowl, -.146, .044, sampled(length, [(0, -.092)], d(.004))),
                 fingers=(.32, .10, .95), palm=(.95, -.15, -.32), elbow=(-1, -.4, -.35),
                 grip=sampled(length, [(0, .26)], sway(length, (2, .03, .2))))
    return seated(body, length, say, loops=True, LeftHand=left, RightHand=right)


NELL = {"Bench_Bowl": nell_bowl, "Bench_Light": nell_light, "Bench_Light_Down": nell_light_down}
TWIN = {"Bench_Listen": twin_listen, "Bench_Lean": twin_lean, "Bench_Lean_Hold": twin_lean_hold, "Bench_Stir": twin_stir}


def set_table(who, name):
    """The table and the bowl, for the quick pictures."""
    seat = SEATS[who]
    bowl, turn = seat["bowl"], {"Bench_Stir": -8.7}.get(name, 8.7) if who != "nell" else 0

    def lay():
        q = O.turned(O.UP, turn)
        top = bpy.ops.mesh.primitive_cube_add
        top(size=1, location=O.STAND @ (bowl + q @ Vector((0, -.021, .4 - seat["edge"]))))
        o = bpy.context.object
        o.scale = (1.0, .8, .04)
        o.rotation_euler = (0, 0, math.radians(turn))
        bpy.ops.mesh.primitive_cone_add(vertices=40, radius1=.05, radius2=ROUND, depth=RIM, end_fill_type="NOTHING",
                                        location=O.STAND @ (bowl + Vector((0, RIM / 2, 0))))
    return lay


def main():
    words = sys.argv[sys.argv.index("--") + 1:]
    film = "--film" in words
    words = [w for w in words if w != "--film"]
    model, said, who, folder = os.path.abspath(words[0]), words[1], words[2], os.path.abspath(words[3])
    os.makedirs(folder, exist_ok=True)
    with open(said, encoding="utf-8") as handle:
        body = O.Body(json.load(handle))
    clips = NELL if who == "nell" else TWIN
    for name in words[4:] or clips:
        def spec(b, name=name):
            out = clips[name](b) if who == "nell" else clips[name](b, who)
            # CharacterModel lifts a twin's forearms in every Bench_ clip.
            out["lap"] = who != "nell"
            height = SEATS[who]["bowl"].y + (.12 if who == "nell" else .06)
            out.update(props=set_table(who, name), aim=height,
                       views=((-.15, height + .17, 1.05 if "Light" in name else 1.45), (.75, height + .75, .9)))
            return out
        O.CLIPS[name] = spec
        O.make(name, body, model, folder, film)


if __name__ == "__main__":
    main()
