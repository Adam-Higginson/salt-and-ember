"""What the garrison's clips share (watch_clips.py): whose clip it is, the grips their hands close in, where
their faces and laps are, sitting down and getting up, and getting to a job and away from it again."""

import math
import os

import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector
from mathutils.bvhtree import BVHTree

import people
import watch_rig as rig
from watch_act import Act, facing
from watch_rig import Grip, Hold, P, bar, fist

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
HELD = os.path.join(ROOT, "assets", "placeholder", "watch_props") + os.sep
ART = os.path.join(ROOT, "assets", "third_party") + os.sep
SEAT, BACK, EDGE, BED = .46, .26, .14, .70
L, R = "Left", "Right"
NOW = {"who": ""}
CLIPS, GRIPS = {}, {}


def clip(*who):
    def keep(f):
        CLIPS[f.__name__] = (f, who or ("bram", "sarr", "wilf"))
        return f
    return keep


def is_(name):
    return NOW["who"] == name


def pick(bram, sarr, wilf):
    return {"bram": bram, "sarr": sarr, "wilf": wilf}[NOW["who"]]


def side(s, out, ahead, up):
    """The same place on either side of them."""
    return (out if s == L else -out, ahead, up)


# ---------------------------------------------------------------- the grips
def grip(b, s, name):
    key = (b.who, s, name)
    if key not in GRIPS:
        GRIPS[key] = _grip(b, s, name)
    return GRIPS[key]


