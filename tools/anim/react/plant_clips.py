"""Keeps one person's feet on the ground in the startles (#949), which everybody shares.

    godot_console.exe --headless --path . res://tools/anim/sample_poses.tscn -- CAST.tres POSES.json React_Duck ...
    blender -b --factory-startup --python tools/anim/react/plant_clips.py -- POSES.json STYLE OUT_FOLDER
        React_Duck=res://.../reactions/old/React_Duck.glb ...

A shared clip bends everybody's legs by the same angles. On a body whose thighs and shins are other lengths
the hips and the feet then disagree, and the feet hang in the air: Bea's were 8 cm up for a whole second. This
takes the shared clip and what that one person really plays (POSES.json), and turns only the legs,
so each foot stays where it stood or steps where react_clips.py says. The rest is untouched, but for a wrist
that bends further than a wrist does and an arm that twitches as the clip ends (`arms`).

A step here goes up, across and down again: in the shared clips a foot was still crossing as it landed.
"""

import json
import math
import os
import sys

import bpy
from mathutils import Quaternion, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.dirname(HERE))
import react_clips as R  # noqa: E402
from opening_clips import ease  # noqa: E402

# Godot's skeleton (up is Y, ahead is Z) to the library rig (up is Z, ahead is -Y).
STAND = Quaternion((1, 0, 0), math.radians(90))
LEGS = {side: (side + "UpperLeg", side + "LowerLeg", side + "Foot", side + "Toes", end)
        for side, end in (("Left", "_l"), ("Right", "_r"))}
# The longest a step takes to go up, and to come down, in seconds; the keys leave some twice that.
QUICK = .24
# How straight a leg gets, of its whole length.
STRAIGHT = .998
# The sharpest an ankle folds, in degrees between the shin and the foot, before the heel comes up; and how far it does.
FOLDS, HEEL = 74, 40
ARMS = {side: (side + "UpperArm", side + "LowerArm", side + "Hand") for side in ("Left", "Right")}
# Where a wrist starts to stiffen, and the most it ever bends, in degrees.
STIFFENS, WRIST = 58, 70
# The end of a clip is smoothed over this many seconds, each frame with those within SMOOTH frames of it.
SETTLES, SMOOTH = .4, 4
# What a file made on other bones calls the library's: {"pelvis": "Hips"}. It is written out under its own names.
CALLED = {}


def steps(track, side):
    """The times a foot leaves, is highest and lands, how high, and how far back it was and is."""
    back, up, out = side + "_dy", side + "_dz", []
    for (t0, a), (t1, b), (t2, c) in zip(track, track[1:], track[2:]):
        if b[up] > 0 and a[up] == 0 and c[up] == 0:
            out.append((max(t0, t1 - QUICK), t1, min(t2, t1 + QUICK), b[up], a[back], c[back]))
    return out


def foot_at(track, side, time):
    """How far back a foot is, and how far up."""
    back = track[0][1][side + "_dy"]
    for leaves, top, lands, high, was, now in steps(track, side):
        if time >= lands:
            back = now
        elif time > leaves:
            # Highest at its key, whatever the two halves take.
            u = .5 * (time - leaves) / (top - leaves) if time < top else .5 + .5 * (time - top) / (lands - top)
            across = ease(min(max((u - .2) / .6, 0), 1))
            return was + (now - was) * across, high * ease(1 - abs(2 * u - 1)) ** .7
    return back, 0.0


def bent(hip, knee, ankle, goal):
    """Where the knee and the ankle go for the ankle to be at `goal`, and how far short it falls."""
    a, b, line = (knee - hip).length, (ankle - knee).length, goal - hip
    far = min(line.length, (a + b) * STRAIGHT)
    way = line.normalized()
    out = knee - (hip + ankle) / 2
    out = out if out.length > .005 else Vector((0, 0, 1))
    out = (out - way * out.dot(way)).normalized()
    along = (a * a - b * b + far * far) / (2 * far)
    return hip + way * along + out * math.sqrt(max(a * a - along * along, 0)), hip + way * far, line.length - far


def planted(pose, start, away):
    """The turn each thigh, shin and foot needs, and how far short a foot falls."""
    turns, short = {}, 0.0
    for side, (thigh, shin, foot, toes, _) in LEGS.items():
        hip, knee, ankle = (Vector(pose[n][:3]) for n in (thigh, shin, foot))
        goal, sole = Vector(start[foot][:3]) + away[side], Vector(pose[toes][:3]) - ankle
        # The heel comes up about the ball of the foot, no further than the ankle needs.
        across = Vector((0, 1, 0)).cross(sole).normalized()
        low, high = 0.0, float(HEEL)
        for go in range(14):
            tried = 0.0 if go == 0 else (low + high) / 2
            tip = Quaternion(across, math.radians(tried))
            joint, end, missed = bent(hip, knee, ankle, goal + sole - tip @ sole)
            if math.degrees((joint - end).angle(tip @ sole)) < FOLDS:
                low = tried
            elif go == 0:
                break
            else:
                high = tried
        turns[thigh] = (knee - hip).rotation_difference(joint - hip)
        turns[shin] = (ankle - knee).rotation_difference(end - joint)
        turns[foot] = tip
        short = max(short, missed)
    return turns, short


def local(pose, joint, above):
    return Quaternion(pose[above][3:]).normalized().inverted() @ Quaternion(pose[joint][3:]).normalized()


