"""What the harbour garrison hold in their hands: a hand spyglass, a quill, a letter, a horn spoon, a
bowl of stew, a mug, signalling flags, a cleaning rag, a crate and the net over Bram's knees.

    blender -b --factory-startup -P tools/props/watch_props.py -- assets/placeholder/watch_props [part ...]

Each is made about the place it is held, with its length up Y, so a hand's mark (Y towards the thumb)
carries it with no offset. The clips are made round these sizes (tools/anim/watch_clips.py).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bmesh  # noqa: E402
import bpy  # noqa: E402
import kit  # noqa: E402
import needle_and_net as inn  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402
from needle_and_net import H, M, cord, g, tint, turned  # noqa: E402

OUT, ONLY = inn.OUT, inn.ONLY
R = inn.R
BRASS, LEATHER, INK = "b8872f", "6a2f20", "1d2740"


def spyglass():
    """Held round its leather at nought, the eye's end up Y, where the thumb is."""
    obs = [turned([(0, -.168), (.019, -.168), (.021, -.163), (.021, -.150), (.0135, -.146), (.0135, -.095), (.0175, -.093), (.0175, -.084),
                    (.0165, -.083), (.0165, -.052), (.0225, -.050), (.0225, -.040)], (0, 0, 0), "Brass", BRASS, 22),
            turned([(.0225, -.040), (.0228, -.038), (.0228, .060), (.0225, .062)], (0, 0, 0), "Cloth", LEATHER, 22),
            turned([(.0225, .062), (.0265, .064), (.0265, .074), (.0240, .076), (.0250, .170), (.0290, .190), (.0295, .212), (.0265, .214),
                    (.0262, .205), (0, .203)], (0, 0, 0), "Brass", BRASS, 22)]
    for ob in obs:
        ob.matrix_world = Matrix.Rotation(math.pi, 4, "X") @ ob.matrix_world
    return obs


def leaf_of(points, mat, colours, thick=0.0):
    """A thin sheet from rows of places."""
    wide = len(points[0])
    verts = [g(*p) for row in points for p in row]
    faces = [(r * wide + c, r * wide + c + 1, (r + 1) * wide + c + 1, (r + 1) * wide + c) for r in range(len(points) - 1) for c in range(wide - 1)]
    ob = kit.thing(mat, verts, faces, M[mat])
    if thick:
        solid = ob.modifiers.new("Thick", "SOLIDIFY")
        solid.thickness, solid.offset = thick, 0
        kit.apply(ob)
    return tint(ob, colours, .08)


def quill():
    """Pinched at nought, its point 42 mm down Y."""
    shaft = cord([(0, -.042, 0), (0, -.02, 0), (0, .05, .002), (.004, .13, .006), (.014, .215, .006)], .0022, "Glaze", "efe3c4", 6, 4)
    nib = turned([(0, -.044), (.0012, -.038), (.0024, -.026)], (0, 0, 0), "Iron", INK, 8)
    rows = []
    for i in range(13):
        t = i / 12
        y, x, z = .045 + .172 * t, .0005 + .0135 * t * t, .002 + .004 * t
        wide = .021 * math.sin(math.pi * min(1, t * .86 + .12)) ** .7
        nick = .005 if i in (4, 9) else 0
        rows.append([(x - wide * .55 + nick, y - .012 * (1 - t), z - .003), (x, y, z), (x + wide, y - .014 * (1 - t), z - .004)])
    return [shaft, nib, leaf_of(rows, "Cloth", "f4ead2", .0012)]


def letter():
    """A sheet folded in three, its writing facing +Z, held by its sides."""
    rows = []
    for i in range(13):
        v = i / 12
        y = (.5 - v) * .215
        fold = .007 * abs(math.sin(math.pi * 3 * v)) * (1 if int(v * 3 - 1e-6) % 2 == 0 else -.6)
        rows.append([((u - .5) * .158, y, fold - .010 * (1 - (2 * u - 1) ** 2)) for u in (0, .25, .5, .75, 1)])
    sheet = leaf_of(rows, "Cloth", "f0e2c2", .0011)
    lines = []
    for k in range(9):
        y = .078 - .0165 * k
        v = .5 - y / .215
        fold = .007 * abs(math.sin(math.pi * 3 * v)) * (1 if int(v * 3) % 2 == 0 else -.6)
        end = .052 if k % 3 else .030
        spots = [(-.056 + (end + .056) * i / 10, y + .0016 * math.sin(i * 2.7 + k), fold - .010 * (1 - ((-.056 + (end + .056) * i / 10) / .079) ** 2) + .0012) for i in range(11)]
        lines.append(cord(spots, .0011, "Iron", INK, 4, 0))
    seal = turned([(0, 0), (.012, .0005), (.013, .003), (.009, .005), (0, .0042)], (0, 0, 0), "Glaze", "9c2f22", 14, .08)
    seal.matrix_world = Matrix.Translation(g(.035, -.088, .001)) @ Matrix.Rotation(math.pi / 2, 4, "X")
    return [sheet, *lines, seal]


