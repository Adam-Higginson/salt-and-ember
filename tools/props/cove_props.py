"""Builds what stands about the fishing cove (#905): the rack Tom's net leans on, his
boards along the foot of the cliff, a ring of stones with a fire burnt low, a
driftwood log, kelp for the edge of the shelf and kelp thrown up on the sand. Run
it again with:

    "C:/Program Files/Blender Foundation/Blender 4.4/blender.exe" -b \
        --python tools/props/cove_props.py -- assets/placeholder/home_props

Then let Godot import the .glb files it writes. +Y in Blender is the back, -Y the
way it faces.
"""
import math
import os
import sys

from mathutils import Vector, noise

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit

OUT = sys.argv[sys.argv.index("--") + 1]
WOOD, PALE, BLEACHED = kit.hexed("6b4428"), kit.hexed("a87a4c"), kit.hexed("b09a80")
CREAM, STONE, CORAL = kit.hexed("f0e0b8"), kit.hexed("8c8290"), kit.hexed("d8604a")
KELP, KELP_TIP, CHAR = kit.hexed("5f6a26"), kit.hexed("b8923a"), kit.hexed("2a2226")
SHELL, EMBER = kit.hexed("f2d8c4"), kit.hexed("ff8a3a")
# Tom's boards, from the promenade to the shore path: along, out to sea, up. The
# scene stands at the first of them.
BOARDS = [(0, 0, 0), (-2.7, 1.1, .02), (-5.9, 2.35, 0), (-8.6, 2.5, .04)]


def bound(at, across, turns, gap, rope):
    way = []
    for i in range(turns * 16 + 1):
        a = math.tau * i / 16
        way.append(at + Vector((math.sin(a) * across, math.cos(a) * across, i / 16 * gap)))
    ob = kit.sweep("Rope", way, gap * .53, rope, sides=8)
    kit.paint(ob, .22, 22, lambda p, n: .82 + .3 * abs(math.sin(p.z * 160)))
    return ob


def pole(way, thick, coat, seed=0, wobble=.12):
    way = kit.curve(way, 5)
    ob = kit.sweep("Pole", way, [thick * (1 - .25 * i / (len(way) - 1)) for i in range(len(way))],
            coat, 10, wobble=wobble, seed=seed)
    kit.paint(ob, .3, 6, seed=seed)
    return ob


def rack():
    """Two propped posts and a bar the net stands up against, with a
    scrap of coral cloth to find it by."""
    kit.clear()
    wood, pale = kit.coat("Wood", WOOD), kit.coat("WoodPale", BLEACHED)
    rope, cloth = kit.coat("Rope", CREAM), kit.coat("Cloth", CORAL)
    bits = []
    for s in (-1, 1):
        x = s * .62
        bits.append(pole([(x + .04 * s, -.02, -.72), (x, 0, .6), (x - .02 * s, .02, 1.26)], .062, wood, 3 + s))
        bits.append(pole([(x + .02 * s, .62, -.62), (x + .01 * s, .28, .3), (x, .03, .95)], .045, pale, 7 + s))
        bits.append(bound(Vector((x, .01, .9)), .085, 5, .034, rope))
    bits.append(pole([(-.95, .02, 1.05), (0, .02, 1.0), (.98, .02, 1.07)], .05, pale, 12))
    # The rag, knotted round the bar's end and hanging.
    verts, faces, wide, tall = [], [], 5, 9
    for j in range(tall):
        for i in range(wide):
            u, v = i / (wide - 1) - .5, j / (tall - 1)
            verts.append((.86 + u * (.1 + .24 * v), -.07 - .04 * math.sin(v * 5 + u * 4), 1.04 - .52 * v + .05 * u * v))
    for j in range(tall - 1):
        for i in range(wide - 1):
            a = j * wide + i
            faces.append((a, a + 1, a + wide + 1, a + wide))
    rag = kit.thing("Rag", verts, faces, cloth)
    mod = rag.modifiers.new("Thick", "SOLIDIFY")
    mod.thickness = .008
    kit.apply(rag)
    kit.paint(rag, .18, 9, lambda p, n: .85 + .3 * abs(math.sin(p.x * 30 + p.z * 4)))
    deep = rag.data.uv_layers["Deep"].data
    for corner in rag.data.loops:
        deep[corner.index].uv.y = max(0, 1.03 - rag.data.vertices[corner.vertex_index].co.z)
    bits.append(rag)
    knot = kit.balls("Knot", [((.86, -.05, 1.05), .055), ((.88, .02, 1.07), .06)], cloth, .012)
    kit.paint(knot)
    bits.append(knot)
    # Cork floats strung on the bar.
    for i in range(3):
        cork = kit.lathe("Cork", [(0, -.05), (.05, -.045), (.062, 0), (.05, .045), (0, .05)], cloth if i == 1 else rope, 14)
        kit.move(cork, (-.62 - .16 * i + .02, -.1, .8 - .05 * i), (.3 * i, 1.2, 0))
        kit.paint(cork)
        bits.append(cork)
    kit.shade_corners(.3, .55)
    kit.joined("NetRack", bits)
    kit.save(f"{OUT}/net_rack.glb")
    print("WROTE net_rack")


