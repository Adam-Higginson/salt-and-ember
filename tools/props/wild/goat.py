"""A cliff goat, or with "kid" on the end, her kid, who is made from her. A goat is never in a hurry
to agree with anyone. She chews all day, and everything she thinks is in her ears.

blender -b --factory-startup --python goat.py -- <unpacked.glb> <out.glb> <out.blend> [kid]"""
import math, sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from wild import *
ARGS = sys.argv[sys.argv.index("--") + 1:]; SRC, GLB, BLEND = ARGS[:3]; KID = "kid" in ARGS

c = Painted("GoatKid" if KID else "CliffGoat", .60 if KID else 1.25)
c.bone("Root", (0, 0, 0), (0, 0, .1))
c.bone("Body", (-.08, 0, .40), (-.08, 0, .60), "Root")
c.bone("Chest", (.06, 0, .42), (.06, 0, .60), "Body")
c.bone("Hips", (-.24, 0, .42), (-.24, 0, .60), "Body")
c.bone("Neck", (.17, 0, .50), (.28, 0, .67), "Chest")
c.bone("Head", (.28, 0, .67), (.40, 0, .67), "Neck")
c.bone("Jaw", (.345, 0, .635), (.48, 0, .595), "Head")
c.bone("Beard", (.415, 0, .575), (.425, 0, .46), "Jaw")
c.bone("Ear.L", (.298, .092, .722), (.195, .20, .745), "Head")
c.bone("Lid.L", (.366, .062, .736), (.366, .062, .78), "Head")
c.bone("Tail", (-.38, 0, .55), (-.47, 0, .44), "Hips")
c.bone("Fore.L", (.150, .118, .40), (.158, .116, .142), "Chest")
c.bone("ForeLow.L", (.158, .116, .142), (.150, .119, .048), "Fore.L")
c.bone("ForeHoof.L", (.150, .119, .048), (.235, .122, .010), "Root")
c.bone("Hind.L", (-.300, .130, .40), (-.385, .134, .142), "Hips")
c.bone("HindLow.L", (-.385, .134, .142), (-.372, .140, .048), "Hind.L")
c.bone("HindHoof.L", (-.372, .140, .048), (-.295, .145, .010), "Root")

EAR, TIP = np.array([.298, .092, .722]), np.array([.195, .20, .745])
def ear_of(p):
    f, s, u = p.T; side = np.abs(s); ax = (TIP - EAR) / np.linalg.norm(TIP - EAR); d = np.stack([f, side, u], 1) - EAR; along = d @ ax
    return (1 - soft(np.linalg.norm(d - along[:, None] * ax, axis=1), .042, .055)) * soft(along, -.012, .022) * soft(side, .088, .104)
def head_of(p):
    f, s, u = p.T; side = np.abs(s)
    return np.maximum.reduce([ear_of(p), soft(u, .745, .775), soft(f + .35 * (u - .7), .235, .315) * soft(u, .545, .60)])
def horn_of(p):
    f, s, u = p.T; return np.maximum(soft(u, .785, .815) * soft(np.abs(s), .030, .055), soft(u, .745, .775) * (1 - soft(f, .17, .23)))
def beard_of(p):
    f, s, u = p.T; return soft(f, .362, .385) * (1 - soft(u, .565, .605)) * (1 - soft(np.abs(s), .062, .075)) * soft(u, .42, .44)
def young(p):
    """Long in the leg, short in the back, mostly head; buds for horns and not much of a beard."""
    f, s, u = (p[:, i].copy() for i in range(3)); hd, bd = head_of(p), beard_of(p); q = p.copy()
    er = ear_of(p); q = q + (q - EAR * np.stack([0 * s + 1, np.sign(s), 0 * s + 1], 1)) * (er * .30)[:, None]
    q = q + (np.array([[.415, 0, .59]]) - q) * (bd * .58)[:, None]
    for k in (1, -1):      # eyes too big for its face
        eye = np.array([.378, .066 * k, .717]); near = 1 - soft(np.linalg.norm(q - eye, axis=1), .030, .078); q = q + (q - eye) * (near * .30)[:, None]
    q[:, 0] -= soft(q[:, 0], .40, .50) * hd * .072                      # a short nose, close under its eyes
    q[:, 2] = np.where(q[:, 2] < .70, q[:, 2] + (.70 - q[:, 2]) * .34 * hd, q[:, 2]); q[:, 1] *= 1 + .10 * hd
    at = np.array([.255, 0, .655]); q = np.where(hd[:, None] > 0, q + (q - at) * (hd * .52)[:, None], q)
    body = 1 - hd; q[:, 0] = np.where(hd > .99, q[:, 0] - .035, q[:, 0] * (1 - .20 * body) - .035 * hd); wool = soft(u, .17, .24) * body
    q[:, 1] *= 1 - .22 * wool; q[:, 2] = np.where(u < .20, q[:, 2] * 1.36, q[:, 2] + .072) - .05 * soft(u, .24, .50) * body - .02 * hd
    return q
