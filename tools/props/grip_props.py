"""Builds what the chain launchers are used on about the home island (#904): the
grip post, the post and handle of a line you slide down, and the board the
launchers hang on by the mill. Run it again with:

    "C:/Program Files/Blender Foundation/Blender 4.4/blender.exe" -b \
        --python tools/props/grip_props.py -- assets/placeholder/home_props

Then let Godot import the .glb files it writes. The post leans towards you and
its ring hangs in front of it: +Y in Blender is the back, -Y the way it faces.
"""
import math
import os
import sys

from mathutils import Vector, noise

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit

OUT = sys.argv[sys.argv.index("--") + 1]
WOOD, PALE, IRON = kit.hexed("6b4428"), kit.hexed("a87a4c"), kit.hexed("35303a")
CREAM, STONE = kit.hexed("f0e0b8"), kit.hexed("8c8290")
BRIGHT, GOLD = kit.hexed("fff0c0"), kit.hexed("e8b65a")
RING = Vector((0, -.29, 1.6))
TIP = math.radians(15)


def ring(at, across, thick, iron, tilt=0.0):
    """A brass ring, worn bright inside at the bottom where the hook bites."""
    way = [at + Vector((math.sin(a) * across, -math.sin(tilt) * math.cos(a) * across,
            math.cos(a) * across)) for a in (math.tau * i / 40 for i in range(41))]
    ob = kit.sweep("Ring", way, thick, iron, sides=12, caps=False)
    middle = at

    def worn(p, n):
        low = max(0, -(p - middle).normalized().z - .35) * 1.6
        inward = max(0, -n.dot((p - middle).normalized()))
        t = min(1, low * inward)
        return tuple(a + (b - a) * t for a, b in zip(GOLD, BRIGHT)) if t > .05 else 1.0
    kit.paint(ob, .14, 14, worn)
    return ob


def hanging(ob, top):
    """How far each corner hangs below its knot, for the wind (painted_prop.gdshader)."""
    deep = ob.data.uv_layers["Deep"].data
    for corner in ob.data.loops:
        deep[corner.index].uv.y = max(0, top - ob.data.vertices[corner.vertex_index].co.z)


def binding(at, across, turns, gap, rope, squash=1.0, lean=0.0):
    """Cream rope wound round a post."""
    way = []
    for i in range(turns * 18 + 1):
        a = math.tau * i / 18
        up = i / 18 * gap
        way.append(at + Vector((math.sin(a) * across, math.cos(a) * across * squash + up * lean, up)))
    ob = kit.sweep("Rope", way, gap * .53, rope, sides=8)
    kit.paint(ob, .22, 22, lambda p, n: .82 + .3 * abs(math.sin(p.z * 160 + math.atan2(p.x, p.y) * 7)))
    return ob


