"""The Gullet's armour plate, the pillars and the iron in its throat (#1180):

    blender -b -P tools/gullet/build_props.py

The sculpted plate has a ring on both faces: this keeps the front half, and casts it a whole ring
of its own that hangs from the clasp. The pillar loses its rings, as the game hangs its own.
Writes plate.glb, pillar.glb and iron.glb beside gullet.glb. All face -Y here, +Z in Godot.
"""
import math
import os

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector, noise

ART = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "third_party", "tripo", "gullet"))


def load(name, tris, height):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(ART, "source", name + ".glb"))
    o = next(o for o in bpy.context.scene.objects if o.type == "MESH")
    o.parent = None
    o.data.transform(Matrix.Scale(height, 4) @ Matrix.Rotation(-math.pi / 2, 4, "Z") @ o.matrix_world)
    o.matrix_world = Matrix()
    for other in list(bpy.context.scene.objects):
        if other != o:
            bpy.data.objects.remove(other)
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=2e-5 * height)
    bm.to_mesh(o.data)
    bm.free()
    less = o.modifiers.new("less", "DECIMATE")
    less.ratio = tris / len(o.data.polygons)
    bpy.ops.object.modifier_apply(modifier="less")
    return o


def brass_faces(mesh):
    image = next(n.image for n in mesh.materials[0].node_tree.nodes
                 if n.type == "TEX_IMAGE" and n.image.colorspace_settings.name == "sRGB")
    w, h = image.size
    px = np.empty(w * h * 4, np.float32)
    image.pixels.foreach_get(px)
    px = px.reshape(h, w, 4)
    uv = np.empty(len(mesh.loops) * 2, np.float32)
    mesh.uv_layers[0].data.foreach_get("uv", uv)
    at = uv.reshape(-1, 3, 2).mean(1)
    c = px[(at[:, 1] * h).astype(int) % h, (at[:, 0] * w).astype(int) % w, :3]
    return (c[:, 0] > c[:, 2] * 1.15) & (c[:, 0] > 0.03)


def centres(mesh):
    c = np.empty(len(mesh.polygons) * 3)
    mesh.polygons.foreach_get("center", c)
    return c.reshape(-1, 3)


def keep_faces(o, which, fill=None):
    """Drops the other faces. [fill]: a material to close what that opens, so nothing is hollow."""
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bm.faces.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[bm.faces[i] for i in np.nonzero(~which)[0]], context="FACES")
    if fill:
        o.data.materials.append(fill)
        bm.faces.ensure_lookup_table()
        old = set(bm.faces)
        bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary], sides=0)
        new = [f for f in bm.faces if f not in old]
        for f in new:
            f.material_index = len(o.data.materials) - 1
            f.smooth = False
        bmesh.ops.triangulate(bm, faces=[f for f in new if len(f.verts) > 3])
    bm.to_mesh(o.data)
    bm.free()


def rough_stone():
    m = bpy.data.materials.new("Broken")
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (0.03, 0.045, 0.06, 1)
    b.inputs["Roughness"].default_value = 0.9
    return m


def save(name):
    bpy.ops.export_scene.gltf(filepath=os.path.join(ART, name + ".glb"), export_format="GLB",
                              export_image_format="JPEG", export_jpeg_quality=90, export_tangents=True)
    for o in bpy.context.scene.objects:
        print(name, o.name, len(o.data.polygons), [round(v, 2) for v in o.dimensions], [round(v, 2) for v in o.location])


def plate():
    o = load("plate", 60000, 7.4)
    o.name = "Plate"
    c = centres(o.data)
    brass = brass_faces(o.data)
    print("plate bounds", c.min(0), c.max(0), "brass", brass.sum(), c[brass].min(0), c[brass].max(0))
    # The ring hangs about a third of the way up. The barnacles are brass coloured too, so look there.
    near = brass & (c[:, 1] < -0.9) & (np.hypot(c[:, 0] + 0.1, c[:, 2] - 2.47) < 1.05)
    low, high = c[near].min(0), c[near].max(0)
    middle_x, middle_z = (low[0] + high[0]) / 2, low[2] + (high[0] - low[0]) / 2
    print("plate ring", middle_x, middle_z, low, high)
    far = np.hypot(c[:, 0] - middle_x, c[:, 2] - middle_z)
    is_ring = near & (far < 0.93) & (far > 0.5)
    # The sculpted one is bitten through, and it is what the player looks at most: this is cast whole.
    bpy.ops.mesh.primitive_torus_add(major_radius=0.74, minor_radius=0.15, major_segments=40, minor_segments=12,
                                     rotation=(math.pi / 2, 0, 0), location=(middle_x, 0.5 * (low[1] + high[1]), middle_z))
    ring = bpy.context.object
    ring.name = "Ring"
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for v in ring.data.vertices:
        # Beaten, and worn thin at the top where it hangs.
        v.co += v.normal * (noise.noise(v.co * 4.0) * 0.035 - 0.03 * max(0.0, v.co.z - middle_z))
    bpy.ops.object.shade_smooth()
    brass_look = bpy.data.materials.new("Brass")
    brass_look.use_nodes = True
    shine = brass_look.node_tree.nodes["Principled BSDF"]
    shine.inputs["Base Color"].default_value = (0.5, 0.3, 0.085, 1)
    shine.inputs["Metallic"].default_value = 0.75
    shine.inputs["Roughness"].default_value = 0.42
    ring.data.materials.append(brass_look)
    keep_faces(o, (c[:, 1] < 0.15) & ~is_ring, fill=rough_stone())
    # Its middle goes to the origin, and the ring turns about its own top.
    middle = Vector((middle_x, 0, middle_z))
    o.data.transform(Matrix.Translation(-middle))
    hinge = Vector((middle_x, 0.5 * (low[1] + high[1]), middle_z + 0.72))
    ring.data.transform(Matrix.Translation(-hinge))
    ring.location = hinge - middle
    save("plate")