def bare(p, part):
    """Without her horns or anything that grows on them."""
    f, s, u = p.T; return (part > 0) | (horn_of(p) > .25) | ((u > .768) & (f > .265) & (np.abs(s) > .042)) | (u > .80)
c.start(SRC, gape=((.434, .617), (.494, .598), .062, .42), drop=bare if KID else None, warp=young if KID else None)
f, s, u = c.was.T; L, R = s > 0, s < 0; side = np.abs(s)
head = head_of(c.was); neck = soft(.8 * u + .6 * f, .55, .68) * soft(f, -.02, .10)
ear = ear_of(c.was)
beard = beard_of(c.was); jaw = np.where(f > .434, c.jaw * 1., 0) + np.where(f <= .434, soft(f, .355, .434) * (1 - soft(u, .565, .615)) * soft(u, .42, .44), 0); jaw = np.maximum(jaw, beard * (u < .59))
tail = soft(-f, .395, .43) * soft(u, .36, .44)
front = f > -.08; x0 = np.where(front, .155, -.365); way = np.hypot((f - x0) * .9, side - np.where(front, .116, .137))
leg = (1 - soft(u, .20, .29)) * (1 - soft(way, .070, .115) * soft(u, .13, .18)); low = 1 - soft(u, .115, .170); hoof = 1 - soft(u, .040, .066)
chest = soft(f, -.14, .10); hips = 1 - soft(f, -.32, -.08)
w = {"Body": f * 0, "Beard": beard * (1 - soft(u, .47, .575)) * .9, "Ear.L": ear * L, "Ear.R": ear * R, "Jaw": jaw, "Head": head, "Neck": neck}
for n, m in (("Fore", front), ("Hind", ~front)):
    for k, q in (("L", L), ("R", R)): w[f"{n}Hoof.{k}"] = hoof * m * q; w[f"{n}Low.{k}"] = low * leg * m * q; w[f"{n}.{k}"] = leg * m * q
c.weigh({**w, "Tail": tail, "Chest": chest, "Hips": hips})
eye = young(np.array([[.378, .066, .717]]))[0] if KID else (.378, .066, .717)
c.lids(eye, (.50, .86, .06), .058 if KID else .030, .050 if KID else .025, ("2a1712", "6e4b3a", "7d5846"), .0075)
def mouth():
    """Lined all round, so that from the side an open mouth is dark and not a hole."""
    edge = [(.430, .054), (.450, .0485), (.470, .038), (.485, .022), (.4895, 0), (.485, -.022), (.470, -.038), (.450, -.0485), (.430, -.054)]
    def row(lift, k): return [(.430 + (a - .430) * k, b * k, .6175 - .317 * (a - .430) * k + lift) for a, b in edge]
    roof, floor = row(.0010, .93), row(-.0010, .93); pts = np.array(roof + floor + [(.43, 0, .6185), (.43, 0, .6165)]); pts = young(pts) if KID else pts
    faces = [(i, i + 1, 18) for i in range(8)] + [(i + 10, i + 9, 19) for i in range(8)] + [(i, i + 9, i + 10, i + 1) for i in range(8)] + [(0, 18, 19, 9), (18, 8, 17, 19)]
    top = [1] * 9 + [0] * 9 + [1, 0]
    c.sheet("Mouth", {"Head": top, "Jaw": [1 - v for v in top]}, [tuple(q) for q in pts], faces, [hexed("6e3030")] * 9 + [hexed("a4504c")] * 9 + [hexed("551f22"), hexed("8a3f3e")])
