"""Sets a rigged model's import up for Godot's retargeting (#278).

Godot can share animations between characters whose skeletons differ, if
each file is imported with a bone map: a list saying which of its bones is
which bone of a standard humanoid (SkeletonProfileHumanoid: Hips, Spine,
Chest, LeftUpperArm...). On import Godot then
- renames the bones to the humanoid's names, and the skeleton node to
  GeneralSkeleton (marked unique, so animations find it as %GeneralSkeleton
  wherever it sits),
- turns each bone's rest so it faces the way the humanoid's does (the rest
  fixer's "Overwrite Axis"), and stands the arms out as the humanoid's
  T-pose ("Fix Silhouette"), so a turn of a bone means the same on any
  skeleton, and
- rewrites every animation in the file the same way.
After that, a clip from one file plays on any other file's skeleton.

This writes those settings into the model's .import file (Godot's own
import settings, beside the model in the gitignored art folder). Then run
Godot's import (godot_console.exe --headless --path . --import).

    python tools/meshy/retarget_import.py KIND [--moves-only] FILE.glb [FILE.glb ...]

--moves-only leaves the file's meshes out of the import, for a file used
only for its animations (a copy of a library, a clip made on another
character): its skeleton and clips are all that's kept.

KIND is the skeleton the file has:
- "meshy": a Meshy rig (Hips, Spine02, Spine01, Spine, neck, Head,
  LeftArm, LeftForeArm, LeftUpLeg, LeftLeg, LeftToeBase...), and every
  layer fitted to one (tools/meshy/fit_layer.py keeps the rig's bones);
- "meshy_fingers": the same with finger bones added by
  tools/meshy/add_fingers.py (#290), which names them as the humanoid does,
  so each maps to itself; use it on the _fingers file;
- "ual": Quaternius's Universal Animation Library (root, pelvis, spine_01,
  upperarm_l, thigh_l, ball_l...);
- "motion_bvh": a Meshy text-to-motion clip in swift mode (a BVH, turned to a
  GLB by tools/meshy/motion_to_glb.py): Hips, Spine1, Spine2, Chest, Neck1,
  LeftArm, LeftLeg (the thigh), LeftShin...;
- "motion_smpl": the same in prime mode (an FBX): Pelvis, Spine1..3, L_Collar,
  L_Shoulder, L_Hip, L_Knee...

- "meshy_graft": a "meshy_fingers" rig given a VRoid face and eye bones by
  tools/vroid/graft_head.py;
- "vroid": a VRoid Studio character (a VRM turned to a GLB by
  tools/vroid/vrm_to_glb.py): J_Bip_C_Hips, J_Bip_L_UpperArm, J_Bip_L_Index1...

A file Godot hasn't imported yet has no .import file: import it once first.
"""

import re
import sys

