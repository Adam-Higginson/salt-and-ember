"""Dresses a whole VRoid character in separately made garments (Blender 4.4).

Two steps, with tools/meshy/fit_layer.py run between them on each garment
(tools/vroid/dress.sh does all three):

    blender -b -P tools/vroid/dress.py -- bare IN.vrm OUT_DIR [--arms DEGREES]
        Takes VRoid's own clothes off, lowers the arms from VRoid's T-pose to
        the A-pose the garments were made in (that becomes the rest pose),
        and writes OUT_DIR/work/bare.glb (the body alone, for fit_layer.py),
        work/fit_height.txt (the height to tell fit_layer.py the body has)
        and OUT_DIR/work/bare.blend (the whole character).

    blender -b -P tools/vroid/dress.py -- wear OUT_DIR PIECE.glb [PIECE.glb ...]
        Puts the fitted pieces on the character's own armature, removes the
        skin they cover, and writes OUT_DIR/model.glb and work/source.blend.
"""
import json
import math
import os
import shutil
import sys
import tempfile

import bmesh
import bpy
from mathutils import Matrix
from mathutils.bvhtree import BVHTree

argv = sys.argv[sys.argv.index("--") + 1:]
STEP = argv[0]
## How far under a garment skin counts as covered, in metres.
COVER = 0.06


def only(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


def export(path, selection):
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=selection,
                              export_animations=False, export_skins=True, export_morph=True,
                              export_morph_normal=True, export_yup=True, export_apply=False,
                              export_tangents=False)


def bare():
    src, out = os.path.abspath(argv[1]), os.path.abspath(argv[2])
    arms = float(argv[argv.index("--arms") + 1]) if "--arms" in argv else 40.0
    os.makedirs(os.path.join(out, "work"), exist_ok=True)
    open(os.path.join(out, "work", ".gdignore"), "w").close()
    as_glb = os.path.join(tempfile.mkdtemp(), "in.glb")
    shutil.copyfile(src, as_glb)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=as_glb)
    arm = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
    arm.name = "Armature"
    for obj in list(bpy.data.objects):
        if obj.type == "MESH" and obj.find_armature() != arm:
            bpy.data.objects.remove(obj)
    body = bpy.data.objects["Body"]

    # VRoid's own clothes are faces of the body mesh, by material.
    mesh = bmesh.new()
    mesh.from_mesh(body.data)
    cloth = {i for i, m in enumerate(body.data.materials) if "_CLOTH" in m.name}
    gone = [f for f in mesh.faces if f.material_index in cloth]
    bmesh.ops.delete(mesh, geom=gone, context="FACES")
    bmesh.ops.delete(mesh, geom=[v for v in mesh.verts if not v.link_faces], context="VERTS")
    mesh.to_mesh(body.data)
    mesh.free()

    # Arms down: turned about the shoulder, front to back.
    only(arm)
    bpy.ops.object.mode_set(mode="POSE")
    for side, sign in (("L", 1.0), ("R", -1.0)):
        bone = arm.pose.bones["J_Bip_%s_UpperArm" % side]
        at = Matrix.Translation(bone.head)
        bone.matrix = at @ Matrix.Rotation(sign * math.radians(arms), 4, "Y") @ at.inverted() @ bone.matrix
        bpy.context.view_layer.update()
    bpy.ops.object.mode_set(mode="OBJECT")
    # Only the body follows the arms; the face keeps its blend shapes untouched.
    only(body)
    for modifier in [m for m in body.modifiers if m.type == "ARMATURE"]:
        bpy.ops.object.modifier_apply(modifier=modifier.name)
    only(arm)
    bpy.ops.object.mode_set(mode="POSE")
    bpy.ops.pose.armature_apply(selected=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    body.modifiers.new("Armature", "ARMATURE").object = arm

    # fit_layer.py's bands are heights on a 1.6 m body whose neck is at 1.36 m.
    neck = (arm.matrix_world @ arm.data.bones["J_Bip_C_Neck"].head_local).z
    with open(os.path.join(out, "work", "fit_height.txt"), "w") as handle:
        handle.write("%.4f" % (neck / 1.36 * 1.6))
    hand = arm.matrix_world @ arm.data.bones["J_Bip_L_Hand"].head_local
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out, "work", "bare.blend"))
    only(body)
    arm.select_set(True)
    export(os.path.join(out, "work", "bare.glb"), True)
    print("bare: took off %d cloth faces, left hand at %s" % (len(gone), [round(c, 3) for c in hand]))


def wear():
    out = os.path.abspath(argv[1])
    bpy.ops.wm.open_mainfile(filepath=os.path.join(out, "work", "bare.blend"))
    arm = bpy.data.objects["Armature"]
    body = bpy.data.objects["Body"]
    pieces = []
    for path in argv[2:]:
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=os.path.abspath(path))
        for obj in set(bpy.data.objects) - before:
            if obj.type == "MESH" and obj.name.startswith("Outfit_"):
                world = obj.matrix_world.copy()
                obj.parent = arm
                obj.matrix_world = world
                for modifier in obj.modifiers:
                    if modifier.type == "ARMATURE":
                        modifier.object = arm
                pieces.append(obj)
        for obj in set(bpy.data.objects) - before:
            if obj not in pieces:
                bpy.data.objects.remove(obj)

    # Skin under a garment is taken away, so it can't poke through as it moves.
    depsgraph = bpy.context.evaluated_depsgraph_get()
    cloths = [(BVHTree.FromObject(piece, depsgraph), piece.matrix_world.inverted()) for piece in pieces]
    skin = {i for i, m in enumerate(body.data.materials) if "_SKIN" in m.name}
    mesh = bmesh.new()
    mesh.from_mesh(body.data)
    covered = []
    for face in mesh.faces:
        if face.material_index not in skin:
            continue
        start = body.matrix_world @ face.calc_center_median()
        way = (body.matrix_world.to_3x3() @ face.normal).normalized()
        for tree, to_piece in cloths:
            hit = tree.ray_cast(to_piece @ start, (to_piece.to_3x3() @ way).normalized(), COVER)
            if hit[0] is not None:
                covered.append(face)
                break
    bmesh.ops.delete(mesh, geom=covered, context="FACES")
    bmesh.ops.delete(mesh, geom=[v for v in mesh.verts if not v.link_faces], context="VERTS")
    mesh.to_mesh(body.data)
    mesh.free()

    report = {"pieces": {p.name: len(p.data.polygons) for p in pieces}, "skin_hidden": len(covered)}
    with open(os.path.join(out, "dress.json"), "w") as handle:
        json.dump(report, handle, indent=1)
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out, "work", "source.blend"))
    export(os.path.join(out, "model.glb"), False)
    print("wore", json.dumps(report))


{"bare": bare, "wear": wear}[STEP]()
