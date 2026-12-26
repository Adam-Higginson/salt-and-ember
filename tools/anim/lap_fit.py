"""Writes into a twin's sitting clips the arms and hands lap_solve.py found for them (#1068).

tools/anim/lap_build.py does all of this for one twin. The steps:

    1. Each twin's clips as the game plays them, on their own skin:
       godot_console.exe --headless --path . res://tools/anim/skin_dump.tscn -- \
           res://data/characters/cast/twin_boy.tres DUMP \
           Bench_Sit_Thigh,Bench_Breath_Thigh,Arrive_Sit_Thigh,Bench_Nudge_Thigh,Bench_Nudged_Thigh,Bench_Rest_Left_Thigh,Bench_Rest_Right_Thigh,Sitting_Exit
    2. Where the hands go:   py tools/anim/lap_solve.py DUMP SOLVED.npz
    3. Into the clips:       blender -b --python tools/anim/lap_fit.py -- \
           assets/third_party/characters/twin_boy/clips/approved SOLVED.npz OUT_FOLDER
    4. python tools/character/clip.py add twin_boy Bench_Nudge_Lap OUT_FOLDER/Bench_Nudge_Lap.glb --kind=ual
       (--kind=meshy_fingers for the ones made on a twin's own bones: Breath, Arrive_Sit, Sitting_Exit)

X_Thigh is written as X_Lap, and Sitting_Exit as Sitting_Exit_Lap. Only the arms' and fingers'
turns differ from the clip it came from: the body, the back, the head and the timing are its own.
It is done once for each twin, because it is their own trousers their hands lie on.
"""

import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bench_clips  # noqa: E402

CLIPS = ("Bench_Sit_Thigh", "Bench_Breath_Thigh", "Arrive_Sit_Thigh", "Bench_Nudge_Thigh",
         "Bench_Nudged_Thigh", "Bench_Rest_Left_Thigh", "Bench_Rest_Right_Thigh", "Sitting_Exit")
FINGERS = {"Index": "index", "Middle": "middle", "Ring": "ring", "Little": "pinky", "Thumb": "thumb"}
JOINTS = ("Proximal", "Intermediate", "Distal")
THUMB_JOINTS = ("Metacarpal", "Proximal", "Distal")


def names(library):
    """The game's arm and finger bones, as this file's skeleton calls them."""
    out = {}
    for side, short in (("Left", "l"), ("Right", "r")):
        for game, ual, own in (("UpperArm", "upperarm", "Arm"), ("LowerArm", "lowerarm", "ForeArm"),
                               ("Hand", "hand", "Hand")):
            out[side + game] = "%s_%s" % (ual, short) if library else side + own
        for finger, ual in FINGERS.items():
            joints = THUMB_JOINTS if finger == "Thumb" else JOINTS
            for i, joint in enumerate(joints):
                out[side + finger + joint] = "%s_%02d_%s" % (ual, i + 1, short) if library \
                    else side + finger + joint
    out.update({"Hips": "pelvis", "Neck": "neck_01", "LeftUpperArm": "upperarm_l",
                "RightUpperArm": "upperarm_r"} if library else
               {"Hips": "Hips", "Neck": "neck", "LeftUpperArm": "LeftArm", "RightUpperArm": "RightArm"})
    return out


def body_frame(hips, neck, left, right):
    x = left - right
    x.normalize()
    y = neck - hips
    y = (y - x * y.dot(x)).normalized()
    return np.array([x, y, x.cross(y)]).T


def fit(source, solved, clip, out):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = bench_clips.FPS
    bpy.ops.import_scene.gltf(filepath=source)
    rig = next(o for o in scene.objects if o.type == "ARMATURE")
    action = rig.animation_data.action if rig.animation_data and rig.animation_data.action \
        else bpy.data.actions[0]
    rig.animation_data_create()
    for track in list(rig.animation_data.nla_tracks):
        rig.animation_data.nla_tracks.remove(track)
    rig.animation_data.action = action
    first, last = (int(round(f)) for f in action.frame_range)
    bones = rig.data.bones
    order = sorted((b.name for b in bones), key=lambda n: len(bones[n].parent_recursive))
    called = names("pelvis" in bones)
    missing = [n for n in called.values() if n not in bones]
    if missing:
        raise SystemExit("%s has no bones called %s" % (source, ", ".join(missing)))
    pose = solved[clip + "|pose"]
    if len(pose) != last - first + 1:
        raise SystemExit("%s has %d frames and was solved for %d: dump it again"
                         % (clip, last - first + 1, len(pose)))
    turns = {called[key.split("|")[1]]: solved[key] for key in solved.files
             if key.startswith(clip + "|") and not key.endswith("|pose")}
    # The game's axes against this file's, from where the trunk stands in each as the clip starts.
    scene.frame_set(first)
    world = rig.matrix_world
    mine = body_frame(*(world @ rig.pose.bones[called[n]].head
                        for n in ("Hips", "Neck", "LeftUpperArm", "RightUpperArm")))
    index = {n: i for i, n in enumerate(str(b) for b in solved["bones"])}
    theirs = body_frame(*(Vector(pose[0][index[n]][:, 3])
                          for n in ("Hips", "Neck", "LeftUpperArm", "RightUpperArm")))
    axes = mine @ theirs.T
    u, _, vt = np.linalg.svd(axes)
    axes = u @ vt
    in_rig = np.array(world.to_quaternion().to_matrix())
    frames = []
    for frame in range(first, last + 1):
        scene.frame_set(frame)
        base = {n: rig.pose.bones[n].matrix.copy() for n in order}
        now = {}
        for n in order:
            parent = bones[n].parent
            now[n] = base[n].copy() if parent is None \
                else now[parent.name] @ base[parent.name].inverted() @ base[n]
            if n in turns:
                turn = in_rig.T @ axes @ turns[n][frame - first] @ axes.T @ in_rig
                place, _, size = now[n].decompose()
                facing = Matrix(turn.tolist()).to_quaternion() @ base[n].to_quaternion()
                now[n] = Matrix.LocRotScale(place, facing, size)
        frames.append(now)
    name = (clip[:-len("_Thigh")] if clip.endswith("_Thigh") else clip) + "_Lap"
    bench_clips.write(rig, order, frames, name, out)


def main():
    words = sys.argv[sys.argv.index("--") + 1:]
    folder, said, out = os.path.abspath(words[0]), os.path.abspath(words[1]), os.path.abspath(words[2])
    os.makedirs(out, exist_ok=True)
    solved = np.load(said)
    for clip in words[3:] or CLIPS:
        fit(os.path.join(folder, clip + ".glb"), solved, clip, out)


if __name__ == "__main__":
    main()
