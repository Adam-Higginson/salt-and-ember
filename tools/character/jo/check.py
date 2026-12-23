"""Looks at the exported Jo, not at the scenes she was made in: brings the GLBs back
in, dresses her as the game does, compares her with Nell and takes her picture.

    blender -b --factory-startup -P check.py -- MODELS_FOLDER PICTURES_FOLDER [turn] [faces] [poses] [hands] [beside] [close]

Poses come from the shared clips the game plays, laid on her bone by bone. This is
only near to Godot's own retargeting: trust the game over it."""
import json
import math
import os
import struct
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import borrow
borrow.paths()
import bmesh
import bpy
from mathutils import Matrix, Vector

from look import shoot, studio

MODELS, PICTURES = sys.argv[sys.argv.index("--") + 1:][:2]
WANT = sys.argv[sys.argv.index("--") + 3:] or ["turn", "faces", "poses", "hands", "beside"]
ART = os.path.join(HERE, "..", "..", "..", "assets", "third_party")
CAST = os.path.join(ART, "characters")
# As data/art/outfits/jo_shop.tres says: what isn't drawn under her clothes.
HIDDEN = {"Hips", "Spine02", "Spine01", "Spine"} | {s + b for s in ("Left", "Right") for b in ("Shoulder", "Arm", "UpLeg", "Leg", "Foot", "ToeBase")}
BOX = ((-0.32, 0.32), (0.58, 1.34))


def tidy(new):
    for o in new:
        if o.type == "MESH" and o.name.startswith("Icosphere"):
            bpy.data.objects.remove(o)


def bring(path):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    rig = next(o for o in new if o.type == "ARMATURE")
    rig.hide_render = True
    if rig.animation_data:
        rig.animation_data_clear()
    for bone in rig.pose.bones:
        bone.matrix_basis.identity()
    meshes = [o for o in new if o.type == "MESH" and not o.name.startswith("Icosphere")]
    tidy([o for o in new if o not in meshes and o != rig])
    return rig, meshes


def dressed(folder, body, pieces, hidden=HIDDEN, box=BOX):
    rig, meshes = bring(os.path.join(folder, body))
    for piece in pieces:
        other, worn = bring(os.path.join(folder, piece))
        for o in worn:
            o.parent = rig
            next(m for m in o.modifiers if m.type == "ARMATURE").object = rig
        bpy.data.objects.remove(other)
        meshes += worn
    for o in meshes:
        if o.name.startswith("Body"):
            names = [g.name for g in o.vertex_groups]
            gone = set()
            for v in o.data.vertices:
                at = o.matrix_world @ v.co
                if sum(g.weight for g in v.groups if names[g.group] in hidden) > 0.5 or box[0][0] < at.x < box[0][1] and box[1][0] < at.z < box[1][1]:
                    gone.add(v.index)
            bm = bmesh.new()
            bm.from_mesh(o.data)
            bmesh.ops.delete(bm, geom=[f for f in bm.faces if all(v.index in gone for v in f.verts)], context="FACES")
            bm.to_mesh(o.data)
            bm.free()
    return rig, meshes


