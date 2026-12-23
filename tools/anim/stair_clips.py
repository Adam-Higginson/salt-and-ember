"""The twins' climb and descent on stairs, made here in Blender (no bought clips).

    blender -b --python tools/anim/stair_clips.py -- data/art/stair_moves.tres [BLEND_OUT]

Each clip is one cycle of two steps on a staircase that stays still while the body goes by, on
the spot. The left foot comes down a quarter of the way through and the right at three quarters,
as in Walk and Jog_Fwd, so footsteps sound on time. In the game `scripts/art/stair_feet.gd` moves
the boots onto the real treads, whatever the staircase: what it takes from here is everything
else, the weight, the lean, the arms and how each foot rolls.

    Stairs_Up_Run      two treads at a time, springing off each
    Stairs_Up_Walk     one at a time
    Stairs_Down_Run    trotting down, arms out for balance
    Stairs_Down_Walk   one at a time, weight held back

Then have Godot save it again its own way, or a test fails:

    godot_console.exe --headless --path . -s res://tools/anim/save_stair_moves.gd

It writes a Godot AnimationLibrary for any skeleton with Godot's humanoid bone names and rests.
BLEND_OUT also keeps the .blend, to scrub through and look at.

The curves are lists of (phase, value) keys that go round, eased between. A leg's own phase is 0
as it lands. Angles are in degrees, lengths in metres on a child 1.35 m tall.
"""

import math
import os
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector

FRAMES = 32
HIPS_REST = 0.7
# Each joint at rest as the player stands: x to the right, y up, -z ahead. Then its rest turn
# (x, y, z, w) in the skeleton's own space, which faces +z.
S = math.sqrt(0.5)
JOINTS = {
    "Hips": (None, (0, .70, 0), (0, 0, 0, 1)),
    "Spine": ("Hips", (0, .78, 0), (0, 0, 0, 1)),
    "Chest": ("Spine", (0, .86, 0), (0, 0, 0, 1)),
    "UpperChest": ("Chest", (0, .94, 0), (0, 0, 0, 1)),
    "Neck": ("UpperChest", (0, .98, 0), (0, 0, 0, 1)),
    "Head": ("Neck", (0, 1.06, 0), (0, 0, 0, 1)),
}
for side, x, sh, up, lo, hand in (
        ("Left", -1, (.5, .5, .5, -.5), (.5, .5, -.5, .5), (0, 0, -S, S), (.5, .5, -.5, .5)),
        ("Right", 1, (.5, -.5, -.5, -.5), (.5, -.5, .5, .5), (0, 0, S, S), (.5, -.5, .5, .5))):
    JOINTS.update({
        side + "Shoulder": ("UpperChest", (.02 * x, .955, 0), sh),
        side + "UpperArm": (side + "Shoulder", (.105 * x, .955, .014), up),
        side + "LowerArm": (side + "UpperArm", (.275 * x, .955, .014), lo),
        side + "Hand": (side + "LowerArm", (.445 * x, .955, .014), hand),
        side + "UpperLeg": ("Hips", (.066 * x, .625, .007), (0, 0, 1, 0)),
        side + "LowerLeg": (side + "UpperLeg", (.094 * x, .33, -.03), (1, 0, 0, 0)),
        side + "Foot": (side + "LowerLeg", (.12 * x, .023, .018), (0, S, S, 0)),
        side + "Toes": (side + "Foot", (.12 * x, .023, -.097), (S, 0, 0, S)),
    })
BALL = .041

