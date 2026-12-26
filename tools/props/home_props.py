"""Builds the small things about the island and Nell's house that are thin, clear
or simple enough to model ourselves: nets, rope, crab pots, the bunting post, the
hearth's flagstones, the chimney hood, the shelf of keepsakes, a book left face
down, playing cards, the ship in a bottle and the ink jar; and the quay's bread table,
fish trays and net frame, and the island's fern.

    blender -b --factory-startup -P tools/props/home_props.py -- assets/placeholder/home_props [name ...]

Written in Godot's space (Y up, Z towards you), in metres; `g` turns that into
Blender's. scripts/props/painted_model.gd lays the brush strokes over them.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bmesh  # noqa: E402
import bpy  # noqa: E402
import kit  # noqa: E402
from mathutils import Matrix, Vector, noise  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:]
OUT, ONLY = ARGS[0], ARGS[1:]
HERE = os.path.dirname(os.path.abspath(__file__))
TAU = math.tau

# Name in painted_prop.gd, colour, roughness, metal.
COATS = {
    "rope": ("Rope", "c79a5c", .95, 0), "tar": ("Rope", "4d3524", .95, 0),
    "net": ("Rope", "c9a873", .95, 0), "teal_net": ("Rope", "4f8f86", .95, 0),
    "wood": ("Wood", "8a5a36", .9, 0), "pale_wood": ("Wood", "b98754", .9, 0),
    "dark_wood": ("Wood", "5d3a25", .9, 0), "cork": ("Stone", "c08a52", .95, 0),
    "red": ("Glaze", "c8432f", .6, 0), "cream": ("Glaze", "f0dfba", .6, 0),
    "iron": ("Iron", "3d3c42", .6, .4), "brass": ("Brass", "d09a3a", .45, .6),
    "flag": ("Flag", "a07c5c", .7, 0), "mortar": ("Stone", "54402f", .95, 0),
    "onion": ("Glaze", "cf8a3c", .6, 0), "glass": ("Glass", "2f8d5f", .3, 0),
    "sea_glass": ("Glass", "4fb3a0", .3, 0), "leather": ("Hide", "8a3b2a", .75, 0),
    "paper": ("Cloth", "ecd9ae", .95, 0), "shell": ("Glaze", "f2cdb4", .6, 0),
    "whelk": ("Glaze", "dda873", .6, 0), "sail": ("Cloth", "f1e4c6", .95, 0),
    "putty": ("Glaze", "2f7f93", .5, 0), "ink": ("Glass", "24548a", .3, 0),
    "linen": ("Cloth", "efe0bf", .95, 0), "scrubbed": ("Wood", "d2ac7a", .9, 0), "sea_paint": ("Wood", "4f918f", .8, 0),
    "weed": ("Glaze", "5d6b2c", .5, 0), "rust_twine": ("Rope", "c0582f", .95, 0),
    "feather": ("Cloth", "e9eef0", .95, 0),
}


def mat(key):
    name, colour, rough, metal = COATS[key]
    m = kit.coat(name, kit.hexed(colour), rough, metal)
    return m


def g(x, y, z):
    return Vector((x, -z, y))


def paint(ob, key, mottle=.2, scale=9.0, shade=None, seed=0):
    """In the colour of [key]: parts share a coat, so it is given here and not
    read off the material."""
    base = Vector(kit.hexed(COATS[key][1]))

    def lit(p, n):
        c = base * (.86 + .2 * n.z)
        if shade is not None:
            s = shade(p, n)
            c = c * s if isinstance(s, (int, float)) else Vector(s)
        return tuple(c)
    return kit.paint(ob, mottle, scale, lit, seed)


def cord(path, radius, key, sides=5, seed=0, caps=False, flat=1.0):
    return paint(kit.sweep("Cord", path, radius, mat(key), sides, flat, 0, seed, caps), key, .24, 30, None, seed)


def loop(points, steps=4):
    """A closed smooth line."""
    n = len(points)
    line = kit.curve([points[(i - 1) % n] for i in range(n + 3)], steps)
    return line[steps:-steps]


def ring(centre, radius, thick, key, axis="y", turns=20, sides=6, squash=1.0, seed=0):
    def at(a):
        c, s = math.cos(a) * radius, math.sin(a) * radius * squash
        return g(*{"y": (centre[0] + c, centre[1], centre[2] + s),
                "z": (centre[0] + c, centre[1] + s, centre[2]),
                "x": (centre[0], centre[1] + s, centre[2] + c)}[axis])
    return cord([at(TAU * i / turns) for i in range(turns + 1)], thick, key, sides, seed)


def turned(outline, key, sides=16, at=(0, 0, 0), turn=(0, 0, 0), wobble=.0, seed=0, shade=None):
    ob = kit.lathe("Turned", outline, mat(key), sides, wobble, seed)
    kit.move(ob, g(*at), turn)
    return paint(ob, key, .18, 14, shade, seed)


def plank(size, at, key, bevel=.006, rough=.004, cuts=1, seed=0, turn=(0, 0, 0)):
    """[size] and [at] are Godot's; [turn] is Blender's, in radians."""
    bevel = min(bevel, min(size) / (cuts + 1) * .7)  # Any wider and it turns inside out.
    ob = kit.block("Plank", (size[0], size[2], size[1]), mat(key), (0, 0, 0), bevel, rough, cuts, seed)
    kit.move(ob, g(*at), turn)
    return paint(ob, key, .26, 8, None, seed)


def cork_float(at, turn, seed=0, size=1.0, key="cork"):
    s = size
    return turned([(0, -.033 * s), (.03 * s, -.033 * s), (.037 * s, -.026 * s), (.038 * s, .026 * s),
            (.03 * s, .034 * s), (0, .034 * s)], key, 12, at, turn, .08, seed)


def ball(at, r, key, seed=0, squash=1.0, sides=14):
    line = [(r * math.sin(math.pi * i / 9), -r * squash * math.cos(math.pi * i / 9)) for i in range(10)]
    return turned(line, key, sides, at, (.3, .2, seed), .03, seed)


# --- nets and rope ---------------------------------------------------------

def bag(contents):
    """A string bag on a hook, its cords bulging round what is in it. The origin
    is the hook."""
    outline = [(.012, -.115), (.075, -.17), (.15, -.25), (.195, -.35), (.2, -.44), (.165, -.53), (.09, -.595), (.015, -.62)]
    line = kit.curve([(r, y, 0) for r, y in outline], 3)

    def at(t, a):
        i = min(len(line) - 1, int(t * (len(line) - 1) + .5))
        r, y = line[i].x, line[i].y
        r *= 1 + .1 * math.sin(a * 3 + y * 9) + .05 * math.sin(a * 5 + 2)
        return g(r * math.cos(a), y - .012 * math.sin(a * 2), r * math.sin(a))
    obs, n, m = [], 11, len(line) - 1
    for i in range(n):
        for way in (-1, 1):
            obs.append(cord([at(k / m, TAU * i / n + way * k / m * 2.2) for k in range(m + 1)],
                    .0052, "net", 4, i))
    for t in (.24,):
        obs.append(cord([at(t, TAU * i / 24) for i in range(25)], .0085, "rope", 5, 3))
    obs.append(turned([(0, -.635), (.02, -.63), (.026, -.615), (.014, -.6), (0, -.6)], "rope", 8))
    # Drawn together, whipped round, and up to the hook in a loop.
    obs.append(turned([(.018, -.135), (.024, -.125), (.02, -.115), (.025, -.105), (.02, -.095), (.016, -.09)], "tar", 10))
    obs.append(cord(kit.curve([g(-.008, -.1, 0), g(-.02, -.05, .004), g(-.012, -.01, 0), g(.006, 0, 0),
            g(.02, -.03, 0), g(.008, -.1, 0)], 4), .0085, "rope", 6, 1))
    if contents == "onions":
        spots = [(-.07, -.5, .04, .07), (.075, -.49, .03, .072), (.0, -.51, -.085, .07), (.01, -.4, .075, .066),
                (-.09, -.385, -.03, .068), (.085, -.37, -.05, .064), (-.01, -.31, -.005, .062)]
        for i, (x, y, z, r) in enumerate(spots):
            skin = [(0, -r * .82), (r * .5, -r * .74), (r * .92, -r * .3), (r, r * .08), (r * .8, r * .5),
                    (r * .36, r * .8), (r * .13, r * 1.05), (r * .09, r * 1.4), (0, r * 1.45)]
            ribs = Vector(kit.hexed(("cf8a3c", "b9683a", "dba257")[i % 3]))
            obs.append(turned(skin, "onion", 14, (x, y, z), (.5 * math.sin(i * 2.3), .6 * math.cos(i * 1.7), i),
                    .06, i, lambda p, _n, c=ribs, q=Vector(g(x, y, z)): tuple(
                            c * (.82 + .24 * math.sin(math.atan2((p - q).y, (p - q).x) * 9)))))
    else:
        obs.append(ball((-.055, -.45, .03), .105, "sea_glass", 1))
        for i, axis in enumerate(("x", "y", "z")):
            obs.append(ring((-.055, -.45, .03), .108, .005, "tar", axis, 18, 4, 1, i))
        obs.append(ball((.085, -.4, .06), .07, "red", 3))
        obs.append(ring((.085, -.4, .06), .071, .009, "cream", "y", 16, 4))
        for i, (x, y, z) in enumerate([(.07, -.53, -.03), (.02, -.53, .09), (-.04, -.33, -.05), (.05, -.31, -.03), (-.02, -.55, -.06)]):
            obs.append(cork_float((x, y, z), (1.2 + i, .5 * i, i * 1.3), i, 1.25))
    return [kit.joined("Bag", obs)]


def wall_net():
    """The same net at a cottage's wall, twice as wide and out in the wind. It only
    ever blows away from the wall."""
    return hung_net(2.2, 5, .06)


def hung_net(metres=1, pegs=3, off=0.0):
    """A net hung up to dry on pegs, sagging between them, corks on its foot. The
    origin is the middle peg; [off] holds it clear of the wall."""
    wide, high = round(24 * metres / 2) * 2, 18

    def at(i, j):
        u, v = i / wide, j / high
        top = -.095 * abs(math.sin(u * math.pi * (pegs - 1))) ** .8
        x = (u - .5) * metres * (1 - .1 / metres * math.sin(v * 2.2))
        drop = (.8 + .12 * math.sin(u * 5.3 + .4) + .05 * math.sin(u * 13)) * v
        z = off + .03 + (.018 + .035 * v) * math.sin(u * TAU * 3.2 * metres + v * 1.4) + .02 * v
        return g(x, top * (1 - v * .45) - drop, z)
    obs = []
    for way in (-1, 1):
        for start in range(-high, wide + high + 1, 2):
            path = [at(start + way * j, j) for j in range(high + 1) if 0 <= start + way * j <= wide]
            if len(path) > 1:
                obs.append(cord(path, .0042, "teal_net", 3, start))
    for edge, r, key in ((0, .011, "rope"), (high, .009, "rope")):
        obs.append(cord([at(i, edge) for i in range(wide + 1)], r, key, 6, edge))
    for side in (0, wide):
        obs.append(cord([at(side, j) for j in range(high + 1)], .007, "rope", 5, side))
    for k in range(wide // 4):
        p = at(2 + k * 4, high)
        obs.append(cork_float((p.x, p.z, -p.y), (.2 * math.sin(k * 3), 1.57 + .3 * math.sin(k * 5), .2), k, 1.05,
                "red" if k % 7 == 4 else "cork"))
    net = kit.joined("Net", [hanging(ob, lambda p: (-1 if off else 1) * max(0, -.06 - p.z)) for ob in obs])
    tall = off + .074
    held = [turned([(0, 0), (.017, 0), (.015, tall - .024), (.021, tall - .019), (.021, tall - .006), (0, tall)], "dark_wood", 8,
            ((i / (pegs - 1) - .5) * metres, .002, 0), (math.pi / 2, 0, 0), .05, i) for i in range(pegs)]
    return [net, kit.joined("Pegs", held)]


def rope_hank():
    """A coil of rope hung on a peg, lashed round its middle. The origin is the
    wall behind the peg."""
    obs = [turned([(0, 0), (.026, 0), (.02, .015), (.018, .085), (.026, .09), (.026, .105), (0, .112)],
            "dark_wood", 10, (0, 0, 0), (math.pi / 2, 0, 0), .05)]
    luck = kit.rng(5)
    for i in range(7):
        w, h, z = luck.uniform(.085, .125), luck.uniform(.36, .46), .028 + .011 * i + luck.uniform(-.003, .003)
        lean = luck.uniform(-.03, .03)
        shape = [(0, .018), (w * .75, -h * .2), (w, -h * .6), (w * .6 + lean, -h * .93), (lean, -h),
                (-w * .6 + lean, -h * .93), (-w, -h * .6), (-w * .75, -h * .2)]
        obs.append(cord(loop([g(x, y, z + .012 * math.sin(x * 40)) for x, y in shape], 4), .0145, "rope", 7, i))
    for k in range(4):
        y = -.13 - .027 * k
        obs.append(cord(loop([g(x, y + .006 * math.sin(k + x * 30), z) for x, z in (
                (.098, .06), (.06, .12), (-.06, .12), (-.098, .06), (-.06, .012), (.06, .012))], 4), .0135, "rope", 7, 20 + k))
    obs.append(cord(kit.curve([g(.06, -.2, .115), g(.1, -.3, .125), (g(.085, -.45, .1)), g(.12, -.58, .06)], 6),
            [.0135] * 17 + [.016, .0135], "rope", 7, 31, True))
    obs.append(turned([(.0145, -.02), (.0165, -.015), (.0165, .015), (.0145, .02)], "red", 8, (.112, -.55, .068), (.35, .3, 0)))
    return [kit.joined("Hank", obs)]


# --- the end of the jetty --------------------------------------------------

def crab_pot():
    """A creel: bent withies over a slatted floor, netted, hung by a bridle. The
    origin is the underside of the arm it hangs from."""
    top = -.87
    half, r = .28, .205

    def arch(a, grow=0.0):
        """Round the pot from one edge of the floor (0) over to the other (1)."""
        legs = .13
        t = a * (2 * legs + math.pi * r)
        if t < legs:
            return (-(r + grow), -legs + t)
        if t > legs + math.pi * r:
            return (r + grow, -(t - legs - math.pi * r))
        b = (t - legs) / r
        return (-(r + grow) * math.cos(b), (r + grow) * math.sin(b))

    def on(x, a, grow=0.0):
        z, y = arch(a, grow)
        return g(x, top + y - .04 + .008 * math.sin(x * 20 + a * 5), z)
    obs = []
    for i, x in enumerate((-half, -.095, .095, half)):
        obs.append(cord([on(x + .008 * math.sin(k * .7 + i), k / 16) for k in range(17)], .0145, "pale_wood", 7, i, True))
    for i, z in enumerate((-.19, -.115, -.04, .04, .115, .19)):
        obs.append(plank((half * 2 + .09, .02, .055), (.005 * (i % 3), top - .182 + .003 * (i % 2), z), "wood", .005, .004, 2, i))
    for i, x in enumerate((-half + .02, half - .02)):
        obs.append(plank((.05, .026, r * 2 + .05), (x, top - .203, 0), "dark_wood", .006, .004, 1, 9 + i))
    for i, a in enumerate((.13, .32, .5, .68, .87)):
        z, y = arch(a, .012)
        obs.append(plank((half * 2 + .07 + .02 * (i % 2), .016, .042), (.006 * math.sin(i * 4), top + y - .04, z),
                "pale_wood" if i % 2 else "wood", .004, .004, 2, 20 + i,
                (-math.atan2(z, max(y, .001)) if y > 0 else -math.copysign(math.pi / 2, z), 0, 0)))
    # The netting, knotted slantwise round it.
    for way in (-1, 1):
        for i in range(-4, 13):
            path = [on(-half + 2 * half * (i + way * k * .5 + (4 if way < 0 else 0)) / 9, k / 16, -.004) for k in range(17)
                    if 0 <= i + way * k * .5 + (4 if way < 0 else 0) <= 9]
            if len(path) > 1:
                obs.append(cord(path, .0036, "teal_net", 3, i))
    # Each end is netted in to a round way in.
    for side in (-1, 1):
        for k in range(15):
            z, y = arch(k / 14)
            a = math.pi * 1.32 - (k / 14) * math.pi * 1.64
            obs.append(cord([g(side * half, top + y - .04, z),
                    g(side * (half - .11), top - .03 + .062 * math.sin(a), .062 * math.cos(a))], .0036, "teal_net", 3, k))
        for grow, x in ((.07, .115), (.13, .06)):
            obs.append(ring((side * (half - x), top - .03, 0), grow, .0075 if grow < .1 else .0036, "rope" if grow < .1 else "teal_net", "x", 14, 5))
        obs.append(cord(kit.curve([g(side * half, top + r - .03, 0), g(side * .15, top + r + .1, .004), g(side * .012, -.475, 0)], 5),
                .0105, "rope", 6, 40 + side, True))
    obs.append(turned([(.012, -.5), (.026, -.485), (.03, -.465), (.024, -.445), (.012, -.435)], "rope", 9, (0, 0, 0), (0, 0, 0), .15))
    # The line up to the arm is a piece of its own, so it can go when the pot is stood down.
    line = cord(kit.curve([g(0, -.46, 0), g(.012, -.32, .004), g(-.008, -.18, .012), g(.012, -.06, .03), g(.03, .012, .04)], 5),
            .0125, "tar", 7, 50)
    return [kit.joined("Pot", obs), kit.joined("Line", [line])]


def crab_lashing():
    """What the creel hangs by: rope turned about the arm, and made fast on top with a
    float. It stays still while the creel swings below it."""
    obs = []
    for i in range(4):
        z = -.05 + .031 * i
        lift = .006 * math.sin(i * 2.4)
        obs.append(cord(loop([g(x, y + .1 + lift, z + .012 * x / .08) for x, y in (
                (.078, .06), (.05, .083), (-.05, .083), (-.078, .06), (-.082, -.055), (-.05, -.086), (.05, -.086), (.082, -.055))], 3),
                .0125, "rope", 7, 60 + i))
    obs.append(cord(kit.curve([g(.03, .185, .04), g(.075, .25, .05), g(.02, .305, .04), g(-.05, .26, .03), g(-.03, .188, .02)], 5),
            .0125, "rope", 7, 70))
    obs.append(turned([(0, -.085), (.03, -.08), (.05, -.045), (.055, 0), (.05, .045), (.03, .08), (0, .085)], "red", 14,
            (-.012, .235, -.012), (.25, 1.25, .5), .04, 3,
            lambda p, _n: tuple(Vector(kit.hexed("f0dfba"))) if abs((p - g(-.012, .235, -.012)).x) < .02 else 1.0))
    return [kit.joined("Pot", obs)]


def creel_arm():
    """The timber the pots hang from, bolted to the jetty's end beam."""
    def band(z, wide, seed):
        obs = []
        for size, at in (((.139, .011, wide), (0, .071, z)), ((.139, .011, wide), (0, -.071, z)),
                ((.011, .15, wide), (.066, 0, z)), ((.011, .15, wide), (-.066, 0, z))):
            obs.append(plank(size, at, "iron", .003, .002, 0, seed))
        for x in (-.035, .035):
            obs.append(turned([(0, .014), (.009, .011), (.013, 0)], "iron", 8, (x, .075, z)))
        return obs
    obs = [plank((.125, .135, 1.01), (0, 0, .34), "wood", .017, .012, 5, 1)]
    obs.append(plank((.112, .25, .3), (0, -.181, .67), "dark_wood", .016, .01, 3, 2))
    # A grown knee, curving from the shoe up under the arm.
    knee = kit.sweep("Knee", kit.curve([g(0, -.27, .6), g(0, -.19, .47), g(0, -.1, .34), g(0, -.05, .2)], 5),
            [.056] * 12 + [.05, .045, .038, .03], mat("wood"), 10, .85, .12, 3)
    obs.append(paint(knee, "wood", .26, 8, None, 3))
    obs += band(.624, .05, 4) + band(.78, .042, 5) + band(-.125, .06, 6)
    return [kit.joined("Arm", obs)]