# The humanoid's bone for each of a skeleton's own, by kind. Bones left out
# (Meshy's head_end and headfront, the packs' leaf bones) keep their names.
MAPS = {
    "meshy": {
        "Hips": "Hips",
        "Spine": "Spine02",
        "Chest": "Spine01",
        "UpperChest": "Spine",
        "Neck": "neck",
        "Head": "Head",
        "LeftShoulder": "LeftShoulder",
        "LeftUpperArm": "LeftArm",
        "LeftLowerArm": "LeftForeArm",
        "LeftHand": "LeftHand",
        "RightShoulder": "RightShoulder",
        "RightUpperArm": "RightArm",
        "RightLowerArm": "RightForeArm",
        "RightHand": "RightHand",
        "LeftUpperLeg": "LeftUpLeg",
        "LeftLowerLeg": "LeftLeg",
        "LeftFoot": "LeftFoot",
        "LeftToes": "LeftToeBase",
        "RightUpperLeg": "RightUpLeg",
        "RightLowerLeg": "RightLeg",
        "RightFoot": "RightFoot",
        "RightToes": "RightToeBase",
    },
    "ual": {
        "Root": "root",
        "Hips": "pelvis",
        "Spine": "spine_01",
        "Chest": "spine_02",
        "UpperChest": "spine_03",
        "Neck": "neck_01",
        "Head": "Head",
        "LeftShoulder": "clavicle_l",
        "LeftUpperArm": "upperarm_l",
        "LeftLowerArm": "lowerarm_l",
        "LeftHand": "hand_l",
        "RightShoulder": "clavicle_r",
        "RightUpperArm": "upperarm_r",
        "RightLowerArm": "lowerarm_r",
        "RightHand": "hand_r",
        "LeftUpperLeg": "thigh_l",
        "LeftLowerLeg": "calf_l",
        "LeftFoot": "foot_l",
        "LeftToes": "ball_l",
        "RightUpperLeg": "thigh_r",
        "RightLowerLeg": "calf_r",
        "RightFoot": "foot_r",
        "RightToes": "ball_r",
    },
}
# Meshy's text-to-motion skeletons (#286). Their fingers are left out: the kids have none.
MAPS["motion_bvh"] = {
    "Hips": "Hips",
    "Spine": "Spine1",
    "Chest": "Spine2",
    "UpperChest": "Chest",
    "Neck": "Neck1",
    "Head": "Head",
    "LeftShoulder": "LeftShoulder",
    "LeftUpperArm": "LeftArm",
    "LeftLowerArm": "LeftForeArm",
    "LeftHand": "LeftHand",
    "RightShoulder": "RightShoulder",
    "RightUpperArm": "RightArm",
    "RightLowerArm": "RightForeArm",
    "RightHand": "RightHand",
    "LeftUpperLeg": "LeftLeg",
    "LeftLowerLeg": "LeftShin",
    "LeftFoot": "LeftFoot",
    "LeftToes": "LeftToeBase",
    "RightUpperLeg": "RightLeg",
    "RightLowerLeg": "RightShin",
    "RightFoot": "RightFoot",
    "RightToes": "RightToeBase",
}
MAPS["motion_smpl"] = {
    "Hips": "Pelvis",
    "Spine": "Spine1",
    "Chest": "Spine2",
    "UpperChest": "Spine3",
    "Neck": "Neck",
    "Head": "Head",
    "LeftShoulder": "L_Collar",
    "LeftUpperArm": "L_Shoulder",
    "LeftLowerArm": "L_Elbow",
    "LeftHand": "L_Wrist",
    "RightShoulder": "R_Collar",
    "RightUpperArm": "R_Shoulder",
    "RightLowerArm": "R_Elbow",
    "RightHand": "R_Wrist",
    "LeftUpperLeg": "L_Hip",
    "LeftLowerLeg": "L_Knee",
    "LeftFoot": "L_Ankle",
    "LeftToes": "L_Foot",
    "RightUpperLeg": "R_Hip",
    "RightLowerLeg": "R_Knee",
    "RightFoot": "R_Ankle",
    "RightToes": "R_Foot",
}

# Fingers, for the packs (Meshy rigs have none).
for side, own in (("Left", "l"), ("Right", "r")):
    MAPS["ual"][side + "ThumbMetacarpal"] = "thumb_01_" + own
    MAPS["ual"][side + "ThumbProximal"] = "thumb_02_" + own
    MAPS["ual"][side + "ThumbDistal"] = "thumb_03_" + own
    for finger, theirs in (("Index", "index"), ("Middle", "middle"), ("Ring", "ring"),
                           ("Little", "pinky")):
        MAPS["ual"][side + finger + "Proximal"] = theirs + "_01_" + own
        MAPS["ual"][side + finger + "Intermediate"] = theirs + "_02_" + own
        MAPS["ual"][side + finger + "Distal"] = theirs + "_03_" + own

# Meshy rigs with fingers added: the humanoid's finger names, as they are.
MAPS["meshy_fingers"] = dict(MAPS["meshy"])
for side in ("Left", "Right"):
    for finger in ("Index", "Middle", "Ring", "Little"):
        for part in ("Proximal", "Intermediate", "Distal"):
            MAPS["meshy_fingers"][side + finger + part] = side + finger + part
    for part in ("Metacarpal", "Proximal", "Distal"):
        MAPS["meshy_fingers"][side + "Thumb" + part] = side + "Thumb" + part

