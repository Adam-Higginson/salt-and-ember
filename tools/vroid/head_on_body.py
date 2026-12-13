"""A VRoid head on a whole Meshy character, nothing welded (Blender 4.4). A proof of concept.

The Meshy character keeps its body, clothes, hair and rig. Its own face and
neck skin (the part of the head whose paint is skin) and its eyeballs go.
The VRoid face (with its blend shapes) and the VRoid neck are sized and
placed by the two faces' width at the eyes and by the eyes themselves, and
hung on the Meshy head and neck bones. The neck just reaches down inside the
collar or scarf: the two meshes overlap there and never share a seam.

    blender -b -P tools/vroid/head_on_body.py -- MESHY.glb VROID.vrm OUT_DIR
        [--fit s] [--move x,y,z] [--neck m] [--reach k]

    --fit    extra scale on the VRoid head, about the eyes (default 1.0)
    --move   nudge it in metres: x across, y back, z up
    --neck   how far below the VRoid neck bone the neck piece starts (default 0.05)
    --reach  how much longer the neck is made below the chin (default 1.6)
    --round  a rounder, younger lower face: widen,shorten (default 0,0; try 0.2,0.15).
    --blush  rosy cheeks and a touch on the nose, painted into the skin: how strong, 0 to 1
             (default 0; try 0.5).
    --tone   the head's skin tinted to the body's own skin colour: how far, 0 to 1
             (default 0; 1 for a body whose skin the VRoid face wasn't coloured for).
    --jaw_forward  advance the lower face in metres without moving the hairline
    --chin   the lower face lengthened (or shortened) so the chin sits where the body's
             own chin was, which also sets how much neck shows: how far, 0 to 1 (default 0).
    --nose   a stronger nose: metres further out at the tip, then metres longer (downwards),
             in VRoid's size (default 0,0; try 0.008,0.006).
    --iris   bigger irises, and lower in the eye: a scale, then metres down. VRoid's sit
             small and high, so from a camera above the eyes look rolled up
    --brows  the brows painted into the skin instead, thick and soft as a Meshy face's
             are (1 is their usual weight), where the body's own brows were; VRoid's
             brow layer, a thin strip that crops anything thicker, is emptied
    --lines  an older face, painted into the skin after VRoid: bags under the eyes and the
             lines from nose to mouth: how strong, 0 to 1 (default 0).
    --eyes   where the body's eyes are, if they can't be found: metres from the middle, then
             height. `character.py measure` draws the face on a grid to read them from.
    --brow   the brows lower and more level: metres down (in VRoid's size), then how level,
             ("auto" puts them as far above the eyes as the body's painted brows were);
             0 as drawn to 1 flat; then, to redraw them thick and soft in the hair's colour,
             half their thickness as a part of the brow picture's height
             (default 0,0,0; try 0.012,0.6,0.13).
             The jaw and cheeks widen by that share and the chin comes up by that
             share of the eye-to-chin height, on every blend shape alike.

Writes OUT_DIR/model.glb, head.json and work/source.blend.
"""
import json
import math
import os
import shutil
import sys
import tempfile

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.interpolate import poly_3d_calc

argv = sys.argv[sys.argv.index("--") + 1:]
MESHY, VROID, OUT = (os.path.abspath(p) for p in argv[:3])


def option(name, default):
    return argv[argv.index(name) + 1] if name in argv else default


# Optional measurements relative to the midpoint of the eyes, in metres.
FACE_WINDOW = tuple(float(v) for v in option("--face_window", "").split(",") if v)
BEARD_MOUTH = tuple(float(v) for v in option("--beard_mouth", "").split(",") if v)
BEARD_DROP = float(option("--beard_drop", "0"))
FIT = float(option("--fit", "1.0"))
MOVE = Vector([float(c) for c in option("--move", "0,0,0").split(",")])
HIGH_COLLAR = bool(float(option("--high_collar", "0")))
NATIVE_NECK = float(option("--native_neck", "0"))
BARE_SCALP = bool(float(option("--bare_scalp", "0")))
NECK_JOIN = float(option("--neck_join", "0"))
NECK = float(option("--neck", "0.05"))
REACH = float(option("--reach", "1.6"))
WIDEN, SHORTEN = (float(c) for c in option("--round", "0,0").split(","))
BLUSH = float(option("--blush", "0"))
TONE = float(option("--tone", "0"))
CHIN = float(option("--chin", "0"))
JAW_FORWARD = float(option("--jaw_forward", "0"))
if "--jaw_forward" in argv and (not NATIVE_NECK or BEARD_DROP or not 0.001 <= JAW_FORWARD <= 0.04):
    raise ValueError("jaw_forward needs an exposed native_neck and 0.001 to 0.04 metres")
NOSE_OUT, NOSE_DOWN = (float(c) for c in option("--nose", "0,0").split(","))
LINES = float(option("--lines", "0"))
BROWS = float(option("--brows", "0"))
IRIS, IRIS_DOWN = (float(c) for c in option("--iris", "1,0").split(","))
brow_words = (option("--brow", "0,0,0") + ",0").split(",")[:3]
BROW_AUTO = brow_words[0] == "auto"
BROW_DOWN = 0.0 if BROW_AUTO else float(brow_words[0])
BROW_LEVEL, BROW_THICK = float(brow_words[1]), float(brow_words[2])
# --measure PICTURE: only finds the body's eyes and draws its face from the front, a point
# every millimetre, for tools/character/character.py measure. Nothing is built.
MEASURE = option("--measure", "")
os.makedirs(os.path.join(OUT, "work"), exist_ok=True)
open(os.path.join(OUT, "work", ".gdignore"), "w").close()

bpy.ops.wm.read_factory_settings(use_empty=True)

# ---------------------------------------------------------------- the VRoid character
as_glb = os.path.join(tempfile.mkdtemp(), "in.glb")
shutil.copyfile(VROID, as_glb)
bpy.ops.import_scene.gltf(filepath=as_glb)
v_arm = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
for obj in list(bpy.data.objects):
    if obj.type == "MESH" and obj.find_armature() != v_arm:
        bpy.data.objects.remove(obj)
vroid_objects = set(bpy.data.objects)
face = bpy.data.objects["Face"]
v_body = bpy.data.objects["Body"]
face.data.transform(face.matrix_world, shape_keys=True)
face.matrix_world = Matrix.Identity(4)


def of_material(obj, word):
    slots = {i for i, m in enumerate(obj.data.materials) if word in m.name}
    return [obj.matrix_world @ obj.data.vertices[v].co
            for f in obj.data.polygons if f.material_index in slots for v in f.vertices]


iris = of_material(face, "EyeIris")
v_eyes = {}
for side, sign in (("Left", 1.0), ("Right", -1.0)):
    points = [p for p in iris if p.x * sign > 0]
    v_eyes[side] = sum(points, Vector()) / len(points)
v_mid = (v_eyes["Left"] + v_eyes["Right"]) / 2
v_skin = [p for p in of_material(face, "Face_00_SKIN") if abs(p.z - v_mid.z) < 0.01]
v_width = max(p.x for p in v_skin) - min(p.x for p in v_skin)
v_front = min(p.y for p in v_skin)
v_chin = min(p.z for p in of_material(face, "Face_00_SKIN"))
v_neck_z = (v_arm.matrix_world @ v_arm.data.bones["J_Bip_C_Neck"].head_local).z


def smooth(lo, hi, t):
    t = min(max((t - lo) / (hi - lo), 0.0), 1.0)
    return t * t * (3.0 - 2.0 * t)


FACE_HEIGHT = v_mid.z - v_chin


def chin_of(tree, x, eyes_z, size, counts=lambda index: True):
    """The height of a face's chin: down its middle from the eyes, the place the jaw
    turns under to the neck (the profile drops well back and stays back; an open mouth
    comes forward again). [size] is the face's size against VRoid's, so both faces
    are measured alike."""
    profile = []
    for step in range(170):
        z = eyes_z - step * 0.001 * size
        hit, _normal, index, _far = tree.ray_cast(Vector((x, -1.0, z)), Vector((0.0, 1.0, 0.0)))
        profile.append(hit.y if hit is not None and counts(index) else 9.0)
    for step in range(40, 160):
        if profile[step] < 8.0 and profile[step + 6] - profile[step] > 0.03 * size                 and min(profile[step + 6:]) > profile[step] + 0.02 * size:
            return eyes_z - step * 0.001 * size
    return None


def rounder(co):
    """Where a point of the VRoid head goes for --round: nothing moves at the eyes or above."""
    down = (v_mid.z - co.z) / FACE_HEIGHT
    if down <= 0.0:
        return co.copy()
    lift = SHORTEN * FACE_HEIGHT * smooth(0.3, 1.0, down)
    return Vector((co.x * (1.0 + WIDEN * smooth(0.0, 0.6, down)), co.y, co.z + lift))


if WIDEN or SHORTEN:
    for key in face.data.shape_keys.key_blocks:
        for point in key.data:
            point.co = rounder(point.co)
    for v in face.data.vertices:
        v.co = rounder(v.co)

# The neck: the body's skin from a little below the neck bone up, the shoulders left out.
neck_mesh = bmesh.new()
neck_mesh.from_mesh(v_body.data)
neck_mesh.transform(v_body.matrix_world)
skin_slots = {i for i, m in enumerate(v_body.data.materials) if "_SKIN" in m.name}
deform = neck_mesh.verts.layers.deform.verify()
gone = [f for f in neck_mesh.faces
        if f.material_index not in skin_slots
        or any(v.co.z < v_neck_z - NECK or (abs(v.co.x) > 0.075 and v.co.z < v_chin) for v in f.verts)]
bmesh.ops.delete(neck_mesh, geom=gone, context="FACES")
bmesh.ops.delete(neck_mesh, geom=[v for v in neck_mesh.verts if not v.link_faces], context="VERTS")
if WIDEN or SHORTEN:
    # The neck widens with the jaw only at its top: lower down it would poke out through the collar.
    for v in neck_mesh.verts:
        wide = rounder(v.co)
        keep = 1.0 - smooth(0.0, 0.03, v_chin - v.co.z)
        v.co = Vector((v.co.x + (wide.x - v.co.x) * keep, wide.y, wide.z))
    v_chin += SHORTEN * FACE_HEIGHT
# Longer below the chin, so its end is well down inside the collar.
for v in neck_mesh.verts:
    if v.co.z < v_chin:
        v.co.z = v_chin + (v.co.z - v_chin) * REACH
v_names = {g.index: g.name for g in v_body.vertex_groups}
neck_weights = []
for v in neck_mesh.verts:
    mine = {"Head": 0.0, "neck": 0.0, "Spine": 0.0}
    for index, weight in v[deform].items():
        name = v_names[index]
        mine["Head" if name == "J_Bip_C_Head" else "neck" if name == "J_Bip_C_Neck" else "Spine"] += weight
    neck_weights.append(mine)
neck_data = bpy.data.meshes.new("VroidNeck")
neck_mesh.to_mesh(neck_data)
neck_mesh.free()
neck = bpy.data.objects.new("VroidNeck", neck_data)
bpy.context.scene.collection.objects.link(neck)
for material in v_body.data.materials:
    neck_data.materials.append(material)
for group in list(neck.vertex_groups):
    neck.vertex_groups.remove(group)
for name in ("Head", "neck", "Spine"):
    group = neck.vertex_groups.new(name=name)
    for index, mine in enumerate(neck_weights):
        if mine[name] > 0.0:
            group.add([index], mine[name], "REPLACE")

# ---------------------------------------------------------------- the Meshy character
before = set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=MESHY)
new = set(bpy.data.objects) - before
m_arm = [o for o in new if o.type == "ARMATURE"][0]
m_body = max((o for o in new if o.type == "MESH"), key=lambda o: len(o.data.vertices))


def bone_z(name):
    return (m_arm.matrix_world @ m_arm.data.bones[name].head_local).z


head_z, neck_z = bone_z("Head"), bone_z("neck")
image = None
for slot in m_body.material_slots:
    for node in slot.material.node_tree.nodes:
        if node.type == "TEX_IMAGE" and node.image:
            image = node.image
