"""Gives a Meshy character a face that can be animated (#409, Blender 4.4).

A Meshy face is one painted texture on a smooth shell: no eyelids, eyeballs or
mouth. So the face is animated as paint. This makes a copy of the model whose
face has a second set of UVs, and a "face plate": the face's paint seen flat
and upright from straight in front, in which eyes, brows and mouth can be
found, warped and redrawn. (Straight on, not unrolled round the head: the
eyeballs bulge, and unrolled they are seen side-on and their irises fold.) The game's
shader (shaders/stylised_character.gdshader, the face block) redraws the face
from the plate, so whatever is done to the plate follows the mesh as it moves.

    blender -b -P tools/anim/face/build_face.py -- IN.glb OUT_DIR

    IN      = assets/third_party/meshy/<name>/rig/rigged_character_fingers.glb
    OUT_DIR = assets/third_party/meshy/<name>_face/

Writes into OUT_DIR:
    model.glb     the copy: same bones, mesh, UVs and texture (check with
                  tools/meshy/compare_glb.py IN OUT_DIR/model.glb), plus UV2 on
                  the face (0,0 in the game everywhere else)
    plate.png     the face plate (alpha: where the face is)
    plate.json    how the plate was laid out (centre, size in metres)
    work/         kept out of Godot's sight (a .gdignore): source.blend, the
                  editable Blender file with the texture packed, and
                  face_tris_*.png, pictures of what was taken as face

How the face is found: a triangle is face if it is on the head, looks
forward, and nothing else forward-facing lies behind it on the way in to the
head's middle (so a fringe hanging in front of the brow is hair, not face).
"""
import bpy
import bmesh
import json
import math
import os
import sys

import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

argv = sys.argv[sys.argv.index("--") + 1:]
SRC, OUT = argv[0], os.path.abspath(argv[1])
PLATE_PX = 1024
# The plate's side in metres of face.
PLATE_M = 0.24

os.makedirs(os.path.join(OUT, "work"), exist_ok=True)
open(os.path.join(OUT, "work", ".gdignore"), "w").close()
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)  # default bone heuristic: round trip safe
arm = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
obj = [o for o in bpy.data.objects if o.type == "MESH" and o.parent == arm][0]
me = obj.data
MW = obj.matrix_world
head = arm.data.bones["Head"]
head_z = (arm.matrix_world @ head.head_local).z

# ------------------------------------------------------------ find the face
# World space here: +Z up, the character looks along -Y, its left is +X.
bm = bmesh.new()
bm.from_mesh(me)
bm.transform(MW)
bm.faces.ensure_lookup_table()
bm.verts.ensure_lookup_table()
bm.normal_update()
tree = BVHTree.FromBMesh(bm)

head_verts = [v.co for v in bm.verts if v.co.z > head_z]
top = max(c.z for c in head_verts)
front_y = min(c.y for c in head_verts if abs(c.x) < 0.03 and head_z + 0.03 < c.z < top - 0.08)
radius = 0.085 * (top - head_z) / 0.27
axis_x = 0.0
axis_y = front_y + radius
centre_z = head_z + (top - head_z) * 0.42
print("head bone z %.3f top %.3f front y %.3f radius %.3f" % (head_z, top, front_y, radius))


def plate_at(co):
    """A point's place on the plate (u right, v up, both 0..1)."""
    return (0.5 + (co.x - axis_x) / PLATE_M, 0.5 + (co.z - centre_z) / PLATE_M)


INWARD = Vector((0.0, 1.0, 0.0))


# Loose pieces: Meshy leaves each eyeball as its own little shell, sitting in
# front of the socket. Vertices on one spot (split at UV seams) count as one.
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
piece_size = {}
for v in bm.verts:
    piece_size[root(v.index)] = piece_size.get(root(v.index), 0) + 1
body_piece = max(piece_size, key=piece_size.get)
# The eyeballs are the two loose pieces that are small, roundish, on the front
# of the head and mirror each other best. Every other loose piece is hair.
boxes = {}
for v in bm.verts:
    r = root(v.index)
    if r == body_piece:
        continue
    lo, hi = boxes.setdefault(r, (v.co.copy(), v.co.copy()))
    for i in range(3):
        lo[i] = min(lo[i], v.co[i])
        hi[i] = max(hi[i], v.co[i])
round_ones = []
for r, (lo, hi) in boxes.items():
    size = hi - lo
    mid = (lo + hi) / 2
    if max(size) < 0.07 and min(size) > 0.3 * max(size) and mid.z > head_z and mid.y < axis_y:
        round_ones.append((r, mid))
