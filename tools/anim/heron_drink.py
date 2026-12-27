"""The captain drinking at the water butt the way a heron does (#1006): beak in, then his head
back to let it run down. Made here in Blender, on his own idle, so his feet never shift.

    blender -b --factory-startup --python tools/anim/heron_drink.py -- OUT_FOLDER

Writes heron_drink.glb: the skeleton and the movement only, as heron_clips.py does, whose place
for them (assets/placeholder/ship/) is public. It fits the upper deck's butt from the mark
Marks/WaterButt: BUTT is where its water and rim are from there.
"""

import math
import os
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import grave_clips as G  # noqa: E402
import climb_clips as C  # noqa: E402
import heron_clips as H  # noqa: E402

HERON = "assets/third_party/meshy/heron/heron.glb"
IDLE = "Long_Breathe_and_Look_Around"
SIZE = 1.2105  # how much bigger the game draws him
# Metres in the game, from his mark: up, and how far in front of him.
BUTT = dict(water=0.85, near=0.54, rim=0.98)
BEAK = Vector((-0.004, -0.183, 1.547))  # its tip, in the rest pose
SECONDS = 8.8
SPINE = ("Spine02", "Spine01", "Spine")

# He faces -y and his left is +x. Degrees on top of his idle: `tip` at the hips, `bend` over the
# back, `nod` over neck and head (down is +), `turn`, `loll`. `y` `z` move his hips, in metres on
# the rig. `rest` is how far his wings are to the rim.
START = dict(tip=0, bend=0, nod=0, turn=0, loll=0, y=0.0, z=0.0, rest=0.0)
OVER = dict(tip=25, bend=54, nod=-7, turn=0, y=-0.11, z=-0.068, rest=1.0)  # his beak clears the rim
# More from his back than his hips: tipped right over, you see up his coat.
DOWN = dict(tip=34, bend=62, nod=-11, y=-0.165, z=-0.166, rest=1.0)
UP = dict(tip=8, bend=-2, nod=-46, y=-0.005, z=-0.015, rest=1.0)
KEYS = [  # seconds, and what has changed since the last
    (0.0, {}),
    (0.45, dict(tip=-2, bend=-3, nod=9, turn=4, y=0.012)),  # he eyes it
    (1.1, dict(tip=9, bend=25, nod=10, turn=0, y=-0.035, z=-0.025, rest=1.0)),
    (1.6, OVER),
    (2.0, DOWN),
    (2.25, dict(tip=35, bend=65, nod=-17)),  # a scoop
    (2.5, dict(DOWN)),
    (2.85, OVER),
    (3.5, UP),
    (3.9, dict(nod=-51, bend=-4, loll=2)),
    (4.4, dict(nod=-42, bend=-1, loll=-1)),
    (4.95, dict(OVER, loll=0)),
    (5.3, DOWN),
    (5.5, dict(tip=35, bend=65, nod=-17)),
    (5.75, DOWN),
    (6.1, OVER),
    (6.75, dict(UP, nod=-49)),
    (7.25, dict(nod=-43, rest=0.85)),
    (7.95, dict(tip=2, bend=3, nod=6, y=0.005, z=-0.008, rest=0.15)),  # and that's better
    (SECONDS, START),
]