wide, tall = image.size
atlas = np.array(image.pixels[:], dtype=np.float32).reshape(tall, wide, 4)

bm = bmesh.new()
bm.from_mesh(m_body.data)
if NATIVE_NECK and not BEARD_DROP:
    # Split the original throat at a level below the chin. Interpolating the
    # cut in Blender keeps the weights and the UVs on the actual edge.
    section = head_z - min(0.032, (head_z - neck_z) * 0.48)
    transform = m_body.matrix_world
    bmesh.ops.bisect_plane(bm, geom=list(bm.verts) + list(bm.edges) + list(bm.faces),
                           plane_co=transform.inverted() @ Vector((0, 0, section)),
                           plane_no=transform.to_3x3().transposed() @ Vector((0, 0, 1)))
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])
    bm.verts.index_update()
    bm.faces.index_update()
bm.faces.ensure_lookup_table()
bm.verts.ensure_lookup_table()
uv0 = bm.loops.layers.uv[0]
world = m_body.matrix_world
at = [world @ v.co for v in bm.verts]


def middle(f):
    return sum((at[v.index] for v in f.verts), Vector()) / len(f.verts)


# Loose pieces (points on one spot count as one): the biggest is the body, the eyeballs a small round pair.
parent = list(range(len(bm.verts)))


def root(i):
    while parent[i] != i:
        parent[i] = parent[parent[i]]
        i = parent[i]
    return i


spots = {}
for v in bm.verts:
    p = at[v.index]
    key = (round(p.x, 5), round(p.y, 5), round(p.z, 5))
    if key in spots:
        parent[root(v.index)] = root(spots[key])
    else:
        spots[key] = v.index
for e in bm.edges:
    parent[root(e.verts[0].index)] = root(e.verts[1].index)
sizes, boxes = {}, {}
for v in bm.verts:
    r, p = root(v.index), at[v.index]
    sizes[r] = sizes.get(r, 0) + 1
    lo, hi = boxes.setdefault(r, (p.copy(), p.copy()))
    for i in range(3):
        lo[i], hi[i] = min(lo[i], p[i]), max(hi[i], p[i])
body_piece = max(sizes, key=sizes.get)
round_ones = []
for r, (lo, hi) in boxes.items():
    size, mid = hi - lo, (lo + hi) / 2
    if r != body_piece and max(size) < 0.07 and min(size) > 0.3 * max(size) and mid.z > head_z:
        round_ones.append((r, mid))
eye_pieces, most = set(), 0
for i, (ra, a) in enumerate(round_ones):
    for rb, b in round_ones[i + 1:]:
        off = abs(a.x + b.x) + abs(a.z - b.z) + abs(a.y - b.y)
        if a.x * b.x < 0 and abs(a.x - b.x) > 0.03 and off < 0.01 and sizes[ra] + sizes[rb] > most:
            most, eye_pieces = sizes[ra] + sizes[rb], {ra, rb}
EYES_AT = option("--eyes", "")
M_BROW_RISE = None
EYES_HOW = "eyeballs"
if eye_pieces:
    eye_mids = [(boxes[r][0] + boxes[r][1]) / 2 for r in eye_pieces]
else:
    # No eyeballs: the eyes are painted on. The head is looked at from the front, one
    # ray every 2 mm, and the eyes are the level pair of dark marks with skin either side.
    seen_from_front = BVHTree.FromPolygons(at, [[v.index for v in f.verts] for f in bm.faces])
    crown_at = max(p.z for p in at)
    STEP = 0.002
    columns = [(i - 70) * STEP for i in range(141)]
    rows = [head_z + j * STEP for j in range(int((crown_at - head_z) / STEP) + 1)]
    value_at = np.zeros((len(rows), len(columns)), dtype=np.float32)
    warm_at = np.zeros((len(rows), len(columns)), dtype=bool)
    depth_at = np.zeros((len(rows), len(columns)), dtype=np.float32)
    cool_at = np.zeros((len(rows), len(columns)), dtype=bool)
    for j, z in enumerate(rows):
        for i, x in enumerate(columns):
            hit, _normal, index, _far = seen_from_front.ray_cast(Vector((x, -1.0, z)), Vector((0.0, 1.0, 0.0)))
            if hit is None:
                continue
            f = bm.faces[index]
            shares = poly_3d_calc([at[v.index] for v in f.verts], hit)
            uv = sum((loop[uv0].uv * share for loop, share in zip(f.loops, shares)), Vector((0.0, 0.0)))
            r, g, b = atlas[min(max(int(uv.y * tall), 0), tall - 1), min(max(int(uv.x * wide), 0), wide - 1), :3]
            value_at[j, i] = max(r, g, b)
            warm_at[j, i] = max(r, g, b) > 0.45 and r > b * 1.25
            cool_at[j, i] = b > r * 0.95
            depth_at[j, i] = hit.y
    dark = np.zeros_like(warm_at)
    for j in range(len(rows)):
        skin_here = np.nonzero(warm_at[j])[0]
        if len(skin_here) > 8:
            dark[j, skin_here[0]:skin_here[-1]] = (value_at[j, skin_here[0]:skin_here[-1]] < 0.3)                 & (value_at[j, skin_here[0]:skin_here[-1]] > 0.0)
    marks, label = [], np.zeros(dark.shape, dtype=np.int32)
    for j, i in zip(*np.nonzero(dark)):
        if label[j, i]:
            continue
        stack, cells = [(j, i)], []
        label[j, i] = len(marks) + 1
        while stack:
            cj, ci = stack.pop()
            cells.append((cj, ci))
            for nj, ni in ((cj + 1, ci), (cj - 1, ci), (cj, ci + 1), (cj, ci - 1)):
                if 0 <= nj < dark.shape[0] and 0 <= ni < dark.shape[1] and dark[nj, ni] and not label[nj, ni]:
                    label[nj, ni] = len(marks) + 1
                    stack.append((nj, ni))
        marks.append(cells)
    spots_found = []
    for cells in marks:
        if 3 <= len(cells) <= 150:
            js, is_ = np.array([c[0] for c in cells]), np.array([c[1] for c in cells])
            spots_found.append((columns[int(round(is_.mean()))], rows[int(round(js.mean()))],
                                float(np.median(depth_at[js, is_])), len(cells)))
    pairs = []
    for n, a in enumerate(spots_found):
        for b in spots_found[n + 1:]:
            level = abs(a[1] - b[1]) < 0.008 and abs(a[0] + b[0]) < 0.012 and 0.03 < abs(a[0] - b[0]) < 0.1                 and abs(a[2] - b[2]) < 0.012
            high_enough = (a[1] - head_z) > 0.3 * (crown_at - head_z)
            if level and high_enough and a[0] * b[0] < 0:
                pairs.append(((a[1] + b[1]) / 2, a, b))
    # Pale eyes (blue or grey, no dark line round them) leave no dark mark. They are then
    # the level pair of marks that aren't skin at all, and the coolest such pair: a brow or
    # a beard is a warm grey, a wrinkle is skin in shadow.
    pale = None
    if not pairs and not EYES_AT:
        odd = np.zeros_like(warm_at)
        for j in range(len(rows)):
            skin_here = np.nonzero(warm_at[j])[0]
            if len(skin_here) > 8:
                span = slice(skin_here[0], skin_here[-1])
                odd[j, span] = ~warm_at[j, span] & (value_at[j, span] > 0.0)
        seen, pale_spots = np.zeros(odd.shape, dtype=bool), []
        for j, i in zip(*np.nonzero(odd)):
            if seen[j, i]:
                continue
            stack, cells = [(j, i)], []
            seen[j, i] = True
            while stack:
                cj, ci = stack.pop()
                cells.append((cj, ci))
                for nj, ni in ((cj + 1, ci), (cj - 1, ci), (cj, ci + 1), (cj, ci - 1)):
                    if 0 <= nj < odd.shape[0] and 0 <= ni < odd.shape[1] and odd[nj, ni] and not seen[nj, ni]:
                        seen[nj, ni] = True
                        stack.append((nj, ni))
            if 3 <= len(cells) <= 150:
                js, is_ = np.array([c[0] for c in cells]), np.array([c[1] for c in cells])
                pale_spots.append((columns[int(round(is_.mean()))], rows[int(round(js.mean()))],
                                   float(np.median(depth_at[js, is_])), float(cool_at[js, is_].mean())))
        coolest = 0.5
        for n, a in enumerate(pale_spots):
            for b in pale_spots[n + 1:]:
                level = (abs(a[1] - b[1]) < 0.008 and abs(a[0] + b[0]) < 0.012 and 0.03 < abs(a[0] - b[0]) < 0.1
                         and abs(a[2] - b[2]) < 0.012)
                high_enough = (a[1] - head_z) > 0.3 * (crown_at - head_z)
                if level and high_enough and a[0] * b[0] < 0 and min(a[3], b[3]) > 0.25 and a[3] + b[3] > coolest:
                    coolest, pale = a[3] + b[3], (a, b)
    EYES_HOW = "painted, dark"
    if EYES_AT:
        ex, ez = (float(c) for c in EYES_AT.split(","))
        hit = seen_from_front.ray_cast(Vector((ex, -1.0, ez)), Vector((0.0, 1.0, 0.0)))[0]
        if hit is None:
            raise SystemExit("--eyes %s is off the head: nothing is there. Read them from `character.py measure`"
                             % EYES_AT)
        eye_mids = [Vector((side * ex, hit.y, ez)) for side in (1.0, -1.0)]
        EYES_HOW = "given"
    elif pale:
        a, b = pale
        eye_mids = [Vector((a[0], a[2], a[1])), Vector((b[0], b[2], b[1]))]
        EYES_HOW = "painted, pale"
    elif pairs:
        # Brows are a level pair too: the eyes are the lower one.
        _height, a, b = min(pairs, key=lambda pair: pair[0])
        above = [h for h, _a, _b in pairs if 0.01 < h - _height < 0.05]
        if above:
            M_BROW_RISE = min(above) - _height
        eye_mids = [Vector((a[0], a[2], a[1])), Vector((b[0], b[2], b[1]))]
    elif MEASURE:
        eye_mids, EYES_HOW = None, "not found"
    else:
        raise SystemExit("no eyes found on the Meshy head: give them with --eyes x,z (metres)")
    if eye_mids:
        print("painted eyes at", [tuple(round(c, 3) for c in eye) for eye in eye_mids])
if MEASURE:
    # The face as it is seen from the front, a point every millimetre, with what was found.
    front_tree = BVHTree.FromPolygons(at, [[v.index for v in f.verts] for f in bm.faces])
    top_at = max(p.z for p in at)
    low, high, half, mm = head_z - 0.06, top_at + 0.02, 0.2, 0.001
    across, up = int(round(2 * half / mm)), int(round((high - low) / mm))
    seen_picture = np.zeros((up, across, 4), dtype=np.float32)
    seen_picture[:, :, :] = (0.62, 0.66, 0.7, 1.0)
    for j in range(up):
        for i in range(across):
            hit, _normal, index, _far = front_tree.ray_cast(Vector((-half + i * mm, -1.0, low + j * mm)),
                                                            Vector((0.0, 1.0, 0.0)))
            if hit is None:
                continue
            f = bm.faces[index]
            shares = poly_3d_calc([at[v.index] for v in f.verts], hit)
            uv = sum((loop[uv0].uv * share for loop, share in zip(f.loops, shares)), Vector((0.0, 0.0)))
            seen_picture[j, i, :3] = atlas[min(max(int(uv.y * tall), 0), tall - 1),
                                           min(max(int(uv.x * wide), 0), wide - 1), :3]
    written = bpy.data.images.new("measure", across, up)
    written.pixels.foreach_set(seen_picture.ravel())
    written.filepath_raw = MEASURE
    written.file_format = "PNG"
    written.save()
    found = None
    if eye_mids:
        found = [round((abs(eye_mids[0].x) + abs(eye_mids[1].x)) / 2, 3), round((eye_mids[0].z + eye_mids[1].z) / 2, 3)]
    with open(os.path.splitext(MEASURE)[0] + ".json", "w") as handle:
        json.dump({"eyes": found, "how": EYES_HOW if not eye_pieces else "eyeballs", "left": -half, "low": round(low, 4),
                   "step": mm, "vroid_eye_x": round(abs(v_eyes["Left"].x - v_eyes["Right"].x) / 2, 4), "head_bone": round(head_z, 4), "crown": round(top_at, 4)}, handle, indent=1)
    print("measured", MEASURE, found)
    sys.exit(0)