# going, rise: one step of the staircase the clip is made on. down: which way.
CLIPS = {
    "Stairs_Up_Run": dict(
        length=.52, slope=.70, lead=.25, duty=.40, wide=.075, hop=.05,
        hips=[(0, .565), (.10, .553), (.34, .60), (.42, .607), (.5, .565)],
        lean=[(0, 17), (.12, 19), (.36, 13), (.5, 17)],
        pitch=[(0, 6), (.07, 0), (.17, 2), (.30, 26), (.40, 48), (.50, 50), (.68, 24), (.86, 2), (.95, 3)],
        thigh_yaw=4, roll=5, yaw=9, chest=-15, sway=.018,
        arm=[(0, -32), (.12, -37), (.5, 20), (.62, 25)], elbow=[(0, 72), (.12, 62), (.56, 84)],
        out=15, nod=-9, shrug=4),
    "Stairs_Up_Walk": dict(
        length=.26, slope=.70, lead=.15, duty=.60, wide=.07, hop=.045,
        hips=[(0, .555), (.10, .55), (.36, .59), (.5, .555)],
        lean=[(0, 11), (.14, 12.5), (.38, 8), (.5, 11)],
        pitch=[(0, -2), (.08, 0), (.36, 1), (.50, 20), (.60, 38), (.72, 30), (.88, 2), (.96, -3)],
        thigh_yaw=3, roll=4, yaw=5, chest=-9, sway=.02,
        arm=[(0, -19), (.1, -21), (.5, 19), (.6, 21)], elbow=[(0, 24), (.1, 20), (.56, 40)],
        out=10, nod=-6, shrug=1),
    "Stairs_Down_Run": dict(
        length=.52, slope=-.70, lead=.20, duty=.42, wide=.08, hop=.05,
        hips=[(0, .55), (.13, .50), (.30, .535), (.42, .575), (.5, .55)],
        lean=[(0, 4), (.14, 8), (.36, 2), (.5, 4)],
        pitch=[(0, 24), (.08, 3), (.16, 0), (.28, 14), (.42, 46), (.54, 40), (.72, 4), (.88, 12), (.96, 24)],
        thigh_yaw=6, roll=5, yaw=7, chest=-11, sway=.02,
        arm=[(0, -24), (.12, -28), (.5, 14), (.62, 17)], elbow=[(0, 50), (.12, 44), (.56, 60)],
        out=34, nod=9, shrug=7),
    "Stairs_Down_Walk": dict(
        length=.26, slope=-.70, lead=.12, duty=.60, wide=.07, hop=.035,
        hips=[(0, .575), (.13, .55), (.34, .575), (.44, .585), (.5, .575)],
        lean=[(0, 1), (.14, 4), (.38, 0), (.5, 1)],
        pitch=[(0, 18), (.09, 2), (.2, 0), (.42, 8), (.60, 34), (.72, 20), (.86, 6), (.95, 16)],
        thigh_yaw=4, roll=4, yaw=4, chest=-7, sway=.022,
        arm=[(0, -13), (.1, -15), (.5, 12), (.6, 14)], elbow=[(0, 24), (.1, 21), (.56, 34)],
        out=17, nod=11, shrug=2),
}


def curve(keys, at, round_=1.0):
    """The value at phase `at` of keys that go round, easing evenly through each."""
    at %= round_
    n = len(keys)
    spread = [(t + round_ * k, v) for k in (-1, 0, 1) for t, v in keys]
    i = max(j for j, (t, _) in enumerate(spread[:2 * n + 1]) if t <= at)
    (t0, a), (t1, b), (t2, c), (t3, d) = spread[i - 1:i + 3] if i else [spread[0]] * 2 + spread[1:3]
    u = (at - t1) / (t2 - t1)
    m1, m2 = (c - a) / (t2 - t0) * (t2 - t1), (d - b) / (t3 - t1) * (t2 - t1)
    if (b - a) * (c - b) <= 0:
        m1 = 0
    if (c - b) * (d - c) <= 0:
        m2 = 0
    return (2 * u**3 - 3 * u**2 + 1) * b + (u**3 - 2 * u**2 + u) * m1 \
        + (3 * u**2 - 2 * u**3) * c + (u**3 - u**2) * m2


def smooth(a, b, x):
    x = min(1, max(0, (x - a) / (b - a)))
    return x * x * (3 - 2 * x)


def b(v):
    """Godot's axes to Blender's."""
    return Vector((v[0], -v[2], v[1]))


def turn(axis, degrees):
    """A turn about a Godot axis, in Blender's space. x + tips back, y + turns left, z + rolls left."""
    return Quaternion(b(axis), math.radians(degrees))


def ball_at(c, q):
    """Where a foot's ball is from the body (ahead, up from the line of the treads), `q` since it landed."""
    cycle = 2 * c["length"]
    start = c["lead"] - c["duty"] * cycle
    if q < c["duty"]:
        ahead = c["lead"] - q * cycle
        return ahead, ahead * c["slope"]
    u = (q - c["duty"]) / (1 - c["duty"])
    # Still on the staircase as the body goes by, then over to the next tread.
    going = start + cycle * smooth(0, 1, u)
    ahead = going - u * (1 - c["duty"]) * cycle
    rising = c["slope"] > 0
    climb = smooth(0, .7, u) if rising else smooth(.3, 1, u)
    height = (start + cycle * climb - u * (1 - c["duty"]) * cycle) * c["slope"]
    return ahead, height + c["hop"] * math.sin(math.pi * u)


def build(rig_name):
    data = bpy.data.armatures.new(rig_name)
    rig = bpy.data.objects.new(rig_name, data)
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    made = {}
    for name, (parent, at, _) in JOINTS.items():
        bone = data.edit_bones.new(name)
        bone.head = b(at)
        child = next((j for j, v in JOINTS.items() if v[0] == name and "Shoulder" not in j), None)
        way = b(JOINTS[child][1]) - bone.head if child else \
            b({"Head": (0, .2, 0), "LeftHand": (-.1, 0, 0), "RightHand": (.1, 0, 0)}.get(name, (0, 0, -.06)))
        bone.tail = bone.head + way
        bone.parent = made.get(parent)
        made[name] = bone
    bpy.ops.object.mode_set(mode="POSE")
    return rig


