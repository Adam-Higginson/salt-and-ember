"""Build the Salt and Ember's name board: two old planks strapped to her side, with
her name cut into them and gilded.

Blender 4.4: blender -b -t 4 -P tools/ship/make_name_board.py

It is made of the same pieces and paints as the ship (make_salt_and_ember.py), so it
ages and comes back with her. In its own space: metres, x along the name, y up, z out
from her side. Only the letters have a paint of their own, NameGilt.
"""
import subprocess
import sys
import tempfile
from math import cos, pi, radians, sin, tau
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector as V
from mathutils.geometry import delaunay_2d_cdt

sys.path.insert(0, str(Path(__file__).resolve().parent))
import make_salt_and_ember as ship  # noqa: E402

FONT = ship.OUT.parents[1] / "fonts/Cinzel-Variable.ttf"
NAME = "SALT AND EMBER"
LONG = 1.93  # the name, end to end
FACE = .1  # how far the planks' face stands off her side
DEEP = .026  # how deep the letters are cut
WALL = .0029  # how far their walls lean out: any more and the two halves of the B's hole meet
SLIPPED = radians(-1.9)  # the after strap has let go a little
PIVOT = V((-.92, .02, 0))


def slip(p):
    """Where a point of the board is now that one end of it has dropped."""
    x, y = p[0] - PIVOT.x, p[1] - PIVOT.y
    return V((PIVOT.x + x * cos(SLIPPED) - y * sin(SLIPPED), PIVOT.y + x * sin(SLIPPED) + y * cos(SLIPPED), p[2]))


def planks():
    part = ship.Part("Board")
    tint = (.8, .8, .82)
    # Not quite the same length, and with a gap between: they were never one tree.
    ship.board(part, slip((-1.13, .098, FACE - .032)), slip((1.09, .1, FACE - .032)), .2, .064, (0, 0, 1),
               "Cedar", tint, .009, .8, .004)
    ship.board(part, slip((-1.1, -.1, FACE - .034)), slip((1.12, -.099, FACE - .034)), .198, .064, (0, 0, 1),
               "Cedar", ship.times(tint, .9), .009, .8, .004)
    part.finish()


def heavy():
    """The game's name font at a heavier weight, which Blender can't ask it for itself.
    Needs fontTools: py -m pip install fonttools."""
    out = Path(tempfile.mkdtemp()) / "name.ttf"
    subprocess.run(["py", "-m", "fontTools.varLib.instancer", str(FONT), "wght=750", "-o", str(out)], check=True)
    return bpy.data.fonts.load(str(out))