m_mid = (eye_mids[0] + eye_mids[1]) / 2
for r, mid in round_ones:
    if any((mid - eye).length < 0.04 for eye in eye_mids):
        eye_pieces.add(r)


def paint_at(u, v):
    return atlas[min(max(int(v * tall), 0), tall - 1), min(max(int(u * wide), 0), wide - 1), :3]


def paint_of(f):
    uvs = [loop[uv0].uv for loop in f.loops]
    mid = sum(uvs, Vector((0.0, 0.0))) / len(uvs)
    return paint_at(mid.x, mid.y)


# This character's own skin and hair colours: the cheek under each eye, and the crown.
# Auburn hair is as bright and warm as skin, so the two are told apart by which is nearer.
body_faces = [f for f in bm.faces if root(f.verts[0].index) == body_piece]
crown_z = max(at[v.index].z for f in body_faces for v in f.verts)
cheeks, crown = [], []
for f in body_faces:
    c = middle(f)
    if c.z > crown_z - 0.035:
        crown.append(paint_of(f))
    for eye in eye_mids:
        if abs(c.x - eye.x) < 0.02 and abs(c.z - (eye.z - 0.035)) < 0.012 and c.y < eye.y + 0.02:
            cheeks.append(paint_of(f))
SKIN_REF = np.median(np.array(cheeks), axis=0)
HAIR_REF = np.median(np.array(crown), axis=0)
# How strongly coloured this skin is. A grey beard, white hair or a pale cap can be nearer
# the skin's colour than the crown's (which under a hat is the hat), but none is as coloured.
SKIN_COLOURED = (float(max(SKIN_REF)) - float(min(SKIN_REF))) / max(float(max(SKIN_REF)), 1e-3)


def skin_paint(r, g, b):
    """This paint is skin: bright and warm, as coloured as the cheek, and nearer its colour than the crown's."""
    value = max(r, g, b)
    saturation = (value - min(r, g, b)) / max(value, 1e-3)
    here = np.array((r, g, b))
    nearer = np.linalg.norm(here - SKIN_REF) < np.linalg.norm(here - HAIR_REF)
    return bool(nearer and value > 0.33 and r > b * 1.25 and SKIN_COLOURED * 0.55 < saturation < 0.78 and g > 0.2)


def is_skin(f):
    """Most of the triangle's paint is skin: bright and warm, and nearer the cheek's colour than the crown's."""
    uvs = [loop[uv0].uv for loop in f.loops]
    mid = sum(uvs, Vector((0.0, 0.0))) / len(uvs)
    points = [mid] + [(mid + uv) / 2 for uv in uvs]
    hits = 0
    for p in points:
        if skin_paint(*paint_at(p.x, p.y)):
            hits += 1
    return hits * 2 > len(points)


# A beard: seen from the front, most of the paint between the nose and the chin is not skin.
front_of_face = BVHTree.FromPolygons(at, [[v.index for v in f.verts] for f in bm.faces])
beard_seen, mouth_seen = 0, 0
for step_down in range(8, 21):
    for step_across in range(-9, 10):
        hit, _normal, index, _far = front_of_face.ray_cast(
            Vector((m_mid.x + step_across * 0.005, -1.0, m_mid.z - step_down * 0.005)), Vector((0.0, 1.0, 0.0)))
        if hit is None or root(bm.faces[index].verts[0].index) != body_piece:
            continue
        f = bm.faces[index]
        shares = poly_3d_calc([at[v.index] for v in f.verts], hit)
        uv = sum((loop[uv0].uv * share for loop, share in zip(f.loops, shares)), Vector((0.0, 0.0)))
        mouth_seen += 1
        beard_seen += 0 if skin_paint(*paint_at(uv.x, uv.y)) else 1
BEARD_SHARE = beard_seen / max(mouth_seen, 1)
BEARDED = mouth_seen >= 40 and BEARD_SHARE > 0.35
# Where the beard begins: coming down the middle of the face from the nose, the first
# paint that is not skin (the top of the moustache, or of the beard below a bare lip).
# From there down a bearded face is kept just as it was painted, moustache, lip and beard:
# the new face shows above it, and its mouth works unseen behind.
BEARD_TOP = None
if BEARDED:
    tops = []
    for step_across in (-2, -1, 0, 1, 2):
        for step_down in range(15, 60):
            z = m_mid.z - step_down * 0.002
            hit, _normal, index, _far = front_of_face.ray_cast(
                Vector((m_mid.x + step_across * 0.006, -1.0, z)), Vector((0.0, 1.0, 0.0)))
            if hit is None or root(bm.faces[index].verts[0].index) != body_piece:
                continue
            f = bm.faces[index]
            shares = poly_3d_calc([at[v.index] for v in f.verts], hit)
            uv = sum((loop[uv0].uv * share for loop, share in zip(f.loops, shares)), Vector((0.0, 0.0)))
            if not skin_paint(*paint_at(uv.x, uv.y)):
                tops.append(z)
                break
    if len(tops) >= 3:
        BEARD_TOP = sorted(tops)[len(tops) // 2]
    else:
        BEARDED = False
if BEARD_MOUTH and not (BEARD_DROP and NATIVE_NECK and len(BEARD_MOUTH) == 3):
    raise ValueError("beard_mouth needs a drop, width and height with beard_drop and native_neck")
if BEARD_DROP:
    BEARDED = True
    BEARD_TOP = m_mid.z - BEARD_DROP
if JAW_FORWARD and BEARDED:
    raise ValueError("The fitter detected a beard. Omit jaw_forward to keep the mouth behind it.")

# A beard is painted on big triangles, and the old skin is cut away a whole triangle at a
# time: the beard's edge would come out in teeth and the moustache lose its middle. On a
# bearded face, each triangle along the top of the moustache that is part skin, part not,
# is divided (twice) so the cut follows the painted edge closely.
BEARD_DIVIDED = 0


def part_skin(f):
    uvs = [loop[uv0].uv for loop in f.loops]
    if len(uvs) != 3:
        return False
    hits = 0
    for one, two, three in ((0.6, 0.2, 0.2), (0.2, 0.6, 0.2), (0.2, 0.2, 0.6), (0.34, 0.33, 0.33),
                            (0.45, 0.45, 0.1), (0.1, 0.45, 0.45), (0.45, 0.1, 0.45)):
        point = uvs[0] * one + uvs[1] * two + uvs[2] * three
        hits += 1 if skin_paint(*paint_at(point.x, point.y)) else 0
    return 0 < hits < 7


if BEARDED:
    for _ in range(2):
        mixed = [f for f in bm.faces if root(f.verts[0].index) == body_piece
                 and BEARD_TOP - 0.012 < middle(f).z < m_mid.z - 0.01 and middle(f).y < m_mid.y + 0.1
                 and abs(middle(f).x - m_mid.x) < 0.045
                 and part_skin(f)]
        if not mixed:
            break
        BEARD_DIVIDED += len(mixed)
        known = len(bm.verts)
        bmesh.ops.subdivide_edges(bm, edges=list({e for f in mixed for e in f.edges}), cuts=1, use_grid_fill=True)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])
        bm.verts.index_update()
        bm.faces.index_update()
        bm.verts.ensure_lookup_table()
        bm.faces.ensure_lookup_table()
        at = [world @ v.co for v in bm.verts]
        # Each new point belongs to the piece of a point it is joined to.
        parent.extend(range(known, len(bm.verts)))
        for v in bm.verts[known:]:
            for e in v.link_edges:
                other = e.other_vert(v)
                if other.index < known:
                    parent[v.index] = root(other.index)
                    break
in_body = [root(f.verts[0].index) == body_piece for f in bm.faces]
mids = [middle(f) for f in bm.faces]
neck_at = m_arm.matrix_world @ m_arm.data.bones["Head"].head_local
# Below the head bone only the neck is skin to take: within a hand's width of it. Further
# out is a shoulder, a collar or a hood, whatever its colour.
skin = {f.index for f in bm.faces if in_body[f.index] and mids[f.index].z > neck_z and is_skin(f)
        and (BEARD_TOP is None or mids[f.index].z > BEARD_TOP)
        and (mids[f.index].z > head_z
             or math.hypot(mids[f.index].x - neck_at.x, mids[f.index].y - neck_at.y) < 0.085)}
# A pale shirt passes for skin too. Keep only the patches that reach the head: the
# shoulders under the scarf are patches of their own, and stay.
patch = {i: i for i in skin}


def patch_of(i):
    while patch[i] != i:
        patch[i] = patch[patch[i]]
        i = patch[i]
    return i


seen_at = {}
for i in skin:
    for v in bm.faces[i].verts:
        p = at[v.index]
        key = (round(p.x, 5), round(p.y, 5), round(p.z, 5))
        if key in seen_at:
            patch[patch_of(i)] = patch_of(seen_at[key])
        else:
            seen_at[key] = i
on_head = {patch_of(i) for i in skin if mids[i].z > head_z + 0.03}
skin = {i for i in skin if patch_of(i) in on_head}
# A hat's faded cloth, or sunlit grey hair, can pass for skin as well. A patch of the face
# comes down to the eyes or lower (cheeks, nose, ears, neck), or else lies wholly at the
# front of the head (a forehead cut off by heavy brows). A patch that does neither is up
# on the hat or the crown, and stays.
face_front = min((mids[i].y for i in skin if abs(mids[i].z - m_mid.z) < 0.02), default=None)
lowest, furthest_back = {}, {}
for i in skin:
    lowest[patch_of(i)] = min(lowest.get(patch_of(i), 1e9), mids[i].z)
    furthest_back[patch_of(i)] = max(furthest_back.get(patch_of(i), -1e9), mids[i].y)
SKIN_LEFT_ON_TOP = 0
if face_front is not None:
    of_the_face = {called for called in lowest
                   if lowest[called] < m_mid.z + 0.04 or furthest_back[called] < face_front + 0.07}
    SKIN_LEFT_ON_TOP = sum(1 for i in skin if patch_of(i) not in of_the_face)
    skin = {i for i in skin if patch_of(i) in of_the_face}
# The painted shadow under the old chin is skin too dark to pass for it, and would show
# as a blot below the new chin. It goes with the skin it touches: under the face only,
# and only paint of the skin's own hue, which a scarf or collar isn't.
skin_hue = SKIN_REF / np.linalg.norm(SKIN_REF)


def key_of(v):
    p = at[v.index]
    return (round(p.x, 5), round(p.y, 5), round(p.z, 5))


def shaded_skin(f):
    if BEARD_TOP is not None:
        return False
    c = mids[f.index]
    if not (head_z - 0.015 < c.z < m_mid.z - 0.03 and abs(c.x - m_mid.x) < 0.05 and c.y < m_mid.y + 0.07):
        return False
    paint = np.array(paint_of(f), dtype=np.float64)
    size = np.linalg.norm(paint)
    return size > 0.08 and float(paint @ skin_hue) / size > math.cos(math.radians(6.0))


under_chin = [f for f in bm.faces if in_body[f.index] and f.index not in skin and shaded_skin(f)]
touched = {key_of(v) for i in skin for v in bm.faces[i].verts}
shadow_taken = 0
for _ in range(20):
    more = [f for f in under_chin if f.index not in skin and any(key_of(v) in touched for v in f.verts)]
    if not more:
        break
    for f in more:
        skin.add(f.index)
        touched.update(key_of(v) for v in f.verts)
    shadow_taken += len(more)
