"""An ember hen. She is a small stove that has opinions: everything she does is done with
enormous seriousness, and all of it ends in her being warm somewhere.

blender -b --factory-startup --python hen.py -- <unpacked.glb> <out.glb> <out.blend>"""
import math, sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from wild import *
SRC, GLB, BLEND = sys.argv[sys.argv.index("--") + 1:][:3]

c = Painted("EmberHen", .38)
c.bone("Root", (0, 0, 0), (0, 0, .1))
c.bone("Body", (.03, 0, .24), (.03, 0, .5), "Root")
c.bone("Neck", (.12, 0, .58), (.18, 0, .74), "Body")
c.bone("Head", (.20, 0, .74), (.22, 0, .92), "Neck")
c.bone("Jaw", (.350, 0, .757), (.43, 0, .752), "Head")
c.bone("Comb", (.24, 0, .88), (.22, 0, 1.0), "Head")
c.bone("Wattle", (.35, 0, .745), (.36, 0, .66), "Head")
c.bone("Lid.L", (.300, .066, .832), (.300, .066, .87), "Head")
c.bone("Tail", (-.20, 0, .48), (-.42, 0, .70), "Body")
c.bone("Wing.L", (.20, .26, .60), (-.12, .34, .44), "Body")
c.bone("Leg.L", (.03, .112, .21), (.03, .118, .055), "Body")
c.bone("Foot.L", (.03, .118, .055), (.15, .14, .01), "Root")
c.start(SRC, gape=((.352, .7575), (.431, .7525), .056, .728))
f, s, u = c.at.T
part = pieces(c.skin); mean = np.array([c.at[part == i].mean(0) for i in range(part.max() + 1)])
size = np.bincount(part)
is_tail = np.isin(part, [i for i in range(len(size)) if mean[i][0] < -.15 and size[i] < 400])
is_wattle = np.isin(part, [i for i in range(len(size)) if mean[i][0] > .33 and mean[i][2] < .74 and size[i] < 160])
is_mark = np.isin(part, [i for i in range(len(size)) if .28 < mean[i][0] < .33 and size[i] < 160])
side = np.abs(s); L, R = s > 0, s < 0
base = .655 - .20 * (f + .05)
neck = soft(u, base - .03, base + .13) * soft(f, -.16, -.06)
head = np.maximum(soft(u, .70, .80) * soft(f, -.02, .08), soft(f, .25, .31) * soft(u, .69, .725))
comb = soft(u, .88, .93) * (f > .10)
# A wing lies on her side, tipped down towards the tail. Its edge is soft, so lifting it
# draws the down beneath along with it.
a, b = f - .055, u - .495; along, over = a * .88 + b * .47, -a * .47 + b * .88
wing = (1 - soft(np.sqrt((along / .255) ** 2 + (over / .165) ** 2), .72, 1.0)) * soft(side, .235, .275)
shank = np.hypot(f - .03, side - .115)      # her belly hangs as low as her knees
leg = (1 - soft(u, .13, .19)) * (1 - soft(shank, .055, .085) * soft(u, .075, .095)); foot = 1 - soft(u, .045, .068)
tail = is_tail.astype(float)
c.weigh({"Body": f * 0, "Jaw": c.jaw * ~is_wattle * 1.0, "Wattle": is_wattle * .9, "Tail": tail, "Comb": comb * .8 * ~is_mark, "Head": np.maximum(head, is_wattle + is_mark + 0.), "Neck": neck,
         "Foot.L": foot * L, "Foot.R": foot * R, "Leg.L": leg * L * (part == 0), "Leg.R": leg * R * (part == 0), "Wing.L": wing * L, "Wing.R": wing * R})