mouth()
if KID:
    # A fringe that has never been combed, and two buds it is very proud of.
    def crown(p): at = np.array([.255, 0, .655]); return at + 1.52 * (np.array(p) - at) + (-.035, 0, .052)
    def lump(name, at, to, wide, colours, rings=7, round_=10):
        at, to = np.array(at, float), np.array(to, float); way = to - at; long = np.linalg.norm(way); way /= long; a_ = np.cross(way, (.3, .1, .9) if abs(way[2]) < .8 else (1, 0, 0)); a_ /= np.linalg.norm(a_); b_ = np.cross(way, a_)
        pts, col, faces = [], [], []
        for i in range(rings):
            k = i / (rings - 1); r = wide * (math.sin(math.pi * (.12 + .88 * k) ** .8) if name != "Bud" else (1 - k ** 1.7) * .96 + .04)
            for j in range(round_):
                an = TAU * j / round_; pts.append(tuple(at + way * long * k + (a_ * math.cos(an) + b_ * math.sin(an)) * max(r, .0006))); col.append(hexed(colours[0]) * (1 - k) + hexed(colours[1]) * k)
        for i in range(rings - 1):
            for j in range(round_): faces.append((i * round_ + j, i * round_ + (j + 1) % round_, (i + 1) * round_ + (j + 1) % round_, (i + 1) * round_ + j))
        c.sheet(name, {"Head": [1] * len(pts)}, pts, faces, col)
    WOOL = ("b98a55", "e2bb86")
    for at, to, wd in (((.262, 0, .80), (.392, .004, .762), .038), ((.262, .030, .80), (.384, .056, .752), .037), ((.262, -.030, .80), (.386, -.052, .750), .037), ((.235, .050, .792), (.340, .104, .758), .036), ((.235, -.050, .792), (.340, -.104, .758), .036),
                       ((.285, .012, .806), (.175, .022, .806), .036), ((.285, -.016, .806), (.172, -.026, .800), .036), ((.265, .050, .796), (.172, .078, .770), .034), ((.265, -.050, .796), (.172, -.078, .770), .034), ((.25, 0, .79), (.318, -.010, .826), .030)):
        lump("Fringe", crown(at), crown(to), wd * 1.5, WOOL)
    for k in (1, -1): lump("Bud", crown((.268, .060 * k, .790)), crown((.236, .078 * k, .868)), .022, ("6b4128", "a8713f"))

feet = Stance(c); LEGS = ("Fore.L", "Fore.R", "Hind.L", "Hind.R")
def stood(o, moves=None, fold=None):
    """moves: leg -> (forward, left, up, pitch). A hoof that tips doesn't go through the floor."""
    for n in LEGS:
        x, y, z, p = (moves or {}).get(n, (0, 0, 0, 0)); part_, k = n.split("."); a_ = math.radians(abs(p))
        if not fold: z = max(z, .048 * math.cos(a_) + (.090 if p < 0 else .05) * math.sin(a_) - .048)
        feet.jointed(o, n, f"{part_}Low.{k}", f"{part_}Hoof.{k}", (x, y, z), p, 0., 1 if part_ == "Fore" else -1)
    return o
def lids(k): return {"Lid." + q: {"z": (1, max(.02, k), 1) if k > .03 else .01} for q in "LR"}
def blink(t, *when): return lids(max(bump(t, v, v + .035) for v in when))
def ears(back=0., drop=0., l=0., r=0.):
    """back: laid along her neck; l and r: a flick of one."""
    return {"Ear.L": {"y": back + l, "r": -drop - .5 * l}, "Ear.R": {"y": -back - r, "r": drop + .5 * r}}
def chew(t, n, k=1.):
    """Round and round, always the same way, and the beard a little after."""
    a_, b_ = wave(t, n), wave(t, n, .25); return {"Jaw": {"p": (-5.5 - 4.5 * b_) * k, "y": 5.5 * a_ * k, "r": -3 * a_ * k}, "Beard": {"r": 7 * wave(t, n, -.14) * k, "p": 4 * wave(t, n, .1) * k}}
def breath(t, n, k=1.): return (1, 1 + .014 * k * wave(t, n), 1 + .010 * k * wave(t, n))
def nose(pitch=0., yaw=0., roll=0., share=.5): return {"Neck": {"p": pitch * share, "y": yaw * share}, "Head": {"p": pitch * (1 - share), "y": yaw * (1 - share), "r": roll}}

