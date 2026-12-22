"""Small parts for modelling props by script in Blender (#834).

Everything is measured in metres with Z up and written as a .glb. The vertex
colours carry each part's colour, a little mottling, rubbed edges and dark
corners. The brush strokes are painted pictures that scripts/art/painted_prop.gd
lays over them, in the space `paint` keeps for each part in its two UVs. A part
with a picture of its own (`picture`, `wrap`) keeps that instead.
"""
import math
import random

import bmesh
import bpy
from mathutils import Matrix, Vector, noise
from mathutils.bvhtree import BVHTree


def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def coat(name, colour, rough=0.85, metal=0.0, glow=0.0):
    """A painted material: the vertex colours carry the paint."""
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    m.diffuse_color = (*colour, 1)
    tree = m.node_tree
    face = tree.nodes["Principled BSDF"]
    face.inputs["Roughness"].default_value = rough
    face.inputs["Metallic"].default_value = metal
    paint = tree.nodes.new("ShaderNodeVertexColor")
    paint.layer_name = "Col"
    tree.links.new(paint.outputs["Color"], face.inputs["Base Color"])
    if glow:
        face.inputs["Emission Color"].default_value = (*colour, 1)
        face.inputs["Emission Strength"].default_value = glow
    m["paint"] = colour
    return m


def picture(name, path, rough=0.85, metal=0.0, tint=(1, 1, 1)):
    """A material with a painted picture of its own, laid on with `wrap`."""
    m = coat(name, tint, rough, metal)
    tree = m.node_tree
    face = tree.nodes["Principled BSDF"]
    image = tree.nodes.new("ShaderNodeTexImage")
    image.image = bpy.data.images.load(path, check_existing=True)
    both = tree.nodes.new("ShaderNodeMix")
    both.data_type, both.blend_type = "RGBA", "MULTIPLY"
    both.inputs["Factor"].default_value = 1
    paint = next(n for n in tree.nodes if n.type == "VERTEX_COLOR")
    tree.links.new(image.outputs["Color"], both.inputs["A"])
    tree.links.new(paint.outputs["Color"], both.inputs["B"])
    tree.links.new(both.outputs["Result"], face.inputs["Base Color"])
    m["pictured"] = True
    return m


def wrap(ob, where):
    """Lays a part's picture: [where] takes a corner's place and the middle of its
    face, and answers how far across and up the picture that is (0 to 1)."""
    me = ob.data
    layer = me.uv_layers.get("UVMap") or me.uv_layers.new(name="UVMap")
    for poly in me.polygons:
        for i in poly.loop_indices:
            layer.data[i].uv = where(me.vertices[me.loops[i].vertex_index].co, poly.center)
    return ob


def around(co, centre):
    """How far round Z a corner is, 0 to 1, the same side of the join as its face."""
    a = math.atan2(centre.y, centre.x)
    if co.x * co.x + co.y * co.y > 1e-10:
        turn = math.atan2(co.y, co.x) - a
        a += (turn + math.pi) % math.tau - math.pi
    return a / math.tau + .5


def own_space(ob):
    """Keeps where each corner is in its own part, its longest side last, for the
    strokes to be laid in. Every part starts somewhere else in the picture."""
    me = ob.data
    if any(m.get("pictured") for m in me.materials):
        return
    own_space.parts += 1
    luck = random.Random(own_space.parts * 7919)
    start = [luck.uniform(0, 7) for _ in range(3)]
    spans = [max(v.co[i] for v in me.vertices) - min(v.co[i] for v in me.vertices) for i in range(3)]
    long = spans.index(max(spans))
    axes = [i for i in range(3) if i != long] + [long]
    flat = me.uv_layers.get("UVMap") or me.uv_layers.new(name="UVMap")
    deep = me.uv_layers.get("Deep") or me.uv_layers.new(name="Deep")
    for loop in me.loops:
        p = [me.vertices[loop.vertex_index].co[a] + start[i] for i, a in enumerate(axes)]
        flat.data[loop.index].uv = (p[0], p[1])
        deep.data[loop.index].uv = (p[2], 0)


