"""The twins' own moves for the Grave of the Lanterns, made here in Blender (no bought clips).

    blender -b --python tools/anim/grave_clips.py -- OUT_FOLDER [CLIP ...]

Writes one GLB per clip on a plain armature whose bones have the Meshy rig's names, so
tools/character/clip.py takes it in like any other (`clip.py add twin_boy Swim_Kick
OUT_FOLDER/Swim_Kick.glb`).

A clip is a list of key poses. A pose says which way each limb points, in the body's own
space (+x the body's left, -y its front, +z towards the head), so a pose reads like a
description of one. Limbs left out keep what the pose before them said. Swimming clips lie
along +z as if standing: whoever plays one points the character's head the way it swims.
"""

import math
import os
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector

FPS = 30
# Where each bone starts, for a child 1.45 m tall, in a T pose. (parent, head, tail)
BONES = {
    "Hips": (None, (0, 0, 0.80), (0, 0, 0.876)),
    "Spine02": ("Hips", (0, 0, 0.876), (0, 0, 0.956)),
    "Spine01": ("Spine02", (0, 0, 0.956), (0, 0, 1.039)),
    "Spine": ("Spine01", (0, 0, 1.039), (0, 0, 1.079)),
    "neck": ("Spine", (0, 0, 1.079), (0, 0, 1.165)),
    "Head": ("neck", (0, 0, 1.165), (0, 0, 1.408)),
}
for side, x in (("Left", 1), ("Right", -1)):
    BONES.update({
        side + "Shoulder": ("Spine", (0.02 * x, 0, 1.053), (0.103 * x, 0, 1.053)),
        side + "Arm": (side + "Shoulder", (0.103 * x, 0, 1.053), (0.272 * x, 0, 1.053)),
        side + "ForeArm": (side + "Arm", (0.272 * x, 0, 1.053), (0.433 * x, 0, 1.053)),
        side + "Hand": (side + "ForeArm", (0.433 * x, 0, 1.053), (0.515 * x, 0, 1.053)),
        side + "UpLeg": ("Hips", (0.066 * x, 0, 0.721), (0.094 * x, 0, 0.425)),
        side + "Leg": (side + "UpLeg", (0.094 * x, 0, 0.425), (0.122 * x, 0, 0.121)),
        side + "Foot": (side + "Leg", (0.122 * x, 0, 0.121), (0.135 * x, -0.075, 0.04)),
        side + "ToeBase": (side + "Foot", (0.135 * x, -0.075, 0.04), (0.138 * x, -0.14, 0.035)),
    })
ORDER = list(BONES)
SHORT = {"la": "LeftArm", "lf": "LeftForeArm", "lh": "LeftHand", "ra": "RightArm",
         "rf": "RightForeArm", "rh": "RightHand", "lt": "LeftUpLeg", "ls": "LeftLeg",
         "lo": "LeftFoot", "rt": "RightUpLeg", "rs": "RightLeg", "ro": "RightFoot"}


def both(arm=None, fore=None, hand=None, thigh=None, shin=None, foot=None):
    """The same for both sides, given for the left."""
    pose = {}
    for key, way in (("a", arm), ("f", fore), ("h", hand), ("t", thigh), ("s", shin), ("o", foot)):
        if way is not None:
            pose["l" + key] = way
            pose["r" + key] = (-way[0], way[1], way[2])
    return pose


# Everything a pose may say: limbs by SHORT name; `bend` how far the back curls forward and
# `lean` sideways and `twist`, in degrees; `nod`, `turn`, `loll` (sideways) for the head; `tip` and `roll` turn the
# whole body about its hips (tip is forward); `hips` moves them, in metres.
REST = dict(both(arm=(0.35, 0, -1), fore=(0.25, -0.2, -1), hand=(0.2, -0.2, -1),
                 thigh=(0.08, 0, -1), shin=(0.05, 0.05, -1), foot=(0.1, -0.8, -0.5)),
            bend=0, lean=0, twist=0, nod=0, turn=0, loll=0, tip=0, roll=0, yaw=0, hips=(0, 0, 0))

GLIDE = dict(both(arm=(0.16, -0.10, 1), fore=(-0.10, -0.06, 1), hand=(-0.12, -0.05, 1),
                  thigh=(0.05, 0.05, -1), shin=(0.02, 0.10, -1), foot=(0.05, 0.05, -1)),
             bend=-6, nod=-12, hips=(0, 0, 0))