def boards():
    kit.clear()
    wood, pale = kit.coat("Wood", WOOD), kit.coat("WoodPale", BLEACHED)
    rope, cloth = kit.coat("Rope", CREAM), kit.coat("Cloth", CORAL)
    way = kit.curve(BOARDS, 60)
    bits, gone, since, posts = [], 0.0, 9.0, []
    for i in range(1, len(way)):
        step = way[i] - way[i - 1]
        gone += step.length
        since += step.length
        if since < .262:
            continue
        since = 0
        turn = math.atan2(step.y, step.x)
        n = len(bits)
        wide = 1.62 + .16 * noise.noise(Vector((n * 3.1, 0, 0)))
        plank = kit.block("Plank", (.235, wide, .06), pale if n % 3 else wood,
                way[i] + Vector((0, 0, -.03 + .012 * noise.noise(Vector((n * 1.7, 2, 0))))), .012, .008, 3, n,
                turn + .05 * noise.noise(Vector((n * 2.3, 5, 0))))
        kit.paint(plank, .3, 6, seed=n)
        bits.append(plank)
        if n % 7 == 0:
            posts.append((way[i], turn))
    for s in (-1, 1):
        rail = [p + Vector((0, 0, -.13)) for p in way[::16]]
        side = [Vector((-math.sin(t), math.cos(t), 0)) for t in
                [math.atan2(*(way[min(i + 1, len(way) - 1)] - way[max(i - 1, 0)]).yx) for i in range(0, len(way), 16)]]
        bits.append(pole([p + q * .55 * s for p, q in zip(rail, side)], .075, wood, 20 + s, .06))
    tops = []
    for k, (at, turn) in enumerate(posts):
        out = Vector((-math.sin(turn), math.cos(turn), 0))
        # Blender's +Y is out to sea here; the rope runs along that side only.
        sea = out if out.y > 0 else -out
        for q in (sea, -sea):
            tall = .92 + .07 * math.sin(k * 2.1) if q is sea else -.02
            foot = at + q * .82
            bits.append(pole([foot + Vector((.03, 0, -4.2)), foot + Vector((0, 0, -1)),
                    foot + Vector((.03 * math.sin(k), .02, tall))], .085, wood, 30 + k))
            if q is sea:
                bits.append(bound(foot + Vector((0, 0, tall - .17)), .092, 4, .03, rope))
                tops.append(foot + Vector((0, 0, tall - .1)))
    line = []
    for a, b in zip(tops, tops[1:]):
        for i in range(10):
            t = i / 10
            line.append(a.lerp(b, t) - Vector((0, 0, .17 * 4 * t * (1 - t))))
    line.append(tops[-1])
    line = kit.sweep("Rail", line, .024, rope, 8)
    kit.paint(line, .22, 22)
    bits.append(line)
    # A fish cut from a board, to say what's along here.
    fish = [(-.36, 0), (-.2, .13), (.02, .17), (.2, .1), (.3, .02), (.46, .14), (.42, 0), (.46, -.14),
            (.3, -.02), (.2, -.1), (.02, -.15), (-.2, -.12)]
    verts = [(x, y0, z) for y0 in (-.02, .02) for x, z in fish]
    n = len(fish)
    faces = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))]
    faces += [(i, n + i, n + (i + 1) % n, (i + 1) % n) for i in range(n)]
    sign = kit.thing("Fish", verts, faces, cloth, False)
    kit.paint(sign, .25, 8, lambda p, q: 1.0 + .5 * (p.z < -.02))
    turned = 1.15
    at = tops[0] + Vector((-.02, .02, .42))
    kit.move(sign, at, (0, 0, turned), 1.25)
    eye = kit.balls("Eye", [((0, 0, 0), .03)], rope, .01)
    kit.move(eye, at + Vector((-.3 * math.cos(turned), -.3 * math.sin(turned), .06)))
    kit.paint(eye)
    stem = pole([tops[0] + Vector((0, 0, -.2)), tops[0] + Vector((0, .02, .5))], .045, pale, 50)
    bits += [sign, eye, stem]
    kit.shade_corners(.3, .5, 14)
    kit.joined("ShoreBoards", bits)
    kit.save(f"{OUT}/shore_boards.glb")
    print("WROTE shore_boards")


