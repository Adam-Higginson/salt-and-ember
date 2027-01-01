"""Blender 4.4 --background --factory-startup --python tools/foes/wickwing/build.py
Decode the private Tripo model with tools/foes/decode.mjs first. Dimensions in metres.
The moth wants the moving light. It hangs back, braces, then folds for the dive.
"""
import math
from math import sin, cos, radians, tau
from pathlib import Path

import bpy
from mathutils import Matrix, Vector


ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / "assets/third_party/tripo/wickwing"
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(ROOT / "reports/decoder/wickwing.glb"))
mesh = next(obj for obj in bpy.context.scene.objects if obj.type == "MESH")
mesh.data.transform(Matrix.Translation((0, 0, -.345)) @
                    Matrix.Rotation(-math.pi / 2, 4, "Z") @ mesh.matrix_world)
mesh.matrix_world = Matrix.Identity(4)
mesh.name = "Wickwing"
arm = bpy.data.armatures.new("Moth")
rig = bpy.data.objects.new("Wick", arm)
bpy.context.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode="EDIT")


def bone(name, x=0., y=0., z=0., parent="Thorax"):
    b = arm.edit_bones.new(name)
    b.head = x, y, z
    b.tail = x, y, z + .05
    if parent:
        b.parent = arm.edit_bones[parent]


bone("Thorax", parent=None)
bone("Lantern", 0, .03, -.09)
for side, sign in (("L", 1), ("R", -1)):
    bone("Feeler" + side, .03 * sign, -.1, .145)
    bone("Feet" + side, .08 * sign, -.08, -.05)
    for wing, level in (("Fore", .04), ("Hind", -.01)):
        bone(wing + side, .092 * sign, .06, level)
        bone(wing + "Tip" + side, .3 * sign, .083, level, wing + side)
bpy.ops.object.mode_set(mode="OBJECT")
mesh.parent = rig
mesh.modifiers.new("Wick", "ARMATURE").object = rig
groups = {b.name: mesh.vertex_groups.new(name=b.name) for b in arm.bones}
masks = []


def ramp(lo, hi, v):
    t = min(1., max(0., (v - lo) / (hi - lo)))
    return t * t * (3 - 2 * t)


for vertex in mesh.data.vertices:
    x, y, z = vertex.co
    side = "L" if x > 0 else "R"
    x = abs(x)
    # Bind by the depth of each overlapping layer viewed face on.
    feeler = ramp(.125, .18, z) * ramp(.0, .075, -y)
    wing = ramp(.091, .151, x) * ramp(-.015, .045, y)
    feet = ramp(.067, .118, x) * ramp(.0, .065, -z) * (1 - wing)
    glow = ramp(.066, .113, -z) * (1 - feet) * (1 - wing)
    masks.extend((glow, wing, 0, 1))
    weights = {"Feeler" + side: feeler, "Feet" + side: feet,
               "Lantern": glow}
    high = ramp(-.009, .015, z + x * .184 - .035)
    tip = ramp(.23, .394, x)
    for pair, fraction in (("Fore", high), ("Hind", 1 - high)):
        weights[pair + side] = wing * fraction * (1 - tip)
        weights[pair + "Tip" + side] = wing * fraction * tip
    weights["Thorax"] = max(0., 1 - sum(weights.values()))
    for name, weight in weights.items():
        if weight > .0001:
            groups[name].add([vertex.index], weight, "REPLACE")


color = mesh.data.color_attributes.new(name='Flame', type='FLOAT_COLOR', domain='POINT')
color.data.foreach_set('color', masks)


def pose(name, frame, pitch=0., twist=0., roll=0.):
    b = rig.pose.bones[name]
    b.rotation_mode = "XYZ"
    b.rotation_euler = tuple(map(radians, (pitch, twist, roll)))
    b.keyframe_insert("rotation_euler", frame=frame, group=name)