def stand(t):
    # Chewing. Something over there; the ears have it first and the head a while later. It isn't worth stopping for.
    look = hold(t, .20, .27, .52, .60); away = hold(t, .70, .78, .92, .99); stop = 1 - .9 * hold(t, .22, .25, .38, .44)
    o = {"Body": {"m": (0, .010 * wave(t, 1), -.004), "r": -1.3 * wave(t, 1), "z": breath(t, 3)}, "Tail": {"y": 16 * wave(t, 12) * bump(t, .58, .72), "p": 10 * bump(t, .58, .72)},
         **nose(3 * look - 5 * away + 1.5 * wave(t, 3, .1), 30 * look - 20 * away, 9 * hold(t, .33, .37, .48, .54)),
         **ears(-16 * hold(t, .14, .17, .50, .58), 5, 26 * bump(t, .62, .655) + 20 * bump(t, .66, .69), 24 * bump(t, .84, .875)), **chew(t, 7, stop), **blink(t, .10, .29, .56, .74, .93)}
    return stood(o)

def gait(t, when, duty, reach, lift, fore=1.):
    """when: where in the stride each hoof goes down."""
    out = {}
    for n, at in zip(LEGS, when):
        k = (t - at) % 1; r = reach * (fore if n[0] == "F" else 1)
        if k < duty: q = k / duty; out[n] = (r * (1 - 2 * q), 0, 0, -26 * ease(q, .78, 1)); continue
        q = (k - duty) / (1 - duty); e = q * q * (3 - 2 * q)
        out[n] = (r * (2 * e - 1), 0, lift * math.sin(math.pi * q) ** 1.1 * (1.25 if n[0] == "F" else 1), -26 * (1 - ease(q, .0, .25)) - 30 * bump(q, .05, .7) + 14 * bump(q, .6, 1))
    return out
def walk(t):
    # Hind, then the fore on that side, then across: four separate footfalls.
    m = gait(t, (.25, .75, 0, .5), .64, .130, .060)
    o = {"Body": {"m": (0, -.012 * wave(t, 1, .02), -.010 - .007 * wave(t, 2, .05)), "r": 2.2 * wave(t, 1, .02)}, "Hips": {"y": 4 * wave(t, 1, .1), "r": 2.5 * wave(t, 1, -.05)}, "Chest": {"y": -3.5 * wave(t, 1, .12), "r": -2 * wave(t, 1, .2)},
         "Tail": {"y": 9 * wave(t, 1, -.1)}, **nose(-7 + 5 * wave(t, 2, .30), 2.5 * wave(t, 1, .1)), **ears(6, 6 + 5 * wave(t, 2, .2)), "Jaw": {"p": 0}, "Beard": {"p": 9 * wave(t, 2, .1)}, **lids(0)}
    return stood(o, m)
def hurry(t):
    m = gait(t, (0, .5, .5, 0), .46, .165, .085)
    o = {"Body": {"m": (0, 0, -.008 - .024 * math.cos(TAU * 2 * (t - .20)))}, "Hips": {"y": 3 * wave(t, 1), "p": 2 * wave(t, 2)}, "Chest": {"y": -3 * wave(t, 1)},
         "Tail": {"p": 24 + 6 * wave(t, 2, .2), "y": 8 * wave(t, 1)}, **nose(3 + 3 * wave(t, 2, .3)), **ears(12, 9 * wave(t, 2, .1)), "Beard": {"p": -12 + 12 * wave(t, 2, .05)}, **lids(0)}
    return stood(o, m)
def scatter(t):
    # A bound: both hinds together, over, and the fores to meet it, back bending in the middle.
    m = gait(t, (.52, .62, 0, .08), .30, .235, .11); flex = wave(t, 1, .10)
    o = {"Body": {"m": (0, 0, .020 + .038 * wave(t, 1, -.20)), "p": 8 * wave(t, 1, -.02)}, "Hips": {"p": -11 * flex}, "Chest": {"p": 8 * flex},
         "Tail": {"p": 46 + 10 * wave(t, 1)}, **nose(-10 - 10 * wave(t, 1, -.02)), **ears(34, 8 * wave(t, 1, .2)), "Jaw": {"p": -7}, "Beard": {"p": -28 + 14 * wave(t, 1, .1)}, **lids(0)}
    return stood(o, m)

