"""The herring as it is being filleted, cut from the whole fish, so each cut at the board shows.

    blender -b --factory-startup --python tools/cooking/herring_stages.py -- HERRING_GLB OUT_FOLDER

headless.glb   the head off, lying just clear of the body
opened.glb     the top side lifted off and turned over beside the rest, the pale flesh and the bone up
fillet.glb     the fillet on its own, lying flat along X with its flesh up

Both keep the whole fish's bounds (two specks at its corners), so the game fits them exactly as
it fits the whole one and nothing jumps. The fish lies along Y in Blender, its sides facing X.
"""

import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

# How far back from the snout the head comes off, as a share of the length.
NECK = 0.23


def load(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=path)
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    bpy.context.view_layer.objects.active = meshes[0]
    for o in meshes:
        o.select_set(True)
    if len(meshes) > 1:
        bpy.ops.object.join()
    fish = bpy.context.view_layer.objects.active
    world = fish.matrix_world.copy()
    fish.parent = None
    fish.data.transform(world)
    fish.matrix_world = Matrix.Identity(4)
    for o in list(bpy.context.scene.objects):
        if o != fish:
            bpy.data.objects.remove(o)
    return fish


def paint(name, colour, rough=0.55):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*colour, 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    return m


def half(source, point, normal, face, name):
    """What of `source` is on the side of the plane away from `normal`, closed with `face`."""
    o = source.copy()
    o.data = source.data.copy()
    o.name = name
    bpy.context.scene.collection.objects.link(o)
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    cut = bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:],
                                 plane_co=point, plane_no=normal, clear_outer=True)
    edges = [e for e in cut["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
    before = set(bm.faces)
    bmesh.ops.holes_fill(bm, edges=edges, sides=0)
    o.data.materials.append(face)
    index = len(o.data.materials) - 1
    for f in set(bm.faces) - before:
        f.material_index = index
    bm.to_mesh(o.data)
    bm.free()
    return o


def strip(name, points, width, material):
    """A flat ribbon through `points`, facing +X."""
    bm = bmesh.new()
    sides = [(bm.verts.new(p + Vector((0, 0, width / 2))), bm.verts.new(p - Vector((0, 0, width / 2))))
             for p in points]
    for (a, b), (c, d) in zip(sides, sides[1:]):
        bm.faces.new((a, b, d, c))
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(material)
    o = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(o)
    return o


def specks(low, high, material):
    bm = bmesh.new()
    for corner in (low, high):
        verts = [bm.verts.new(corner + Vector(v)) for v in ((0, 0, 0), (1e-5, 0, 0), (0, 1e-5, 0))]
        bm.faces.new(verts)
    mesh = bpy.data.meshes.new("Bounds")
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(material)
    bpy.context.scene.collection.objects.link(bpy.data.objects.new("Bounds", mesh))


def bounds(o):
    pts = [v.co for v in o.data.vertices]
    return Vector(map(min, *pts)), Vector(map(max, *pts))


def head_end(fish):
    """-1 or 1: which way along Y the head is. The tail's end is thin from side to side."""
    low, high = bounds(fish)
    length = high.y - low.y

    def thickness(a, b):
        xs = [v.co.x for v in fish.data.vertices if a <= (v.co.y - low.y) / length <= b]
        return max(xs) - min(xs)

    return -1 if thickness(0.05, 0.2) > thickness(0.8, 0.95) else 1


def make(source_path, out, stage):
    fish = load(source_path)
    low, high = bounds(fish)
    length = high.y - low.y
    thick = high.x - low.x
    way = head_end(fish)
    snout = low.y if way < 0 else high.y
    neck = Vector((0, snout - way * length * NECK, 0))
    flesh = paint("Flesh", (0.80, 0.42, 0.34) if stage != "fillet" else (0.66, 0.27, 0.20), 0.7)
    pale = paint("Grain", (0.93, 0.66, 0.52), 0.7)
    bone = paint("Bone", (0.91, 0.84, 0.69))
    body = half(fish, neck, Vector((0, way, 0)), flesh, "Body")
    head = half(fish, neck, Vector((0, -way, 0)), flesh, "Head")
    # Just off the blade's line, and rolled a little away, so it reads as cut off.
    head.location.y = way * length * 0.055
    if stage == "headless":
        pass
    elif stage == "fillet":
        middle = (low.x + high.x) / 2
        only = half(body, Vector((middle, 0, 0)), Vector((1, 0, 0)), flesh, "Fillet")
        # No tail and no fins on a fillet.
        tail = Vector((0, snout - way * length * 0.84, 0))
        only = half(only, tail, Vector((0, -way, 0)), flesh, "Fillet_tail")
        span, centre = high.z - low.z, (low.z + high.z) / 2
        for up in (1, -1):
            only = half(only, Vector((0, 0, centre + up * span * 0.3)), Vector((0, 0, up)), flesh, "Fillet_fins")
        for o in [o for o in bpy.context.scene.objects if o.name.startswith("Fillet") and o != only]:
            bpy.data.objects.remove(o)
        for o in (body, head):
            bpy.data.objects.remove(o)
        # The grain of the flesh: a seam down the middle and the muscle's chevrons, so it
        # reads as fish and not as a pale lump under the kitchen lamp.
        x = middle + thick * 0.012
        start = neck.y - way * length * 0.015
        seam = [Vector((x, start - way * length * 0.56 * i / 8, centre)) for i in range(9)]
        grain = [strip("Seam", seam, span * 0.035, pale)]
        for i, p in enumerate(seam[1:-1]):
            reach = span * 0.22 * (1 - i / 11)
            for up in (1, -1):
                tip = p + Vector((0, -way * length * 0.05, up * reach))
                grain.append(strip("Grain", [p, tip], span * 0.018, pale))
        # The cut face is +X: stand it up (+Z), then lay the length along X.
        only.data.transform(Matrix.Translation(-Vector((middle, 0, 0))))
        only.data.transform(Matrix.Rotation(-1.5707963, 4, "Y"))
        only.data.transform(Matrix.Rotation(1.5707963 * way, 4, "Z"))
        for o in grain:
            o.data.transform(Matrix.Translation(-Vector((middle, 0, 0))))
            o.data.transform(Matrix.Rotation(-1.5707963, 4, "Y"))
            o.data.transform(Matrix.Rotation(1.5707963 * way, 4, "Z"))
        low_o, high_o = bounds(only)
        for o in [only] + grain:
            o.data.transform(Matrix.Translation(-(low_o + high_o) / 2))
    else:
        middle = (low.x + high.x) / 2
        under = half(body, Vector((middle, 0, 0)), Vector((1, 0, 0)), flesh, "Under")
        top = half(body, Vector((middle, 0, 0)), Vector((-1, 0, 0)), flesh, "Top")
        bpy.data.objects.remove(body)
        # Turned over about the back (+Z) so that its cut face looks up beside the other.
        span = high.z - low.z
        top.data.transform(Matrix.Translation((-middle, 0, -high.z)))
        top.data.transform(Matrix.Rotation(3.14159265, 4, "Y"))
        top.data.transform(Matrix.Translation((middle, 0, high.z + span * 0.06)))
        low_top, _ = bounds(top)
        top.data.transform(Matrix.Translation((low.x - low_top.x, 0, 0)))
        # The backbone left on the under side, with its ribs.
        _, high_under = bounds(under)
        x = high_under.x + thick * 0.04
        start = neck.y - way * length * 0.02
        spine = [Vector((x, start - way * length * 0.60 * i / 8, (low.z + high.z) / 2)) for i in range(9)]
        strip("Spine", spine, span * 0.06, bone)
        for i, p in enumerate(spine[:-2]):
            for up in (1, -1):
                reach = span * 0.26 * (1 - i / 9)
                tip = p + Vector((0, -way * length * 0.045, up * reach))
                strip("Rib", [p, tip], span * 0.02, bone)
    bpy.data.objects.remove(fish)
    if stage != "fillet":
        specks(low, high, bone)
    bpy.ops.export_scene.gltf(filepath=os.path.join(out, stage + ".glb"), export_format="GLB")
    print("MADE", stage, "head at", way)


def main():
    source, out = [os.path.abspath(p) for p in sys.argv[sys.argv.index("--") + 1:]]
    os.makedirs(out, exist_ok=True)
    for stage in ("headless", "opened", "fillet"):
        make(source, out, stage)


main()
