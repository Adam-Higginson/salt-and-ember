"""Puts a VRoid face on a Meshy character (the character artist experiment, Blender 4.4).

A Meshy character has the look (hair, clothes, proportions) and a painted,
unmoving face. A VRoid character has a face that moves (blend shapes for
expressions, speech and blinking; eyes on bones) and a look that isn't ours.
This keeps the Meshy body, hair and clothes, takes its painted face skin and
eyeballs out, and fits the VRoid face in their place, riding the Head bone.

    blender -b -P tools/vroid/graft_head.py -- MESHY.glb VROID.vrm OUT_DIR [--fit sx,sy,sz] [--move x,y,z] [--tuck k] [--keep m] [--edge a,b] [--brow k] [--blush k]

    MESHY   = the rigged Meshy model the game draws (an outfit's own model)
    VROID   = a VRM 1.0 exported by VRoid Studio
    --fit   = extra scale on the fitted face: across, deep, tall (default 1,1,1)
    --move  = extra move in metres: to its left, back, up (default 0,0,0)
    --tuck  = how far the forehead leans back under the Meshy fringe: metres back
              for each metre above the brows (default 0.5)
    --keep  = how far behind the eyes the Meshy skin is left alone, in metres:
              the ears and the back of the head (default 0.05)
    --edge  = where the face starts and finishes taking the Meshy head's shape,
              as a share of the way from its middle to its rim (default 0.7,1.15)
    --brow  = how much taller the brows are made (default 1.8; 1 leaves them)
    --blush = how strong the painted blush is, with freckles (default 0.45; 0 = none)

Writes into OUT_DIR:
    model.glb     the Meshy character with the VRoid face: the same bones and
                  clip, plus LeftEye and RightEye under Head
    graft.json    how the face was fitted (scale, where the eyes and chin were)
    work/         kept out of Godot's sight (a .gdignore): source.blend, and
                  cut_front.png / cut_side.png, what was taken out (red) and kept

What is taken out of the Meshy head: its loose eyeball shells, and every
triangle above the neck whose paint is skin (hair is painted dark, and stays).
"""
import json
import math
import os
import shutil
import sys
import tempfile

import bmesh
from mathutils.bvhtree import BVHTree
import bpy
import numpy as np
from mathutils import Matrix, Vector

argv = sys.argv[sys.argv.index("--") + 1:]
MESHY, VROID, OUT = os.path.abspath(argv[0]), os.path.abspath(argv[1]), os.path.abspath(argv[2])


def option(name, default):
    if name in argv:
        return [float(v) for v in argv[argv.index(name) + 1].split(",")]
    return default


FIT = option("--fit", [1.0, 1.0, 1.0])
MOVE = option("--move", [0.0, 0.0, 0.0])
TUCK = option("--tuck", [0.5])[0]
KEEP = option("--keep", [0.05])[0]
BROW = option("--brow", [1.8])[0]
SMOOTH = int(option("--smooth", [12])[0])
BLUSH = option("--blush", [0.45])[0]
EDGE = option("--edge", [0.7, 1.15])
os.makedirs(os.path.join(OUT, "work"), exist_ok=True)
open(os.path.join(OUT, "work", ".gdignore"), "w").close()

# ------------------------------------------------------------ the VRoid face
bpy.ops.wm.read_factory_settings(use_empty=True)
as_glb = os.path.join(tempfile.mkdtemp(), "in.glb")
shutil.copyfile(VROID, as_glb)
bpy.ops.import_scene.gltf(filepath=as_glb)
v_arm = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
face = [o for o in bpy.data.objects if o.type == "MESH" and o.data.shape_keys][0]
face.name = "Face"
for obj in list(bpy.data.objects):
    if obj.type == "MESH" and obj != face:
        bpy.data.objects.remove(obj)
