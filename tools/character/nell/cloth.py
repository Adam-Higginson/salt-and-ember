"""Turns clay (shapes.solid) into something the game can wear: a finely
modelled piece, a light copy of it, and one picture baked from the fine to the light."""
import math
import os

import bpy
import bmesh
import numpy as np

from shapes import dabs, mix, noise, only, painted, points_of, smooth, solid

DRAFT = bool(os.environ.get("NELL_DRAFT"))


def brushed(p, n, colour, light=1.0, long=0.034, wide=0.010):
    """The colour as if laid on with a brush: soft dabs that each carry one
    colour, warmer where they catch the light and cooler underneath."""
    c = 0.48 * colour(p, n)
    for seed, share, grow in ((1, 0.28, 1.0), (2, 0.24, 0.55)):
        middle, load = dabs(p, long * grow, wide * grow, seed)
        # A dab never reaches far across a fold to fetch its colour.
        dab = colour((p + np.clip(middle - p, -0.006, 0.006)).astype(np.float32), n)
        c = c + share * dab * (0.90 + 0.20 * load)[..., None]
    bristle = noise(p.astype(np.float64) * np.array([1, 1, 0.16]) + 0.03 * p[..., 2:3], 330) - 0.5
    c = c * (1 + 0.07 * bristle)[..., None]
    up = n[..., 2] * 0.8 - n[..., 1] * 0.3 + 0.5 * (noise(p, 60) - 0.5)
    c = mix(c, c * np.array([1.13, 1.08, 0.98]) + 0.012, 0.9 * light * smooth(0.0, 0.9, up))
    return mix(c, c * np.array([0.80, 0.74, 0.86]), 0.9 * light * smooth(0.0, -0.9, up))


def fine(name, field, low, high, size, colour, brush=1.0):
    """The finely modelled piece in its colours. brush is how much painted light
    the dabs carry; None leaves the colours as they come."""
    obj = solid(field, low, high, size * (1.5 if DRAFT else 1), name)
    p = points_of(obj)
    n = np.empty(len(p) * 3, dtype=np.float32)
    obj.data.vertices.foreach_get("normal", n)
    c = np.ones((len(p), 4), dtype=np.float32)
    paint = colour if brush is None else lambda at, way: brushed(at, way, colour, brush)
    for i in range(0, len(p), 200000):
        c[i:i + 200000, :3] = np.clip(paint(p[i:i + 200000], n.reshape(-1, 3)[i:i + 200000]), 0, 1)
    # Painted colours are as seen; Blender wants them as light.
    c[:, :3] = np.where(c[:, :3] <= 0.04045, c[:, :3] / 12.92, ((c[:, :3] + 0.055) / 1.055) ** 2.4)
    layer = obj.data.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    layer.data.foreach_set("color", c.ravel())
    return obj


def light(obj, triangles, inner=None):
    """A copy with few triangles; inner(points) is true where nobody looks."""
    low = obj.copy()
    low.data = obj.data.copy()
    low.name = obj.name + "_low"
    bpy.context.scene.collection.objects.link(low)
    if inner is not None:
        bm = bmesh.new()
        bm.from_mesh(low.data)
        gone = inner(points_of(low))
        bm.verts.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[v for v, g in zip(bm.verts, gone) if g], context="VERTS")
        bm.to_mesh(low.data)
        bm.free()
    only(low)
    smoothed = low.modifiers.new("Smooth", "SMOOTH")
    smoothed.iterations, smoothed.factor = 2, 0.5
    bpy.ops.object.modifier_apply(modifier=smoothed.name)
    now = sum(len(f.vertices) - 2 for f in low.data.polygons)
    if now > triangles:
        fewer = low.modifiers.new("Fewer", "DECIMATE")
        fewer.ratio = triangles / now
        bpy.ops.object.modifier_apply(modifier=fewer.name)
    low.data.shade_smooth()
    return low


