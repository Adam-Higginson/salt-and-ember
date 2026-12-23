"""Builds the bundle of heather you smoke the bees with (#907): a fistful of stems bound
with twine, flowers at the top. Run it again with:

    "C:/Program Files/Blender Foundation/Blender 4.4/blender.exe" -b \
        --python tools/props/bee_props.py -- assets/placeholder/households

Then let Godot import the .glb file it writes. It stands on its cut ends.
"""
import math
import os
import sys

from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit

OUT = sys.argv[sys.argv.index("--") + 1]
STEM, LEAF = kit.hexed("7a5236"), kit.hexed("6f7f45")
BLOOM = [kit.hexed(c) for c in ("c76bb0", "a955a6", "e08cc0")]
CHAR, ASH = kit.hexed("4a3630"), [kit.hexed(c) for c in ("3a2c2c", "5a464a", "7d5a68")]
TWINE = kit.hexed("e2c58a")
TALL, WAIST = .34, .13


def bundle(name="heather_bundle", burnt=False):
    """The bundle, or with `burnt` what's left of one: short, black and bare at the top."""
    kit.clear()
    rng = kit.rng(907)
    stem, leaf, twine = kit.coat("Wood", CHAR if burnt else STEM), kit.coat("Leaf", CHAR if burnt else LEAF), kit.coat("Rope", TWINE)
    blooms = [kit.coat("Bloom%d" % i, c) for i, c in enumerate(ASH if burnt else BLOOM)]
    bits = []
    for i in range(24):
        a, r = i * 2.4, math.sqrt((i + .5) / 24)
        way = Vector((math.cos(a), math.sin(a), 0))
        tall = (TALL * .72 if burnt else TALL) * rng.uniform(.8, 1.05) * (1.05 - .18 * r)
        foot, waist = way * r * .04 + Vector((0, 0, rng.uniform(0, .02))), way * r * .024 + Vector((0, 0, WAIST))
        top = way * r * .095 + Vector((rng.uniform(-.01, .01), rng.uniform(-.01, .01), tall))
        line = kit.curve([foot, waist, waist.lerp(top, .5) + way * r * .012, top], 3)
        ob = kit.sweep("Stem", line, [.0045] * len(line), stem, 5)
        kit.paint(ob, .2, seed=i)
        bits.append(ob)
        # Bells crowd the top half of each stem, smaller towards its tip.
        for k in range(3 if burnt else 7):
            u = k / 6
            at = waist.lerp(top, .42 + .6 * u) + Vector((math.cos(k * 2.4 + i), math.sin(k * 2.4 + i), 0)) * .011 * (1.2 - u)
            size = .0135 * (1.15 - .55 * u) * rng.uniform(.85, 1.2)
            bell = kit.lathe("Bell", [(0, -1), (.75, -.6), (1, 0), (.7, .7), (0, 1)], leaf if k == 0 else blooms[(i + k) % 3], 6)
            kit.paint(bell, .2, 9, lambda p, n: .8 + .35 * max(0, n.z), i * 9 + k)
            bell.matrix_basis = Matrix.Translation(at) @ Matrix.Scale(size, 4)
            bits.append(bell)
    for k in range(4):
        z = WAIST - .013 + k * .009
        ring = [Vector((math.cos(t) * .031, math.sin(t) * .031, z + .004 * math.sin(t))) for t in [math.tau * j / 14 for j in range(15)]]
        ob = kit.sweep("Twine", ring, [.0048] * 15, twine, 6)
        kit.paint(ob, .2, 30, seed=k)
        bits.append(ob)
    tail = kit.sweep("Twine", kit.curve([(.03, 0, WAIST), (.055, .012, WAIST - .02), (.05, .02, WAIST - .07)], 4), [.004] * 9, twine, 5)
    kit.paint(tail, .2, 30)
    bits.append(tail)
    kit.shade_corners(.05, .5)
    kit.joined("Heather", bits)
    kit.save(f"{OUT}/{name}.glb")
    print("WROTE", name)


bundle()
bundle("heather_burnt", True)