def spoon():
    """A horn spoon, held at nought with its bowl 100 mm down Y and hollow towards +Z."""
    rows = []
    for i in range(9):
        t = i / 8
        y = -.072 - .060 * t
        wide = .0205 * math.sqrt(max(.03, 1 - (2 * t - 1) ** 2))
        rows.append([(wide * u, y, -.011 * (1 - u * u) * math.sin(math.pi * min(1, max(.04, t)))) for u in (-1, -.5, 0, .5, 1)])
    handle = cord([(0, -.074, 0), (0, -.045, .003), (0, 0, .004), (0, .045, .001), (0, .068, -.003)], .0042, "WoodPale", "a8763f", 8, 4, .7)
    return [leaf_of(rows, "WoodPale", "a8763f", .0024), handle]


def flag():
    """Held at nought with the staff's butt behind the hand; red over yellow, corner to corner."""
    staff = cord([(0, -.085, 0), (0, .2, 0), (0, .56, 0)], .0105, "WoodPale", "c39a62", 10, 0)
    knob = turned([(0, .556), (.012, .558), (.015, .568), (.010, .578), (0, .581)], (0, 0, 0), "Brass", BRASS, 12)
    n, side = 12, .34
    verts, faces, reds = [], [], []
    for r in range(n + 1):
        for c in range(n + 1):
            u, v = c / n, r / n
            verts.append(g(.010 + side * u, .550 - side * v, .022 * u * math.sin(5.2 * u + 2.2 * v) - .01 * u * v))
    b = bmesh.new()
    spots = [b.verts.new(p) for p in verts]
    for r in range(n):
        for c in range(n):
            a, e, f, h = (spots[r * (n + 1) + c], spots[r * (n + 1) + c + 1], spots[(r + 1) * (n + 1) + c + 1], spots[(r + 1) * (n + 1) + c])
            # The seam runs from the staff's top to the far low corner.
            b.faces.new((a, e, f))
            b.faces.new((a, f, h))
    b.faces.ensure_lookup_table()
    me = bpy.data.meshes.new("Cloth")
    b.to_mesh(me)
    b.free()
    ob = bpy.data.objects.new("Cloth", me)
    bpy.context.collection.objects.link(ob)
    me.materials.append(M["Cloth"])
    for p in me.polygons:
        p.use_smooth = True
    tint(ob, "ffffff", .05)
    red, yellow = Vector(H("b3362b")), Vector(H("e9b63c"))
    layer = me.color_attributes.active_color
    for p in me.polygons:
        mid = sum((me.vertices[i].co for i in p.vertices), Vector()) / 3
        u, v = (mid.x - .010) / side, (.550 - mid.z) / side
        for loop in p.loop_indices:
            was = layer.data[loop if layer.domain == "CORNER" else me.loops[loop].vertex_index]
            shade = (red if u > v else yellow) * (.86 + .2 * was.color[0])
            was.color = (*shade, 1)
    solid = ob.modifiers.new("Thick", "SOLIDIFY")
    solid.thickness, solid.offset = .003, 0
    kit.apply(ob)
    return [staff, knob, ob]


def rag():
    """A folded cloth under a flat hand, its wiping side down Z."""
    rows = []
    for i in range(9):
        rows.append([((u - .5) * .15 + .006 * math.sin(i * 1.7), (.5 - i / 8) * .13, .006 * math.sin(7 * u + i) * abs(2 * u - 1) + .012 - .010 * (2 * u - 1) ** 2) for u in [k / 8 for k in range(9)]])
    return [leaf_of(rows, "Cloth", "d8c7a4", .008)]


def mug():
    return inn.mug(0, 0, 0)


def stew():
    return inn.bowl(0, 0, 0)


