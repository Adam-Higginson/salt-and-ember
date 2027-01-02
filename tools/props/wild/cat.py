"""The harbour cat. It belongs to nobody, and everything it thinks is in its tail.

blender -b --factory-startup --python cat.py -- <unpacked.glb> <out.glb> <out.blend>
Then draw its fur again: py fur.py <out>_fur.npz <folder>/cat"""
import math, sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from wild import *
SRC, GLB, BLEND = sys.argv[sys.argv.index("--") + 1:][:3]

FORE, HIND = (.285, .070), (-.045, .088)     # where its legs come down, once they are level
LINE = np.array([(-.10, .0, .36), (-.17, .0, .298), (-.23, .0, .196), (-.30, .0, .114), (-.40, .0, .064), (-.50, .0, .10)])
SWING = ((-.50, .129), (-.47, .116), (-.44, .095), (-.41, .075), (-.38, .057), (-.35, .049), (-.32, .041), (-.29, .021), (-.23, .009), (-.17, 0))
c = Painted("HarbourCat", .755)
c.bone("Root", (0, 0, 0), (0, 0, .1))
c.bone("Body", (.12, 0, .32), (.12, 0, .46), "Root")
c.bone("Chest", (.20, 0, .33), (.20, 0, .46), "Body")
c.bone("Hips", (.06, 0, .33), (.06, 0, .46), "Body")
c.bone("Neck", (.28, 0, .40), (.33, 0, .50), "Chest")
c.bone("Head", (.33, 0, .50), (.43, 0, .50), "Neck")
c.bone("Ear.L", (.345, .085, .610), (.365, .105, .700), "Head")
c.bone("Lid.L", (.440, .060, .560), (.440, .060, .60), "Head")
for i in range(5): c.bone(f"Tail{i}", tuple(LINE[i]), tuple(LINE[i + 1]), f"Tail{i - 1}" if i else "Hips")
c.bone("Fore.L", (.255, .072, .30), (.262, .068, .135), "Chest")
c.bone("ForeLow.L", (.262, .068, .135), (.262, .068, .045), "Fore.L")
c.bone("ForePaw.L", (.262, .068, .045), (.340, .072, .010), "Root")
c.bone("Hind.L", (-.020, .085, .30), (-.090, .086, .115), "Hips")
c.bone("HindLow.L", (-.090, .086, .115), (-.085, .090, .045), "Hind.L")
c.bone("HindPaw.L", (-.085, .090, .045), (.005, .095, .010), "Root")

def level(p):
    """The model was caught in mid step with its tail to one side. Paws level, tail behind."""
    if len(p) == 1: return p                     # the bones are given as they should be
    q = p.copy(); f, s, u = p.T; side = np.abs(s)
    tail = soft(-f, .150, .185) * (1 - soft(side, .075, .10) * soft(-f, -.5, .0) * (f > -.2)); legs = 1 - soft(u, .13, .27)
    fore, hind = (f > .17) * legs, (f < .13) * legs * (1 - tail)
    q[:, 0] += fore * np.where(s > 0, .013, -.013) + hind * np.where(s > 0, -.066, .038)
    xs, ys = zip(*SWING); q[:, 1] -= np.interp(f, xs, ys) * (f < -.17)
    return q
