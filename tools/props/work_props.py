"""What the islanders work with (#885): the gardeners' watering can, Sol's mallet, the brooms, Kit's
netting needle, Ada's brush and her bench of tiles, and the post Len is cutting.

    blender -b --factory-startup -P tools/props/work_props.py -- assets/placeholder/households [NAME ...]

In metres. Blender's +Y is the way the thing points (Godot's -Z).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402
from mathutils import Vector  # noqa: E402

OUT = sys.argv[sys.argv.index("--") + 1]


def can():
    """A fat little can in chipped teal, carried by a hoop over the top."""
    kit.clear()
    teal = kit.coat("Tin", kit.hexed("3f8f8a"), .6)
    iron = kit.coat("Iron", kit.hexed("4a4440"), .6)
    brass = kit.coat("Brass", kit.hexed("c98f3c"), .45)
    body = kit.lathe("Body", [(0, .004), (.098, .004), (.104, 0), (.108, .008), (.104, .016), (.112, .05), (.108, .10), (.098, .15), (.092, .175),
            (.097, .180), (.097, .187), (.090, .190), (.084, .184), (.086, .15), (.095, .09), (0, .085)], teal, 36, .025, 3)
    # Half a lid over the front, so it doesn't slop.
    lip = [(math.cos(a) * .090, math.sin(a) * .090, .186) for a in [math.pi * i / 16 for i in range(17)]]
    lid = kit.thing("Lid", lip + [(x, y, .180) for x, y, _z in lip], [tuple(range(17)), tuple(range(33, 16, -1))]
            + [(i, i + 17, i + 18, i + 1) for i in range(16)] + [(16, 33, 17, 0)], teal, False)
    path = kit.curve([(0, .095, .045), (0, .165, .075), (0, .225, .150), (0, .285, .235), (0, .315, .262)], 7)
    spout = kit.sweep("Spout", path, [.030 - .017 * i / (len(path) - 1) for i in range(len(path))], teal, 16)
    way = (path[-1] - path[-2]).normalized()
    rose = kit.sweep("Rose", [path[-1] - way * .006, path[-1] + way * .022, path[-1] + way * .034, path[-1] + way * .040],
            [.014, .036, .040, .030], brass, 20)
    brace = kit.sweep("Brace", [(0, .088, .170), (0, .236, .172)], .0055, iron, 8)
    # Level where the hand goes, so it sits across the palm.
    hoop = kit.curve([(0, .094, .165), (0, .098, .235), (0, .066, .300), (0, .040, .310), (0, 0, .312), (0, -.040, .310),
            (0, -.066, .300), (0, -.098, .235), (0, -.094, .165)], 6)
    handle = kit.sweep("Handle", hoop, .0065, iron, 10)
    grip = kit.sweep("GripWood", [(0, y, .3115) for y in (-.052, -.046, -.02, .02, .046, .052)], [.0085, .0118, .0128, .0128, .0118, .0085],
            kit.coat("Wood", kit.hexed("9a6a3f")), 14)
    parts = [kit.paint(o, .16, 14, None, i) for i, o in enumerate((body, lid, spout, rose, brace, handle, grip))]
    kit.joined("WateringCan", parts)
    kit.shade_corners(.08, .65)
    kit.save(os.path.join(OUT, "watering_can.glb"))


def mallet():
    """Sol's: a barrel of a head on an ash shaft, lying the way he left it."""
    kit.clear()
    dark, ash = kit.coat("Wood", kit.hexed("7a4b2c")), kit.coat("WoodPale", kit.hexed("c39a63"))
    iron = kit.coat("Iron", kit.hexed("4a4440"), .6)
    head = kit.lathe("Head", [(0, -.075), (.038, -.075), (.043, -.070), (.046, -.03), (.047, 0), (.046, .03), (.043, .070), (.038, .075), (0, .075)], dark, 26, .05, 5)
    bands = [kit.lathe("Band", [(.0445, z - .008), (.0485, z - .008), (.0485, z + .008), (.0445, z + .008), (.0445, z - .008)], iron, 26) for z in (-.047, .047)]
    for ob in (head, *bands):
        kit.move(ob, (0, .30, .049), (0, math.pi / 2, 0))
    path = [(0, y, .049) for y in (-.02, -.014, .03, .10, .20, .345, .352)]
    shaft = kit.sweep("Shaft", path, [.0125, .0165, .0150, .0138, .0135, .0135, .011], ash, 16, 1.0, .04, 2)
    kit.joined("Mallet", [kit.paint(o, .2, 16, None, i) for i, o in enumerate((head, *bands, shaft))])
    kit.shade_corners(.06, .6)
    kit.save(os.path.join(OUT, "mallet.glb"))