DARK, RUST = "4a3029", "8a4a2e"
# Lids lie on the skin itself: each point is dropped on to the face from in front of the eye.
from mathutils.bvhtree import BVHTree
me = c.skin.data; face_ = BVHTree.FromPolygons([v.co for v in me.vertices], [q.vertices[:] for q in me.polygons])
for k, m in (("L", 1), ("R", -1)):
    pts, faces, col = [], [], []; look = np.array([.50, m * .866, .0]); wide = np.array([-.866, m * .50, 0]); eye = np.array([.309, m * .080, .806])
    for i in range(6):
        for j in range(17):
            r, a_ = i / 5, TAU * j / 16; x, z = math.cos(a_) * r * .029, math.sin(a_) * r * .027
            far_ = eye + look * .2 + wide * x + np.array([0, 0, z])
            hit = face_.ray_cast(world(far_) * c.scale, world(-look))[0]
            q = np.array([-hit.y, hit.x, hit.z]) / c.scale if hit else eye
            pts.append(tuple(q + look * (.0060 * (1 - r ** 3) + .0006))); col.append(hexed("2b1510" if r > .75 and z < -.010 else "7d574a" if z > .012 else "70493c"))
    for i in range(5):
        for j in range(16):
            q = i * 17 + j; f4 = (q, q + 1, q + 18, q + 17); faces.append(f4 if m < 0 else tuple(reversed(f4)))
    c.sheet("Lid" + k, {"Lid." + k: [1] * len(pts)}, pts, faces, col)
def lining(name, bone, lift, colour, k):
    pts = [(.345, .044 * k, .7575 + lift), (.345, 0, .7575 + lift), (.345, -.044 * k, .7575 + lift), (.39, .024 * k, .755 + lift), (.39, 0, .755 + lift), (.39, -.024 * k, .755 + lift), (.345 + .078 * k, 0, .753 + lift)]
    c.sheet(name, {bone: [1] * 7}, pts, [(0, 1, 4, 3), (1, 2, 5, 4), (3, 4, 6), (4, 5, 6)], [hexed(colour)] * 7)
lining("Roof", "Head", .0012, "a8413c", .93); lining("Floor", "Jaw", -.0012, "8c2f33", .93)

feet = Stance(c)
def lids(k): return {"Lid." + q: {"z": (1, max(.02, k), 1) if k > .03 else .01} for q in "LR"}
def blink(t, *when): return lids(max(bump(t, w, w + .05) for w in when))
def rolled(move, pitch):
    """A foot tipped on to its toes or its heel lifts the ankle, and doesn't go through the floor."""
    a_ = math.radians(abs(pitch)); need = .055 * math.cos(a_) + (.20 if pitch < 0 else .07) * math.sin(a_) - .055
    return (move[0], move[1], max(move[2], need))
def stood(o, left=(0, 0, 0), right=(0, 0, 0), lp=0., rp=0.):
    left, right = rolled(left, lp), rolled(right, rp)
    feet.straight(o, "Leg.L", "Foot.L", left, lp); return feet.straight(o, "Leg.R", "Foot.R", right, rp)
def wings(up, late=None, out=0.):
    v = up if late is None else late
    return {"Wing.L": {"r": -up, "y": out}, "Wing.R": {"r": v, "y": -out}}
def breath(t, n, k=1.): return (1 + .012 * k * wave(t, n), 1 + .018 * k * wave(t, n), 1 + .006 * k * wave(t, n))
def trail(pitch, yaw=0.):
    """Her comb and wattles arrive after her head does."""
    return {"Comb": {"p": -pitch * .35, "r": yaw * .25}, "Wattle": {"p": -pitch * .8, "r": yaw * .3}}

def stand(t):
    # Each look is a jerk and then a stare, one eye at a time. The last is at nothing at all.
    y = 42 * hold(t, .06, .075, .26, .275) - 50 * hold(t, .34, .355, .58, .595) + 12 * hold(t, .70, .715, .92, .935)
    r = 15 * hold(t, .13, .145, .26, .275) + 20 * hold(t, .76, .775, .92, .935)
    sway = .018 * wave(t, 1)
    o = {"Body": {"m": (0, sway, -.004), "r": -2.5 * wave(t, 1), "z": breath(t, 4)}, "Neck": {"y": .35 * y, "p": 2 * wave(t, 4, .1)}, "Head": {"y": .65 * y, "r": r},
         "Tail": {"y": -3 * wave(t, 2), "p": -8 * bump(t, .585, .65)}, **wings(3 + 9 * bump(t, .60, .66) + 6 * bump(t, .645, .69)), **blink(t, .10, .27, .44, .60, .84), **trail(3 * wave(t, 4, .2), -.1 * y)}
    return stood(o)