c.start(SRC, warp=level)
f, s, u = c.at.T; L, R = s > 0, s < 0; side = np.abs(s); part = pieces(c.skin)
head = np.maximum(soft(.75 * f + .66 * u, .50, .60) * soft(u, .40, .475), part > 0); neck = soft(.6 * f + .8 * u, .44, .55) * soft(f, .14, .26) * soft(u, .32, .42)
ear = soft(u, .600, .635) * soft(side, .035, .060) * (part == 0)
chain = np.stack([np.linalg.norm(c.at - LINE[0], axis=1)] * 1, 1)[:, 0]
seg = LINE[1:] - LINE[:-1]; T = np.stack([np.clip(((c.at - LINE[i]) @ seg[i]) / (seg[i] @ seg[i]), 0, 1) for i in range(5)], 1)
far = np.stack([np.linalg.norm(c.at - (LINE[i] + T[:, i:i + 1] * seg[i]), axis=1) for i in range(5)], 1); near = far.argmin(1); along = near + T[np.arange(len(f)), near]
tail = soft(-f, .118, .160) * (1 - soft(far.min(1) - .030 * (f < -.17), .060, .085)) * np.where(f < -.19, 1, soft(u, .16, .22)); tail = np.maximum(np.where(f < -.19, 1., tail), soft(-f, .122, .150) * (1 - soft(u, .24, .30)) * (1 - soft(side, .050, .066)))
front = f > .12; low = 1 - soft(u, .100, .150); paw = 1 - soft(u, .052, .074)
leg = np.where(front, 1 - soft(u, .19, .27), (1 - soft(u, .19, .29)) * (1 - soft(f, .03, .12) * soft(u, .14, .18)))
chest = soft(f, .08, .24); hips = 1 - soft(f, .0, .20)
w = {"Body": f * 0, "Ear.L": ear * L, "Ear.R": ear * R, "Head": head, "Neck": neck}
for i in range(4, -1, -1): w[f"Tail{i}"] = tail * soft(along, i - .35, i + .35) if i else tail
for n, m in (("Fore", front), ("Hind", ~front)):
    for k, q in (("L", L), ("R", R)): w[f"{n}Paw.{k}"] = paw * m * q; w[f"{n}Low.{k}"] = low * m * q; w[f"{n}.{k}"] = leg * m * q
c.weigh({**w, "Chest": chest, "Hips": hips})
# Its coat: back from the nose, down the chest and legs, out along the tail. Deep at the cheeks, the bib,
# the breeches and the tail, velvet on the face and paws, and none at all on its eyes and nose.
def unit(v): return v / np.maximum(np.linalg.norm(v, axis=1, keepdims=True), 1e-6)
def over(a, b, k): return a * (1 - k[:, None]) + b * k[:, None]
NOSE = np.array([f[head > .9].max(), 0, .530]); EYES = np.stack([np.full(len(f), .440), .060 * np.sign(s), np.full(len(f), .560)], 1)
eye = np.linalg.norm((c.at - EYES) / (.050, .040, .036), axis=1); snout = np.linalg.norm(c.at - NOSE, axis=1); hue = c.paint()
green = (hue[:, 1] > hue[:, 0] * 1.10) | (hue.max(1) < .17)
bare = np.maximum((1 - soft(eye, .8, 1.05)) * (head > .5), (1 - soft(snout, .010, .020))); bare = np.maximum(bare, green * (head > .5))
lies = np.tile([-1., 0, -.30], (len(f), 1)); lies = over(lies, np.array([-.25, 0, -1.]), soft(f, .17, .27) * (1 - head)); lies = over(lies, np.array([-.30, 0, -1.]), leg)
lies = over(lies, seg[near] / np.linalg.norm(seg[near], axis=1)[:, None], tail); lies = over(lies, unit(c.at - NOSE), head); lies = unit(over(lies, np.array([-.2, 0, 1.]), ear))
long = .52 + .24 * soft(f, .18, .28) * soft(u, .22, .30) * (1 - head) + .25 * (1 - soft(f, -.10, .0)) * (1 - tail) * soft(u, .12, .2) + .30 * tail + .15 * (1 - soft(u, .20, .25)) * (1 - leg)
long = long * (1 - .78 * head) + head * (.50 * soft(snout, .07, .20) + .35 * soft(side, .07, .12) * (1 - soft(u, .50, .56))) * .8
long = long * (1 - .55 * leg * (1 - soft(u, .10, .20))) * (1 - .1 * paw * (1 - tail)) * (1 - .72 * ear) * soft(eye, 1.0, 1.7) * soft(snout, .016, .06) * (1 - bare)
c.furred("cat", os.path.splitext(GLB)[0] + "_fur.npz", lies, np.clip(long, 0, 1), np.clip(bare, 0, 1))
c.lids((.440, .060, .553), (.90, .44, .08), .033, .027, ("3a2a2a", "946d5c", "9c7562"), .007)