# Into world space, shapes and all. World: +Z up, looking along -Y, its left +X.
face.data.transform(face.matrix_world, shape_keys=True)
face.matrix_world = Matrix.Identity(4)
# Where the eyes are: the middle of each iris, not the eye bones. VRoid's head
# size slider grows the face's mesh but leaves the eye bones where they were.
coords = np.array([v.co[:] for v in face.data.vertices])
iris_slots = [i for i, m in enumerate(face.data.materials) if "EyeIris" in m.name]
iris = coords[sorted({v for p in face.data.polygons if p.material_index in iris_slots for v in p.vertices})]
v_eyes = {"Left": Vector(iris[iris[:, 0] > 0].mean(axis=0)), "Right": Vector(iris[iris[:, 0] < 0].mean(axis=0))}
v_eye_groups = {"J_Adj_L_FaceEye": "LeftEye", "J_Adj_R_FaceEye": "RightEye"}
v_between = (v_eyes["Left"] + v_eyes["Right"]) / 2
v_apart = v_eyes["Left"].x - v_eyes["Right"].x
# The chin: down the middle of the face below the nose, the lowest point that
# is still about as far forward as the chin's tip (the neck is well behind).
lower = (np.abs(coords[:, 0]) < 0.12 * v_apart) & (coords[:, 2] < v_between.z - 0.45 * v_apart)
tip_y = float(coords[lower][:, 1].min())
v_chin = float(coords[lower & (coords[:, 1] < tip_y + 0.12 * v_apart)][:, 2].min())
# How wide the face is at the eyes (not the ears, which are further back), and
# where its surface is between them (the bridge of the nose).
at_eyes = (np.abs(coords[:, 2] - v_between.z) < 0.15 * v_apart) & (coords[:, 1] < v_between.y + 0.5 * v_apart)
v_width = float(coords[at_eyes][:, 0].max() - coords[at_eyes][:, 0].min())
bridge = at_eyes & (np.abs(coords[:, 0]) < 0.12 * v_apart)
v_bridge_y = float(coords[bridge][:, 1].min())


def slot_points(word):
    slots = [i for i, m in enumerate(face.data.materials) if word in m.name]
    return sorted({v for p in face.data.polygons if p.material_index in slots for v in p.vertices})


# ------------------------------------------------- ours, not VRoid's: the paint
# Thicker brows: each brow grows taller about its own middle, in every shape.
if BROW != 1.0:
    brow_points = slot_points("FaceBrow")
    for side in (1.0, -1.0):
        mine = [i for i in brow_points if coords[i][0] * side > 0]
        middle_z = float(np.mean([coords[i][2] for i in mine]))
        for block in face.data.shape_keys.key_blocks:
            for i in mine:
                block.data[i].co.z = middle_z + (block.data[i].co.z - middle_z) * BROW
        for i in mine:
            face.data.vertices[i].co.z = middle_z + (face.data.vertices[i].co.z - middle_z) * BROW

# The skin is solid: VRoid marks it see-through at the edges, which would cost
# it the game's dark outline.
skin_material = [m for m in face.data.materials if "_SKIN" in m.name][0]
picture = [n for n in skin_material.node_tree.nodes if n.type == "TEX_IMAGE"][0].image
tree = skin_material.node_tree
tree.nodes.clear()
shown, shader, done = tree.nodes.new("ShaderNodeTexImage"), tree.nodes.new("ShaderNodeBsdfPrincipled"),     tree.nodes.new("ShaderNodeOutputMaterial")
shown.image = picture
tree.links.new(shown.outputs["Color"], shader.inputs["Base Color"])
tree.links.new(shader.outputs["BSDF"], done.inputs["Surface"])
skin_material.blend_method = "OPAQUE"

# Blush and freckles, painted into the skin's picture. The face's picture is
# laid out as the face seen from the front, so a place on the face (across,
# up) is a place in the picture by one straight-line rule, fitted here.
skin_slot = list(face.data.materials).index(skin_material)
uv_layer = face.data.uv_layers.active.data
seen, rows, uvs = set(), [], []
for poly in face.data.polygons:
    if poly.material_index != skin_slot:
        continue
    for corner in poly.loop_indices:
        index = face.data.loops[corner].vertex_index
        x, y, z = coords[index]
        if index in seen or abs(x) > 0.8 * v_apart or abs(z - v_between.z) > 0.9 * v_apart or y > v_between.y:
            continue
        seen.add(index)
        rows.append((x, z, 1.0))
        uvs.append(uv_layer[corner].uv[:])
