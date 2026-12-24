"""Builds what Jo sells to play with (#908): a spool of longer chain, a clockwork crab, a
tin of strong bait (and a pinch of it), a kite with its bow, and the post it's tied to.
Run it again with:

    "C:/Program Files/Blender Foundation/Blender 4.4/blender.exe" -b \
        --python tools/props/shop_goods.py -- assets/placeholder/goods

Then let Godot import the .glb files it writes. Each stands on the ground and faces -Y
here, which is +Z in Godot. The clockwork crab keeps its key and two sets of legs apart,
for scripts/life/clockwork_crab.gd to turn.
"""
import math
import os
import sys

from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit

OUT = sys.argv[sys.argv.index("--") + 1]
H = kit.hexed
VERMILION, DEEP_RED, CREAM = H("e2452a"), H("a82a24"), H("f3e3bd")
BRASS, IRON, INK = H("e0a63c"), H("6d7078"), H("2c2433")
SAGE, SAGE_DARK = H("86a878"), H("587a5c")
CORAL, MUSTARD, TWINE = H("ee6a52"), H("e9ae35"), H("e2c58a")
WOOD, WOOD_DARK = H("b3793f"), H("7c4f2e")


def lit(p, n):
    return .82 + .3 * max(0, n.z)


def finish(name, reach=.05):
    kit.shade_corners(reach, .5)
    kit.save(f"{OUT}/{name}.glb")
    import bpy
    tris = sum(len(p.vertices) - 2 for o in bpy.data.objects if o.type == "MESH" for p in o.data.polygons)
    print("WROTE", name, tris)


def cloth(name, verts, faces, material, thick, smooth=True):
    """A sheet with two sides: a second skin [thick] behind the first, closed at the edge."""
    n, edges = len(verts), {}
    for f in faces:
        for a, b in zip(f, f[1:] + f[:1]):
            if (b, a) in edges:
                del edges[(b, a)]
            else:
                edges[(a, b)] = True
    verts = [Vector(v) for v in verts]
    whole = verts + [v + Vector((0, thick, 0)) for v in verts]
    return kit.thing(name, whole, faces + [tuple(n + q for q in f[::-1]) for f in faces]
            + [(b, a, n + a, n + b) for a, b in edges], material, smooth)


def link(at, turn, long, thick, brass, seed):
    """One oval link, lying in its own XY plane, long along X."""
    ring = []
    for k in range(9):
        a = math.tau * k / 8
        ring.append((math.cos(a) * long, math.sin(a) * long * .62, 0))
    ob = kit.sweep("Link", ring, thick, brass, 4, caps=False)
    kit.move(ob, at, turn)
    kit.paint(ob, .2, 30, lit, seed)
    return ob


def chain_spool():
    kit.clear()
    wood, dark = kit.coat("Wood", WOOD), kit.coat("WoodPale", WOOD_DARK)
    brass, iron = kit.coat("Brass", BRASS, .4, .6), kit.coat("Iron", IRON, .6, .4)
    bits = []
    # On its side, as a drum: the chain is wound round X.
    for s in (-1, 1):
        disc = kit.lathe("Disc", [(0, -.014), (.1, -.014), (.112, -.006), (.112, .006), (.1, .014), (0, .014)], wood, 18, .03, s)
        kit.move(disc, (s * .082, 0, .112), (0, math.pi / 2, 0))
        kit.paint(disc, .22, 14, lit, s + 3)
        bits.append(disc)
        hub = kit.lathe("Hub", [(0, .02), (.024, .018), (.03, .008), (.03, 0)], brass, 10)
        kit.move(hub, (s * .092, 0, .112), (0, s * math.pi / 2, 0))
        kit.paint(hub, .15, 20, lit)
        bits.append(hub)
    core = kit.lathe("Core", [(.05, -.08), (.05, .08)], dark, 12)
    kit.move(core, (0, 0, .112), (0, math.pi / 2, 0))
    kit.paint(core, .2)
    bits.append(core)
    n = 0
    for row in range(4):
        x = -.054 + row * .036
        for k in range(8):
            a = math.tau * (k + row * .5) / 8
            at = (x, math.cos(a) * .072, .112 + math.sin(a) * .072)
            # Links lie flat and on edge by turns, following the drum round.
            ob = link((0, 0, 0), (0, 0, math.pi / 2), .031, .0085, brass, n)
            if k % 2:
                kit.move(ob, turn=(0, math.pi / 2, 0))
            kit.move(ob, at, (a - math.pi / 2, 0, 0))
            bits.append(ob)
            n += 1
    # The loose end comes off the front and lies on the counter with its hook.
    for k, at in enumerate([(.01, -.105, .075), (.014, -.128, .034), (.018, -.158, .012), (.022, -.196, .012)]):
        ob = link((0, 0, 0), (0, 0, math.pi / 2), .027, .008, brass, 60 + k)
        kit.move(ob, at, ((1.35, 1.0, .25, .0)[k], (.0, 1.2, .0, 1.2)[k], 0))
        bits.append(ob)
    hook = kit.sweep("Hook", kit.curve([(.024, -.215, .014), (.026, -.25, .014), (.052, -.275, .014), (.076, -.252, .014), (.066, -.226, .02)], 3),
            [.011, .011, .011, .012, .012, .012, .012, .011, .011, .009, .007, .005, .003], iron, 6)
    kit.paint(hook, .2, 20, lit)
    bits.append(hook)
    kit.joined("Spool", bits)
    finish("chain_spool")