def fire_ring():
    kit.clear()
    stone, char = kit.coat("Stone", STONE), kit.coat("Wood", CHAR)
    ember = kit.coat("Ember", EMBER, .8, 0, 2.5)
    pale = kit.coat("WoodPale", BLEACHED)
    bits = []
    for i in range(9):
        a = math.tau * i / 9 + .1 * math.sin(i * 5)
        size = .15 + .035 * math.sin(i * 2.7)
        rock = kit.balls("Rock", [((0, 0, 0), size), ((size * .5, .02, -.02), size * .8), ((-size * .4, .03, .02), size * .7)],
                stone, .03, 3)
        kit.move(rock, (math.cos(a) * .52, math.sin(a) * .52, .05), (0, .3 * math.sin(i), a + 1.57))
        kit.paint(rock, .25, 6, lambda p, n: .45 + .65 * min(1, max(0, Vector((p.x, p.y)).length - .3) * 2.4))
        bits.append(rock)
    for i in range(5):
        a = math.tau * i / 5 + .4
        log = pole([(math.cos(a) * .42, math.sin(a) * .42, .07), (0.03 * math.cos(a), .03 * math.sin(a), .2)], .055, char, i)
        bits.append(log)
    bed = kit.balls("Bed", [((.16 * math.cos(i * 2.4) * (i % 3) * .6, .16 * math.sin(i * 2.4) * (i % 3) * .6, .05), .075) for i in range(12)],
            ember, .02, 2)
    kit.paint(bed, .5, 14, lambda p, n: .55 + .8 * max(0, noise.noise(p * 17)))
    bits.append(bed)
    # Two forked sticks and a spit to lay a fish on.
    for s in (-1, 1):
        bits.append(pole([(.62 * s, .02, -.4), (.6 * s, 0, .32), (.63 * s, 0, .62)], .026, pale, 9 + s))
        bits.append(pole([(.61 * s, 0, .5), (.55 * s, 0, .64)], .018, pale, 14 + s))
    bits.append(pole([(-.72, 0, .575), (0, 0, .56), (.74, 0, .58)], .017, pale, 17))
    kit.shade_corners(.2, .5)
    kit.joined("FireRing", bits)
    kit.save(f"{OUT}/fire_ring.glb")
    print("WROTE fire_ring")


def driftwood():
    kit.clear()
    pale = kit.coat("WoodPale", BLEACHED)
    bits = []
    trunk = kit.curve([(-1.75, .1, .1), (-.7, -.06, .13), (.5, .07, .14), (1.5, -.06, .2), (2.0, -.14, .34)], 7)
    n = len(trunk)
    log = kit.sweep("Log", trunk, [.135 + .012 * math.sin(i * .6) - .085 * max(0, i / n - .6) * 2 for i in range(n)],
            pale, 16, .92, .3, 4)
    kit.paint(log, .28, 4, lambda p, q: .82 + .25 * abs(math.sin(math.atan2(p.y, p.z - .2) * 6 + p.x * 1.5)))
    bits.append(log)
    for a, b, c, r in (((.5, .05, .2), (.72, .2, .42), (1.0, .3, .56), .05),):
        bits.append(pole([a, b, c], r, pale, int(r * 900), .25))
    kit.shade_corners(.25, .5)
    kit.joined("Driftwood", bits)
    kit.save(f"{OUT}/driftwood.glb")
    print("WROTE driftwood")