def _grip(b, s, name):
    g = Grip(b, s)
    wide = g.local(b.head[s + "IndexProximal"])[0]
    if name == "flat":
        return g.loosely(Index=(6, 9, 5, 2), Middle=(5, 9, 5), Ring=(6, 10, 6), Little=(8, 11, 7, -4))
    if name == "straight":
        g.loosely(Index=(1, 3, 1, -6), Middle=(0, 3, 1, -2), Ring=(0, 3, 1, 3), Little=(1, 3, 1, 8))
        return g.thumb((wide - .004, g.long * .98, g.thick * .9))
    if name == "draped":
        return g.loosely(Index=(16, 20, 12, 2), Middle=(19, 23, 13), Ring=(22, 25, 14), Little=(25, 26, 14, -3))
    if name == "loose":
        return g.loosely(Index=(22, 32, 16), Middle=(30, 38, 20), Ring=(36, 42, 22), Little=(40, 44, 22))
    if name == "fist":
        g.loosely(Index=(70, 92, 48), Middle=(76, 94, 48), Ring=(78, 94, 48), Little=(80, 92, 46))
        return g.thumb((wide - .012, g.long + .012, g.thick + .034))
    if name == "point":
        g.loosely(Index=(8, 10, 5), Middle=(58, 80, 40), Ring=(66, 86, 44), Little=(70, 84, 44))
        return g.thumb((.018, g.long + .008, g.thick + .036))
    if name == "two":
        g.loosely(Index=(4, 8, 4, -2), Middle=(3, 8, 4, 2), Ring=(70, 88, 44), Little=(74, 86, 44))
        return g.thumb((-.004, g.long + .004, g.thick + .036))
    if name in ("pen", "spoon", "needle"):
        return _pinched(b, s, g, name)
    if name == "pinch":
        # A thin edge between the thumb and the side of the first finger.
        x, y, p = .026, g.long + .040, g.thick + .026
        g.loosely(Middle=(34, 46, 24), Ring=(40, 50, 26), Little=(44, 50, 26))
        g.touch("Index", (x, y, p - .002), start=(30, 42, 18))
        g.thumb((x, y, p + .002))
        # The pinched place, for a hand put there by it, in the hand's own frame.
        g.point = Vector((x, y, p if s == R else -p))
        return g.place(x, y, p, (1, 0, 0), (0, 1, 0))
    if name == "glass":
        return fist(b, s, .0235, oblique=12)
    if name == "under":
        # Under the barrel of a spyglass, as under the fore-end of a gun.
        oblique, r, y = 34, .0255, g.long * .92
        p = g.thick * .95 + r
        shape = bar(y, p, r, oblique)
        g.wrap(shape, start=(4, 4, 2), most=(64, 70, 46))
        # The thumb laid along its near side, touching it, and no higher than its top.
        x, up, face = pick((.095, .012, (0, 1, 0)), (.062, 0, None), (.062, .012, None))
        g.thumb((x, y + x * math.tan(math.radians(oblique)) - .038, p + up), shape, face)
        return g.place(0, y, p, along(oblique), (0, 0, 1))
    if name == "mug":
        g = fist(b, s, .046, y=pick(.096, .098, .090), oblique=6, thumb=None)
        # Sarr's palm is fuller at the heel than it is thick in the middle.
        g.holds.translation.z += pick(0, .004, 0)
        p = g.thick * .92 + .046 + pick(0, .004, 0)
        y = g.holds.translation.y
        # The thumb goes round the near side of it, not up over the rim.
        return g.thumb((.014, y - .048, p + .030), bar(y, p, .046, 6), (0, .85, -.53))
    if name in ("ladle", "rope", "handle"):
        return fist(b, s, {"ladle": .0115, "rope": .012, "handle": .020}[name], oblique=16 if name == "ladle" else 9)
    if name == "staff":
        # A flag's staff goes on along the arm as near as a closed hand lets it: every finger round it, the thumb over them.
        g = fist(b, s, .0115, oblique=24, thumb=None)
        wide, y, p = g.local(b.head[s + "IndexProximal"])[0], g.long * 1.02, g.thick * .92 + .0115
        x, back, face = pick((wide + .036, .004, (0, .15, -1)), (wide + .012, .002, (0, .15, -1)), (wide, .014, (0, .9, -.5)))
        return g.thumb((x, y + x * .445 - back, p + .022), bar(y, p, .0115, 24), face)
    if name == "rail":
        # Over a square handrail, 11 cm across.
        g.wrap(lambda x, y, p: max(abs(y - .060) - .055, abs(p - g.thick - .037) - .037), start=(4, 4, 2), gap=.001, most=(70, 60, 40))
        return g.thumb((.050, .050, g.thick + .026))
    if name == "rag":
        g.loosely(Index=(14, 16, 8, 3), Middle=(13, 16, 8), Ring=(14, 17, 9), Little=(17, 18, 9, -4))
        return g.place(0, g.long * 1.06, g.thick + .012, (0, 1, 0), (0, 0, -1))
    if name == "crate":
        return g.loosely(Index=(30, 34, 12), Middle=(30, 34, 12), Ring=(30, 34, 12), Little=(30, 34, 12))
    if name == "compass":
        # A round case lying in the palm, its lid's hinge towards the wrist.
        def case(x, y, p):
            return max(math.hypot(x - .006, y - g.long * .98) - .048, abs(p - g.thick - .012) - .012)
        g.wrap(case, start=(10, 6, 4), most=(36, 52, 34))
        g.thumb((.050, g.long * .92, g.thick + .018), case)
        return g.place(.006, g.long * .98, g.thick, (0, 0, 1), (0, -1, 0))
    if name == "peak":
        g.wrap(lambda x, y, p: abs(p - g.thick - .010) - .008 if y > .07 else 1, start=(16, 14, 8), most=(50, 60, 34))
        return g.thumb((.030, g.long * 1.15, g.thick + .034))
    if name in ("book", "taken"):
        # The log by one end, clamped: the fingers together flat under it and the thumb laid on its cover, so that it
        # can be tipped any way up. Neither hand reaches halfway along it, so there is room for both at once.
        wide, tall, thick = .130, .200, .024
        x, near, p = -.016, g.long * pick(.86, .80, .80), g.thick + .001
        y = near + tall / 2

        def board(px, py, pp):
            dx, dy, dp = abs(px - x) - wide / 2, abs(py - y) - tall / 2, abs(pp - p - thick / 2) - thick / 2
            return math.hypot(max(dx, 0), max(dy, 0), max(dp, 0)) + min(max(dx, dy, dp), 0)
        g.loosely(Index=(4, 6, 4, -4), Middle=(4, 6, 4, -1), Ring=(4, 7, 4, 3), Little=(5, 8, 5, 7))
        g.thumb((0, near + .012, p + thick + .002), board, (0, .1, -1))
        return g.place(x, y, p + thick / 2, (0, 1 if name == "book" else -1, 0), (0, 0, 1))
    if name == "hem":
        return hem(g)
    if name == "under_crate":
        return under_crate(g)
    if name == "letter":
        return letter(g)
    if name == "barrel":
        return barrel(g)
    if name == "off_barrel":
        # Open, on its way to the brass and off it again.
        g.loosely(Index=(6, 15, 8, -3), Middle=(8, 15, 9), Ring=(9, 15, 10, 3), Little=(8, 15, 10, 8))
        g.turns["Thumb"] = grip(b, s, "barrel").turns["Thumb"]
        g.holds = grip(b, s, "barrel").holds
        return g
    if name == "curled":
        # Warming stiff fingers: half shut.
        return g.loosely(Index=(30, 44, 24), Middle=(34, 48, 26), Ring=(36, 50, 27), Little=(38, 50, 26))
    if name == "knob":
        return fist(b, s, .030, oblique=6)
    raise KeyError(name)


HEM = dict(tilt=32, edge=.022, front=.016)


