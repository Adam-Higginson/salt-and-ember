"""What the islanders work with (#885): the gardeners' watering can and Sol's mallet.

    blender -b --factory-startup -P tools/props/work_props.py -- assets/placeholder/households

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


can()
mallet()