def join(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    objs[0].name = objs[0].data.name = name
    return objs[0]


def settle(colour, open_, dark):
    """Shade gathers softly in the folds, warm and never black. Both pictures
    come as stored colours, 0 to 1."""
    deep = colour * (dark + (1 - dark) * np.array([0.30, 0.16, 0.24]))
    return mix(colour, deep, smooth(1.0, 0.25, open_))


def unspeckle(pixels, wide=3):
    """A ray now and then slips between the two pieces and leaves a black speck
    in light cloth: paint it over with the lightest colour beside it."""
    def spread(a, pick):
        for axis in (0, 1):
            a = pick.reduce([np.roll(a, step, axis) for step in range(-wide, wide + 1)])
        return a
    bright = pixels[..., :3].sum(axis=-1) / 3
    around = spread(spread(bright, np.maximum), np.minimum)
    for y, x in np.argwhere((bright < 0.55 * around) & (around > 0.66)):
        beside = pixels[max(y - 2 * wide, 0):y + 2 * wide + 1, max(x - 2 * wide, 0):x + 2 * wide + 1, :3].reshape(-1, 3)
        pixels[y, x, :3] = np.median(beside[beside.sum(axis=-1) / 3 > 0.40], axis=0)


def lend(mesh, pixels):
    """A sliver of a triangle can miss the fine piece altogether and come out
    black: it borrows the colour of the triangle beside it."""
    high, wide = pixels.shape[:2]
    uvs = mesh.uv_layers.active.data
    middle = [sum((uvs[i].uv for i in f.loop_indices), uvs[f.loop_start].uv * 0) / f.loop_total for f in mesh.polygons]
    black = [pixels[min(int(m.y * high), high - 1), min(int(m.x * wide), wide - 1), :3].max() < 0.02 for m in middle]
    beside = {}
    for f in mesh.polygons:
        for key in f.edge_keys:
            beside.setdefault(key, []).append(f.index)
    for f in mesh.polygons:
        if black[f.index]:
            good = [g for key in f.edge_keys for g in beside[key] if not black[g]]
            if good:
                for i in f.loop_indices:
                    uvs[i].uv = middle[good[0]]


def bake(highs, low, name, wide, crease=0.03, reach=0.012, dark=0.35, roughness=0.75):
    """Unwraps the light piece and paints on it what the fine one shows."""
    if DRAFT:
        wide //= 2
    only(low)
    for layer in list(low.data.uv_layers):
        low.data.uv_layers.remove(layer)
    low.data.uv_layers.new(name="UVMap")
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.003)
    bpy.ops.object.mode_set(mode="OBJECT")
    glow = bpy.data.materials.new("Glow")
    glow.use_nodes = True
    nodes, links = glow.node_tree.nodes, glow.node_tree.links
    colour = nodes.new("ShaderNodeVertexColor")
    colour.layer_name = "Col"
    ao = nodes.new("ShaderNodeAmbientOcclusion")
    ao.inputs["Distance"].default_value = crease
    ao.samples = 16
    out = nodes.new("ShaderNodeEmission")
    links.new(out.outputs["Emission"], nodes["Material Output"].inputs["Surface"])
    for h in highs:
        h.data.materials.clear()
        h.data.materials.append(glow)
    image = bpy.data.images.new(name, wide, wide)
    depth = bpy.data.images.new(name + "_folds", wide, wide)
    depth.colorspace_settings.name = "Non-Color"
    target = bpy.data.materials.new("Target")
    target.use_nodes = True
    node = target.node_tree.nodes.new("ShaderNodeTexImage")
    node.image = image
    target.node_tree.nodes.active = node
    low.data.materials.clear()
    low.data.materials.append(target)
    low.data.polygons.foreach_set("material_index", [0] * len(low.data.polygons))
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    try:
        prefs = bpy.context.preferences.addons["cycles"].preferences
        prefs.compute_device_type = "OPTIX"
        prefs.get_devices()
        for device in prefs.devices:
            device.use = device.type == "OPTIX"
        scene.cycles.device = "GPU"
    except Exception as wrong:
        print("no GPU:", wrong)
    bpy.ops.object.select_all(action="DESELECT")
    for h in highs:
        h.select_set(True)
    low.select_set(True)
    bpy.context.view_layer.objects.active = low
    seen = []
    for picture, source, samples in ((image, colour.outputs["Color"], 8), (depth, ao.outputs["AO"], 16 if DRAFT else 48)):
        node.image = picture
        links.new(source, out.inputs["Color"])
        scene.cycles.samples = samples
        bpy.ops.object.bake(type="EMIT", use_selected_to_active=True, cage_extrusion=reach, max_ray_distance=reach * 2.5, margin=8)
        pixels = np.empty(wide * wide * 4, dtype=np.float32)
        picture.pixels.foreach_get(pixels)
        seen.append(pixels.reshape(wide, wide, 4))
    flat = seen[0]
    flat[..., :3] = np.clip(settle(flat[..., :3].astype(np.float64), seen[1][..., 0], dark), 0, 1)
    unspeckle(flat)
    lend(low.data, flat)
    flat[..., 3] = 1
    image.pixels.foreach_set(flat.ravel())
    image.update()
    image.pack()
    bpy.data.images.remove(depth)
    low.data.materials.clear()
    low.data.materials.append(painted(name, image, roughness))
    for h in highs:
        bpy.data.objects.remove(h)
    if "Col" in low.data.color_attributes:
        low.data.color_attributes.remove(low.data.color_attributes["Col"])
    return low