feet = Stance(c); LEGS = ("Fore.L", "Fore.R", "Hind.L", "Hind.R")
FLOOR = (.060, .056, .053, .050, .046)
def lay_tail(o, ways, k):
    """Lays the tail along the ground. ways: which way each part runs, 0 straight back, 90 to its left.
    k: how much of this, over whatever the tail was doing."""
    for i in range(5):
        n = f"Tail{i}"; head_, end, up = feet.at[n]; rest = end - head_; turned, place = feet.frame(o, up); own = o.get(n, {})
        at = place(head_); a_ = math.radians(ways[i] + own.get("y", 0) * k); drop = max(-.96, min(.96, (FLOOR[i] - at.z) / rest.length)); flat = math.sqrt(1 - drop * drop)
        want = Vector((math.sin(a_) * flat, math.cos(a_) * flat, drop)); was = (turned @ feet._local(own)[0] @ rest).normalized()
        now = was.lerp(want, k).normalized()
        if now.z < drop: side = Vector((now.x, now.y, 0)).normalized() * flat; now = Vector((side.x, side.y, drop))
        o[n] = {**own, **feet.asked(turned.inverted() @ rest.normalized().rotation_difference(now).to_matrix())}
def stood(o, moves=None, fold=None):
    """moves: leg -> (forward, left, up, pitch)."""
    laid = o.pop("_tail", None)
    if laid: lay_tail(o, *laid)
    for n in LEGS:
        x, y, z, p = (moves or {}).get(n, (0, 0, 0, 0)); part_, k = n.split("."); a_ = math.radians(abs(p))
        if not fold: z = max(z, .045 * math.cos(a_) + (.085 if p < 0 else .04) * math.sin(a_) - .045)
        feet.jointed(o, n, f"{part_}Low.{k}", f"{part_}Paw.{k}", (x, y, z), p, 0., 1 if part_ == "Fore" else -1, soft=.24)
    return o
def lids(k): return {"Lid." + q: {"z": (1, max(.02, k), 1) if k > .03 else .01} for q in "LR"}
def blink(t, *when): return lids(max(bump(t, v, v + .035) for v in when))
def ears(back=0., drop=0., l=0., r=0.): return {"Ear.L": {"y": back + l, "r": -drop - .4 * l}, "Ear.R": {"y": -back - r, "r": drop + .4 * r}}
def nose(pitch=0., yaw=0., roll=0., share=.45): return {"Neck": {"p": pitch * share, "y": yaw * share}, "Head": {"p": pitch * (1 - share), "y": yaw * (1 - share), "r": roll}}
def breath(t, n, k=1.): return (1, 1 + .016 * k * wave(t, n), 1 + .010 * k * wave(t, n))
def tail(lift=(0, 0, 0, 0, 0), swing=0., t=0., n=1, lag=.13, curl=(0, 0, 0, 0, 0)):
    """lift: how far each part of it turns up; swing: side to side, the tip last and furthest."""
    return {f"Tail{i}": {"p": -lift[i], "y": curl[i] + swing * (.35 + .28 * i) * wave(t, n, -lag * i)} for i in range(5)}

def stand(t):
    look = hold(t, .22, .28, .55, .64)
    return stood({"Body": {"m": (0, .004 * wave(t, 1), -.003), "z": breath(t, 3)}, **nose(2 * look, 26 * look - 12 * hold(t, .72, .78, .9, .98)), **ears(0, 0, 0, 22 * bump(t, .16, .20)), **tail((0, 0, 0, 6, 10), 9, t, 1), **blink(t, .12, .66)})
def gait(t, when, duty, reach, lift):
    """Its paws come up softly and go down softly, or a leg that was nearly straight would snap."""
    out = {}
    for n, at in zip(LEGS, when):
        k = (t - at) % 1
        if k < duty: q = k / duty; out[n] = (reach * (1 - 2 * q), -.016 if n[-1] == "L" else .016, 0, -30 * ease(q, .60, 1)); continue
        q = (k - duty) / (1 - duty); e = q * q * (3 - 2 * q)
        out[n] = (reach * (2 * e - 1), -.016 if n[-1] == "L" else .016, lift * math.sin(math.pi * q) ** 1.6, -30 * (1 - ease(q, 0, .75)) - 12 * bump(q, .05, .8) + 10 * bump(q, .6, 1))
    return out
def proudly(move):
    """The same, with its tail straight up and a hook in the end: this way."""
    def moved(t): return move(t, {**tail((76, 12, 4, 0, -30), 7, t, 1)})
    return moved