def contours():
    """The name in the game's lettering, as closed runs of points centred on nought and
    LONG across. This font builds each letter from pieces that overlap."""
    curve = bpy.data.curves.new("Name", "FONT")
    curve.body, curve.font, curve.fill_mode = NAME, heavy(), "NONE"
    curve.size, curve.space_character, curve.space_word, curve.resolution_u = .3, 1.1, .9, 3
    thing = bpy.data.objects.new("Name", curve)
    bpy.context.collection.objects.link(thing)
    bpy.context.view_layer.update()
    mesh = bpy.data.meshes.new_from_object(thing.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(thing)
    points = np.array([v.co[:2] for v in mesh.vertices])
    low, high = points.min(axis=0), points.max(axis=0)
    points = (points - (low + high) / 2) * LONG / (high[0] - low[0])
    # Each piece's points come in order, but its edges don't say which way they go.
    joined = {tuple(sorted(e.vertices)) for e in mesh.edges}
    out = [[V(points[0])]]
    for i in range(1, len(points)):
        if (i - 1, i) in joined:
            out[-1].append(V(points[i]))
        else:
            out.append([V(points[i])])
    return out


def runs(edges):
    """Edges joined end to end into closed runs."""
    after = {}
    for a, b in edges:
        after.setdefault(a, []).append(b)
    out = []
    while after:
        start = at = next(iter(after))
        run = []
        while at in after:
            run.append(at)
            onward = after[at]
            step = onward.pop()
            if not onward:
                del after[at]
            at = step
            if at == start:
                break
        out.append(run)
    return out


def area(run):
    return sum(a.x * b.y - b.x * a.y for a, b in zip(run, run[1:] + run[:1])) / 2


def filled(pieces):
    """The inside of the pieces as triangles, holes left out: the points, which point
    given each one was (the first, where they meet), and the triangles."""
    points = [p for run in pieces for p in run]
    faces, n = [], 0
    for run in pieces:
        # It only sees faces that turn anticlockwise, holes and all.
        faces.append(list(range(n, n + len(run)))[::1 if area(run) > 0 else -1])
        n += len(run)
    verts, _, tris, own, _, inside = delaunay_2d_cdt(points, [], faces, 1, 1e-6)
    way = [1 if area(run) > 0 else -1 for run in pieces]
    kept = []
    for tri, within in zip(tris, inside):
        if sum(way[i] for i in within) != 0:
            kept.append(tri if area([verts[i] for i in tri]) > 0 else tri[::-1])
    return verts, [o[0] if o else -1 for o in own], kept


def together(pieces):
    """One clean outline round all the pieces, holes turning the other way."""
    verts, _, tris = filled(pieces)
    edges = set()
    for tri in tris:
        for a, b in zip(tri, tri[1:] + tri[:1]):
            if (b, a) in edges:
                edges.remove((b, a))
            else:
                edges.add((a, b))
    return [thinned([V(verts[i]) for i in run]) for run in runs(list(edges))]


def thinned(run, near=.0022):
    """Without the points that crowd each other."""
    out = []
    for p in run:
        if not out or (p - out[-1]).length > near:
            out.append(p)
    return out if (out[0] - out[-1]).length > near else out[:-1]


def grown(run, by):
    """An outline moved out into the wood by so much, or in if by is less than nought."""
    out = []
    for a, p, b in zip(run[-1:] + run[:-1], run, run[1:] + run[:1]):
        one, two = (p - a).normalized(), (b - p).normalized()
        n = V((one.y, -one.x)) + V((two.y, -two.x))
        n = n.normalized() if n.length > .01 else V((one.y, -one.x))
        out.append(p + n * by / max(n.dot(V((one.y, -one.x))), .55))
    return out


def cutter():
    """The name as a chisel: wide at the face of the planks and narrower below."""
    # Which way round a font runs is its own affair: make letters go anticlockwise.
    pieces = contours()
    if sum(area(run) for run in pieces) < 0:
        pieces = [run[::-1] for run in pieces]
    letters = together(pieces)
    points, faces, tops = [], [], []
    for run in letters:
        n, base = len(run), len(points)
        for shape, out in ((run, FACE - DEEP), (grown(run, WALL), FACE), (grown(run, WALL), FACE + .03)):
            points += [slip((p.x, p.y, out)) for p in shape]
        for level in (0, n):
            for i in range(n):
                k = (i + 1) % n
                faces.append((base + level + i, base + level + k, base + level + n + k, base + level + n + i))
        tops.append((run, base))
    # The floor of the cut, and the far end of the chisel.
    index = [(base + k, base + k + 2 * len(run)) for run, base in tops for k in range(len(run))]
    _, own, tris = filled([run for run, _ in tops])
    for tri in tris:
        a, b, c = (index[own[i]] for i in tri)
        faces.append((c[0], b[0], a[0]))
        faces.append((a[1], b[1], c[1]))
    mesh = bpy.data.meshes.new("Name")
    mesh.from_pydata([(p.x, -p.z, p.y) for p in points], [], faces)
    mesh.materials.append(bpy.data.materials["NameGilt"])
    thing = bpy.data.objects.new("Name", mesh)
    bpy.context.collection.objects.link(thing)
    bpy.context.view_layer.objects.active = thing
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    uv, col = mesh.uv_layers.new(name="UVMap"), mesh.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    for loop in mesh.loops:
        p = mesh.vertices[loop.vertex_index].co
        uv.data[loop.index].uv = (p.x / 2, p.z / 2 + p.y / 2)
        col.data[loop.index].color = (.625, .625, .625, 1)
    return thing


def carve():
    name = cutter()
    planks_ = bpy.data.objects["Board"]
    cut = planks_.modifiers.new("Cut", "BOOLEAN")
    cut.object, cut.operation, cut.solver, cut.material_mode = name, "DIFFERENCE", "EXACT", "TRANSFER"
    cut.use_self = True  # the planks bite into each other a little
    planks_.modifiers.move(len(planks_.modifiers) - 1, 0)
    bpy.context.view_layer.objects.active = planks_
    bpy.ops.object.modifier_apply(modifier="Cut")
    bpy.data.objects.remove(name)
    planks_.data.validate(clean_customdata=False)
    planks_.data.set_sharp_from_angle(angle=radians(28))


def scroll(part, side):
    """A carved curl at each end, like the head of a fiddle: it leaves the top edge of
    the planks and winds down and in on itself, getting finer as it goes."""
    eye = V((side * 1.155, .035, 0))
    path, n = [], 40
    for i in range(n + 1):
        t = i / n
        a = pi / 2 - side * t * tau * 1.6
        r = .034 + .118 * (1 - t) ** 1.15
        path.append(slip(eye + V((cos(a) * r, sin(a) * r, FACE - .022 + .03 * t))))
    path.insert(0, slip((side * 1.02, .153, FACE - .03)))
    ship.sweep(part, path, (0, 0, 1), .08, .05, "Cedar", (.8, .79, .8))
    # What it winds round, and the block it's all cut from.
    ship.dish(part, (0, 0, 0), [(.036, -.05, .7), (.034, .012, .9), (.02, .024, 1.0), (0, .028, 1.05)], "Slate", 12)
    turn_last(part, 12 * 3, lambda p: slip(eye) + V((p.x, -p.z, p.y + FACE)))
    ship.board(part, slip((side * 1.08, -.19, FACE - .055)), slip((side * 1.2, .13, FACE - .055)), .15, .05, (0, 0, 1),
               "Cedar", (.5, .5, .53), .02, .8, .01)


def turn_last(part, faces, move):
    """Moves the last faces made, given where each of their points was."""
    points, made = part.bins[part.only][0], part.bins[part.only][1]
    for i in sorted({i for f in made[-faces:] for i in f}):
        x, y, z = points[i]
        p = move(V((x, z, -y)))
        points[i] = (p.x, -p.z, p.y)


def fittings():
    part = ship.Part("Fittings")
    for side in (-1, 1):
        scroll(part, side)
        # The straps are still true to her side: it's the board that has slipped.
        lean = 0 if side < 0 else .035
        x = side * 1.035
        ship.board(part, (x - lean, .222, FACE + .008), (x + lean, -.24, FACE + .008), .052, .016, (0, 0, 1),
                   "Iron", (.95, .95, .95), .005, 1)
        for y in (.214, -.232):
            ship.board(part, (x - lean * y / .275, y, -.02), (x - lean * y / .275, y, FACE + .012), .052, .018, (0, 1, 0),
                       "Iron", (.85, .85, .85), .005, 1)
        for y in (.15, -.15):
            before = len(part.bins[part.only][1])
            ship.dish(part, (0, 0, 0), [(.017, 0, .8), (.013, .01, 1), (0, .013, 1.1)], "Iron", 10)
            at = V((x - lean * y / .275, y, FACE + .015))
            turn_last(part, len(part.bins[part.only][1]) - before, lambda p, at=at: at + V((p.x, -p.z, p.y)))
    part.finish()


def growth():
    """Weed off the lower edge, thickest at the low end, and shells in the corners."""
    part = ship.Part("Overgrowth")
    part.only = "Ghost"
    dice = ship.dice
    for _ in range(15):
        x = dice.triangular(-1.05, 1.1, 1.0)
        ship.strands(part, slip((x, -.2, FACE - .02)), dice.uniform(.08, .3), 3, .05)
    for middle in (V((.99, -.17, 0)), V((-1.0, .16, 0)), V((.3, -.185, 0))):
        for _ in range(dice.randint(6, 10)):
            p = slip(middle + V((dice.gauss(0, .05), dice.gauss(0, .014), FACE)))
            r = .006 + .013 * dice.random() ** 2
            ship.tube(part, [p, p + V((0, 0, r * .9))], [r, r * .45], "Shell", 7, (.9, .9, .88))
    part.finish()


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    ship.make_paints()
    bpy.data.materials.new("NameGilt").use_backface_culling = True
    planks()
    carve()
    fittings()
    growth()
    ship.shadows()
    for thing in bpy.context.collection.objects:
        print(thing.name, sum(len(p.vertices) - 2 for p in thing.data.polygons), "triangles")
    bpy.ops.export_scene.gltf(filepath=str(ship.OUT / "name_board.glb"), export_format="GLB", export_animations=False,
                              export_apply=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False)