def reach_down(k):
    """Her mouth to the grass: shoulders down, knees giving, neck out."""
    return {"Body": {"p": -7 * k, "m": (-.01 * k, 0, -.030 * k)}, "Chest": {"p": -13 * k, "m": (.01 * k, 0, -.045 * k)}, "Neck": {"p": -46 * k, "m": (.030 * k, 0, -.035 * k), "z": (1, 1 + .20 * k, 1)}, "Head": {"p": 16 * k}}
SPREAD = {"Fore.L": (.05, .022, 0, 0), "Fore.R": (-.035, -.022, 0, 0)}
def apart(k): return {n: tuple(v * k for v in m) for n, m in SPREAD.items()}
def graze(t):
    # Crop, crop, crop with a pull of the head each time; a step along with it; up once to chew and see.
    k = 1 - .80 * hold(t, .60, .70, .88, .98); o = reach_down(k); pull = sum(bump(t, v, v + .045) for v in (.04, .11, .18, .30, .37, .44, .51))
    o["Head"].update({"y": 7 * pull * k, "p": 16 * k + 9 * pull * k}); o["Neck"]["y"] = 11 * (hold(t, .0, .08, .22, .28) - hold(t, .27, .33, .52, .60)); o["Body"]["z"] = breath(t, 3)
    o.update(ears(-6 * (1 - k), 8, 24 * bump(t, .24, .27), 22 * bump(t, .47, .50) + 22 * bump(t, .78, .81))); o.update(chew(t, 12, 1 - k)); o["Jaw"] = {**o["Jaw"], "p": o["Jaw"]["p"] - 10 * max(0, wave(t, 14)) * k * (t < .6)}
    o["Tail"] = {"y": 18 * wave(t, 14) * bump(t, .30, .44), "p": 8 * bump(t, .30, .44)}
    return stood({**o, **blink(t, .25, .66, .82)}, apart(k))
def munch(t):
    # This is different. This is kale.
    o = reach_down(.96); o["Neck"]["p"] += 7; o["Neck"]["m"] = (.085, 0, -.04); pull = max(0, wave(t, 4)) ** 2; o["Head"].update({"y": 10 * wave(t, 2) * pull, "p": 15 + 10 * pull, "r": 7 * wave(t, 2)}); o["Body"]["z"] = breath(t, 2)
    o.update(ears(-10, 4 + 10 * wave(t, 4))); o.update(chew(t, 8, 1.35)); o["Tail"] = {"y": 26 * wave(t, 8), "p": 26}
    return stood({**o, **lids(.55)}, apart(.96))

DOWN = -.215 if KID else -.155
def folded(a_, b_):
    """Fore hooves back beneath her with the knees on the ground, hinds forward along her sides."""
    return {"Fore.L": ((.085 if KID else .040) * a_, 0, -.006 * a_ + .050 * math.sin(math.pi * a_), -168 * a_), "Fore.R": ((.060 if KID else .025) * a_, 0, -.006 * a_ + .050 * math.sin(math.pi * a_), -168 * a_), "Hind.L": (.09 * b_, .035 * b_, -.012 * b_, 0), "Hind.R": (.06 * b_, -.02 * b_, -.012 * b_, 0)}
def lain(t=0., k=1., more=None):
    """Down on her folded legs, the wool spread out over them."""
    o = {"Body": {"m": (0, 0, DOWN * k), "z": (1 + .02 * k, 1 + .05 * k, 1)}, **lids(0)}
    o.update(more or {})
    return stood(o, folded(k, k), True)
def lie(t):
    # The path is hers. She has looked at you, and is now looking at something better.
    look = hold(t, .22, .30, .50, .58); away = hold(t, .60, .68, .92, .99)
    o = {**nose(2 * wave(t, 2) + 6 * away, 24 * look - 30 * away, 6 * look), **ears(-8 * look, 6, 26 * bump(t, .12, .15), 22 * bump(t, .74, .77)), **chew(t, 7, 1 - .85 * hold(t, .24, .28, .44, .50)), **blink(t, .18, .55), "Tail": {"y": 8 * wave(t, 2)}}
    o.update(lids(max(.42 * hold(t, .32, .36, .9, .98), max(bump(t, v, v + .035) for v in (.18, .56)))))
    o["Body"] = {"m": (0, 0, DOWN), "z": tuple(a_ * b_ for a_, b_ in zip((1.02, 1.05, 1), breath(t, 3, 1.4)))}
    return lain(t, 1, o)