# Clips that have been through overlap.py: keyed on every frame, with feet that must stay put.
SETTLED = set()

CLIPS = {
    # Sat on the low thwart while the boat drifts: a bench that low brings the knees up, so
    # the feet go well out in front, apart and flat, the back stays long and a hand rests
    # on the wood either side. Looks about a little as it breathes.
    "Thwart_Sit": (True, [
        (0, dict(la=(0.30, 0.08, -1), lf=(0.14, -0.08, -1), lh=(0.35, -0.75, -0.35),
                 ra=(-0.46, 0.12, -1), rf=(-0.16, -0.14, -1), rh=(-0.25, -0.8, -0.4),
                 lt=(0.20, -1, -0.06), ls=(0.06, -0.34, -0.94), lo=(0.16, -0.9, -0.40),
                 rt=(-0.24, -1, 0.02), rs=(-0.08, -0.26, -0.96), ro=(-0.24, -0.9, -0.40),
                 tip=3, bend=9, nod=10, turn=-4, hips=(0, 0, -0.34))),
        (44, dict(bend=12, nod=13, turn=3, lean=1.5)),
        (86, dict(bend=8, nod=7, turn=8, lean=-1)),
        (132, dict(bend=9, nod=10, turn=-4, lean=0))]),
    # One stroke: glide, sweep, gather, kick.
    "Swim_Kick": (True, [
        (0, GLIDE),
        (9, dict(both(arm=(0.62, -0.18, 0.80), fore=(0.72, -0.25, 0.65), hand=(0.85, -0.25, 0.4),
                      thigh=(0.05, -0.05, -1), shin=(0.03, 0.18, -1)), bend=-2, nod=-20)),
        (18, dict(both(arm=(0.95, -0.25, 0.10), fore=(0.62, -0.42, -0.65), hand=(0.35, -0.2, -0.9),
                       thigh=(0.10, -0.15, -1), shin=(0.05, 0.42, -0.9)), bend=6, nod=-26)),
        (27, dict(both(arm=(0.42, -0.42, -0.80), fore=(-0.38, -0.72, 0.52), hand=(-0.45, -0.4, 0.8),
                       thigh=(0.55, -0.62, -0.56), shin=(0.10, 0.74, -0.66), foot=(0.75, 0.3, -0.5)),
                  bend=16, nod=-22)),
        (34, dict(both(arm=(0.20, -0.62, 0.72), fore=(-0.18, -0.30, 0.93), hand=(-0.12, -0.1, 1),
                       thigh=(0.52, -0.16, -0.84), shin=(0.52, 0.30, -0.80), foot=(0.6, 0.1, -0.8)),
                  bend=6, nod=-14)),
        (41, dict(both(arm=(0.18, -0.16, 1), fore=(-0.10, -0.08, 1), hand=(-0.1, -0.05, 1),
                       thigh=(0.20, 0.10, -1), shin=(0.06, 0.04, -1), foot=(0.1, 0.1, -1)),
                  bend=-10, nod=-8)),
        (60, GLIDE)]),
    # Stretched out after his light, one hand ahead, kicking with straight legs.
    "Swim_Reach": (True, [
        (0, dict(la=(0.12, -0.22, 1), lf=(-0.04, -0.14, 1), lh=(0, -0.3, 0.95),
                 ra=(-0.72, 0.05, -0.55), rf=(-0.40, -0.55, -0.55), rh=(-0.2, -0.6, -0.6),
                 lt=(0.06, -0.26, -1), ls=(0.03, 0.16, -1), lo=(0.03, 0.1, -1),
                 rt=(-0.06, 0.22, -1), rs=(-0.03, 0.40, -1), ro=(-0.03, 0.4, -1),
                 bend=-7, twist=8, nod=-18)),
        (12, dict(la=(0.12, -0.16, 1), lf=(-0.06, -0.08, 1), ra=(-0.86, -0.15, -0.36),
                  rf=(-0.60, -0.50, -0.30), lt=(0.06, 0.22, -1), ls=(0.03, 0.40, -1),
                  lo=(0.03, 0.4, -1), rt=(-0.06, -0.26, -1), rs=(-0.03, 0.16, -1),
                  ro=(-0.03, 0.1, -1), bend=-9, twist=12, nod=-22)),
        (24, dict(la=(0.12, -0.22, 1), lf=(-0.04, -0.14, 1), ra=(-0.72, 0.05, -0.55),
                  rf=(-0.40, -0.55, -0.55), lt=(0.06, -0.26, -1), ls=(0.03, 0.16, -1),
                  lo=(0.03, 0.1, -1), rt=(-0.06, 0.22, -1), rs=(-0.03, 0.40, -1),
                  ro=(-0.03, 0.4, -1), bend=-7, twist=8, nod=-18))]),
    # Out cold. The water has every part of you: the arms hang loose and float up a little and
    # settle, each in its own time, the hands trail straight off the wrists, the head lolls.
    "Swim_Sink": (True, [
        (0, dict(la=(0.40, -0.52, -0.72), lf=(0.16, -0.88, -0.36), lh=(0.12, -0.82, -0.56),
                 ra=(-0.34, -0.12, -0.93), rf=(-0.30, -0.44, -0.84), rh=(-0.26, -0.42, -0.90),
                 lt=(0.15, -0.58, -0.80), ls=(0.06, 0.36, -0.93), lo=(0.05, -0.1, -1),
                 rt=(-0.10, -0.24, -0.97), rs=(-0.05, 0.66, -0.75), ro=(-0.05, 0.5, -0.85),
                 bend=16, lean=7, twist=8, nod=24, turn=10, loll=15)),
        (62, dict(la=(0.44, -0.62, -0.54), lf=(0.18, -0.94, -0.10), lh=(0.14, -0.90, -0.36),
                  ra=(-0.38, -0.18, -0.88), rf=(-0.32, -0.56, -0.74), rh=(-0.28, -0.52, -0.82),
                  lt=(0.16, -0.50, -0.86), ls=(0.06, 0.44, -0.90),
                  rt=(-0.12, -0.32, -0.94), rs=(-0.05, 0.58, -0.81),
                  bend=11, lean=3, twist=5, nod=18, turn=7, loll=19)),
        (128, dict(la=(0.42, -0.56, -0.66), lf=(0.17, -0.90, -0.28), lh=(0.13, -0.84, -0.50),
                   ra=(-0.44, -0.26, -0.80), rf=(-0.34, -0.68, -0.60), rh=(-0.30, -0.62, -0.72),
                   lt=(0.15, -0.54, -0.83), ls=(0.06, 0.40, -0.92),
                   rt=(-0.13, -0.40, -0.91), rs=(-0.05, 0.52, -0.85),
                   bend=13, lean=-1, twist=2, nod=21, turn=4, loll=12)),
        (196, None)]),
    # Hit in the middle by the wake of something enormous: folded round it, arms and legs
    # left behind, then coming undone.
    "Swim_Struck": (False, [
        (0, dict(la=(0.60, -0.30, 0.55), lf=(0.40, -0.40, 0.75), lh=(0.30, -0.55, 0.70),
                 ra=(-0.70, 0.05, -0.45), rf=(-0.45, -0.50, -0.50), rh=(-0.30, -0.65, -0.55), lt=(0.10, -0.20, -0.98), ls=(0.05, 0.30, -0.95),
                 rt=(-0.10, 0.10, -0.98), rs=(-0.05, 0.40, -0.90), bend=0, nod=-10)),
        (6, dict(la=(0.42, -0.88, -0.10), lf=(0.26, -0.95, 0.06), lh=(0.2, -0.95, -0.1),
                 ra=(-0.46, -0.86, -0.16), rf=(-0.24, -0.96, -0.04), rh=(-0.2, -0.95, -0.15),
                 lt=(0.18, -0.92, -0.34), ls=(0.08, -0.55, -0.83), lo=(0.05, -0.7, -0.7),
                 rt=(-0.16, -0.80, -0.58), rs=(-0.08, -0.35, -0.93), ro=(-0.05, -0.5, -0.8),
                 bend=52, nod=30)),
        (16, dict(bend=46, nod=22, lean=10, twist=14)),
        (42, dict(la=(0.74, -0.52, 0.05), lf=(0.50, -0.80, 0.10), lh=(0.42, -0.85, 0.0),
                  ra=(-0.78, -0.36, -0.20), rf=(-0.55, -0.78, -0.10), rh=(-0.5, -0.8, -0.2),
                  lt=(0.18, -0.55, -0.82), ls=(0.06, 0.28, -0.95), lo=(0.05, -0.1, -1),
                  rt=(-0.14, -0.20, -0.97), rs=(-0.05, 0.48, -0.88), ro=(-0.05, 0.1, -1),
                  bend=10, nod=-8, lean=4, twist=5))]),
    # No air left: both hands at the throat, head back, legs kicking at nothing.
    "Swim_Choke": (True, [
        (0, dict(both(arm=(0.50, -0.58, -0.64), fore=(-0.74, -0.10, 0.66), hand=(-0.62, 0.12, 0.60)),
                 lt=(0.12, -0.62, -0.78), ls=(0.05, 0.40, -0.92), lo=(0.05, 0.1, -1),
                 rt=(-0.10, 0.08, -0.99), rs=(-0.05, 0.50, -0.86), ro=(-0.05, 0.3, -0.95),
                 bend=12, nod=-20, lean=4)),
        # The hands are at the throat all through; it's the elbows that heave.
        (9, dict(bend=20, nod=-10, la=(0.62, -0.62, -0.46), lf=(-0.80, -0.04, 0.55),
                 ra=(-0.46, -0.70, -0.60), rf=(0.70, 0.02, 0.70))),
        (18, dict(lt=(0.10, 0.08, -0.99), ls=(0.05, 0.50, -0.86), lo=(0.05, 0.3, -0.95),
                  rt=(-0.12, -0.62, -0.78), rs=(-0.05, 0.40, -0.92), ro=(-0.05, 0.1, -1),
                  bend=10, nod=-24, lean=-4, la=(0.46, -0.52, -0.70), lf=(-0.70, -0.14, 0.68),
                  ra=(-0.54, -0.54, -0.62), rf=(0.76, -0.12, 0.62))),
        (27, dict(bend=18, nod=-12, la=(0.50, -0.68, -0.58), lf=(-0.72, 0.0, 0.68),
                  ra=(-0.64, -0.60, -0.44), rf=(0.82, -0.04, 0.52))),
        (36, None)]),
    # On your knees at the side, both hands on the gunwale, looking down over it.
    "Drift_Lean": (True, [
        (0, dict(both(arm=(0.30, -0.80, -0.50), fore=(0.05, -0.92, -0.12), hand=(0, -1, -0.15),
                      thigh=(0.14, -0.32, -0.94), shin=(0.0, 0.98, -0.18), foot=(0, 0.9, -0.4)),
                 bend=26, tip=16, nod=22, hips=(0, 0.10, -0.42))),
        (48, dict(bend=29, nod=26)),
        (96, dict(bend=26, nod=22))]),
    # You've caught him: on your knees, thrown out over the side, both arms straight, hauling.
    "Drift_Hold": (True, [
        (0, dict(both(arm=(0.20, -0.86, 0.36), fore=(-0.02, -0.86, 0.50), hand=(-0.10, -0.8, 0.6),
                      thigh=(0.16, -0.10, -0.98), shin=(0.0, 0.98, -0.18), foot=(0, 0.9, -0.4)),
                 bend=14, tip=20, nod=-14, hips=(0, 0.02, -0.40))),
        (10, dict(bend=20, tip=23, nod=-20, lean=3)),
        (21, dict(bend=12, tip=18, nod=-12, lean=-3)),
        (30, dict(bend=14, tip=20, nod=-14, lean=0))]),
    # Under the water and still holding him: both arms out ahead, legs streaming behind.
    "Swim_Hold": (True, [
        (0, dict(both(arm=(0.20, -0.50, 0.85), fore=(-0.02, -0.40, 0.92), hand=(-0.08, -0.3, 0.95),
                      thigh=(0.08, -0.22, -0.97), shin=(0.03, 0.34, -0.94), foot=(0.03, 0.3, -0.95)),
                 bend=-6, nod=-20)),
        (20, dict(lt=(0.08, 0.16, -0.98), ls=(0.03, 0.44, -0.9), bend=-9, nod=-24, lean=3)),
        (40, dict(lt=(0.08, -0.22, -0.97), ls=(0.03, 0.34, -0.94), rt=(-0.08, 0.16, -0.98),
                  rs=(-0.03, 0.44, -0.9), bend=-6, nod=-20, lean=-3)),
        (60, None)]),
}
CLIPS["Swim_Hold"][1][3] = (60, CLIPS["Swim_Hold"][1][0][1])
CLIPS["Swim_Sink"][1][3] = (196, CLIPS["Swim_Sink"][1][0][1])
CLIPS["Swim_Choke"][1][4] = (36, CLIPS["Swim_Choke"][1][0][1])