def stride(t, reach, lift, duty, lean, bob, roll, head_kept, flap=0.):
    """A two-legged gait. reach: how far a foot is carried either way; duty: the share it is down."""
    def step(k):
        k %= 1
        if k < duty: return reach * (1 - 2 * k / duty), 0., 0.
        q = (k - duty) / (1 - duty); e = q * q * (3 - 2 * q)
        return reach * (2 * e - 1), lift * math.sin(math.pi * q) ** 1.1, -34 * math.sin(math.pi * min(1, q * 1.5)) + 22 * bump(q, .55, 1.0)
    (lx, lz, lp), (rx, rz, rp) = step(t), step(t + .5)
    # Down as each foot takes her, up as she passes over it, and over the foot that is down.
    o = {"Body": {"m": (0, -.030 * wave(t, 1, .25 - duty * .5 + .25), -.012 - bob * math.cos(TAU * 2 * (t - duty * .18))), "r": roll * wave(t, 1, .25 - duty * .5 + .25), "y": 5 * wave(t, 1, .25), "p": -lean}}
    return stood(o, (lx, 0, lz), (rx, 0, rz), lp, rp)
def nod(t):
    """A hen's head stays where it is in the world while she walks up to it, then jumps ahead."""
    k = (t * 2) % 1; return 1 - 2 * k / .68 if k < .68 else -1 + 2 * ease(k, .68, 1)
def walk(t):
    o = stride(t, .105, .055, .60, 2, .012, 5, True); n = nod(t + .06)
    o["Neck"] = {"p": -11 * n, "m": (.030 * n, 0, .004 * n)}; o["Head"] = {"p": 2 + 11 * n}; o["Tail"] = {"y": 5 * wave(t, 1, .1), "p": 2 * wave(t, 2)}
    return {**o, **wings(3 + 2 * wave(t, 2)), **lids(0), **trail(-9 * nod(t), 6 * wave(t, 1))}
def hurry(t):
    # Late again. Skirts up, neck out, rolling like a small boat.
    o = stride(t, .165, .095, .39, 9, .020, 11, False)
    o["Neck"] = {"p": -15 + 4 * wave(t, 2), "m": (.03, 0, 0)}; o["Head"] = {"p": 22 - 3 * wave(t, 2, .1)}; o["Tail"] = {"y": 10 * wave(t, 1, .1), "p": 9 + 5 * wave(t, 2, .2)}
    return {**o, **wings(20 + 6 * wave(t, 2), 20 + 6 * wave(t, 2, .15), 6), **lids(0), **trail(12 * wave(t, 2, .3), 16 * wave(t, 1, .1))}
def scatter(t):
    # All dignity gone.
    o = stride(t, .190, .12, .34, 17, .028, 13, False)
    o["Neck"] = {"p": -12, "m": (.04, 0, .01)}; o["Head"] = {"p": 26, "y": 7 * wave(t, 1)}; o["Jaw"] = {"p": -20 - 6 * wave(t, 2)}; o["Tail"] = {"p": 20 + 8 * wave(t, 2), "y": 10 * wave(t, 1)}
    return {**o, **wings(44 + 30 * wave(t, 2), 44 + 30 * wave(t, 2, .07), 10), **lids(0), **trail(18 * wave(t, 2, .3), 18 * wave(t, 1))}

def dip(k, yaw=0., at=0.):
    """Beak to the ground at k = 1: the whole of her tips, hinged at the hip, tail going up."""
    o = {"Body": {"p": -43 * k, "m": (-.035 * k, at, -.045 * k)}, "Neck": {"p": -34 * k, "m": (.035 * k, 0, -.035 * k), "y": yaw}, "Head": {"p": -6 * k}, "Tail": {"p": -10 * k}}
    return o