def hem(g):
    """The edge of a jacket, between the fingers and the thumb: the fingers under it and up behind, the thumb on its
    front. The hand leans, its wrist standing off the cloth, because of a pocket that is 12 mm proud of it from
    47 mm up. Its mark is on the front of the cloth, at the edge, and is said down the cloth and into it."""
    b, lean, thick = g.body, math.radians(HEM["tilt"]), .013
    edge, front_ = g.long + HEM["edge"], HEM["front"]
    down, into = Vector((0, math.cos(lean), -math.sin(lean))), Vector((0, math.sin(lean), math.cos(lean)))

    def on(x, y, p):
        """That place as the cloth has it: (how far up from the edge, how far in from its front)."""
        v = Vector((0, y - edge, p - front_))
        return -v.dot(down), v.dot(into)

    def cloth(x, y, p):
        up, deep = on(x, y, p)

        def slab(above, front__):
            dy, dp = above - up, max(front__ - deep, deep - thick)
            return math.hypot(max(dy, 0), max(dp, 0)) + min(max(dy, dp), 0)
        return min(slab(0, 0), slab(.047, -.012))
    worst = 0
    for f, aside in zip(rig.FINGERS, (1, 0, 0, -2)):
        names = g.names(f)

        def cost(v, f=f, aside=aside, names=names):
            line, total = g.chain(f, g.bends(f, v, aside)), 0
            for (at, end, _), n in zip(line, names):
                for u in (.25, .5, .75, 1):
                    total += (max(0, b.flesh[n] * .92 - cloth(*g.local(at.lerp(end, u)))) * 1000) ** 2 * 3
            # Its end up behind the cloth, the pad of it on the back.
            up, deep = on(*g.local(line[2][1]))
            total += ((up - .012) * 1000) ** 2 * .3 + ((deep - thick - b.flesh[names[2]]) * 1000) ** 2
            total += sum(max(0, lo - x, x - hi) ** 2 for x, lo, hi in zip(v, (-5, 20, 5), (75, 105, 72)))
            return total + .01 * (v[2] - v[1] * .6) ** 2
        now, v = min(g.descend(cost, s, 12.0, .5) for s in ((14, 90, 55), (40, 60, 40), (25, 100, 60)))
        g.turns[f], g.said[f] = g.bends(f, v, aside), [round(x) for x in v] + [round(now)]
        worst += now
    spot = Vector((.052, edge, front_)) - down * .030
    g.thumb(tuple(spot), cloth, tuple(into))
    g.told["fingers"] = round(worst)
    return g.place(.030, edge, front_, tuple(down), tuple(into))


# The telescope's brass, measured on the model as it stands in the watch house: where its middle runs, and how
# thick it is from one place ahead to another. The eyepiece has a collar round it 26 mm proud of the tube.
SCOPE = dict(left=-.004, up=1.388, tube=.0885, rings=((.303, .368, .114), (.368, .393, .092), (.393, .417, .095), (.533, .556, .098), (.556, .70, .123)))
# How far ahead the middle of the palm is, clear of the collar, and how the hand slants across the tube.
ON_SCOPE = dict(ahead=.462, along=dict(bram=1.25, sarr=1.15, wilf=1.15), gives=.004, slant=dict(bram=0, sarr=0, wilf=0))


def brass(away, ahead):
    """How far a place is from the telescope: [away] from its middle line, and so far ahead."""
    out = away - SCOPE["tube"]
    for near, far, r in SCOPE["rings"]:
        da, dr = max(near - ahead, ahead - far), away - r
        out = min(out, math.hypot(max(da, 0), max(dr, 0)) + min(max(da, dr), 0))
    return out


def thumb_lies(g, shape, press=5):
    """Lays the thumb on [shape], on its own side of the hand and none of it through, and says how far off the
    thumb's flesh is all along its two outer joints, in millimetres. Those from [press] on are to touch."""
    b = g.body
    names = g.names("Thumb")
    line = (b.tail[names[0]] - b.head[names[0]]).normalized()
    flex = line.cross(g.way(-.62, 0, .78)).normalized()
    swing, lift = g.frame.col[0].cross(g.palm), g.frame.col[0].cross(g.frame.col[1])
    wide = g.local(b.head[g.side + "IndexProximal"])[0]
    others = [(a, e, b.flesh[n]) for f in g.turns for (a, e, _), n in zip(g.chain(f, g.turns[f]), g.names(f))]

    def turns(v):
        return [Quaternion(lift, math.radians(v[2])) @ Quaternion(swing, math.radians(v[0])) @ Quaternion(flex, math.radians(v[1])),
                Quaternion(flex, math.radians(v[3])), Quaternion(flex, math.radians(v[4]))]

    def clear(t):
        """How far the thumb's flesh is from it, all along its two outer joints."""
        return [shape(*g.local(a.lerp(e, u))) - b.flesh[n] * .92 for (a, e, _), n in list(zip(g.chain("Thumb", t), names))[1:] for u in (.25, .5, .75, 1)]

    def cost(v):
        t = turns(v)
        gaps = clear(t)
        total = sum((max(0, -q) * 1000) ** 2 * 3 for q in gaps) + sum((q * 1000) ** 2 for q in gaps[press:])
        # Out on its own side of the hand, not folded under the palm.
        total += (max(0, wide + .014 - g.local(g.chain("Thumb", t)[2][1])[0]) * 1000) ** 2 * 3
        for (a, e, _), n in zip(g.chain("Thumb", t), names):
            for u in (.35, .7, 1.0):
                for oa, oe, r in others:
                    at, ab = a.lerp(e, u), oe - oa
                    w = min(1, max(0, (at - oa).dot(ab) / ab.dot(ab)))
                    total += (max(0, (b.flesh[n] + r) * .86 - (at - oa - ab * w).length) * 1000) ** 2
        total += sum(max(0, lo - x, x - hi) ** 2 * 3 for x, lo, hi in zip(v, (-15, -25, -28, -5, -5), (58, 34, 28, 30, 28)))
        return total + .006 * sum(x * x for x in v)
    now, v = min(g.descend(cost, q, 12.0, .4) for q in ((25, 5, 0, 15, 15), (45, 0, 0, 25, 30), (0, 0, 10, 10, 10), (50, 15, -10, 5, 5), (10, -15, 20, 20, 20)))
    g.turns["Thumb"] = turns(v)
    g.told = dict(thumb=[round(x) for x in v], cost=round(now, 1))
    return [round(q * 1000, 1) for q in clear(g.turns["Thumb"])]