def facts(path):
    raw = open(path, "rb").read()
    size = struct.unpack_from("<I", raw, 12)[0]
    doc = json.loads(raw[20:20 + size])
    count = lambda m: sum(doc["accessors"][p["indices"]]["count"] // 3 for p in m["primitives"])
    pictures = []
    for image in doc.get("images", []):
        view = doc["bufferViews"][image["bufferView"]]
        at = 28 + size + view.get("byteOffset", 0)
        pictures.append((image["name"], struct.unpack(">II", raw[at + 16:at + 24]) if raw[at:at + 4] == b"\x89PNG" else image["mimeType"]))
    return {"bones": [doc["nodes"][j]["name"] for j in doc["skins"][0]["joints"]],
            "parents": {doc["nodes"][c]["name"]: n["name"] for n in doc["nodes"] for c in n.get("children", []) if "mesh" not in doc["nodes"][c]},
            "shapes": [m["extras"]["targetNames"] for m in doc["meshes"] if "targetNames" in m.get("extras", {})],
            "triangles": {m["name"]: count(m) for m in doc["meshes"]}, "pictures": pictures, "size": len(raw)}


def compare():
    hers = facts(os.path.join(MODELS, "jo.glb"))
    nells = facts(os.path.join(CAST, "nell_rebuilt", "nell.glb"))
    print("== same bones, same order:", hers["bones"] == nells["bones"], len(hers["bones"]))
    print("== same parents:", hers["parents"] == nells["parents"])
    print("== same shapes, same order:", hers["shapes"] == nells["shapes"], hers["shapes"])
    for who, folder, names in (("Jo", MODELS, ("jo", "apron", "trousers", "shoes")), ("Nell", os.path.join(CAST, "nell_rebuilt"), ("nell", "cardigan", "trousers", "boots"))):
        total = 0
        for name in names:
            f = facts(os.path.join(folder, name + ".glb"))
            total += sum(f["triangles"].values())
            print("==", who, name, f["triangles"], f["pictures"], "%.1f MB" % (f["size"] / 1e6), "bones match" if f["bones"] == nells["bones"] else "BONES DIFFER")
        print("==", who, "triangles in all", total)


# ---------------------------------------------------------------- poses
def clip(path, name=None):
    """A shared clip's skeleton, playing."""
    before = set(bpy.data.objects)
    acts = set(bpy.data.actions)
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    rig = next(o for o in new if o.type == "ARMATURE")
    for o in new:
        o.hide_render = True
    made = [a for a in bpy.data.actions if a not in acts]
    print("== clips in", os.path.basename(path), [a.name for a in made][:40])
    pick = next((a for a in made if name and a.name.startswith(name)), made[0])
    rig.animation_data_create()
    for track in list(rig.animation_data.nla_tracks):
        rig.animation_data.nla_tracks.remove(track)
    rig.animation_data.action = pick
    if hasattr(rig.animation_data, "action_slot") and pick.slots:
        rig.animation_data.action_slot = pick.slots[0]
    return rig, pick.frame_range


CHILD = {"Hips": "Spine02", "Spine02": "Spine01", "Spine01": "Spine", "Spine": "neck", "neck": "Head"}
for s_ in ("Left", "Right"):
    CHILD.update({s_ + "Shoulder": s_ + "Arm", s_ + "Arm": s_ + "ForeArm", s_ + "ForeArm": s_ + "Hand", s_ + "UpLeg": s_ + "Leg", s_ + "Leg": s_ + "Foot", s_ + "Foot": s_ + "ToeBase"})


def follow(rig, lead, frame):
    """Stands rig as the lead stands at a frame: each bone turned as far from its T-pose."""
    bpy.context.scene.frame_set(int(frame), subframe=frame % 1)
    bpy.context.view_layer.update()
    lw = lead.matrix_world.to_quaternion()
    at = lambda arm, bone: arm.data.bones[bone].matrix_local.translation
    world, fits = {}, {}
    for bone in rig.pose.bones:
        name, parent = bone.name, bone.parent
        rest = bone.bone.matrix_local
        base = world[parent.name] @ parent.bone.matrix_local.inverted() @ rest if parent else rest.copy()
        if name in lead.data.bones and not name.endswith("Eye"):
            src = lw @ lead.data.bones[name].matrix_local.to_quaternion()
            now = lw @ lead.pose.bones[name].matrix.to_quaternion()
            turn = now @ src.inverted()
            fit = Matrix.Identity(3).to_quaternion()
            if name in CHILD and CHILD[name] in lead.data.bones and not name.endswith("Foot"):
                mine = at(rig, CHILD[name]) - at(rig, name)
                theirs = lw @ (at(lead, CHILD[name]) - at(lead, name))
                if name.endswith(("Arm", "Leg")):
                    fit = mine.rotation_difference(theirs)
            elif name.endswith("Hand"):
                fit = fits[parent.name]
            fits[name] = fit
            spin = turn @ fit @ rest.to_quaternion()
            base = Matrix.LocRotScale(base.translation, spin, None)
        if parent is None:
            scale = rest.translation.z / (lead.matrix_world @ lead.data.bones[name].matrix_local).translation.z
            moved = (lead.matrix_world @ lead.pose.bones[name].matrix).translation - (lead.matrix_world @ lead.data.bones[name].matrix_local).translation
            base.translation = rest.translation + Vector((0, 0, moved.z)) * scale
        world[name] = base
        here = parent.bone.matrix_local.inverted() @ rest if parent else rest
        bone.matrix_basis = here.inverted() @ ((world[parent.name].inverted() if parent else Matrix()) @ base)
    bpy.context.view_layer.update()


def spin(rig, name, x=0, y=0, z=0):
    """Turns a bone about the world's own lines, on top of how it is."""
    bone = rig.pose.bones[name]
    turn = Matrix.Rotation(math.radians(z), 4, "Z") @ Matrix.Rotation(math.radians(y), 4, "Y") @ Matrix.Rotation(math.radians(x), 4, "X")
    at = Matrix.Translation(bone.matrix.translation)
    bone.matrix = at @ turn @ at.inverted() @ bone.matrix
    bpy.context.view_layer.update()


def stand(rig):
    for bone in rig.pose.bones:
        bone.matrix_basis.identity()
    bpy.context.view_layer.update()


def picture(name, *how, **more):
    shoot(os.path.join(PICTURES, name + ".png"), *how, **more)


def main():
    os.makedirs(PICTURES, exist_ok=True)
    compare()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    rig, meshes = dressed(MODELS, "jo.glb", ("apron.glb", "trousers.glb", "shoes.glb"))
    studio()
    face = next(o for o in meshes if o.data.shape_keys)
    keys = face.data.shape_keys.key_blocks
    if "turn" in WANT:
        for t in (0, 35, 90, 180):
            picture("turn_%d" % t, (0, 0, 0.86), 1.78, t, 3, (900, 900))
            picture("head_%d" % t, (0, -0.01, 1.53), 0.42, t, 0, (640, 720))
    if "faces" in WANT:
        for k in keys:
            for other in keys[1:]:
                other.value = float(other.name == k.name)
            picture("face_" + k.name, (0, -0.02, 1.513), 0.33, 14, 0, (480, 540))
        for other in keys[1:]:
            other.value = 0
    if "close" in WANT:
        picture("close_shoulder", (0.03, 0, 1.32), 0.46, 35, 25, (900, 700))
        picture("close_waist", (0.03, 0, 0.95), 0.50, 25, 10, (900, 700))
        picture("close_back", (0, 0, 1.10), 0.70, 165, 10, (900, 900))
        picture("close_feet", (0.02, 0, 0.13), 0.50, 40, 20, (900, 600))
        picture("close_heels", (0.02, 0, 0.13), 0.50, 130, 20, (900, 600))
    if "hands" in WANT:
        for lift, name in ((70, "top"), (-60, "palm")):
            picture("hand_" + name, (0.725, 0, 1.26), 0.30, 10, lift, (720, 480))
        for part in ("Index", "Middle", "Ring", "Little"):
            for joint, a in (("Proximal", 55), ("Intermediate", 60), ("Distal", 35)):
                spin(rig, "Left" + part + joint, y=a)
        spin(rig, "LeftThumbProximal", z=-20, y=15)
        picture("hand_fist", (0.70, 0, 1.25), 0.26, -40, 15, (720, 480))
        stand(rig)
    if "poses" in WANT:
        meshy = os.path.join(ART, "meshy")
        for name, path, take, at in (("idle", "kid_anims/meshy_moves.glb", "Long_Breathe_and_Look_Around", (0.1, 0.5)), ("walk", "kid_anims/meshy_walk.glb", None, (0.0, 0.25, 0.5, 0.75)),
                                     ("talk", "gardener/anim/animation_glb.glb", "Talk_with_Right_Hand_Open", (0.4,)), ("raise", "gardener/anim/animation_glb.glb", "Talk_with_Left_Hand_Raised", (0.45,))):
            lead, (first, last) = clip(os.path.join(meshy, path), take)
            for k, share in enumerate(at):
                follow(rig, lead, first + (last - first) * share)
                for t in (30, 90) if name == "walk" else (25, 180):
                    picture("pose_%s_%d_%d" % (name, k, t), (0, 0, 0.86), 1.78, t, 3, (640, 640))
            stand(rig)
        # Both arms straight up: harder than any clip she has.
        for side, s in (("Left", 1), ("Right", -1)):
            spin(rig, side + "Shoulder", y=-s * 14)
            spin(rig, side + "Arm", y=-s * 58)
        picture("pose_up_0", (0, 0, 1.02), 2.05, 20, 3, (640, 640))
        picture("pose_up_1", (0, 0, 1.02), 2.05, 170, 3, (640, 640))
        stand(rig)
    if "beside" in WANT:
        nell, _ = dressed(os.path.join(CAST, "nell_rebuilt"), "nell.glb", ("cardigan.glb", "trousers.glb", "boots.glb"), HIDDEN - {"Spine02", "Spine01", "Spine", "LeftShoulder", "RightShoulder"}, ((-0.32, 0.32), (0.5, 1.15)))
        tess, _ = bring(os.path.join(CAST, "tess", "source_face", "model.glb"))
        dot, _ = bring(os.path.join(CAST, "dot", "source_fingers", "model.glb"))
        lead, (first, last) = clip(os.path.join(ART, "meshy", "kid_anims", "meshy_moves.glb"), "Long_Breathe_and_Look_Around")
        for who, x in ((nell, -0.85), (rig, 0.0), (tess, 0.90), (dot, 1.65)):
            follow(who, lead, first + (last - first) * 0.1)
            who.location.x = x
        picture("beside", (0.40, 0, 0.86), 3.4, 0, 2, (1650, 900))
        picture("beside_faces", (0.40, 0, 1.30), 3.1, 0, 0, (2200, 640))


main()