def bunting_post():
    """A weathered pole with a ring 2.5 m up. The origin is the ground."""
    luck = kit.rng(8)
    path = [g(.012 * math.sin(i * .5), 2.62 * i / 16, .01 * math.cos(i * .7)) for i in range(17)]
    pole = kit.sweep("Pole", path, [(.1 - .036 * i / 16) * (1 + .3 * max(0, 1 - i * .7)) for i in range(17)],
            mat("wood"), 11, 1, .16, 4)
    pale, base, moss = (Vector(kit.hexed(c)) for c in ("a98a68", "7d5a3f", "6f7a3a"))

    def shade(p, n):
        c = base.lerp(pale, min(1, max(0, .35 + p.z * .22 + .5 * noise.noise(Vector((p.x * 14, p.y * 14, p.z * 1.6))))))
        return tuple(c.lerp(moss, max(0, .75 - p.z * 1.5) * min(1, max(0, .5 + noise.noise(p * 7)))) * (.88 + .15 * n.z))
    obs = [paint(pole, "wood", .2, 8, shade, 4)]
    obs.append(turned([(0, 2.6), (.088, 2.6), (.1, 2.612), (.1, 2.632), (.08, 2.655), (.052, 2.672), (.06, 2.7),
            (.055, 2.735), (.03, 2.757), (0, 2.763)], "dark_wood", 14, (0, 0, 0), (0, 0, 0), .05, 2))
    for i in range(4):
        obs.append(ring((.012 * math.sin(8), 2.43 - .024 * i, 0), .08 + luck.uniform(-.002, .003), .0125, "rope", "y", 16, 6, 1, i))
    obs.append(ring((.1, 2.5, 0), .043, .0085, "iron", "z", 16, 7))
    obs.append(ring((.07, 2.54, 0), .02, .007, "iron", "z", 10, 5))
    return [kit.joined("Post", obs)]


