"""Builds what lies about the crab's beach (#906): Jo's crate, split at one corner with
its spice spilling out, and the crab's midden of shells and bones. Run it again with:

    "C:/Program Files/Blender Foundation/Blender 4.4/blender.exe" -b \
        --python tools/props/crab_beach_props.py -- assets/placeholder/home_props

Then let Godot import the .glb files it writes. +Y in Blender is the back, -Y the
way it faces.
"""
import math
import os
import sys

from mathutils import Matrix, Vector, noise

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit

OUT = sys.argv[sys.argv.index("--") + 1]
WOOD, FRESH, DARK = kit.hexed("b07a45"), kit.hexed("e2b777"), kit.hexed("5a3a28")
PAPER, STRAW, SPICE = kit.hexed("d9563c"), kit.hexed("e6c566"), kit.hexed("e8842c")
SHELL, PINK, BONE = kit.hexed("f0dcc6"), kit.hexed("d98f86"), kit.hexed("e9e2cc")
WIDE, DEEP, TALL = 1.0, .72, .66


def plank(size, at, coat, seed, turn=(0, 0, 0)):
    ob = kit.block("Plank", size, coat, (0, 0, 0), .014, .008, 2, seed)
    kit.paint(ob, .26, 5, lambda p, n: .84 + .2 * abs(math.sin(p.z * 21 + p.x * 3 + seed)), seed)
    ob.matrix_basis = Matrix.Translation(at) @ Matrix.Rotation(turn[2], 4, "Z") \
            @ Matrix.Rotation(turn[1], 4, "Y") @ Matrix.Rotation(turn[0], 4, "X")
    return ob


def packet(at, turn, coat, seed):
    ob = kit.block("Packet", (.2, .13, .09), coat, (0, 0, 0), .02, .008, 1, seed)
    kit.paint(ob, .18, 12, seed=seed)
    ob.matrix_basis = Matrix.Translation(at) @ Matrix.Rotation(turn, 4, "Z") @ Matrix.Rotation(turn * .4, 4, "X")
    return ob