eye_pieces = set()
most = 0
for i, (ra, a) in enumerate(round_ones):
    for rb, b in round_ones[i + 1:]:
        off = abs(a.x + b.x) + abs(a.z - b.z) + abs(a.y - b.y)
        # Of the pairs that mirror each other, the biggest: a lash or lid can
        # be a little loose shell of its own, mirrored just as well.
        mirrored = a.x * b.x < 0 and abs(a.x - b.x) > 0.03 and off < 0.01
        if mirrored and piece_size[ra] + piece_size[rb] > most:
            most = piece_size[ra] + piece_size[rb]
            eye_pieces = {ra, rb}
# Those little shells over an eyeball (its lash, its lid) are face too.
eye_mids = [mid for r, mid in round_ones if r in eye_pieces]
for r, mid in round_ones:
    if any((mid - eye).length < 0.04 for eye in eye_mids):
        eye_pieces.add(r)
print("loose pieces", len(boxes), "eyeballs", [piece_size[r] for r in eye_pieces])


def is_face(f):
    c = f.calc_center_median()
    if c.z < head_z - 0.02 or c.y > axis_y:
        return False
    for v in f.verts:
        u, w = plate_at(v.co)
        if not (0.02 < u < 0.98 and 0.02 < w < 0.98):
            return False
    piece = root(f.verts[0].index)
    if piece in eye_pieces:
        # An eyeball: all of its front, whatever lies behind it.
        return f.normal.dot(-INWARD) > 0.0
    if piece != body_piece:
        return False
    if f.normal.dot(-INWARD) < 0.2:
        return False
    # Anything of the body forward-facing behind it? Then it's hair in front
    # of the face.
    start = c + INWARD * 1e-4
    left = axis_y - c.y - 0.03
    while left > 0.0:
        hit, normal, index, dist = tree.ray_cast(start, INWARD, left)
        if hit is None:
            break
        if normal.dot(-INWARD) > 0.15 and root(bm.faces[index].verts[0].index) == body_piece:
            return False
        start = hit + INWARD * 1e-4
        left -= dist + 1e-4
    return True


face_tris = [f for f in bm.faces if is_face(f)]
# Fill pinholes: a triangle of the body with face on two or more sides is
# face too (the underside of a lip, a crease), unless it looks backwards.
chosen = {f.index for f in face_tris}
for _ in range(3):
    more = []
    for f in face_tris:
        for e in f.edges:
            for other in e.link_faces:
                if other.index in chosen or root(other.verts[0].index) != body_piece:
                    continue
                sides = sum(1 for oe in other.edges for g in oe.link_faces if g.index in chosen)
                if sides >= 2 and other.normal.dot(-INWARD) > 0.0:
                    chosen.add(other.index)
                    more.append(other)
    face_tris += more
print("face triangles", len(face_tris), "of", len(bm.faces))

# -------------------------------------------------------------- UV2 + plate
uv0 = bm.loops.layers.uv[0]
uv2 = bm.loops.layers.uv.new("FacePlate")
for f in bm.faces:
    for loop in f.loops:
        # Off the face: (0,0) in the game, which counts V from the top.
        loop[uv2].uv = (0.0, 1.0)
image = None
for slot in obj.material_slots:
    for node in slot.material.node_tree.nodes:
        if node.type == "TEX_IMAGE" and node.image:
            image = node.image
aw, ah = image.size
atlas = np.array(image.pixels[:], dtype=np.float32).reshape(ah, aw, 4)

plate = np.zeros((PLATE_PX, PLATE_PX, 4), dtype=np.float32)
depth = np.full((PLATE_PX, PLATE_PX), -1e9, dtype=np.float32)
for f in face_tris:
    if len(f.verts) != 3:
        continue
    pts, uvs, far = [], [], []
    for loop in f.loops:
        u, w = plate_at(loop.vert.co)
        loop[uv2].uv = (u, w)
        pts.append((u * PLATE_PX - 0.5, w * PLATE_PX - 0.5))
        uvs.append(tuple(loop[uv0].uv))
        far.append(-loop.vert.co.y)
    (x0, y0), (x1, y1), (x2, y2) = pts
    area = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
    if abs(area) < 1e-9:
        continue
    xa, xb = max(int(math.floor(min(x0, x1, x2))) - 1, 0), min(int(math.ceil(max(x0, x1, x2))) + 1, PLATE_PX - 1)
    ya, yb = max(int(math.floor(min(y0, y1, y2))) - 1, 0), min(int(math.ceil(max(y0, y1, y2))) + 1, PLATE_PX - 1)
    gx, gy = np.meshgrid(np.arange(xa, xb + 1), np.arange(ya, yb + 1))
    w0 = ((x1 - gx) * (y2 - gy) - (x2 - gx) * (y1 - gy)) / area
    w1 = ((x2 - gx) * (y0 - gy) - (x0 - gx) * (y2 - gy)) / area
    w2 = 1.0 - w0 - w1
    # A little over the edge, so neighbours leave no gap between them.
    inside = (w0 >= -0.02) & (w1 >= -0.02) & (w2 >= -0.02)
    d = w0 * far[0] + w1 * far[1] + w2 * far[2]
    inside &= d > depth[ya:yb + 1, xa:xb + 1]
    if not inside.any():
        continue
    su = (w0 * uvs[0][0] + w1 * uvs[1][0] + w2 * uvs[2][0]) * aw - 0.5
    sv = (w0 * uvs[0][1] + w1 * uvs[1][1] + w2 * uvs[2][1]) * ah - 0.5
    iu, iv = np.floor(su).astype(int), np.floor(sv).astype(int)
    fu, fv = (su - iu)[..., None], (sv - iv)[..., None]
    iu0, iu1 = np.clip(iu, 0, aw - 1), np.clip(iu + 1, 0, aw - 1)
    iv0, iv1 = np.clip(iv, 0, ah - 1), np.clip(iv + 1, 0, ah - 1)
    colour = (atlas[iv0, iu0] * (1 - fu) * (1 - fv) + atlas[iv0, iu1] * fu * (1 - fv)
              + atlas[iv1, iu0] * (1 - fu) * fv + atlas[iv1, iu1] * fu * fv)
    colour[..., 3] = 1.0
    region = plate[ya:yb + 1, xa:xb + 1]
    region[inside] = colour[inside]
    depth[ya:yb + 1, xa:xb + 1][inside] = d[inside]