def standing():
    """His rig, and where every bone is and how it is turned as his idle begins."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.abspath(HERON), bone_heuristic="BLENDER")
    rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    for track in rig.animation_data.nla_tracks:
        track.mute = True
    action = next(a for a in bpy.data.actions if IDLE in a.name)
    rig.animation_data.action = action
    rig.animation_data.action_slot = action.slots[0]
    bpy.context.scene.frame_set(0)
    bpy.context.view_layer.update()
    at = {b.name: b.matrix.translation / H.CM for b in rig.pose.bones}
    way = {b.name: b.matrix.to_quaternion() for b in rig.pose.bones}
    head = rig.data.bones["Head"].matrix_local
    beak = rig.pose.bones["Head"].matrix @ (head.inverted() @ (BEAK * H.CM)) / H.CM
    rig.animation_data_clear()
    for each in list(bpy.data.actions):
        bpy.data.actions.remove(each)
    G.BONES.clear()
    for bone in rig.data.bones:
        G.BONES[bone.name] = (bone.parent.name if bone.parent else None, (0, 0, 0), (0, 0, 0))
    G.ORDER[:] = list(G.BONES)
    return rig, at, way, beak


def pose_at(t):
    whole, line = dict(START), []
    for at, change in KEYS:
        whole = dict(whole, **change)
        line.append((at, whole))
    late = {"nod": 0.07, "turn": 0.05, "loll": 0.09, "rest": 0.04}  # each part a little after the last
    pose = {k: C.along([(at, p[k]) for at, p in line], max(t - late.get(k, 0.0), 0.0))[0]
            for k in START}
    # Each mouthful goes down him.
    for swallow in (3.75, 4.2, 6.95):
        gulp = H.swell(t, swallow, 0.34)
        pose["nod"] += 5.0 * gulp
        pose["bend"] += 1.5 * gulp
    pose["turn"] += 5.0 * H.swell(t, 7.5, 0.8) * math.sin(2 * math.pi * 3.0 * t)  # the drops off his beak
    # The late parts still end where his idle begins.
    left = min(max((SECONDS - t) / 0.5, 0), 1)
    for name in late:
        pose[name] = START[name] + (pose[name] - START[name]) * left * left * (3 - 2 * left)
    pose["rest"] = min(max(pose["rest"], 0), 1)
    return pose


def solved(pose, at, way, beak):
    """How every bone is turned, where the hips are, and where that puts his beak."""
    x, y, z = (1, 0, 0), (0, 1, 0), (0, 0, 1)
    added = {"Hips": G.turned(x, pose["tip"])}
    for name in SPINE:
        added[name] = added[G.BONES[name][0]] @ G.turned(x, pose["bend"] / 3)
    half = G.turned(z, pose["turn"] / 2) @ G.turned(y, pose["loll"] / 2) @ G.turned(x, pose["nod"] / 2)
    added["neck"] = added["Spine"] @ half
    added["Head"] = added["neck"] @ half
    place = {"Hips": at["Hips"] + Vector((0, pose["y"], pose["z"]))}
    for name in G.ORDER[1:]:
        parent = G.BONES[name][0]
        added.setdefault(name, added[parent])
        place[name] = place[parent] + added[parent] @ (at[name] - at[parent])
    for side, x_side in (("Left", 1), ("Right", -1)):
        limb = [side + n for n in ("UpLeg", "Leg", "Foot")]
        bend_limb(limb, at[limb[2]], at[limb[1]] - (at[limb[0]] + at[limb[2]]) / 2, added, place, at)
        for name in (side + "Foot", side + "ToeBase"):
            added[name] = Quaternion()
        rim = Vector((0.225 * x_side, -(BUTT["near"] - 0.045) / SIZE, (BUTT["rim"] + 0.05) / SIZE))
        limb = [side + n for n in ("Arm", "ForeArm", "Hand")]
        ease = pose["rest"] ** 2 * (3 - 2 * pose["rest"])
        goal = place[limb[2]].lerp(rim, ease)
        goal.z += 0.05 * math.sin(math.pi * ease)  # up and over the edge
        out = place[limb[1]] - (place[limb[0]] + place[limb[2]]) / 2
        out = out.normalized().lerp(Vector((x_side, 0.55, 0.1)).normalized(), ease)
        carried = added[limb[2]]
        bend_limb(limb, goal, out, added, place, at)
        feathers = (at[limb[2]] - at[limb[1]]).normalized()
        over = Vector((0.12 * x_side, -0.9, -0.42)).normalized()
        added[limb[2]] = carried.slerp((carried @ feathers).rotation_difference(over) @ carried, ease)
    turns = {name: added[name] @ way[name] for name in G.ORDER}
    return turns, place, place["Head"] + added["Head"] @ (beak - at["Head"])


def bend_limb(limb, goal, pole, added, place, at):
    """Turns a limb's two halves to put its end on goal."""
    top, joint, end = limb
    first, second = at[joint] - at[top], at[end] - at[joint]
    a, b = C.bent(place[top], goal, first.length, second.length, pole)
    now = added[top] @ first
    added[top] = now.rotation_difference(a) @ added[top]
    now = added[top] @ second
    added[joint] = now.rotation_difference(b) @ added[top]
    place[joint] = place[top] + a * first.length
    place[end] = place[joint] + b * second.length


def key(rig, frame, turns, hips):
    for name in G.ORDER:
        bone = rig.pose.bones[name]
        bone.rotation_mode = "QUATERNION"
        parent = bone.parent
        rest = bone.bone.matrix_local.to_quaternion()
        carried = turns[parent.name] @ parent.bone.matrix_local.to_quaternion().inverted() if parent else Quaternion()
        turn = rest.inverted() @ carried.inverted() @ turns[name]
        last = bone.get("last")
        if last is not None and Quaternion(last).dot(turn) < 0:
            turn.negate()
        bone["last"] = tuple(turn)
        bone.rotation_quaternion = turn
        bone.keyframe_insert("rotation_quaternion", frame=frame)
    root = rig.pose.bones["Hips"]
    root.location = root.bone.matrix_local.to_quaternion().inverted() @ (hips * H.CM - root.bone.head_local)
    root.keyframe_insert("location", frame=frame)


def main(out):
    rig, at, way, beak = standing()
    rig.animation_data_create()
    rig.animation_data.action = bpy.data.actions.new("Drink")
    length = round(SECONDS * G.FPS)
    for frame in range(length + 1):
        t = frame / G.FPS
        turns, place, tip = solved(pose_at(t), at, way, beak)
        key(rig, frame, turns, place["Hips"])
        if frame % 6 == 0:
            print("BEAK %.2f s: %.3f up, %.3f in front (water %.2f)" % (t, tip.z * SIZE, -tip.y * SIZE, BUTT["water"]))
    scene = bpy.context.scene
    scene.frame_start, scene.frame_end = 0, length
    H.bare(rig)
    for bone in rig.pose.bones:
        if "last" in bone:
            del bone["last"]
    scene.render.fps = G.FPS
    path = os.path.join(out, "heron_drink.glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_animations=True, export_frame_range=True,
                              export_force_sampling=True, export_animation_mode="ACTIONS", export_yup=True)
    print("CLIP Drink", length, "frames", path)


if __name__ == "__main__":
    main(os.path.abspath(sys.argv[sys.argv.index("--") + 1]))
