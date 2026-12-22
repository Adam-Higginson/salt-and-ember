"""Models a hooded sailcloth raincoat round a whole character's own body.

    blender -b --factory-startup -P tools/character/raincoat.py -- <body.glb> <out.glb> <cloth.png> [preview.png]

The coat is measured off the body in its T-pose, so it fits whoever it is made
for: a trunk and two sleeves lofted just outside the clothes, joined into one
cloth, then a hood, flap pockets, a front edge and wooden toggles laid on it.
It takes its weights from the body and is written with the body's own armature,
as a CharacterOutfit "top" wants. Nothing here is bought or generated.
"""
import math
import os
import sys

import bpy
import bmesh
from mathutils import Vector, noise
from mathutils.bvhtree import BVHTree

ARGS = sys.argv[sys.argv.index("--") + 1:]
BODY, OUT = ARGS[0], ARGS[1]
CLOTH = os.path.abspath(ARGS[2])
PREVIEW = ARGS[3] if len(ARGS) > 3 else ""

HEM, NECK = 0.55, 1.315
WAIST = 0.98
CUFF, SHOULDER = 0.632, 0.055
ROUND = 72
EASE = 0.02
ARMS = ("LeftArm", "LeftForeArm", "LeftHand", "LeftHandMiddle4",
        "RightArm", "RightForeArm", "RightHand", "RightHandMiddle4")