def frond(foot, tall, lean, seed, weed, tip, hang=True):
    """One strap of kelp, standing from its foot and curling over."""
    rows, verts, faces = 14, [], []
    for j in range(rows):
        t = j / (rows - 1)
        wide = (.03 + .1 * math.sin(math.pi * min(1, t * 1.15)) ** .8) * (1 if t < .97 else .4)
        curl = .16 * math.sin(t * 6 + seed)
        mid = Vector(foot) + Vector((lean[0] * t * t + curl * lean[1], lean[1] * t * t - curl * lean[0], tall * (t - .16 * t ** 3)))
        a = seed * 1.7 + t * 1.4
        side = Vector((math.cos(a), math.sin(a), 0))
        ruffle = .03 * math.sin(t * 19 + seed)
        for u in (-1, 0, 1):
            verts.append(mid + side * wide * u + Vector((-side.y, side.x, 0)) * (ruffle * u - .018 * (1 - abs(u))))
    for j in range(rows - 1):
        for i in range(2):
            a = j * 3 + i
            faces.append((a, a + 1, a + 4, a + 3))
    ob = kit.thing("Frond", verts, faces, weed)
    mod = ob.modifiers.new("Thick", "SOLIDIFY")
    mod.thickness = .008
    kit.apply(ob)
    z0 = foot[2]
    kit.paint(ob, .25, 7, lambda p, n: tuple(a + (b - a) * min(1, max(0, (p.z - z0) / tall)) ** 1.5 for a, b in zip(KELP, KELP_TIP)))
    if hang:
        deep = ob.data.uv_layers["Deep"].data
        for corner in ob.data.loops:
            deep[corner.index].uv.y = max(0, ob.data.vertices[corner.vertex_index].co.z - z0) * .8
    return ob


def kelp():
    kit.clear()
    weed = kit.coat("Leaf", KELP)
    bits = []
    for i in range(7):
        a = i * 2.4
        r = .1 + .07 * (i % 4)
        bits.append(frond((math.cos(a) * r, math.sin(a) * r, -.1), .75 + .3 * math.sin(i * 1.9), (.22 * math.cos(a), .22 * math.sin(a)), i, weed, None))
    kit.shade_corners(.25, .5)
    kit.joined("Kelp", bits)
    kit.save(f"{OUT}/kelp.glb")
    print("WROTE kelp")


def tideline():
    """Kelp in a heap with a few shells, as the last high tide left it."""
    kit.clear()
    weed, shell = kit.coat("Leaf", KELP), kit.coat("Shell", SHELL)
    bits = []
    for i in range(6):
        ob = frond((0, 0, 0), .8 + .15 * math.sin(i * 2), (.05, .03), i, weed, None, False)
        kit.move(ob, (-.35 + .15 * i, .1 * math.sin(i * 2.2), .035 + .012 * i), (1.5 + .06 * math.sin(i), 0, 1.2 + .5 * math.sin(i * 1.7)))
        bits.append(ob)
    for i, (x, y, s) in enumerate(((.42, -.2, .085), (-.5, -.16, .06), (.1, -.3, .05), (.62, .1, .05))):
        # A scallop, ribbed and domed.
        verts, faces, fan = [(0, 0, .01)], [], 18
        for ring in (.55, 1):
            for k in range(fan + 1):
                a = math.pi * (.12 + .76 * k / fan)
                rib = 1 + .05 * math.cos(k * math.pi)
                verts.append((math.cos(a) * ring * rib, math.sin(a) * ring * rib, (.34 if ring < 1 else .06) + .05 * math.cos(k * math.pi) * ring))
        for k in range(fan):
            faces.append((0, 1 + k, 2 + k))
            faces.append((1 + k, fan + 2 + k, fan + 3 + k, 2 + k))
        ob = kit.thing("Shell", verts, faces, shell)
        mod = ob.modifiers.new("Thick", "SOLIDIFY")
        mod.thickness = .06
        kit.apply(ob)
        kit.move(ob, (x, y, .02), (.15, 0, i * 1.9), s)
        kit.paint(ob, .2, 30, lambda p, n: (.95, .72 - .1 * i, .62) if noise.noise(p * 40) > .15 else 1.0)
        bits.append(ob)
    kit.shade_corners(.12, .5)
    kit.joined("Tideline", bits)
    kit.save(f"{OUT}/tideline.glb")
    print("WROTE tideline")