def pillar():
    o = load("pillar", 24000, 8.0)
    o.name = "Pillar"
    c = centres(o.data)
    # Its rings left holes right through it. The sides have none, so they stand in for the faces.
    wide = (c[:, 0].max() - c[:, 0].min()) / (c[:, 1].max() - c[:, 1].min())
    o.data.transform(Matrix.Diagonal((1 / wide, 1, 1, 1)))
    quarters = []
    for side in range(4):
        q = bpy.data.objects.new(f"Quarter{side}", o.data.copy())
        bpy.context.scene.collection.objects.link(q)
        bm = bmesh.new()
        bm.from_mesh(q.data)
        # The quarter facing +X, or -X for every other one.
        s = 1 if side < 2 else -1
        for n in (Vector((s, 1, 0)), Vector((s, -1, 0))):
            bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 0), plane_no=n, clear_inner=True)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])
        bm.to_mesh(q.data)
        bm.free()
        q.data.transform(Matrix.Rotation(math.pi / 2 * (side % 2), 4, "Z"))
        quarters.append(q)
    bpy.data.objects.remove(o)
    for q in quarters:
        q.select_set(True)
    bpy.context.view_layer.objects.active = quarters[0]
    bpy.ops.object.join()
    quarters[0].name = "Pillar"
    save("pillar")


def iron():
    """A wheel of old iron across the throat, grown over, with the ring to pull at its hub."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mat = bpy.data.materials.new("Iron")
    mat.use_nodes = True
    b = mat.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (0.07, 0.06, 0.055, 1)
    b.inputs["Metallic"].default_value = 0.6
    b.inputs["Roughness"].default_value = 0.6
    brass = mat.copy()
    brass.name = "Brass"
    brass.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.5, 0.33, 0.1, 1)
    parts = []

    def part(material):
        o = bpy.context.object
        o.data.materials.append(material)
        parts.append(o)
        return o
    turn = (math.pi / 2, 0, 0)
    for big, small, y in ((2.55, 0.2, 0.0), (1.25, 0.16, -0.12)):
        bpy.ops.mesh.primitive_torus_add(major_radius=big, minor_radius=small, major_segments=48, minor_segments=8, rotation=turn, location=(0, y, 0))
        part(mat)
    for i in range(6):
        a = math.tau * i / 6 + 0.26
        bpy.ops.mesh.primitive_cube_add(size=1)
        bar = part(mat)
        reach = 3.3 if i % 2 else 2.55
        bar.matrix_world = Matrix.Rotation(a, 4, "Y") @ Matrix.Translation((0, 0.0, (1.2 + reach) / 2)) @ Matrix.Diagonal((0.3, 0.2, reach - 1.1, 1))
        for far in (1.35, 2.5):
            bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=6, radius=0.13)
            part(mat).matrix_world = Matrix.Rotation(a, 4, "Y") @ Matrix.Translation((0, -0.16, far))
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts:
        o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    wheel = bpy.context.object
    wheel.name = "Plate"
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bevel = wheel.modifiers.new("b", "BEVEL")
    bevel.width = 0.03
    bevel.segments = 2
    bpy.ops.object.modifier_apply(modifier="b")
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(40))
    bpy.ops.mesh.primitive_torus_add(major_radius=0.86, minor_radius=0.15, major_segments=40, minor_segments=10, rotation=turn)
    ring = bpy.context.object
    ring.name = "Ring"
    ring.data.materials.append(brass)
    bpy.ops.object.transform_apply(rotation=True)
    bpy.ops.object.shade_smooth()
    ring.data.transform(Matrix.Translation((0, 0, -0.86)))
    ring.location = (0, -0.4, 0.86)
    save("iron")


plate()
pillar()
iron()