def washing_pole():
    """One end of the washing line: 2.4 m, the line made fast 2.2 m up. The origin
    is the ground."""
    pole = kit.sweep("Pole", [g(.014 * math.sin(i * .8), 2.4 * i / 12, .012 * math.cos(i * .6)) for i in range(13)],
            [.086 - .026 * i / 12 for i in range(13)], mat("wood"), 9, 1, .18, 9)
    obs = [paint(pole, "wood", .3, 6, lambda p, _n: .85 + .12 * p.z, 9)]
    obs.append(turned([(0, 2.38), (.066, 2.38), (.07, 2.4), (.045, 2.425), (0, 2.432)], "dark_wood", 9, (0, 0, 0), (0, 0, 0), .08, 4))
    for i in range(3):
        obs.append(ring((0, 2.222 - .023 * i, 0), .07, .0115, "rope", "y", 12, 5, 1, i))
    return [kit.joined("Pole", obs)]


# --- the hearth ------------------------------------------------------------

def hearthstone():
    """Worn flags, bedded in mortar: 1.8 across, 1.18 deep, their tops level."""
    luck, obs = kit.rng(12), []
    tall, gap = .085, .014
    bed = plank((1.77, tall * .8, 1.15), (0, -.012, 0), "mortar", .01, .004, 3, 1)
    obs.append(bed)
    rows = [(-.59, -.22, (.0, .37, .7, 1.0)), (-.22, .2, (0, .28, .63, 1.0)), (.2, .59, (0, .41, .74, 1.0))]
    tones = ["a5805e", "96735a", "b28c66", "8b6c59", "a98762", "9d7a62"]
    for r, (near, far, cuts) in enumerate(rows):
        for i in range(len(cuts) - 1):
            wide, deep = (cuts[i + 1] - cuts[i]) * 1.8 - gap, far - near - gap
            at = (-.9 + (cuts[i] + cuts[i + 1]) * .9, luck.uniform(-.003, .0), (near + far) / 2)
            ob = kit.block("Flag", (wide, deep, tall), mat("flag"), (0, 0, 0), .016, .014, 2, r * 5 + i)
            kit.move(ob, g(*at), (0, 0, luck.uniform(-.008, .008)))
            base = Vector(kit.hexed(tones[(r * 3 + i * 2) % 6]))
            worn = Vector(kit.hexed("c9a57c"))

            def shade(p, n, c=base):
                k = max(0, n.z) * max(0, 1 - abs(p.x) * 1.3) * (.35 + .5 * noise.noise(p * 3))
                return tuple(c.lerp(worn, min(.6, max(0, k))) * (.8 + .24 * max(0, n.z)))
            obs.append(paint(ob, "flag", .3, 7, shade, r * 5 + i))
    return [kit.joined("Hearthstone", obs)]


def chimney_hood():
    """The plastered hood over the hearth: round-shouldered, drawing in as it goes
    up, with a soft lip along the bottom. Written as an .obj for the wall's own
    limewash. The origin is the middle of the box it replaces."""
    half_w, half_d, half_h, back = .905, .5875, .6875, .5875
    around, up, verts, faces = 72, 26, [], []

    def corner(t, w, front, r):
        """Along the front, from the back left round to the back right."""
        side = front + back - r
        run = [side, math.pi / 2 * r, 2 * (w - r), math.pi / 2 * r, side]
        d = t * sum(run)
        if d <= run[0]:
            return -w, back - d
        d -= run[0]
        if d <= run[1]:
            a = d / r
            return -w + r - r * math.cos(a), -front + r - r * math.sin(a)
        d -= run[1]
        if d <= run[2]:
            return -w + r + d, -front
        d -= run[2]
        if d <= run[3]:
            a = d / r
            return w - r + r * math.sin(a), -front + r - r * math.cos(a)
        return w, -front + r + (d - run[3])
    for j in range(up + 1):
        v = j / up
        draw = v ** 1.5
        lip = .045 * math.exp(-((v - .045) / .05) ** 2)
        under = .06 * max(0, 1 - v / .035)
        w = half_w - .2 * draw + lip - under
        front = half_d - .17 * draw + lip - under
        for i in range(around + 1):
            x, z = corner(i / around, w, front, .15)
            verts.append(g(x, -half_h + v * 2 * half_h, z))
    row = around + 1
    for j in range(up):
        for i in range(around):
            a = j * row + i
            faces.append((a, a + 1, a + row + 1, a + row))
    faces.append(tuple(range(around + 1))[::-1])
    ob = kit.thing("ChimneyHood", verts, faces, mat("cream"))
    return [ob]