def pose(c, p):
    """The turn of every bone away from rest and the hips' place, at `p` through the cycle."""
    left, right = (p - .25) % 1, (p - .75) % 1
    # Both steps of a cycle bob and lean alike.
    height = curve(c["hips"], left % .5, .5)
    lean = curve(c["lean"], left % .5, .5)
    swing = math.cos(math.tau * left)
    turns = {}
    # The hip of the leading leg goes forward, and the weight over the one that carries it.
    side = math.sin(math.tau * (left + .03))
    hips = Vector((-c["sway"] * side, .012, height))
    pelvis = turn((0, 1, 0), -c["yaw"] * swing) @ turn((0, 0, 1), -c["roll"] * side) @ turn((1, 0, 0), -lean * .35)
    chest = turn((0, 1, 0), -c["chest"] * swing) @ turn((0, 0, 1), c["roll"] * .5 * side) @ turn((1, 0, 0), -lean)
    turns["Hips"] = pelvis
    for name, share in (("Spine", .35), ("Chest", .7), ("UpperChest", 1.0)):
        turns[name] = pelvis.slerp(chest, share)
    look = turn((1, 0, 0), -c["nod"])
    turns["Neck"] = chest.slerp(look, .5)
    turns["Head"] = look
    for name, x, q in (("Left", -1, left), ("Right", 1, right)):
        # An arm goes with the other leg. Straight down is a quarter turn from rest.
        ahead = curve(c["arm"], q)
        bend = curve(c["elbow"], q)
        hang = turn((0, 0, 1), -x * (90 - c["out"]))
        arm = chest @ turn((1, 0, 0), lean * .6 + ahead) @ hang
        turns[name + "Shoulder"] = chest @ turn((0, 0, 1), x * c["shrug"]) @ turn((0, 1, 0), x * ahead * .12)
        turns[name + "UpperArm"] = arm
        # The elbow folds the forearm up in front, and a little across.
        fold = turn((1, 0, 0), bend) @ turn((0, 1, 0), x * 10)
        turns[name + "LowerArm"] = chest @ turn((1, 0, 0), lean * .6 + ahead) @ fold @ hang
        turns[name + "Hand"] = turns[name + "LowerArm"]
    return hips, turns


def key(rig, c, p, frame):
    """Poses the rig, with both legs reaching for their treads, and keys it."""
    hips, turns = pose(c, p)
    rest = {n: b(v[1]) for n, v in JOINTS.items()}
    at = {"Hips": hips}
    for name, (parent, _, _) in JOINTS.items():
        if parent and "Leg" not in name and "Foot" not in name and "Toes" not in name:
            at[name] = at[parent] + turns[parent] @ (rest[name] - rest[parent])
    for name, x, q in (("Left", -1, (p - .25) % 1), ("Right", 1, (p - .75) % 1)):
        thigh, shin, foot, toes = (name + part for part in ("UpperLeg", "LowerLeg", "Foot", "Toes"))
        ahead, up = ball_at(c, q)
        tip = curve(c["pitch"], q)
        turns[foot] = turn((0, 1, 0), -x * c["thigh_yaw"]) @ turn((1, 0, 0), -tip)
        # On the toes, they stay flat while the heel comes up.
        flat = smooth(0, .1, q) * (1 - smooth(c["duty"], c["duty"] + .12, q))
        turns[toes] = turns[foot].slerp(turn((0, 1, 0), -x * c["thigh_yaw"]), .75 * flat)
        ball = Vector((x * c["wide"], ahead, up + BALL))
        at[foot] = ball - turns[foot] @ (rest[toes] - rest[foot])
        at[thigh] = at["Hips"] + turns["Hips"] @ (rest[thigh] - rest["Hips"])
        one, two = (rest[shin] - rest[thigh]).length, (rest[foot] - rest[shin]).length
        line = at[foot] - at[thigh]
        long = min(line.length, (one + two) * .995)
        if line.length > (one + two) * 1.02:
            print("REACH %s %.2f over by %.3f" % (name, q, line.length - one - two))
        way = line.normalized()
        pole = (turns["Hips"] @ turn((0, 1, 0), -x * c["thigh_yaw"])) @ Vector((0, 1, 0))
        out = (pole - way * pole.dot(way)).normalized()
        along = (one * one - two * two + long * long) / (2 * long)
        at[shin] = at[thigh] + way * along + out * math.sqrt(max(0, one * one - along * along))
        at[foot] = at[thigh] + way * long
        at[toes] = at[foot] + turns[foot] @ (rest[toes] - rest[foot])
        for bone, end in ((thigh, shin), (shin, foot)):
            # Aim the bone, keeping its knee square to the way the leg goes.
            old = (rest[end] - rest[bone]).normalized()
            new = (at[end] - at[bone]).normalized()
            hinge = out.cross(way).normalized()
            ahead0 = Vector((0, 1, 0))
            hinge0 = (ahead0 - old * ahead0.dot(old)).cross(old).normalized()
            m0 = Matrix((old, hinge0, old.cross(hinge0))).transposed()
            hinge = (hinge - new * hinge.dot(new)).normalized()
            m1 = Matrix((new, hinge, new.cross(hinge))).transposed()
            turns[bone] = (m1 @ m0.transposed()).to_quaternion()
    for name in JOINTS:
        bone = rig.pose.bones[name]
        base = rig.data.bones[name].matrix_local
        bone.rotation_mode = "QUATERNION"
        bone.matrix = Matrix.LocRotScale(at[name], turns[name] @ base.to_quaternion(), None)
        bpy.context.view_layer.update()
        bone.keyframe_insert("rotation_quaternion", frame=frame)
        if name == "Hips":
            bone.keyframe_insert("location", frame=frame)