def smooth(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def ring_smooth(rows, passes, closed=True):
    for _ in range(passes):
        old = [r[:] for r in rows]
        for i, row in enumerate(rows):
            n = len(row)
            for j in range(n):
                near = [old[i][j] * 2, old[i][(j - 1) % n], old[i][(j + 1) % n],
                        old[max(0, i - 1)][j], old[min(len(rows) - 1, i + 1)][j]]
                row[j] = sum(near) / 6.0
    return rows


def roomy(rows, reach):
    """Every point as far out as the furthest one near it, so nothing under
    the cloth can show between the points it was measured at."""
    old = [r[:] for r in rows]
    for i, row in enumerate(rows):
        n = len(row)
        for j in range(n):
            row[j] = max(old[k][(j + d) % n] for k in range(max(0, i - reach), min(len(rows), i + reach + 1))
                         for d in range(-reach, reach + 1))
    return rows


def loft(name, rings):
    """A closed solid through rings of points, capped at both ends."""
    mesh = bpy.data.meshes.new(name)
    n = len(rings[0])
    verts = [p for ring in rings for p in ring]
    faces = []
    for i in range(len(rings) - 1):
        for j in range(n):
            a, b = i * n + j, i * n + (j + 1) % n
            faces.append((a, b, b + n, a + n))
    faces.append(tuple(reversed(range(n))))
    faces.append(tuple(range((len(rings) - 1) * n, len(rings) * n)))
    mesh.from_pydata(verts, [], faces)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def only(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


def apply(obj, kind, **values):
    only(obj)
    mod = obj.modifiers.new(kind, kind)
    for key, value in values.items():
        setattr(mod, key, value)
    bpy.ops.object.modifier_apply(modifier=mod.name)


def join(objects, name):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.join()
    objects[0].name = name
    return objects[0]


bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=BODY)
rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
body = max((o for o in bpy.data.objects if o.type == "MESH" and o.vertex_groups),
           key=lambda o: len(o.data.vertices))
for obj in list(bpy.data.objects):
    if obj not in (rig, body):
        bpy.data.objects.remove(obj)
rig.data.pose_position = "REST"

# The body without its arms, and the arms and shoulders on their own.
names = {g.index: g.name for g in body.vertex_groups}
strong = []
for v in body.data.vertices:
    best = max(v.groups, key=lambda g: g.weight, default=None)
    strong.append(names[best.group] if best else "")
points = [body.matrix_world @ v.co for v in body.data.vertices]
trunk_faces, all_faces = [], []
for poly in body.data.polygons:
    face = tuple(poly.vertices)
    all_faces.append(face)
    if not any(strong[i] in ARMS or strong[i] in ("Head", "head_end", "headfront") for i in face):
        trunk_faces.append(face)
trunk_tree = BVHTree.FromPolygons(points, trunk_faces)
whole_tree = BVHTree.FromPolygons(points, all_faces)


# --- the trunk
levels = 60
heights = [HEM + (NECK - HEM) * i / (levels - 1) for i in range(levels)]
radii = []
for z in heights:
    row = []
    # Above the shoulder line the coat closes in on the neck.
    top = smooth(1.08, 1.262, z)
    for j in range(ROUND):
        a = math.tau * j / ROUND
        way = Vector((math.cos(a), math.sin(a), 0))
        hit = trunk_tree.ray_cast(way * 0.6 + Vector((0, 0, z)), -way, 0.6)[0]
        r = math.hypot(hit.x, hit.y) if hit else 0.1
        limit = 0.36 - 0.262 * top
        # Extra room across the shoulder blades, where reaching pulls it tight.
        blades = 0.014 * smooth(1.0, 1.1, z) * (1 - smooth(1.22, 1.28, z)) * abs(math.cos(a)) ** 0.5
        row.append(min(r, limit) + EASE + blades)
    radii.append(row)
# Cloth hangs: below the waist it never comes back in, and it flares a little.
waist = min(range(levels), key=lambda i: abs(heights[i] - WAIST))
for i in range(waist, -1, -1):
    drop = smooth(WAIST, HEM, heights[i])
    for j in range(ROUND):
        a = math.tau * j / ROUND
        folds = 0.007 * drop * math.sin(a * 7 + 0.6) + 0.004 * drop * math.sin(a * 11 + 2.0)
        held = radii[i + 1][j] if i < waist else 0.0
        radii[i][j] = max(radii[i][j], held) + 0.0008
        radii[i][j] += folds / 12
roomy(radii, 2)
ring_smooth(radii, 6)
rings = []
for i, z in enumerate(heights):
    rings.append([Vector((math.cos(math.tau * j / ROUND) * radii[i][j],
                          math.sin(math.tau * j / ROUND) * radii[i][j], z)) for j in range(ROUND)])
trunk = loft("Trunk", rings)

# --- the sleeves
sleeves = []
for side, prefix in ((1, "Left"), (-1, "Right")):
    joints = [rig.matrix_world @ rig.data.bones[prefix + b].head_local
              for b in ("Shoulder", "Arm", "ForeArm", "Hand")]

    def axis(x):
        for p, q in zip(joints, joints[1:]):
            if x <= abs(q.x):
                t = max(0.0, (x - abs(p.x)) / (abs(q.x) - abs(p.x)))
                return p.lerp(q, t)
        return joints[-1]

    steps, arm_radii = 40, []
    along = [SHOULDER + (CUFF - SHOULDER) * i / (steps - 1) for i in range(steps)]
    for x in along:
        centre = axis(x)
        centre = Vector((side * x, centre.y, centre.z))
        row = []
        for j in range(ROUND // 2):
            a = math.tau * j / (ROUND // 2)
            way = Vector((0, math.cos(a), math.sin(a)))
            hit = whole_tree.ray_cast(centre + way * 0.2, -way, 0.2)[0]
            r = (hit - centre).length if hit else 0.05
            over = way.z > 0.3 and x < 0.17
            crown = 0.022 + 0.022 * smooth(SHOULDER, 0.17, x)
            row.append((min(r, crown) if over else max(0.05, min(r, 0.115))) + (0.006 if over else EASE))
        arm_radii.append(row)
    roomy(arm_radii, 1)
    ring_smooth(arm_radii, 5)
    # A roomy sleeve: never tighter than a little less than the one before it.
    for i in range(1, steps):
        for j in range(ROUND // 2):
            arm_radii[i][j] = max(arm_radii[i][j], arm_radii[i - 1][j] - 0.0016)
    rings = []
    for i, x in enumerate(along):
        c = axis(x)
        rumple = 0.0035 * math.sin(x * 95) * smooth(0.2, 0.3, x)
        rings.append([Vector((side * x, c.y + math.cos(math.tau * j / (ROUND // 2)) * (arm_radii[i][j] + rumple),
                              c.z + math.sin(math.tau * j / (ROUND // 2)) * (arm_radii[i][j] + rumple * math.cos(j))))
                      for j in range(ROUND // 2)])
    sleeves.append(loft(prefix + "Sleeve", rings))

coat = join([trunk] + sleeves, "Raincoat")
apply(coat, "REMESH", mode="VOXEL", voxel_size=0.0085)
apply(coat, "SMOOTH", factor=0.5, iterations=6)
# Open the hem, the neck and the cuffs.
bm = bmesh.new()
bm.from_mesh(coat.data)


def cut(point, normal, near=None):
    geom = [g for g in list(bm.verts) + list(bm.edges) + list(bm.faces)
            if near is None or all(near(v.co) for v in ([g] if isinstance(g, bmesh.types.BMVert) else g.verts))]
    bmesh.ops.bisect_plane(bm, geom=geom, plane_co=point, plane_no=normal, clear_outer=True)


cut((0, 0, HEM + 0.012), (0, 0, -1))
cut((CUFF - 0.012, 0, 0), (1, 0, 0))
cut((-CUFF + 0.012, 0, 0), (-1, 0, 0))
cut((0, 0, NECK - 0.013), (0, 0, 1), lambda p: math.hypot(p.x, p.y) < 0.15)
# The collar stands open in a V, down to the first toggle, over her cardigan.
V = 1.212
for side in (-1, 1):
    slope = Vector((-side * 1.0, 0, 0.62)).normalized()
    cut((0, 0, V), slope, lambda p: p.y < -0.02 and p.x * side >= -0.0001 and p.z > V - 0.02)
bm.to_mesh(coat.data)
bm.free()
apply(coat, "DECIMATE", ratio=0.42)
cloth = BVHTree.FromObject(coat, bpy.context.evaluated_depsgraph_get())


def on_cloth(angle, z, lift):
    """The point on the coat at a compass angle and a height, lifted off it."""
    way = Vector((math.cos(angle), math.sin(angle), 0))
    hit, normal, _i, _d = cloth.ray_cast(way * 0.55 + Vector((0, 0, z)), -way, 0.55)
    if hit is None:
        return way * 0.2 + Vector((0, 0, z))
    return hit + normal * lift


def panel(name, u0, u1, z0, z1, lift, nu=12, nz=12, round_foot=0.0):
    """A patch of cloth laid on the coat, with its edges tucked back to it."""
    verts, faces = [], []
    for i in range(nz + 1):
        for j in range(nu + 1):
            u, v = j / nu, i / nz
            z = z0 + (z1 - z0) * v
            pinch = round_foot * (1 - smooth(0.0, 0.3, v)) ** 2
            u = 0.5 + (u - 0.5) * (1 - pinch)
            edge = i in (0, nz) or j in (0, nu)
            verts.append(on_cloth(u0 + (u1 - u0) * u, z, -0.003 if edge else lift))
    for i in range(nz):
        for j in range(nu):
            a = i * (nu + 1) + j
            faces.append((a, a + 1, a + nu + 2, a + nu + 1))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def tube(name, path, radius, sides=8):
    rings = []
    for i, p in enumerate(path):
        ahead = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        across = ahead.orthogonal().normalized()
        other = ahead.cross(across)
        r = radius(i / (len(path) - 1)) if callable(radius) else radius
        rings.append([p + (across * math.cos(math.tau * k / sides) + other * math.sin(math.tau * k / sides)) * r
                      for k in range(sides)])
    return loft(name, rings)


FRONT = -math.pi / 2
cloth_bits, trim, wood = [], [], []
# The front edge, lapped over to her left.
cloth_bits.append(panel("Placket", FRONT - 0.09, FRONT + 0.16, HEM + 0.013, V - 0.006, 0.009, 8, 44))
for side in (-1, 1):
    middle = FRONT + side * 0.79
    cloth_bits.append(panel("Pocket", middle - 0.29, middle + 0.29, 0.645, 0.80, 0.011, 14, 12, 0.22))
    cloth_bits.append(panel("Flap", middle - 0.315, middle + 0.315, 0.768, 0.822, 0.021, 14, 6, 0.0))
# Rolled edges, so the cloth has a thickness you can see.
for z, lift in ((HEM + 0.015, 0.0),):
    ring = [on_cloth(math.tau * k / 72, z, lift) for k in range(73)]
    trim.append(tube("Hem", ring, 0.0055 if z < HEM + 0.02 else 0.0018, 6))
for side, prefix in ((1, "Left"), (-1, "Right")):
    wrist = rig.matrix_world @ rig.data.bones[prefix + "Hand"].head_local
    for x, r in ((CUFF - 0.014, 0.006), (CUFF - 0.062, 0.0035)):
        ring = []
        for k in range(37):
            a = math.tau * k / 36
            way = Vector((0, math.cos(a), math.sin(a)))
            c = Vector((side * x, wrist.y, wrist.z))
            hit = cloth.ray_cast(c + way * 0.2, -way, 0.2)[0]
            ring.append((hit if hit else c + way * 0.075) + way * 0.001)
        trim.append(tube("Cuff", ring, r, 6))

# Four toggles on rope, each with its two leather tabs.
for z in (1.165, 1.035, 0.905, 0.775):
    centre = FRONT + 0.045
    for way in (-1, 1):
        wood.append(panel("Tab", centre + way * 0.33 - 0.055, centre + way * 0.33 + 0.055, z - 0.017, z + 0.017, 0.006, 4, 4))
        for off in (-0.007, 0.007):
            path = [on_cloth(centre + way * (0.30 - 0.29 * t / 8), z + off * (1 - t / 8 * 0.3), 0.015) for t in range(9)]
            trim.append(tube("Rope", path, 0.0036, 6))
    path = [on_cloth(centre - 0.02 + 0.04 * t / 8, z - 0.034 + 0.068 * t / 8, 0.024) for t in range(9)]
    wood.append(tube("Toggle", path, lambda t: 0.0045 + 0.0075 * math.sin(math.pi * min(1, max(0, t))) ** 0.6, 10))

# Running stitches beside every edge.
def stitch(points, gap=0.017):
    run, dash = 0.0, []
    for a, b in zip(points, points[1:]):
        run += (b - a).length
        dash.append((run, a, b))
    at = 0.0
    while at < run:
        a, b = [min(dash, key=lambda d: abs(d[0] - x)) for x in (at, at + gap * 0.6)]
        if (b[2] - a[1]).length < gap * 2.5:
            trim.append(tube("Stitch", [a[1], (a[1] + b[2]) / 2, b[2]], 0.0013, 4))
        at += gap


for u in (FRONT - 0.065, FRONT + 0.135):
    stitch([on_cloth(u, HEM + 0.02 + (V - HEM - 0.04) * k / 160, 0.0105) for k in range(161)])
for side in (-1, 1):
    middle = FRONT + side * 0.79
    stitch([on_cloth(middle - 0.28 + 0.56 * k / 40, 0.779, 0.0225) for k in range(41)])
    for edge in (-0.245, 0.245):
        stitch([on_cloth(middle + edge, 0.685 + 0.075 * k / 24, 0.0122) for k in range(25)])
    stitch([on_cloth(middle - 0.2 + 0.4 * k / 40, 0.663, 0.0122) for k in range(41)])
stitch([on_cloth(math.tau * k / 300, HEM + 0.045, 0.002) for k in range(301)])

# The hood, down: a soft roll round the back of the neck with a sag behind it.
hood_rings = []
for i in range(33):
    t = i / 32
    a = math.radians(-68) + math.radians(316) * t
    back = max(0.0, math.sin(a)) ** 1.3
    r_way = Vector((math.cos(a), math.sin(a), 0))
    fat = 0.024 + 0.050 * back
    fat *= 0.35 + 0.65 * smooth(0, 0.12, min(t, 1 - t))
    ends = 1 - smooth(0, 0.3, min(t, 1 - t))
    centre = r_way * (0.112 + 0.072 * back) + Vector((-r_way.x * 0.05, -0.052, -0.062)) * ends + Vector((0, 0.004, 1.296 - 0.022 * back ))
    ring = []
    for k in range(18):
        b = math.tau * k / 18
        out, up = math.cos(b), math.sin(b)
        sag = 1.0 + (1.25 * back if up < 0 and out > -0.3 else 0.0)
        crease = 1.0 - 0.16 * back * max(0.0, math.cos(b * 2 - 1.1)) ** 3
        ring.append(centre + r_way * out * fat * 1.05 * crease + Vector((0, 0, up * fat * sag * crease)))
    hood_rings.append(ring)
hood = loft("Hood", hood_rings)
apply(hood, "REMESH", mode="VOXEL", voxel_size=0.0085)
apply(hood, "SMOOTH", factor=0.5, iterations=5)
apply(hood, "DECIMATE", ratio=0.4)
cloth_bits.append(hood)

# --- paint: colours per face corner, broken up like the rest of her clothes
GOLD, OCHRE, SHADE = (1.0, 0.96, 0.9), (0.80, 0.66, 0.55), (0.42, 0.27, 0.20)
ROPE, LEATHER, OAK = (0.62, 0.42, 0.20), (0.16, 0.065, 0.025), (0.22, 0.09, 0.03)


THREAD, SHADE_TRIM = (0.74, 0.47, 0.13), (0.33, 0.13, 0.02)


def mix(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def paint(obj, kind):
    colours = obj.data.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    for poly in obj.data.polygons:
        for li in poly.loop_indices:
            p = obj.matrix_world @ obj.data.vertices[obj.data.loops[li].vertex_index].co
            broad = noise.noise(p * 5.0) * 0.5 + 0.5
            stroke = noise.noise(Vector((p.x * 30, p.y * 30, p.z * 7))) * 0.5 + 0.5
            if kind == "cloth":
                c = mix(GOLD, OCHRE, 0.75 * broad + 0.3 * stroke)
                scuff = noise.noise(Vector((p.x * 13, p.y * 13, p.z * 9)) + Vector((4, 2, 7)))
                c = mix(c, SHADE, 0.35 * smooth(0.22, 0.5, scuff))
                wear = max(smooth(HEM + 0.09, HEM, p.z), smooth(CUFF - 0.09, CUFF, abs(p.x)))
                c = mix(c, SHADE, 0.55 * wear * (0.5 + 0.5 * stroke))
                under = 1 - smooth(0.02, 0.10, abs(abs(p.x) - 0.20)) if 1.05 < p.z < 1.19 else 0
                c = mix(c, SHADE, 0.28 * under)
            elif kind == "trim":
                c = mix(ROPE if obj.name.startswith("Rope") else THREAD, SHADE_TRIM, 0.25 * stroke)
            else:
                c = mix(OAK if obj.name.startswith("Toggle") else LEATHER, (0.35, 0.17, 0.07), 0.35 * stroke)
            colours.data[li].color = (*c, 1)


for obj in [coat] + cloth_bits:
    paint(obj, "cloth")
for obj in trim:
    paint(obj, "trim")
for obj in wood:
    paint(obj, "wood")

def surface(name, roughness, picture=""):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    nodes, links = material.node_tree.nodes, material.node_tree.links
    bsdf = nodes["Principled BSDF"]
    bsdf.inputs["Roughness"].default_value = roughness
    colour = nodes.new("ShaderNodeVertexColor")
    colour.layer_name = "Col"
    if not picture:
        links.new(colour.outputs["Color"], bsdf.inputs["Base Color"])
        return material
    image = nodes.new("ShaderNodeTexImage")
    image.image = bpy.data.images.load(picture)
    image.image.scale(768, 768)
    multiply = nodes.new("ShaderNodeMix")
    multiply.data_type, multiply.blend_type = "RGBA", "MULTIPLY"
    multiply.inputs["Factor"].default_value = 1.0
    links.new(image.outputs["Color"], multiply.inputs["A"])
    links.new(colour.outputs["Color"], multiply.inputs["B"])
    links.new(multiply.outputs["Result"], bsdf.inputs["Base Color"])
    return material


sailcloth, plain = surface("Waxed sailcloth", 0.62, CLOTH), surface("Wood and rope", 0.75)
REPEAT = 0.42
for obj in [coat] + cloth_bits + trim + wood:
    obj.data.materials.clear()
    obj.data.materials.append(sailcloth if obj is coat or obj in cloth_bits else plain)
    layer = obj.data.uv_layers.new(name="UVMap")
    for poly in obj.data.polygons:
        n = poly.normal
        for li in poly.loop_indices:
            p = obj.data.vertices[obj.data.loops[li].vertex_index].co
            if abs(n.z) > 0.75 or (abs(p.x) > 0.28 and p.z > 1.0 and abs(n.z) > abs(n.y)):
                uv = (p.x, p.y)
            elif abs(p.x) > 0.28 and p.z > 1.0:
                uv = (p.x, p.z)
            else:
                uv = (math.atan2(p.y, p.x) * 0.27, p.z)
            layer.data[li].uv = (uv[0] / REPEAT, uv[1] / REPEAT)
        # A face across the back seam of the wrap would smear the whole cloth.
        us = [layer.data[li].uv[0] for li in poly.loop_indices]
        if max(us) - min(us) > 0.5:
            for li in poly.loop_indices:
                if layer.data[li].uv[0] < 0:
                    layer.data[li].uv[0] += math.tau * 0.27 / REPEAT

coat = join([coat] + cloth_bits + trim + wood, "Raincoat")
bm = bmesh.new()
bm.from_mesh(coat.data)
bmesh.ops.triangulate(bm, faces=bm.faces)
bm.to_mesh(coat.data)
bm.free()
only(coat)
bpy.ops.object.shade_smooth()

# --- one picture: the game's character paint reads a texture, not face colours
atlas = coat.data.uv_layers.new(name="Atlas")
coat.data.uv_layers.active = atlas
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.0015)
bpy.ops.object.mode_set(mode="OBJECT")
picture = bpy.data.images.new("Raincoat", 2048, 2048)
# Gold between the pieces, not black: the game draws the cloth's inside from
# this picture blurred.
picture.generated_color = (0.62, 0.36, 0.03, 1)
for material in coat.data.materials:
    nodes, links = material.node_tree.nodes, material.node_tree.links
    bsdf = nodes["Principled BSDF"]
    glow = nodes.new("ShaderNodeEmission")
    # Soft dark in the creases, so a pocket reads as a pocket in flat light.
    crease = nodes.new("ShaderNodeAmbientOcclusion")
    crease.inputs["Distance"].default_value = 0.035
    crease.samples = 16
    lift = nodes.new("ShaderNodeMapRange")
    lift.inputs["To Min"].default_value = 0.35
    links.new(crease.outputs["AO"], lift.inputs["Value"])
    shaded = nodes.new("ShaderNodeMix")
    shaded.data_type, shaded.blend_type = "RGBA", "MULTIPLY"
    shaded.inputs["Factor"].default_value = 1.0
    links.new(bsdf.inputs["Base Color"].links[0].from_socket, shaded.inputs["A"])
    links.new(lift.outputs["Result"], shaded.inputs["B"])
    links.new(shaded.outputs["Result"], glow.inputs["Color"])
    links.new(glow.outputs["Emission"], nodes["Material Output"].inputs["Surface"])
    for node in nodes:
        if node.type == "TEX_IMAGE":
            wrap = nodes.new("ShaderNodeUVMap")
            wrap.uv_map = "UVMap"
            links.new(wrap.outputs["UV"], node.inputs["Vector"])
    target = nodes.new("ShaderNodeTexImage")
    target.image = picture
    nodes.active = target
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.samples = 24
only(coat)
bpy.ops.object.bake(type="EMIT", margin=6, use_clear=False)
picture.file_format = "JPEG"
picture.pack()
finished = surface("Raincoat", 0.68)
nodes, links = finished.node_tree.nodes, finished.node_tree.links
final = nodes.new("ShaderNodeTexImage")
final.image = picture
links.new(final.outputs["Color"], nodes["Principled BSDF"].inputs["Base Color"])
coat.data.materials.clear()
coat.data.materials.append(finished)
for poly in coat.data.polygons:
    poly.material_index = 0
coat.data.uv_layers.remove(coat.data.uv_layers["UVMap"])
coat.data.color_attributes.remove(coat.data.color_attributes["Col"])

# --- weights: from the body on top, and a skirt that swings between the legs
for group in body.vertex_groups:
    coat.vertex_groups.new(name=group.name)
apply(coat, "DATA_TRANSFER", object=body, use_vert_data=True,
      data_types_verts={"VGROUP_WEIGHTS"}, vert_mapping="POLYINTERP_NEAREST",
      layers_vgroup_select_src="ALL", layers_vgroup_select_dst="NAME")
index = {g.name: g.index for g in coat.vertex_groups}
# The cardigan hands over from body to arm in a hair's breadth, which turns a
# coat inside out when she reaches. The sleeves hand over slowly instead.
ARMS = {side: [index[side + bone] for bone in ("Arm", "ForeArm", "Hand", "HandMiddle4") if side + bone in index]
        for side in ("Left", "Right")}
for v in coat.data.vertices:
    p = coat.matrix_world @ v.co
    side = "Left" if p.x > 0 else "Right"
    x = abs(p.x)
    sleeve = smooth(0.09, 0.30, x) * smooth(1.0, 1.10 if x > 0.3 else 1.17, p.z)
    elbow = smooth(0.29, 0.45, x)
    arms = set(ARMS["Left"] + ARMS["Right"])
    rest = {g.group: g.weight for g in v.groups if g.group not in arms and g.weight > 0}
    total = sum(rest.values())
    if total < 0.02:
        rest, total = {index[side + "Shoulder"]: 1.0}, 1.0
    for g in list(v.groups):
        coat.vertex_groups[g.group].remove([v.index])
    for group, w in rest.items():
        coat.vertex_groups[group].add([v.index], w / total * (1 - sleeve), "REPLACE")
    if sleeve > 0:
        coat.vertex_groups[ARMS[side][0]].add([v.index], sleeve * (1 - elbow), "ADD")
        coat.vertex_groups[ARMS[side][1]].add([v.index], sleeve * elbow, "ADD")
SKIRT, TRUNK = 0.90, 1.0
LEFT_LEG, RIGHT_LEG = index["LeftUpLeg"], index["RightUpLeg"]
for v in coat.data.vertices:
    p = coat.matrix_world @ v.co
    if p.z > TRUNK:
        continue
    for g in list(v.groups):
        g.weight *= smooth(SKIRT, TRUNK, p.z)
    keep = 1 - smooth(SKIRT, TRUNK, p.z)
    swing = 0.62 * smooth(SKIRT, HEM, p.z)
    left = smooth(-0.15, 0.15, p.x)
    old = {g.group: g.weight for g in v.groups}
    for group, w in ((index["Hips"], keep * (1 - swing)), (LEFT_LEG, keep * swing * left),
                     (RIGHT_LEG, keep * swing * (1 - left))):
        coat.vertex_groups[group].add([v.index], old.get(group, 0.0) + w, "REPLACE")
only(coat)
bpy.ops.object.mode_set(mode="WEIGHT_PAINT")
bpy.ops.object.vertex_group_smooth(group_select_mode="ALL", factor=0.5, repeat=6)
bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL", limit=4)
bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL", lock_active=False)
bpy.ops.object.mode_set(mode="OBJECT")

coat.parent = rig
mod = coat.modifiers.new("Armature", "ARMATURE")
mod.object = rig
print("RAINCOAT", len(coat.data.vertices), "verts", len(coat.data.polygons), "faces")

if PREVIEW:
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE_NEXT"
    scene.render.resolution_x, scene.render.resolution_y = 700, 900
    scene.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("W")
    scene.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.5, 0.5, 0.55, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.7
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy = 2.6
    sun.rotation_euler = (math.radians(50), 0, math.radians(-35))
    scene.collection.objects.link(sun)
    camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    camera.data.lens = 50
    scene.collection.objects.link(camera)
    scene.camera = camera
    rig.data.pose_position = "POSE"
    for bone, turn in (("LeftArm", 62), ("RightArm", 62)):
        pose = rig.pose.bones[bone]
        down = Vector((0, 1, 0)) if bone[0] == "L" else Vector((0, -1, 0))
        head = rig.matrix_world @ pose.bone.head_local
        from mathutils import Matrix
        spin = Matrix.Translation(head) @ Matrix.Rotation(math.radians(turn), 4, down) @ Matrix.Translation(-head)
        pose.matrix = spin @ pose.bone.matrix_local
    bpy.context.view_layer.update()
    for k, angle in enumerate((-90, -40, 90)):
        a = math.radians(angle)
        camera.location = (math.cos(a) * 2.7, math.sin(a) * 2.7, 1.05)
        camera.rotation_euler = (Vector((0, 0, 0.86)) - camera.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = PREVIEW.replace(".png", "_%d.png" % k)
        bpy.ops.render.render(write_still=True)
    for bone in rig.pose.bones:
        bone.matrix_basis.identity()

bpy.ops.object.select_all(action="DESELECT")
rig.select_set(True)
coat.select_set(True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True,
                          export_animations=False, export_vertex_color="NONE", export_image_format="JPEG", export_jpeg_quality=88, export_yup=True)
