"""The small owl of the wood. It wants to know what you are before you know where it is:
everything but the head stays still, and the head arrives in quick, certain turns.

blender -b --factory-startup --python owl.py -- <unpacked.glb> <out.glb> <out.blend>"""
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

c = Painted("ScopsOwl", .34)
c.bone("Root", (0, 0, 0), (0, 0, .1))
c.bone("Body", (-.02, 0, .30), (.0, 0, .55), "Root")
c.bone("Head", (.03, 0, .575), (.03, 0, .80), "Body")
c.bone("Jaw", (.262, 0, .640), (.30, 0, .60), "Head")
c.bone("Tuft.L", (.06, .15, .84), (.03, .24, .98), "Head")
c.bone("Lid.L", (.235, .115, .775), (.27, .115, .775), "Head")
c.bone("Throat", (.16, 0, .52), (.27, 0, .52), "Body")
c.bone("Tail", (-.20, 0, .24), (-.31, 0, .10), "Body")
c.bone("Fold.L", (.02, .17, .50), (-.20, .20, .2), "Body")
c.bone("Wing.L", (.05, .15, .52), (.05, .50, .52), "Body")
c.bone("Tip.L", (.05, .50, .52), (.0, .95, .52), "Wing.L")
c.bone("Leg.L", (.03, .11, .17), (.05, .11, .02), "Body")
c.start(SRC)
f, s, u = c.at.T
side = np.abs(s)
neck = soft(u, .565 - .06 * soft(f, .05, .25), .615 - .06 * soft(f, .05, .25))
tuft = soft(u, .83, .90) * soft(side, .12, .17)
legs = (1 - soft(u, .13, .19)) * soft(f, -.10, -.04) 
fold = soft(side, .165 - .05 * (1 - soft(f, -.2, .1)), .215 - .05 * (1 - soft(f, -.2, .1))) * (1 - soft(u, .56, .60)) * soft(u, .1, .16)
tail = (1 - soft(u, .17, .27)) * (1 - soft(f, -.19, -.11))
throat = soft(f, .16, .24) * np.exp(-((u - .51) / .075) ** 2) * (1 - soft(side, .05, .17)) * .8
L, R = s > 0, s < 0
c.weigh({"Body": f * 0, "Tuft.L": tuft * L, "Tuft.R": tuft * R, "Head": neck, "Leg.L": legs * L, "Leg.R": legs * R,
         "Fold.L": fold * L, "Fold.R": fold * R, "Tail": tail, "Throat": throat})

# The open wing: broad and blunt, as an owl's is, which is why it makes no sound.
DARK, RUST, AMBER, CREAM = "54261a", "8a3b1e", "c8793f", "e9c08c"
p = Plume()
for i in range(10):      # primaries, fanned from the wrist
    k = i / 9
    p.feather((.035 - .05 * (1 - k), .50 + .12 * k, .52 - .0025 * i), 86 - 72 * k, .40 + .07 * math.sin(k * math.pi * .8), .085, (DARK, AMBER, CREAM), 1, bars=3.5)
for i in range(9):       # secondaries
    k = i / 8
    p.feather((.0, .17 + .33 * k, .518 - .002 * i), 92 - 5 * k, .33 + .05 * k, .088, (DARK, AMBER, CREAM), soft(k, .7, 1.1), bars=3)
for row, (back, size, col) in enumerate([(.02, .21, (RUST, AMBER, CREAM)), (.045, .14, (RUST, CREAM, CREAM)), (.07, .09, (RUST, AMBER, CREAM))]):
    for i in range(12):
        k = i / 11; sx = .15 + .52 * k
        p.feather((back - .045 * soft(k, .7, 1), sx, .532 + .010 * row), 92 - 62 * soft(k, .5, 1), size * (1 - .15 * k), .075, col, soft(sx, .42, .56), droop=.02, steps=5)
q = p.flip()
for k, x in (("L", p), ("R", q)):
    w = np.array(x.w, float)
    c.sheet("Wing" + k, {"Wing." + k: 1 - w, "Tip." + k: w}, x.p, x.f, x.c)