def lap_net():
    """Brown net over Bram's thighs as he sits, and down to the floor before him. Nought is between his
    feet, Z ahead of him; the clip Mend_Net_Seated works on its near edge."""
    across, down = 15, 26
    # Over the lap, off the knees, and in a heap at his boots: (ahead, up).
    # As high as his thighs really are (they slope up to his lap), and clear of his belly.
    way = kit.curve([Vector((-.115, 0, .722)), Vector((-.08, 0, .694)), Vector((-.03, 0, .668)), Vector((.02, 0, .642)), Vector((.07, 0, .602)), Vector((.118, 0, .548)),
                     Vector((.158, 0, .44)), Vector((.165, 0, .28)), Vector((.175, 0, .12)), Vector((.235, 0, .035)), Vector((.33, 0, .03)), Vector((.40, 0, .02))], 4)
    spots = []
    for r in range(down):
        t = r / (down - 1) * (len(way) - 1)
        p = way[int(t)].lerp(way[min(len(way) - 1, int(t) + 1)], t - int(t))
        row = []
        for c in range(across):
            x = (c / (across - 1) - .5) * (.44 + .10 * r / down) + R.uniform(-.006, .006)
            # Flat over both legs, sunk a little between them, and over their outsides at the edges.
            legs = min(1, abs(x) / .05) ** 2 if abs(x) < .05 else max(0, 1 - max(0, abs(x) - .235) / .05)
            over = 1 if p.z > .5 else max(0, (p.z - .2) / .3)
            sag = -.045 * over * (1 - legs) if abs(x) < .13 else -.10 * over * (1 - legs)
            row.append((x, max(.012, p.z + sag + R.uniform(-.004, .004)), p.x + R.uniform(-.008, .008)))
        spots.append(row)
    cords = []
    for c in range(across):
        for way_ in (1, -1):
            line, at = [], c
            for r in range(down):
                line.append(spots[r][at])
                step = way_ if (r % 2 == 0) else -way_
                at = min(across - 1, max(0, at + (step if 0 <= at + step < across else 0)))
            if way_ == 1 or c % 2 == 0:
                cords.append(cord(line, .0026, "Rope", ["8a6a3e", "94744a", "7d5f38"][c % 3], 4, 0))
    for r in range(0, down, 2):
        cords.append(cord(spots[r], .0022, "Rope", "8a6a3e", 4, 0))
    # The rope he is working along, and two corks.
    cords.append(cord([(x, y + .005, z) for x, y, z in spots[0]], .0065, "Rope", "b08c55", 7, 2))
    for c in (2, 12):
        x, y, z = spots[20][c]
        cork = turned([(0, -.022), (.020, -.020), (.022, 0), (.020, .020), (0, .022)], (0, 0, 0), "WoodPale", "b5683a", 12)
        cork.matrix_world = Matrix.Translation(g(x, y + .02, z)) @ Matrix.Rotation(1.3, 4, "Y")
        cords.append(cork)
    return cords


def crate():
    """A small slatted box for two hands, nought in its middle; held under its long sides' edges."""
    wide, deep, high, obs = .44, .30, .26, []
    for k, wood in ((-1, "a97f4f"), (1, "a07446")):
        for i in range(3):
            obs.append(kit.block("Slat", (wide, .014, .076), M["WoodPale"], (0, k * (deep / 2 - .007), -high / 2 + .042 + i * .088), .005, .002, 2, 10 * i + k))
            tint(obs[-1], wood if i % 2 else "b58a58", .18)
        obs.append(kit.block("End", (.018, deep - .03, high - .01), M["WoodPale"], (k * (wide / 2 - .020), 0, 0), .005, .002, 2, 40 + k))
        tint(obs[-1], "8f683e", .18)
        for q in (-1, 1):
            obs.append(kit.block("Post", (.030, .012, high), M["WoodPale"], (k * (wide / 2 - .020), q * (deep / 2 + .005), 0), .004, .001, 1, 50 + k * 2 + q))
            tint(obs[-1], "7c5834", .18)
    obs.append(kit.block("Floor", (wide - .03, deep - .02, .014), M["WoodPale"], (0, 0, -high / 2 + .007), .004))
    tint(obs[-1], "8f683e", .18)
    for k in (-1, 1):
        # It stands on these, so there is room under it for the thickest of their hands on either side (Bram's, 79 mm).
        obs.append(kit.block("Runner", (.030, deep - .02, .082), M["WoodPale"], (k * .105, 0, -high / 2 - .041), .004, .002, 1, 70 + k))
        tint(obs[-1], "7c5834", .18)
    lid = kit.block("Lid", (wide - .05, deep - .03, .014), M["WoodPale"], (0, 0, high / 2 - .03), .004, .002, 2, 9)
    tint(lid, "b58a58", .2)
    return [*obs, lid]