def peck(t):
    # A look first. Three quick stabs at the same crumb, a think, one more, and up to swallow.
    down = hold(t, .16, .24, .70, .80); stab = sum(bump(t, w, w + .050) for w in (.275, .345, .42, .62))
    k = down * (.76 + .19 * min(1, stab)); up = hold(t, .80, .86, .93, 1)
    o = dip(k, 7 * hold(t, .46, .49, .58, .61)); o["Head"]["y"] = 26 * hold(t, .03, .045, .13, .16) + 14 * hold(t, .46, .485, .58, .61); o["Head"]["p"] += 15 * up
    o["Body"]["z"] = breath(t, 2); o["Jaw"] = {"p": -12 * sum(bump(t, w - .015, w + .03) for w in (.275, .345, .42, .62)) - 6 * bump(t, .84, .88) - 6 * bump(t, .89, .93)}
    return stood({**o, **wings(3 + 4 * down), **blink(t, .14, .50, .90), **trail(-14 * stab + 8 * up)})
def scratch(t):
    # Step up, two rakes with the left, one with the right, then back to see what that did.
    def rake(a, b):
        k = (t - a) / (b - a)
        if not 0 <= k <= 1: return 0., 0., 0.
        if k < .30: q = ease(k, 0, .30); return .11 * q, .050 * math.sin(math.pi * q * .5), 12 * q
        if k < .58: q = ease(k, .30, .58); return .11 - .25 * q, .050 * (1 - ease(k, .30, .38)) + .012 * q, 12 - 34 * q
        q = ease(k, .58, 1); return -.14 * (1 - q), .012 * (1 - q) + .05 * math.sin(math.pi * q), -22 * (1 - q)
    l = [sum(v) for v in zip(rake(.10, .25), rake(.25, .40))]; r = rake(.44, .59); look = hold(t, .60, .72, .90, 1.0); busy = hold(t, .0, .10, .58, .66)
    lean = hold(t, .03, .10, .38, .42) - hold(t, .40, .45, .57, .62)
    o = dip(.16 * busy + .78 * look, 0, -.045 * lean); o["Body"]["r"] = 7 * lean; o["Body"]["z"] = breath(t, 2)
    o["Head"]["p"] += 10 * busy; o["Head"]["y"] = 26 * hold(t, .74, .76, .81, .83) - 24 * hold(t, .83, .85, .90, .92); o["Tail"]["y"] = -8 * lean
    return stood({**o, **wings(5 + 7 * busy), **blink(t, .42, .82), **trail(4 * wave(t, 5) * busy)}, (l[0], 0, l[1]), (r[0], 0, r[1]), l[2], r[2])

LOW = -.118      # as far down as she goes before her feathers touch
def sat(t=0., k=1., **more):
    """Down on her own feet, and twice as wide."""
    o = {"Body": {"m": (0, 0, LOW * k), "p": 2 * k, "z": (1 + .05 * k, 1 + .07 * k, 1 - .05 * k)}, "Tail": {"p": -14 * k}, **wings(5 * k), **lids(0)}
    o.update(more); return stood(o, (.0, -.02 * k, 0), (.0, .02 * k, 0))
def settle(t):
    # Half way, a shuffle, a better shuffle, and down. She looks to see who is watching.
    k = .55 * ease(t, .05, .25) + .45 * ease(t, .55, .78); sh = math.sin(TAU * 7 * t) * (bump(t, .24, .46) + .7 * bump(t, .46, .72)); fluff = bump(t, .70, .95)
    o = sat(t, k); o["Body"].update({"y": 7 * sh, "r": 6 * sh, "z": (1 + .05 * k + .08 * fluff, 1 + .07 * k + .12 * fluff, 1 - .05 * k + .03 * fluff)})
    o.update(wings(5 * k + 10 * abs(sh) + 14 * fluff, 5 * k + 9 * abs(sh) + 12 * bump(t, .73, .97))); o["Head"] = {"p": -9 * bump(t, .05, .40), "y": -7 * sh + 30 * hold(t, .83, .85, .95, 1.0)}
    o.update(trail(0, 20 * sh)); return stood(o, (0, -.02 * k, 0), (0, .02 * k, 0))
