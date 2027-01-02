"""Photographs a rigged character in test poses and looks, before the game sees them.

    blender -b --factory-startup -P tools/character/watch/poses.py -- RIGGED.blend OUT.png face|body|hands"""
import math
import os
import sys

sys.argv_keep = sys.argv[sys.argv.index("--") + 1:]
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Matrix, Vector

import look

FILE, OUT, WHAT = sys.argv_keep[:3]
FINGERS = ("Index", "Middle", "Ring", "Little")


def turn(rig, bone, axis, degrees):
    """Turns a bone about an axis of the world's, from where it is now."""
    pb = rig.pose.bones[bone]
    bpy.context.view_layer.update()
    m = pb.matrix.copy()
    at = m.translation.copy()
    pb.matrix = Matrix.Translation(at) @ Matrix.Rotation(math.radians(degrees), 4, Vector(axis)) @ Matrix.Translation(-at) @ m
    bpy.context.view_layer.update()


def curl(rig, side, degrees, thumb=20):
    """Closes the fingers about their own knuckle line, towards the palm."""
    at = lambda n: rig.pose.bones[side + n].head
    for f in FINGERS:
        for part, share in (("Proximal", 0.85), ("Intermediate", 1.15), ("Distal", 0.8)):
            bpy.context.view_layer.update()
            across = (at("IndexProximal") - at("LittleProximal")).normalized()
            turn(rig, side + f + part, across, degrees * share * (1 if side == "Left" else -1) * -1)
    along = (at("MiddleProximal") - rig.pose.bones[side + "Hand"].head).normalized()
    for part, share in (("Proximal", 0.7), ("Distal", 1.2)):
        turn(rig, side + "Thumb" + part, along, thumb * share * (1 if side == "Left" else -1))


def rest(rig):
    for pb in rig.pose.bones:
        pb.matrix_basis.identity()
    bpy.context.view_layer.update()


def arms_down(rig):
    for side, s in (("Left", 1), ("Right", -1)):
        turn(rig, side + "Arm", (0, 1, 0), 24 * s)


def stride(rig):
    arms_down(rig)
    for side, s in (("Left", 1), ("Right", -1)):
        turn(rig, side + "UpLeg", (1, 0, 0), -32 * s)
        turn(rig, side + "Leg", (1, 0, 0), 22 if s > 0 else 30)
        turn(rig, side + "Arm", (1, 0, 0), 28 * s)
        turn(rig, side + "ForeArm", (1, 0, 0), -30)


def sit(rig):
    arms_down(rig)
    for side, s in (("Left", 1), ("Right", -1)):
        turn(rig, side + "UpLeg", (1, 0, 0), -88)
        turn(rig, side + "Leg", (1, 0, 0), 88)
        turn(rig, side + "Arm", (1, 0, 0), -35)
        turn(rig, side + "ForeArm", (1, 0, 0), -55)


def reach(rig):
    for side, s in (("Left", 1), ("Right", -1)):
        turn(rig, side + "Shoulder", (0, 1, 0), -12 * s)
        turn(rig, side + "Arm", (0, 1, 0), -95 * s)
    turn(rig, "Spine01", (0, 0, 1), 20)
    turn(rig, "neck", (1, 0, 0), 12)
    turn(rig, "Head", (1, 0, 0), 14)


def salute(rig):
    arms_down(rig)
    turn(rig, "RightArm", (0, 1, 0), 62)
    turn(rig, "RightArm", (1, 0, 0), -20)
    turn(rig, "RightForeArm", (0, 1, 0), 130)
    turn(rig, "Head", (0, 0, 1), 25)


def look_back(rig):
    arms_down(rig)
    turn(rig, "Head", (0, 0, 1), 45)
    turn(rig, "neck", (0, 0, 1), 15)


TINTS = {"Thumb": (0.95, 0.75, 0.2), "Index": (0.9, 0.25, 0.2), "Middle": (0.25, 0.7, 0.3), "Ring": (0.25, 0.45, 0.95), "Little": (0.8, 0.3, 0.85)}


def tint(obj):
    """Each finger its own colour, paler at each joint outwards, so a wrong pull shows."""
    layer = obj.data.color_attributes.new("finger", "FLOAT_COLOR", "POINT")
    obj.data.color_attributes.active_color = layer
    names = {g.index: g.name for g in obj.vertex_groups}
    for v in obj.data.vertices:
        mix = Vector((0, 0, 0))
        for g in v.groups:
            name = names[g.group]
            c = next((Vector(t) * (1 if "Dist" in name else 0.75 if "Inter" in name or "ThumbProx" in name else 0.5) for f, t in TINTS.items() if f in name), Vector((0.75, 0.72, 0.7)))
            mix += c * g.weight
        layer.data[v.index].color = (*mix, 1)


look.load(FILE)
rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
head = bpy.data.objects["Face"]
shots = []
if WHAT == "hands":
    tint(bpy.data.objects["Body"])
if WHAT == "face":
    eye = (rig.data.bones["LeftEye"].head_local + rig.data.bones["RightEye"].head_local) / 2
    for name in [None] + [k.name for k in head.data.shape_keys.key_blocks[1:]]:
        shots.append((name, lambda r: None, (0, 0, eye.z - 0.02, 0.105, 0, 0)))
    shots += [(n, lambda r: None, (0, -0.03, eye.z - 0.02, 0.105, 55, 0)) for n in (None, "Fcl_EYE_Close", "Fcl_ALL_Joy", "Fcl_MTH_A")]
elif WHAT == "body":
    mid = 0.87
    for pose in (rest, arms_down, stride, sit, reach, salute, look_back):
        for t in (25, 200 if pose is not sit else 100):
            shots.append((None, pose, (0, 0, mid, 1.0, t, 0)))
else:
    for side, t in (("Left", 90), ("Right", -90)):
        for amount in (0, 35, 78):
            for turned in (t, t + 180 - 60):
                shots.append((None, (lambda r, side=side, amount=amount: curl(r, side, amount, amount * 0.6)), (side, 0.13, turned)))
paths = []
views = []
for k, (key, pose, view) in enumerate(shots):
    rest(rig)
    pose(rig)
    for kb in head.data.shape_keys.key_blocks[1:]:
        kb.value = 1.0 if kb.name == key else 0.0
    if isinstance(view[0], str):
        c = rig.pose.bones[view[0] + "Hand"].tail
        view = (c.x, c.y, c.z - 0.02, view[1], view[2], 0)
    one = "%s.p%d.png" % (OUT, k)
    look.VIEWS[:] = [view]
    look.COLOUR = "VERTEX" if WHAT == "hands" else "TEXTURE"
    look.shoot(one, [view], 480)
    paths.append(one)
    views.append(view)
look.VIEWS[:] = views
look.join(paths, OUT, 480)
