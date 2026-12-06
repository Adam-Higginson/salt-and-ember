"""Puts a Meshy character's sculpted hair on a whole VRoid character (Blender 4.4).

A Meshy character is one mesh with one picture; its hair is the part of the
head whose paint isn't skin. This cuts that part out, sizes and places it by
the two faces' width at the eyes and by the eyes themselves, and hangs it on
the VRoid head bone, so it rides the head without bending. VRoid's own hair
mesh goes.

    blender -b -P tools/vroid/meshy_hair.py -- MESHY.glb VROID.vrm OUT_DIR
        [--fit s] [--move x,y,z]

    --fit   extra scale on the hair, about the eyes (default 1.0)
    --move  nudge in metres: x across, y back, z up

Writes OUT_DIR/model.glb, hair.json and work/source.blend, as vrm_to_glb.py does.
"""
import json
import os
import shutil
import sys
import tempfile

import bmesh
import bpy
import numpy as np
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
MESHY, VROID, OUT = (os.path.abspath(p) for p in argv[:3])


def option(name, default):
    return argv[argv.index(name) + 1] if name in argv else default


FIT = float(option("--fit", "1.0"))
MOVE = Vector([float(c) for c in option("--move", "0,0,0").split(",")])
os.makedirs(os.path.join(OUT, "work"), exist_ok=True)
open(os.path.join(OUT, "work", ".gdignore"), "w").close()

bpy.ops.wm.read_factory_settings(use_empty=True)

# ---------------------------------------------------------------- the VRoid character
as_glb = os.path.join(tempfile.mkdtemp(), "in.glb")
shutil.copyfile(VROID, as_glb)
bpy.ops.import_scene.gltf(filepath=as_glb)
arm = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
arm.name = "Armature"
for obj in list(bpy.data.objects):
    if obj.type == "MESH" and obj.find_armature() != arm:
        bpy.data.objects.remove(obj)
face = bpy.data.objects["Face"]


def by_material(obj, word):
    slots = {i for i, m in enumerate(obj.data.materials) if word in m.name}
    return [obj.matrix_world @ obj.data.vertices[v].co
            for f in obj.data.polygons if f.material_index in slots for v in f.vertices]


iris = by_material(face, "EyeIris")
v_eyes = [sum((p for p in iris if p.x * side > 0), Vector()) / max(1, sum(1 for p in iris if p.x * side > 0))
          for side in (1.0, -1.0)]
v_mid = (v_eyes[0] + v_eyes[1]) / 2
v_skin = [p for p in by_material(face, "Face_00_SKIN") if abs(p.z - v_mid.z) < 0.01]
v_width = max(p.x for p in v_skin) - min(p.x for p in v_skin)
v_front = min(p.y for p in v_skin)

# VRoid's own hair: a mesh of its own, or faces of the body.
removed = 0
for obj in list(bpy.data.objects):
    if obj.type != "MESH":
        continue
    if obj.name.startswith("Hair"):
        removed += len(obj.data.polygons)
        bpy.data.objects.remove(obj)
        continue
    slots = {i for i, m in enumerate(obj.data.materials) if "_HAIR" in m.name}
    if slots:
        mesh = bmesh.new()
        mesh.from_mesh(obj.data)
        gone = [f for f in mesh.faces if f.material_index in slots]
        removed += len(gone)
        bmesh.ops.delete(mesh, geom=gone, context="FACES")
        bmesh.ops.delete(mesh, geom=[v for v in mesh.verts if not v.link_faces], context="VERTS")
        mesh.to_mesh(obj.data)
        mesh.free()

# ---------------------------------------------------------------- the Meshy character
before = set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=MESHY)
new = set(bpy.data.objects) - before
m_arm = [o for o in new if o.type == "ARMATURE"][0]
m_body = max((o for o in new if o.type == "MESH"), key=lambda o: len(o.data.vertices))
head_z = (m_arm.matrix_world @ m_arm.data.bones["Head"].head_local).z
image = None
for slot in m_body.material_slots:
    for node in slot.material.node_tree.nodes:
        if node.type == "TEX_IMAGE" and node.image:
            image = node.image