rule = np.linalg.lstsq(np.array(rows), np.array(uvs), rcond=None)[0]
wide_px, tall_px = picture.size
paint = np.array(picture.pixels[:], dtype=np.float32).reshape(tall_px, wide_px, 4)
per_metre = float(np.hypot(rule[0][0] * wide_px, rule[0][1] * tall_px))
ys, xs = np.mgrid[0:tall_px, 0:wide_px]


def dab(across, up, radius, colour, strength):
    """A soft round dab at a place on the face (in eye-spacings from between the eyes)."""
    u, v = np.array((across * v_apart, v_between.z + up * v_apart, 1.0)) @ rule
    r = radius * v_apart * per_metre
    far = np.hypot(xs - u * wide_px, ys - v * tall_px) / max(r, 1.0)
    mask = np.clip(1.0 - far, 0.0, 1.0)
    mask = (mask * mask * (3.0 - 2.0 * mask) * strength)[..., None]
    paint[..., :3] = paint[..., :3] * (1.0 - mask) + np.array(colour, dtype=np.float32) * mask


# The picture fades to see-through and dark past the face's edge, which shows
# as streaks now the skin is solid: the fade is filled with the skin's colour.
skin_now = np.median(paint[paint[..., 3] > 0.9][:, :3], axis=0)
solid = paint[..., 3:4]
paint[..., :3] = paint[..., :3] * solid + skin_now * (1.0 - solid)
paint[..., 3] = 1.0
if BLUSH > 0.0:
    warm = skin_now * np.array((1.12, 0.62, 0.55))
    for side in (1.0, -1.0):
        dab(side * 0.62, -0.42, 0.42, warm, BLUSH)
    dab(0.0, -0.33, 0.16, warm, BLUSH * 0.5)
    dots = np.random.default_rng(7)
    dark = skin_now * np.array((0.62, 0.5, 0.45))
    for _ in range(26):
        across, up = dots.uniform(-0.85, 0.85), dots.uniform(-0.5, -0.18)
        if abs(across) < 0.12 and up < -0.3:
            continue
        dab(across, up + 0.1 * abs(across), dots.uniform(0.018, 0.03), dark, 0.55)
picture.pixels[:] = paint.reshape(-1)
picture.update()
picture.pack()

# --------------------------------------------------------- the Meshy character
bpy.ops.import_scene.gltf(filepath=MESHY)
m_arm = [o for o in bpy.data.objects if o.type == "ARMATURE" and o != v_arm][0]
body = [o for o in bpy.data.objects if o.type == "MESH" and o.parent == m_arm][0]
MW = body.matrix_world
head_z = (m_arm.matrix_world @ m_arm.data.bones["Head"].head_local).z

image = None
for slot in body.material_slots:
    for node in slot.material.node_tree.nodes:
        if node.type == "TEX_IMAGE" and node.image:
            image = node.image
aw, ah = image.size
atlas = np.array(image.pixels[:], dtype=np.float32).reshape(ah, aw, 4)

bm = bmesh.new()
bm.from_mesh(body.data)
bm.transform(MW)
bm.faces.ensure_lookup_table()
bm.verts.ensure_lookup_table()
uv0 = bm.loops.layers.uv[0]

# Loose pieces (vertices on one spot count as one): the biggest is the body.
parent = list(range(len(bm.verts)))


def root(i):
    while parent[i] != i:
        parent[i] = parent[parent[i]]
        i = parent[i]
    return i


spots = {}
for v in bm.verts:
    key = (round(v.co.x, 5), round(v.co.y, 5), round(v.co.z, 5))
    if key in spots:
        parent[root(v.index)] = root(spots[key])
    else:
        spots[key] = v.index