def walk(t, flag=None):
    # One foot before the other, shoulders rolling, the head kept perfectly level.
    m = gait(t, (.25, .75, 0, .5), .62, .088, .040); dip = .006 * wave(t, 2, .05)
    o = {"Body": {"m": (0, -.006 * wave(t, 1, .02), -.006 - dip)}, "Hips": {"y": 5 * wave(t, 1, .1), "r": 3.5 * wave(t, 1, -.05)}, "Chest": {"y": -4 * wave(t, 1, .12), "r": -3 * wave(t, 1, .2)},
         "Neck": {"p": -9, "y": 2 * wave(t, 1, .12)}, "Head": {"p": 7, "y": 2 * wave(t, 1, .12), "m": (0, 0, dip)}, **ears(), **(flag or tail((14, 16, 14, 16, 18), 7, t, 1)), **lids(0)}
    return stood(o, m)
def sat(k=1.):
    """Haunches down, front straight, tail round its feet."""
    o = {"Body": {"p": 33 * k, "m": (-.040 * k, 0, -.070 * k)}, "Hips": {"p": 10 * k}, "Chest": {"p": 9 * k}, "Neck": {"p": -14 * k}, "Head": {"p": -38 * k}}
    o.update(tail()); o["_tail"] = ((25, 62, 108, 150, 185), k)
    return o, {"Fore.L": (-.100 * k, -.014 * k, 0, 0), "Fore.R": (-.100 * k, .014 * k, 0, 0), "Hind.L": (.150 * k, .030 * k, 0, 0), "Hind.R": (.150 * k, -.030 * k, 0, 0)}
def sit(t):
    o, m = sat(); look = hold(t, .30, .36, .60, .68); o["Body"]["z"] = breath(t, 3); o["Head"].update({"y": 30 * look}); o["Neck"]["y"] = 10 * look
    o["Tail4"]["y"] += 16 * bump(t, .50, .58) + 12 * bump(t, .62, .70)
    return stood({**o, **ears(0, 0, 20 * bump(t, .26, .30)), **blink(t, .14, .64, .86)}, m)
def trot(t, flag=None):
    m = gait(t, (0, .5, .5, 0), .44, .139, .046)
    o = {"Body": {"m": (0, 0, -.030 - .010 * math.cos(TAU * 2 * (t - .2)))}, "Hips": {"y": 3 * wave(t, 1), "p": 2 * wave(t, 2)}, "Chest": {"y": -3 * wave(t, 1)}, **nose(2 * wave(t, 2, .3)), **ears(4), **(flag or tail((40, 14, 8, 2, -14), 6, t, 1)), **lids(0)}
    return stood(o, m)
def run(t, flag=None):
    # Gathered, then long, the back doing half the work.
    m = gait(t, (.52, .62, 0, .08), .27, .165, .046); flex = wave(t, 1, .10)
    o = {"Body": {"m": (0, 0, -.030 + .018 * wave(t, 1, -.2)), "p": 7 * wave(t, 1, -.02)}, "Hips": {"p": -14 * flex}, "Chest": {"p": 10 * flex}, **nose(-6 * wave(t, 1, -.02)), **ears(34, 8), **(flag or tail((26, 4, 4, 6, 8), 5, t, 1)), **lids(0)}
    return stood(o, m)
def blend(a_, b_, k):
    """Between two (pose, feet), the paws lifting as they go."""
    a_, b_ = ({q: dict(v) if isinstance(v, dict) else v for q, v in o_[0].items()} for o_ in (a_, b_)), (b_[1], a_[1]); (a_, b_), (mb, ma) = tuple(a_), b_
    laid = b_.pop("_tail", None); a_.pop("_tail", None); o = mix(a_, b_, k); m = {}; a_, b_ = (a_, ma), (b_, mb)
    if laid: o["_tail"] = (laid[0], laid[1] * ease(k, .1, .9))
    for n in LEGS:
        p_, q_ = a_[1].get(n, (0, 0, 0, 0)), b_[1].get(n, (0, 0, 0, 0)); m[n] = tuple(x + (y - x) * k for x, y in zip(p_, q_))
    return o, m
def up_(): return {**nose(), **tail((0, 0, 0, 6, 10))}, {}
def step_to(t, start, goal, at=(.30, .42, .12, .24)):
    """Each paw goes in its own time, so that no two slide."""
    k = ease(t, .05, .85); o, m = blend(start, goal, k); order = dict(zip(("Fore.L", "Fore.R", "Hind.L", "Hind.R"), at))
    for n in LEGS:
        p_, q_ = start[1].get(n, (0, 0, 0, 0)), goal[1].get(n, (0, 0, 0, 0)); e = ease(t, order[n], order[n] + .26); far_ = abs(q_[0] - p_[0]) > .01
        m[n] = tuple(x + (y - x) * e for x, y in zip(p_, q_)); m[n] = (m[n][0], m[n][1], m[n][2] + .022 * math.sin(math.pi * e) * far_, m[n][3])
    return o, m