wide, tall = image.size
atlas = np.array(image.pixels[:], dtype=np.float32).reshape(tall, wide, 4)

bm = bmesh.new()
bm.from_mesh(m_body.data)
bm.transform(m_body.matrix_world)
bm.faces.ensure_lookup_table()
bm.verts.ensure_lookup_table()
uv0 = bm.loops.layers.uv[0]

# Loose pieces (points on one spot count as one): the biggest is the body, the eyeballs are a small round pair.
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
m_mid = sum(((boxes[r][0] + boxes[r][1]) / 2 for r in eye_pieces), Vector()) / 2


def paint_at(u, v):
    return atlas[min(max(int(v * tall), 0), tall - 1), min(max(int(u * wide), 0), wide - 1), :3]


def is_skin(f):
    """Most of the triangle's paint is skin: bright and warm, where hair is dark."""
    uvs = [loop[uv0].uv for loop in f.loops]
    mid = sum(uvs, Vector((0.0, 0.0))) / len(uvs)
    points = [mid] + [(mid + uv) / 2 for uv in uvs]
    hits = 0
    for p in points:
        r, g, b = paint_at(p.x, p.y)
        value = max(r, g, b)
        saturation = (value - min(r, g, b)) / max(value, 1e-3)
        if value > 0.33 and r > b * 1.25 and saturation < 0.78 and g > 0.2:
            hits += 1
    return hits * 2 > len(points)


skin = {f.index for f in bm.faces
        if root(f.verts[0].index) == body_piece and f.calc_center_median().z > head_z - 0.005 and is_skin(f)}
# Paint that isn't skin but sits in the skin (a brow, a lash, a mouth line): a
# triangle with skin on two sides is face too.
for _ in range(6):
    more = [f.index for f in bm.faces
            if f.index not in skin and root(f.verts[0].index) == body_piece
            and f.calc_center_median().z >= head_z
            and sum(1 for e in f.edges for g in e.link_faces if g.index in skin) >= 2]
    if not more:
        break
    skin.update(more)
at_eyes = [v.co for i in skin for v in bm.faces[i].verts if abs(v.co.z - m_mid.z) < 0.01]
m_width = max(p.x for p in at_eyes) - min(p.x for p in at_eyes)
m_front = min(p.y for p in at_eyes)

# The hair: what is left of the body's piece above the neck, in one piece with the crown.
keep = {f.index for f in bm.faces
        if root(f.verts[0].index) == body_piece and f.index not in skin
        and f.calc_center_median().z > head_z + 0.01}
bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.index not in keep], context="FACES")
bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")

scale = v_width / m_width * FIT
m_anchor = Vector((m_mid.x, m_front, m_mid.z))
v_anchor = Vector((v_mid.x, v_front, v_mid.z))
for v in bm.verts:
    v.co = v_anchor + (v.co - m_anchor) * scale + MOVE

hair_mesh = bpy.data.meshes.new("MeshyHair")
bm.to_mesh(hair_mesh)
bm.free()
hair = bpy.data.objects.new("MeshyHair", hair_mesh)
bpy.context.scene.collection.objects.link(hair)
for slot in m_body.material_slots:
    hair_mesh.materials.append(slot.material)
for polygon in hair_mesh.polygons:
    polygon.use_smooth = True
hair.vertex_groups.new(name="J_Bip_C_Head").add(range(len(hair_mesh.vertices)), 1.0, "REPLACE")
hair.parent = arm
hair.modifiers.new("Armature", "ARMATURE").object = arm
for obj in new:
    bpy.data.objects.remove(obj)

report = {"hair_faces": len(hair_mesh.polygons), "vroid_hair_removed": removed, "scale": round(scale, 4),
          "meshy_face_width": round(m_width, 4), "vroid_face_width": round(v_width, 4)}
with open(os.path.join(OUT, "hair.json"), "w") as handle:
    json.dump(report, handle, indent=1)
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "work", "source.blend"))
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "model.glb"), export_format="GLB", use_selection=False,
                          export_animations=False, export_skins=True, export_morph=True,
                          export_morph_normal=True, export_yup=True, export_apply=False,
                          export_tangents=False)
print("wrote", OUT, json.dumps(report))
