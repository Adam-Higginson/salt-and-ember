"""Cuts a pot, barrel or crate into the pieces it breaks into (#1209).

    blender -b -P tools/props/break_up.py -- <kind> <source .glb or .fbx> <out.glb> <w> <h> <d> [inside]

<kind> is pot, barrel or crate. The .glb holds the model whole ("Whole") and its
pieces ("Piece_00" and on), which fit together exactly where the whole one stands and
share its picture. Each piece's origin is its own middle, so it tumbles about it. The
faces where it snapped get a plain material: bare clay, or raw wood. "inside" gives a pot bare clay walls within too, for a generated model whose own
inside came out wrong.

The game does the breaking: the pieces are loose bodies there (scripts/props/breakable.gd).
"""

import math
import random
import sys

import bmesh
import bpy
from mathutils import Vector

CLAY = (0.50, 0.20, 0.09, 1.0)
WOOD = (0.36, 0.15, 0.05, 1.0)


def load(source):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    if source.lower().endswith(".fbx"):
        bpy.ops.import_scene.fbx(filepath=source)
    else:
        bpy.ops.import_scene.gltf(filepath=source)
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    bpy.ops.object.select_all(action="DESELECT")
    for o in meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    if len(meshes) > 1:
        bpy.ops.object.join()
    whole = bpy.context.view_layer.objects.active
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for o in list(bpy.context.scene.objects):
        if o != whole:
            bpy.data.objects.remove(o)
    return whole


def fit(whole, size):
    """Into [size] (w, h, d), standing on the origin. Blender's up is z."""
    points = [v.co for v in whole.data.vertices]
    low = Vector(min(p[i] for p in points) for i in range(3))
    high = Vector(max(p[i] for p in points) for i in range(3))
    span = high - low
    scale = min(size[0] / span.x, size[2] / span.y, size[1] / span.z)
    middle = Vector(((low.x + high.x) / 2, (low.y + high.y) / 2, low.z))
    for v in whole.data.vertices:
        v.co = (v.co - middle) * scale
    # Glued along its seams, or the cuts can't tell inside from out.
    bm = bmesh.new()
    bm.from_mesh(whole.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0004)
    open_edges = sum(1 for e in bm.edges if not e.is_manifold)
    bm.to_mesh(whole.data)
    bm.free()
    print("FITTED", [round(s * scale, 3) for s in span], "open edges", open_edges)
    return span * scale


def solid(name, corners):
    """A closed block from its corners: their hull."""
    bm = bmesh.new()
    for c in corners:
        bm.verts.new(c)
    bmesh.ops.convex_hull(bm, input=bm.verts)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    block = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(block)
    return block


def box(low, high):
    return solid("cell", [(x, y, z) for x in (low[0], high[0]) for y in (low[1], high[1])
                          for z in (low[2], high[2])])