def kneel(t, k_front, k_back):
    """Fore end and hind end go at their own times, as a goat's do."""
    f_, b_ = DOWN * k_front, DOWN * k_back; k = (k_front + k_back) / 2; tip = math.degrees(math.atan2(f_ - b_, .45))
    o = {"Body": {"m": (0, 0, f_ * .49 + b_ * .51), "p": tip, "z": (1 + .02 * k, 1 + .05 * k, 1)}, "Neck": {"p": -.5 * tip}, "Head": {"p": -.3 * tip}}
    return o, folded(k_front, k_back)
def settle(t):
    # Knees first, a pause on them to be sure of the spot, then the rest of her all at once, and a sigh.
    o, m = kneel(t, .85 * ease(t, .08, .34) + .15 * ease(t, .60, .74), ease(t, .48, .74)); sigh = bump(t, .78, .97)
    o["Neck"]["p"] += -20 * bump(t, .0, .36); o["Body"]["r"] = 4 * bump(t, .5, .8); o["Body"]["z"] = (1 + .02 * ease(t, .5, .7), 1 + .05 * ease(t, .5, .74) + .05 * sigh, 1 + .03 * sigh); o["Head"]["p"] += 7 * sigh
    return stood({**o, **ears(10 * bump(t, .05, .5), 6 + 12 * sigh), **blink(t, .40, .80), "Tail": {"y": 14 * wave(t, 6) * bump(t, .6, .9)}, "Jaw": {"p": -6 * sigh}}, m, True)
def rise(t):
    # Hind end first, kneeling a moment with her tail in the air, then up, and a shake from the horns back.
    o, m = kneel(t, 1 - ease(t, .36, .58), 1 - ease(t, .08, .32)); a_, b_, d_ = (math.sin(TAU * 8 * t - v) * bump(t, .62 + .02 * v, .90 + .03 * v) for v in (0, 1.1, 2.2))
    o["Neck"]["p"] += -16 * bump(t, .05, .5); o["Head"]["r"] = 17 * a_; o["Neck"]["r"] = 7 * a_; o["Chest"] = {"r": 6 * b_}; o["Hips"] = {"r": 7 * d_}
    return stood({**o, **ears(10 * bump(t, .1, .5), 6 + 34 * a_), **blink(t, .66, .74), "Tail": {"y": 26 * d_, "p": 18 * bump(t, .1, .5)}, "Beard": {"r": 26 * b_}}, m, True)
def bleat(t):
    # A whole opinion. Chin up, mouth wide, and the last of it shaken out.
    k = hold(t, .14, .26, .66, .80); shake = math.sin(TAU * 13 * t) * k
    o = {"Body": {"m": (-.008 * k, 0, 0), "z": (1, 1 - .03 * k + .03 * bump(t, .0, .22), 1)}, **nose(15 * k - 6 * bump(t, .0, .2), 0, 1.2 * shake), "Jaw": {"p": -25 * k - 3 * shake, "y": 1.5 * shake}, "Beard": {"p": 14 * k + 5 * shake},
         **ears(16 * k, 16 * k), "Tail": {"y": 20 * wave(t, 5) * k, "p": 14 * k}, **lids(.5 * k)}
    return stood(o)
def lean(t):
    # Pushed. She could move. She sits back into it instead, looks round, and says so.
    k = hold(t, .0, .14, .74, .94); say = hold(t, .34, .42, .60, .70); sh = math.sin(TAU * 16 * t) * say
    o = {"Body": {"m": (0, .045 * k, -.022 * k), "r": 8 * k}, "Hips": {"r": 2 * k}, **nose(7 * k + 7 * say, 42 * hold(t, .12, .26, .72, .90), 8 * k + sh), "Jaw": {"p": -23 * say - 2 * sh}, "Beard": {"p": 12 * say}, **ears(24 * k, 14 * k), **lids(.45 * k), "Tail": {"y": 14 * wave(t, 6) * k}}
    return stood(o, {"Fore.R": (0, -.03 * k, 0, 0), "Hind.R": (0, -.035 * k, 0, 0)})