def resting(g, shape, p, gives):
    """How far out of the palm a thing of this shape lies, as near as the flesh of the palm lets it come.
    [shape] is made for a distance."""
    b = g.body
    palm = [g.local(Vector(v)) for v in b.points[b.main == b.col[g.side + "Hand"]]]
    while min(shape(p)(*v) for v in palm) < -gives:
        p += .0005
    return p


# The crate's underside, measured on the model from its middle: a flat floor between a runner and the board at its
# end, which leaves 89 mm for a hand.
CRATE = dict(under=-.130, end=.209, runner=(.089, .120, -.212), deep=.151, plank=.221, batten=(.185, .215, .162))
UNDER_CRATE = dict(out=.170, ahead=-.030, lean=4, along=1.0, gives=dict(bram=.014, sarr=.005, wilf=.004))


def boxed(at, *sides):
    """How far a place is from a box: each of [sides] is its two ends one way."""
    d = [max(a - v, v - b) for v, (a, b) in zip(at, sides)]
    return math.sqrt(sum(max(0, x) ** 2 for x in d)) + min(max(d), 0)


def crate(out, ahead, up, runner=True):
    """How far a place is from the crate, [out] to the side its hand is on, with or without its runner."""
    near, far, low = CRATE["runner"]
    a, z, deep = CRATE["batten"]
    at, top = (out, ahead, up), .13
    return min(boxed(at, (-.2, CRATE["end"]), (-CRATE["deep"], CRATE["deep"]), (CRATE["under"], top)),
               boxed(at, (near, far), (-.14, .14), (low, top)) if runner else 1,
               *(boxed(at, (-.2, CRATE["plank"]), sorted((k * .135, k * .151)), (-.127, top)) for k in (-1, 1)),
               *(boxed(at, (a, z), sorted((k * .149, k * deep)), (-.130, top)) for k in (-1, 1)))


def under_crate(g):
    """A hand flat under one end of a crate, its fingers ahead beside the runner and its thumb up the end."""
    lean = math.radians(UNDER_CRATE["lean"])
    c, s, y = math.cos(lean), math.sin(lean), g.long * UNDER_CRATE["along"]

    def shape(p):
        # The side of the hand lies along the runner, so only what is over it holds it down.
        return lambda px, py, pp: crate(UNDER_CRATE["out"] + px * c - (py - y) * s, UNDER_CRATE["ahead"] + (py - y) * c + px * s, CRATE["under"] + pp - p, False)
    p = resting(g, shape, g.thick * .8, UNDER_CRATE["gives"][g.body.who])
    g.wrap(shape(p), start=(-4, 1, 0), most=(38, 25, 15), spread=dict(Index=-3, Ring=5, Little=12))
    gaps = thumb_lies(g, shape(p))
    g.told.update(gaps=gaps, fingers=g.said, off=round(p * 1000, 1), thick=round(g.thick * 1000, 1))
    print("SAY", g.body.who, g.side, "under the crate", g.told, flush=True)
    g.point = (0, y, p)
    return g


# Where a hand has a letter, from its middle: in towards each side, and down it. And the way the fingers go.
LETTER = dict(side=.046, down=.054, fingers=(.66, .75))


def letter(g):
    """One side of a sheet of paper: the fingers flat behind it, the thumb on its face. Its mark is the middle of the
    letter, said up it and out of its face."""
    b, s, sgn = g.body, g.side, 1 if g.side == R else -1
    across, up = LETTER["fingers"]
    turned = facing(s, (across * sgn, 0, up), (0, -1, 0))
    y, p = g.long * 1.35, .025
    wrist = P(-sgn * LETTER["side"], 0, -LETTER["down"]) - turned @ Vector((0, y, p * sgn))
    hold = Matrix.Translation(wrist) @ turned.to_4x4()
    sheet = hold.inverted() @ Matrix(((-1, 0, 0), (0, 0, 1), (0, 1, 0))).to_4x4()
    # The paper as it is made, curling, in the hand's own space.
    had = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=HELD + "letter.glb")
    new, spots, faces = [o for o in bpy.data.objects if o not in had], [], []
    for o in new:
        if o.type == "MESH":
            first = len(spots)
            for v in o.data.vertices:
                q = o.matrix_world @ v.co
                w = sheet @ Vector((q.x, q.z, -q.y))
                spots.append(Vector((w.x, w.y, w.z * sgn)))
            faces += [[first + i for i in f.vertices] for f in o.data.polygons]
    for o in new:
        bpy.data.objects.remove(o)
    tree = BVHTree.FromPolygons(spots, faces)

    def off(side_, x, y, p):
        """How far a place is from the paper, less than nothing if it is over it and on the wrong side: behind it is
        -1, its face is 1."""
        much = tree.find_nearest(Vector((x, y, p)))[3]
        over = tree.ray_cast(Vector((x, y, .3)), Vector((0, 0, -1)))[0]
        return -much if over and (p - over.z) * side_ < 0 else much
    for f, aside in zip(rig.FINGERS, (0, 3, 8, 14)):
        names = g.names(f)

        def cost(v, f=f, aside=aside, names=names):
            line, total = g.chain(f, g.bends(f, v, aside)), 0
            for (at, end, _), n in zip(line, names):
                for u in (.3, .6, 1):
                    total += (max(0, b.flesh[n] * .95 - off(-1, *g.local(at.lerp(end, u)))) * 1000) ** 2 * 3
            total += ((off(-1, *g.local(line[2][0].lerp(line[2][1], .6))) - b.flesh[names[2]]) * 1000) ** 2
            total += sum(max(0, lo - x, x - hi) ** 2 for x, lo, hi in zip(v, (-12, 2, 1), (60, 60, 35)))
            return total + .01 * (v[2] - v[1] * .6) ** 2 + .004 * v[0] ** 2
        now, v = min(g.descend(cost, q, 10.0, .5) for q in ((0, 8, 4), (-8, 20, 10), (15, 10, 5)))
        g.turns[f], g.said[f] = g.bends(f, v, aside), [round(q) for q in v] + [round(now)]
    x, on = .012, y - .025
    face = tree.ray_cast(Vector((x, on, .3)), Vector((0, 0, -1)))[0]
    g.thumb((x, on, face.z), lambda *v: off(1, *v), (0, 0, -1))
    print("SAY", b.who, s, "has the letter", g.told, g.said, flush=True)
    g.holds, g.at = sheet, hold
    return g