# Paint that isn't skin but sits in the skin (a brow, a lash, a mouth line): a
# triangle with skin on two sides is face too.
for _ in range(6):
    more = [f.index for f in bm.faces
            if f.index not in skin and in_body[f.index] and mids[f.index].z >= head_z
            and (BEARD_TOP is None or mids[f.index].z > BEARD_TOP)
            and sum(1 for e in f.edges for g in e.link_faces if g.index in skin) >= 2]
    if not more:
        break
    skin.update(more)
# On painted heads the brow, lip and eyelids can be joined to the hair, while
# the hair itself can be the colour of a cheek. Use the measured window only
# on the front surface. Keep the back of the skull and the neck cut independent.
if FACE_WINDOW:
    half_width, forehead, jaw, depth = FACE_WINDOW
    for f in bm.faces:
        i = f.index
        c = mids[i]
        if not in_body[i] or c.z <= neck_z:
            continue
        x, y, z = c - m_mid
        if BEARDED and c.z <= BEARD_TOP:
            skin.discard(i)
        elif z > forehead or (z > -jaw and abs(x) > half_width):
            skin.discard(i)
        elif z > -jaw and y < depth:
            skin.add(i)
    if not any(abs(mids[i].z - m_mid.z) < 0.01 for i in skin):
        raise ValueError("face_window misses the face at eye height; check measure and depth")

# Keep the whole collar, including triangles crossing the cut. A centroid test
# can take a wedge out of the shoulder even when the new neck is long enough.
if NECK_JOIN:
    if head_z <= neck_z:
        raise ValueError("neck_join requires a head bone above the neck")
    join_z = head_z - min(NECK_JOIN, (head_z - neck_z) * 0.7)
    skin = {i for i in skin if min(at[v.index].z for v in bm.faces[i].verts) > join_z}
    if not BEARDED:
        # Painted stubble sometimes survives below the mouth as a second jaw.
        # Limit the cut to the front of the chin, clear of the collar and ears.
        for i, c in enumerate(mids):
            if (in_body[i] and join_z < c.z < m_mid.z - 0.04
                    and abs(c.x - neck_at.x) < 0.067 and c.y < neck_at.y - 0.065
                    and min(at[v.index].z for v in bm.faces[i].verts) > join_z):
                skin.add(i)

if NATIVE_NECK:
    # Retain the continuous skin from the clavicles to the underside of the jaw.
    # The old chin may reach below the head pivot, particularly on children.
    if head_z <= neck_z or NECK_JOIN:
        raise ValueError("native_neck needs a rising neck and replaces neck_join")
    base = m_arm.matrix_world @ m_arm.data.bones["neck"].head_local
    def throat_axis(z):
        return base.lerp(neck_at, min(1.0, max(0.0, (z - neck_z) / (head_z - neck_z))))

    radius = min(0.056, (head_z - neck_z) * 0.73)
    high = head_z + NATIVE_NECK
    samples = []
    bridge = not BEARDED and not BEARD_DROP
    for i, p in enumerate(mids):
        if not in_body[i]:
            continue
        axis = throat_axis(p.z)
        distance = math.hypot(p.x - axis.x, p.y - axis.y)
        if neck_z < p.z < head_z and distance < radius * 1.5 and p.y < axis.y:
            shade = paint_of(bm.faces[i])
            if skin_paint(*shade):
                samples.append(shade)
        if bridge and p.z <= section:
            skin.discard(i)
        elif bridge and p.z < high + 0.014 and (distance < radius * 1.35 or
                (abs(p.x - axis.x) < 0.068 and p.y < axis.y - 0.01)):
            skin.add(i)
        elif p.z < high and (distance < radius * 1.65 or p.z < head_z - 0.015 or
                           (not BEARDED and abs(p.x - axis.x) < 0.065 and p.y < axis.y)):
            skin.discard(i)
        elif (not BEARDED and head_z - 0.015 < p.z < m_mid.z - 0.04
              and abs(p.x - axis.x) < 0.065 and p.y < axis.y - radius):
            skin.add(i)
        if bridge and HIGH_COLLAR and section < p.z < head_z + 0.04:
            # Scarves and upturned collars climb past the throat. Their dye
            # differs from the cheek even on shaded triangles.
            dye = paint_of(bm.faces[i])
            hue = dye / max(np.linalg.norm(dye), 1e-5)
            # Grey stubble can match the coat. Keep the projecting front
            # of the old jaw inside the cut even when it is discoloured.
            jaw_floor = m_mid.z - FACE_WINDOW[2] if FACE_WINDOW else head_z - 0.025
            projecting_jaw = (abs(p.x - axis.x) < 0.068 and p.y < axis.y - radius * 1.25
                              and p.z > jaw_floor)
            if not projecting_jaw and np.linalg.norm(hue - skin_hue) > 0.14:
                skin.discard(i)
        if BARE_SCALP and p.z > m_mid.z - 0.016 and abs(p.x - m_mid.x) < 0.092 and p.y < m_mid.y + 0.23:
            # The crown itself is skin, so the usual comparison with the
            # hair sample misclassifies the temples on a bald head.
            pigment = paint_of(bm.faces[i])
            hue = pigment / max(np.linalg.norm(pigment), 1e-5)
            if abs(p.x - m_mid.x) < 0.082 or np.linalg.norm(hue - skin_hue) < 0.107:
                skin.add(i)
    if len(samples) >= 6:
        # Blend the lit throat into the cheek without baking in chin shadow.
        lit = np.percentile(samples, 85, axis=0)
        SKIN_REF = 0.22 * SKIN_REF + 0.78 * lit

at_eyes = [at[v.index] for i in skin for v in bm.faces[i].verts if abs(at[v.index].z - m_mid.z) < 0.01]
m_width = max(p.x for p in at_eyes) - min(p.x for p in at_eyes)
m_front = min(p.y for p in at_eyes)
# Hair hanging over the temples (sideburns, a fringe swept across) hides the sides of the
# face, and it measures narrow. The eyes don't lie: a face much narrower than its eyes'
# spacing says is sized by the eyes instead. (A VRoid face's eyes are wider-set than a Meshy
# face's: for the same width, 1.11 to 1.25 times, measured on the twins and the bell-ringer.)
SIZED_BY = "the face's width"
by_eyes = (abs(eye_mids[0].x - eye_mids[1].x) / abs(v_eyes["Left"].x - v_eyes["Right"].x)) * 1.19
if FACE_WINDOW:
    m_width = 2 * half_width
    SIZED_BY = "the measured face window"
elif m_width / v_width < 0.75 * by_eyes:
    m_width = by_eyes * v_width
    SIZED_BY = "the eyes' spacing (hair hides the sides of the face)"
# The body's own chin: straight down the middle of the face from the eyes, where the
# skin stops or falls back to the neck.
down_the_face = BVHTree.FromPolygons(at, [[v.index for v in f.verts] for f in bm.faces])
m_size = m_width / v_width
# The body's own brows, seen from the front above each eye: paint that isn't skin. Their
# colour is the new brows' (the crown's would be a hat's, under a hat), and their height.
brow_seen, brow_high = [], []
for eye in eye_mids:
    for step_up in range(4, 19):
        for step_across in range(-4, 5):
            x, z = eye.x + step_across * 0.005, m_mid.z + step_up * 0.003
            hit, _normal, index, _far = down_the_face.ray_cast(Vector((x, -1.0, z)), Vector((0.0, 1.0, 0.0)))
            if hit is None or not in_body[index] or hit.y > m_front + 0.03:
                continue
            f = bm.faces[index]
            shares = poly_3d_calc([at[v.index] for v in f.verts], hit)
            uv = sum((loop[uv0].uv * share for loop, share in zip(f.loops, shares)), Vector((0.0, 0.0)))
            paint = paint_at(uv.x, uv.y)
            if not skin_paint(*paint) and 0.08 < max(paint) < 0.92:
                brow_seen.append(paint)
                brow_high.append(z - m_mid.z)
BROW_PAINT = [float(c) for c in np.median(np.array(brow_seen), axis=0)] if len(brow_seen) >= 12 else None
if M_BROW_RISE is None and len(brow_high) >= 12:
    M_BROW_RISE = float(np.median(np.array(brow_high)))
m_chin = chin_of(down_the_face, m_mid.x, m_mid.z, m_size, lambda index: index in skin)
gone = [f for f in bm.faces if f.index in skin or root(f.verts[0].index) in eye_pieces]
taken = len(gone)
if NECK_JOIN and not BEARDED:
    # Tuck the exposed rim inside the donor neck. Treat UV seam copies alike.
    rim = {key_of(v) for i in skin for v in bm.faces[i].verts if at[v.index].z < head_z}
    local = world.inverted()
    for v in bm.verts:
        if key_of(v) not in rim:
            continue
        point = at[v.index].copy()
        offset = point - neck_at
        radius_xy = math.hypot(offset.x, offset.y)
        if 0.001 < radius_xy < 0.115:
            fraction = min(1.0, (head_z - neck_z) * 0.42 / radius_xy)
            point.x = neck_at.x + offset.x * fraction
            point.y = neck_at.y + offset.y * fraction
            v.co = local @ point
if NATIVE_NECK and bridge:
    # Trace the first surface met from inside the neck, excluding collars
    # and trailing hair which can cross the same horizontal section.
    centre = throat_axis(section)
    centre.z = section
    contour = {}
    for v in bm.verts:
        p = at[v.index]
        delta = p - centre
        if abs(delta.z) > 0.00001 or not 0.005 < delta.length < 0.105:
            continue
        ray = delta.normalized()
        hit = down_the_face.ray_cast(centre, ray)[0]
        if hit is not None and (hit - p).length < 0.001:
            contour[key_of(v)] = v
    ring = sorted(contour.values(), key=lambda v: math.atan2(at[v.index].y - centre.y,
                                                            at[v.index].x - centre.x))
    if len(ring) < 6:
        raise ValueError("No closed throat below the chin; check neck and head bones")
    # UV seams can carry duplicate positions. Record the lower edge before
    # adding vertices, then interpolate towards full head control at the jaw.
    deform = bm.verts.layers.deform.verify()
    groups = m_body.vertex_groups
    inverse = world.inverted()
    rim = [(at[v.index].copy(), list(v[deform].items())) for v in ring]
    # Unwrap the new throat as a strip. Its bottom row inherits the actual
    # collar edge around the neck, including the shadow on the far side.
    # Fade into the same cheek tone the face bake uses at the jaw.
    edge = []
    for v in ring:
        colours = [paint_at(*loop[uv0].uv) for loop in v.link_loops
                   if loop.face.index not in skin]
        shade = np.median(colours, axis=0) if colours else SKIN_REF
        edge.append(shade if skin_paint(*shade) else SKIN_REF)
    # Space the samples by arc length so dense seams don't stretch the paint.
    arc = np.cumsum([0.0] + [(ring[i].co - ring[i - 1].co).length for i in range(len(ring))])
    arc /= arc[-1]
    width, height = 256, 64
    around = np.arange(width) / width
    colours = np.array([edge[-1]] + edge)
    row = np.stack([np.interp(around, arc, channel) for channel in colours.T], axis=1)
    ramp = np.ones((height, width, 4), dtype=np.float32)
    for y in range(height):
        t = smooth(0.0, 0.76, y / (height - 1))
        ramp[y, :, :3] = (1 - t) * row + t * SKIN_REF
    strip = bpy.data.images.new("Throat", width, height, alpha=False)
    strip.pixels.foreach_set(ramp.ravel())
    strip.pack()
    throat_material = bpy.data.materials.new("Throat")
    throat_material.use_nodes = True
    tree = throat_material.node_tree
    texture = tree.nodes.new("ShaderNodeTexImage")
    texture.image = strip
    shader = next(node for node in tree.nodes if node.type == "BSDF_PRINCIPLED")
    tree.links.new(texture.outputs["Color"], shader.inputs["Base Color"])
    throat_slot = len(m_body.data.materials)
    m_body.data.materials.append(throat_material)
    lower = ring
    for step in range(1, 7):
        t = step / 6.0
        z = section + (high + 0.032 - section) * t
        upper = []
        blend = smooth(0.0, 0.86, t)
        for point, weights in rim:
            d = point - centre
            d.z = 0.0
            # The jaw end closes inside the skull, while the base follows
            # each person's own neck width, including asymmetry.
            size = radius * (0.82 - 0.38 * smooth(0.43, 1.0, t))
            transition = 0.28 if HIGH_COLLAR else 0.46
            offset = d.lerp(d.normalized() * size, smooth(0, transition, t))
            axis = throat_axis(z)
            v = bm.verts.new(inverse @ Vector((axis.x + offset.x, axis.y + offset.y, z)))
            for idx, w in weights:
                v[deform][idx] = w * (1 - blend)
            idx = groups["Head"].index
            v[deform][idx] = dict(weights).get(idx, 0.0) * (1 - blend) + blend
            upper.append(v)
        for i in range(len(upper)):
            f = bm.faces.new((lower[i-1], lower[i], upper[i], upper[i-1]))
            f.smooth = True
            f.material_index = throat_slot
            for loop in f.loops:
                right = loop.vert in (lower[i], upper[i])
                level = step if loop.vert in (upper[i-1], upper[i]) else step - 1
                loop[uv0].uv = (arc[i + int(right)] + 0.5 / width,
                                (0.5 + (height - 1) * level / 6.0) / height)
        lower = upper
