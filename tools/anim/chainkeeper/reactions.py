"""Blender 4.4 -b --factory-startup -P tools/anim/chainkeeper/reactions.py -- POSES.json

After export, save the library in Godot with its stable resource ID:
    godot_console.exe --headless --path . -s res://tools/anim/chainkeeper/save_reactions.gd

Sample the playable twin with tools/anim/sample_poses.tscn, Sword_Idle:0.1 and
Hit_Chest and Hit_Knockback:0.47. The armature uses Godot's bone axes, with a quarter turn on the
object so Y is up in Blender's viewport. Export the animated offsets from the
playing pose, as with knife_run.py. No skin or imported motion in the library.
"""
import json
import sys
from math import pi, radians
from pathlib import Path

import bpy
from mathutils import Quaternion, Vector

root = Path(__file__).resolve().parents[3]
data = json.loads(Path(sys.argv[-1]).read_text())
bones = data["bones"]
guard = data["clips"]["Sword_Idle"][0]
hurt = data["clips"]["Hit_Chest"]
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.fps = 30
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.object.armature_add(enter_editmode=True)
rig = bpy.context.object
rig.name = "Twin reactions"
rig.rotation_euler.x = pi/2
joints = rig.data.edit_bones
joints.remove(joints[0])
for name, info in bones.items():
    b = joints.new(name)
    b.head = Vector(info["rest"][:3])
    b.tail = b.head + Vector((0, .07, 0))
for name, info in bones.items():
    if info["parent"]:
        joints[name].parent = joints[info["parent"]]
bpy.ops.object.mode_set(mode="OBJECT")
rig.animation_data_create()
rig.data.display_type = 'STICK'