def sit_down(t):
    o, m = step_to(t, up_(), sat()); return stood({**o, **ears(), **blink(t, .55)}, m)
def get_up(t):
    o, m = step_to(1 - t, up_(), sat()); return stood({**o, **ears(), **blink(t, .2)}, m)
def groom(t):
    # One paw up, licked, over the ear, licked again. It is the most important thing happening anywhere.
    o, m = sat(); k = hold(t, .0, .10, .88, 1); rub_ = sum(hold(t, v, v + .05, v + .10, v + .16) for v in (.34, .70)); lick = k * (1 - rub_); q = wave(t, 16)
    o["Head"]["p"] += -26 * lick + 5 * q * lick - 34 * rub_; o["Head"]["r"] = 16 * rub_; o["Neck"].update({"p": -14 - 14 * k, "y": 8 * k}); o["Body"]["r"] = -3 * k
    m["Fore.L"] = (.052 * k - .10 * (1 - k) - .012 * rub_, -.014 - .036 * k + .030 * rub_, (.275 + .016 * q * lick + .085 * rub_) * k, 34 * k + 30 * rub_)
    return stood({**o, **ears(0, 0, 30 * rub_), **lids(.75 * k)}, m)
def beg(t):
    # Sitting bolt upright, looking at the hands and not at the face; one paw lifted, in case that helps.
    o, m = sat(); k = hold(t, .0, .10, .9, 1); paw_ = hold(t, .38, .46, .66, .76); pat = bump(t, .48, .56) + bump(t, .57, .65)
    o["Body"]["p"] += 5 * k; o["Head"]["p"] += 20 * k; o["Head"]["r"] = 10 * hold(t, .16, .22, .36, .42); m["Fore.R"] = (-.100 + .055 * paw_, .014, .095 * paw_ + .025 * pat, -30 * paw_)
    o["Tail4"]["y"] += 18 * wave(t, 4) * k
    return stood({**o, **ears(-6 * k), **blink(t, .30, .82)}, m)
def sniff(t):
    o, m = up_(); k = hold(t, .0, .16, .84, 1); q = wave(t, 9) * k
    o.update({"Body": {"p": -4 * k, "m": (.012 * k, 0, -.012 * k)}, "Chest": {"p": -8 * k, "m": (0, 0, -.016 * k)}, "Neck": {"p": -44 * k, "z": (1, 1 + .22 * k, 1)}, "Head": {"p": 4 * k + 2 * q, "y": 9 * wave(t, 1) * k}})
    return stood({**o, **ears(-8 * k), **tail((10, 4, 0, 6, 10), 6, t, 1), **blink(t, .5)}, m)
def reach(k):
    """Sitting, neck out to something held in front of it, no nearer than it has to be."""
    o, m = sat(); o["Body"]["p"] -= 7 * k; o["Body"]["m"] = (-.040 + .020 * k, 0, -.070); o["Neck"].update({"p": -14 - 20 * k, "z": (1, 1 + .30 * k, 1)}); o["Head"]["p"] += 20 * k
    return o, m
def take(t):
    # Out comes the neck. Sniff, sniff. A look at you. Then it is gone.
    k = hold(t, .04, .30, .74, .86); snap = bump(t, .64, .76); o, m = reach(k + .25 * snap); look = hold(t, .46, .50, .58, .62)
    b_ = o["Body"]; b_["m"] = (b_["m"][0] + .062 * snap, 0, b_["m"][2] + .012 * snap); b_["p"] -= 7 * snap
    o["Head"]["p"] += 2.5 * wave(t, 12) * hold(t, .28, .32, .42, .46) + 16 * look - 8 * snap; o["Head"]["r"] = 9 * snap
    return stood({**o, **ears(-8 * k + 22 * snap, 4 * snap), **lids(max(.25 * look, bump(t, .66, .74)))}, m)
