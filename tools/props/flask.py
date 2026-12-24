"""Nell's flask, for the last of the hot chocolate (#950): a stoneware bottle by whoever
made the mugs, in a leather jacket stitched up one side, with a cork on a cord.

    blender -b --factory-startup -P tools/props/flask.py -- assets/placeholder/night

It stands on its foot, 20 cm tall. The cork is an object of its own, so it can come out.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402
from mathutils import Vector  # noqa: E402

OUT = sys.argv[sys.argv.index("--") + 1]


def pictured(name, picture, rough):
    return kit.picture(name, os.path.join(os.path.abspath(OUT), "paint", picture + ".webp"), rough)


kit.clear()
glaze = pictured("FlaskGlaze", "mug", .42)
hide = kit.coat("Hide", kit.hexed("a3562a"), .8)
trim = kit.coat("Hide2", kit.hexed("6b3318"), .85)
thread = kit.coat("Rope", kit.hexed("ecd3a0"), .95)
brass = kit.coat("Brass", kit.hexed("d9a441"), .45, .3)
cork = kit.coat("Wood", kit.hexed("c99a5e"), .95)

body = kit.lathe("Body", [(0, .003), (.030, .002), (.037, 0), (.041, .006), (.0425, .03), (.0425, .09), (.0405, .112),
        (.034, .130), (.0262, .142), (.0235, .152), (.0232, .160), (.0262, .164), (.0275, .169), (.0262, .174), (.0225, .1755),
        (.0195, .173), (.0185, .160), (.0185, .150), (0, .149)], glaze, 40, .02, 2)
# The plain cream glaze above the fishes, darker clay at the lip.
kit.wrap(body, lambda p, c: (kit.around(p, c), .70 + .26 * p.z / .1755))

# The jacket stops short of the shoulder and is thicker than you'd think.
jacket = kit.lathe("Jacket", [(.040, .001), (.0455, .003), (.0468, .012), (.0466, .05), (.0470, .085), (.0462, .099), (.0445, .102), (.0420, .101)],
        hide, 40, .025, 4)
bands = [kit.lathe("Band", [(.0462, z - h), (.0492, z - h * .8), (.0497, z), (.0492, z + h * .8), (.0462, z + h)], trim, 40, .02, 6 + i)
        for i, (z, h) in enumerate(((.012, .0075), (.090, .0075)))]
# Laced up the side away from the palm.
stitches = []
for i in range(7):
    z = .026 + i * .0088
    for way in (-1, 1):
        a = [math.radians(d) for d in (-9 * way, 0, 9 * way)]
        stitches.append(kit.sweep("Stitch", [(.0476 * math.cos(q), .0476 * math.sin(q), z + k) for q, k in zip(a, (-.003, 0, .003))],
                .0011, thread, 6))
buckle = kit.lathe("Stud", [(0, .0035), (.0045, .003), (.0062, .001), (.0062, 0)], brass, 16)
kit.move(buckle, at=(0, -.0490, .090), turn=(math.pi / 2, 0, 0))
ring = kit.sweep("Collar", [(.0245 * math.cos(math.tau * i / 28), .0245 * math.sin(math.tau * i / 28), .1545 + .0012 * math.sin(i)) for i in range(30)],
        .0021, thread, 7)
parts = [kit.paint(body, .08, 22, lambda p, _n: (.86, .62, .42) if p.z > .166 else 1.0)]
parts += [kit.paint(o, .22, 30, seed=3) for o in [jacket] + bands]
parts += [kit.paint(o, .1, 40) for o in stitches + [buckle, ring]]
kit.joined("Flask", parts)

stopper = kit.lathe("Stopper", [(0, .158), (.0165, .158), (.0190, .176), (.0215, .181), (.0225, .188), (.0215, .196), (.018, .1995), (0, .2)], cork, 24, .05, 9)
tie = kit.sweep("Tie", [(.0222 * math.cos(math.tau * i / 22), .0222 * math.sin(math.tau * i / 22), .187) for i in range(24)], .0017, thread, 6)
kit.joined("Cork", [kit.paint(stopper, .3, 60, seed=5), kit.paint(tie, .1, 40)])
kit.shade_corners(.03, .5)
kit.save(os.path.join(OUT, "flask.glb"))