# --- Nell's shelf and the twins' room --------------------------------------

def frame(w, h, at, lean, turn, key, seed):
    obs, t = [], .024
    m = Matrix.Translation(g(*at)) @ Matrix.Rotation(turn, 4, "Z") @ Matrix.Rotation(-lean, 4, "X")
    for size, p in (((w, t, .022), (0, t / 2, 0)), ((w, t, .022), (0, h - t / 2, 0)),
            ((t, h, .02), (-w / 2 + t / 2, h / 2, 0)), ((t, h, .02), (w / 2 - t / 2, h / 2, 0)),
            ((w - .02, h - .02, .006), (0, h / 2, -.006))):
        ob = kit.block("Frame", (size[0], size[2], size[1]), mat(key), (0, 0, 0), .005 if size[2] > .01 else 0, .003, 1, seed)
        kit.move(ob, g(*p))
        ob.data.transform(m)
        obs.append(paint(ob, key, .26, 18, None, seed))
        seed += 1
    return obs


def whale(at, turn):
    """Whittled out of driftwood, the knife's flats left on it."""
    n = 13
    path = [g(-.12 + .235 * i / (n - 1), .042 + .05 * max(0, (i - 7) / 5) ** 2, 0) for i in range(n)]
    radii = [.012, .034, .043, .046, .046, .044, .04, .034, .027, .02, .014, .01, .008]
    body = kit.sweep("Whale", path, radii, mat("pale_wood"), 11, .92, .12, 3)
    for v in body.data.vertices:  # The belly is flat to stand on, and paler.
        v.co.z = max(v.co.z, .004)
    for p in body.data.polygons:
        p.use_smooth = False
    belly = Vector(kit.hexed("d9b27c"))
    skin = Vector(kit.hexed("9c6a3f"))

    def shade(p, _n):
        return tuple(belly if p.z < .028 else skin)
    obs = [body]
    for side in (-1, 1):
        fluke = kit.sweep("Fluke", kit.curve([g(.108, .088, 0), g(.128, .1, side * .03), g(.15, .098, side * .062)], 4),
                [.012, .016, .018, .019, .018, .016, .012, .008, .003], mat("pale_wood"), 7, .35)
        fin = kit.sweep("Fin", kit.curve([g(-.05, .026, side * .036), g(-.03, .014, side * .062), g(-.008, .008, side * .078)], 3),
                [.012, .015, .016, .015, .012, .008, .003], mat("pale_wood"), 6, .4)
        eye = kit.sweep("Eye", [g(-.088, .044, side * .034), g(-.088, .044, side * .0415)], [.0045, .003], mat("pale_wood"), 6)
        obs += [fluke, fin]
        kit.move(eye, g(*at), (0, 0, turn))
        yield paint(eye, "tar", .1)
    for ob in obs:
        painted = shade
        if ob is not body:
            def painted(_p, _n):
                return tuple(skin)
        # Painted where it was carved, then stood on the shelf.
        paint(ob, "pale_wood", .3, 22, painted, 2)
        kit.move(ob, g(*at), (0, 0, turn))
        yield ob


def scallop(at, turn, size):
    verts, faces, n, m = [], [], 26, 7
    for j in range(m + 1):
        r = j / m
        for i in range(n + 1):
            a = math.radians(-62 + 124 * i / n)
            rib = .5 + .5 * math.cos(i * math.pi)
            out = r * (1 - .045 * (1 - rib) * r) * (1 - .14 * (abs(a) / 1.08) ** 4)
            verts.append(g(math.sin(a) * out, .3 * math.sin(r * math.pi * .86) * (1 - (a / 1.25) ** 2 * .6) + .05 * rib * r, math.cos(a) * out))
    for j in range(m):
        for i in range(n):
            a = j * (n + 1) + i
            faces.append((a, a + 1, a + n + 2, a + n + 1))
    ob = kit.thing("Scallop", verts, faces, mat("shell"))
    ob.modifiers.new("Thick", "SOLIDIFY").thickness = .035
    kit.apply(ob)
    kit.tidy(ob)
    pale, pink = Vector(kit.hexed("fbe6d0")), Vector(kit.hexed("e88f78"))

    def shade(p, _n):
        r = math.hypot(p.x, p.y)
        return tuple(pale.lerp(pink, .5 + .5 * math.sin(r * 17)) * (.75 + .3 * r))
    paint(ob, "shell", .12, 4, shade)
    return kit.move(ob, g(*at), (.12, 0, turn), size)


def whelk(at, turn, size):
    path, radii = [], []
    for i in range(46):
        t = i / 45
        a, r = t * TAU * 3.4, .34 * (1 - t) ** 1.25
        path.append(g(-.45 + 1.15 * t ** .8, r * math.cos(a), r * math.sin(a)))
        radii.append(max(.02, .3 * (1 - t) ** 1.1))
    ob = kit.sweep("Whelk", path, radii, mat("whelk"), 9)
    paint(ob, "whelk", .2, 4, lambda p, _n: tuple(Vector(kit.hexed("e9bd8a")).lerp(Vector(kit.hexed("a55f3c")), .5 + .5 * math.sin(p.x * 26))))
    return kit.move(ob, g(at[0], at[1] + .52 * size, at[2]), (0, .2, turn), size)


def bottle(at, key, seed=0):
    obs = [turned([(0, .002), (.036, 0), (.042, .008), (.043, .1), (.041, .125), (.03, .148), (.0165, .163), (.0145, .19),
            (.0145, .205), (.019, .207), (.019, .216), (.013, .218)], key, 16, at, (0, 0, 0), .015, seed,
            lambda p, _n: .62 + .75 * max(0, math.sin(p.z * 16 + .3)) * (1.35 if p.x > at[0] + .02 else .8))]
    obs.append(turned([(.012, .21), (.013, .235), (.01, .241), (0, .242)], "cork", 9, at, (0, 0, .4), .1))
    obs.append(ring((at[0], at[1] + .176, at[2]), .0165, .003, "rope", "y", 12, 4))
    return obs


def pocket_watch(at, turn):
    obs = [turned([(0, 0), (.022, .001), (.031, .005), (.034, .01), (.031, .015), (.027, .016), (.0265, .0135), (0, .0135)], "brass", 22,
            at, (0, 0, turn), 0, 0, lambda p, n: tuple(Vector(kit.hexed("f3e6c4"))) if n.z > .95 and math.hypot(p.x - at[0], p.y + at[2]) < .0268 else 1.0)]
    y = at[1] + .0142
    for a, long in ((turn + .6, .021), (turn + 2.4, .015)):
        obs.append(cord([g(at[0], y, at[2]), g(at[0] + long * math.cos(a), y, at[2] - long * math.sin(a))], .0012, "tar", 4))
    c, s = math.cos(turn), math.sin(turn)
    obs.append(ball((at[0] + .037 * c, at[1] + .009, at[2] - .037 * s), .006, "brass", 0, 1, 8))
    x, z = at[0] + .049 * c, at[2] - .049 * s
    obs.append(ring((x, at[1] + .005, z), .009, .0022, "brass", "y", 10, 4))
    chain = kit.curve([g(x, .004, z), g(x + .035, .004, z + .02), g(x + .06, .004, z - .012), g(x + .1, .004, z + .01)], 5)
    for i, p in enumerate(chain[1:]):
        obs.append(ring((p.x, .0045, -p.y), .0048, .0017, "brass", "y" if i % 2 else "z", 7, 4))
    return obs


def keepsakes():
    """What stands on Nell's shelf. The two pictures are laid in by the scene."""
    obs = frame(.15, .19, (-.28, 0, -.06), .175, .17, "wood", 1) + frame(.18, .16, (-.1, 0, -.1), .175, -.26, "dark_wood", 11)
    obs += bottle((.245, 0, -.07), "glass") + list(whale((.03, 0, .1), .5))
    obs += [scallop((.115, .012, -.035), .4, .062), whelk((.185, 0, .085), 2.4, .05)]
    obs += pocket_watch((-.2, 0, .12), .5)
    return [kit.joined("Keepsakes", obs)]