def clockwork_crab():
    kit.clear()
    red, dark = kit.coat("Glaze", VERMILION, .4), kit.coat("Glaze2", DEEP_RED, .5)
    cream, brass, ink = kit.coat("Cream", CREAM, .5), kit.coat("Brass", BRASS, .4, .6), kit.coat("Ink", INK, .3)
    bits = []
    wide = (1.28, .92, 1)
    shell = kit.lathe("Shell", [(0, .137), (.035, .134), (.07, .12), (.095, .096), (.108, .068), (.108, .058)], red, 22)
    kit.move(shell, size=wide)
    kit.paint(shell, .16, 12, lambda p, n: .74 + .42 * max(0, n.z))
    rim = kit.lathe("Rim", [(.108, .05), (.119, .053), (.119, .063), (.108, .067)], brass, 22)
    kit.move(rim, size=wide)
    kit.paint(rim, .15, 20, lit)
    belly = kit.lathe("Belly", [(.108, .056), (.09, .034), (.05, .026), (0, .026)], cream, 18)
    kit.move(belly, size=wide)
    kit.paint(belly, .12)
    bits += [shell, rim, belly]
    # Cream spots, pressed into the tin.
    for k, (x, y, r) in enumerate([(-.078, -.03, .017), (.078, -.03, .017), (-.052, .044, .013), (.052, .044, .013), (0, -.062, .014)]):
        u = math.hypot(x / 1.28, y / .92)
        z = .137 - 4.6 * u * u
        spot = kit.lathe("Spot", [(0, .004), (r * .7, .003), (r, -.004)], cream, 8)
        out = Vector((x * .8, y * 1.1, .055)).normalized()
        spot.data.transform(Matrix.Translation((x, y, z)) @ out.to_track_quat("Z", "Y").to_matrix().to_4x4())
        kit.paint(spot, .1)
        bits.append(spot)
    for s in (-1, 1):
        stalk = kit.sweep("Stalk", [(s * .032, -.082, .09), (s * .036, -.1, .125), (s * .038, -.104, .148)], [.0085, .007, .007], brass, 6)
        kit.paint(stalk, .1, shade=lit)
        eye = kit.lathe("Eye", [(0, -.02), (.014, -.014), (.02, 0), (.014, .014), (0, .02)], cream, 10)
        kit.move(eye, (s * .038, -.106, .163))
        kit.paint(eye, .05)
        dot = kit.lathe("Dot", [(0, .006), (.009, .004), (.011, 0)], ink, 8)
        kit.move(dot, (s * .035, -.1235, .165), (math.pi / 2, 0, 0))
        kit.paint(dot, .05)
        bits += [stalk, eye, dot]
        # The arm, and a fat pincer held up in front.
        arm = kit.sweep("Arm", kit.curve([(s * .112, -.05, .062), (s * .162, -.085, .072), (s * .152, -.128, .082)], 3), [.012, .012, .011, .011, .012, .013, .013], dark, 7)
        kit.paint(arm, .15, shade=lit)
        palm = kit.lathe("Palm", [(0, -.034), (.022, -.026), (.034, -.004), (.03, .022), (0, .034)], red, 12)
        kit.move(palm, (s * .148, -.15, .094), (.9, 0, s * .25), (1, .62, 1.15))
        kit.paint(palm, .15, shade=lit)
        bits += [arm, palm]
        for up, bend in ((1, .036), (-1, .02)):
            claw = kit.sweep("Claw", kit.curve([(s * .146, -.162, .1 + up * .012), (s * .138, -.198, .108 + up * bend), (s * .118, -.226, .104 + up * .012)], 3),
                    [.018, .018, .017, .014, .011, .007, .002], red, 7, .7)
            kit.paint(claw, .15, shade=lit)
            bits.append(claw)
    kit.joined("Body", bits)
    # Two sets of three, which go up and down by turns.
    for which in (0, 1):
        legs = []
        for k in range(3):
            for s in (-1, 1):
                if (k + (s > 0)) % 2 != which:
                    continue
                y = -.022 + k * .042
                leg = kit.sweep("Leg", [(s * .118, y, .052), (s * .165, y + .008, .072), (s * .196, y + .014, .03), (s * .204, y + .016, .001)], [.0095, .01, .008, .004], dark, 6)
                kit.paint(leg, .15, shade=lit, seed=k)
                legs.append(leg)
        kit.joined("Legs%d" % which, legs)
    key = [kit.sweep("Shaft", [(0, .03, .125), (0, .03, .19)], [.009, .009], brass, 8)]
    for s in (-1, 1):
        loop = [(s * (.031 + math.cos(a) * .026), .03, .206 + math.sin(a) * .024) for a in [math.tau * k / 10 for k in range(11)]]
        key.append(kit.sweep("Wing", loop, [.0085] * 11, brass, 6, caps=False))
    for k, ob in enumerate(key):
        kit.paint(ob, .15, 20, lit, k)
    kit.joined("Key", key)
    finish("clockwork_crab")