for e in bm.edges:
    parent[root(e.verts[0].index)] = root(e.verts[1].index)
sizes, boxes = {}, {}
for v in bm.verts:
    r = root(v.index)
    sizes[r] = sizes.get(r, 0) + 1
    lo, hi = boxes.setdefault(r, (v.co.copy(), v.co.copy()))
    for i in range(3):
        lo[i], hi[i] = min(lo[i], v.co[i]), max(hi[i], v.co[i])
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
if not eye_pieces:
    raise SystemExit("no eyeballs found on the Meshy head")
m_eyes = {}
for r in eye_pieces:
    lo, hi = boxes[r]
    m_eyes["Left" if (lo.x + hi.x) > 0 else "Right"] = (lo + hi) / 2
m_eye_front = min(boxes[r][0].y for r in eye_pieces)
eye_mids = list(m_eyes.values())
for r, mid in round_ones:
    if any((mid - eye).length < 0.04 for eye in eye_mids):
        eye_pieces.add(r)


def paint_at(u, v):
    return atlas[min(max(int(v * ah), 0), ah - 1), min(max(int(u * aw), 0), aw - 1), :3]


def is_skin(f):
    """Most of the triangle's paint is skin: bright and warm, where hair is dark."""
    uvs = [loop[uv0].uv for loop in f.loops]
    mid = sum(uvs, Vector((0.0, 0.0))) / len(uvs)
    hits = 0
    points = [mid] + [(mid + uv) / 2 for uv in uvs]
    for p in points:
        r, g, b = paint_at(p.x, p.y)
        value = max(r, g, b)
        saturation = (value - min(r, g, b)) / max(value, 1e-3)
        if value > 0.33 and r > b * 1.25 and saturation < 0.78 and g > 0.2:
            hits += 1
    return hits * 2 > len(points)


cut = set()
skin_faces = []
for f in bm.faces:
    c = f.calc_center_median()
    piece = root(f.verts[0].index)
    if piece in eye_pieces:
        cut.add(f.index)
    elif piece == body_piece and c.z > head_z - 0.005 and is_skin(f):
        cut.add(f.index)
        skin_faces.append(f)
# Paint that isn't skin but sits in the skin (a brow, a lash, a mouth line):
# a triangle with cut ones on two sides goes too.
for _ in range(6):
    more = []
    for f in bm.faces:
        if f.index in cut or root(f.verts[0].index) != body_piece or f.calc_center_median().z < head_z:
            continue
        sides = sum(1 for e in f.edges for g in e.link_faces if g.index in cut)
        if sides >= 2:
            more.append(f.index)
    if not more:
        break
    cut.update(more)
m_between = (m_eyes["Left"] + m_eyes["Right"]) / 2
# The Meshy head as it was, to press the edge of the new face on to; and its
# skin's usual colour, to tell the VRoid skin what to be.
head_faces = [f for f in bm.faces if f.index in cut and root(f.verts[0].index) == body_piece]
index_of, shell_points, shell_faces = {}, [], []
for f in head_faces:
    corners = []
    for v in f.verts:
        if v.index not in index_of:
            index_of[v.index] = len(shell_points)
            shell_points.append(v.co.copy())
        corners.append(index_of[v.index])
    shell_faces.append(corners)
shell = BVHTree.FromPolygons(shell_points, shell_faces)
paints = []
for f in skin_faces:
    uvs = [loop[uv0].uv for loop in f.loops]
    mid = sum(uvs, Vector((0.0, 0.0))) / len(uvs)
    paints.append(paint_at(mid.x, mid.y))
m_skin_colour = [round(float(c), 3) for c in np.median(np.array(paints), axis=0)]
chin_faces = [f for f in skin_faces if abs(f.calc_center_median().x) < 0.012
              and f.calc_center_median().y < m_between.y + 0.02]