# Frames at 30 Hz. Snag, first skid, boot catches, harder second skid,
# left heel digs in and weight rocks back before the fist can arrive.
# Each column has its own timing, including the delayed counterturn of the head.
pull = {
    "Spine": [(0,0),(2,15),(4,9),(6,19),(10,3),(12,6),(15,22),(18,16),(21,-11),(24,-4),(27,0)],
    "Chest": [(0,0),(2,9),(5,13),(8,9),(11,-5),(15,12),(17,16),(21,-7),(24,2),(27,0)],
    "Neck": [(0,0),(3,-22),(7,-12),(11,13),(13,-7),(16,-23),(19,-12),(22,19),(27,0)],
    "LeftUpperArm": [(0,0),(4,-24),(8,-45),(12,4),(16,-48),(20,-16),(22,29),(27,0)],
    "RightUpperArm": [(0,0),(3,-12),(7,-26),(11,9),(17,-36),(21,13),(24,9),(27,0)],
    "LeftLowerArm": [(0,0),(4,21),(10,41),(14,12),(18,29),(23,19),(27,0)],
    "RightLowerArm": [(0,0),(6,16),(12,25),(17,10),(22,20),(27,0)],
    "LeftUpperLeg": [(0,0),(6,-13),(10,18),(13,7),(16,-12),(20,27),(23,9),(27,0)],
    "RightUpperLeg": [(0,0),(7,-24),(11,-4),(16,-31),(20,-6),(24,8),(27,0)],
    "LeftLowerLeg": [(0,0),(7,-9),(11,-14),(15,-5),(20,-19),(23,-9),(27,0)],
    "RightLowerLeg": [(0,0),(7,-16),(12,-8),(17,-12),(22,-8),(27,0)],
    "LeftFoot": [(0,0),(7,19),(10,-6),(16,14),(20,-11),(24,4),(27,0)],
    "RightFoot": [(0,0),(6,22),(11,9),(16,26),(20,8),(27,0)],
}
# The existing chest clip carries the fall backwards. Add the initial
# compression then twist off the struck shoulder, recovering on the far leg.
impact = {
    "Spine": [(0,0),(2,13),(5,5),(9,0)],
    "Chest": [(0,0),(2,8),(5,-3),(9,0)],
    "Neck": [(0,0),(3,-17),(6,6),(10,0)],
    "LeftUpperArm": [(0,0),(3,-21),(6,-9),(10,0)],
    "RightUpperArm": [(0,0),(4,-14),(7,4),(10,0)],
    "LeftUpperLeg": [(0,0),(4,-12),(7,5),(10,0)],
    "RightUpperLeg": [(0,0),(3,8),(6,13),(10,0)],
}
# The shoulder folds the ribs first. The legs trail, then kick out as
# the shoulders meet the floor. End neutral for the shared get-up.
tumble = {
    "Spine": [(0,0),(2,18),(6,-7),(10,-3),(12,9),(14,0)],
    "Chest": [(0,0),(2,11),(5,-8),(9,0),(12,6),(14,0)],
    "Neck": [(0,0),(3,-16),(7,14),(12,9),(14,0)],
    "LeftUpperArm": [(0,0),(2,-22),(6,28),(10,17),(14,0)],
    "RightUpperArm": [(0,0),(3,-16),(8,32),(12,7),(14,0)],
    "LeftUpperLeg": [(0,0),(3,14),(8,-21),(11,-28),(14,0)],
    "RightUpperLeg": [(0,0),(4,18),(9,-12),(12,-22),(14,0)],
    "LeftLowerLeg": [(0,0),(5,26),(11,14),(14,0)],
    "RightLowerLeg": [(0,0),(6,18),(12,12),(14,0)],
}
# A short compression before the shoulder recoils. Leave the feet to Hit_Chest.
cross = dict(impact)
cross.update({
    "Spine":[(0,0),(2,26),(4,14),(7,-10),(10,0)],
    "Chest":[(0,0),(2,17),(4,7),(6,-12),(10,0)],
    "Neck":[(0,0),(1,-14),(3,-21),(5,16),(8,5),(10,0)],
    "LeftUpperArm":[(0,0),(2,-29),(5,24),(8,10),(10,0)],
    "RightUpperArm":[(0,0),(3,-21),(6,32),(10,0)],
    "LeftLowerArm":[(0,0),(3,19),(7,-9),(10,0)],
    "RightLowerArm":[(0,0),(2,13),(6,-5),(10,0)],
})
# The rising fist folds the ribs before the chin and boots trail the launch.
# Rejoin the charge landing pose so recovery remains identical.
lift = dict(tumble)
lift.update({
    "Spine":[(0,0),(2,29),(5,-14),(8,-8),(12,9),(14,0)],
    "Chest":[(0,0),(2,15),(4,-13),(7,-5),(12,6),(14,0)],
    "Neck":[(0,0),(2,-24),(5,20),(9,12),(14,0)],
    "LeftUpperArm":[(0,0),(2,-28),(5,34),(10,17),(14,0)],
    "RightUpperArm":[(0,0),(3,-18),(7,41),(12,7),(14,0)],
})
text = ['[gd_resource type="AnimationLibrary" format=3]', '']
entries = []
for action, curves in [('hook',pull),('blow',impact),('charge',tumble),('cross',cross),('lift',lift)]:
    for suffix, direction in [('ahead',(0,0,1)),('behind',(0,0,-1)),('left',(1,0,0)),('right',(-1,0,0))]:
        if action in ("charge","lift") and suffix != "ahead":
            continue
        label = action + "_" + suffix
        clip = bpy.data.actions.new(label)
        clip.use_fake_user = True
        rig.animation_data.action = clip
        last = {"hook":27, "blow":10, "charge":14, "cross":10, "lift":14}[action]
        axis = Vector((0,1,0)).cross(Vector(direction))
        # Pull along the force. For a hit from behind compensate for the
        # existing chest clip's backward movement.
        for name, keys in curves.items():
            bone = rig.pose.bones[name]
            bone.rotation_mode = 'QUATERNION'
            for frame, degrees in keys:
                pose = guard if action == 'hook' else hurt[frame]
                if action in ("charge","lift"):
                    pose = data["clips"]["Hit_Knockback"][frame]
                rotation = Quaternion(pose[name][3:]).normalized()
                strength = 1.32 if label == "blow_ahead" else 1
                turn = Quaternion(axis, radians(degrees * strength))
                if action == "hook" and name.endswith("UpperArm"):
                    side = 1 if name.startswith("Left") else -1
                    # The other arm reaches for balance, keeping the silhouette open.
                    spread = abs(degrees) * (.83 if side == 1 else .68)
                    turn = Quaternion((0,0,1), radians(side*spread)) @ turn
                bone.rotation_quaternion = rotation.inverted() @ turn @ rotation
                bone.keyframe_insert("rotation_quaternion", frame=frame, group=name)
        text.extend(['[sub_resource type="Animation" id="' + label + '"]',
                     'resource_name = "' + label + '"'])
        entries.append('&"' + label + '": SubResource("' + label + '")')
        for i, name in enumerate(curves):
            samples = []
            for frame in range(last+1):
                scene.frame_set(frame)
                q = rig.pose.bones[name].rotation_quaternion.normalized()
                samples.append('%.7g, 1, %.8g, %.8g, %.8g, %.8g' % (frame/last,q.x,q.y,q.z,q.w))
            text.extend([f'tracks/{i}/type = "rotation_3d"',
                         f'tracks/{i}/path = NodePath("Skeleton3D:{name}")',
                         f'tracks/{i}/loop_wrap = false',
                         f'tracks/{i}/keys = PackedFloat32Array(' + ', '.join(samples) + ')'])
        text.append('')
text.extend(['[resource]', '_data = {', ',\n'.join(entries), '}', ''])
(root/'data/art/impact_layers.tres').write_bytes('\n'.join(text).encode())
scene.frame_start, scene.frame_end = 0, 27
scene.frame_set(0)
rig.animation_data.action = bpy.data.actions["hook_ahead"]
bpy.ops.wm.save_as_mainfile(filepath=str(Path(__file__).with_suffix('.blend')), compress=True)