def broom():
    """A birch besom, standing on its twigs: the shaft goes up from them."""
    kit.clear()
    r = kit.rng(7)
    ash, twig = kit.coat("WoodPale", kit.hexed("b98f58")), kit.coat("Twig", kit.hexed("8a5a30"))
    tie = kit.coat("Tie", kit.hexed("3f8f8a"))
    shaft = kit.sweep("Shaft", [(0, 0, z) for z in (.24, .30, .55, .80, 1.05, 1.30, 1.40, 1.41)],
            [.012, .0145, .0140, .0140, .0140, .0140, .0135, .008], ash, 14, 1.0, .05, 3)
    parts = [shaft]
    for i in range(46):
        a, out = i * 2.4, math.sqrt((i + .5) / 46)
        x, y = math.cos(a) * out, math.sin(a) * out
        foot = (x * (.105 + r.uniform(-.012, .02)), y * .060, r.uniform(0, .022))
        path = kit.curve([(x * .024, y * .024, .40), (x * .030, y * .028, .27), (x * .062, y * .042, .13), foot], 4)
        parts.append(kit.sweep("Twig", path, [.0062 - .0030 * k / (len(path) - 1) for k in range(len(path))], twig, 6))
    for z in (.30, .345):
        parts.append(kit.lathe("Tie", [(.030, z - .010), (.037, z - .008), (.039, z), (.037, z + .008), (.030, z + .010)], tie, 20))
    kit.joined("Broom", [kit.paint(o, .22, 16, None, i) for i, o in enumerate(parts)])
    kit.shade_corners(.05, .6)
    kit.save(os.path.join(OUT, "broom.glb"))


def needle():
    """A flat netting needle wound with twine, its point the way it goes."""
    kit.clear()
    wood, twine = kit.coat("WoodPale", kit.hexed("d2a765")), kit.coat("Twine", kit.hexed("d8683c"))
    blade = kit.sweep("Blade", [(0, y, .006) for y in (-.105, -.100, -.05, .05, .10, .135, .155, .160)],
            [.009, .0125, .0130, .0130, .0125, .0085, .003, .001], wood, 14, .45)
    wound = kit.sweep("Wound", [(0, y, .006) for y in (.012, .018, .05, .082, .088)], [.0125, .0165, .0175, .0165, .0125], twine, 14, .6)
    kit.joined("NettingNeedle", [kit.paint(o, .2, 30, None, i) for i, o in enumerate((blade, wound))])
    kit.save(os.path.join(OUT, "netting_needle.glb"))


def brush():
    kit.clear()
    wood, tin = kit.coat("Wood", kit.hexed("b5532f")), kit.coat("Tin", kit.hexed("c9b06a"), .5)
    hair, wet = kit.coat("Hair", kit.hexed("7b4a2a")), kit.coat("Wet", kit.hexed("2f8f94"), .5)
    parts = [kit.sweep("Handle", [(0, y, .012) for y in (-.13, -.125, -.08, -.02, .03, .06)], [.003, .006, .0085, .0100, .0085, .0075], wood, 14),
            kit.sweep("Ferrule", [(0, y, .012) for y in (.055, .056, .086, .087)], [.007, .0092, .0098, .007], tin, 16),
            kit.sweep("Hair", [(0, y, .012) for y in (.084, .10, .118)], [.0092, .0112, .0095], hair, 14),
            kit.sweep("Wet", [(0, y, .012) for y in (.114, .124, .136, .144)], [.0100, .0098, .006, .001], wet, 14)]
    kit.joined("PaintBrush", [kit.paint(o, .16, 30, None, i) for i, o in enumerate(parts)])
    kit.save(os.path.join(OUT, "paint_brush.glb"))