def crate():
    kit.clear()
    wood, fresh = kit.coat("Wood", WOOD), kit.coat("WoodFresh", FRESH)
    dark, paper = kit.coat("Iron", DARK, .6, .3), kit.coat("Paper", PAPER)
    straw, spice = kit.coat("Straw", STRAW), kit.coat("Spice", SPICE)
    bits = []
    # It leans: one end has settled into the shingle.
    for k in range(3):
        z = .12 + k * .21
        for side in (-1, 1):
            # The front right corner has burst: its boards stand off, or have gone.
            burst = side < 0 and k > 0
            wide = WIDE * (.62 if burst else 1)
            bits.append(plank((wide, .035, .19), (-(WIDE - wide) / 2, side * DEEP / 2, z), wood, k * 2 + side))
        bits.append(plank((.035, DEEP, .19), (-WIDE / 2, 0, z), wood, 11 + k))
        if k != 1:
            bits.append(plank((.035, DEEP * (.6 if k else 1), .19), (WIDE / 2, DEEP * (.2 if k else 0), z), wood, 17 + k))
    for x in (-1, 1):
        for y in (-1, 1):
            lean = (0, .32, -.3) if x > 0 and y < 0 else (0, 0, 0)
            bits.append(plank((.075, .075, TALL + .06), (x * (WIDE / 2 - .045), y * (DEEP / 2 - .045), TALL / 2), wood, 23 + x + 2 * y, lean))
    # Sprung boards, pale where they broke.
    bits.append(plank((.52, .03, .18), (.52, -.62, .06), fresh, 31, (.12, .1, .5)))
    bits.append(plank((.34, .03, .17), (.3, -.47, .3), fresh, 33, (.5, .25, -.35)))
    # The lid, slid half off the back.
    for k in range(3):
        bits.append(plank((WIDE * 1.02, .22, .035), (-.06 + k * .03, .12 + k * .23, TALL + .05 - k * .055), wood, 41 + k, (-.24, .03, .06)))
    bits.append(plank((.07, .7, .04), (-.38, .34, TALL + .06), wood, 47, (-.24, .03, .06)))
    for x in (-1, 1):
        for z in (.12, .54):
            for y in (-1, 1):
                nail = kit.lathe("Nail", [(0, .012), (.017, .008), (.017, 0)], dark, 8)
                kit.paint(nail, .1)
                kit.move(nail, (x * (WIDE / 2 - .05), y * (DEEP / 2 + .02), z), (-y * math.pi / 2, 0, 0))
                if x < 0:
                    bits.append(nail)
    # Straw, spilling out through the split.
    heap = kit.balls("Straw", [(Vector((-.1, 0, .22)), .3), (Vector((.18, -.05, .2)), .26), (Vector((.42, -.3, .08)), .17),
            (Vector((.58, -.48, .03)), .11), (Vector((-.3, .05, .24)), .24)], straw, .045, 3)
    kit.paint(heap, .5, 26, lambda p, n: .6 + .5 * abs(math.sin(p.x * 60 + noise.noise(p * 9) * 9)))
    bits.append(heap)
    for i in range(34):
        a, r = i * 2.4, .08 + .42 * ((i * .618) % 1)
        foot = Vector((.3 + math.cos(a) * r, -.2 + math.sin(a) * r * .8, .18 * max(0, 1 - r * 1.6) + .015))
        way = Vector((math.cos(a * 1.7), math.sin(a * 1.7), .25 * math.sin(i))) * .11
        s = kit.sweep("Straw", [foot - way, foot + Vector((0, 0, .02)), foot + way], .006, straw, 4)
        kit.paint(s, .3, 20, seed=i)
        bits.append(s)
    for i, (at, turn) in enumerate([((-.22, -.02, .5), .3), ((.06, .1, .47), -.5), ((.1, -.16, .42), 1.1), ((.52, -.36, .2), .8)]):
        bits.append(packet(at, turn, paper, i))
    # One has burst: a fan of orange on the stones.
    spots = []
    for k in range(26):
        a, r = -1.0 + 1.5 * ((k * .618) % 1), .55 * math.sqrt((k + 1) / 26)
        spots.append((Vector((.6 + math.cos(a) * r, -.5 + math.sin(a) * r, 0)), .1 * (1.15 - r)))
    fan = kit.balls("Spice", spots, spice, .022, 2)
    for v in fan.data.vertices:
        v.co.z = max(-.02, v.co.z) * .75 + .002
    kit.paint(fan, .3, 14)
    bits.append(fan)
    kit.shade_corners(.3, .6)
    kit.joined("Crate", bits)
    kit.save(f"{OUT}/split_crate.glb")
    print("WROTE split_crate")


def clam(at, size, turn, coat, seed, up=1):
    rings, ribs = 5, 14
    verts, faces = [], []
    for j in range(rings + 1):
        r = j / rings
        for i in range(ribs + 1):
            a = -1.15 + 2.3 * i / ribs
            ridge = 1 + .05 * math.cos(i * math.pi) * r
            verts.append((math.sin(a) * r * ridge, math.cos(a) * r * ridge, .42 * math.sin(r * math.pi * .55) * up * (1 - .4 * abs(a) / 1.15)))
    n = ribs + 1
    for j in range(rings):
        for i in range(ribs):
            faces.append((j * n + i, j * n + i + 1, (j + 1) * n + i + 1, (j + 1) * n + i))
    # A back to it, so it's seen from both sides.
    m = len(verts)
    verts += [(x, y, z - .05) for x, y, z in verts]
    faces += [tuple(m + v for v in reversed(f)) for f in faces]
    ob = kit.thing("Shell", verts, faces, coat)
    kit.paint(ob, .16, 5, lambda p, q: .72 + .4 * abs(math.sin(p.length * 16)), seed)
    ob.matrix_basis = Matrix.Translation(at) @ Matrix.Rotation(turn, 4, "Z") @ Matrix.Rotation(.3 * math.sin(seed * 3), 4, "X") @ Matrix.Scale(size, 4)
    return ob