own_space.parts = 0


def rubbed(me):
    """How far each corner sticks out (above 0) or lies in a fold (below)."""
    out = [0.0] * len(me.vertices)
    count = [0] * len(me.vertices)
    for e in me.edges:
        a, b = (me.vertices[i] for i in e.vertices)
        d = b.co - a.co
        if d.length < 1e-7:
            continue
        d.normalize()
        out[a.index] -= d.dot(a.normal)
        out[b.index] += d.dot(b.normal)
        count[a.index] += 1
        count[b.index] += 1
    return [o / c if c else 0.0 for o, c in zip(out, count)]


def hexed(code):
    """A colour written the way a palette is, as the linear light Blender keeps."""
    out = []
    for i in (0, 2, 4):
        c = int(code.lstrip("#")[i:i + 2], 16) / 255
        out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
    return tuple(out)


def thing(name, verts, faces, material, smooth=True):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], faces)
    me.materials.append(material)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    tidy(ob, smooth)
    return ob


def tidy(ob, smooth=True):
    b = bmesh.new()
    b.from_mesh(ob.data)
    bmesh.ops.remove_doubles(b, verts=b.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(b, faces=b.faces)
    for f in b.faces:
        f.smooth = smooth
    b.to_mesh(ob.data)
    b.free()


def lathe(name, profile, material, sides=28, wobble=0.0, seed=0, smooth=True):
    """Turns a [(radius, height)] outline about Z. A radius of 0 closes it."""
    verts, faces = [], []
    for r, z in profile:
        for i in range(sides):
            a = math.tau * i / sides
            k = 1 + wobble * noise.noise(Vector((math.cos(a) * 1.7 + seed, math.sin(a) * 1.7, z * 9)))
            verts.append((r * k * math.cos(a), r * k * math.sin(a), z))
    for j in range(len(profile) - 1):
        for i in range(sides):
            n = (i + 1) % sides
            faces.append((j * sides + i, j * sides + n, (j + 1) * sides + n, (j + 1) * sides + i))
    return thing(name, verts, faces, material, smooth)


def sweep(name, path, radii, material, sides=12, flat=1.0, wobble=0.0, seed=0, caps=True):
    """A tube along points. [flat] squashes it across its second axis."""
    path = [Vector(p) for p in path]
    radii = radii if isinstance(radii, (list, tuple)) else [radii] * len(path)
    verts, faces = [], []
    ahead = (path[1] - path[0]).normalized()
    side = ahead.orthogonal().normalized()
    for j, p in enumerate(path):
        t = (path[min(j + 1, len(path) - 1)] - path[max(j - 1, 0)]).normalized()
        side = (side - t * side.dot(t)).normalized()
        other = t.cross(side)
        for i in range(sides):
            a = math.tau * i / sides
            k = 1 + wobble * noise.noise(Vector((math.cos(a) * 2 + seed, math.sin(a) * 2, j * 0.7)))
            verts.append(p + (side * math.cos(a) + other * math.sin(a) * flat) * radii[j] * k)
    n = len(path)
    for j in range(n - 1):
        for i in range(sides):
            k = (i + 1) % sides
            faces.append((j * sides + i, j * sides + k, (j + 1) * sides + k, (j + 1) * sides + i))
    if caps:
        faces.append(tuple(range(sides))[::-1])
        faces.append(tuple((n - 1) * sides + i for i in range(sides)))
    return thing(name, verts, faces, material)


def curve(points, steps=8):
    """A smooth line through points."""
    p = [Vector(q) for q in points]
    p = [p[0] * 2 - p[1]] + p + [p[-1] * 2 - p[-2]]
    out = []
    for i in range(1, len(p) - 2):
        for s in range(steps):
            t = s / steps
            out.append(0.5 * (2 * p[i] + (p[i + 1] - p[i - 1]) * t
                    + (2 * p[i - 1] - 5 * p[i] + 4 * p[i + 1] - p[i + 2]) * t * t
                    + (3 * p[i] - p[i - 1] - 3 * p[i + 1] + p[i + 2]) * t ** 3))
    out.append(p[-2])
    return out


def block(name, size, material, at=(0, 0, 0), bevel=0.012, rough=0.0, cuts=0, seed=0, turn=0.0):
    """A hewn block: bevelled, and knocked out of true by [rough] metres."""
    b = bmesh.new()
    bmesh.ops.create_cube(b, size=1)
    bmesh.ops.scale(b, vec=size, verts=b.verts)
    if cuts:
        bmesh.ops.subdivide_edges(b, edges=b.edges, cuts=cuts, use_grid_fill=True)
    if bevel:
        sharp = [e for e in b.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > 0.5]
        bmesh.ops.bevel(b, geom=sharp, offset=bevel, segments=2, affect="EDGES", profile=0.6)
    for v in b.verts:
        q = v.co * 3.1 + Vector((seed * 7.3, seed * 1.7, seed * 4.1))
        v.co += Vector(noise.noise_vector(q)) * rough
    me = bpy.data.meshes.new(name)
    b.to_mesh(me)
    b.free()
    me.materials.append(material)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    ob.matrix_world = Matrix.Translation(at) @ Matrix.Rotation(turn, 4, "Z")
    tidy(ob)
    return ob


def balls(name, spots, material, voxel=0.0035, smooth=4, keep=1.0):
    """Melts [(point, radius)] into one soft body: hands, dough, cloth bundles."""
    b = bmesh.new()
    for p, r in spots:
        bmesh.ops.create_icosphere(b, subdivisions=2, radius=r, matrix=Matrix.Translation(p))
    me = bpy.data.meshes.new(name)
    b.to_mesh(me)
    b.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    me.materials.append(material)
    mods = [("REMESH", {"mode": "VOXEL", "voxel_size": voxel, "use_smooth_shade": True}),
            ("SMOOTH", {"factor": 0.5, "iterations": smooth})]
    if keep < 1:
        mods.append(("DECIMATE", {"ratio": keep}))
    for kind, values in mods:
        m = ob.modifiers.new(kind, kind)
        for k, v in values.items():
            setattr(m, k, v)
    apply(ob)
    tidy(ob)
    return ob


def apply(ob):
    deps = bpy.context.evaluated_depsgraph_get()
    done = bpy.data.meshes.new_from_object(ob.evaluated_get(deps))
    ob.modifiers.clear()
    ob.data = done


def move(ob, at=(0, 0, 0), turn=(0, 0, 0), size=1.0):
    m = Matrix.Translation(at)
    for axis, a in zip("XYZ", turn):
        m = m @ Matrix.Rotation(a, 4, axis)
    ob.data.transform(m @ Matrix.Scale(size, 4) if not isinstance(size, (tuple, list))
            else m @ Matrix.Diagonal((*size, 1)))
    if not isinstance(size, (tuple, list)) or min(size) > 0:
        return ob
    ob.data.flip_normals()
    return ob


def paint(ob, mottle=0.16, scale=9.0, shade=None, seed=0):
    """Lays the paint on: the coat's colour, mottled, darker low and in folds.
    [shade] takes (point, normal) and answers a number to multiply by, or a
    colour to use instead."""
    me = ob.data
    layer = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT") \
            if "Col" not in me.color_attributes else me.color_attributes["Col"]
    base = {}
    for poly in me.polygons:
        for v in poly.vertices:
            base[v] = me.materials[poly.material_index]["paint"]
    for v in me.vertices:
        c = Vector(base.get(v.index, (1, 1, 1)))
        p = ob.matrix_basis @ v.co
        q = p * scale + Vector((seed, 0, 0))
        k = 1 + mottle * (noise.noise(q) + 0.5 * noise.noise(q * 2.7))
        if shade is not None:
            s = shade(p, v.normal)
            if isinstance(s, (int, float)):
                k *= s
            else:
                c = Vector(s)
        layer.data[v.index].color = (*[max(0.0, x * k) for x in c], 1)
    me.color_attributes.active_color = layer
    me.color_attributes.render_color_index = 0
    wear = rubbed(me)
    for v in me.vertices:
        # Rubbed in patches, not ruled along every edge.
        worn = wear[v.index] - .1
        worn *= .55 + .9 * max(0, noise.noise((ob.matrix_basis @ v.co) * 6 + Vector((seed, 3, 0))) + .4)
        k = 1 + .9 * min(.5, max(0, worn)) - .7 * min(.6, max(0, -worn - .15))
        c = layer.data[v.index].color
        layer.data[v.index].color = (c[0] * k, c[1] * k, c[2] * k * (1 - .06 * (k > 1)), 1)
    own_space(ob)
    return ob


def joined(name, obs):
    """One object out of many, keeping each part's material."""
    b = bmesh.new()
    mats = []
    out = bpy.data.meshes.new(name)
    for ob in obs:
        for m in ob.data.materials:
            if m not in mats:
                mats.append(m)
    for m in mats:
        out.materials.append(m)
    for ob in obs:
        me = ob.data.copy()
        me.transform(ob.matrix_basis)  # matrix_world lags behind a set location
        slots = [mats.index(m) for m in ob.data.materials]
        for p in me.polygons:
            p.material_index = slots[p.material_index]
        b.from_mesh(me)
    b.to_mesh(out)
    b.free()
    for ob in obs:
        bpy.data.objects.remove(ob)
    done = bpy.data.objects.new(name, out)
    bpy.context.scene.collection.objects.link(done)
    return done


def shade_corners(reach, depth=.75, rays=20):
    """Darkens what is hemmed in, by looking [reach] metres out of every corner."""
    luck = random.Random(5)
    ways = []
    for i in range(rays):
        up = (i + .5) / rays
        a, r = i * 2.39996, math.sqrt(1 - up * up)
        ways.append(Vector((r * math.cos(a), r * math.sin(a), up)))
    bodies = [ob for ob in bpy.data.objects if ob.type == "MESH"]
    points, faces = [], []
    for ob in bodies:
        n = len(points)
        points += [ob.matrix_basis @ v.co for v in ob.data.vertices]
        faces += [tuple(n + i for i in p.vertices) for p in ob.data.polygons]
    tree = BVHTree.FromPolygons(points, faces)
    for ob in bodies:
        layer = ob.data.color_attributes["Col"]
        for v in ob.data.vertices:
            n = v.normal
            side = n.orthogonal().normalized()
            side.rotate(Matrix.Rotation(luck.uniform(0, math.tau), 3, n))
            other = n.cross(side)
            at = ob.matrix_basis @ v.co + n * reach * .02
            shut = 0.0
            for w in ways:
                hit = tree.ray_cast(at, side * w.x + other * w.y + n * w.z, reach)
                if hit[0] is not None:
                    shut += w.z * (1 - hit[3] / reach) ** .5
            k = 1 - depth * min(1, shut / (rays * .5))
            c = layer.data[v.index].color
            # The dark in a painted corner is warm brown going to violet, not grey.
            layer.data[v.index].color = (c[0] * k, c[1] * k ** 1.12, c[2] * k ** .98, 1)


def save(path):
    # Kept as the eye sees them: eight bits of linear light turn the darks to steps.
    # painted_prop.gd tells Godot so.
    for ob in bpy.data.objects:
        layer = ob.data.color_attributes.get("Col") if ob.type == "MESH" else None
        for dot in layer.data if layer else ():
            dot.color = (*[12.92 * c if c <= 0.0031308 else 1.055 * min(c, 1) ** (1 / 2.4) - 0.055
                    for c in dot.color[:3]], 1)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True,
            export_apply=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False,
            export_image_format="JPEG", export_image_quality=88, export_tangents=False)


def rng(seed):
    return random.Random(seed)
