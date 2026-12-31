"""Fits the seated clips to one grown-up, so their feet stay put (#1154).

    godot_console.exe --headless --path . res://tools/anim/sample_poses.tscn -- TRIAL.tres POSES.json \\
        Idle Sitting_Enter Sitting_Idle Sitting_Talking Sitting_Exit
    blender -b --factory-startup --python tools/anim/seat_clips.py -- POSES.json OUT_FOLDER \\
        Sitting_Enter=res://assets/third_party/characters/twin_boy/clips/approved/Sitting_Enter.glb ...

TRIAL.tres is the person's cast file playing the shared clips as they are (`seated_feet` left at 0). The
shared clips were made on a child, and on longer legs the feet slid 13 cm and then hung off the floor.
Here both feet stay where that person's own Idle stands, from the first moment of sitting down to the last
of getting up, and only the legs turn to allow it (react/plant_clips.py does the work). The arms are
steadied in the two clips that move them quickly. The clips also held the head quite still and bowed over the
lap: here it comes up as they sit, and at the table looks about and nods, each person in their own time.
The feet belong under the person's standing mark, so
the seat is behind the mark: `hips` in the output says how far, for placing the stool.
"""

import json
import math
import os
import sys

import bpy
from mathutils import Quaternion, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "react"))
import plant_clips as P  # noqa: E402
from plant_clips import ease  # noqa: E402

STILL = {"feet": [(0.0, dict.fromkeys(P.R.FEET, 0.0)), (99.0, dict.fromkeys(P.R.FEET, 0.0))]}
# The twins' clips are on Meshy's bones.
P.CALLED = {"pelvis": "Hips"}
for side, end in (("Left", "_l"), ("Right", "_r")):
    P.CALLED.update({name + end: side + theirs for name, theirs in (
        ("thigh", "UpLeg"), ("calf", "Leg"), ("foot", "Foot"), ("ball", "ToeBase"),
        ("upperarm", "Arm"), ("lowerarm", "ForeArm"), ("hand", "Hand"))})
# Those that go round, whose ends must stay as they are to meet.
ROUND = ("Sitting_Idle", "Sitting_Talking")
# How far below level somebody at a table looks, in degrees, and how the lift is shared out.
GAZE, SHARES = -7, {"Spine": .15, "neck": .35, "Head": .5}


def bowed(said, clip, at):
    """How far above level the face points, in degrees."""
    rest, now = (Quaternion(q[3:]).normalized()
                 for q in (said["bones"]["Head"]["rest"], said["clips"][clip][at]["Head"]))
    ahead = now @ rest.inverted() @ Vector((0, 0, 1))
    return math.degrees(math.asin(max(-1, min(1, ahead.y))))


def looks(clip, t, length, lift, own):
    """Up, round to their left and over to one side, in degrees."""
    if clip == "Sitting_Enter":
        return lift * ease(min(max((t / length - .35) / .65, 0), 1)), 0, 0
    if clip == "Sitting_Exit":
        return lift * (1 - ease(min(t / (length * .7), 1))), 0, 0
    if clip == "Sitting_Idle":
        return lift, 0, 0
    # Whole turns of the clip, so it goes round.
    u = 2 * math.pi * t / length
    talks = .5 + .5 * math.sin(u + own)
    return (lift + 1.5 * math.sin(2 * u + own) + 2.2 * talks * math.sin(9 * u),
            11 * math.sin(u + own * 2) + 5 * math.sin(3 * u + own), 2.5 * math.sin(2 * u + own * 3))


def enliven(said, clip, path, own):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = P.R.FPS
    bpy.ops.import_scene.gltf(filepath=path)
    rig = next(o for o in scene.objects if o.type == "ARMATURE")
    action = bpy.data.actions[0]
    for track in list(rig.animation_data.nla_tracks):
        rig.animation_data.nla_tracks.remove(track)
    rig.animation_data.action = action
    last, seated = int(round(action.frame_range[1])), 0 if clip == "Sitting_Exit" else -1
    lift, new = GAZE - bowed(said, clip, seated), []
    for frame in range(last + 1):
        scene.frame_set(frame)
        up, round_, over = looks(clip, frame / P.R.FPS, last / P.R.FPS, lift, own)
        for name, share in SHARES.items():
            bone = rig.pose.bones[name]
            here = bone.matrix.to_quaternion()
            # They face -Y here, up is Z.
            more = (Quaternion((0, 0, 1), math.radians(round_ * share))
                    @ Quaternion((1, 0, 0), math.radians(-up * share))
                    @ Quaternion((0, 1, 0), math.radians(over * share)))
            new.append((bone, frame, bone.matrix_basis.to_quaternion() @ here.inverted() @ more @ here))
    before = {}
    for bone, frame, turn in new:
        if bone.name in before and before[bone.name].dot(turn) < 0:
            turn.negate()
        before[bone.name] = turn
        bone.rotation_mode = "QUATERNION"
        bone.rotation_quaternion = turn
        bone.keyframe_insert("rotation_quaternion", frame=frame)
    scene.frame_start, scene.frame_end = 0, last
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_animations=True, export_frame_range=True,
                              export_force_sampling=True, export_animation_mode="ACTIVE_ACTIONS", export_yup=True)
    print("head lifted %.0f degrees" % lift)


def main():
    said, out, *clips = sys.argv[sys.argv.index("--") + 1:]
    with open(said, encoding="utf-8") as handle:
        said = json.load(handle)
    os.makedirs(out, exist_ok=True)
    own = sum(said["bones"]["Hips"]["rest"]) * 40  # so no two of them nod together
    stands = said["clips"]["Idle"][0]
    legs = P.planted
    P.planted = lambda pose, _start, away: legs(pose, stands, away)
    P.R.tracks = lambda _clip: STILL
    for clip, source in (c.split("=", 1) for c in clips):
        P.R.CLIPS[clip] = lambda _style: None
        P.SETTLES = -1.0 if clip in ROUND else 99.0
        P.plant(said, clip, "seat", os.path.abspath(source.replace("res://", "")), os.path.abspath(out))
        enliven(said, clip, os.path.join(os.path.abspath(out), clip + ".glb"), own)
        middle = [(stands["LeftFoot"][i] + stands["RightFoot"][i]) / 2 for i in range(3)]
        ends = said["clips"][clip][0 if clip == "Sitting_Exit" else -1]["Hips"]
        print("hips %.3f behind the feet, %.3f high" % (middle[2] - ends[2], ends[1]))


if __name__ == "__main__":
    main()