def post():
    kit.clear()
    wood, iron = kit.coat("Wood", WOOD), kit.coat("Iron", IRON, .55, .5)
    rope, stone = kit.coat("Rope", CREAM), kit.coat("Stone", STONE)
    lean = -.1
    gold = kit.coat("GripRing", GOLD, .5, .1)
    path = kit.curve([(0, .06, -1.1), (0.01, .02, .5), (-.015, -.05, 1.3), (0, -.12, 2.06)], 5)
    trunk = kit.sweep("Post", path, [.155 - .035 * i / (len(path) - 1) for i in range(len(path))],
            wood, sides=9, wobble=.16, seed=2)
    kit.paint(trunk, .3, 5, lambda p, n: .72 + .4 * min(1, max(0, p.z) / 1.4))
    cap = kit.lathe("Cap", [(0, .1), (.1, .085), (.165, .02), (.165, -.045), (0, -.05)], iron, 9, .05)
    kit.move(cap, (0, -.125, 2.06), (lean, 0, 0))
    kit.paint(cap)
    # The black disc shows the ring up whatever is behind it. Both tip down to you.
    plate = kit.lathe("Disc", [(0, .03), (.3, .03), (.355, .018), (.36, -.012), (.34, -.03), (0, -.03)], iron, 26, .02)
    kit.move(plate, (0, -.2, 1.66), (math.pi / 2 + TIP, 0, 0))
    kit.paint(plate, .2)
    bits = [trunk, cap, plate]
    for x in (-.1, .1):
        stud = kit.lathe("Stud", [(0, .022), (.018, .016), (.026, 0)], iron, 10)
        kit.move(stud, (x, -.225, 1.82), (math.pi / 2, 0, 0))
        kit.paint(stud, shade=lambda p, n: 1.5)
        bits.append(stud)
    eye = kit.sweep("Eye", [(0, -.2, 1.84), (0, -.27, 1.87), (0, -.305, 1.82), (0, -.25, 1.78), (0, -.2, 1.79)],
            .03, iron, 10)
    kit.paint(eye)
    bits += [eye, ring(RING, .27, .055, gold, TIP)]
    bits += [binding(Vector((0, -.07, 1.2)), .15, 7, .05, rope, 1, -.09),
            binding(Vector((0, -.105, 1.92)), .138, 2, .05, rope, 1, -.09)]
    # One loose end, for the wind.
    tail = kit.sweep("Tail", kit.curve([(.14, -.1, 1.23), (.24, -.14, 1.1), (.22, -.12, .86), (.3, -.14, .62)], 6),
            [.034] * 18 + [.05], rope, 8)
    kit.paint(tail, .22, 22)
    hanging(tail, 1.23)
    bits.append(tail)
    for i, (a, r, s) in enumerate([(.3, .24, .3), (2.2, .26, .25), (4.0, .25, .32), (5.4, .27, .2)]):
        rock = kit.block("Rock", (s, s * .85, s * .62), stone, (math.cos(a) * r, math.sin(a) * r, .02),
                .05, .05, 2, i + 3, a)
        kit.paint(rock, .25, 6)
        bits.append(rock)
    kit.shade_corners(.3, .6)
    kit.joined("GripPost", bits)
    kit.save(f"{OUT}/grip_post.glb")
    print("WROTE grip_post")


def board():
    kit.clear()
    wood, pale = kit.coat("Wood", WOOD), kit.coat("WoodPale", kit.hexed("4a3226"))
    iron, rope = kit.coat("Iron", IRON, .55, .5), kit.coat("Rope", CREAM)
    bits = [binding(Vector((x, 0, 1.5)), .105, 3, .04, rope) for x in (-.52, .52)]
    for x in (-.52, .52):
        leg = kit.block("Leg", (.13, .13, 1.95), wood, (x, 0, .8), .02, .02, 3, 5 + int(x * 10))
        kit.paint(leg, .3, 5, lambda p, n: .7 + .35 * min(1, max(0, p.z)))
        bits.append(leg)
    for i, z in enumerate((1.02, 1.28, 1.54)):
        plank = kit.block("Plank", (1.22 - .05 * (i % 2), .05, .235), pale, (.01 * (i - 1), -.075, z), .014, .012, 3, i)
        kit.paint(plank, .28, 6)
        bits.append(plank)
    for s in (-1, 1):
        roof = kit.block("Roof", (.78, .42, .05), wood, (0, 0, 0), .014, .012, 3, 8 + s)
        kit.move(roof, (s * .33, -.05, 1.83), (0, s * .42, 0))
        kit.paint(roof, .3, 5)
        bits.append(roof)
    # An arm for the lantern that lights it.
    arm = kit.sweep("Arm", kit.curve([(.55, -.04, 1.5), (.68, -.06, 1.62), (.8, -.08, 1.7), (.92, -.08, 1.66)], 5), .022, iron, 10)
    kit.paint(arm)
    bits.append(arm)
    for x in (-.27, .27):
        peg = kit.sweep("Peg", [(x, -.08, 1.44), (x, -.2, 1.44), (x, -.26, 1.47), (x, -.28, 1.53)], .024, iron, 10)
        kit.paint(peg)
        bits += [peg, binding_flat(x, rope)]
    kit.shade_corners(.3, .6)
    kit.joined("LauncherBoard", bits)
    kit.save(f"{OUT}/launcher_board.glb")
    print("WROTE launcher_board")


def binding_flat(x, rope):
    ob = kit.sweep("Rope", [(x + math.sin(a) * .045, -.115 - .01 * i, 1.44 + math.cos(a) * .045)
            for i in range(3) for a in (math.tau * k / 14 for k in range(14))], .014, rope, 8)
    return kit.paint(ob, .22, 22)