def falter(frame):
    # She tries to catch the air twice more. The right wing gives out first,
    # and the weight of the lantern pulls the chest into a bank. No landing.
    t = frame / 48
    beat = tau * (4.0 * t - 1.6 * t * t)
    recoil = ramp(0, .15, t)
    fall = ramp(.15, .84, t)
    bank = ramp(.10, .54, t)
    pitch = 14 - 43 * recoil + 76 * fall
    pose("Thorax", frame, pitch, 7 * sin(beat * .5), 11 * recoil - 50 * bank)
    thorax = rig.pose.bones["Thorax"]
    thorax.location = (0, -.008 * cos(beat) * (1 - fall), 0)
    thorax.keyframe_insert("location", frame=frame, group="Thorax")
    pose("Lantern", frame, 17 * ramp(.12, .35, t) - 38 * ramp(.3, .98, t),
         6 * cos(beat - .8), 18 * ramp(.28, .7, t))
    for side, sign in (("L", 1), ("R", -1)):
        phase = beat - .35 * sign * bank
        spent = ramp(.29 - .15 * sign, .88 - .15 * sign, t)
        pose("Feet" + side, frame, 11 * sin(phase - .9) * (1 - spent) - 22 * spent,
             0, sign * (3 + 7 * spent))
        pose("Feeler" + side, frame, 12 * sin(phase - .6) - 18 * fall, 0, sign * 5)
        for wing, lag in (("Fore", 0), ("Hind", .32)):
            flap = phase - lag
            stroke = 32 * (1 - spent)
            sweep = 9 + 32 * spent + 8 * sign * bank
            pose(wing + side, frame, 0, sign * (sweep + stroke * sin(flap)),
                 sign * (4 * cos(flap) - pitch * .19))
            pose(wing + "Tip" + side, frame, 0, -sign * (stroke * .37 * cos(flap) + 11 * spent),
                 sign * 5 * sin(flap - .5))


scene = bpy.context.scene
scene.render.fps = 60
anim = rig.animation_data_create()
# 60 Hz holds tip curvature through the reversals. Hind wings pick up the stroke later.
for clip, frames, beats, angle, sweep, stroke in (
    ("rest", 120, 5, -6, 32, 24),
    ("hover", 60, 4, 13, 9, 32),
    ("brace", 36, 2, -19, 26, 17),
    ("dive", 30, 2, 64, 48, 10),
    ("struggle", 36, 3, -14, -4, 36),
    ("falter", 48, 0, 0, 0, 0),
):
    action = bpy.data.actions.new(clip)
    anim.action = action
    for frame in range(frames + 1):
        if clip == "falter":
            falter(frame)
            continue
        t = tau * frame / frames
        beat = beats * t
        pose("Thorax", frame, angle + 2 * sin(beat - .7), 3 * sin(t), 4 * cos(t))
        thorax = rig.pose.bones["Thorax"]
        lift = (.036 * sin(t) if clip == "rest" else 0) - .007 * cos(beat - .6)
        thorax.location = (0, lift, 0)
        thorax.keyframe_insert("location", frame=frame, group="Thorax")
        pose("Lantern", frame, -angle * .33 + 6 * sin(beat - 1.4), 2 * cos(t), 4 * sin(t - .7))
        for side, sign in (("L", 1), ("R", -1)):
            phase = beat + .08 * sign
            pose("Feet" + side, frame, -angle * .35 + 5 * sin(phase - .8), 0, 4 * cos(t) * sign)
            pose("Feeler" + side, frame, 5 * sin(phase - .6), 0, sign * (2 + 5 * cos(t)))
            for wing, lag in (("Fore", 0), ("Hind", .26)):
                flap = phase - lag
                pose(wing + side, frame, 0, sign * (sweep + stroke * sin(flap)),
                     sign * (3 * cos(flap) - angle * .2))
                pose(wing + "Tip" + side, frame, 0, -sign * stroke * .37 * cos(flap),
                     sign * 4 * sin(flap - .5))
    anim.action = None
    track = anim.nla_tracks.new()
    track.name = clip
    track.strips.new(clip, 0, action)
    track.mute = True

bpy.ops.export_scene.gltf(filepath=str(OUT / "rigged.glb"), export_format="GLB",
                         export_animation_mode="NLA_TRACKS", export_vertex_color="ACTIVE",
                         export_force_sampling=True, export_image_format="AUTO")