def barrel(g):
    """A hand laid round the telescope behind its eyepiece: the palm and the fingers round the tube, the thumb
    along it towards the collar. Its mark is on the middle line, and is said ahead and in from the palm."""
    b, slant = g.body, math.radians(ON_SCOPE["slant"][g.body.who])
    c, s = math.cos(slant), math.sin(slant)
    y = g.long * ON_SCOPE["along"][b.who]

    def at(p):
        return lambda px, py, pp: brass(math.hypot(-px * s + (py - y) * c, pp - p), ON_SCOPE["ahead"] - px * c - (py - y) * s)
    p = resting(g, at, g.thick * .5 + SCOPE["tube"], ON_SCOPE["gives"])
    shape = at(p)
    g.wrap(shape, start=(-6, 2, 1), most=(60, 60, 45), spread=dict(Index=-3, Ring=3, Little=8))
    gaps = thumb_lies(g, shape)
    g.told.update(gaps=gaps, fingers=g.said, off=round((p - SCOPE["tube"]) * 1000, 1), thick=round(g.thick * 1000, 1))
    print("SAY", b.who, "on the telescope", g.told, flush=True)
    return g.place(0, y, p, (-c, -s, 0), (0, 0, 1))


def closed_on(b, s, hold, far, start=(8, 12, 6), most=(50, 60, 40), thumb=None, gap=0.0):
    """A hand already somewhere ([hold]), its fingers closed on what is there: [far] is how far a place (left,
    ahead, up) is from it. [thumb] is where the thumb's pad goes, said the same way."""
    g, sgn = Grip(b, s), 1 if s == R else -1

    def shape(x, y, p):
        w = hold.at @ Vector((x, y, p * sgn))
        return far(w.x, -w.y, w.z)
    g.wrap(shape, start=start, most=most, gap=gap, spread=dict(Index=-6, Ring=5, Little=10))
    if thumb is not None:
        v = hold.at.inverted() @ P(*thumb)
        g.thumb((v.x, v.y, v.z * sgn), shape)
    hold.fingers = g.fingers()
    return g


def along(oblique):
    return math.cos(math.radians(oblique)), math.sin(math.radians(oblique)), 0


def _pinched(b, s, g, name):
    """A thin thing between the first finger and the thumb, lying back over the root of the first finger."""
    x, y, p, rest = {"pen": (.030, .046, .034, ((44, 48, 26), (56, 58, 30), (60, 58, 30))),
                     "spoon": (.026, .034, .034, ((50, 56, 28), (60, 62, 32), (64, 62, 32))),
                     "needle": (.030, .030, .030, ((50, 62, 30), (62, 70, 34), (66, 70, 34)))}[name]
    y, p = y + g.long, p + g.thick
    g.loosely(Middle=rest[0], Ring=rest[1], Little=rest[2])
    g.touch("Index", (x + .002, y + .003, p - .004), start=(36, 38, 15))
    g.thumb((x + .003, y - .005, p + .004))
    if name == "needle":
        return g.place(x, y, p, (.94, .22, -.1), (0, .2, 1))
    knuckle = g.local(b.head[s + "IndexProximal"])
    back = .012 if name == "pen" else .030
    up = (knuckle[0] + .014 - x, knuckle[1] - back - y, knuckle[2] - b.flesh[s + "IndexProximal"] * .8 - p)
    return g.place(x, y, p, up, (0, 1, 0) if name == "pen" else (-1, .2, .2))


# ---------------------------------------------------------------- where they are
def on_body(a, s, left, up, fingers, palm=(0, -1, 0), pole=(1, -.5, -.3), hand="flat", goes="chest", off=0.0):
    """A hand laid on their own front, said as they stand, and going with them however they lie."""
    b = a.b
    hold = a.palm(s, (left, front(b, left, up), up), fingers, palm, side(s, *pole), grip(b, s, hand), off=off)
    m = b.idle[rig.GOES[goes]].inverted()
    return hold.but(at=m @ hold.at, pole=m.to_3x3() @ hold.pole, goes=goes)


def pinching(b, s, at, fingers, palm, pole, name="pinch"):
    """A hand whose finger and thumb meet at a place."""
    g, turned = grip(b, s, name), facing(s, fingers, palm)
    return Hold(Matrix.Translation(P(*at) - turned @ g.point) @ turned.to_4x4(), P(*pole), g.fingers())