# A Meshy rig with a VRoid face on it (tools/vroid/graft_head.py): the eyes
# are on bones of their own, named as the humanoid's.
MAPS["meshy_graft"] = dict(MAPS["meshy_fingers"], LeftEye="LeftEye", RightEye="RightEye")

# A VRoid Studio character: VRM's own bone names.
MAPS["vroid"] = {"Hips": "J_Bip_C_Hips", "Spine": "J_Bip_C_Spine", "Chest": "J_Bip_C_Chest",
                 "UpperChest": "J_Bip_C_UpperChest", "Neck": "J_Bip_C_Neck", "Head": "J_Bip_C_Head"}
for side, own in (("Left", "L"), ("Right", "R")):
    for ours, theirs in (("Eye", "J_Adj_%s_FaceEye"), ("Shoulder", "J_Bip_%s_Shoulder"),
                         ("UpperArm", "J_Bip_%s_UpperArm"), ("LowerArm", "J_Bip_%s_LowerArm"),
                         ("Hand", "J_Bip_%s_Hand"), ("UpperLeg", "J_Bip_%s_UpperLeg"),
                         ("LowerLeg", "J_Bip_%s_LowerLeg"), ("Foot", "J_Bip_%s_Foot"),
                         ("Toes", "J_Bip_%s_ToeBase")):
        MAPS["vroid"][side + ours] = theirs % own
    for part, number in (("Metacarpal", 1), ("Proximal", 2), ("Distal", 3)):
        MAPS["vroid"][side + "Thumb" + part] = "J_Bip_%s_Thumb%d" % (own, number)
    for finger in ("Index", "Middle", "Ring", "Little"):
        for part, number in (("Proximal", 1), ("Intermediate", 2), ("Distal", 3)):
            MAPS["vroid"][side + finger + part] = "J_Bip_%s_%s%d" % (own, finger, number)

# Where the skeleton is in each kind's imported scene.
SKELETON_PATH = "Armature/Skeleton3D"


def bone_map(kind):
    entries = ",".join('"bone_map/%s":&"%s"' % (ours, theirs) for ours, theirs in MAPS[kind].items())
    profile = ('Object(SkeletonProfileHumanoid,"resource_local_to_scene":false,'
               '"resource_name":"","script":null)')
    return ('Object(BoneMap,"resource_local_to_scene":false,"resource_name":"",'
            '"profile":%s,%s,"script":null)' % (profile, entries))


def subresources(kind, extra_nodes):
    node = ('"PATH:%s": {\n"retarget/bone_map": %s,\n'
            '"retarget/rest_fixer/fix_silhouette/enable": true\n}' % (SKELETON_PATH, bone_map(kind)))
    nodes = [node] + extra_nodes
    return '_subresources={\n"nodes": {\n%s\n}\n}' % ",\n".join(nodes)


def mesh_names(path):
    """The names of the glTF's skinned mesh nodes."""
    import json
    import struct
    with open(path, "rb") as f:
        f.read(12)
        length, _ = struct.unpack("<II", f.read(8))
        doc = json.loads(f.read(length))
    return [node["name"] for node in doc.get("nodes", []) if "mesh" in node]


def main():
    kind = sys.argv[1]
    moves_only = "--moves-only" in sys.argv
    for path in [arg for arg in sys.argv[2:] if not arg.startswith("--")]:
        import_path = path + ".import"
        with open(import_path, encoding="utf-8") as f:
            text = f.read()
        extra = []
        if moves_only:
            for name in mesh_names(path):
                extra.append('"PATH:%s/%s": {\n"import/skip_import": true\n}' % (SKELETON_PATH, name))
        replaced = re.sub(r"_subresources=\{.*?\n(?=[a-z_]+/|\Z)", subresources(kind, extra) + "\n",
                          text, flags=re.S)
        if moves_only:
            # No meshes, so no textures to unpack beside it either.
            replaced = re.sub(r"gltf/embedded_image_handling=\d", "gltf/embedded_image_handling=0",
                              replaced)
        if replaced == text:
            raise SystemExit("no _subresources line in " + import_path)
        with open(import_path, "w", encoding="utf-8", newline="\n") as f:
            f.write(replaced)
        print("retarget", kind, "->", import_path)


if __name__ == "__main__":
    main()