def build_rig():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = FPS
    data = bpy.data.armatures.new("Armature")
    rig = bpy.data.objects.new("Armature", data)
    bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for name, (parent, head, tail) in BONES.items():
        bone = data.edit_bones.new(name)
        bone.head, bone.tail = Vector(head), Vector(tail)
        if parent:
            bone.parent = data.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    # A speck of skin: without a mesh the bones would not come through as a skeleton.
    mesh = bpy.data.meshes.new("char1")
    mesh.from_pydata([(0, 0, 0.8), (0.01, 0, 0.8), (0, 0.01, 0.8)], [], [(0, 1, 2)])
    skin = bpy.data.objects.new("char1", mesh)
    bpy.context.collection.objects.link(skin)
    skin.parent = rig
    for name in BONES:
        skin.vertex_groups.new(name=name)
    skin.vertex_groups["Hips"].add([0, 1, 2], 1.0, "REPLACE")
    skin.modifiers.new("Armature", "ARMATURE").object = rig
    return rig


def turned(axis, degrees):
    return Quaternion(Vector(axis), math.radians(degrees))


def solve(pose):
    """Every bone's turn in the body's space, and the hips' place, for one pose."""
    whole = turned((0, 0, 1), pose["yaw"]) @ turned((0, 1, 0), pose["roll"]) \
        @ turned((1, 0, 0), pose["tip"])
    way = {"Hips": whole}
    # Forward for something pointing up is a turn about +x.
    back = turned((0, 0, 1), pose["twist"] / 3) @ turned((0, 1, 0), pose["lean"] / 3) \
        @ turned((1, 0, 0), pose["bend"] / 3)
    for name in ("Spine02", "Spine01", "Spine"):
        way[name] = way[BONES[name][0]] @ back
    half = turned((0, 0, 1), pose["turn"] / 2) @ turned((0, 1, 0), pose["loll"] / 2) \
        @ turned((1, 0, 0), pose["nod"] / 2)
    way["neck"] = way["Spine"] @ half
    way["Head"] = way["neck"] @ half
    limbs = {SHORT[key]: value for key, value in pose.items() if key in SHORT}
    for name in ORDER:
        if name in way:
            continue
        parent, head, tail = BONES[name]
        base = way[parent]
        if name not in limbs:
            # The collar goes a little with a raised arm.
            if name.endswith("Shoulder"):
                arm = Vector(limbs[name.replace("Shoulder", "Arm")]).normalized()
                lift = max(0.0, arm.z) * 24 * (-1 if name.startswith("Left") else 1)
                base = base @ turned((0, 1, 0), lift)
            way[name] = base
            continue
        rest = (Vector(tail) - Vector(head)).normalized()
        # Legs and arms are said in the body's space: arms follow the chest, legs the hips.
        frame = way["Spine"] if ("Arm" in name or "Hand" in name) else whole
        goal = frame @ Vector(limbs[name]).normalized()
        now = base @ rest
        way[name] = now.rotation_difference(goal) @ base
        held = pose.get({"LeftHand": "held", "RightHand": "held_right"}.get(name, ""))
        if held is not None:
            # A hand turned every way at once, by what's in it. Half of its turn about the arm's
            # own length comes from the forearm, as it does in an arm.
            way[name] = Quaternion(held)
            along = (way[parent] @ (Vector(BONES[parent][2]) - Vector(BONES[parent][1]))).normalized()
            over = way[name] @ way[parent].inverted()
            if over.w < 0:
                over.negate()
            half = math.atan2(Vector((over.x, over.y, over.z)).dot(along), over.w)
            if "turned" in pose:
                # A palm turned up is close to half a turn from where the arm leaves it, and near there the
                # short way round changes from frame to frame. An arm carries on the way it was going.
                # The shoulder gives a third of it, and the forearm another.
                half -= math.pi * round((half - pose["turned"].get(name, 0.0)) / math.pi)
                pose["turned"][name] = half
                upper = BONES[parent][0]
                shaft = (way[upper] @ (Vector(BONES[upper][2]) - Vector(BONES[upper][1]))).normalized()
                way[upper] = Quaternion(shaft, half * 2 / 3) @ way[upper]
                half *= 4 / 3
            way[parent] = Quaternion(along, half) @ way[parent]
    return way, Vector(pose["hips"])


