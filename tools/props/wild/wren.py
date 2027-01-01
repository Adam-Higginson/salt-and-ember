"""The echo wren. It can't leave a tune alone: it listens with its whole head, tries, knows at
once that it was wrong, and is far too pleased when it isn't.

blender -b --factory-startup --python wren.py -- <unpacked.glb> <out.glb> <out.blend>"""
import math, sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from wild import *
SRC, GLB, BLEND = sys.argv[sys.argv.index("--") + 1:][:3]
TAU = math.tau
wave = lambda t, n=1, o=0.: math.sin(TAU * (t * n + o))
def ease(t, a, b):
    t = min(1, max(0, (t - a) / (b - a))); return t * t * (3 - 2 * t)
def bump(t, a, b): return math.sin(math.pi * min(1, max(0, (t - a) / (b - a)))) ** 2
def hold(t, a, b, c, d): return ease(t, a, b) - ease(t, c, d)

c = Painted("EchoWren", .17)
c.bone("Root", (0, 0, 0), (0, 0, .1))
c.bone("Body", (.08, 0, .30), (.08, 0, .6), "Root")
c.bone("Head", (.18, 0, .68), (.18, 0, .95), "Body")
c.bone("Jaw", (.388, 0, .800), (.47, 0, .808), "Head")
c.bone("Bib", (.30, 0, .60), (.44, 0, .60), "Body")
c.bone("Tail", (-.36, 0, .47), (-.48, 0, .90), "Body")
c.bone("Fold.L", (.30, .27, .56), (-.12, .33, .26), "Body")
c.bone("Wing.L", (.16, .22, .54), (.16, .48, .54), "Body")
c.bone("Tip.L", (.16, .48, .54), (.10, .85, .54), "Wing.L")
c.bone("Leg.L", (.12, .15, .19), (.14, .16, .02), "Body")
c.start(SRC, gape=((.390, .8045), (.471, .8125), .056, .768))
f, s, u = c.at.T
side = np.abs(s); L, R = s > 0, s < 0
crease = .69 + .05 * soft(f, 0, .35)
neck = soft(u, crease - .05, crease + .03) * soft(f, -.25, -.12)
legs = 1 - soft(u, .165, .215)
tail = soft(u, .45, .54) * (1 - soft(f, -.33, -.27))
fold = soft(side, .265, .315) * soft(u, .18, .22) * (1 - soft(u, .61, .67))
bib = soft(f, .27, .38) * np.exp(-((u - .60) / .10) ** 2) * (1 - soft(side, .16, .26)) * .85
c.weigh({"Body": f * 0, "Jaw": c.jaw.astype(float), "Head": neck, "Tail": tail, "Leg.L": legs * L, "Leg.R": legs * R,
         "Fold.L": fold * L, "Fold.R": fold * R, "Bib": bib})

# The inside of its mouth: a roof that stays, and a floor and a tongue that drop with the jaw.
def lining(name, bone, lift, colour, k):
    pts = [(.380, .046 * k, .8035 + lift), (.380, 0, .8035 + lift), (.380, -.046 * k, .8035 + lift), (.425, .026 * k, .808 + lift), (.425, 0, .808 + lift), (.425, -.026 * k, .808 + lift), (.380 + .085 * k, 0, .8115 + lift)]
    c.sheet(name, {bone: [1] * 7}, pts, [(0, 1, 4, 3), (1, 2, 5, 4), (3, 4, 6), (4, 5, 6)], [hexed(colour)] * 7)
lining("Roof", "Head", .0012, "a8413c", .93); lining("Floor", "Jaw", -.0012, "8c2f33", .93); lining("Tongue", "Jaw", .0005, "e58a7c", .55)

DARK, RUST, AMBER = "6e2a1c", "9c4222", "c9692f"
p = Plume(7)
for i in range(8):
    k = i / 7; p.feather((.13 - .04 * (1 - k), .48 + .10 * k, .54 - .003 * i), 88 - 66 * k, .30 + .05 * math.sin(k * math.pi), .095, (DARK, RUST, AMBER), 1)
for i in range(7):
    k = i / 6; p.feather((.10, .22 + .27 * k, .538 - .002 * i), 92 - 4 * k, .28 + .03 * k, .098, (DARK, RUST, AMBER), soft(k, .7, 1.1))
for row, (back, size, col) in enumerate([(.13, .17, (RUST, AMBER, AMBER)), (.16, .11, (RUST, "d98040", AMBER))]):
    for i in range(9):
        k = i / 8; sx = .21 + .42 * k
        p.feather((back - .03 * soft(k, .7, 1), sx, .552 + .012 * row), 92 - 56 * soft(k, .5, 1), size * (1 - .15 * k), .085, col, soft(sx, .40, .54), droop=.02, steps=6)