covered = plate[..., 3] > 0.5
print("plate covered %.1f%%" % (100.0 * covered.mean()))
# Spread colour (not alpha) a few pixels past the edge, so filtering at the
# rim of the face never pulls in black.
spread, known = plate.copy(), covered.copy()
for _ in range(6):
    total = np.zeros_like(spread[..., :3])
    count = np.zeros(known.shape, dtype=np.float32)
    for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
        total += np.roll(spread[..., :3] * known[..., None], (dy, dx), axis=(0, 1))
        count += np.roll(known.astype(np.float32), (dy, dx), axis=(0, 1))
    grow = (~known) & (count > 0)
    spread[..., :3][grow] = (total / np.maximum(count, 1)[..., None])[grow]
    known |= grow
plate[..., :3] = spread[..., :3]

out_image = bpy.data.images.new("plate", PLATE_PX, PLATE_PX, alpha=True)
out_image.colorspace_settings.name = image.colorspace_settings.name
out_image.alpha_mode = "STRAIGHT"
out_image.pixels = plate.reshape(-1).tolist()
out_image.filepath_raw = os.path.join(OUT, "plate.png")
out_image.file_format = "PNG"
out_image.save()

with open(os.path.join(OUT, "plate.json"), "w") as handle:
    json.dump({"source": SRC.replace("\\", "/"), "plate_px": PLATE_PX, "plate_m": PLATE_M,
               "axis": [axis_x, axis_y], "centre_z": centre_z,
               "head_z": head_z, "face_triangles": len(face_tris)}, handle, indent=1)

# Back to the mesh's own space, and on to the mesh.
is_face_index = {f.index for f in face_tris}
bm.transform(MW.inverted())
bm.to_mesh(me)
bm.free()
me.update()
print("uv layers", [l.name for l in me.uv_layers])

# ----------------------------------------------------- a picture of the face
tag = me.attributes.new("face_tag", "FLOAT_COLOR", "CORNER")
for poly in me.polygons:
    for corner in poly.loop_indices:
        tag.data[corner].color = (0.1, 0.8, 0.3, 1.0) if poly.index in is_face_index else (0.5, 0.5, 0.55, 1.0)
me.attributes.active_color = tag
scene = bpy.context.scene
scene.render.engine = "BLENDER_WORKBENCH"
shading = scene.display.shading
shading.light = "STUDIO"
shading.color_type = "VERTEX"
scene.render.resolution_x = 1600
scene.render.resolution_y = 800
cam_data = bpy.data.cameras.new("look")
cam_data.type = "ORTHO"
cam_data.ortho_scale = 0.34
cam = bpy.data.objects.new("look", cam_data)
scene.collection.objects.link(cam)
scene.camera = cam
target = Vector((axis_x, axis_y, centre_z))
shots = []
for name, turn in (("front", 0.0), ("side", 55.0)):
    a = math.radians(turn)
    cam.location = target + Vector((math.sin(a) * 3.0, -math.cos(a) * 3.0, 0.0))
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.resolution_x = 800
    scene.render.filepath = os.path.join(OUT, "work", "face_tris_%s.png" % name)
    bpy.ops.render.render(write_still=True)
me.attributes.remove(me.attributes["face_tag"])
bpy.data.objects.remove(cam)

# ------------------------------------------------------------------- export
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "work", "source.blend"))
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "model.glb"), export_format="GLB", use_selection=False,
                          export_animations=True, export_skins=True, export_morph=True,
                          export_yup=True, export_apply=False, export_tangents=True)
print("wrote", OUT)
