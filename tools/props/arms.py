"""Vale's sword and torch, each with the gloved fist that holds it (#834).

    blender -b --factory-startup -P tools/props/arms.py -- assets/placeholder/night

Vale's hands are one flat piece with no fingers, so they can't close on
anything. Whatever Vale holds brings its own closed glove, which takes the place
of the hand at the cuff. Each prop's origin is the middle of its grip, with the
handle upright; the forearm comes in from behind (Blender -Y, Godot +Z). The fist
in fist.glb is a right hand: mirror it across X for a left.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402
from mathutils import Vector, noise  # noqa: E402

OUT = sys.argv[sys.argv.index("--") + 1]


def fist():
    kit.clear()
    glove = kit.coat("Glove", kit.hexed("e9e2d6"), 0.9)
    spots = []
    # Squared at the knuckles and tight to the handle, not a ring of dough.
    line = [(.029, -.014), (.032, .006), (.031, .024), (.018, .033), (.0, .034), (-.018, .031),
            (-.027, .017), (-.027, .0), (-.021, -.014), (-.008, -.017)]
    for i in range(4):
        z = .033 - .0225 * i
        small = [1.0, 1.05, 1.0, .88][i]
        reach = [1.0, 1.04, 1.0, .92][i]
        for p in kit.curve([(x * reach, y * reach, z) for x, y in line], 4):
            spots.append((p, .0112 * small))
        # The back of the hand, from the wrist out to each knuckle.
        for s in range(9):
            t = s / 8
            spots.append((Vector((.018 + .012 * t, -.088 + .080 * t, z * (.62 + .38 * t))), .0158))
    for p in kit.curve([(.014, -.07, .02), (-.004, -.048, .036), (-.026, -.024, .041),
            (-.041, .0, .036), (-.043, .022, .026)], 6):
        spots.append((p, .0132))
    for s in range(8):
        spots.append((Vector((.017 - .001 * s, -.085 - .012 * s, 0)), .029))
    hand = kit.balls("Fist", spots, glove, voxel=.0026, smooth=3, keep=.35)

    def seams(p, n):
        # Three stitched darts on the back, and shade where fingers meet.
        dart = min(abs(p.z - z) for z in (.022, -.001, -.023))
        k = 1 - .30 * math.exp(-(dart / .0016) ** 2) * (n.x > .55 and -.07 < p.y < -.02)
        return k * (.80 + .20 * min(1, max(0, .5 + n.x * .4 + n.z * .35)))
    kit.paint(hand, .06, 30, seams)
    kit.save(os.path.join(OUT, "fist.glb"))


def sword():
    """A Returner's hanger: short, a little curved, with a brass shell and bow."""
    kit.clear()
    steel = kit.coat("Steel", kit.hexed("a9b4bd"), .34, .75)
    brass = kit.coat("Brass", kit.hexed("b98a3c"), .42, .7)
    hide = kit.coat("Hide", kit.hexed("3a241b"), .8)
    parts = []
    # The blade: a thick back, a hollow down each side, one long edge.
    n, length, foot = 40, .64, .078
    verts, faces = [], []
    ring = [(-.0155, 0), (-.0145, .0032), (-.006, .0030), (.002, .0016), (.008, .0021), (.0165, 0)]
    ring += [(y, -x) for y, x in ring[-2:0:-1]]
    for j in range(n + 1):
        t = j / n
        z = foot + length * t
        bow = -.052 * t * t
        wide = (1 - .22 * t) * (1 if t < .86 else math.sqrt(max(0, 1 - ((t - .86) / .1401) ** 2)))
        for y, x in ring:
            verts.append((x * (1 - .45 * t) * min(1, wide * 1.6), bow + y * wide, z))
    m = len(ring)
    for j in range(n):
        for i in range(m):
            k = (i + 1) % m
            faces.append((j * m + i, j * m + k, (j + 1) * m + k, (j + 1) * m + i))
    blade = kit.thing("Blade", verts, faces, steel, smooth=False)

    def worn(p, _n):
        edge = p.y + .052 * ((p.z - foot) / length) ** 2
        nick = noise.noise(Vector((0, p.y * 30, p.z * 60)))
        return (1.35 if edge > .008 else .82) * (1 + .12 * nick) * (.78 if p.z < foot + .03 else 1)
    parts.append(kit.paint(blade, .10, 26, worn))
    # The grip: wire over leather, swelling in the middle.
    grip = [(0, -.066)]
    for i in range(45):
        t = i / 44
        grip.append((.0135 + .0028 * math.sin(math.pi * t) + .0011 * (i % 4 < 2), -.066 + .132 * t))
    parts.append(kit.paint(kit.lathe("Grip", grip + [(0, .066)], hide, 18), .2, 40))
    parts.append(kit.paint(kit.lathe("Pommel", [(0, -.098), (.010, -.097), (.018, -.088),
            (.020, -.079), (.016, -.070), (.012, -.066), (0, -.066)], brass, 20), .15, 40))
    shell = kit.lathe("Shell", [(0, .066), (.03, .066), (.047, .062), (.051, .058), (.052, .061),
            (.049, .067), (.032, .073), (.014, .078), (0, .078)], brass, 30)
    kit.move(shell, (0, .006, 0), size=(.86, 1.12, 1))
    parts.append(kit.paint(shell, .16, 40, lambda p, nn: .75 + .35 * max(0, nn.z)))
    bow = kit.curve([(0, .052, .060), (0, .068, .035), (0, .071, 0), (0, .062, -.045),
            (0, .036, -.076), (0, .006, -.086)], 7)
    parts.append(kit.paint(kit.sweep("Bow", bow, .0052, brass, 10, 1.7), .15, 40))
    quill = kit.curve([(0, -.045, .062), (0, -.066, .064), (0, -.078, .055)], 6)
    parts.append(kit.paint(kit.sweep("Quillon", quill, [.006] * 6 + [.0066] * 4 + [.0085] * 3,
            brass, 10), .15, 40))
    kit.joined("Sword", parts)
    kit.save(os.path.join(OUT, "sword.glb"))