def sit(t):
    y = 28 * hold(t, .12, .135, .36, .375) - 34 * hold(t, .52, .535, .80, .815)
    o = sat(t); o["Body"]["z"] = tuple(a * b for a, b in zip((1.05, 1.07, .95), breath(t, 3, 1.3))); o["Neck"] = {"y": .3 * y, "m": (-.01, 0, -.02)}; o["Head"] = {"y": .7 * y, "r": 11 * hold(t, .58, .595, .80, .815)}
    return stood({**o, **blink(t, .09, .37, .62, .82), **trail(2 * wave(t, 3), -.1 * y)}, (0, -.02, 0), (0, .02, 0))
DOZE = {"Neck": {"p": 7, "m": (-.045, 0, -.085)}, "Head": {"p": -17, "m": (-.02, 0, -.03)}}
def puffed(t, n): return tuple(a * b for a, b in zip((1.09, 1.13, .97), breath(t, n, 2.2)))
def drift(t):
    # Going. A nod, a jerk awake to pretend she wasn't, and gone.
    sink_ = .75 * hold(t, .05, .36, .40, .43) + ease(t, .55, .95); o = mix(sat(t), {**sat(t), **DOZE}, sink_)
    o["Body"]["z"] = tuple(a + (b - a) * ease(t, .5, 1) for a, b in zip((1.05, 1.07, .95), puffed(0, 2)))
    o["Head"]["y"] = 18 * hold(t, .41, .425, .52, .58); o.update(lids(min(1, .85 * hold(t, .05, .30, .39, .41) + ease(t, .54, .80)))); o.update(trail(-5 * sink_))
    return stood(o, (0, -.02, 0), (0, .02, 0))
def sleep(t):
    o = {**sat(t), **DOZE}; o["Body"] = {**o["Body"], "z": puffed(t, 2)}
    o["Head"] = {**DOZE["Head"], "p": -17 + 2.5 * wave(t, 2, -.1), "r": 2 * wave(t, 1)}
    return stood({**o, **lids(1), **wings(7 + 2 * wave(t, 2)), **trail(3 * wave(t, 2, -.2))}, (0, -.02, 0), (0, .02, 0))
def pillow(t):
    """Asleep with her cheek on something to her left that is warm, and not hers."""
    o = sleep(t); o["Body"] = {**o["Body"], "r": 7 + .8 * wave(t, 2), "y": 5, "m": (0, .035, LOW)}
    o["Neck"] = {**DOZE["Neck"], "r": 13, "y": 9}; o["Head"] = {"p": -12 + 2 * wave(t, 2, -.1), "m": (-.01, 0, -.02), "r": 20, "y": 7}
    return stood({**o, **trail(3 * wave(t, 2, -.2), 22)}, (0, -.02, 0), (0, .02, 0))
def glare(t):
    # Woken. Up comes the head, round it goes, and the thing that did it is looked at, hard, twice,
    # shoved with the whole of her, and told.
    up = ease(t, .0, .07); back = ease(t, .84, 1); k = up * (1 - back); push = bump(t, .48, .66); turn = 62 * hold(t, .12, .15, .78, .84)
    o = mix({**sat(t), **DOZE}, sat(t), k); o["Body"]["z"] = tuple(a + (b - a) * (1 - k) for a, b in zip((1.0, 1.02, 1.0), puffed(0, 2)))
    o["Body"].update({"y": 12 * hold(t, .30, .42, .66, .80) + 16 * push, "r": 9 * push, "m": (0, .05 * push, LOW + .03 * push)})
    o["Neck"] = {**o.get("Neck", {}), "y": .42 * turn}; o["Head"] = {**o.get("Head", {}), "y": .58 * turn, "r": 16 * hold(t, .24, .26, .40, .42) - 13 * hold(t, .70, .72, .80, .84)}
    o["Jaw"] = {"p": -20 * bump(t, .69, .73) - 16 * bump(t, .74, .78)}; o.update(lids((1 - k) + .32 * k * hold(t, .16, .2, .8, .84))); o.update(wings(7 + 16 * push + 8 * bump(t, .0, .12), 7 + 8 * bump(t, 0, .12))); o.update(trail(-10 * bump(t, .02, .14), -.2 * turn * bump(t, .12, .2)))
    return stood(o, (0, -.02, 0), (0, .02, 0))