def refuse(t):
    """Pushed lying down. She settles lower, gives whoever it is the whole of her face, and says so."""
    k = hold(t, .0, .14, .80, .98); say = hold(t, .30, .38, .58, .70); sh = math.sin(TAU * 16 * t) * say
    o = {"Body": {"m": (0, .020 * k, DOWN - .006 * k), "r": 5 * k, "z": (1.02, 1.05 + .03 * k, 1)}, **nose(6 * k + 7 * say, 56 * hold(t, .10, .24, .76, .94), 9 * k + sh), "Jaw": {"p": -23 * say - 2 * sh}, "Beard": {"p": 12 * say}, **ears(26 * k, 12 * k), **lids(.5 * k), "Tail": {"y": 16 * wave(t, 5) * k}}
    return lain(t, 1, o)
def rock(t):
    """Pushed again. She goes over a little, and comes back to where she was."""
    k = bump(t, .0, .9); late = bump(t, .12, 1)
    return lain(t, 1, {"Body": {"m": (0, -.055 * k, DOWN), "r": -9 * k, "z": (1.02, 1.05, 1)}, **nose(2 * late, 30 * late, 11 * late), **ears(20 * k, 6 + 10 * late), **lids(.5 * k), **chew(t, 1, .6), "Tail": {"y": 12 * wave(t, 2) * k}})
def other_way(fn):
    """The same thing, done to her right."""
    def turned(t):
        o = fn(t); flip = lambda n: n[:-1] + ("R" if n[-1] == "L" else "L") if n[-2:] in (".L", ".R") else n
        return {flip(n): {q: (v[0], -v[1], v[2]) if q == "m" else -v if q in "yr" else v for q, v in w_.items()} for n, w_ in o.items()}
    return turned
def milked(t):
    # Standing for it. Eyes half shut, chewing slowly, one ear kept on whoever it is.
    o = {"Body": {"m": (0, .006 * wave(t, 1), -.008), "r": -.8 * wave(t, 1), "z": breath(t, 2)}, **nose(-4 + 2 * wave(t, 1), 9 + 3 * wave(t, 1, .2), 3), **ears(0, 14, 14 * bump(t, .3, .4) + 26, 0), **chew(t, 4, .9), **lids(.55), "Tail": {"y": 7 * wave(t, 2)}}
    return stood(o, {"Hind.L": (-.03, .02, 0, 0), "Hind.R": (.015, -.02, 0, 0)})
def warn(t):
    # Too fast. Ears flat, tail going, head round, and one hind foot put down hard, twice.
    st = bump(t, .20, .34) + bump(t, .42, .56)
    o = {"Body": {"m": (0, .020, -.006), "r": 2.5}, **nose(5, 46 + 3 * wave(t, 1), 6), **ears(40, 12), **lids(.25), "Tail": {"y": 34 * wave(t, 5), "p": 22}, "Hips": {"r": 2 * st}}
    return stood(o, {"Hind.R": (.02 * st, -.02, .055 * st, -18 * st), "Hind.L": (-.03, .02, 0, 0)})
def hop(t):
    # Sit back on the hinds, and go; the fores reach for the rock before the rest of her has left.
    d = hold(t, .0, .20, .26, .36); a_ = bump(t, .28, .82); land = bump(t, .74, 1)
    o = {"Body": {"p": -5 * d + 17 * bump(t, .24, .52) - 14 * bump(t, .50, .86), "m": (-.03 * d, 0, -.055 * d + .03 * a_ - .045 * land)}, **nose(6 * d - 10 * bump(t, .25, .55) + 9 * bump(t, .55, .9)), **ears(22 * a_ - 8 * d, 10 * a_), "Tail": {"p": 32 * a_}, "Beard": {"p": -22 * a_ + 16 * land}, **lids(0)}
    fo = (.10 * bump(t, .26, .80), 0, .125 * bump(t, .24, .74), -42 * bump(t, .24, .62)); hi = (-.10 * bump(t, .30, .62) + .07 * bump(t, .60, .92), 0, .10 * bump(t, .36, .88), -46 * bump(t, .30, .80))
    return stood(o, {"Fore.L": fo, "Fore.R": tuple(.86 * v for v in fo), "Hind.L": hi, "Hind.R": tuple(.9 * v for v in hi)})