for k, x in (("L", p), ("R", p.flip())):
    w = np.array(x.w, float); c.sheet("Wing" + k, {"Wing." + k: 1 - w, "Tip." + k: w}, x.p, x.f, x.c)

AWAY = {"z": .01}
FOLDED = {"Wing.L": AWAY, "Wing.R": AWAY}
def legs_hold(pitch, move=(0, 0, 0)):
    """Feet stay where they are while the body tips and dips over them."""
    return {"Leg." + k: {"p": -pitch, "m": tuple(-v for v in move)} for k in "LR"}
def sit(pitch=0, move=(0, 0, 0), **more):
    return {**FOLDED, "Body": {"p": pitch, "m": move, **more}, **legs_hold(pitch, move)}

def perch(t):
    # Small, sharp, never in time: look, flick, look again, settle.
    y = 34 * hold(t, .08, .095, .24, .255) - 42 * hold(t, .36, .375, .52, .535) + 20 * hold(t, .70, .715, .86, .875)
    dip = bump(t, .30, .35) + .7 * bump(t, .60, .645); flick = bump(t, .30, .36) + .6 * bump(t, .37, .41) + .8 * bump(t, .60, .65)
    o = sit(-9 * dip, (0, 0, -.025 * dip), z=(1 + .012 * wave(t, 4), 1 + .016 * wave(t, 4), 1))
    return {**o, "Head": {"y": y, "r": 13 * hold(t, .14, .155, .24, .255) - 9 * hold(t, .42, .435, .52, .535), "p": 9 * dip + 2 * wave(t, 4, .1)},
            "Tail": {"p": -24 * flick + 3 * wave(t, 2), "y": 7 * wave(t, 3) * flick}}
def listen(t):
    # Right over on one side, then the other, as if the sound might be underneath.
    a = hold(t, .04, .09, .46, .51) - hold(t, .52, .57, .93, 1.0)
    o = sit(4 * abs(a), (.02 * abs(a), 0, 0))
    return {**o, "Head": {"r": 30 * a, "y": -12 * a, "p": 3 * wave(t, 2)}, "Tail": {"p": 7 * abs(a) + 2 * wave(t, 2)}}
def sung(t, long):
    top = .25 if not long else .11; open_ = hold(t, 0, top, .62 if not long else .80, .92); thrill = long * .12 * wave(t, 13) * hold(t, .2, .35, .78, .9)
    b = open_ * (1 + thrill); pre = bump(t, 0, top * .9)
    o = sit(13 * b - 5 * pre, (-.01 * b, 0, .030 * b - .012 * pre), z=(1 + .05 * b, 1 + .07 * b, 1 + .02 * b))
    return {**o, "Head": {"p": 19 * b - 4 * pre, "m": (0, 0, .02 * b)}, "Jaw": {"p": -34 * max(0, b)}, "Bib": {"z": 1 + .26 * b, "m": (.035 * b, 0, 0)},
            "Tail": {"p": 15 * b + 9 * thrill * 8}}
def note(t): return sung(t, 0)
def last(t): return sung(t, 1)
def wrong(t):
    # It heard that. A stop, feathers flat, and a small cross shake.
    stop = hold(t, .0, .05, .80, 1) + .5 * bump(t, .0, .14); shake = math.sin(TAU * 5 * t) * bump(t, .34, .72)
    o = sit(-6 * stop, (-.02 * stop, 0, -.04 * stop), z=(1 - .03 * stop, 1 - .05 * stop, 1 - .10 * min(1, stop)))
    return {**o, "Head": {"p": -7 * stop, "r": -18 * hold(t, .05, .12, .30, .38), "y": 36 * shake}, "Tail": {"p": -30 * stop, "y": -9 * shake}}
def proud(t):
    # Swells up to twice the bird, shivers it all out, and looks to see who noticed.
    puff = hold(t, .0, .22, .58, .72); sh = math.sin(TAU * 11 * t) * bump(t, .26, .60); hop = bump(t, .74, .86)
    o = sit(7 * puff, (0, 0, .07 * hop - .02 * puff), z=(1 + .17 * puff, 1 + .24 * puff, 1 + .07 * puff)); o["Body"]["y"] = 5 * sh
    o.update(legs_hold(7 * puff, (0, 0, -.081 * puff)))
    return {**o, "Head": {"p": 12 * puff, "y": -12 * sh + 34 * hold(t, .80, .89, .93, 1)}, "Bib": {"z": 1 + .28 * puff}, "Tail": {"p": 16 * puff, "y": 15 * sh}}
def hop(t):
    d = bump(t, 0, .28) + .8 * bump(t, .74, 1); air_ = bump(t, .2, .82)
    o = sit(-9 * d + 9 * air_, (0, 0, -.05 * d + .15 * air_)); o.update(legs_hold(-9 * d + 9 * air_, (0, 0, -.05 * d + .05 * air_)))
    return {**o, "Head": {"p": 7 * d - 7 * air_}, "Tail": {"p": -16 * d + 14 * air_}}