def midden():
    """What it has eaten: cockles, a crab claw it grew out of, a fish's bones."""
    kit.clear()
    shell, pink, bone = kit.coat("Shell", SHELL), kit.coat("ShellPink", PINK), kit.coat("Bone", BONE)
    bits = []
    for i in range(30):
        # Most in one heap, the rest strayed from it.
        a, r = i * 2.4, (.03 + .3 * math.sqrt(i / 20) if i < 20 else .42 + .4 * ((i * .618) % 1))
        high = .17 * max(0, 1 - (r / .36) ** 2)
        bits.append(clam(Vector((math.cos(a) * r, math.sin(a) * r * .75, .02 + high)), .085 + .05 * ((i * .618) % 1), a * 1.7,
                pink if i % 3 == 0 else shell, i, 1 if i % 4 else -1))
    spine = kit.curve([(.25, -.42, .03), (.5, -.36, .05), (.76, -.42, .03)], 6)
    back = kit.sweep("Bone", spine, [.016 - .0006 * i for i in range(len(spine))], bone, 6)
    kit.paint(back, .1)
    bits.append(back)
    for i, at in enumerate(spine[2:-2]):
        long = .12 * math.sin(math.pi * (i + 2) / len(spine)) + .02
        rib = kit.sweep("Rib", [at + Vector((-.02, long, .01)), at, at + Vector((-.02, -long, .01))], .006, bone, 5)
        kit.paint(rib, .1)
        bits.append(rib)
    head = kit.balls("Head", [(Vector((.2, -.43, .04)), .05), (Vector((.13, -.44, .035)), .032)], bone, .012, 3)
    kit.paint(head, .15, 20)
    bits.append(head)
    kit.shade_corners(.15, .6)
    kit.joined("Midden", bits)
    kit.save(f"{OUT}/crab_midden.glb")
    print("WROTE crab_midden")


def pebbles(name, seed, count, long):
    """A clump the tide has left: big ones at the heart, small ones round them."""
    kit.clear()
    rng = kit.rng(seed)
    coats = [kit.coat("Pebble%d" % i, kit.hexed(c)) for i, c in enumerate(("b9aebf", "a99db4", "cbbfc4", "9c96aa"))]
    bits, laid = [], []
    for i in range(count):
        size = .15 * (1 - .75 * (i / count) ** .6) * rng.uniform(.85, 1.15)
        for _ in range(60):
            a, r = rng.uniform(0, math.tau), rng.random() ** .7 * (.12 + .5 * i / count)
            at = Vector((math.cos(a) * r * long, math.sin(a) * r, 0))
            if all((at - q).length > (size + s) * .8 for q, s in laid):
                break
        laid.append((at, size))
        outline = [(math.cos(t) * 1.0, math.sin(t) * .62) for t in (-1.57, -.9, -.35, .1, .5, .9, 1.25, 1.57)]
        ob = kit.lathe("Pebble", outline, coats[i % 4], 12, .22, seed + i * 3)
        kit.paint(ob, .16, 3, lambda p, n: .8 + .3 * max(0, n.z), seed + i)
        ob.matrix_basis = Matrix.Translation(at + Vector((0, 0, size * .28))) @ Matrix.Rotation(rng.uniform(0, 6.3), 4, "Z") \
                @ Matrix.Rotation(rng.uniform(-.2, .2), 4, "X") @ Matrix.Diagonal((size * 1.15, size * .85, size, 1))
        bits.append(ob)
    kit.shade_corners(.12, .5)
    kit.joined(name, bits)
    kit.save(f"{OUT}/{name.lower()}.glb")
    print("WROTE", name)


crate()
midden()
pebbles("Pebbles_Clump", 3, 13, 1.1)
pebbles("Pebbles_Drift", 8, 17, 2.4)