# Lids: a shallow painted cap just in front of each eye, closed down from above.
for k, m in (("L", 1), ("R", -1)):
    pts, faces, col = [], [], []
    for i in range(7):
        for j in range(17):
            r, a = i / 6, TAU * j / 16
            y, z = math.cos(a) * r * .066, math.sin(a) * r * .066
            pts.append((.262 - .05 * r * r - .25 * abs(y) * (y > 0), m * (.118 + y), .735 + z)); col.append(hexed(RUST if z > -.045 else CREAM))
    for i in range(6):
        for j in range(16): 
            a = i * 17 + j; faces.append((a, a + 1, a + 18, a + 17))
    # Ahead is the way they face, or the game leaves one out.
    q = [np.array(pts[i], float) for i in faces[len(faces) // 2]]
    if np.cross(q[1] - q[0], q[3] - q[0])[0] < 0: faces = [tuple(reversed(f)) for f in faces]
    c.sheet("Lid" + k, {"Lid." + k: [1] * len(pts)}, pts, faces, col)

# Its beak was made shut, and hangs over its chin. Under the hook there is a mouth and a lower half
# of the beak, shrunk away behind it until it calls.
def chin():
    pts, faces, col = [], [], []
    for i, (across, down) in enumerate([(0, 0), (.030, -.004), (.034, -.026), (.022, -.050), (0, -.060), (-.022, -.050), (-.034, -.026), (-.030, -.004)]):
        pts.append((.286 - .25 * abs(across) + .10 * down, across, .655 + down)); col.append(hexed("5c1a1c"))
    faces += [(0, i, i + 1) for i in range(1, 7)]
    n = len(pts)
    for across, down, out in [(.024, -.034, .004), (0, -.030, .022), (-.024, -.034, .004), (.017, -.056, .004), (0, -.070, .018), (-.017, -.056, .004)]:
        pts.append((.284 + out * .6, across, .652 + down)); col.append(hexed("3d3430"))
    faces += [(n, n + 3, n + 4, n + 1), (n + 1, n + 4, n + 5, n + 2)]
    faces += [tuple(reversed(q)) for q in faces]
    c.sheet("Chin", {"Jaw": [1] * len(pts)}, pts, faces, col)
chin()
AWAY = {"z": .01}
OPEN, SHUT = {"z": (1, 1, .01)}, {"z": 1}
def lids(amount):
    z = max(.01, amount); return {"Lid.L": {"z": (1, 1, z) if z > .02 else .01}, "Lid.R": {"z": (1, 1, z) if z > .02 else .01}}
def blink(t, *when): return lids(max([bump(t, w, w + .035) for w in when] + [0]))
FOLDED = {"Jaw": AWAY, "Wing.L": AWAY, "Wing.R": AWAY, "Tip.L": {}, "Tip.R": {}}
def breath(t, n): return {"Body": {"z": (1 + .010 * wave(t, n), 1 + .014 * wave(t, n), 1)}}
def tufts(up, lag=0): return {"Tuft.L": {"p": up, "r": 5 * lag}, "Tuft.R": {"p": up * .8, "r": -4 * lag}}

def perch(t):
    # Three looks, each quick and then quite still, and never evenly spaced.
    y = 48 * hold(t, .10, .125, .33, .355) - 78 * hold(t, .46, .49, .70, .735) 
    r = 16 * hold(t, .20, .22, .33, .355)
    return {**FOLDED, **breath(t, 3), **blink(t, .11, .29, .47, .62, .84), **tufts(5 * wave(t, 2)),
            "Head": {"y": y, "r": r, "p": 2 * wave(t, 3, .1)}, "Tail": {"p": -4 * bump(t, .5, .6)}}
def stand(lean, moved):
    # Both legs, so that the feet stay where they were when the body leans and moves over them.
    c_, s_ = np.cos(np.radians(lean)), np.sin(np.radians(lean)); x, z = .05, -.13
    fore, up = x - moved[0], z - moved[2]
    return {"Leg." + k: {"p": -lean, "m": (fore * c_ + up * s_ - x, -moved[1], up * c_ - fore * s_ - z)} for k in "LR"}
def bob(t):
    # Finding the distance: down and across and up, with the eyes never leaving you.
    a = bump(t, .05, .45) + .8 * bump(t, .45, .85); x = .05 * (bump(t, .05, .45) - bump(t, .45, .85))
    return {**FOLDED, **blink(t, .93), **tufts(14 * ease(t, 0, .1) * (1 - ease(t, .9, 1))),
            "Body": {"p": -13 * a, "m": (.01 * a, x, -.035 * a)}, "Head": {"p": 13 * a, "r": -9 * (bump(t, .05, .45) - bump(t, .45, .85)), "m": (.015 * a, 0, -.02 * a)},
            **stand(-13 * a, (.01 * a, x, -.035 * a))}
def call(t):
    # One note: dips to fill itself, then up tall and sends it at the sky, throat round and beak
    # open, stays there for as long as it sounds, and listens, head over, for the answer.
    fill = ease(t, .03, .16) * (1 - ease(t, .18, .235)); up = ease(t, .18, .235) * (1 - ease(t, .34, .50)); sag = bump(t, .44, .58)
    lean = -17 * fill + 13 * up - 4 * sag; rise = -.055 * fill + .020 * up - .012 * sag
    return {**FOLDED, **lids(bump(t, .52, .57) + bump(t, .92, .96)), **tufts(-16 * fill - 20 * up + 12 * hold(t, .55, .62, .9, 1)),
            "Jaw": {"z": max(.01, up), "p": -14 * up},
            "Throat": {"z": 1 + .55 * up + .1 * fill, "m": (.020 * up, 0, .006 * up)},
            "Body": {"p": lean, "m": (-.01 * up, 0, rise), "z": (1 - .02 * up + .04 * fill, 1 - .03 * up + .07 * fill, 1 + .07 * up)},
            "Head": {"p": 13 * fill + 24 * up, "m": (0, 0, .012 * up), "y": 24 * hold(t, .58, .62, .90, 1), "r": 12 * hold(t, .58, .64, .90, 1)},
            "Tail": {"p": 20 * fill - 22 * up}, **stand(lean, (-.01 * up, 0, rise))}
def doze(t):
    return {**FOLDED, **breath(t, 1), **lids(1 - .35 * bump(t, .55, .7)), **tufts(-14), "Head": {"p": -9 - 2 * wave(t), "m": (0, 0, -.03)}}
def air(pitch, lift, lag, sweep=0, reach=1., feet=0., twist=0.):
    o = {"Body": {"p": -pitch}, "Head": {"p": pitch * .92}, "Jaw": AWAY, "Tail": {"p": 10 + .25 * pitch}, "Fold.L": {"z": (.35, 1, .8)}, "Fold.R": {"z": (.35, 1, .8)}, **lids(0), **tufts(-22)}
    for k, m in (("L", 1), ("R", -1)):
        o["Wing." + k] = {"r": -m * lift, "p": pitch * .9 + twist, "y": m * sweep, "z": max(.01, reach)}
        o["Tip." + k] = {"r": -m * lag, "y": m * sweep * .8}
        o["Leg." + k] = {"p": -65 * (1 - feet) + 55 * feet, "m": (0, 0, .05 * (1 - feet))}
    return o
def stow(o, k):
    """Shuts the open wings by turning them: down, back and in along the flank. Only once they cover
    the painted folded ones (the last tenth of k) do the two change places."""
    shut = {}
    for n, m in (("L", 1), ("R", -1)):
        shut["Wing." + n] = {"r": m * 76, "p": -56, "z": .62}; shut["Tip." + n] = {"r": m * 4, "y": m * 38}
        shut["Fold." + n] = {}
    part = {n: o.get(n, {}) for n in shut}
    o = {**o, **blend(part, shut, ease(k, 0, .88))}
    if k > .88:
        for n in ("Wing.L", "Wing.R"): o[n]["z"] = (max(.01, .62 * (1 - ease(k, .88, 1))),) * 3
    return o
def sink(d, lean=0.):
    """Down on its legs by d, its feet staying where they are."""
    return {"Body": {"p": lean, "m": (0, 0, -d)}, "Head": {"p": -lean * .9}, "Leg.L": {"p": -lean, "m": (0, 0, d)}, "Leg.R": {"p": -lean, "m": (0, 0, d)}}
def flap(t):
    o = air(50, 14 + 44 * wave(t, 1, .25), 6 + 24 * wave(t, 1, .03), 6 - 6 * wave(t), twist=12 * wave(t))
    o["Body"]["m"] = (0, 0, -.035 * wave(t, 1, .25)); return o
def glide(t):
    # Resting between its quick beats, with slow soft ones: held out still, the wings are edge-on to
    # anybody behind it and it looks as if it has none.
    o = air(54, 20 + 27 * wave(t, 3, .25), -4 + 16 * wave(t, 3, .03), 10, twist=-16 + 8 * wave(t, 3)); o["Body"]["r"] = 5 * wave(t, 1, .2)
    o["Body"]["m"] = (0, 0, -.022 * wave(t, 3, .25)); return o
def blend(a, b, k):
    o = {}
    for n in set(a) | set(b):
        x, y = a.get(n, {}), b.get(n, {}); o[n] = {}
        for q in set(x) | set(y):
            base = 1.0 if q == "z" else (0, 0, 0) if q == "m" else 0.0
            p0, p1 = (np.broadcast_to(np.array(v.get(q, base), float), (3,)) if q in "zm" else v.get(q, base) for v in (x, y))
            v = p0 * (1 - k) + p1 * k; o[n][q] = tuple(v) if q in "zm" else v
    return o
def takeoff(t):
    # Down into its legs and held there, and it opens up before it goes: its feet leave at the half,
    # with the wings at the top of the first stroke.
    down = ease(t, 0, .2) * (1 - ease(t, .38, .52))
    still = {**perch(0), **sink(.13 * down, -20 * down), "Tail": {"p": 26 * down}}
    o = blend(still, flap(0 if t < .5 else (t - .5) / .5), ease(t, .36, .56))
    up = flap(0)
    for n in ("Wing.L", "Wing.R", "Tip.L", "Tip.R"): o[n] = (up if t < .5 else flap((t - .5) / .5))[n]
    return stow(o, 1 - ease(t, .24, .48))
def land(t):
    # Wings up and back as a brake, one whole beat against the air, feet down (at .55), the weight
    # coming through the legs, and only then are the wings put away.
    beat = math.cos(TAU * min(1, max(0, (t - .14) / .40)))
    brake = air(-14, 24 + 40 * beat, 12 + 22 * math.cos(TAU * min(1, max(0, (t - .19) / .40))), -14 + 10 * beat, feet=1, twist=-30)
    o = blend(flap(0), brake, ease(t, 0, .16)); hit = bump(t, .52, .84)
    still = {**perch(0), **sink(.12 * hit, -14 * hit), "Tail": {"p": -18 * hit}, **lids(.5 * hit)}
    wings = {n: o[n] for n in ("Wing.L", "Wing.R", "Tip.L", "Tip.R")}
    o = {**blend(o, still, ease(t, .46, .60)), **wings}
    return stow(o, ease(t, .58, .86))
for n, sec, fn in (("perch", 9, perch), ("bob", 1.5, bob), ("call", 2.4, call), ("doze", 5, doze), ("flap", .44, flap), ("glide", 2.6, glide), ("takeoff", .8, takeoff), ("land", 1.1, land)):
    c.clip(n, sec, fn)
c.finish()
c.save(BLEND, GLB)
print("OWL tris", sum(len(pg.vertices) - 2 for o in bpy.data.objects if o.type == "MESH" for pg in o.data.polygons))
