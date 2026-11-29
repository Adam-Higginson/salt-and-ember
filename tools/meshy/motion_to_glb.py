"""Turns a Meshy text-to-motion clip (FBX or BVH) into a GLB of just the clip (#286).

Godot imports FBX through its own converter and doesn't read BVH at all, so
a motion clip goes through Blender first. This keeps only the skeleton and
its animation (the prime FBX also carries a mesh, which a clip doesn't need),
scaled to metres, in a file named for the clip.

    blender --background --python tools/meshy/motion_to_glb.py -- IN.(fbx|bvh) OUT.glb [--report]

Then, in Godot: import it once (godot_console.exe --headless --path .
--import), run tools/meshy/retarget_import.py motion_smpl --moves-only OUT.glb
(motion_bvh for a BVH), and import again. The clip then plays on either kid (the Animation Lab,
scenes/tools/animation_lab.tscn, finds it in meshy/motion_tests).

--report prints the bones, the clip's length and the hips' height.
"""

import os
import sys

import bpy


def ground_rest(arm, first, last):
    """Lifts a skeleton whose rest pose hangs below the ground to stand on it.

    The prime (SMPL) skeleton's rest has its feet a metre below its origin
    while its clip's hip positions are measured up from the ground, and Godot
    scales the clip by the hips' rest height, so it flies. Everything in the
    rest pose is lifted until the lowest bone is at zero, and the bones
    without a parent are keyed again so each frame's pose is where it was.
    """
    from mathutils import Vector
    world = arm.matrix_world
    low = min(min((world @ b.head_local).z, (world @ b.tail_local).z) for b in arm.data.bones)
    if low > -0.3:
        return
    scene = bpy.context.scene
    roots = [b.name for b in arm.data.bones if b.parent is None]
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="POSE")
    seen = {}
    for frame in range(first, last + 1):
        scene.frame_set(frame)
        for name in roots:
            seen[(name, frame)] = world @ arm.pose.bones[name].matrix
    bpy.ops.object.mode_set(mode="EDIT")
    lift = world.inverted().to_3x3() @ Vector((0.0, 0.0, -low))
    for bone in arm.data.edit_bones:
        bone.head += lift
        bone.tail += lift
    bpy.ops.object.mode_set(mode="POSE")
    for frame in range(first, last + 1):
        scene.frame_set(frame)
        for name in roots:
            pose_bone = arm.pose.bones[name]
            pose_bone.matrix = world.inverted() @ seen[(name, frame)]
            pose_bone.keyframe_insert("location", frame=frame)
            quaternion = pose_bone.rotation_mode == "QUATERNION"
            mode = "rotation_quaternion" if quaternion else "rotation_euler"
            pose_bone.keyframe_insert(mode, frame=frame)
    bpy.ops.object.mode_set(mode="OBJECT")


def load_clip(source, name):
    """Loads a motion clip's skeleton and its longest take, grounded, as `name`.

    Returns the armature (named Armature) with the clip as its action, and
    the scene's frame range set to the clip's. Used by main() and by
    tools/anim/prep_rowing_clip.py.
    """
    bpy.ops.wm.read_factory_settings(use_empty=True)
    if source.lower().endswith(".bvh"):
        # BVH is in centimetres, Y up.
        bpy.ops.import_anim.bvh(filepath=source, global_scale=0.01, axis_forward="-Z", axis_up="Y",
                                rotate_mode="NATIVE", update_scene_fps=False,
                                update_scene_duration=True)
    else:
        bpy.ops.import_scene.fbx(filepath=source, automatic_bone_orientation=False)
    # Only the skeleton and its clip are kept.
    for obj in list(bpy.data.objects):
        if obj.type not in ("ARMATURE", "EMPTY"):
            bpy.data.objects.remove(obj, do_unlink=True)
    armatures = [obj for obj in bpy.data.objects if obj.type == "ARMATURE"]
    if not armatures:
        raise SystemExit("no skeleton in " + source)
    clips = list(bpy.data.actions)
    if not clips:
        raise SystemExit("no animation in " + source)
    # The longest clip is the take; the glTF exporter names a clip for its action.
    clip = max(clips, key=lambda action: action.frame_range[1] - action.frame_range[0])
    for other in clips:
        if other is not clip:
            bpy.data.actions.remove(other)
    clip.name = name
    for arm in armatures:
        # Where retarget_import.py looks for the skeleton (Armature/Skeleton3D).
        arm.name = "Armature"
        arm.animation_data_create()
        arm.animation_data.action = clip
    scene = bpy.context.scene
    scene.frame_start = int(clip.frame_range[0])
    scene.frame_end = int(clip.frame_range[1])
    for arm in armatures:
        ground_rest(arm, scene.frame_start, scene.frame_end)
    return armatures[0]


def export(target):
    """Writes the scene's skeleton and its action to a GLB, from the scene's first frame."""
    bpy.ops.export_scene.gltf(filepath=target, export_format="GLB", export_animations=True,
                              export_animation_mode="ACTIVE_ACTIONS", export_yup=True,
                              export_apply=False, use_selection=False)
    print("wrote", target)


def main():
    args = sys.argv[sys.argv.index("--") + 1:]
    source, target = args[0], args[1]
    stem = os.path.splitext(os.path.basename(target))[0]
    arm = load_clip(source, stem)
    if "--report" in args:
        scene = bpy.context.scene
        print("BONES", [bone.name for bone in arm.data.bones])
        print("FRAMES", scene.frame_start, scene.frame_end, "FPS", scene.render.fps)
    export(target)


if __name__ == "__main__":
    main()