def eat(t):
    # Down to it, a tug to one side, and up a little to chew. Three mouthfuls, and the last is the biggest.
    # It starts with its head up and the food still in its mouth, which cat.gd lays down at LAYS_IT.
    d = ease(t, 0, .15); t = max(0., (t - .15) / .85)
    o, m = sat(.45); tug = bump(t, .06, .26) + bump(t, .38, .58) * -1 + 1.3 * bump(t, .68, .90); up = bump(t, .18, .40) + bump(t, .50, .70) + bump(t, .84, 1); chew = wave(t, 14) * up
    o["Body"].update({"p": 8 - 12 * d, "m": (.010 * d, 0, -.034 - .034 * d)}); o["Chest"]["p"] = 4 - 22 * d; o["Neck"].update({"p": -8 - 53 * d + 13 * up, "z": (1, 1 + .18 * d, 1), "y": 6 * tug}); o["Head"].update({"p": -12 + 6 * d + 9 * up + 3.5 * chew, "r": 15 * tug, "y": 9 * tug})
    o["Tail4"]["y"] += 20 * bump(t, .30, .44)
    return stood({**o, **ears(8 + 4 * chew, 4, 24 * bump(t, .44, .50)), **lids(.35 + .3 * up)}, m)
def slow_blink(t):
    o, m = sat(); k = hold(t, .14, .36, .50, .76); o["Head"]["p"] += -4 * k; o["Head"]["r"] = 4 * k
    return stood({**o, **ears(6 * k, 4 * k), **lids(k)}, m)
def turn_away(t):
    # No, thank you. One has eaten.
    o, m = reach(.55 * hold(t, .0, .14, .30, .42)); k = hold(t, .30, .44, .86, 1); o["Head"]["y"] = 46 * k; o["Neck"]["y"] = 22 * k; o["Head"]["p"] += 9 * k; o["Tail4"]["y"] += 26 * bump(t, .5, .66)
    return stood({**o, **ears(10 * k), **lids(.7 * k)}, m)
def rub(t):
    # Along something: cheek, shoulder, side, and the tail last of all.
    a_, b_ = bump(t, .0, .6), bump(t, .3, 1)
    o = {"Body": {"m": (0, .012 + .028 * (a_ + b_), -.006), "r": 4 + 7 * (a_ + b_)}, "Chest": {"y": 9 * a_ - 5 * b_}, "Hips": {"y": -8 * b_ + 4 * a_}, **nose(6 * a_, 24 * a_ - 10 * b_, -24 * a_), **ears(0, 14 * a_, 22 * a_), **lids(.85 * a_ + .5 * b_), **tail((66, 14, 6, 4, -26), 9, t, 1)}
    return stood(o, gait(2 * t, (.25, .75, 0, .5), .62, .088, .034))
def greet(t):
    # There you are. On its feet, tail straight up with a hook in the end, treading the ground.
    k = 1; q = wave(t, 3)
    o = {"Body": {"m": (.004 * q, .006 * q, .004 * k), "p": 2 * k}, **nose(14 * k, 7 * q, 9 * q), **ears(-8 * k), **tail((72 * k, 14 * k, 5 * k, 0, -34 * k), 9, t, 3), **lids(.30 * bump(t, .3, .6))}
    return stood(o, {"Fore.L": (0, 0, .024 * max(0, q) * k, -14 * max(0, q)), "Fore.R": (0, 0, .024 * max(0, -q) * k, -14 * max(0, -q))})
def stroked(t):
    # Up into the hand, round it, and back to the start for another.
    o, m = sat(); a_, b_ = bump(t, .0, .55), bump(t, .45, 1); o["Body"]["p"] += 4 * (a_ + b_); o["Neck"].update({"p": -14 + 8 * (a_ + b_), "z": (1, 1 + .16 * (a_ + b_), 1)}); o["Head"]["p"] += 14 * a_ + 9 * b_; o["Tail4"]["y"] += 9 * wave(t, 1); o["Head"].update({"r": 24 * a_ - 20 * b_, "y": 12 * a_ - 12 * b_}); o["Body"]["m"] = (-.040, .010 * a_ - .010 * b_, -.070)
    return stood({**o, **ears(14 * (a_ + b_), 10 * (a_ + b_)), **lids(.72 + .28 * max(a_, b_))}, m)