def tile_bench():
    """A narrow trestle with supper-table tiles drying on it, a pot of glaze at the right hand. Its
    near edge is a rounded rail, to steady a hand on. Whoever works at it stands on the -Y side."""
    kit.clear()
    wood, pale = kit.coat("Wood", kit.hexed("8a5c36")), kit.coat("WoodPale", kit.hexed("b98a55"))
    white, blue = kit.coat("Glaze", kit.hexed("efe6d0"), .35), kit.coat("Blue", kit.hexed("2f8f94"), .4)
    red, clay = kit.coat("Red", kit.hexed("d8583a"), .4), kit.coat("Clay", kit.hexed("b9683f"))
    parts = [kit.block("Board", (1.05, .19, .035), pale, (0, y, .8325), .008, .003, 2, i) for i, y in enumerate((-.10, .10))]
    parts.append(kit.sweep("Rail", [(x, -.215, .835) for x in (-.525, -.52, -.2, .2, .52, .525)], [.011, .0145, .0145, .0145, .0145, .011], wood, 14))
    for x in (-.40, .40):
        parts.append(kit.block("Top", (.06, .38, .05), wood, (x, 0, .79), .008, .003, 1, 4))
        for y in (-1, 1):
            parts.append(kit.sweep("Leg", [(x, y * .11, .80), (x, y * .23, 0)], [.022, .019], wood, 8))
        parts.append(kit.sweep("Rung", [(x, -.18, .24), (x, .18, .24)], [.012, .012], wood, 8))
    parts.append(kit.sweep("Stretcher", [(-.40, 0, .24), (.40, 0, .24)], [.014, .014], wood, 8))
    for i, (x, y, turn) in enumerate(((-.02, -.08, .05), (-.30, -.05, -.12), (-.28, .11, .08), (-.03, .12, -.04), (.20, .12, .1))):
        tile = kit.block("Tile", (.15, .15, .014), white, (0, 0, .007), .004)
        motif = [tile]
        if i:
            coat = blue if i % 2 else red
            for k in range(4):
                a = math.pi / 2 * k + math.pi / 4
                way, over = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
                rim = [(d, w) for d, w in ((.008, .002), (.022, .010), (.040, .011), (.052, .006), (.057, 0), (.052, -.006), (.040, -.011), (.022, -.010), (.008, -.002))]
                petal = kit.thing("Petal", [tuple(way * d + over * w + Vector((0, 0, .0152))) for d, w in rim], [tuple(range(8, -1, -1))], coat, False)
                motif.append(petal)
            motif.append(kit.lathe("Eye", [(0, .0145), (.009, .0145), (.007, .017), (0, .0175)], red if coat is blue else blue, 14))
        for ob in motif:
            kit.move(ob, (x, y, .850), (0, 0, turn))
        parts += motif
    pot = [kit.lathe("Pot", [(0, 0), (.040, 0), (.050, .02), (.052, .05), (.045, .068), (.049, .076), (.043, .078), (.040, .06), (0, .058)], clay, 24, .03, 2),
            kit.lathe("Paint", [(0, .061), (.041, .061)], blue, 24)]
    for ob in pot:
        kit.move(ob, (.24, -.07, .850))
    parts += pot
    kit.joined("TileBench", [kit.paint(o, .16, 12, None, i) for i, o in enumerate(parts)])
    kit.shade_corners(.10, .6)
    kit.save(os.path.join(OUT, "tile_bench.glb"))


def post():
    """A peeled larch post, one end squared off, lying along Y."""
    kit.clear()
    pale, cut = kit.coat("WoodPale", kit.hexed("c08f56")), kit.coat("Cut", kit.hexed("e3c48c"))
    pole = kit.sweep("Pole", [(0, y, .034) for y in (-.80, -.795, -.4, 0, .4, .70)], [.030, .034, .034, .033, .032, .031], pale, 16, 1.0, .08, 5)
    ends = [kit.sweep("End", [(0, -.803, .034), (0, -.796, .034)], [.028, .030], cut, 16), kit.block("Tenon", (.036, .11, .036), cut, (0, .75, .034), .003)]
    kit.joined("Post", [kit.paint(o, .2, 10, None, i) for i, o in enumerate((pole, *ends))])
    kit.save(os.path.join(OUT, "post.glb"))


made = {"watering_can": can, "mallet": mallet, "broom": broom, "netting_needle": needle, "paint_brush": brush,
        "tile_bench": tile_bench, "post": post}
for name in sys.argv[sys.argv.index("--") + 2:] or made:
    made[name]()
