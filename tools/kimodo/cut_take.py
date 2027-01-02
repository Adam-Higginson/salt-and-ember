"""Cuts a Kimodo take (30 fps BVH) to the part wanted, and writes it as a 30 fps GLB.

    blender -b --python cut_take.py -- IN.bvh OUT.glb FIRST LAST [loop]     (frames counted from 0)

Run by `moves.py fit`. With loop, LAST is the frame that matches FIRST: what is left between them
is shared out over the whole round, so it goes round without a jump.
"""
import math
import os
import sys

import bpy
from mathutils import Quaternion, Vector

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "meshy"))
import motion_to_glb  # noqa: E402


def level_feet(arm, scene):
    """Turns each foot down by its bone's own slope at rest: the import takes a foot bone's line for
    level, and Kimodo's slopes down about 21 degrees on a flat foot, so people stood on their heels."""
    world = arm.matrix_world.to_3x3()
    for name in ("LeftFoot", "RightFoot"):
        bone, toe = arm.data.bones[name], arm.data.bones[name.replace("Foot", "ToeBase")]
        along = (world @ (toe.head_local - bone.head_local)).normalized()
        slope = math.asin(-along.z)
        across = along.cross(Vector((0, 0, 1))).normalized()
        local = (world @ bone.matrix_local.to_3x3()).inverted() @ across
        turn = Quaternion(local.normalized(), -slope)
        pose = arm.pose.bones[name]
        seen = []
        for frame in range(scene.frame_start, scene.frame_end + 1):
            scene.frame_set(frame)
            seen.append(pose.matrix_basis.to_quaternion() @ turn)
        pose.rotation_mode = "QUATERNION"
        last = None
        for frame, now in zip(range(scene.frame_start, scene.frame_end + 1), seen):
            if last and last.dot(now) < 0:
                now.negate()
            last = now
            pose.rotation_quaternion = now
            pose.keyframe_insert("rotation_quaternion", frame=frame)
        print("FOOT", name, "turned down", round(math.degrees(slope), 1))


words = sys.argv[sys.argv.index("--") + 1:]
source, target, first, last = words[0], words[1], int(words[2]), int(words[3])
loop = "loop" in words[4:]
arm = motion_to_glb.load_clip(source, "Animation")
scene = bpy.context.scene
level_feet(arm, scene)
bones = arm.pose.bones
start = scene.frame_start
if start + last > scene.frame_end:
    raise SystemExit("the take ends at frame %d" % (scene.frame_end - start))
turns, spots = {b.name: [] for b in bones}, {b.name: [] for b in bones}
for frame in range(first, last + 1):
    scene.frame_set(start + frame)
    for b in bones:
        turns[b.name].append(b.matrix_basis.to_quaternion())
        spots[b.name].append(b.matrix_basis.to_translation())
count = last - first
if loop:
    for name, seen in turns.items():
        if seen[0].dot(seen[-1]) < 0:
            seen[-1].negate()
        off = seen[-1].inverted() @ seen[0]
        turns[name] = [q @ Quaternion().slerp(off, i / count) for i, q in enumerate(seen)]
    # The hips come back to the same height and side; only the way forward is kept.
    for name, seen in spots.items():
        off = seen[0] - seen[-1]
        world = arm.matrix_world.to_3x3() @ arm.data.bones[name].matrix_local.to_3x3()
        ahead = world @ off
        off = world.inverted() @ Vector((ahead.x, 0, ahead.z))
        spots[name] = [p + off * (i / count) for i, p in enumerate(seen)]
arm.animation_data_clear()
for old in list(bpy.data.actions):
    bpy.data.actions.remove(old)
arm.animation_data_create().action = bpy.data.actions.new("Animation")
for b in bones:
    b.rotation_mode = "QUATERNION"
    before = None
    for i, q in enumerate(turns[b.name]):
        if before and before.dot(q) < 0:
            q.negate()
        before = q
        b.rotation_quaternion = q
        b.keyframe_insert("rotation_quaternion", frame=i)
        if b.parent is None or b.name == "Hips":
            b.location = spots[b.name][i]
            b.keyframe_insert("location", frame=i)
scene.frame_start, scene.frame_end = 0, count
scene.render.fps, scene.render.fps_base = 30, 1.0
motion_to_glb.export(target)
print("CUT", source, first, last, "loop" if loop else "", "%.2f s" % (count / 30))