def writing():
    """What Wilf writes home on: a flat writing case with a sheet on it and an ink bottle beside.
    Nought is where he sits, on a table top, with the page where the clip has his pen."""
    top, far = .038, .25
    obs = [kit.block("Case", (.34, .25, top - .006), M["WoodPale"], (.0, far, (top - .006) / 2), .006, .002, 2, 3),
            kit.block("Blotter", (.30, .21, .004), M["Cloth"], (.0, far, top - .005), .002, .001, 1, 4)]
    tint(obs[0], "6d4429", .2)
    tint(obs[1], "41586b", .1)
    rows = [[((u - .5) * .165 + .02, top + .0015 + .002 * v * u, -far + (v - .5) * .2) for u in (0, .25, .5, .75, 1)] for v in (0, .25, .5, .75, 1)]
    obs.append(leaf_of(rows, "Cloth", "f2e6c9", .0011))
    for k in range(4):
        end = .078 if k % 3 else .03
        obs.append(cord([(-.045 + (end + .045) * i / 9, top + .0045, -far - .078 + .018 * k + .0014 * math.sin(i * 2.6 + k)) for i in range(10)], .0011, "Iron", INK, 4, 0))
    obs.append(turned([(0, 0), (.026, 0), (.030, .006), (.030, .030), (.016, .039), (.018, .048), (.012, .048), (0, .034)], (.20, 0, -.47), "Glass", "27323f", 18))
    return obs


def log_book():
    """The watch's log, handed over at every relief: navy cloth, a gold lighthouse under an arch, and a red
    marker. Nought is its middle, its head up Y and its cover to +Z; the hands hold it by either end."""
    wide, tall, thick = .130, .200, .024
    obs = [kit.block("Cover", (wide, .0035, tall), M["Cloth"], (0, k * (thick / 2 - .0018), 0), .0016, .0008, 2, 3 + k) for k in (-1, 1)]
    obs.append(kit.block("Spine", (.006, thick, tall), M["Cloth"], (-wide / 2 + .001, 0, 0), .0025, .0005, 2, 7))
    for ob in obs:
        tint(ob, "27416b", .10)
    obs.append(kit.block("Pages", (wide - .009, thick - .006, tall - .010), M["Cloth"], (.001, 0, 0), .0012, .0005, 1, 9))
    tint(obs[-1], "efe2c2", .10)
    gold, face = "e0ae3c", thick / 2 + .0006
    arch = [(-.030, -.034, face), *[(.030 * math.cos(math.pi - math.pi * i / 10), .012 + .030 * math.sin(math.pi * i / 10), face) for i in range(11)], (.030, -.034, face)]
    obs.append(cord([*arch, (-.030, -.034, face)], .0017, "Brass", gold, 6, 0))

    def flat(points):
        ob = kit.thing("Gold", [g(x, y, z) for z in (face - .001, face + .0012) for x, y in points],
                       [tuple(range(len(points)))[::-1], tuple(range(len(points), 2 * len(points)))]
                       + [(i, (i + 1) % len(points), (i + 1) % len(points) + len(points), i + len(points)) for i in range(len(points))], M["Brass"])
        return tint(ob, gold, .05)
    obs += [flat([(-.0125, -.031), (.0125, -.031), (.0075, .008), (-.0075, .008)]), flat([(-.0105, .0095), (.0105, .0095), (.0105, .0125), (-.0105, .0125)]),
            flat([(-.006, .014), (.006, .014), (.006, .022), (-.006, .022)]), flat([(-.0085, .0235), (.0085, .0235), (0, .032)])]
    for x in (-1, 1):
        for y in (-1, 1):
            obs.append(flat([(x * .064, y * .099), (x * .046, y * .099), (x * .064, y * .081)][::x * y]))
    obs.append(leaf_of([[(u, -.095 - .032 * v, .002 + .004 * v * v) for u in (.016, .024)] for v in (0, .4, .7, 1)], "Cloth", "b23a2c", .001))
    return obs


PARTS = {f.__name__: f for f in (log_book, writing, spyglass, quill, letter, spoon, flag, rag, mug, stew, lap_net, crate)}


def main():
    os.makedirs(OUT, exist_ok=True)
    for part, build in PARTS.items():
        if ONLY and part not in ONLY:
            continue
        kit.clear()
        inn.mats()
        R.seed(part)
        whole = kit.joined(part.title().replace("_", ""), build())
        kit.save(os.path.join(OUT, part + ".glb"))
        whole.data.calc_loop_triangles()
        print("BUILT", part, len(whole.data.loop_triangles), "triangles", flush=True)


main()
