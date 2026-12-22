"""The voyage journal's binding and its cloth recipe tab (#844).

    blender -b --factory-startup -P tools/art/journal_book.py -- assets/placeholder/journal

Built in the held book's own space (x right, y up the page, z towards the
reader), so nothing needs moving in the game. The leaves themselves are drawn by
held_journal.gd: this is everything round them. The tab's origin is on the edge of
the leaf it is sewn to.
"""
import math
import os
import random
import sys

import bpy

OUT = sys.argv[sys.argv.index("--") + 1]
rng = random.Random(844)

# The boards, and the leaves lying on them (as in journal_paper.gdshader).
WIDE, HIGH, BACK, FRONT = 1.715, 1.18, -.20, -.112
LEAF, TALL = 1.588, 1.064


def at(x, y, z):
    return (x, -z, y)


def paint(name, tint, rough, metal=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    n = m.node_tree.nodes["Principled BSDF"]
    n.inputs["Base Color"].default_value = (*tint, 1)
    n.inputs["Roughness"].default_value = rough
    n.inputs["Metallic"].default_value = metal
    return m


def thing(name, verts, faces, mat, smooth=True):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([at(*v) for v in verts], [], faces)
    mesh.materials.append(mat)
    ob = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    ob.select_set(False)
    for p in mesh.polygons:
        p.use_smooth = smooth
    return ob


# glTF colours stop at one, and a brighter one wraps round to black. So tones are
# kept at a fraction of this, and journal_binding.gdshader puts them back.
BRIGHTEST = 1.6


def kept(tone):
    return tuple(min(1, max(0, c / BRIGHTEST)) for c in tone)


def shade(ob, tone):
    """Bakes a tone per corner, from where it is on the book."""
    layer = ob.data.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
    for loop in ob.data.loops:
        c = ob.data.vertices[loop.vertex_index].co
        t = tone(c.x, c.z, -c.y)
        t = t if isinstance(t, tuple) else (t, t, t)
        layer.data[loop.index].color = (*kept(t), 1)
    return ob


def apply(ob, kind, **kw):
    mod = ob.modifiers.new(kind, kind)
    for k, v in kw.items():
        setattr(mod, k, v)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.modifier_apply(modifier=mod.name)


def slab(name, outline, z0, z1, mat, bevel):
    n = len(outline)
    verts = [(x, y, z0) for x, y in outline] + [(x, y, z1) for x, y in outline]
    faces = [list(range(n)), list(range(n, 2 * n))]
    faces += [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
    ob = thing(name, verts, faces, mat)
    apply(ob, "BEVEL", width=bevel, segments=4, limit_method="ANGLE", angle_limit=.7)
    apply(ob, "WEIGHTED_NORMAL", keep_sharp=True)
    return ob


def rounded(x0, x1, y0, y1, inner, outer, steps=7):
    """A board's outline: soft corners at the fore edge, square at the hinge."""
    out = []
    for cx, cy, r, a in ((x1, y1, outer, 0), (x0, y1, inner, 90), (x0, y0, inner, 180),
                         (x1, y0, outer, 270)):
        for i in range(steps + 1):
            t = math.radians(a + 90 * i / steps)
            out.append((cx - math.copysign(r, cx - (x0 + x1) / 2) + r * math.cos(t),
                        cy - math.copysign(r, cy) + r * math.sin(t)))
    return out


def join(name, parts):
    bpy.ops.object.select_all(action="DESELECT")
    for p in parts:
        p.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    parts[0].name = parts[0].data.name = name
    return parts[0]


def stitch(a, b, z, mat, wide=.0062, lift=.005):
    """One stitch: a fat thread that dives into its holes at both ends."""
    dx, dy = b[0] - a[0], b[1] - a[1]
    long = math.hypot(dx, dy)
    nx, ny = -dy / long, dx / long
    verts, faces, rows, ring = [], [], 7, 6
    for i in range(rows):
        t = i / (rows - 1)
        belly = math.sin(math.pi * t) ** .5
        for k in range(ring):
            u = math.tau * k / ring
            w = wide * (.35 + .65 * belly)
            verts.append((a[0] + dx * t + nx * w * math.cos(u), a[1] + dy * t + ny * w * math.cos(u),
                          z + lift * belly - .004 + w * .7 * math.sin(u)))
    for i in range(rows - 1):
        for k in range(ring):
            q = (k + 1) % ring
            faces.append((i * ring + k, i * ring + q, (i + 1) * ring + q, (i + 1) * ring + k))
    return thing("Stitch", verts, faces, mat)


def along(path, step, gap):
    """Splits a path of points into stitches."""
    marks, run = [], 0.0
    for (ax, ay), (bx, by) in zip(path, path[1:]):
        long = math.hypot(bx - ax, by - ay)
        while run < long:
            marks.append((ax + (bx - ax) * run / long, ay + (by - ay) * run / long))
            run += step
        run -= long
    for (ax, ay), (bx, by) in zip(marks, marks[1:]):
        yield ((ax, ay), (ax + (bx - ax) * (1 - gap), ay + (by - ay) * (1 - gap)))


def binding():
    leather = paint("Leather", (.105, .046, .026), .72)
    brass = paint("Brass", (.36, .205, .070), .38, .6)
    thread = paint("Thread", (.42, .27, .14), .9)
    paper = paint("Paper", (.56, .42, .27), .95)
    red = paint("Ribbon", (.30, .042, .030), .7)
    boards, seams, corners, leaves = [], [], [], []
    for side in (-1, 1):
        line = [(side * x, y) for x, y in rounded(.13, WIDE, -HIGH, HIGH, .01, .075)]
        boards.append(slab("Board", line, BACK, FRONT, leather, .026))
        edge = .047
        path = [(side * x, y) for x, y in rounded(.19, WIDE - edge, -HIGH + edge, HIGH - edge, .01, .05)]
        cut = len(path) // 4
        # The hinge side is left open: the seam runs up, along and down.
        run = path[cut * 3:] + path[:cut + 1]
        run = [(side * .2, -HIGH + edge)] + run + [(side * .2, HIGH - edge)]
        for a, b in along(run, .052, .3):
            seams.append(stitch(a, b, FRONT, thread))
        for end in (-1, 1):
            corners += corner(side, end, brass)
        leaves += block(side, paper)
    # One hide runs right across the back, thinner where the boards hinge.
    hinge = slab("Hinge", [(.17, HIGH), (-.17, HIGH), (-.17, -HIGH), (.17, -HIGH)],
                 BACK + .015, FRONT - .016, leather, .012)
    shade(join("Leather", boards + [hinge, spine(leather)]), worn)
    shade(join("Thread", seams), lambda x, y, z: .82 + .18 * math.sin(x * 61 + y * 47))
    shade(join("Brass", corners), lambda x, y, z: .74 + .34 * min(1, max(0, (z - FRONT) / .03)))
    each = len(leaves[0].data.polygons)
    count = len(leaves) // 2
    pages = join("Pages", leaves)
    tones = [rng.uniform(.80, 1.08) * (.72 + .28 * (k % count) / count) for k in range(count * 2)]
    shade(pages, lambda x, y, z: 1)
    colours = pages.data.color_attributes["Color"].data
    for face in pages.data.polygons:
        tone = tones[face.index // each]
        for loop in face.loop_indices:
            colours[loop].color = (*kept((tone, tone * .97, tone * .91)), 1)
    shade(bookmark(red), lambda x, y, z: .82 + .22 * math.sin(y * 14 + 1) * .6)


def worn(x, y, z):
    """Leather is rubbed pale along its edges and darkened where hands and leaves sit."""
    rim = min(WIDE - abs(x), HIGH - abs(y))
    tone = .84 + .42 * math.exp(-max(0, rim) * 42)
    if rim > .1:
        tone *= .72
    return tone * (1 + .07 * math.sin(x * 9 + y * 13) + .05 * math.sin(y * 37 - x * 21))


def spine(mat):
    verts, faces, rows, ring = [], [], 97, 17
    for j in range(rows):
        y = -HIGH + 2 * HIGH * j / (rows - 1)
        band = sum(math.exp(-((y - b) / .03) ** 2) for b in (-.82, -.41, 0, .41, .82))
        cap = 1 - .25 * max(0, abs(y) - HIGH + .04) / .04
        for i in range(ring):
            a = math.pi * i / (ring - 1)
            verts.append((.185 * math.cos(a), y, -.13 - (.13 + .022 * band) * cap * math.sin(a)))
    for j in range(rows - 1):
        for i in range(ring - 1):
            k = j * ring + i
            faces.append((k, k + 1, k + ring + 1, k + ring))
    ob = thing("Spine", verts, faces, mat)
    apply(ob, "SOLIDIFY", thickness=.022)
    return ob


def corner(side, end, mat):
    """A brass cap: rounded with the board, its inner edge cut in two hollows to a point."""
    out, r, reach = .011, .08, .215
    x1, y1 = WIDE + out, HIGH + out
    line = []
    for i in range(9):
        t = math.pi / 2 * i / 8
        line.append((x1 - r + r * math.cos(t), y1 - r + r * math.sin(t)))
    line.append((x1 - reach, y1))
    tip = (x1 - reach * .60, y1 - reach * .60)
    for (ax, ay), (bx, by) in (((x1 - reach, y1 - .035), tip), (tip, (x1 - .035, y1 - reach))):
        for i in range(1 if (ax, ay) == tip else 0, 9):
            t = i / 8
            dip = .030 * math.sin(math.pi * t)
            line.append((ax + (bx - ax) * t + dip * .7, ay + (by - ay) * t + dip * .7))
    line.append((x1, y1 - reach))
    parts = [slab("Cap", [(side * x, end * y) for x, y in line], BACK - .01, FRONT + .017, mat, .009)]
    for dx, dy in ((.062, .062), (.150, .040), (.040, .150)):
        parts.append(rivet(side * (x1 - dx), end * (y1 - dy), FRONT + .016,
                           .019 if dx == dy else .0115, mat))
    return parts


def rivet(x, y, z, r, mat):
    verts, faces, ring, rows = [], [], 14, 5
    for j in range(rows):
        a = math.pi / 2 * j / rows
        for i in range(ring):
            t = math.tau * i / ring
            verts.append((x + r * math.cos(a) * math.cos(t), y + r * math.cos(a) * math.sin(t),
                          z + r * .62 * math.sin(a)))
    verts.append((x, y, z + r * .62))
    for j in range(rows - 1):
        for i in range(ring):
            k = (i + 1) % ring
            faces.append((j * ring + i, j * ring + k, (j + 1) * ring + k, (j + 1) * ring + i))
    faces += [((rows - 1) * ring + i, (rows - 1) * ring + (i + 1) % ring, len(verts) - 1)
              for i in range(ring)]
    faces.append(list(range(ring)))
    return thing("Rivet", verts, faces, mat)


def rise(u):
    t = min(1, max(0, u / .17))
    return .095 * math.sin(u * math.pi) + .034 * t * t * (3 - 2 * t)


def block(side, mat):
    """The leaves underneath, in gatherings, each a little out of line with the next."""
    parts, count, cols = [], 15, 26
    base = FRONT + .004
    for k in range(count):
        low, top = k / count, (k + .86) / count
        # The fore edge of a sewn book bellies out in the middle.
        reach = LEAF + .010 * math.sin(math.pi * low) + rng.uniform(-.007, .003)
        tall = TALL + rng.uniform(-.008, .003)
        verts, faces = [], []
        for i in range(cols + 1):
            u = i / cols
            for y in (-tall, tall):
                for t in (low, top):
                    verts.append((side * u * reach, y, base + t * (rise(u) - .012 - base)))
        for i in range(cols):
            a, b = i * 4, i * 4 + 4
            faces += [(a, b, b + 1, a + 1), (a + 2, a + 3, b + 3, b + 2),
                      (a + 1, b + 1, b + 3, a + 3), (a, a + 2, b + 2, b)]
        faces.append((cols * 4, cols * 4 + 2, cols * 4 + 3, cols * 4 + 1))
        parts.append(thing("Leaf", verts, faces, mat, smooth=False))
    return parts


def bookmark(mat):
    """A ribbon out of the gutter, over the foot of the page, cut to a swallowtail."""
    verts, faces, rows, cols = [], [], 41, 8
    for j in range(rows):
        t = j / (rows - 1)
        y = -.98 - .37 * t
        z = .012 + .02 * math.sin(t * 3) - .10 * max(0, t - .22) ** .9
        for i in range(cols + 1):
            v = i / cols - .5
            notch = .055 * (1 - abs(v) * 2) * max(0, t - .8) / .2
            verts.append((.035 + .05 * t * t + v * .082 + .01 * math.sin(t * 9), y + notch,
                          z + .010 * math.sin(v * 5 + t * 8)))
    for j in range(rows - 1):
        for i in range(cols):
            k = j * (cols + 1) + i
            faces.append((k, k + 1, k + cols + 2, k + cols + 1))
    ob = thing("Ribbon", verts, faces, mat)
    apply(ob, "SOLIDIFY", thickness=.006)
    return ob


def tab():
    """A scrap of an old tea towel folded round the edge of a leaf and sewn through it.
    Whichever way the leaf lies, the word faces the reader."""
    cloth = paint("Cloth", (.47, .355, .215), .95)
    thread = paint("Thread", (.20, .028, .022), .9)
    out, inside, half, r = .205, -.085, .265, .05
    rows, cols = 54, 26
    parts, sewn = [], []
    for face in (1, -1):
        verts, faces = [], []
        for j in range(rows + 1):
            y = -half + 2 * half * j / rows
            lost = max(0, abs(y) - half + r)
            far = out - (r - math.sqrt(max(0, r * r - lost * lost)))
            fray = .007 * (j % 2) + rng.uniform(-.004, .004)
            for i in range(cols + 1):
                # Closer together towards the fold, where the cloth turns over.
                t = 1 - (1 - i / cols) ** 1.7
                x = inside + (far - inside) * t + (fray if i == 0 else 0)
                verts.append((x, y * (1 + .012 * math.sin(x * 40)), swell(x, y, far, face)))
        for j in range(rows):
            for i in range(cols):
                k = j * (cols + 1) + i
                faces.append((k, k + 1, k + cols + 2, k + cols + 1))
        parts.append(thing("Flap", verts, faces, cloth))
        # Two uneven rows hold it to the leaf.
        for x in (-.058, -.028):
            for a, b in along([(x, -half + .02), (x, half - .02)], .036, .42):
                off = rng.uniform(-.003, .003)
                sewn.append(stitched((a[0] + off, a[1]), (b[0] - off, b[1]), face, out, thread))
        sewn += word(face, out, thread)
    whole = join("Cloth", parts)
    apply(whole, "WELD", merge_threshold=.0008)
    whole.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")

    def tone(x, y, z):
        near = math.exp(-((x + .043) / .035) ** 2)
        rub = max(0, x - out + .03) / .03
        weave = .07 * math.sin(y * 300) * math.sin(x * 300)
        own = .92 - .20 * near + .16 * rub + weave + .07 * math.sin(y * 17 + x * 9)
        # Two woven stripes, washed until they've almost gone in places.
        faded = .72 + .28 * math.sin(y * 23 + 1.3) * math.sin(y * 9)
        dyed = faded * max(math.exp(-((x - .163) / .0052) ** 4), math.exp(-((x - .181) / .0026) ** 4))
        return (own * (1 - .30 * dyed), own * (1 - .74 * dyed), own * (1 - .74 * dyed))
    shade(whole, tone)
    shade(join("Thread", sewn), lambda x, y, z: .88 + .12 * math.sin(x * 90 + y * 120))


def swell(x, y, far, face):
    """How far the cloth stands off the leaf: pulled in at the seam, fuller at the fold."""
    puff = .007 + .010 * max(0, min(1, x / .06)) - .003 * math.exp(-((x + .043) / .025) ** 2)
    puff *= math.sqrt(max(0, 1 - max(0, (x - far + .034) / .034) ** 2))
    droop = .016 * max(0, x / .2) ** 2 * math.sin(y * 7 + .8)
    return face * puff + droop


def stitched(a, b, face, out, mat, wide=.0050):
    ob = stitch(a, b, 0, mat, wide, .004)
    for v in ob.data.vertices:
        v.co.y = -(swell(v.co.x, v.co.z, out, face) + face * (-v.co.y + .001))
    if face < 0:
        ob.data.flip_normals()
    return ob


# The writer's own letters, a stroke at a time, on an x-height of one.
LETTERS = {
    "R": (.92, [[(0, 0), (.02, .9), (0, 1.7)],
                [(-.06, 1.62), (.42, 1.74), (.74, 1.46), (.56, 1.04), (.02, .86)],
                [(.24, .88), (.5, .42), (.82, -.02)]]),
    "e": (.84, [[(.06, .50), (.62, .62), (.54, .94), (.28, 1.0), (.04, .62), (.09, .18), (.34, 0),
                 (.66, .2)]]),
    "c": (.80, [[(.60, .84), (.34, 1.0), (.07, .64), (.08, .22), (.34, 0), (.64, .18)]]),
    "i": (.36, [[(.02, 1), (.03, .5), (.06, 0)], [(.05, 1.36), (.08, 1.46)]]),
    "p": (.80, [[(0, 1), (.01, .2), (-.03, -.68)],
                [(.01, .74), (.30, 1.0), (.58, .72), (.50, .22), (.26, .02), (.02, .2)]]),
    "s": (.62, [[(.50, .86), (.28, 1.0), (.07, .78), (.28, .52), (.48, .26), (.28, 0), (.02, .14)]]),
}


def curved(points, steps=6):
    """A smooth line through the points (Catmull-Rom)."""
    line = []
    for i in range(len(points) - 1):
        a, b, c, d = (points[max(0, i - 1)], points[i], points[i + 1],
                      points[min(len(points) - 1, i + 2)])
        for k in range(steps):
            t = k / steps
            line.append(tuple(.5 * (2 * b[n] + (c[n] - a[n]) * t
                                    + (2 * a[n] - 5 * b[n] + 4 * c[n] - d[n]) * t * t
                                    + (3 * b[n] - a[n] - 3 * c[n] + d[n]) * t ** 3) for n in (0, 1)))
    return line + [points[-1]]


def word(face, out, mat, text="Recipes", size=.076):
    """Back-stitched along each stroke, leaning as the handwriting does."""
    long = sum(LETTERS[c][0] for c in text)
    sewn, pen = [], -long / 2
    for c in text:
        wide, strokes = LETTERS[c]
        for points in strokes:
            line = []
            for px, py in curved(points):
                tx, ty = (pen + px + .22 * (py - .5)) * size, (py - .62) * size
                # On the right it reads down the tab. Turned over, it reads up it.
                line.append((.090 + ty, -tx * face))
            marks = [s for s in along(line + [line[-1]], .0175, .0)] or [(line[0], line[-1])]
            marks.append((marks[-1][1], line[-1]))
            for a, b in marks:
                if math.dist(a, b) > .003:
                    sewn.append(stitched(a, b, face, out, mat, .0050))
        pen += wide
    return sewn


def save(name):
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB",
                              export_apply=True, export_yup=True, export_vertex_color="ACTIVE",
                              export_animations=False)


os.makedirs(OUT, exist_ok=True)
for title, make in (("binding", binding), ("recipe_tab", tab)):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    make()
    print(title, {o.name: len(o.data.polygons) for o in bpy.data.objects})
    save(title)