m_chin = min(v.co.z for f in chin_faces for v in f.verts) if chin_faces else head_z
# Only the front of the head goes: the ears and the skin behind them stay,
# and so does the neck below the chin.
keep_behind = m_between.y + KEEP
cut = {i for i in cut if root(bm.faces[i].verts[0].index) != body_piece
       or (bm.faces[i].calc_center_median().y < keep_behind
           and bm.faces[i].calc_center_median().z > m_chin + 0.002)}
skin_points = np.array([v.co[:] for f in skin_faces for v in f.verts])
m_at_eyes = (np.abs(skin_points[:, 2] - m_between.z) < 0.012) & (skin_points[:, 1] < m_between.y + 0.035)
m_width = float(skin_points[m_at_eyes][:, 0].max() - skin_points[m_at_eyes][:, 0].min())
m_bridge = m_at_eyes & (np.abs(skin_points[:, 0]) < 0.008)
m_bridge_y = float(skin_points[m_bridge][:, 1].min())
m_skin_top, m_skin_back = float(skin_points[:, 2].max()), float(skin_points[:, 1].max())
print("cut %d of %d triangles; eyeballs %s" % (len(cut), len(bm.faces), sorted(sizes[r] for r in eye_pieces)))

# A picture of what goes (red) and what stays.
tags = [f.index in cut for f in bm.faces]
bm.transform(MW.inverted())
bm.to_mesh(body.data)
tag = body.data.attributes.new("cut_tag", "FLOAT_COLOR", "CORNER")
for poly in body.data.polygons:
    for corner in poly.loop_indices:
        tag.data[corner].color = (0.9, 0.15, 0.1, 1.0) if tags[poly.index] else (0.5, 0.55, 0.6, 1.0)
body.data.attributes.active_color = tag
face.hide_render = True
scene = bpy.context.scene
scene.render.engine = "BLENDER_WORKBENCH"
scene.display.shading.light = "STUDIO"
scene.display.shading.color_type = "VERTEX"
scene.render.resolution_x, scene.render.resolution_y = 800, 800
cam_data = bpy.data.cameras.new("look")
cam_data.type = "ORTHO"
cam_data.ortho_scale = 0.4
cam = bpy.data.objects.new("look", cam_data)
scene.collection.objects.link(cam)
scene.camera = cam
target = Vector((0.0, m_between.y + 0.06, m_between.z))
for name, turn in (("front", 0.0), ("side", 60.0)):
    a = math.radians(turn)
    cam.location = target + Vector((math.sin(a) * 3.0, -math.cos(a) * 3.0, 0.0))
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(OUT, "work", "cut_%s.png" % name)
    bpy.ops.render.render(write_still=True)
body.data.attributes.remove(body.data.attributes["cut_tag"])
bpy.data.objects.remove(cam)
face.hide_render = False

# Out they come.
bm = bmesh.new()
bm.from_mesh(body.data)
bm.faces.ensure_lookup_table()
bmesh.ops.delete(bm, geom=[bm.faces[i] for i in sorted(cut)], context="FACES")
bm.to_mesh(body.data)
bm.free()

# ------------------------------------------------------------- fit the face
# Across and deep by the face's width at the eyes; tall by eyes-to-chin. The
# eyes' height to the eyes' height; the bridge of the nose to the bridge.
wide = m_width / v_width
# One scale all round: the chin is too hard to find reliably on both faces to
# stretch by it. --fit stretches by hand where a face needs it.
tall = wide
scale = Vector((wide * FIT[0], wide * FIT[1], tall * FIT[2]))
move = Vector((MOVE[0], m_bridge_y + MOVE[1], m_between.z + MOVE[2]))
fit = Matrix.Translation(move) @ Matrix.Diagonal((scale.x, scale.y, scale.z, 1.0))     @ Matrix.Translation(Vector((0.0, -v_bridge_y, -v_between.z)))
face.data.transform(fit, shape_keys=True)
# The eyes turn about a point behind the iris: about a third of their spacing.
eye_at = {side: fit @ v_eyes[side] for side in v_eyes}
behind = Vector((0.0, 0.35 * (eye_at["Left"].x - eye_at["Right"].x), 0.0))
eye_at = {side: at + behind for side, at in eye_at.items()}
# A VRoid forehead is rounder than the Meshy one and would show through the
# fringe: above the brows it leans back, the same in every blend shape.
brows = m_between.z + 0.6 * (eye_at["Left"].x - eye_at["Right"].x)
blocks = face.data.shape_keys.key_blocks
lean = {v.index: TUCK * (v.co.z - brows) for v in face.data.vertices if v.co.z > brows}
for block in blocks:
    for index, back in lean.items():
        block.data[index].co.y += back