def stones():
    """Round boulders the sea has worn: a big one, two that lean on it, and pebbles."""
    def one(name, spots, seed):
        bits = []
        for i, (at, size) in enumerate(spots):
            at = Vector(at)
            lumps = [(at + Vector((math.cos(k * 2.4 + i + seed), math.sin(k * 2.4 + i + seed), .5 * math.sin(k * 1.7 + i))) * size * .34,
                    size * (.72 + .1 * math.sin(k * 3 + i))) for k in range(6)]
            rock = kit.balls("Rock", lumps, kit.coat("Stone", STONE), size * .13, 5)
            for v in rock.data.vertices:
                v.co += Vector(noise.noise_vector(v.co * 2.2 / size ** .5)) * size * .09
                v.co.z = at.z + (v.co.z - at.z) * .8
            top = at.z + size * .35
            kit.paint(rock, .22, 4, lambda p, n: (.30, .33, .11) if n.z > .55 and p.z > top and noise.noise(p * 2.6) > .02
                    else (.55 + .5 * min(1, max(0, p.z / (size * .6)))), seed=i)
            bits.append(rock)
        kit.shade_corners(.4, .6)
        kit.joined(name, bits)

    kit.clear()
    one("Boulders", [((0, 0, .3), .85), ((.95, -.5, .12), .48), ((-.35, -.95, .1), .42), ((.75, -1.15, .02), .16), ((1.5, -.75, .02), .13)], 0)
    kit.save(f"{OUT}/cove_boulders.glb")
    kit.clear()
    one("Stone", [((0, 0, .08), .34), ((.42, .12, .02), .15)], 2)
    kit.save(f"{OUT}/cove_stone.glb")
    print("WROTE stones")


def pot_rock():
    """The low rock off the jetty that Tom's big crab makes for (#1029). Its top is worn
    flat enough to walk on, a metre over the sea, with a ledge at the back. Bigger strokes
    than a boulder's, and it goes well down, out of sight in the water."""
    kit.clear()
    stone = kit.coat("Stone", STONE)
    r = kit.rng(29)
    lumps = []
    for ring_r, many, size, low in ((0, 1, 2.3, -.9), (1.5, 7, 1.55, -.62), (2.3, 9, 1.25, -.75), (2.7, 9, 1.5, -2.2), (2.2, 6, 2.0, -3.6)):
        for k in range(many):
            a = math.tau * k / many + r.uniform(-.2, .2) + ring_r
            lumps.append((Vector((math.cos(a) * ring_r * r.uniform(.92, 1.08), math.sin(a) * ring_r * r.uniform(.9, 1.05), low + r.uniform(-.1, .1))), size * r.uniform(.92, 1.06)))
    # Two shoulders that stand up at the back, and the ledge.
    lumps += [(Vector((-1.9, 1.9, .55)), .95), (Vector((-2.5, 1.0, .3)), .8), (Vector((-1.0, 2.5, .3)), .75), (Vector((2.7, .9, -.35)), .8)]
    rock = kit.balls("Rock", lumps, stone, .16, 3)
    for v in rock.data.vertices:
        v.co += Vector(noise.noise_vector(v.co * .9)) * .26 + Vector(noise.noise_vector(v.co * 2.6)) * .09
        flat = math.hypot(v.co.x, v.co.y) < 2.75 and not (v.co.x < -.7 and v.co.y > .7)
        if flat and v.co.z > .5:
            v.co.z = 1.0 + (v.co.z - 1.0) * .14
        # Beds of rock, stepped as the island's cliffs are.
        elif v.co.z < .8:
            step = v.co.z * 2.4 + noise.noise(v.co * .4)
            out = .1 * (abs(step % 1 - .5) * 2 - .5)
            v.co.x *= 1 + out * .5
            v.co.y *= 1 + out * .5
    rock.data.update()

    def shade(p, n):
        if n.z > .72 and p.z > .75 and noise.noise(p * .85) + .35 * noise.noise(p * 3) > .02:
            return (.27, .30, .10)
        wet = min(1, max(0, (p.z + .1) / .7))
        return .42 + .62 * wet
    kit.paint(rock, .3, 1.7, shade, 4)
    kit.shade_corners(.9, .55)
    kit.joined("PotRock", [rock])
    kit.save(f"{OUT}/pot_rock.glb")
    print("WROTE pot_rock")


ALL = [rack, stones, boards, fire_ring, driftwood, kelp, tideline, pot_rock]
# Name some after the folder to build only those: ... home_props pot_rock
only = sys.argv[sys.argv.index("--") + 2:]
for build in ALL:
    if not only or build.__name__ in only:
        build()