def bones(b, *ends):
    return np.isin(b.main, [i for n, i in b.col.items() if any(e in n for e in ends)])


def front(b, left, up, near=.03, now=None):
    """How far ahead their front is at a height, as they stand."""
    p = b.skin_at(now or b.idle)[~bones(b, "Arm", "Hand", "Thumb", *rig.FINGERS)]
    d = (abs(p[:, 0] - left) < near) & (abs(p[:, 2] - up) < near)
    return -float(p[d][:, 1].min())


def rear(b, left, up, near=.03):
    """How far behind them their back is at a height, as they stand."""
    p = b.skin_at(b.idle)[~bones(b, "Arm", "Hand", "Thumb", *rig.FINGERS)]
    d = (abs(p[:, 0] - left) < near) & (abs(p[:, 2] - up) < near)
    return float(p[d][:, 1].max())


def with_the(b, hold, goes):
    """A hold said as they stand, gone with a part of them from there."""
    m = b.idle[rig.GOES[goes]].inverted()
    return hold.but(at=m @ hold.at, pole=m.to_3x3() @ hold.pole, goes=goes)


def face(b):
    """The eye they use, the mouth and the right brow, (left, ahead, up), as they stand."""
    m = {"bram": people.BRAM, "sarr": people.SARR, "wilf": people.WILF}[NOW["who"]]
    head = b.points[b.main == b.col["Head"]]

    def at(x, z):
        d = (abs(head[:, 0] - x) < .012) & (abs(head[:, 2] - z) < .008)
        w = b.idle["Head"] @ Vector((x, float(head[d][:, 1].min()), z))
        return Vector((w.x, -w.y, w.z))
    e = m["eyes"]["Right"]
    return dict(eye=at(e["x"], e["z"]), mouth=at(m["mouth"].get("x", 0), m["mouth"]["z"]), brow=at(-.050, m["brow"]["z"]))


def rides(a, t, bone, place):
    """Where a place on them as they stand has got to at a moment, (left, ahead, up)."""
    w = a.pose(t)[bone] @ a.b.idle[bone].inverted() @ rig.P(*place)
    return Vector((w.x, -w.y, w.z))


def seated(b):
    """The body and the back sat down: how each of them sits when nobody has said anything."""
    said = pick(dict(pitch=-9, ahead=-BACK - .02), dict(pitch=-2, ahead=-BACK + .01), dict(pitch=1, ahead=-BACK + .05))
    bend = pick(15, 3, 5)
    # How far the joints of the hips are above a seat, for what each has under them. Sarr's coat can't say:
    # its skirts hang past the seat on every side.
    flesh = pick(.130, .115, .124)
    return dict(up=SEAT + flesh - b.stands["LeftUpLeg"].z, **said), dict(bend=bend)


def on_thigh(a, s, t, hand="draped", back=.10, out=0.0, inward=.25):
    """A hand lying on its own thigh, [back] from the knee, wherever the thigh is at a moment."""
    b, now = a.b, a.pose(t)
    hip, knee = (now[s + n] @ b.head[s + n] for n in ("UpLeg", "Leg"))
    at = hip.lerp(knee, 1 - back / (knee - hip).length)
    sgn = 1 if s == L else -1
    left = at.x + sgn * out
    up = a.highest(now, left, -at.y, .025, .3) or at.z + .07
    slope = (knee - hip).normalized().z
    return a.palm(s, (left, -at.y, up), (-sgn * inward, 1, slope), (0, slope * .9, -1), side(s, .8, -.7, -.1), grip(b, s, hand), along=.9, off=-.004, free=60)


def themselves(a, t):
    """How far a place (left, ahead, up) is from their own clothes at a moment, their arms left out of it."""
    b = a.b
    spots, arm = b.skin_at(a.pose(t)), bones(b, "Arm", "Hand", "Thumb", *rig.FINGERS)
    tree = BVHTree.FromPolygons([Vector(v) for v in spots], [f for f in b.faces if not arm[f].any()])

    def far(left, ahead, up):
        at = P(left, ahead, up)
        near, out, _, much = tree.find_nearest(at)
        return much if (at - near).dot(out) > 0 else -much
    return far


def laid(a, s, hold, t, gives=.004, wraps=True, off=None):
    """A hand near their own body, brought in along [off] (left, ahead, up; or else out of the back of the hand) till
    it touches, and its fingers closed on what is under them if it [wraps]. Cloth and a palm each give a little."""
    b, far = a.b, themselves(a, t)
    sgn, turned = 1 if s == R else -1, hold.at.to_3x3()
    out = P(*off).normalized() if off else turned.col[2] * -sgn
    g = Grip(b, s)
    which = b.main == b.col[s + "Hand"] if wraps else bones(b, *(s + n for n in ("Hand", "Thumb", *rig.FINGERS)))
    g.turns = {}
    spots = [g.local(Vector(v)) for v in b.points[which]]
    spots = [turned @ Vector((x, y, p * sgn)) for x, y, p in spots]
    from_ = hold.at.translation.copy()
    much = .09
    while much > -.15:
        at = from_ + out * much
        if min(far(w.x, -w.y, w.z) for w in (at + v for v in spots)) < -gives:
            break
        much -= .002
    hold.at.translation = from_ + out * (much + .002)
    if wraps:
        g = closed_on(b, s, hold, far, start=(-4, 4, 2), most=(56, 60, 40), gap=-.002)
        # A little finger off the side of a leg stays beside the next one, not folded away under it.
        first, far_, last = g.said["Ring"]
        if g.said["Little"][0] > first + 10:
            g.said["Little"] = [first + 8, far_ + 8, last + 6]
            g.turns["Little"] = g.bends("Little", g.said["Little"], 4)
            hold.fingers = g.fingers()
    print("SAY", b.who, a.name, s, "laid", round(much * 1000), "mm off where it was said", g.said, flush=True)
    return hold