for index, back in lean.items():
    face.data.vertices[index].co.y += back
# The edge of the face takes the Meshy head's own shape, so the two meet: the
# features in the middle stay VRoid's, the jaw, cheeks and temples are pressed
# on to where the Meshy skin was. Every blend shape moves by the same amount.
apart = eye_at["Left"].x - eye_at["Right"].x
middle = Vector((0.0, 0.0, m_between.z - 0.55 * apart))
half_wide, half_up, half_down = 0.5 * m_width, 1.4 * apart, 0.62 * apart
press, pressed_by = {}, {}
core = Vector((0.0, m_between.y + 0.075, m_between.z - 0.01))
for v in face.data.vertices:
    across = v.co.x / half_wide
    tall = (v.co.z - middle.z) / (half_up if v.co.z > middle.z else half_down)
    far = math.sqrt(across * across + tall * tall)
    t = min(max((far - EDGE[0]) / (EDGE[1] - EDGE[0]), 0.0), 1.0)
    t = max(t * t * (3.0 - 2.0 * t), 1.0 if v.co.y > keep_behind - 0.01 else 0.0)
    if t <= 0.0:
        continue
    # Straight out from the middle of the head, so neighbours stay neighbours;
    # the nearest place on it where that misses.
    out = v.co - core
    on, normal, _index, _distance = shell.ray_cast(core, out.normalized())
    if on is None or (on - v.co).length > 0.04:
        on, normal, _index, _distance = shell.find_nearest(v.co)
    if on is None:
        continue
    # Past the cut the Meshy skin is still there: sit just under it.
    # In front of it, sit a little proud, over any scraps of Meshy skin the
    # cut left (shaded skin by the jaw that didn't look like skin).
    if normal.dot(out) < 0.0:
        normal = -normal
    under = normal * (-0.003 if v.co.y > keep_behind - 0.01 else 0.0025)
    press[v.index] = (on + under - v.co) * t
    pressed_by[v.index] = t
# The Meshy head is made of flat facets, and a rim pressed on to them takes
# their ripples, which the game's two-tone shading turns into streaks: the
# pressed part is smoothed, more the harder it was pressed.
near = {}
for edge in face.data.edges:
    a, b = edge.vertices
    near.setdefault(a, []).append(b)
    near.setdefault(b, []).append(a)
at = {i: face.data.vertices[i].co + by for i, by in press.items()}
for _ in range(SMOOTH):
    after = {}
    for i, t in pressed_by.items():
        around = [at.get(j, face.data.vertices[j].co) for j in near.get(i, [])]
        if around:
            after[i] = at[i].lerp(sum(around, Vector((0.0, 0.0, 0.0))) / len(around), 0.5 * t)
    at.update(after)
press = {i: at[i] - face.data.vertices[i].co for i in press}
for block in blocks:
    for index, by in press.items():
        block.data[index].co += by
for index, by in press.items():
    face.data.vertices[index].co += by

# The VRoid face comes with its neck: the Meshy neck is kept, so that goes.
neck_below = m_chin - 0.35 * (m_between.z - m_chin)
trim = bmesh.new()
trim.from_mesh(face.data)
# So does its scalp and the back of its head: the Meshy hair is kept, and the
# face only has to fill where the Meshy skin was.
bmesh.ops.delete(trim, geom=[v for v in trim.verts if v.co.z < neck_below or v.co.z > m_skin_top + 0.004
                             or v.co.y > keep_behind + 0.006], context="VERTS")
trim.to_mesh(face.data)
trim.free()