def line_post():
    """What a slide is strung from: taller, bound the same way, and no ring."""
    kit.clear()
    wood, iron = kit.coat("Wood", WOOD), kit.coat("Iron", IRON, .55, .5)
    rope, stone = kit.coat("Rope", CREAM), kit.coat("Stone", STONE)
    path = kit.curve([(0, .05, -1.1), (.02, .03, .7), (-.02, .01, 1.9), (0, 0, 2.95)], 6)
    trunk = kit.sweep("Post", path, [.17 - .045 * i / (len(path) - 1) for i in range(len(path))],
            wood, sides=9, wobble=.16, seed=5)
    kit.paint(trunk, .3, 5, lambda p, n: .72 + .4 * min(1, max(0, p.z) / 1.6))
    cap = kit.lathe("Cap", [(0, .08), (.08, .066), (.12, .016), (.12, -.036), (0, -.04)], iron, 9, .05)
    kit.move(cap, (0, 0, 2.95))
    kit.paint(cap)
    bits = [trunk, cap, binding(Vector((0, .005, 2.5)), .142, 9, .046, rope),
            binding(Vector((0, .03, 1.0)), .16, 3, .045, rope)]
    tail = kit.sweep("Tail", kit.curve([(.13, 0, 2.55), (.2, -.02, 2.42), (.18, 0, 2.22), (.24, -.02, 2.04)], 6),
            [.024] * 18 + [.03], rope, 8)
    kit.paint(tail, .22, 22)
    hanging(tail, 2.55)
    bits.append(tail)
    for i, (a, r, s) in enumerate([(.9, .26, .32), (2.7, .27, .26), (4.4, .26, .34), (5.9, .28, .22)]):
        rock = kit.block("Rock", (s, s * .85, s * .62), stone, (math.cos(a) * r, math.sin(a) * r, .02),
                .05, .05, 2, i + 13, a)
        kit.paint(rock, .25, 6)
        bits.append(rock)
    kit.shade_corners(.3, .6)
    kit.joined("LinePost", bits)
    kit.save(f"{OUT}/line_post.glb")
    print("WROTE line_post")


def handle():
    """The wheel that runs along the line, and the bar you hang from. The line
    goes through its origin along Y."""
    kit.clear()
    pale, iron = kit.coat("WoodPale", PALE), kit.coat("Iron", IRON, .55, .5)
    brass, rope = kit.coat("Brass", kit.hexed("c08a3a"), .5, .5), kit.coat("Rope", CREAM)
    wheel = kit.lathe("Wheel", [(0, .028), (.05, .032), (.105, .03), (.108, .02), (.082, 0), (.108, -.02),
            (.105, -.03), (.05, -.032), (0, -.028)], brass, 24)
    kit.move(wheel, (0, 0, .09), (0, math.pi / 2, 0))
    kit.paint(wheel, .18, 12)
    bits = [wheel]
    for x in (-.055, .055):
        cheek = kit.block("Cheek", (.022, .1, .4), iron, (x, 0, -.04), .01, .004, 2, 3)
        kit.paint(cheek)
        bits.append(cheek)
    bolt = kit.sweep("Bolt", [(-.09, 0, .09), (.09, 0, .09)], .022, iron, 10)
    stem = kit.sweep("Stem", [(0, 0, -.18), (0, 0, -.5)], .026, iron, 10)
    bar = kit.sweep("Bar", [(-.3, 0, -.5), (-.1, 0, -.515), (.1, 0, -.515), (.3, 0, -.5)], [.032, .036, .036, .032],
            pale, 10)
    for ob in (bolt, stem, bar):
        kit.paint(ob, .2, 9)
        bits.append(ob)
    for x in (-.19, .19):
        wound = kit.sweep("Rope", [(x + (i / 14 - 2) * .032, math.sin(math.tau * i / 14) * .045,
                -.51 + math.cos(math.tau * i / 14) * .045) for i in range(57)], .017, rope, 8)
        kit.paint(wound, .22, 22)
        bits.append(wound)
    kit.shade_corners(.15, .5)
    kit.joined("LineHandle", bits)
    kit.save(f"{OUT}/line_handle.glb")
    print("WROTE line_handle")


post()
line_post()
handle()
board()