def lap(a, s, t):
    """Where each of them keeps their hands, sat down."""
    if is_("bram"):
        return on_thigh(a, s, t, back=.11, out=.012, inward=.35)
    if is_("sarr"):
        return on_thigh(a, s, t, back=.15, out=-.015, inward=.45)
    return on_thigh(a, s, t, "flat", back=.07, out=-.01, inward=.12)


def sit(a, t0=0.0):
    """Down onto the seat from standing, from [t0]; gives the moment they're settled."""
    down, back = seated(a.b)
    low = down["up"]
    if is_("bram"):
        # Lets himself down by his hands on his thighs, and lands.
        a.body(t0).body(t0 + .25, up=-.02, ahead=.015, pitch=5).body(t0 + .75, up=low * .42, ahead=-.15, pitch=24)
        a.body(t0 + 1.28, **dict(down, pitch=10)).body(t0 + 1.42, **dict(down, up=low - .012, pitch=2)).body(t0 + 1.75, **down)
        a.back(t0).back(t0 + .35, bend=10).back(t0 + .95, bend=27, side=2).back(t0 + 1.40, bend=24, side=0).back(t0 + 2.05, **back)
        a.head(t0).head(t0 + .28, yaw=-16, nod=17).head(t0 + .95, yaw=-5, nod=20).head(t0 + 1.45, yaw=0, nod=10).head(t0 + 2.1, nod=2)
        return t0 + 2.2
    if is_("sarr"):
        a.body(t0).body(t0 + .2, up=-.01, pitch=3).body(t0 + .62, up=low * .45, ahead=-.15, pitch=21).body(t0 + 1.12, **dict(down, pitch=6)).body(t0 + 1.45, **down)
        a.back(t0).back(t0 + .30, bend=5).back(t0 + .74, bend=15).back(t0 + 1.5, **back)
        a.head(t0).head(t0 + .30, nod=7).head(t0 + .8, nod=8).head(t0 + 1.5, nod=0)
        return t0 + 1.7
    # Too quick, onto the front of it, and up straight again at once.
    a.body(t0).body(t0 + .12, up=-.02, pitch=6).body(t0 + .45, up=low * .52, ahead=-.13, pitch=26).body(t0 + .76, **dict(down, pitch=9))
    a.body(t0 + .86, **dict(down, up=low - .006, pitch=3)).body(t0 + 1.05, **down)
    a.back(t0).back(t0 + .2, bend=9).back(t0 + .55, bend=20).back(t0 + .95, bend=-3).back(t0 + 1.25, **back)
    a.head(t0).head(t0 + .16, yaw=18, nod=17).head(t0 + .5, yaw=6, nod=12).head(t0 + .85, yaw=0, nod=-4).head(t0 + 1.25, nod=0)
    return t0 + 1.35


def rise(a, t0):
    """Up from the seat onto their feet; gives the moment they're standing."""
    down, back = seated(a.b)
    low, gone = down["up"], pick(1.9, 1.5, 1.05)
    a.body(t0, **dict(rig.BODY, **down)).back(t0, **dict(rig.BACK, **back))
    # Up more than forward, and straight again early: a table's edge is a hand's breadth ahead of them.
    a.body(t0 + gone * .26, **dict(down, ahead=down["ahead"] + pick(.02, .04, .05), pitch=pick(16, 15, 19))).body(t0 + gone * .42, up=low * .90, ahead=pick(-.20, -.15, -.13), pitch=pick(25, 21, 27))
    a.body(t0 + gone * .68, up=low * .34, ahead=pick(-.105, -.065, -.03), pitch=pick(12, 9, 11)).body(t0 + gone * .92, up=pick(-.018, -.006, 0), ahead=pick(-.03, -.015, .0), pitch=pick(3, 2, 2)).body(t0 + gone * 1.14, up=0, ahead=0, pitch=0)
    a.back(t0 + gone * .30, bend=pick(24, 12, 17)).back(t0 + gone * .62, bend=pick(15, 7, 10)).back(t0 + gone, bend=pick(2, 0, -3)).back(t0 + gone * 1.2, bend=0)
    a.head(t0, nod=pick(2, 0, 0)).head(t0 + gone * .34, nod=pick(16, 8, 9)).head(t0 + gone * .95, nod=0, yaw=0, tilt=0)
    return t0 + gone * 1.25


def sit_still(a):
    """Sat down for the whole of it. Gives each hand's place in their lap."""
    down, back = seated(a.b)
    a.body(0, **down).back(0, **back).head(0, nod=pick(2, 0, 0))
    return {s: lap(a, s, 0) for s in (L, R)}