# Scraps of the old face the cut missed (skin painted too dark to look like
# skin, by the jaw and the temples) lie just under the new one, and their dark
# outline shows through it as streaks: whatever of the Meshy head is within a
# few millimetres of the new face goes too.
skin_of = BVHTree.FromPolygons([v.co.copy() for v in face.data.vertices],
                               [list(poly.vertices) for poly in face.data.polygons])
scraps = bmesh.new()
scraps.from_mesh(body.data)
gone = []
for f in scraps.faces:
    c = MW @ f.calc_center_median()
    if c.z < m_chin or c.y > keep_behind:
        continue
    _on, _normal, _index, away = skin_of.find_nearest(c)
    if away is not None and away < 0.006:
        gone.append(f)
print("scraps of the old face removed: %d" % len(gone))
bmesh.ops.delete(scraps, geom=gone, context="FACES")
scraps.to_mesh(body.data)
scraps.free()

# VRoid lays the skin's picture out as the face seen from the front, so the
# sides of the face get a sliver of it. The game's shading draws brush strokes
# along the picture's layout, and on a sliver they smear into streaks. The skin
# is laid out afresh, evenly, and its picture is redrawn to the new layout.
for other in bpy.context.view_layer.objects:
    other.select_set(False)
bpy.context.view_layer.objects.active = face
face.select_set(True)
old_layout = face.data.uv_layers.active
old_layout.name = "vroid"
face.data.uv_layers.new(name="even", do_init=True)
face.data.uv_layers.active = face.data.uv_layers["even"]
face.data.uv_layers["even"].active_render = True
for poly in face.data.polygons:
    poly.select = poly.material_index == skin_slot
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_mode(type="FACE")
bpy.ops.uv.smart_project(angle_limit=math.radians(80.0), island_margin=0.02)
bpy.ops.object.mode_set(mode="OBJECT")
redrawn = bpy.data.images.new("skin_even", 1024, 1024, alpha=False)
redrawn.generated_color = (*[float(c) for c in skin_now], 1.0)
tree = skin_material.node_tree
tree.nodes.clear()
where, shown, glow, done, target = (tree.nodes.new(kind) for kind in (
    "ShaderNodeUVMap", "ShaderNodeTexImage", "ShaderNodeEmission", "ShaderNodeOutputMaterial",
    "ShaderNodeTexImage"))
where.uv_map = "vroid"
shown.image = picture
tree.links.new(where.outputs["UV"], shown.inputs["Vector"])
tree.links.new(shown.outputs["Color"], glow.inputs["Color"])
tree.links.new(glow.outputs["Emission"], done.inputs["Surface"])
target.image = redrawn
tree.nodes.active = target
# Every other surface needs somewhere for the bake to go: a scrap, thrown away.
scrap = bpy.data.images.new("scrap", 8, 8)
spare = []
for material in face.data.materials:
    if material != skin_material:
        node = material.node_tree.nodes.new("ShaderNodeTexImage")
        node.image = scrap
        material.node_tree.nodes.active = node
        spare.append((material, node))
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = 1
bpy.ops.object.bake(type="EMIT", margin=12, use_clear=False)
for material, node in spare:
    material.node_tree.nodes.remove(node)
bpy.data.images.remove(scrap)
tree.nodes.clear()
shown, shader, done = tree.nodes.new("ShaderNodeTexImage"), tree.nodes.new("ShaderNodeBsdfPrincipled"),     tree.nodes.new("ShaderNodeOutputMaterial")
shown.image = redrawn
tree.links.new(shown.outputs["Color"], shader.inputs["Base Color"])
tree.links.new(shader.outputs["BSDF"], done.inputs["Surface"])
redrawn.pack()
# The other surfaces keep VRoid's layout: copied across before it goes.
kept, fresh = face.data.uv_layers["vroid"].data, face.data.uv_layers["even"].data
for poly in face.data.polygons:
    if poly.material_index != skin_slot:
        for corner in poly.loop_indices:
            fresh[corner].uv = kept[corner].uv