def curled():
    """A loaf going round into a ring, nose on its tail."""
    o = {"Body": {"m": (-.02, 0, -.203), "r": 12, "z": (1.06, 1.04, 1)}, "Chest": {"y": 30, "p": -4}, "Hips": {"y": -36}, "Neck": {"y": 36, "p": -30}, "Head": {"y": 26, "p": -2, "r": 8}}
    o.update(tail()); o["_tail"] = ((52, 88, 128, 168, 205), 1)
    return o, {"Fore.L": (.045, .010, 0, 0), "Fore.R": (.085, .050, 0, 0), "Hind.L": (.115, -.020, 0, 0), "Hind.R": (.105, .045, 0, 0)}
def curl_up(t):
    o, m = step_to(t, up_(), curled(), (.14, .40, .24, .46)); o["_tail"] = (o["_tail"][0], ease(t, 0, .30)); return stood({**o, **ears(4 * t), **lids(ease(t, .7, 1))}, m)
def sleep(t):
    # One ear goes on working.
    o, m = curled(); o["Body"]["z"] = breath(t, 2, 1.8); o["Tail4"]["y"] += 10 * bump(t, .62, .74)
    return stood({**o, **ears(4, 0, 26 * bump(t, .30, .36) + 20 * bump(t, .38, .43)), **lids(1)}, m)
def jump(t):
    d = hold(t, .0, .24, .30, .38); a_ = bump(t, .30, .86); land = bump(t, .78, 1)
    o = {"Body": {"p": 9 * d + 20 * bump(t, .28, .58) - 18 * bump(t, .56, .9), "m": (-.02 * d, 0, -.055 * d + .020 * a_ - .035 * land)}, **nose(10 * d - 8 * a_), **ears(10 * a_), **tail((-10 * d + 34 * a_, 6, 6, 4, 4)), **lids(0)}
    fo = (.09 * bump(t, .28, .82), 0, .085 * bump(t, .26, .76), -40 * bump(t, .26, .66)); hi = (-.10 * bump(t, .32, .66) + .06 * bump(t, .62, .94), 0, .070 * bump(t, .38, .9), -46 * bump(t, .32, .82))
    return stood(o, {"Fore.L": fo, "Fore.R": tuple(.88 * v for v in fo), "Hind.L": hi, "Hind.R": tuple(.92 * v for v in hi)})
def startle(t):
    # Every hair. Up on its toes, sideways, and twice the cat it was.
    k = hold(t, .0, .10, .62, .96); hop_ = bump(t, .0, .26)
    o = {"Body": {"m": (-.02 * k, 0, .078 * k + .05 * hop_), "z": (1, 1 + .09 * k, 1 + .07 * k)}, "Chest": {"p": -20 * k, "m": (-.012 * k, 0, -.052 * k)}, "Hips": {"p": 24 * k, "m": (.016 * k, 0, -.058 * k)}, **nose(-4 * k), **ears(46 * k, 20 * k), **lids(0), **tail((128 * k, 10 * k, 0, 0, -12 * k), 3, t, 5)}
    for i in range(5): o[f"Tail{i}"]["z"] = (1 + (.5 if i == 0 else .06) * k, 1, 1 + (.5 if i == 0 else .06) * k)
    z = .05 * hop_; return stood(o, {"Fore.L": (-.055 * k, 0, z, 0), "Fore.R": (-.055 * k, 0, z, 0), "Hind.L": (.065 * k, 0, z, 0), "Hind.R": (.065 * k, 0, z, 0)})
MOVES = (("stand", 6, stand), ("walk", .8, walk), ("trot", .4, trot), ("run", .3667, run), ("walk_proud", .8, proudly(walk)), ("trot_proud", .4, proudly(trot)), ("run_proud", .3667, proudly(run)), ("sit_down", 1.1, sit_down), ("sit", 7, sit), ("get_up", .9, get_up), ("groom", 6, groom), ("beg", 4, beg), ("sniff", 2.4, sniff), ("take", 2.8, take), ("eat", 2.8, eat), ("slow_blink", 3, slow_blink), ("turn_away", 2.4, turn_away), ("rub", 1.6, rub), ("greet", 2.4, greet), ("stroked", 3.2, stroked), ("curl_up", 2.2, curl_up), ("sleep", 7, sleep), ("jump", .8, jump), ("startle", 1.1, startle))
only = os.environ.get("ONLY")
for n, sec, fn in MOVES:
    if not only or n in only.split(","): c.clip(n, sec, fn)
c.gather(); c.finish(); c.save(BLEND, GLB); print("CAT made")