def arms(frames, at):
    """The turn each arm joint needs in its own frame."""
    pose, last, turns = frames[at], len(frames) - 1, {}
    much = ease(min(max((at - (last - SETTLES * R.FPS)) / 4, 0), 1))
    for side, chain in ARMS.items():
        world = Quaternion(pose[side + "Shoulder"][3:]).normalized()
        for joint, above in zip(chain, (side + "Shoulder",) + chain):
            was = local(pose, joint, above)
            total = Quaternion((0, 0, 0, 0))
            # Fewer neighbours near the end, so the last frame stays the one it was.
            reach = min(SMOOTH, last - at)
            for step in range(-reach, reach + 1):
                near = local(frames[max(at + step, 0)], joint, above)
                total += (near if near.dot(was) >= 0 else -near) * (reach + 1 - abs(step))
            now = was.slerp(total.normalized(), much)
            # Some hands are one piece, with no knuckle to measure the bend by.
            if joint.endswith("Hand") and side + "MiddleProximal" in pose:
                along = Vector(pose[joint][:3]) - Vector(pose[above][:3])
                along = world @ (Quaternion(pose[above][3:]).normalized().inverted() @ along)
                palm = Vector(pose[side + "MiddleProximal"][:3]) - Vector(pose[joint][:3])
                palm = world @ now @ (Quaternion(pose[joint][3:]).normalized().inverted() @ palm)
                bend = math.degrees(along.angle(palm))
                if bend > STIFFENS:
                    kept = STIFFENS + (WRIST - STIFFENS) * math.tanh((bend - STIFFENS) / (WRIST - STIFFENS))
                    back = Quaternion(palm.cross(along).normalized(), math.radians(bend - kept))
                    now = world.inverted() @ back @ world @ now
            turns[joint] = was.inverted() @ now
            world = world @ now
    return turns


def plant(said, clip, style, source, out):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = R.FPS
    bpy.ops.import_scene.gltf(filepath=source)
    rig = next(o for o in scene.objects if o.type == "ARMATURE")
    action = bpy.data.actions[0]  # the one in the file, whose name the import settings know
    for track in list(rig.animation_data.nla_tracks):
        rig.animation_data.nla_tracks.remove(track)
    rig.animation_data.action = action
    for name, theirs in CALLED.items():
        rig.data.bones[theirs].name = name
    bones, frames = rig.data.bones, said["clips"][clip]
    size = said["bones"]["Hips"]["rest"][1] / bones["pelvis"].head_local.z
    track, start = R.tracks(R.CLIPS[clip](style))["feet"], frames[0]
    last, worst = int(round(action.frame_range[1])), (0.0, 0)
    turn_of = {n: Quaternion(b["rest"][3:]).normalized() for n, b in said["bones"].items()}
    new = []
    for frame in range(last + 1):
        scene.frame_set(frame)
        away = {}
        for side in LEGS:
            back, up = foot_at(track, side[0].lower(), frame / R.FPS)
            away[side] = Vector((0, up, -back)) * size
        pose = frames[min(frame, len(frames) - 1)]
        turns, short = planted(pose, start, away)
        worst = max(worst, (short, frame))
        for *joints, end in LEGS.values():
            # The game sits every joint of a clip on each person's own stance, so a turn carries over to
            # the library's rig only in the joint's own frame.
            above, was_above = Quaternion(), Quaternion()
            for joint, name in zip(joints, ("thigh", "calf", "foot", "ball")):
                was = Quaternion(pose[joint][3:]).normalized()
                now = turns.get(joint, Quaternion()) @ was
                more = (was_above.inverted() @ was).inverted() @ (above.inverted() @ now)
                axes = bones[name + end].matrix_local.to_quaternion().inverted() @ STAND @ turn_of[joint]
                bone = rig.pose.bones[name + end]
                new.append((name + end, frame, bone.matrix_basis.to_quaternion() @ (axes @ more @ axes.inverted())))
                above, was_above = now, was
        for joint, more in arms(frames, min(frame, len(frames) - 1)).items():
            name = {"UpperArm": "upperarm", "LowerArm": "lowerarm", "Hand": "hand"}[joint.replace("Left", "").replace("Right", "")]
            name += "_l" if joint.startswith("Left") else "_r"
            axes = bones[name].matrix_local.to_quaternion().inverted() @ STAND @ turn_of[joint]
            new.append((name, frame, rig.pose.bones[name].matrix_basis.to_quaternion() @ (axes @ more @ axes.inverted())))
    before = {}
    for name, frame, turn in new:
        if name in before and before[name].dot(turn) < 0:
            turn.negate()
        before[name] = turn
        rig.pose.bones[name].rotation_mode = "QUATERNION"
        rig.pose.bones[name].rotation_quaternion = turn
        rig.pose.bones[name].keyframe_insert("rotation_quaternion", frame=frame)
    for name, theirs in CALLED.items():
        rig.data.bones[name].name = theirs
    scene.frame_start, scene.frame_end = 0, last
    bpy.ops.export_scene.gltf(filepath=os.path.join(out, clip + ".glb"), export_format="GLB", export_animations=True,
                              export_frame_range=True, export_force_sampling=True,
                              export_animation_mode="ACTIVE_ACTIONS", export_yup=True)
    print("PLANTED %s %s, short by %.1f cm at frame %d" % (clip, style, worst[0] * 100, worst[1]))


def main():
    said, style, out, *clips = sys.argv[sys.argv.index("--") + 1:]
    with open(said, encoding="utf-8") as handle:
        said = json.load(handle)
    os.makedirs(out, exist_ok=True)
    for clip, source in (c.split("=", 1) for c in clips):
        plant(said, clip, style, os.path.abspath(source.replace("res://", "")), os.path.abspath(out))


if __name__ == "__main__":
    main()