def half_read_book():
    """Left face down to keep the place, with the reading glasses beside it."""
    obs = []
    leather, gilt = Vector(kit.hexed("8a3b2a")), Vector(kit.hexed("d6a24a"))

    def sheet(lift, wide, deep, thick, key, n=12):
        """Tented over the spine, sagging to the table on both sides."""
        verts, faces = [], []
        for side in (1, 0):
            for i in range(-n, n + 1):
                t = i / n
                y = lift + .03 * (1 - abs(t)) ** 1.6 + .004 * math.cos(t * 9) - (0 if side else thick)
                for z in (-deep / 2, -deep / 4, 0, deep / 4, deep / 2):
                    verts.append(g(t * wide, y + .0018 * math.sin(z * 60 + t * 3), z))
        row, half = 5, (2 * n + 1) * 5
        for i in range(2 * n):
            for k in range(row - 1):
                a = i * row + k
                faces += [(a, a + 1, a + row + 1, a + row), (half + a, half + a + row, half + a + row + 1, half + a + 1)]
            for k in (0, row - 1):
                a = i * row + k
                faces.append((a, a + row, half + a + row, half + a))
        for i in (0, 2 * n):
            for k in range(row - 1):
                a = i * row + k
                faces.append((a, a + 1, half + a + 1, half + a))
        return kit.thing("Sheet", verts, faces, mat(key))
    cover = sheet(.018, .128, .19, .004, "leather")

    def tooled(p, _n):
        x, z = abs(p.x), abs(p.y)
        edge = min(.128 - x, .095 - z)
        line = abs(edge - .013) < .004 or (x < .016 and (abs(z - .045) < .006 or abs(z - .012) < .003))
        return tuple(gilt if line else leather * (.8 + 1.2 * max(0, .02 - x) / .02 * .4))
    for _i in (1,):
        cover.modifiers.new("Fine", "SUBSURF").levels = 1
    kit.apply(cover)
    kit.tidy(cover)
    obs.append(paint(cover, "leather", .2, 24, tooled))
    for i in range(3):
        pages = sheet(.0135 - .0042 * i, .119 - .0015 * i, .178, .0035, "paper", 8)
        obs.append(paint(pages, "paper", .1, 40, lambda _p, _n, k=i: .8 + .08 * k))
    obs.append(cord(kit.curve([g(.01, .044, .09), g(.012, .03, .104), g(.02, .006, .118), g(.012, .003, .14)], 4), .004, "red", 4, 0, True, .3))
    for x, z in ((.185, .03), (.235, .043)):
        obs.append(ring((x, .006, z), .0215, .0022, "brass", "y", 20, 5))
    obs.append(cord(kit.curve([g(.205, .007, .034), g(.21, .012, .036), g(.215, .007, .038)], 3), .002, "brass", 5))
    obs.append(cord(kit.curve([g(.164, .006, .024), g(.166, .008, -.02), g(.175, .005, -.066), g(.182, .003, -.074)], 4), .0017, "brass", 5))
    obs.append(cord(kit.curve([g(.256, .006, .05), g(.258, .008, .004), g(.248, .005, -.04), g(.242, .003, -.049)], 4), .0017, "brass", 5))
    return [kit.joined("Book", obs)]