def bait():
    kit.clear()
    sage, dark, cream = kit.coat("Tin", SAGE, .5), kit.coat("Tin2", SAGE_DARK, .5), kit.coat("Cream", CREAM)
    coral, paste = kit.coat("Coral", CORAL), kit.coat("Paste", H("b4523f"))
    bits = [kit.lathe("Tin", [(0, 0), (.068, 0), (.072, .005), (.072, .012), (.069, .016), (.069, .07), (.073, .074), (.073, .08), (.066, .08), (.064, .068)], sage, 22),
            kit.lathe("Paste", [(.065, .066), (.05, .075), (.03, .08), (0, .084)], paste, 14, .3, 3),
            kit.lathe("Label", [(.0702, .02), (.0708, .021), (.0708, .064), (.0702, .065)], cream, 22)]
    # A coral fish on the front of the label.
    fish = []
    for x, h in ((-.032, .0), (-.02, .0105), (-.004, .014), (.012, .009), (.02, .003), (.031, .012)):
        fish += [(x, h), (x, -h)]
    verts, faces = [], []
    for x, z in fish:
        a = -math.pi / 2 + x / .072
        verts.append((math.cos(a) * .0722, math.sin(a) * .0722, .0425 + z))
    for k in range(0, len(fish) - 2, 2):
        faces.append((k, k + 1, k + 3, k + 2))
    bits.append(kit.thing("Fish", verts, faces, coral))
    # The lid leans against the side.
    lid = kit.lathe("Lid", [(0, .012), (.05, .012), (.069, .009), (.074, .004), (.074, -.008), (.07, -.008), (.066, .002), (0, .004)], sage, 22)
    kit.move(lid, (.098, -.012, .07), (0, 1.22, 0))
    bits.append(lid)
    knob = kit.lathe("Ring", [(.03, .0125), (.034, .015), (.038, .0125)], dark, 14)
    kit.move(knob, (.098, -.012, .07), (0, 1.22, 0))
    bits.append(knob)
    for k, ob in enumerate(bits):
        kit.paint(ob, .16 if k != 1 else .35, 14 if k != 1 else 40, lit, k)
    kit.joined("BaitTin", bits)
    finish("bait_tin", .03)
    kit.clear()
    ball = kit.lathe("Pinch", [(0, -.03), (.02, -.026), (.034, -.008), (.032, .012), (.017, .028), (0, .031)], kit.coat("Paste", H("c65a42")), 10, .5, 7)
    kit.move(ball, (0, 0, .03))
    kit.paint(ball, .4, 40, lit)
    finish("bait_pinch", .02)


def bow(colour):
    """A tail bow: two folded wings and a knot, across X."""
    stuff, knot = kit.coat("Cloth", colour), kit.coat("Rope", TWINE)
    bits = []
    for s in (-1, 1):
        verts = [(0, -.006, .012), (0, .006, -.012), (s * .085, -.016, .052), (s * .1, .01, .0), (s * .085, -.016, -.052), (s * .05, .014, 0)]
        wing = cloth("Wing", verts, [(0, 2, 5), (2, 3, 5), (5, 3, 4), (1, 5, 4), (0, 5, 1)], stuff, .004, False)
        kit.paint(wing, .2, 20, lit, s + 2)
        bits.append(wing)
    tie = kit.lathe("Knot", [(0, -.018), (.014, -.012), (.017, 0), (.014, .012), (0, .018)], knot, 7)
    kit.paint(tie, .2)
    bits.append(tie)
    return bits