def g(q):
    """A Blender turn in the skeleton's axes, which face +z: half a turn round from JOINTS' places."""
    return Quaternion((q.w, -q.x, q.z, q.y))


def baked(rig, action):
    """Each joint's own turn from its parent at every frame, as Godot keys it, and the hips' places."""
    rig.animation_data.action = action
    turns = {n: [] for n in JOINTS}
    places = []
    for frame in range(FRAMES + 1):
        bpy.context.scene.frame_set(frame)
        world = {}
        for name, (parent, _, rest) in JOINTS.items():
            bone = rig.pose.bones[name]
            away = bone.matrix.to_quaternion() @ rig.data.bones[name].matrix_local.to_quaternion().inverted()
            world[name] = g(away) @ Quaternion((rest[3], rest[0], rest[1], rest[2])).normalized()
            own = world[name] if parent is None else world[parent].inverted() @ world[name]
            if turns[name] and turns[name][-1].dot(own) < 0:
                own.negate()
            turns[name].append(own)
        at = rig.pose.bones["Hips"].head
        places.append((-at.x, at.z, at.y))
    return turns, places


def write(path, clips):
    out = ['[gd_resource type="AnimationLibrary" format=3]', "",
           "; Made by tools/anim/stair_clips.py in Blender. Change it there and run it again.", ""]
    for name, (turns, places) in clips.items():
        out += ['[sub_resource type="Animation" id="%s"]' % name, 'resource_name = "%s"' % name,
                "length = 1.0", "loop_mode = 1", "step = %s" % (1 / FRAMES)]
        tracks = [("position_3d", "Hips", [tuple(v / HIPS_REST for v in p) for p in places])]
        tracks += [("rotation_3d", n, [(q.x, q.y, q.z, q.w) for q in turns[n]]) for n in JOINTS]
        for i, (kind, bone, values) in enumerate(tracks):
            keys = ", ".join("%g, 1, %s" % (f / FRAMES, ", ".join("%.5f" % v for v in value))
                             for f, value in enumerate(values))
            out += ['tracks/%d/type = "%s"' % (i, kind), "tracks/%d/imported = false" % i,
                    "tracks/%d/enabled = true" % i, 'tracks/%d/path = NodePath("%%GeneralSkeleton:%s")' % (i, bone),
                    "tracks/%d/interp = 1" % i, "tracks/%d/loop_wrap = true" % i,
                    "tracks/%d/keys = PackedFloat32Array(%s)" % (i, keys)]
        out.append("")
    out += ["[resource]", "_data = {"]
    out += [",\n".join('&"%s": SubResource("%s")' % (n, n) for n in clips), "}", ""]
    with open(path, "w", newline="\n") as file:
        file.write("\n".join(out))


def main():
    words = sys.argv[sys.argv.index("--") + 1:]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = FRAMES
    bpy.context.scene.frame_end = FRAMES
    rig = build("Twin")
    rig.animation_data_create()
    clips = {}
    for name, c in CLIPS.items():
        action = bpy.data.actions.new(name)
        action.use_fake_user = True
        rig.animation_data.action = action
        for frame in range(FRAMES + 1):
            key(rig, c, frame / FRAMES, frame)
        clips[name] = baked(rig, action)
        print("CLIP", name)
    write(os.path.abspath(words[0]), clips)
    if len(words) > 1:
        bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(words[1]))


main()