def bend_toes(way, hips, much=1.0):
    """Lays the toes flat, or part of the way, where the ball of the foot is on the floor with the heel up."""
    middle = Vector(BONES["Hips"][1])
    for side in ("Left", "Right"):
        at = middle + hips + way["Hips"] @ (Vector(BONES[side + "UpLeg"][1]) - middle)
        for part in ("UpLeg", "Leg", "Foot"):
            at += way[side + part] @ (Vector(BONES[side + part][2]) - Vector(BONES[side + part][1]))
        toes = Vector(BONES[side + "ToeBase"][2]) - Vector(BONES[side + "ToeBase"][1])
        now = way[side + "Foot"] @ toes
        flat = Vector((now.x, now.y, 0.0))
        down = much * min(1.0, max(0.0, (0.20 - at.z) / 0.14))
        if now.z < 0 and flat.length > 0.01 and down > 0:
            level = Quaternion().slerp(now.rotation_difference(flat), down)
            way[side + "ToeBase"] = level @ way[side + "Foot"]


def key(rig, frame, pose, settled=False):
    """Settled, the toes lie on the floor: wholly if it is True, and as much as it says if it is a number."""
    way, hips = solve(pose)
    if settled:
        bend_toes(way, hips, float(settled))
    bones = rig.data.bones
    for name in ORDER:
        bone = rig.pose.bones[name]
        bone.rotation_mode = "QUATERNION"
        rest = bones[name].matrix_local.to_quaternion()
        parent = BONES[name][0]
        carried = way[parent] if parent else Quaternion()
        turn = rest.inverted() @ carried.inverted() @ way[name] @ rest
        last = bone.get("last")
        if last is not None and Quaternion(last).dot(turn) < 0:
            turn.negate()
        bone["last"] = tuple(turn)
        bone.rotation_quaternion = turn
        bone.keyframe_insert("rotation_quaternion", frame=frame)
    root = rig.pose.bones["Hips"]
    root.location = bones["Hips"].matrix_local.to_quaternion().inverted() @ hips
    root.keyframe_insert("location", frame=frame)