elif NATIVE_NECK:
    # Ease the body's upper neck into the jaw. UV splits at the same position
    # receive the same location and weights, even when one borders the cut.
    inverse = world.inverted()
    groups = m_body.vertex_groups
    deform = bm.verts.layers.deform.verify()
    # Do not stretch a hat ribbon, loose lock or jacket into the throat.
    # Look up welded positions so duplicate UV vertices move together.
    throat = set()
    for i, c in enumerate(mids):
        if not in_body[i] or not neck_z - 0.015 < c.z < high + 0.025:
            continue
        rgb = paint_of(bm.faces[i])
        if np.linalg.norm(rgb / max(np.linalg.norm(rgb), 1e-5) - skin_hue) < 0.14:
            throat.update(key_of(v) for v in bm.faces[i].verts)
    for v in bm.verts:
        p = at[v.index]
        if not neck_z < p.z < high + 0.012 or key_of(v) not in throat:
            continue
        axis = throat_axis(p.z)
        delta = p - axis
        distance = math.hypot(delta.x, delta.y)
        if distance > radius * 1.3 or distance < 0.001:
            continue
        z = p.z
        influence = smooth(neck_z, head_z, z)
        target = radius * (1.0 - 0.37 * smooth(head_z - 0.004, high + 0.026, z))
        scale_xy = 1 + influence * (target / distance - 1)
        v.co = inverse @ Vector((axis.x + delta.x * scale_xy, axis.y + delta.y * scale_xy, z))
        blend = smooth(neck_z, high, z)
        weights = v[deform]
        for index, old in list(weights.items()):
            weights[index] = old * (1 - influence)
        for name, share in (("Head", blend), ("neck", 1 - blend)):
            index = groups[name].index
            weights[index] = dict(weights.items()).get(index, 0.0) + influence * share
bmesh.ops.delete(bm, geom=gone, context="FACES")
# Scraps the skin left behind on the head (a painted brow, a lash): small islands, where the hair is one big one.
# Deleting faces leaves the rest with their old numbers: number them again before counting by them.
bm.faces.index_update()
bm.faces.ensure_lookup_table()
island = list(range(len(bm.faces)))


def island_of(i):
    while island[i] != i:
        island[i] = island[island[i]]
        i = island[i]
    return i


first_at = {}
for f in bm.faces:
    for v in f.verts:
        p = world @ v.co
        key = (round(p.x, 5), round(p.y, 5), round(p.z, 5))
        if key in first_at:
            island[island_of(f.index)] = island_of(first_at[key])
        else:
            first_at[key] = f.index
members = {}
for f in bm.faces:
    members.setdefault(island_of(f.index), []).append(f)
scraps = [f for group in members.values() if len(group) < 80
          and all((world @ f.calc_center_median()).z > head_z for f in group)
          # A tied ribbon or pin above the forehead can be a separate mesh.
          and not (NATIVE_NECK and all((world @ f.calc_center_median()).z > m_mid.z + 0.065
                                       for f in group))
          for f in group]
bmesh.ops.delete(bm, geom=scraps, context="FACES")
# The hair was a skin over the old head. The new head is smaller, so its underside shows: give it one.
bm.faces.ensure_lookup_table()
hair_faces = [f for f in bm.faces if (world @ f.calc_center_median()).z > head_z + 0.01
              and not (NATIVE_NECK and bridge and f.material_index == throat_slot)]
# The hair's colour in shadow, for the scalp under it.
shades = []
for f in hair_faces:
    uvs = [loop[uv0].uv for loop in f.loops]
    mid = sum(uvs, Vector((0.0, 0.0))) / len(uvs)
    shades.append(paint_at(mid.x, mid.y))
HAIR_PAINT = [float(c) for c in np.median(np.array(shades), axis=0)]
HAIR_SHADE = [c ** 2.2 * 0.6 for c in HAIR_PAINT]
inside = bmesh.ops.duplicate(bm, geom=hair_faces)
bmesh.ops.reverse_faces(bm, faces=[g for g in inside["geom"] if isinstance(g, bmesh.types.BMFace)])
bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
bm.to_mesh(m_body.data)
bm.free()
# What is left of the head: hair, a hat, a beard. The new skull has to stay inside it.
shell_points = [world @ v.co for v in m_body.data.vertices]
shell = BVHTree.FromPolygons(shell_points, [list(f.vertices) for f in m_body.data.polygons
                                            if min(shell_points[v].z for v in f.vertices) > head_z])

# ---------------------------------------------------------------- the head onto the body
scale = m_width / v_width * FIT
fit = (Matrix.Translation(Vector((m_mid.x, m_front, m_mid.z)) + MOVE) @ Matrix.Scale(scale, 4)
       @ Matrix.Translation(-Vector((v_mid.x, v_front, v_mid.z))))
# --chin: below the eyes the face is stretched so its chin lands on the body's own chin.
longer = 1.0
skin_slots_face = {i for i, m in enumerate(face.data.materials) if "Face_00_SKIN" in m.name}
v_tree = BVHTree.FromPolygons([v.co.copy() for v in face.data.vertices],
                              [list(f.vertices) for f in face.data.polygons if f.material_index in skin_slots_face])
v_chin_tip = chin_of(v_tree, v_mid.x, v_mid.z, 1.0)
# How far above the body's own chin this face's chin would sit, unstretched: the neck
# that would show. Reported whether or not --chin is used, so a build can say to use it.
chin_gap = None
if m_chin is not None and v_chin_tip is not None:
    chin_gap = (m_mid.z - m_chin) - (v_mid.z - v_chin_tip) * scale
# A beard hides the body's chin: the skin stops at the moustache, which measures as a chin
# higher than any face's. The face is then left its own length.
CHIN_HIDDEN = BEARDED or (chin_gap is not None and chin_gap < -0.012)
if CHIN_HIDDEN:
    chin_gap = None
if CHIN and not CHIN_HIDDEN and m_chin is not None and v_chin_tip is not None:
    drop = v_mid.z - v_chin_tip
    longer = 1.0 + CHIN * (((m_mid.z - m_chin) / scale) / drop - 1.0)
    start = 0.28 * drop


    def lengthened(co):
        below = v_mid.z - co.z
        if below <= start:
            return co.copy()
        # The whole stretch by the chin; under it the neck takes it up, so its foot stays where it was.
        share = min((below - start) / (drop - start), 1.0) * (1.0 - smooth(drop, drop + 0.07, below))
        return Vector((co.x, co.y, co.z - (longer - 1.0) * drop * share))


    for layer in [key.data for key in face.data.shape_keys.key_blocks] + [face.data.vertices, neck.data.vertices]:
        for point in layer:
            point.co = lengthened(point.co)

# --iris: each iris grows about its own middle and sits lower, on every blend shape alike.
if IRIS != 1.0 or IRIS_DOWN:
    iris_slots = {i for i, m in enumerate(face.data.materials) if "EyeIris" in m.name or "EyeHighlight" in m.name}
    iris_points = {v for f in face.data.polygons if f.material_index in iris_slots for v in f.vertices}
    only_iris = {i for i, m in enumerate(face.data.materials) if "EyeIris" in m.name}
    for sign in (1.0, -1.0):
        mine = [v for v in iris_points if face.data.vertices[v].co.x * sign > 0]
        core = [face.data.vertices[v].co for f in face.data.polygons if f.material_index in only_iris
                for v in f.vertices if face.data.vertices[v].co.x * sign > 0]
        middle = sum(core, Vector()) / len(core)
        for layer in [key.data for key in face.data.shape_keys.key_blocks] + [face.data.vertices]:
            for v in mine:
                co = layer[v].co
                layer[v].co = Vector((middle.x + (co.x - middle.x) * IRIS, co.y,
                                      middle.z + (co.z - middle.z) * IRIS - IRIS_DOWN))

# --nose: the tip is pushed out and down, and the bridge follows it, on every blend shape alike.
if NOSE_OUT or NOSE_DOWN:
    nose_points = {v for f in face.data.polygons if f.material_index in skin_slots_face for v in f.vertices}
    middle_points = [face.data.vertices[v].co for v in nose_points
                     if abs(face.data.vertices[v].co.x) < 0.01 and face.data.vertices[v].co.z < v_mid.z]
    tip = min(middle_points, key=lambda co: co.y).copy()


    def nosier(co):
        if co.y > tip.y + 0.04:
            return co.copy()
        at_tip = math.exp(-((co.x / 0.022) ** 2 + ((co.z - tip.z) / 0.028) ** 2 + ((co.y - tip.y) / 0.035) ** 2))
        up = min(max((v_mid.z - co.z) / max(v_mid.z - tip.z, 0.001), 0.0), 1.0) if co.z >= tip.z else 0.0
        on_bridge = math.exp(-((co.x / 0.014) ** 2)) * up * (1.0 - at_tip) * math.exp(-(((co.y - tip.y) / 0.035) ** 2))
        return Vector((co.x, co.y - NOSE_OUT * (at_tip + 0.6 * on_bridge), co.z - NOSE_DOWN * at_tip))


    for layer in [key.data for key in face.data.shape_keys.key_blocks] + [face.data.vertices]:
        for v in nose_points:
            layer[v].co = nosier(layer[v].co)

# --brow: VRoid's brows sit high and slanted. Each is brought down towards the eye and
# levelled about its own middle, on every blend shape alike.
if BROW_DOWN or BROW_LEVEL or BROW_AUTO:
    brow_slots = {i for i, m in enumerate(face.data.materials) if "FaceBrow" in m.name}
    brow_points = {v for f in face.data.polygons if f.material_index in brow_slots for v in f.vertices}
    if BROW_AUTO and M_BROW_RISE is not None:
        brow_now = sum((face.data.vertices[v].co.z for v in brow_points)) / len(brow_points)
        BROW_DOWN = (brow_now - v_mid.z) - M_BROW_RISE / scale
    for sign in (1.0, -1.0):
        mine = [v for v in brow_points if face.data.vertices[v].co.x * sign > 0]
        rest = [face.data.vertices[v].co.copy() for v in mine]
        middle_of = sum(rest, Vector()) / len(rest)
        across = np.array([p.x for p in rest])
        slope = float(np.polyfit(across, np.array([p.z for p in rest]), 1)[0])
        turn = Matrix.Rotation(math.atan(slope) * BROW_LEVEL, 3, "Y")
        shift = Vector((0.0, -0.0015, -BROW_DOWN))
        layers = [key.data for key in face.data.shape_keys.key_blocks] + [face.data.vertices]
        for layer in layers:
            for v in mine:
                layer[v].co = middle_of + turn @ (layer[v].co - middle_of) + shift

# A hat's edge lies on the forehead it was made for. Where the new forehead would stand out
# in front of that edge, the whole head sits back until it meets it. (Hair that hangs in
# front of the forehead is the other way round, and moves nothing.)
SAT_BACK = 0.0
fitted = [fit @ v.co for v in face.data.vertices]
new_front = BVHTree.FromPolygons(fitted, [list(f.vertices) for f in face.data.polygons
                                          if f.material_index in skin_slots_face])