def rise(t):
    # Bottom first, a stretch of one leg and the wing over it, and everything shaken back.
    k = 1 - ease(t, .02, .30); st = hold(t, .30, .46, .56, .68); sh = math.sin(TAU * 9 * t) * bump(t, .68, .96)
    o = sat(t, k); o["Body"].update({"p": 2 * k - 15 * bump(t, .02, .34) - 8 * st, "r": -7 * st, "m": (.01 * st, -.035 * st, LOW * k + .01 * st), "y": 7 * sh})
    o.update({"Wing.L": {"r": -34 * st - 12 * abs(sh), "y": 12 * st}, "Wing.R": {"r": 10 * abs(sh)}, "Head": {"p": 8 * st, "y": -9 * sh}, "Tail": {"p": -14 * k + 10 * st, "y": 9 * sh}, **trail(0, 24 * sh), **lids(.7 * st)})
    return stood(o, (-.15 * st, 0, .035 * st), (0, .02 * k, 0), -30 * st)
def hop(t):
    # Consider it. Crouch. Up, with much more wing than it needed, and a stumble.
    d = hold(t, .0, .26, .32, .42) + .75 * bump(t, .70, 1); a_ = bump(t, .34, .80); tuck = .07 * a_
    o = {"Body": {"p": -12 * d + 13 * a_, "m": (0, 0, -.075 * d + .03 * a_)}, "Neck": {"p": 8 * d - 7 * a_}, "Head": {"y": 24 * hold(t, .05, .08, .16, .2)}, "Jaw": {"p": -16 * a_}, "Tail": {"p": 16 * a_ - 12 * d}, **lids(0)}
    beat = 50 * a_ * (1 + .8 * math.sin(TAU * t * 5)); o.update(wings(beat, .9 * beat, 8 * a_)); o.update(trail(14 * a_ - 10 * d))
    return stood(o, (.04 * a_, 0, tuck), (-.02 * a_, 0, tuck * .8), -25 * a_ + 14 * bump(t, .6, .78), -32 * a_ + 10 * bump(t, .62, .8))
def dust(t):
    # On her side in the dry earth, throwing it up over herself with a wing and both feet.
    roll = 17 * wave(t, 1); d = .5 + .5 * math.sin(TAU * 8 * t); on = .5 + .5 * wave(t, 2, .1)
    o = sat(t); o["Body"].update({"r": roll, "y": 6 * wave(t, 1, .2) + 2.5 * math.sin(TAU * 8 * t) * on, "m": (.01 * wave(t, 2), .03 * wave(t, 1), LOW - .004), "z": (1.10, 1.15, .94)})
    o.update({"Wing.L": {"r": -(12 + 26 * d * on)}, "Wing.R": {"r": 12 + 26 * (1 - d) * (1 - on)}, "Neck": {"y": 12 * wave(t, 1, .1), "p": -9, "r": -.5 * roll}, "Head": {"y": 10 * wave(t, 2), "r": -.4 * roll}, "Tail": {"p": 8 + 8 * wave(t, 4), "y": 10 * wave(t, 1, .3)}, **lids(.45 + .4 * on), **trail(6 * wave(t, 8), 10 * wave(t, 4))})
    return stood(o, (.05 * d * on, .0, 0), (.05 * (1 - d) * on, 0, 0))
MOVES = (("stand", 6, stand), ("walk", .5333, walk), ("hurry", .3333, hurry), ("scatter", .2667, scatter), ("peck", 2.8, peck), ("scratch", 3, scratch), ("settle", 2.4, settle), ("sit", 5, sit),
         ("drift", 3.4, drift), ("sleep", 5, sleep), ("pillow", 5, pillow), ("glare", 4, glare), ("rise", 2.4, rise), ("hop", .9, hop), ("dust", 2.4, dust))
only = os.environ.get("ONLY")
for n, sec, fn in MOVES:
    if not only or n in only.split(","): c.clip(n, sec, fn)
c.embers(); c.finish(); c.save(BLEND, GLB)
print("HEN jaw", int(c.jaw.sum()), "wattle", int(is_wattle.sum()), "tail", int(is_tail.sum()), "tris", sum(len(pg.vertices) - 2 for o in bpy.data.objects if o.type == "MESH" for pg in o.data.polygons))