def ease(rig, loops):
    """Eases every key. Parts arriving one after another is overlap.py's work, not done here."""
    for curve in rig.animation_data.action.fcurves:
        for point in curve.keyframe_points:
            point.interpolation = "BEZIER"
            point.handle_left_type = point.handle_right_type = "AUTO_CLAMPED"
        if loops:
            curve.modifiers.new("CYCLES")


def afloat(name):
    """A swimming clip with its overlap put in (overlap.py), rising and falling as it goes."""
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import overlap
    loops, keys = CLIPS[name]
    whole, pose = [], dict(REST)
    for i, (frame, change) in enumerate(keys):
        pose = dict(pose, **(change or {}))
        x, y, z = pose["hips"]
        bob = 0.0 if i in (0, len(keys) - 1) else 0.014 * (-1) ** i
        whole.append((frame, dict(pose, hips=(x, y, z + bob))))
    return loops, overlap.settle(whole, loops, None, overlap.AFLOAT)


def make(name, out):
    loops, keys = afloat(name) if name.startswith("Swim_") else CLIPS[name]
    rig = build_rig()
    rig.animation_data_create()
    action = bpy.data.actions.new(name)
    rig.animation_data.action = action
    pose = dict(REST)
    for i, (frame, change) in enumerate(keys):
        pose = dict(pose, **(change or {}))
        # The hips always move a little. Godot drops a track that never does
        # when it imports the clip, and the body then keeps the height of
        # whatever it was playing before.
        x, y, z = pose["hips"]
        bob = 0.0 if i in (0, len(keys) - 1) or name in SETTLED or name.startswith("Swim_") else 0.014 * (-1) ** i
        key(rig, frame, dict(pose, hips=(x, y, z + bob)), name in SETTLED)
    length = keys[-1][0]
    ease(rig, loops)
    for bone in rig.pose.bones:
        if "last" in bone:
            del bone["last"]
    scene = bpy.context.scene
    scene.frame_start, scene.frame_end = 0, length
    path = os.path.join(out, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_animations=True,
                              export_frame_range=True, export_force_sampling=True,
                              export_animation_mode="ACTIONS", export_yup=True)
    print("CLIP", name, length, "frames", path)


def main():
    words = sys.argv[sys.argv.index("--") + 1:]
    out = os.path.abspath(words[0])
    os.makedirs(out, exist_ok=True)
    for name in words[1:] or CLIPS:
        make(name, out)


if __name__ == "__main__":
    main()