ahead = []
for across in (-0.02, 0.0, 0.02):
    for step_up in range(0, 40):
        z = m_mid.z + 0.03 * scale + step_up * 0.003
        edge, _normal, _index, _far = shell.ray_cast(Vector((m_mid.x + across, -1.0, z)), Vector((0.0, 1.0, 0.0)))
        brow, _normal, _index, _far = new_front.ray_cast(Vector((m_mid.x + across, -1.0, z)), Vector((0.0, 1.0, 0.0)))
        if edge is None or brow is None:
            continue
        # The first thing over the forehead, going up: a hat's edge if it is on the head, not out in front of it.
        if abs(edge.y - brow.y) < 0.05:
            ahead.append(edge.y - brow.y)
            break
if not BARE_SCALP and len(ahead) == 3 and min(ahead) > 0.004:
    SAT_BACK = min(sorted(ahead)[1] + 0.003, 0.04)
    fit = Matrix.Translation(Vector((0.0, SAT_BACK, 0.0))) @ fit
face.data.transform(fit, shape_keys=True)
neck.data.transform(fit)
eye_at = {side: fit @ point for side, point in v_eyes.items()}
if JAW_FORWARD:
    # A low fringe can push the whole head back until the chin meets the throat.
    # Leave the upper forehead and the back of the skull in their fitted positions.
    # Measure each offset once on the neutral pose so speech deltas stay intact.
    eye_z = (fit @ v_mid).z
    nose_y = (fit @ Vector((v_mid.x, v_front, v_mid.z))).y

    def jaw_offset(point):
        below = (eye_z - point.z) / scale
        depth = (point.y - nose_y) / scale
        # Keep the eyes and mouth rigid. A gradient across the eye tilts
        # the gaze, and one across the mouth can expose teeth above a lip.
        cheek = 0.80 * smooth(-0.070, -0.010, below)
        jaw = 0.20 * smooth(0.014, 0.048, below)
        return JAW_FORWARD * (cheek + jaw) * (1.0 - smooth(0.05, 0.11, depth))

    # Gaze rotates around a centre behind each iris. Keep that distance
    # unchanged when the iris moves, or a glance slides across the lids.
    for point in eye_at.values():
        point.y -= jaw_offset(point)
    for layers in ([key.data for key in face.data.shape_keys.key_blocks] + [face.data.vertices],
                   [neck.data.vertices]):
        for vertex in layers[-1]:
            offset = jaw_offset(vertex.co)
            if offset:
                for layer in layers:
                    layer[vertex.index].co.y -= offset
if BARE_SCALP:
    # Match the rise of the uncovered crown, including the animated forehead.
    top = max(p.z for p in at if abs(p.x - m_mid.x) < 0.04)
    low = m_mid.z + 0.025
    donor = max(v.co.z for v in neck.data.vertices)
    ratio = min(1.0, max(0.50, (top - low - 0.015) / max(0.001, donor - low)))
    for points in [key.data for key in face.data.shape_keys.key_blocks] + [face.data.vertices, neck.data.vertices]:
        for v in points:
            if v.co.z > low:
                v.co.z = low + (v.co.z - low) * ratio
if NATIVE_NECK:
    # End the donor under the jaw, leaving only the original throat exposed.
    # Clip before baking UVs so the hidden foot never folds onto one point.
    throat = bmesh.new()
    throat.from_mesh(neck.data)
    bmesh.ops.bisect_plane(throat, geom=list(throat.verts) + list(throat.edges) + list(throat.faces),
                           plane_co=(0, 0, head_z), plane_no=(0, 0, 1), clear_inner=True)
    throat.to_mesh(neck.data)
    throat.free()
    for v in neck.data.vertices:
        if v.co.z < high + 0.015:
            t = smooth(head_z, high + 0.015, v.co.z)
            inside = Vector((neck_at.x, neck_at.y, head_z + 0.002))
            v.co = inside.lerp(v.co, 0.1 + 0.9 * t)
    neck.data.update()
if NECK_JOIN:
    # Align the replacement neck with the original bone axis, tapering its foot
    # inside the existing neck. Preserve the jaw and the weights at the top.
    foot = m_arm.matrix_world @ m_arm.data.bones["neck"].head_local
    # The source and donor heads may have very different depths. Centre each
    # horizontal slice before shaping it. Do not shrink the visible throat.
    shaft = [v.co.copy() for v in neck.data.vertices if v.co.z < head_z + 0.018]
    radius = min(0.065, (head_z - neck_z) * 0.78)
    for v in neck.data.vertices:
        z = v.co.z
        if z >= head_z + 0.018:
            continue
        weight = 1.0 - smooth(join_z, head_z + 0.018, z)
        along = min(1.0, max(0.0, (z - neck_z) / (head_z - neck_z)))
        axis = foot.lerp(neck_at, along)
        band = [p for p in shaft if abs(p.z - z) < 0.01]
        x = v.co.x - (max(p.x for p in band) + min(p.x for p in band)) / 2
        y = v.co.y - (max(p.y for p in band) + min(p.y for p in band)) / 2
        width = radius * (0.35 + 0.65 * smooth(neck_z - 0.025, join_z, z))
        # A retained beard already includes the original throat.
        if BEARDED:
            width *= 0.38
        ratio = width / max(0.005, math.hypot(x, y))
        v.co.x += (axis.x + x * ratio - v.co.x) * weight
        v.co.y += (axis.y + y * ratio * 1.12 - v.co.y) * weight
    neck.data.update()

back = (eye_at["Left"] - eye_at["Right"]).length * 0.35

bpy.context.view_layer.objects.active = m_arm
bpy.ops.object.mode_set(mode="EDIT")
to_arm = m_arm.matrix_world.inverted()
for side in ("Left", "Right"):
    pivot = eye_at[side] + Vector((0.0, back, 0.0))
    bone = m_arm.data.edit_bones.new(side + "Eye")
    bone.head = to_arm @ pivot
    bone.tail = to_arm @ (pivot + Vector((0.0, 0.0, 0.03)))
    bone.parent = m_arm.data.edit_bones["Head"]
bpy.ops.object.mode_set(mode="OBJECT")

eye_groups = {"J_Adj_L_FaceEye": "LeftEye", "J_Adj_R_FaceEye": "RightEye"}
eye_weight = {}
for group in face.vertex_groups:
    if group.name in eye_groups:
        for v in face.data.vertices:
            for g in v.groups:
                if g.group == group.index and g.weight > 0.0:
                    eye_weight.setdefault(eye_groups[group.name], {})[v.index] = g.weight
for group in list(face.vertex_groups):
    face.vertex_groups.remove(group)
head_group = face.vertex_groups.new(name="Head")
spoken = {}
for name, weights in eye_weight.items():
    group = face.vertex_groups.new(name=name)
    for index, weight in weights.items():
        group.add([index], weight, "REPLACE")
        spoken[index] = spoken.get(index, 0.0) + weight
for v in face.data.vertices:
    rest = 1.0 - spoken.get(v.index, 0.0)
    if rest > 0.0:
        head_group.add([v.index], rest, "REPLACE")

# The hairline, as (metres back from the front of the face, metres above the eyes):
# across the forehead, over the ears, then down behind them to the nape.
HAIRLINE = ((0.0, 0.078), (0.083, 0.053), (0.133, 0.048), (0.158, -0.037), (0.2, -0.047))


def under_hair(point, eyes_z, front_y):
    """0 where the skin shows, 1 where the hair covers it: the Meshy hair is a
    shell made for a bigger head, and skin seen through its gaps reads as bald."""
    if BARE_SCALP:
        return 0.0
    back = point.y - front_y
    line = HAIRLINE[-1][1]
    for (a, high_a), (b, high_b) in zip(HAIRLINE, HAIRLINE[1:]):
        if back <= b:
            line = high_a + (high_b - high_a) * min(max((back - a) / (b - a), 0.0), 1.0)
            break
    # Lower at the temples, in front of the ears, where the side locks grow from.
    if back < 0.083:
        line -= 0.03 * smooth(0.06, 0.085, abs(point.x))
    return smooth(-0.008, 0.008, point.z - eyes_z - line)


# Blush, as the painted twins have it: warm red, in linear light.
BLUSH_PAINT = (0.78 ** 2.2, 0.27 ** 2.2, 0.2 ** 2.2)


def blushing(point, eyes_z, eye_x):
    """How rosy the skin is here, 0 to 1: a soft patch on each cheek, under the
    eye and a little outside it, and a fainter one on the nose."""
    if point.y > 0.0:
        return 0.0
    low = (point.z - (eyes_z - 0.036)) / 0.013
    cheek = (abs(point.x) - eye_x * 1.3) / 0.02
    nose = point.x / 0.011
    return max(math.exp(-0.5 * (cheek * cheek + low * low)),
               0.5 * math.exp(-0.5 * (nose * nose + low * low)))


def lay_out_evenly(obj, word, eyes_z, front_y, eye_x):
    """VRoid lays the skin's picture out as seen from the front, so the sides get a
    sliver of it, and the game's brush strokes, which follow the layout, smear into
    streaks there. The skin is laid out afresh and its picture redrawn to match."""
    scene = bpy.context.scene
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    mesh = obj.data
    slots = [i for i, m in enumerate(mesh.materials) if word in m.name]
    mesh.uv_layers.active.name = "vroid"
    mesh.uv_layers.new(name="even", do_init=True)
    mesh.uv_layers.active = mesh.uv_layers["even"]
    mesh.uv_layers["even"].active_render = True
    for poly in mesh.polygons:
        poly.select = poly.material_index in slots
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_mode(type="FACE")
    bpy.ops.uv.smart_project(angle_limit=math.radians(80.0), island_margin=0.02)
    bpy.ops.object.mode_set(mode="OBJECT")
    covered = mesh.color_attributes.new("under_hair", "FLOAT_COLOR", "POINT")
    for v in mesh.vertices:
        amount = under_hair(obj.matrix_world @ v.co, eyes_z, front_y)
        covered.data[v.index].color = (amount, amount, amount, 1.0)
    rosy = mesh.color_attributes.new("blush", "FLOAT_COLOR", "POINT")
    for v in mesh.vertices:
        amount = BLUSH * blushing(obj.matrix_world @ v.co, eyes_z, eye_x)
        rosy.data[v.index].color = (amount, amount, amount, 1.0)
    scrap = bpy.data.images.new("scrap", 8, 8)
    redrawn = {}
    for index, material in enumerate(mesh.materials):
        tree = material.node_tree
        target = tree.nodes.new("ShaderNodeTexImage")
        tree.nodes.active = target
        if index not in slots:
            target.image = scrap
            redrawn[index] = (None, target)
            continue
        picture = next(n.image for n in tree.nodes if n.type == "TEX_IMAGE" and n.image)
        fresh = bpy.data.images.new(obj.name + "_skin_even", 1024, 1024, alpha=False)
        for node in [n for n in tree.nodes if n != target]:
            tree.nodes.remove(node)
        where, shown, glow, done = (tree.nodes.new(kind) for kind in (
            "ShaderNodeUVMap", "ShaderNodeTexImage", "ShaderNodeEmission", "ShaderNodeOutputMaterial"))
        where.uv_map = "vroid"
        shown.image = picture
        tree.links.new(where.outputs["UV"], shown.inputs["Vector"])
        hidden, blend = tree.nodes.new("ShaderNodeAttribute"), tree.nodes.new("ShaderNodeMixRGB")
        hidden.attribute_name = "under_hair"
        blend.inputs["Color2"].default_value = (*HAIR_SHADE, 1.0)
        tree.links.new(hidden.outputs["Fac"], blend.inputs["Fac"])
        flushed, warm = tree.nodes.new("ShaderNodeAttribute"), tree.nodes.new("ShaderNodeMixRGB")
        flushed.attribute_name = "blush"
        warm.inputs["Color2"].default_value = (*BLUSH_PAINT, 1.0)
        tree.links.new(flushed.outputs["Fac"], warm.inputs["Fac"])
        # --tone: the picture's usual colour brought to the body's cheek colour.
        seen = np.array(picture.pixels[:], dtype=np.float32).reshape(-1, 4)[::97, :3]
        usual = np.median(seen[seen.sum(axis=1) > 0.3], axis=0)
        tint = [1.0 + TONE * ((float(want) / max(float(have), 0.02)) ** 2.2 - 1.0)
                for want, have in zip(SKIN_REF, usual)]
        toned = tree.nodes.new("ShaderNodeMixRGB")
        toned.blend_type = "MULTIPLY"
        toned.inputs["Fac"].default_value = 1.0
        toned.inputs["Color2"].default_value = (*tint, 1.0)
        tree.links.new(shown.outputs["Color"], toned.inputs["Color1"])
        tree.links.new(toned.outputs["Color"], warm.inputs["Color1"])
        tree.links.new(warm.outputs["Color"], blend.inputs["Color1"])
        tree.links.new(blend.outputs["Color"], glow.inputs["Color"])
        tree.links.new(glow.outputs["Emission"], done.inputs["Surface"])
        target.image = fresh
        tree.nodes.active = target
        redrawn[index] = (fresh, target)
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 1
    bpy.ops.object.bake(type="EMIT", margin=12, use_clear=False)
    for index, (fresh, target) in redrawn.items():
        tree = mesh.materials[index].node_tree
        if fresh is None:
            tree.nodes.remove(target)
            continue
        tree.nodes.clear()
        shown, shader, done = (tree.nodes.new(kind) for kind in (
            "ShaderNodeTexImage", "ShaderNodeBsdfPrincipled", "ShaderNodeOutputMaterial"))
        shown.image = fresh
        tree.links.new(shown.outputs["Color"], shader.inputs["Base Color"])
        tree.links.new(shader.outputs["BSDF"], done.inputs["Surface"])
        fresh.pack()
    bpy.data.images.remove(scrap)
    kept, even = mesh.uv_layers["vroid"].data, mesh.uv_layers["even"].data
    for poly in mesh.polygons:
        if poly.material_index not in slots:
            for corner in poly.loop_indices:
                even[corner].uv = kept[corner].uv
    mesh.uv_layers.remove(mesh.uv_layers["vroid"])
    mesh.color_attributes.remove(mesh.color_attributes["under_hair"])
    mesh.color_attributes.remove(mesh.color_attributes["blush"])