def cards():
    """A game broken off: the deck, and five cards round it. Their faces are the
    twins' own drawings (tools/props/originals/twins_cards.png)."""
    art = kit.picture("Cards", os.path.join(HERE, "originals", "twins_cards.png"), .85)
    w, d = .064, .092
    obs = []

    def card(at, turn, cell, lift, curl, thick=.0014):
        verts, faces, n, m = [], [], 6, 8
        for side in (1, 0):
            for j in range(m + 1):
                for i in range(n + 1):
                    u, v = i / n - .5, j / m - .5
                    cut = .1 if abs(u) == .5 and abs(v) == .5 else 0
                    y = lift + curl * (4 * v * v + 1.5 * u * u) + (thick if side else 0)
                    verts.append(g(u * w * (1 - cut), y, v * d * (1 - cut * .7)))
        row, half = n + 1, (n + 1) * (m + 1)
        for j in range(m):
            for i in range(n):
                a = j * row + i
                faces += [(a, a + 1, a + row + 1, a + row), (half + a, half + a + row, half + a + row + 1, half + a + 1)]
        rim = [i for i in range(n)] + [j * row + n for j in range(m)] + [m * row + n - i for i in range(n)] + [(m - j) * row for j in range(m)]
        for a, b in zip(rim, rim[1:] + rim[:1]):
            faces.append((a, b, half + b, half + a))
        ob = kit.thing("Card", verts, faces, art)
        kit.wrap(ob, lambda co, mid: ((cell % 4 + min(.985, max(.015, co.x / w + .5))) / 4,
                1 - (cell // 4 + min(.985, max(.015, -co.y / d + .5))) / 2))
        kit.paint(ob, .1, 20)
        kit.move(ob, g(*at), (0, 0, turn))
        return ob
    for i in range(7):
        obs.append(card((.002 * math.sin(i * 3), 0, .002 * math.cos(i * 2)), .035 * math.sin(i * 5), 7, .0042 * i, 0, .0036))
    for at, turn, cell, curl in (((.12, 0, .04), .7, 0, .003), ((.15, 0, -.06), .05, 1, .004), ((-.12, 0, .08), -.6, 2, .003),
            ((-.08, 0, -.1), -1.2, 7, .004), ((.02, 0, .14), -1.9, 3, .0025)):
        obs.append(card(at, turn, cell, .0006, curl))
    return [kit.joined("Cards", obs)]


def ship_in_bottle():
    """Lying along X on its cradle, the cork to the right."""
    obs = []
    y = .092
    for i, x in enumerate((-.075, .07)):
        obs.append(plank((.024, .034, .115), (x, .017, 0), "dark_wood", .006, .003, 2, i))
        for z in (-.045, .045):
            obs.append(turned([(0, .03), (.011, .034), (.013, .046), (.007, .054), (0, .056)], "dark_wood", 8, (x, 0, z)))
    obs.append(plank((.17, .014, .02), (0, .012, 0), "dark_wood", .004, .002, 2, 5))
    # A sea of painted putty, and the ship riding over it.
    sea = kit.block("Sea", (.215, .094, .022), mat("putty"), (0, 0, 0), .008, 0, 7)
    for v in sea.data.vertices:
        if v.co.z > 0:
            v.co.z += .006 * math.sin(v.co.x * 75) * math.cos(v.co.y * 45) + .003
        v.co.y *= 1 - .45 * (abs(v.co.x) / .108) ** 4
        if v.co.z < 0:
            v.co.y *= .72
    kit.tidy(sea)
    kit.move(sea, g(-.012, y - .032, 0))
    foam = Vector(kit.hexed("d6eee4"))
    blue = Vector(kit.hexed("2f8496"))
    obs.append(paint(sea, "putty", .25, 30, lambda p, _n: tuple(blue.lerp(foam, min(1, max(0, (p.z - y + .019) * 110))))))
    n = 11
    hull = kit.sweep("Hull", [g(-.068 + .118 * i / (n - 1), y - .013 + .012 * ((i - 5) / 5) ** 2, 0) for i in range(n)],
            [.006, .013, .0165, .018, .0185, .0185, .018, .016, .012, .007, .002], mat("wood"), 12, .8)
    deck = y - .008
    for v in hull.data.vertices:
        i = (v.co.x + .068) / .118 * 10
        v.co.z = min(v.co.z, deck + .009 * ((i - 5) / 5) ** 2)
    stripe = Vector(kit.hexed("d5402c"))
    timber = Vector(kit.hexed("8f5630"))
    obs.append(paint(hull, "wood", .2, 40, lambda p, _n: tuple(stripe if deck - .009 < p.z < deck - .003 else timber)))
    for x, tall in ((-.03, .053), (.012, .06)):
        obs.append(cord([g(x, deck, 0), g(x - .003, deck + tall, 0)], [.0021, .0013], "dark_wood", 5))
        for k, (low, high, half) in enumerate(((.007, .029, .021), (.032, .05, .015))):
            verts = [g(x + .003 + .009 * math.sin(v * math.pi) * (1 - u * u * .4), deck + low + (high - low) * v,
                    u * half * (1 - .2 * v)) for v in (0, .25, .5, .75, 1) for u in (-1, -.5, 0, .5, 1)]
            sail = kit.thing("Sail", verts, [(j * 5 + i, j * 5 + i + 1, j * 5 + i + 6, j * 5 + i + 5) for j in range(4) for i in range(4)], mat("sail"))
            sail.modifiers.new("Thick", "SOLIDIFY").thickness = .0012
            kit.apply(sail)
            obs.append(paint(sail, "sail", .12, 60, lambda p, _n, r=k: tuple(Vector(kit.hexed("d9503a" if r else "f4e8cc")))))
            obs.append(cord([g(x + .002, deck + high, -half * .85), g(x + .002, deck + high, half * .85)], .0011, "dark_wood", 4))
    obs.append(cord([g(.046, deck + .006, 0), g(.07, deck + .018, 0)], [.0016, .0008], "dark_wood", 5))
    for a, b in (((.068, .017), (.01, .058)), ((.01, .058), (-.033, .051)), ((-.033, .051), (-.066, .01))):
        obs.append(cord([g(a[0], deck + a[1], 0), g(b[0], deck + b[1], 0)], .0006, "tar", 3))
    flag = plank((.014, .007, .001), (.017, deck + .0625, 0), "red", 0, .001, 1)
    obs.append(flag)
    cork = turned([(0, 0), (.015, 0), (.018, .034), (.015, .038), (0, .038)], "cork", 12, (.196, y, 0), (0, math.pi / 2, 0), .06)
    obs.append(cork)
    for i in range(3):
        obs.append(ring((.156 + .005 * i, y, 0), .0245, .003, "rope", "x", 16, 5, 1, i))
    inside = kit.joined("Ship", obs)
    glass = kit.lathe("Bottle", [(0, -.138), (.02, -.134), (.05, -.139), (.06, -.13), (.063, -.11), (.063, .075), (.057, .1), (.04, .125),
            (.0255, .14), (.0215, .155), (.021, .185), (.026, .188), (.026, .2), (.02, .203)],
            kit.coat("ClearGlass", (.8, .9, .85), .1), 28, .012, 2)
    kit.move(glass, g(0, y, 0), (0, math.pi / 2, 0))
    kit.paint(glass, 0)
    return [inside, glass]


def ink_jar():
    """Ink, and two quills standing in it."""
    obs = [turned([(0, 0), (.04, 0), (.047, .006), (.049, .03), (.044, .052), (.03, .066), (.021, .073), (.02, .084), (.026, .087), (.026, .095),
            (.017, .097), (.015, .085), (0, .083)], "ink", 18, (0, 0, 0), (0, 0, 0), .02, 1,
            lambda p, n: .5 if n.z > .9 and p.z > .07 else .7 + .7 * max(0, math.sin(p.z * 70 + .3)))]
    obs.append(turned([(.0485, .012), (.0505, .016), (.0505, .032), (.048, .036)], "cream", 18))
    for k, (lean, spin, tone) in enumerate(((.3, .4, "eef2f2"), (.36, 2.7, "d99a5a"))):
        way = Vector((math.cos(spin) * math.sin(lean), math.sin(spin) * math.sin(lean), math.cos(lean)))
        bend = Vector((math.cos(spin), math.sin(spin), -.3))
        spine = [Vector((0, 0, .06)) + way * (.2 * t) + bend * (.035 * t * t) for t in [i / 10 for i in range(11)]]
        obs.append(cord(spine, [.0026 - .0018 * i / 10 for i in range(11)], "cream", 5, k, True))
        side = way.cross(Vector((0, 0, 1))).normalized()
        verts, faces = [], []
        for i in range(3, 11):
            t = (i - 3) / 7
            wide = .019 * math.sin(math.pi * (.12 + .8 * t)) ** .7
            nick = .004 * math.sin(i * 2.6)
            up = way * .012
            verts += [spine[i] - side * wide + up + way * nick, spine[i], spine[i] + side * wide * .8 + up]
        for i in range(7):
            faces += [(i * 3, i * 3 + 1, i * 3 + 4, i * 3 + 3), (i * 3 + 1, i * 3 + 2, i * 3 + 5, i * 3 + 4)]
        vane = kit.thing("Vane", verts, faces, mat("feather"))
        vane.modifiers.new("Thick", "SOLIDIFY").thickness = .0016
        kit.apply(vane)
        kit.tidy(vane)
        colour = Vector(kit.hexed(tone))
        obs.append(paint(vane, "feather", .2, 40, lambda p, _n, c=colour: tuple(c * (.78 + .3 * math.sin(p.z * 160) ** 2))))
    return [kit.joined("InkJar", obs)]


# --- the quay --------------------------------------------------------------

def draped(name, across, along, at, thick, key, shade, seed=0):
    """A cloth: [at] takes how far across and along it (0 to 1) and answers a place."""
    verts = [at(i / across, j / along) for j in range(along + 1) for i in range(across + 1)]
    row = across + 1
    ob = kit.thing(name, verts, [(j * row + i, j * row + i + 1, (j + 1) * row + i + 1, (j + 1) * row + i)
            for j in range(along) for i in range(across)], mat(key))
    ob.modifiers.new("Thick", "SOLIDIFY").thickness = thick
    kit.apply(ob)
    kit.tidy(ob)
    return paint(ob, key, .1, 9, shade, seed)


def bread_table():
    """A board on two trestles, 2 m by 0.78, its top 0.78 m up, with a linen cloth
    thrown over it and a sack of flour underneath. The front is -Z, the origin the
    ground."""
    obs, luck = [], kit.rng(21)
    for i, (z, deep) in enumerate(((-.262, .25), (.002, .27), (.265, .248))):
        obs.append(plank((2 + luck.uniform(-.03, .03), .05, deep), (luck.uniform(-.01, .01), .747, z), "wood", .011, .009, 5, i))
    for x in (-.72, .72):
        obs.append(plank((.085, .07, .7), (x, .69, 0), "dark_wood", .012, .006, 3, 5))
        for z in (-1, 1):
            for dx in (-.03, .03):  # Two boards to a leg, splayed.
                leg = kit.sweep("Leg", [g(x + dx, .7, z * .1), g(x + dx * 1.6, .36, z * .2), g(x + dx * 2.2, 0, z * .31)],
                        [.026, .028, .027], mat("wood"), 8, .8, .14, 7)
                obs.append(paint(leg, "wood", .3, 9, lambda p, _n: .62 + .6 * min(1, p.z * 2.4), 7))
        obs.append(plank((.03, .06, .47), (x, .25, 0), "dark_wood", .008, .005, 2, 9))
    obs.append(plank((1.5, .055, .035), (0, .285, 0), "dark_wood", .009, .007, 4, 11))
    # The cloth: over the back a little, across the top, and well down the front.
    back, top, front, wide = .13, .82, .24, 1.52
    whole = back + top + front
    cream, teal, red = (Vector(kit.hexed(c)) for c in ("efe0bf", "3f8f8c", "c4503a"))

    def cloth(u, v):
        x, d = (u - .5) * wide, v * whole
        fold = math.sin(x * 11 + 1.2) * .6 + math.sin(x * 23 + .5) * .4
        if d < back:
            hang, z, y = back - d, .41, .7815 - (back - d)
        elif d < back + top:
            hang, z, y = 0, .41 - (d - back), .7815
        else:
            hang, z, y = d - back - top, -.41, .7815 - (d - back - top)
        out = (.012 + hang * .16) * (1 if z < 0 else -1)
        skew = .03 * math.sin(x * 2.1 + .6) * hang / front
        soft = .006 * max(0, 1 - hang / .02) if hang else .006 * max(0, 1 - (.41 - abs(z)) / .02)
        return g(x + .02 * fold * hang, y - soft + skew, z - out - fold * hang * .1)

    def woven(p, n):
        c = cream
        low = front if p.y > 0 else back
        drop = (.7815 - p.z) / (1 - .03 * math.sin(p.x * 2.1 + .6) / front)
        hem = low - drop
        if drop > .012:
            c = teal if .04 < hem < .075 else red if .09 < hem < .102 else cream
        end = wide / 2 - abs(p.x)
        if .045 < end < .085:
            c = teal
        return tuple(c * (.84 + .18 * max(0, n.z) + .1 * abs(n.y)))
    obs.append(hanging(draped("Cloth", 40, 60, cloth, .004, "linen", woven, 3), lambda p: min(0, p.z - .772)))
    # Flour, slumped against the back trestle.
    sack = kit.lathe("Sack", [(0, 0), (.12, 0), (.165, .03), (.178, .1), (.172, .19), (.15, .27), (.1, .325), (.045, .352),
            (.035, .366), (.06, .4), (.072, .425), (.05, .42), (0, .39)], mat("linen"), 22, .16, 4)
    for v in sack.data.vertices:
        a = math.atan2(v.co.y, v.co.x)
        v.co += Vector((math.cos(a), math.sin(a), 0)) * .006 * math.sin(a * 9 + v.co.z * 14) * (1 if v.co.z > .2 else .4)
        v.co.x += .1 * max(0, v.co.z - .1) ** 1.3
    kit.move(sack, g(.3, 0, -.1), (0, 0, .7), 1.12)
    flour = Vector(kit.hexed("b48a58"))
    obs.append(paint(sack, "linen", .2, 12, lambda p, n: tuple(flour * (.7 + .3 * min(1, p.z * 4) + .1 * n.z)), 6))
    obs.append(ring((.334, .4, -.128), .048, .01, "rope", "y", 16, 6))
    return [kit.joined("Table", obs)]


def fish_tray():
    """One of the stall's fish boxes: pale scrubbed slats, painted sides, a rope
    handle at each end and wet weed in the corners. The origin is the middle of the
    floor, 0.045 thick; the fish lie 0.0225 up."""
    obs, luck = [], kit.rng(33)
    wide, deep = .835, .68
    for i in range(6):
        z = -deep / 2 + .02 + (deep - .04) * (i + .5) / 6
        obs.append(plank((wide - .03, .024, .1), (0, .009 + luck.uniform(-.002, .001), z), "scrubbed", .005, .003, 2, i))
    for x in (-.27, .27):
        obs.append(plank((.05, .02, deep - .03), (x, -.012, 0), "wood", .004, .003, 2, 8))
    bare = Vector(kit.hexed("b58a5c"))

    def worn(base):
        c = Vector(kit.hexed(base))

        def shade(p, n):
            rub = max(0, noise.noise(p * 13)) * 1.1 + (.75 if p.z > .092 else 0) * (.6 + noise.noise(p * 21))
            return tuple(c.lerp(bare, min(1, max(0, rub - .18))) * (.84 + .2 * n.z))
        return shade
    for z in (-deep / 2 + .014, deep / 2 - .014):
        for j, (y, tall) in enumerate(((.012, .056), (.0735, .062))):
            ob = kit.block("Side", (wide, .026, tall), mat("sea_paint"), (0, 0, 0), .005, .004, 3, j + (3 if z > 0 else 0))
            kit.move(ob, g(0, y, z))
            obs.append(paint(ob, "sea_paint", .22, 10, worn("4f918f" if j else "47837f"), j))
    for x in (-wide / 2 + .013, wide / 2 - .013):
        ob = kit.block("End", (.024, deep - .05, .108), mat("sea_paint"), (0, 0, 0), .005, .004, 3, 9)
        kit.move(ob, g(x, .044, 0))
        obs.append(paint(ob, "sea_paint", .22, 10, worn("4a8b89"), 5))
        for z in (-1, 1):
            obs.append(plank((.03, .085, .03), (x * .955, .055, z * (deep / 2 - .042)), "wood", .005, .003, 1, 12))
    for z in (-1, 1):
        face = z * (deep / 2)
        obs.append(cord(kit.curve([g(-.09, .078, face - z * .004), g(-.088, .062, face + z * .012), g(-.05, .036, face + z * .016),
                g(0, .028, face + z * .017), g(.05, .036, face + z * .016), g(.088, .062, face + z * .012), g(.09, .078, face - z * .004)], 4),
                .0085, "rope", 7, 4))
        for x in (-.09, .09):
            obs.append(ball((x, .08, face + z * .003), .014, "rope", 2, 1, 8))
        for x in (-.37, .37):
            for y in (.025, .085):
                obs.append(turned([(0, .004), (.006, .003), (.008, 0)], "iron", 7, (x, y, face), (math.pi / 2 * z, 0, 0)))
    # Bladderwrack, left on from keeping them wet.
    weeds = [Vector(kit.hexed(c)) for c in ("5d6b2c", "7a7a32", "465a2f")]
    k = 0
    for cx, cz, way in ((-.36, .27, -.6), (.35, .27, 3.8), (-.36, -.26, .5), (.36, -.25, 2.6), (.02, .29, 3.2)):
        for i in range(4):
            a, long = way + luck.uniform(-.55, .55), luck.uniform(.1, .2)
            path = [g(cx + long * t * math.cos(a + t * .7 * math.sin(k)), .026 + .008 * math.sin(t * 7 + k) + .004 * i,
                    cz - long * t * math.sin(a + t * .7 * math.sin(k))) for t in [j / 6 for j in range(7)]]
            path = [g(max(-.385, min(.385, p.x)), p.z, max(-.305, min(.305, -p.y))) for p in path]
            if any((b - c).length < 1e-4 for b, c in zip(path, path[1:])):
                continue
            ob = kit.sweep("Weed", path, [.006, .012, .015, .012, .016, .013, .004], mat("weed"), 6, .35, 0, k)
            obs.append(paint(ob, "weed", .3, 30, lambda _p, n, c=weeds[k % 3]: tuple(c * (.75 + .35 * n.z)), k))
            obs.append(ball((path[4].x, path[4].z + .003, -path[4].y), .009, "weed", k, 1, 7))
            k += 1
    return [kit.joined("Tray", obs)]


def menders_frame():
    """The mender's rack: a pole across two posts, a net hung along it with a patch
    half mended. The right-hand end of the pole is left free to hang things on. The
    origin is 1.02 m over the ground."""
    obs, floor, bar_y, bar_z = [], -1.02, .23, .08
    bark = [Vector(kit.hexed(c)) for c in ("7d5a3f", "a98a68")]

    def weathered(p, n):
        k = min(1, max(0, .45 + .8 * noise.noise(Vector((p.x * 3, p.y * 14, p.z * 3)))))
        return tuple(bark[0].lerp(bark[1], k) * (.85 + .2 * n.z))
    bar = kit.sweep("Bar", [g(-1.24 + 2.48 * i / 14, bar_y + .014 * math.sin(i * .6), bar_z + .008 * math.cos(i * .9)) for i in range(15)],
            [.05 - .009 * i / 14 for i in range(15)], mat("wood"), 11, 1, .2, 3)
    obs.append(paint(bar, "wood", .24, 9, weathered, 3))
    for x in (-.93, .93):
        post = kit.sweep("Post", [g(x + .01 * math.sin(i), floor + 1.35 * i / 9, bar_z - .085 + .006 * math.cos(i)) for i in range(10)],
                [.058, .053, .05, .049, .048, .047, .046, .045, .045, .038], mat("wood"), 11, 1, .2, 5)
        obs.append(paint(post, "wood", .24, 9, weathered, 5))
        obs.append(plank((.11, .075, .46), (x, floor + .037, .03), "dark_wood", .014, .01, 3, 4))
        for z, up in ((.21, .2), (-.15, .2)):
            obs.append(paint(kit.sweep("Brace", [g(x, floor + .05, z), g(x, floor + up + .12, bar_z - .085 + (.03 if z > 0 else -.03))],
                    [.024, .021], mat("wood"), 8, 1, .1, 6), "wood", .24, 9, weathered, 6))
        # Lashed where they cross.
        for i in range(5):
            y, lean = bar_y - .036 + .018 * i, .03 * (1 if i % 2 else -1)
            obs.append(cord(loop([g(x + a, y + lean * a / .06 * .5, bar_z + b) for a, b in (
                    (.06, .03), (0, .058), (-.06, .03), (-.066, -.08), (0, -.142), (.066, -.08))], 3), .0095, "rope", 6, i))
    stiff = len(obs)  # Everything from here on is loose below the head rope.
    # The net, hung in swags from the pole.
    across, high, half = 34, 20, .82

    def at(i, j):
        u, v = i / across, j / high
        x = (u - .5) * 2 * half * (1 - .16 * v * v)
        swag = .05 * abs(math.sin(u * math.pi * 6)) ** .8
        belly = .82 + .13 * math.sin(math.pi * u) + .03 * math.sin(u * 17)
        z = bar_z + .055 + (.02 + .05 * v) * math.sin(u * TAU * 2.6 + v * 1.7) + .03 * v
        return g(x, bar_y - .055 - swag * (1 - v * .7) - belly * v, z)

    def mending(i, j):
        u, v = i / across, j / high
        return ((u - .24) / .15) ** 2 + ((v - .5) / .24) ** 2 < 1
    for way in (-1, 1):
        for start in range(-high, across + high + 1, 2):
            run, kind = [], None
            for j in range(high + 1):
                i = start + way * j
                if not 0 <= i <= across:
                    continue
                now = mending(i, j)
                if kind is not None and now != kind and len(run) > 0:
                    run.append(at(i, j))
                    if len(run) > 1:
                        obs.append(cord(run, .0062 if kind else .005, "rust_twine" if kind else "teal_net", 3, start))
                    run = []
                run.append(at(i, j))
                kind = now
            if len(run) > 1:
                obs.append(cord(run, .0062 if kind else .005, "rust_twine" if kind else "teal_net", 3, start))
    obs.append(cord([at(i, 0) for i in range(across + 1)], .013, "rope", 7, 1))
    obs.append(cord([at(i, high) for i in range(across + 1)], .011, "rope", 6, 2))
    for side in (0, across):
        obs.append(cord([at(side, j) for j in range(high + 1)], .008, "rope", 5, side))
    for k in range(7):
        x = (k / 6 - .5) * 2 * half * .985
        for d in (-.012, .012):
            obs.append(cord(loop([g(x + d + .004 * math.sin(a * 3), bar_y - .012 + .066 * math.sin(a) - (.02 if math.sin(a) < -.5 else 0), bar_z + .057 * math.cos(a))
                    for a in [TAU * i / 8 for i in range(8)]], 2), .0075, "rope", 5, k))
    # The loop the bag of floats hangs from, at the free end.
    for d in (-.01, .01):
        obs.append(cord(loop([g(1.18 + d, bar_y + .008 + .054 * math.sin(a), bar_z + .007 + .05 * math.cos(a))
                for a in [TAU * i / 8 for i in range(8)]], 2), .0075, "rope", 5, 9))
    # Painted floats on the head rope, corks along the foot.
    cream = Vector(kit.hexed("f0dfba"))
    tones = ("c8432f", "e0a84a", "2f8a86", "c8432f", "2f8a86", "e0a84a")
    for k in range(6):
        p = at(round((k + .5) * across / 6), 0)
        at_y, c = p.z - .062, Vector(kit.hexed(tones[k]))
        r = .052 + .005 * math.sin(k * 5)
        obs.append(turned([(0, -.072), (.02, -.07), (r * .78, -.05), (r * .97, -.025), (r, -.016), (r, .016), (r * .97, .025), (r * .78, .05), (.02, .07), (0, .072)],
                "red", 18, (p.x, at_y, -p.y + .012), (.12 * math.sin(k * 4), .16 * math.sin(k * 2.3), k), .03, k,
                lambda q, _n, y=at_y, c=c: tuple(cream if abs(q.z - y) < .0205 else c)))
        obs.append(ring((p.x, at_y + .078, -p.y + .012), .013, .005, "rope", "z", 10, 5))
    for k in range(8):
        p = at(2 + round(k * (across - 4) / 7), high)
        obs.append(cork_float((p.x, p.z, -p.y), (.2 * math.sin(k * 3), 1.57 + .3 * math.sin(k * 5), .2), k, 1.05))
    # The netting needle, left hanging from the last knot.
    p = at(9, 14)
    obs.append(cord(kit.curve([p, p + g(.012, -.06, .02), p + g(-.004, -.13, .025), p + g(.004, -.2, .03)], 4), .004, "rust_twine", 4))
    needle = kit.sweep("Needle", [p + g(.004, -.18, .03), p + g(.006, -.2, .03), p + g(.01, -.3, .032), p + g(.013, -.35, .033), p + g(.014, -.375, .033)],
            [.012, .02, .021, .015, .003], mat("pale_wood"), 8, .35)
    obs.append(paint(needle, "pale_wood", .2, 20))
    obs.append(cord([p + g(.007, -.215 - .014 * i, .03 + (.011 if i % 2 else -.007)) for i in range(6)], .006, "rust_twine", 4))
    slack = bar_y - .105  # Where the net leaves its head rope.
    return [kit.joined("Rack", obs[:stiff] + [hanging(ob, lambda p: max(0, slack - p.z)) for ob in obs[stiff:]])]


def broad_fern():
    """A fern for scattering over the island: arching fronds round a crown of young
    ones, 1 m tall with its foot at 0. Drawn by shaders/island_leaf.gdshader."""
    luck, obs = kit.rng(17), []
    old, fresh, rib, gold = (Vector(kit.hexed(c)) for c in ("40632f", "87a147", "aeac60", "b59f49"))
    plan = [(i * 2.39996, .78 + .3 * luck.random(), 1.0 + .3 * luck.random(), 1) for i in range(10)]
    plan += [(i * 2.39996 + 1, .98 + .1 * luck.random(), .42 + .12 * luck.random(), 0) for i in range(4)]
    for k, (a, tall, reach, grown) in enumerate(plan):
        out, side = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
        bow = luck.uniform(-.14, .14)
        droop = luck.uniform(.45, .7) if grown else .12

        def on(t):
            """Up out of the crown, over, and down to the tip."""
            rise = tall * (1.75 * t - (1 + droop) * t * t * .82)
            return out * (reach * t ** 1.15 + .02) + side * bow * t * t + Vector((0, 0, max(.03 * t, rise)))
        verts, faces, tones = [], [], []
        pairs = 11 if grown else 7
        steps = pairs + 1
        for i in range(steps + 1):
            t = i / steps
            w = .013 * (1 - t) + .002
            verts += [on(t) - side * w, on(t) + side * w]
            tones += [rib.lerp(old, .3 * (1 - t))] * 2
            if i:
                n = len(verts)
                faces.append((n - 4, n - 3, n - 1, n - 2))
        lift = Vector((0, 0, 1))
        for i in range(pairs):
            t = .13 + .85 * i / (pairs - 1) * .98
            base = on(t)
            ahead = (on(min(1, t + .03)) - on(t - .03)).normalized()
            up = side.cross(ahead)
            up = up if up.dot(lift) > 0 else -up
            long = (.36 if grown else .2) * math.sin(math.pi * min(1, .16 + t * .86)) ** .75 + .035
            wide = long * .2 + .012
            for s in (-1, 1):
                way = (side * s * (1 - .35 * t) + ahead * (.42 + .55 * t)).normalized()
                cross = way.cross(up).normalized()
                n = len(verts)
                sag = -.16 * long
                tip = base + way * long + up * sag * 1.5
                mid = base + way * long * .45 + up * .035 * long
                verts += [base, mid - cross * wide - up * .02, mid + up * .012, mid + cross * wide - up * .02, tip]
                leaf = old.lerp(fresh, min(1, max(0, .15 + .7 * t + luck.uniform(-.12, .12) + (.25 if not grown else 0))))
                if luck.random() < .06:
                    leaf = leaf.lerp(gold, .6)
                tones += [leaf * .55, leaf * .85, leaf * 1.12, leaf * .85, leaf * 1.18]
                faces += [(n, n + 1, n + 2), (n, n + 2, n + 3), (n + 1, n + 4, n + 2), (n + 2, n + 4, n + 3)]
        me = bpy.data.meshes.new("Frond")
        me.from_pydata([tuple(v) for v in verts], [], faces)
        me.materials.append(kit.coat("Leaf", tuple(old), .85))
        ob = bpy.data.objects.new("Frond", me)
        bpy.context.scene.collection.objects.link(ob)
        layer = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        for i, c in enumerate(tones):
            shade = .55 + .5 * min(1, math.hypot(verts[i].x, verts[i].y) * 1.4 + verts[i].z * .3)
            layer.data[i].color = (*(c * shade), 1)
        for p in me.polygons:
            p.use_smooth = True
        obs.append(ob)
    return [kit.joined("Fern", obs)]


def hanging(ob, far):
    """Writes how far below what holds it each corner hangs, in metres, for the wind
    in shaders/painted_prop.gdshader: [far] takes a corner's place. Below nothing
    only blows outwards. Joining keeps it."""
    deep = ob.data.uv_layers["Deep"].data
    for corner in ob.data.loops:
        deep[corner.index].uv.y = far(ob.data.vertices[corner.vertex_index].co)
    return ob


THINGS = {
    "net_bag_onions": lambda: bag("onions"), "net_bag_floats": lambda: bag("floats"), "hung_net": hung_net,
    "rope_hank": rope_hank, "crab_pot": crab_pot, "creel_arm": creel_arm, "bunting_post": bunting_post, "washing_pole": washing_pole,
    "hearthstone": hearthstone, "chimney_hood": chimney_hood, "keepsakes": keepsakes, "half_read_book": half_read_book,
    "playing_cards": cards, "ship_in_bottle": ship_in_bottle, "ink_jar": ink_jar,
    "bread_table": bread_table, "fish_tray": fish_tray, "menders_frame": menders_frame, "broad_fern": broad_fern, "wall_net": wall_net, "crab_lashing": crab_lashing,
}
# How far to look for what shades a corner, in metres.
REACH = {"crab_pot": .12, "creel_arm": .2, "bunting_post": .15, "washing_pole": .12, "hearthstone": .12, "hung_net": .04, "wall_net": .04,
        "bread_table": .2, "fish_tray": .08, "menders_frame": .06}
os.makedirs(OUT, exist_ok=True)
for name in ONLY or THINGS:
    kit.clear()
    kit.own_space.parts = 0
    made = THINGS[name]()
    path = os.path.abspath(os.path.join(OUT, name))
    if name == "chimney_hood":
        bpy.ops.wm.obj_export(filepath=path + ".obj", export_materials=False, export_uv=False)
    else:
        if name != "broad_fern":
            kit.shade_corners(REACH.get(name, .05), .7)
        kit.save(path + ".glb")
    print("MADE", name, sum(len(p.vertices) - 2 for ob in made for p in ob.data.polygons), "triangles")