def kite():
    """The kite, flat to -Y with its nose up. Where the string is tied is the origin's height + .9."""
    kit.clear()
    cream, coral, mustard = kit.coat("Cloth", CREAM), kit.coat("Cloth2", CORAL), kit.coat("Cloth3", MUSTARD)
    wood, twine = kit.coat("Wood", WOOD), kit.coat("Rope", TWINE)
    top, low, left, right, mid = Vector((0, 0, 1.2)), Vector((0, 0, .02)), Vector((-.44, .05, .82)), Vector((.44, .05, .82)), Vector((0, -.045, .82))
    bits = []
    for k, (a, b, coat) in enumerate([(top, left, coral), (top, right, cream), (low, left, cream), (low, right, mustard)]):
        # Each panel is a sail: a few strips, bellied back by the wind.
        verts, faces, N = [], [], 6
        for i in range(N + 1):
            u = i / N
            for j in range(N + 1 - i):
                v = j / N
                p = mid + (a - mid) * u + (b - mid) * v
                p.y += .16 * u * v * (1 + (k > 1))
                verts.append(p)
        def at(i, j):
            return sum(N + 1 - q for q in range(i)) + j
        for i in range(N):
            for j in range(N - i):
                faces.append((at(i, j), at(i + 1, j), at(i, j + 1)))
                if j < N - i - 1:
                    faces.append((at(i + 1, j), at(i + 1, j + 1), at(i, j + 1)))
        sail = cloth("Sail", verts, faces, coat, .004)
        kit.paint(sail, .2, 7, lambda p, m: 1.0, k)
        bits.append(sail)
    # A mustard sun sewn across the middle.
    sun = kit.lathe("Sun", [(0, .003), (.1, .001), (.108, -.004)], mustard, 16)
    kit.move(sun, (0, -.058, .82), (math.pi / 2, 0, 0))
    kit.paint(sun, .2)
    bits.append(sun)
    for path in ([low, mid + Vector((0, .02, 0)), top], [left, mid + Vector((0, .02, 0)), right]):
        spar = kit.sweep("Spar", kit.curve(path, 4), .011, wood, 6)
        kit.paint(spar, .2, 14)
        bits.append(spar)
    edge = kit.sweep("Edge", [top, left, low, right, top], .0075, twine, 5, caps=False)
    kit.paint(edge, .2, 30)
    bits.append(edge)
    kit.joined("Kite", bits)
    finish("kite", .04)
    kit.clear()
    kit.joined("Bow", bow(CORAL))
    finish("kite_bow", .02)


def kite_post():
    kit.clear()
    wood, brass, rag, twine = kit.coat("WoodPale", H("c4a27a")), kit.coat("Brass", BRASS, .4, .6), kit.coat("Cloth", CORAL), kit.coat("Rope", TWINE)
    post = kit.sweep("Post", kit.curve([(0, 0, -.6), (.01, 0, .1), (-.015, .01, .6), (.01, 0, 1.18)], 4), [.075, .075, .074, .072, .07, .068, .066, .064, .062, .06, .06, .058, .05], wood, 9, wobble=.12, seed=4)
    kit.paint(post, .25, 6, lambda p, n: .7 + .35 * min(1, max(0, p.z)))
    bits = [post]
    for s in (-1, 1):
        peg = kit.sweep("Cleat", [(0, -.05, .96), (0, -.085, .96), (s * .05, -.09, .965), (s * .09, -.088, .975)], [.013, .013, .012, .008], brass, 7)
        kit.paint(peg, .15, 20, lit)
        bits.append(peg)
    band = kit.sweep("Band", [Vector((math.cos(a) * .066, math.sin(a) * .066, .83 + .01 * math.sin(a * 2))) for a in [math.tau * k / 12 for k in range(13)]], .016, rag, 6, 1.0, caps=False)
    kit.paint(band, .25, 20)
    bits.append(band)
    for k, (x, y, z) in enumerate([(.13, -.05, .74), (.1, -.09, .66)]):
        a, b = Vector((.05, -.05, .84)), Vector((x, y, z))
        across = Vector((.02, .012, .022))
        tail = cloth("Rag", [a - across * .5, a + across * .5, b + across * 1.3, b - across * 1.3, (a + b) / 2 + Vector((.02, 0, .025)) + across, (a + b) / 2 + Vector((.02, 0, .025)) - across],
                [(0, 1, 4, 5), (5, 4, 2, 3)], rag, .006)
        kit.paint(tail, .25, 20, seed=k)
        bits.append(tail)
    kit.joined("KitePost", bits)
    finish("kite_post", .1)


chain_spool()
clockwork_crab()
bait()
kite()
kite_post()