# The neck keeps only its skin's surface, so the two pieces don't share one to redraw twice.
skin_only = [(i, m) for i, m in enumerate(neck.data.materials) if "_SKIN" in m.name]
renumber = {old: now for now, (old, _m) in enumerate(skin_only)}
for poly in neck.data.polygons:
    poly.material_index = renumber[poly.material_index]
neck.data.materials.clear()
for _old, material in skin_only:
    neck.data.materials.append(material.copy())
# --brow's third number: VRoid's brow is a thin inked line. It is redrawn as a short thick
# stroke with soft edges, heavier at the nose end, in the hair's colour.
if BROW_THICK:
    brow_image = next(n.image for m in face.data.materials if "FaceBrow" in m.name
                      for n in m.node_tree.nodes if n.type == "TEX_IMAGE" and n.image)
    b_wide, b_tall = brow_image.size
    drawn = np.array(brow_image.pixels[:], dtype=np.float32).reshape(b_tall, b_wide, 4)
    inked = np.nonzero(drawn[:, :, 3] > 0.05)
    ys, xs = np.mgrid[0:b_tall, 0:b_wide].astype(np.float32)
    cover = np.zeros((b_tall, b_wide), dtype=np.float32)
    thick = BROW_THICK * b_tall
    for half in (0, 1):
        cols = inked[1][(inked[1] >= b_wide / 2) == bool(half)]
        rows = inked[0][(inked[1] >= b_wide / 2) == bool(half)]
        inner, outer = (cols.min(), cols.max()) if half else (cols.max(), cols.min())
        level = float(rows.mean())
        # Along the brow from the nose end (0) to where the new, shorter one stops (1).
        along = np.clip((xs - inner) / ((outer - inner) * 0.72), 0.0, 1.0)
        middle_row = level + thick * 0.35 * np.sin(along * math.pi * 0.8)
        half_thick = thick * (1.0 - 0.6 * along)
        at_x = inner + along * (outer - inner) * 0.72
        away = np.hypot(xs - at_x, ys - middle_row)
        cover = np.maximum(cover, np.clip((half_thick - away) / (thick * 0.3) + 0.5, 0.0, 1.0))
    drawn[:, :, 0:3] = [c * 0.8 for c in HAIR_PAINT]
    drawn[:, :, 3] = cover * cover * (3.0 - 2.0 * cover) * 0.92
    brow_image.pixels.foreach_set(drawn.ravel())
    brow_image.update()
    brow_image.pack()

iris_now = of_material(face, "EyeIris")
eyes_now = sum(p.z for p in iris_now) / len(iris_now)
front_now = min(p.y for p in of_material(face, "Face_00_SKIN"))
eye_x_now = sum(abs(p.x) for p in iris_now) / len(iris_now)
# VRoid's skull is big for its face. Under thick hair that never shows; under a cap, or
# hair combed flat, it comes through. Where the head is covered, each point of the skull
# that reaches the hat or hair is drawn back inside it, the same on every blend shape.
skull_middle = Vector((0.0, front_now + 0.1 * scale, eyes_now + 0.03 * scale))
tucked = 0
face_layers = [key.data for key in face.data.shape_keys.key_blocks] + [face.data.vertices]
if BARE_SCALP:
    # The face and cranium share a seam. Apply the same deformation on both
    # sides and fade it out above the ears, clear of the exposed temples.
    for layers in (face_layers, [neck.data.vertices]):
        for v in layers[-1]:
            side = abs(v.co.x - m_mid.x)
            depth = v.co.y - front_now
            cover = smooth(0.071, 0.095, side) * smooth(0.064, 0.087, depth)
            cover *= 1.0 - smooth(eyes_now + 0.003, eyes_now + 0.028, v.co.z)
            if cover > 0:
                for layer in layers:
                    layer[v.index].co.x *= 1.0 - 0.27 * cover
for v in face.data.vertices:
    covered_here = under_hair(v.co, eyes_now, front_now)
    if covered_here <= 0.0:
        continue
    out = v.co - skull_middle
    far = out.length
    if far < 0.02:
        continue
    hit, _normal, _index, reach = shell.ray_cast(skull_middle, out / far)
    if hit is None or reach - 0.008 >= far:
        continue
    pulled = (out / far) * (max(reach - 0.008, far * 0.4) - far) * smooth(0.0, 0.35, covered_here)
    for layer in face_layers:
        layer[v.index].co = layer[v.index].co + pulled
    tucked += 1
# The back and top of the skull belong to the neck piece: the same for them, from the
# eyes' height up.
for v in neck.data.vertices:
    if BARE_SCALP or v.co.z < eyes_now - 0.02 * scale:
        continue
    out = v.co - skull_middle
    far = out.length
    if far < 0.02:
        continue
    hit, _normal, _index, reach = shell.ray_cast(skull_middle, out / far)
    if hit is None or reach - 0.008 >= far:
        continue
    v.co = v.co + (out / far) * (max(reach - 0.008, far * 0.4) - far)
    tucked += 1
# A beard kept from the body (its chin is hidden): the new mouth and chin stay behind it.
# Seen from the front, each point of the lower face that the beard does not already cover
# is set back behind the beard there, the same on every blend shape.
held_back = 0
if BEARD_MOUTH:
    # The original mouth is painted on the beard. Fit a soft opening around
    # the animated lips, bringing the edge inside the cheek even in profile.
    drop, half_span, half_height = BEARD_MOUTH
    lip_z = m_mid.z - drop
    body = bmesh.new()
    body.from_mesh(m_body.data)
    inv_body = world.inverted()
    cheek = BVHTree.FromPolygons([v.co.copy() for v in face.data.vertices],
                                  [list(f.vertices) for f in face.data.polygons
                                   if f.material_index in skin_slots_face])

    def lip_radius(p):
        return math.hypot((p.x - m_mid.x) / half_span, (p.z - lip_z) / half_height)

    # A narrow border of smaller triangles follows the opening while keeping
    # the original beard's paint, UVs and rigging on the rest of the chin.
    for _ in range(2):
        band = [f for f in body.faces if (p := world @ f.calc_center_median()).y < m_mid.y + 0.015
                and lip_radius(p) < 2.1]
        bmesh.ops.subdivide_edges(body, edges=list({e for f in band for e in f.edges}),
                                   cuts=1, use_grid_fill=True)
    opening = [f for f in body.faces if (p := world @ f.calc_center_median()).y < m_mid.y + 0.015
               and lip_radius(p) < 1.0]
    if not opening:
        raise ValueError("beard_mouth misses the beard, check the distance below the eyes")
    bmesh.ops.delete(body, geom=opening, context="FACES")
    for v in body.verts:
        p = world @ v.co
        # Keep the mass of the beard under the chin, clear of the lips.
        # Move its outer volume too so the paint does not run into the opening.
        fullness = smooth(0.014, 0.068, m_mid.y - p.y) * smooth(0.008, 0.047, lip_z - p.z)
        fullness *= smooth(neck_z, head_z + 0.05, p.z)
        if fullness > 0.0:
            p.y += 0.044 * fullness
            p.z += 0.015 * fullness
            v.co = inv_body @ p
        r = lip_radius(p)
        if r > 2.8 or p.y >= m_mid.y + 0.015:
            continue
        hit = cheek.ray_cast(Vector((p.x, -1, p.z)), Vector((0, 1, 0)))[0]
        if hit is None:
            continue
        roll = smooth(1.0, 2.8, r)
        p.y = roll * p.y + (1 - roll) * (hit.y + 0.002)
        v.co = inv_body @ p
    body.normal_update()
    body.to_mesh(m_body.data)
    body.free()
elif CHIN_HIDDEN:
    for v in face.data.vertices:
        if v.co.z > eyes_now - 0.03 * scale or v.co.y > front_now + 0.09 * scale:
            continue
        hit, _normal, _index, _far = shell.ray_cast(Vector((v.co.x, -1.0, v.co.z)), Vector((0.0, 1.0, 0.0)))
        if hit is None or hit.y > front_now + 0.09 * scale or v.co.y >= hit.y + 0.004:
            continue
        back = Vector((0.0, hit.y + 0.004 - v.co.y, 0.0))
        for layer in face_layers:
            layer[v.index].co = layer[v.index].co + back
        held_back += 1
lay_out_evenly(face, "Face_00_SKIN", eyes_now, front_now, eye_x_now)
lay_out_evenly(neck, "_SKIN", eyes_now, front_now, eye_x_now)


def to_strokes(across, up, strokes):
    """How near each point is to the nearest of the strokes, 0 to 1: each stroke is
    (points, half its width), in the same across-and-up plane as the points."""
    cover = np.zeros(len(across), dtype=np.float32)
    for points, half in strokes:
        nearest = np.full(len(across), 1e9, dtype=np.float32)
        for (ax, az), (bx, bz) in zip(points, points[1:]):
            run = max((bx - ax) ** 2 + (bz - az) ** 2, 1e-12)
            t = np.clip(((across - ax) * (bx - ax) + (up - az) * (bz - az)) / run, 0.0, 1.0)
            nearest = np.minimum(nearest, np.hypot(across - (ax + t * (bx - ax)), up - (az + t * (bz - az))))
        cover = np.maximum(cover, np.clip(1.5 - nearest / half, 0.0, 1.0))
    return cover