def chair(a, desk=False, bench=False):
    """The seat and the table, for the pictures."""
    a.stage.append(("box", (.36, .36, .04), (0, -BACK, SEAT - .02)))
    a.table = not bench
    if not bench:
        a.stage.append(("box", (1.0, .6, .04), (0, EDGE + .3, (.762 if desk else .752) - .02), (.62, .45, .3, 1)))
    return a


# ---------------------------------------------------------------- to a job, and away from it
WHOLE = {"body": rig.BODY, "back": rig.BACK, "head": rig.HEAD, "fLeft": rig.FOOT, "fRight": rig.FOOT}


def first_of(act):
    """Everything a loop says at its first moment."""
    return {k: dict(v.around(0)[0][1]) for k, v in act.tracks().items()}


def into(b, loop, much, seat=False, via=None):
    """From standing to a loop's first moment, sitting down first if it is done on a seat. [via] gives a
    hand places on its way, each a share of the time and a hold (or something that makes one)."""
    a = Act(b, loop.name + "_Down", much)
    f = first_of(loop)
    start = sit(a) - pick(.75, .55, .40) if seat else 0.0
    a.length = start + much
    for k, when in (("body", .74), ("back", .86), ("head", .92), ("fLeft", .7), ("fRight", .7)):
        if seat:
            a.keys[k] = [q for q in a.keys[k] if q[0] < (a.length - .2 if k == "body" else start)]
        if not a.keys[k]:
            a._key(k, start, {})
        a._key(k, max(start + much * when, max(q[0] for q in a.keys[k]) + .15), f[k])
    for s in (L, R):
        late = .06 if s == L else 0
        a.hand(s, 0, a.start(s))
        if seat and is_("bram"):
            a.hand(s, .30, a.start(s)).hand(s, .92, on_thigh(a, s, .92, back=.12)).hand(s, 1.3, on_thigh(a, s, 1.3, back=.11))
        elif seat:
            a.hand(s, start * .25, a.start(s)).hand(s, start, on_thigh(a, s, start, back=.12))
        elif late:
            a.hand(s, late, a.start(s))
        if seat and getattr(loop, "table", False):
            # Up from under the table's edge, not through it.
            a.hand(s, start + much * .30, a.wrist(s, side(s, .20, -.07, .86), side(s, -.3, 1, .1), (0, -.1, -1), side(s, .7, -.9, -.3), grip(b, s, "draped")))
        _through(a, s, (via or {}).get(s, []), start + late, much - late - .04)
        a.hand(s, a.length, f[s]["hold"])
    a.stage = loop.stage
    return a


def outof(b, loop, much, seat=False, via=None):
    """From a loop's first moment back to standing."""
    a = Act(b, loop.name + "_Up", much)
    f = first_of(loop)
    for k in WHOLE:
        a._key(k, 0, f[k])
    if seat:
        down, back = seated(b)
        up = much * .8
        a._key("body", much * .25, f["body"])._key("back", much * .25, f["back"])
        a.body(up * .8, **dict(rig.BODY, **down)).back(up * .8, **dict(rig.BACK, **back)).feet(up * .7, dict(rig.FOOT), dict(rig.FOOT))
        a.length = rise(a, up)
    else:
        for k, when in (("body", .9), ("back", .84), ("head", .95), ("fLeft", .9), ("fRight", .9)):
            a._key(k, much * when, WHOLE[k])
    for s in (L, R):
        late = .05 if s == L else 0
        a.hand(s, 0, f[s]["hold"])
        _through(a, s, (via or {}).get(s, []), late, much)
        if seat:
            gone = pick(1.9, 1.5, 1.05)
            if getattr(loop, "table", False):
                a.hand(s, much * .52, a.wrist(s, side(s, .20, -.07, .86), side(s, -.3, 1, .1), (0, -.1, -1), side(s, .7, -.9, -.3), grip(b, s, "draped")))
            for t in (much * .76, much * .8 + gone * .34):
                a.hand(s, t, on_thigh(a, s, t, back=.11))
            a.hand(s, much * .8 + gone * .62, a.wrist(s, side(s, .25, .03, pick(.77, .84, .82)), (0, .5, -.9), side(s, -.6, -.6, -.3), side(s, .6, -1, .1), grip(b, s, "draped")))
        a.hand(s, a.length - .08 + late, a.start(s))
    a.stage = loop.stage
    return a


def _through(a, s, via, start, much):
    for share, hold in via:
        t = start + much * share
        a.hand(s, t, hold(a, t) if callable(hold) else hold)


def with_ends(b, loop, down, up, seat=False, via=None, away=None, held=()):
    """A loop, and the getting to it and away from it. [held] is what it has in hand: (thing, side, grip,
    when it is taken up in the first, when it is let go in the last, and how it is laid in the hand)."""
    loop.ease()
    to, off = into(b, loop, down, seat, via), outof(b, loop, up, seat, away)
    for thing, s, name, taken, gone, *more in held:
        more = more[0] if more else {}
        loop.holds(thing, s, grip(b, s, name), **more)
        to.holds(thing, s, grip(b, s, name), since=to.length - down + down * taken, **more)
        off.holds(thing, s, grip(b, s, name), until=up * gone, **more)
    for a in (to, off):
        if hasattr(loop, "views"):
            a.views = loop.views
    return [to, loop, off]