def flap(t):
    lift = 12 + 54 * wave(t, 1, .25); o = {"Body": {"p": -24, "m": (0, 0, -.05 * wave(t, 1, .25))}, "Head": {"p": 22}, "Tail": {"p": 48}, "Fold.L": {"z": (.5, 1, .9)}, "Fold.R": {"z": (.5, 1, .9)}}
    for k, m in (("L", 1), ("R", -1)):
        o["Wing." + k] = {"r": -m * lift, "p": 24 + 16 * wave(t)}; o["Tip." + k] = {"r": -m * 28 * wave(t, 1, .03)}; o["Leg." + k] = {"p": -62, "m": (0, 0, .07)}
    return o
SHUT = {"Fold.L": {"z": (.5, 1, .9)}, "Fold.R": {"z": (.5, 1, .9)}, **{"Wing." + k: {"r": m * 74, "p": -40, "z": .7} for k, m in (("L", 1), ("R", -1))}, **{"Tip." + k: {"y": m * 40} for k, m in (("L", 1), ("R", -1))}}
def bound(t):
    # Wrens fly in bursts, and fall with their wings shut in between.
    return {**SHUT, "Body": {"p": -30 - 3 * wave(t)}, "Head": {"p": 27}, "Tail": {"p": 52}, "Leg.L": {"p": -62, "m": (0, 0, .07)}, "Leg.R": {"p": -62, "m": (0, 0, .07)}}
def mix(a, b, k):
    o = {}
    for n in set(a) | set(b):
        o[n] = {}
        for q in set(a.get(n, {})) | set(b.get(n, {})):
            base = 1.0 if q == "z" else (0, 0, 0) if q == "m" else 0.0
            x, y = (v.get(n, {}).get(q, base) for v in (a, b))
            o[n][q] = tuple(np.broadcast_to(x, 3) * (1. - k) + np.broadcast_to(y, 3) * float(k)) if q in "zm" else x * (1 - k) + y * k
    return o
def put_away(o, k):
    """Shuts the wings by turning them in to the flank, then hands over to the painted ones."""
    o = {**o, **mix({n: o.get(n, {}) for n in SHUT}, SHUT, min(1, k / .8))}
    if k > .8:
        late = ease(k, .8, 1)
        for n in ("Wing.L", "Wing.R"): o[n]["z"] = (max(.01, .7 * (1 - late)),) * 3
        for n in ("Fold.L", "Fold.R"): o[n] = {"z": tuple(1 + (v - 1) * (1 - late) for v in (.5, 1, .9))}
    return o
def leave(t):
    # A crouch, gone almost before you have seen it, and a jump with the wings opening.
    down = ease(t, 0, .26) * (1 - ease(t, .33, .55)); k = ease(t, .30, .95)
    o = sit(-14 * down, (-.01 * down, 0, -.085 * down)); o["Head"] = {"p": 12 * down}; o["Tail"] = {"p": 30 * down}
    beat = flap((t * .4 / .1334) % 1); body = mix(o, beat, k)
    return put_away({**body, **{n: beat[n] for n in beat if n[:4] in ("Wing", "Tip.")}}, 1 - ease(t, .22, .50))
def arrive(t):
    # Feet out in front, two hard beats, down (at .4), and the tail says so.
    beat = flap((min(t, .4) * .5 / .1334) % 1); hit = bump(t, .38, .68); flick = bump(t, .42, .62) + .6 * bump(t, .66, .82)
    brake = {**beat, "Body": {"p": 20}, "Head": {"p": -16}, "Tail": {"p": -26}, "Leg.L": {"p": 26}, "Leg.R": {"p": 26}}
    o = sit(-9 * hit, (0, 0, -.11 * hit)); o["Head"] = {"p": 8 * hit}; o["Tail"] = {"p": 30 * flick}
    body = mix(mix(beat, brake, ease(t, 0, .2)), o, ease(t, .32, .46))
    return put_away({**body, **{n: beat[n] for n in beat if n[:4] in ("Wing", "Tip.")}}, ease(t, .42, .80))
for n, sec, fn in (("perch", 7, perch), ("listen", 3, listen), ("note", .55, note), ("last", 1.3, last), ("wrong", 1.3, wrong), ("proud", 2.4, proud), ("hop", .34, hop), ("flap", .1334, flap), ("bound", .4, bound), ("leave", .4, leave), ("arrive", .5, arrive)):
    c.clip(n, sec, fn)
c.finish(); c.save(BLEND, GLB)
print("WREN jaw points", int(c.jaw.sum()), "tris", sum(len(pg.vertices) - 2 for o in bpy.data.objects if o.type == "MESH" for pg in o.data.polygons))