def cells_round(seeds, reach):
    """Every point nearest each seed: how things really crack."""
    cells = []
    for i, seed in enumerate(seeds):
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=reach * 2)
        for j, other in enumerate(seeds):
            if i == j:
                continue
            cut = bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:],
                                         plane_co=(seed + other) / 2, plane_no=other - seed,
                                         clear_outer=True)
            edges = [e for e in cut["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
            if edges:
                bmesh.ops.contextual_create(bm, geom=edges)
        corners = [v.co.copy() for v in bm.verts]
        bm.free()
        cells.append(solid("cell", corners))
    return cells


def pot_cells(size, rng):
    radius = max(size.x, size.y) / 2
    seeds = [Vector((0, 0, 0))]
    for height, count, out in ((0.28, 3, 0.8), (0.58, 4, 1.0), (0.93, 4, 0.85)):
        turn = rng.uniform(0, math.tau)
        for i in range(count):
            angle = turn + math.tau * (i + rng.uniform(-0.2, 0.2)) / count
            seeds.append(Vector((math.cos(angle) * radius * out, math.sin(angle) * radius * out,
                                 size.z * (height + rng.uniform(-0.07, 0.07)))))
    return cells_round(seeds, size.z * 2)


def barrel_cells(size, rng):
    """Ten staves, some snapped across, and the two ends."""
    wide = max(size.x, size.y)
    inner = min(size.x, size.y) * 0.36
    cells = []
    turn = 0.17
    for i in range(10):
        a, b = (turn + math.tau * (i + k) / 10 for k in (0, 1))
        ring = [(math.cos(a) * inner, math.sin(a) * inner), (math.cos(b) * inner, math.sin(b) * inner),
                (math.cos(a) * wide, math.sin(a) * wide), (math.cos(b) * wide, math.sin(b) * wide)]
        cuts = [-0.1, size.z + 0.1]
        tilt = 0.0
        if i % 3 == 0:
            cuts.insert(1, size.z * rng.uniform(0.38, 0.62))
            tilt = rng.uniform(0.03, 0.07)
        for low, high in zip(cuts, cuts[1:]):
            cells.append(solid("cell",
                               [(x, y, low + (tilt * (1 if k % 2 else -1) if low > 0 else 0))
                                for k, (x, y) in enumerate(ring)]
                               + [(x, y, high + (tilt * (1 if k % 2 else -1) if high < size.z else 0))
                                  for k, (x, y) in enumerate(ring)]))
    core = [(math.cos(math.tau * i / 10 + turn) * inner, math.sin(math.tau * i / 10 + turn) * inner)
            for i in range(10)]
    for low, high in ((-0.1, size.z * 0.12), (size.z * 0.88, size.z + 0.1)):
        cells.append(solid("cell", [(x, y, z) for x, y in core for z in (low, high)]))
    return cells


def crate_cells(size, rng):
    """Three planks a side, two each for top and bottom."""
    x, y, z = size.x / 2, size.y / 2, size.z
    t = 0.13 * size.x
    far = 0.2
    cells = []
    for side in (-1, 1):
        edges = [-0.1, z * rng.uniform(0.3, 0.36), z * rng.uniform(0.63, 0.7), z + 0.1]
        for low, high in zip(edges, edges[1:]):
            cells.append(box((-x - far, min(side * (y - t), side * (y + far)), low),
                             (x + far, max(side * (y - t), side * (y + far)), high)))
            cells.append(box((min(side * (x - t), side * (x + far)), -y + t, low),
                             (max(side * (x - t), side * (x + far)), y - t, high)))
        low, high = (-0.1, t) if side < 0 else (z - t, z + 0.1)
        for a, b in ((-x + t, 0), (0, x - t)):
            cells.append(box((a, -y + t, low), (b, y - t, high)))
    return cells


def bare_inside(whole, size, raw):
    """Bare clay within, from just under the rim down."""
    whole.data.materials.append(raw)
    for face in whole.data.polygons:
        out = Vector((face.center.x, face.center.y, 0))
        inward = face.normal.dot(out.normalized()) < -0.15
        floor = face.normal.z > 0.5 and out.length < size.x * 0.33
        if face.center.z < size.z * 0.9 and (inward or floor):
            face.material_index = len(whole.data.materials) - 1


def cut(whole, cell, raw, name):
    cell.data.materials.append(raw)
    piece = whole.copy()
    piece.data = whole.data.copy()
    piece.name = name
    bpy.context.collection.objects.link(piece)
    boolean = piece.modifiers.new("cut", "BOOLEAN")
    boolean.operation = "INTERSECT"
    boolean.solver = "EXACT"
    boolean.use_hole_tolerant = True
    boolean.material_mode = "TRANSFER"
    boolean.object = cell
    bpy.context.view_layer.objects.active = piece
    bpy.ops.object.select_all(action="DESELECT")
    piece.select_set(True)
    bpy.ops.object.modifier_apply(modifier="cut")
    bpy.data.objects.remove(cell)
    if len(piece.data.polygons) < 4:
        bpy.data.objects.remove(piece)
        return None
    bpy.ops.object.origin_set(type="ORIGIN_GEOMETRY", center="BOUNDS")
    return piece


def main():
    kind, source, out, w, h, d, *more = sys.argv[sys.argv.index("--") + 1:]
    rng = random.Random(out.replace("\\", "/").split("/")[-1])
    whole = load(source)
    whole.name = "Whole"
    size = fit(whole, (float(w), float(h), float(d)))
    raw = bpy.data.materials.new("Raw")
    raw.use_nodes = True
    shade = raw.node_tree.nodes["Principled BSDF"]
    shade.inputs["Base Color"].default_value = CLAY if kind == "pot" else WOOD
    shade.inputs["Roughness"].default_value = 0.95
    if "inside" in more:
        bare_inside(whole, size, raw)
    cells = {"pot": pot_cells, "barrel": barrel_cells, "crate": crate_cells}[kind](size, rng)
    pieces = [p for i, c in enumerate(cells) if (p := cut(whole, c, raw, f"Piece_{i:02d}"))]
    for p in pieces:
        print("PIECE", p.name, [round(v, 3) for v in p.dimensions], len(p.data.polygons))
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=out, use_selection=True, export_image_format="JPEG",
                              export_apply=True)
    print("DONE", len(pieces), "pieces", out)


main()