def skip(t):
    # Straight up off all four feet, a twist at the top, for no reason at all.
    d = hold(t, .0, .16, .20, .28); a_ = math.sin(math.pi * min(1, max(0, (t - .22) / .50))); a_ = max(0, a_); land = bump(t, .70, .94); twist = bump(t, .28, .68)
    o = {"Body": {"m": (0, 0, -.06 * d + .30 * a_ - .055 * land), "y": 15 * twist, "r": 7 * twist}, "Hips": {"p": -9 * twist, "y": 16 * twist}, "Chest": {"p": 4 * twist, "y": -8 * twist}, **nose(-10 * twist + 7 * d, -24 * twist, -14 * twist), **ears(-4, 10 * a_ - 12 * land), "Tail": {"p": 44 * a_, "y": 26 * wave(t, 6)}, **lids(0)}
    z = .30 * a_; kick = bump(t, .34, .66)
    return stood(o, {"Fore.L": (.05 * kick, .02 * kick, z + .05 * kick, -44 * a_), "Fore.R": (.02 * kick, -.02 * kick, z + .06 * kick, -52 * a_), "Hind.L": (-.16 * kick, .03 * kick, z + .06 * kick, -62 * a_), "Hind.R": (-.19 * kick, .02 * kick, z + .04 * kick, -54 * a_)})
def peek(t):
    # Right in, up to the ears. It rings. Up again with a dripping chin, to ask who did that.
    k = hold(t, .0, .20, .52, .66); knock = bump(t, .28, .42); up = hold(t, .64, .72, .92, 1)
    o = {"Body": {"m": (.03 * k + .03 * knock, 0, -.02 * k), "p": -6 * k}, "Chest": {"p": -10 * k}, "Neck": {"p": -30 * k - 8 * knock, "y": 12 * up}, "Head": {"p": -24 * k - 8 * knock + 8 * up, "r": 15 * up}, **ears(12 * knock - 8 * up, 8), "Tail": {"y": 30 * wave(t, 8), "p": 26}, **lids(.9 * bump(t, .28, .44))}
    o["Jaw"] = {"p": -7 * bump(t, .68, .76) - 7 * bump(t, .78, .86)}
    return stood(o, apart(.6 * k))
def butt(t):
    # Head down, three steps' worth of meaning it, and a look at what happened.
    back = hold(t, .0, .20, .36, .46); go = bump(t, .36, .58); look = hold(t, .66, .74, .90, 1)
    o = {"Body": {"m": (-.06 * back + .10 * go, 0, -.02 * back), "p": 3 * back - 5 * go}, "Neck": {"p": -34 * back - 42 * go + 4 * look, "y": 10 * look}, "Head": {"p": -30 * back - 28 * go, "r": 16 * look}, **ears(26 * go - 10 * look, 8), "Tail": {"y": 30 * wave(t, 7) * (1 - go), "p": 26}, **lids(.9 * bump(t, .42, .52))}
    return stood(o, {"Fore.L": (.05 * go, 0, .04 * bump(t, .36, .48), 0), "Fore.R": (.03 * go, 0, 0, 0)})
MOVES = (("stand", 6, stand), ("walk", .9333, walk), ("hurry", .5333, hurry), ("scatter", .4333, scatter), ("graze", 7, graze), ("munch", 2.4, munch), ("settle", 3, settle), ("lie", 7, lie), ("rise", 2.6, rise), ("bleat", 1.6, bleat), ("lean", 3, lean), ("lean_right", 3, other_way(lean)), ("refuse", 2.8, refuse), ("refuse_right", 2.8, other_way(refuse)), ("hop", .9, hop), ("rock", .8, rock), ("rock_right", .8, other_way(rock)))
MOVES += (("skip", .9, skip), ("butt", 1.5, butt), ("peek", 2.2, peek)) if KID else (("milked", 4, milked), ("warn", 1.4, warn))
only = os.environ.get("ONLY")
for n, sec, fn in MOVES:
    if not only or n in only.split(","): c.clip(n, sec, fn)
c.gather(); c.finish(); c.save(BLEND, GLB)