def paint_lines(obj, word):
    """--lines: the texturing step after VRoid. VRoid's skin is smooth and ageless; an
    older face is drawn into it where the features are: a bag under each eye and the
    line from nose to mouth. Each pixel of the skin's picture is painted by where on
    the face it lies."""
    mesh = obj.data
    slots = {i for i, m in enumerate(mesh.materials) if word in m.name}
    picture = next(n.image for i in slots for n in mesh.materials[i].node_tree.nodes
                   if n.type == "TEX_IMAGE" and n.image)
    p_wide, p_tall = picture.size
    paint = np.array(picture.pixels[:], dtype=np.float32).reshape(p_tall, p_wide, 4)
    skin_points = [obj.matrix_world @ mesh.vertices[v].co for f in mesh.polygons
                   if f.material_index in slots for v in f.vertices]
    nose = min((q for q in skin_points if abs(q.x) < 0.008 and q.z < eyes_now), key=lambda q: q.y)
    chin_z = min(q.z for q in skin_points if abs(q.x) < 0.02 and q.y < nose.y + 0.05)
    mouth_z, mouth_half = nose.z - 0.42 * (nose.z - chin_z), 0.02 * (eye_x_now / 0.031)
    # The mouth itself, where the face has one as a piece of its own.
    lips = [obj.matrix_world @ mesh.vertices[v].co for f in mesh.polygons
            if "FaceMouth" in mesh.materials[f.material_index].name for v in f.vertices]
    lips = [q for q in lips if q.y < nose.y + 0.04]
    if lips:
        mouth_z = sum(q.z for q in lips) / len(lips)
        mouth_half = max(abs(q.x) for q in lips)
    u = eye_x_now / 0.031
    strokes, folds, smudges = [], [], []
    for side in (1.0, -1.0):
        ex = side * eye_x_now
        strokes.append(([(ex + side * dx * u, eyes_now + dz * u) for dx, dz in
                         ((-0.011, -0.0095), (-0.004, -0.013), (0.004, -0.0135), (0.012, -0.0105))], 0.0011 * u))
        # The fold from the nose round the corner of the mouth: a bracket, bowed outwards,
        # soft, strongest in its middle and fading out at both ends.
        a = (side * 0.017 * u, nose.z - 0.003 * u)
        b = (side * (mouth_half + 0.016 * u), (nose.z + mouth_z) / 2 + 0.002 * u)
        c = (side * (mouth_half + 0.005 * u), mouth_z - 0.006 * u)
        curve = [((1 - t) ** 2 * a[0] + 2 * t * (1 - t) * b[0] + t * t * c[0],
                  (1 - t) ** 2 * a[1] + 2 * t * (1 - t) * b[1] + t * t * c[1]) for t in np.linspace(0.0, 1.0, 11)]
        for n in range(10):
            folds.append(([curve[n], curve[n + 1]], 0.0024 * u, math.sin(math.pi * (n + 0.5) / 10) ** 0.6))
        smudges.append((ex + side * 0.001 * u, eyes_now - 0.0115 * u, 0.011 * u, 0.0035 * u))
    # A brow: heavy by the nose, arched, thinning as it turns down past the eye.
    rise = M_BROW_RISE if M_BROW_RISE is not None else 0.75 * eye_x_now
    if BARE_SCALP:
        rise = 0.685 * eye_x_now
    brows, e = [], eye_x_now
    for side in (1.0, -1.0):
        line = [(side * e * dx, eyes_now + rise + e * dz) for dx, dz in
                ((0.55, -0.05), (0.85, 0.02), (1.12, 0.04), (1.36, 0.0), (1.56, -0.09))]
        brows += [(line[0:3], 0.085 * e * BROWS), (line[2:4], 0.07 * e * BROWS), (line[3:5], 0.045 * e * BROWS)]
    brow_paint = np.array(BROW_PAINT if BROW_PAINT else [c * 0.85 for c in HAIR_PAINT], dtype=np.float32)
    if BARE_SCALP and np.mean(brow_paint) >= np.mean(SKIN_REF) * 0.8:
        # A bald crown can be misidentified as a sample of eyebrow hair.
        brow_paint = SKIN_REF * 0.42
    top = eyes_now + rise + 0.3 * e if BROWS else eyes_now
    uvs = mesh.uv_layers.active.data
    mesh.calc_loop_triangles()
    for tri in mesh.loop_triangles:
        if tri.material_index not in slots:
            continue
        corners = [obj.matrix_world @ mesh.vertices[v].co for v in tri.vertices]
        if min(c.y for c in corners) > nose.y + (0.09 if BROWS else 0.05) or max(c.z for c in corners) < mouth_z - 0.02                 or min(c.z for c in corners) > top:
            continue
        at_uv = [(uvs[l].uv.x * p_wide, uvs[l].uv.y * p_tall) for l in tri.loops]
        x0, x1 = int(min(c[0] for c in at_uv)), int(max(c[0] for c in at_uv)) + 1
        y0, y1 = int(min(c[1] for c in at_uv)), int(max(c[1] for c in at_uv)) + 1
        x0, y0, x1, y1 = max(x0, 0), max(y0, 0), min(x1, p_wide - 1), min(y1, p_tall - 1)
        if x1 <= x0 or y1 <= y0:
            continue
        gy, gx = np.mgrid[y0:y1 + 1, x0:x1 + 1].astype(np.float32) + 0.5
        (ax, ay), (bx, by), (cx, cy) = at_uv
        area = (bx - ax) * (cy - ay) - (cx - ax) * (by - ay)
        if abs(area) < 1e-9:
            continue
        wb = ((gx - ax) * (cy - ay) - (cx - ax) * (gy - ay)) / area
        wc = ((bx - ax) * (gy - ay) - (gx - ax) * (by - ay)) / area
        wa = 1.0 - wb - wc
        inside = (wa >= -0.02) & (wb >= -0.02) & (wc >= -0.02)
        if not inside.any():
            continue
        across = (wa * corners[0].x + wb * corners[1].x + wc * corners[2].x)[inside]
        up = (wa * corners[0].z + wb * corners[1].z + wc * corners[2].z)[inside]
        back = (wa * corners[0].y + wb * corners[1].y + wc * corners[2].y)[inside]
        folded = np.zeros(len(across), dtype=np.float32)
        for points, half, weight in folds:
            folded = np.maximum(folded, to_strokes(across, up, [(points, half)]) * weight)
        # The folds lie on the cheek, not on the side of the nose in front of it.
        on_cheek = np.clip((back - nose.y - 0.009 * u) / (0.004 * u), 0.0, 1.0)
        cover = np.maximum(to_strokes(across, up, strokes) * 0.6, folded * 0.26 * on_cheek)
        for mx, mz, sx, sz in smudges:
            cover = np.maximum(cover, 0.22 * np.exp(-0.5 * (((across - mx) / sx) ** 2 + ((up - mz) / sz) ** 2)))
        cover = (cover * LINES)[:, None]
        patch = paint[y0:y1 + 1, x0:x1 + 1, :3]
        patch[inside] = patch[inside] * (1.0 - cover) + patch[inside] * np.array((0.6, 0.47, 0.45)) * cover
        if BROWS:
            hairs = (to_strokes(across, up, brows) * 0.94)[:, None]
            patch[inside] = patch[inside] * (1.0 - hairs) + brow_paint * hairs
    picture.pixels.foreach_set(paint.ravel())
    picture.update()
    picture.pack()


if LINES or BROWS:
    paint_lines(face, "Face_00_SKIN")
if BROWS:
    # The painted brows must still frown and lift: what VRoid's brow layer does on each
    # blend shape is given to the skin under it, fading out around it.
    from mathutils.kdtree import KDTree
    brow_slots_now = {i for i, m in enumerate(face.data.materials) if "FaceBrow" in m.name}
    skin_slots_now = {i for i, m in enumerate(face.data.materials) if "Face_00_SKIN" in m.name}
    of_brow = sorted({v for f in face.data.polygons if f.material_index in brow_slots_now for v in f.vertices})
    of_skin = sorted({v for f in face.data.polygons if f.material_index in skin_slots_now for v in f.vertices})
    keys = face.data.shape_keys.key_blocks
    basis = keys[0].data
    near = KDTree(len(of_brow))
    for n, v in enumerate(of_brow):
        near.insert(basis[v].co, n)
    near.balance()
    led = []
    for v in of_skin:
        found = near.find_n(basis[v].co, 3)
        pull = 1.0 - smooth(0.006, 0.022, found[0][2])
        if pull > 0.0:
            led.append((v, [of_brow[n] for _co, n, _far in found], pull))
    for key in keys[1:]:
        moved = {v: key.data[v].co - basis[v].co for v in of_brow}
        if max(d.length for d in moved.values()) < 1e-5:
            continue
        for v, leaders, pull in led:
            key.data[v].co = key.data[v].co + sum((moved[b] for b in leaders), Vector()) / len(leaders) * pull
    for material in face.data.materials:
        if "FaceBrow" in material.name:
            for node in material.node_tree.nodes:
                if node.type == "TEX_IMAGE" and node.image:
                    emptied = np.array(node.image.pixels[:], dtype=np.float32)
                    emptied[3::4] = 0.0
                    node.image.pixels.foreach_set(emptied)
                    node.image.update()
                    node.image.pack()

for piece in (face, neck):
    for modifier in list(piece.modifiers):
        piece.modifiers.remove(modifier)
    piece.parent = m_arm
    piece.matrix_parent_inverse = m_arm.matrix_world.inverted()
    piece.modifiers.new("Armature", "ARMATURE").object = m_arm
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = piece
    piece.select_set(True)
    if piece.data.has_custom_normals:
        bpy.ops.mesh.customdata_custom_splitnormals_clear()
    for polygon in piece.data.polygons:
        polygon.use_smooth = True
for obj in vroid_objects:
    if obj != face:
        bpy.data.objects.remove(obj)
for armature in list(bpy.data.armatures):
    if armature.users == 0:
        bpy.data.armatures.remove(armature)
# The game's clips find the skeleton by this name; VRoid's had it until now.
m_arm.name = "Armature"
m_arm.data.name = "Armature"

neck_low = min((neck.matrix_world @ v.co).z for v in neck.data.vertices)
report = {"scale": round(scale, 4), "meshy_face_width": round(m_width, 4), "vroid_face_width": round(v_width, 4),
          "meshy_skin_taken": taken, "scraps": len(scraps), "hair_faces": len(hair_faces), "neck_bottom": round(neck_low, 4), "meshy_neck_bone": round(neck_z, 4),
          "meshy_head_bone": round(head_z, 4),
          "chin_shadow_taken": shadow_taken, "meshy_eyes": round(m_mid.z, 4), "meshy_chin": None if m_chin is None else round(m_chin, 4), "vroid_chin_drop": None if v_chin_tip is None else round(v_mid.z - v_chin_tip, 4), "chin_gap": None if chin_gap is None else round(chin_gap, 4), "longer": round(longer, 3), "brow_down": round(BROW_DOWN, 4), "skin_paint": [round(float(c), 3) for c in SKIN_REF], "hair_paint": [round(float(c), 3) for c in HAIR_REF], "eyes_found": EYES_HOW, "sat_back": round(SAT_BACK, 4), "chin_hidden": CHIN_HIDDEN, "sized_by": SIZED_BY, "meshy_eye_x": round((abs(eye_mids[0].x) + abs(eye_mids[1].x)) / 2, 4), "brow_paint": None if BROW_PAINT is None else [round(c, 3) for c in BROW_PAINT], "skin_left_on_top": SKIN_LEFT_ON_TOP, "bearded": BEARDED, "beard_top": None if BEARD_TOP is None else round(BEARD_TOP, 4), "beard_share": round(BEARD_SHARE, 3), "beard_divided": BEARD_DIVIDED, "skull_tucked": tucked, "held_behind_beard": held_back, "blend_shapes": len(face.data.shape_keys.key_blocks) - 1}
if BEARD_MOUTH:
    report["beard_mouth"] = True
if NATIVE_NECK:
    report["native_neck"] = True
if JAW_FORWARD:
    report["jaw_forward"] = JAW_FORWARD
with open(os.path.join(OUT, "head.json"), "w") as handle:
    json.dump(report, handle, indent=1)
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "work", "source.blend"))
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "model.glb"), export_format="GLB", use_selection=False,
                          export_animations=False, export_skins=True, export_morph=True,
                          export_morph_normal=True, export_yup=True, export_apply=False,
                          export_tangents=False)
print("wrote", OUT, json.dumps(report))