def torch():
    """Tarred rag in an iron basket, on whatever was to hand."""
    kit.clear()
    wood = kit.coat("Wood", kit.hexed("6a4a30"), .9)
    iron = kit.coat("Iron", kit.hexed("2e2f33"), .6, .5)
    rag = kit.coat("Rag", kit.hexed("4a3527"), 1.0)
    char = kit.hexed("120d0b")
    parts = []
    path = [Vector((.006 * math.sin(i * .6), .005 * math.cos(i * .8), -.20 + .5 * i / 24))
            for i in range(25)]
    haft = kit.sweep("Haft", path, [.0165 + .0045 * (i / 24) + .0016 * math.sin(i * 1.9)
            for i in range(25)], wood, 14, wobble=.16)

    def grain(p, _n):
        a = math.atan2(p.y, p.x)
        g = noise.noise(Vector((math.cos(a) * 6, math.sin(a) * 6, p.z * 5)))
        k = 1 + .55 * g
        return k * (1 if p.z < .2 else max(.18, 1 - (p.z - .2) * 9))
    parts.append(kit.paint(haft, .12, 30, grain))
    # Rag wound round and round, each turn sagging over the one below.
    wound = []
    for i in range(9 * 14 + 1):
        t = i / (9 * 14)
        a = i / 14 * math.tau
        r = .021 + .026 * math.sin(math.pi * min(1, .12 + t * .95)) ** .7
        wound.append((r * math.cos(a), r * math.sin(a), .235 + .135 * t))
    cloth = kit.sweep("Rag", wound, .0125, rag, 8, .8, wobble=.35)
    parts.append(kit.paint(cloth, .3, 30, lambda p, _n:
            tuple(c * (1 - min(1, max(0, (p.z - .25) * 11))) + d * min(1, max(0, (p.z - .25) * 11))
                    for c, d in zip(kit.hexed("5a3f2b"), char))))
    core = kit.lathe("Core", [(0, .225), (.03, .24), (.042, .29), (.036, .345), (.02, .372), (0, .378)],
            rag, 16, .25)
    parts.append(kit.paint(core, .2, 30, lambda p, _n: char))
    for z, r in ((.222, .024), (.262, .053), (.318, .057)):
        hoop = [(r * math.cos(a * math.tau / 28), r * math.sin(a * math.tau / 28), z) for a in range(29)]
        parts.append(kit.paint(kit.sweep("Hoop", hoop, .0042, iron, 8, 1.5, caps=False), .3, 40))
    for i in range(6):
        a = math.tau * i / 6
        rib = kit.curve([(.022, 0, .205), (.027, 0, .225), (.052, 0, .262), (.057, 0, .318),
                (.055, 0, .352), (.064, 0, .372)], 5)
        rib = [Vector((p.x * math.cos(a), p.x * math.sin(a), p.z)) for p in rib]
        parts.append(kit.paint(kit.sweep("Rib", rib, [.0046] * 20 + [.004, .0036, .003, .0026, .002, .0015],
                iron, 8), .3, 40))
    kit.joined("Torch", parts)
    kit.save(os.path.join(OUT, "torch.glb"))


fist()
sword()
torch()
