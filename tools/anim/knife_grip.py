"""Closes a twin's right hand round the knife's handle in Knife_Take, by the method of
ring_grip.py.

    blender -b --factory-startup --python tools/anim/knife_grip.py -- MODEL.glb CLIP.glb OUT.glb [PICTURE]

Run it on what knife_clips.py made. MODEL.glb is the twin's approved model, whose skin
says where each finger meets the handle. The fingers close between CLOSES and SHUT
seconds, when KnifeGift moves the knife into this hand, and stay closed. KnifeGift
closes the fingers on the handle itself over the clip (#989), so the keys made here
only shape the hand for a moment either side.
"""

import os
import sys

import bpy
from mathutils import Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ring_grip as R  # noqa: E402

# Half the handle's thickness in the game, in metres, and where it lies past the middle knuckle.
R.ROUND = 0.0105
R.ALONG = 0.004
# Seconds into the clip.
CLOSES, SHUT = 0.20, 0.45
FPS = 30
BONES = ["Right" + finger + joint for finger in R.FINGERS for joint in R.H.JOINTS] \
        + ["RightThumb" + joint for joint in R.H.THUMB]


def load(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = FPS
    bpy.ops.import_scene.gltf(filepath=path)
    return next(thing for thing in bpy.data.objects if thing.type == "ARMATURE")


def grip(model, picture):
    """Each finger bone's own turn with the hand closed round the handle."""
    rig = load(model)
    rig.animation_data_clear()
    bpy.context.view_layer.update()
    at_rest = {bone.name: (bone.matrix_basis.to_quaternion(), bone.matrix.to_quaternion())
               for bone in rig.pose.bones}
    hand = R.Hand(rig, "Right")
    firm = hand.shapes()[1]
    rig.animation_data_create()
    rig.animation_data.action = bpy.data.actions.new("Knife_Grip")
    R.key(hand, [firm], at_rest)
    turns = {name: rig.pose.bones[name].rotation_quaternion.copy() for name in BONES}
    held = hand.frame.inverted() @ hand.place
    print("HELD along %.4f across %.4f out %.4f" % tuple(held.translation))
    if picture:
        show(hand, picture)
    return turns


def show(hand, path):
    """The closed hand from four sides, the handle in it, to judge by eye."""
    bpy.ops.mesh.primitive_cylinder_add(radius=R.ROUND, depth=0.11)
    bar = bpy.context.object
    bar.name = "Bar"
    bar.matrix_world = hand.place @ Matrix.Rotation(1.5707963, 4, "Y")
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "OBJECT"
    scene.display.shading.show_cavity = True
    scene.render.resolution_x = scene.render.resolution_y = 420
    camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    bpy.context.collection.objects.link(camera)
    camera.data.lens, camera.data.clip_start = 70, 0.01
    scene.camera = camera
    for thing in bpy.data.objects:
        if thing.type == "MESH":
            thing.color = (0.35, 0.45, 0.6, 1) if thing is bar else (0.95, 0.68, 0.5, 1)
    basis = hand.place.to_3x3()
    for view, way in enumerate(((1, 0.05, 0.05), (-1, 0.05, 0.05), (0.2, 0.2, 1), (0.2, -0.3, -1))):
        way = (basis @ R.Vector(way)).normalized()
        camera.location = hand.place.translation + way * 0.45
        up = basis @ R.Vector((0, 1, 0))
        side = up.cross(way).normalized()
        frame = Matrix((side, way.cross(side), way)).transposed().to_4x4()
        frame.translation = camera.location
        camera.matrix_world = frame
        scene.render.filepath = "%s_%d.png" % (path, view)
        bpy.ops.render.render(write_still=True)


def bake(turns, clip, out):
    rig = load(clip)
    action = rig.animation_data.action if rig.animation_data else None
    if action is None:
        action = bpy.data.actions[0]
        rig.animation_data_create()
        rig.animation_data.action = action
    first, last = (int(round(v)) for v in action.frame_range)
    scene = bpy.context.scene
    was = []
    for frame in range(first, last + 1):
        scene.frame_set(frame)
        was.append({name: rig.pose.bones[name].rotation_quaternion.copy() for name in BONES})
    for number, frame in enumerate(range(first, last + 1)):
        share = min(1.0, max(0.0, ((frame - first) / FPS - CLOSES) / (SHUT - CLOSES)))
        share = share * share * (3 - 2 * share)
        for name in BONES:
            bone = rig.pose.bones[name]
            turn = was[number][name].slerp(turns[name], share)
            bone.rotation_mode = "QUATERNION"
            bone.rotation_quaternion = turn
            bone.keyframe_insert("rotation_quaternion", frame=frame)
    scene.frame_start, scene.frame_end = first, last
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_animations=True,
                              export_frame_range=True, export_force_sampling=True,
                              export_animation_mode="ACTIVE_ACTIONS", export_yup=True)


def main():
    words = [os.path.abspath(word) for word in sys.argv[sys.argv.index("--") + 1:]]
    turns = grip(words[0], words[3] if len(words) > 3 else "")
    bake(turns, words[1], words[2])


if __name__ == "__main__":
    main()