face.data.uv_layers.remove(face.data.uv_layers["vroid"])
face.select_set(False)

# The face has changed shape, so the normals it came with are wrong (they
# shade the pressed rim in streaks): Blender works them out afresh.
bpy.context.view_layer.objects.active = face
face.select_set(True)
if face.data.has_custom_normals:
    bpy.ops.mesh.customdata_custom_splitnormals_clear()
for poly in face.data.polygons:
    poly.use_smooth = True
face.select_set(False)

# ------------------------------------------- on to the Meshy rig, by the head
bpy.context.view_layer.objects.active = m_arm
bpy.ops.object.mode_set(mode="EDIT")
to_arm = m_arm.matrix_world.inverted()
for side in ("Left", "Right"):
    bone = m_arm.data.edit_bones.new(side + "Eye")
    bone.head = to_arm @ eye_at[side]
    bone.tail = to_arm @ (eye_at[side] + Vector((0.0, 0.0, 0.03)))
    bone.parent = m_arm.data.edit_bones["Head"]
bpy.ops.object.mode_set(mode="OBJECT")

eye_weight = {}
for group in face.vertex_groups:
    if group.name in v_eye_groups:
        for v in face.data.vertices:
            for g in v.groups:
                if g.group == group.index and g.weight > 0.0:
                    eye_weight.setdefault(v_eye_groups[group.name], {})[v.index] = g.weight
for group in list(face.vertex_groups):
    face.vertex_groups.remove(group)
head_group = face.vertex_groups.new(name="Head")
taken = {}
for name, weights in eye_weight.items():
    group = face.vertex_groups.new(name=name)
    for index, weight in weights.items():
        group.add([index], weight, "REPLACE")
        taken[index] = taken.get(index, 0.0) + weight
for v in face.data.vertices:
    rest = 1.0 - taken.get(v.index, 0.0)
    if rest > 0.0:
        head_group.add([v.index], rest, "REPLACE")
for modifier in list(face.modifiers):
    face.modifiers.remove(modifier)
face.parent = m_arm
face.matrix_parent_inverse = m_arm.matrix_world.inverted()
face.modifiers.new("Armature", "ARMATURE").object = m_arm
bpy.data.objects.remove(v_arm)
# The name the game's import settings look for.
m_arm.name = "Armature"
m_arm.data.name = "Armature"
for obj in list(bpy.data.objects):
    if obj.type not in ("MESH", "ARMATURE") or (obj.type == "MESH" and obj.parent != m_arm):
        bpy.data.objects.remove(obj)

report = {
    "meshy": MESHY.replace("\\", "/"), "vroid": VROID.replace("\\", "/"),
    "scale": [round(v, 4) for v in scale], "extra_fit": FIT, "extra_move": MOVE,
    "meshy_skin_colour": m_skin_colour, "pressed": len(press),
    "meshy_face_width": round(m_width, 4), "vroid_face_width": round(v_width, 4),
    "vroid_eyes_apart_fitted": round(eye_at["Left"].x - eye_at["Right"].x, 4),
    "meshy_eyes_apart": round(m_eyes["Left"].x - m_eyes["Right"].x, 4),
    "meshy_eyes_to_chin": round(m_between.z - m_chin, 4),
    "vroid_eyes_apart": round(v_eyes["Left"].x - v_eyes["Right"].x, 4),
    "vroid_eyes_to_chin": round(v_between.z - v_chin, 4),
    "triangles_cut": len(cut),
    "blend_shapes": [k.name for k in face.data.shape_keys.key_blocks][1:],
}
with open(os.path.join(OUT, "graft.json"), "w") as handle:
    json.dump(report, handle, indent=1)
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "work", "source.blend"))
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "model.glb"), export_format="GLB", use_selection=False,
                          export_animations=True, export_skins=True, export_morph=True,
                          export_morph_normal=True, export_yup=True, export_apply=False,
                          export_tangents=False)
print("wrote", OUT, json.dumps({k: v for k, v in report.items() if k != "blend_shapes"}))
