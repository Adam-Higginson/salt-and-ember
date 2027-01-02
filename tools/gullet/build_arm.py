"""The Gullet's long arm (#1180): the one that slams, sweeps and sticks. It is our own shape, so it
is committed:

    blender -b -P tools/gullet/build_arm.py -- [--blend somewhere/arm.blend]

Writes assets/placeholder/gullet/arm.glb. It lies along Blender's +Y (Godot's -Z) from the edge of
the water, LONG metres, on the deck at z = 0. GulletTendril's hits follow that straight line, so
every clip is back on it the moment a blow counts. A pose is how steeply each part of it climbs.
"""
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector

OUT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "placeholder", "gullet"))
LONG, THICK, JOINTS, FPS = 21.0, 0.78, 26, 30
SHARES = [j / JOINTS for j in range(JOINTS)]


def mix(points, s):
    """A line through (share, value) points, eased."""
    for (a, p), (b, q) in zip(points, points[1:]):
        if s <= b:
            t = max(0.0, (s - a) / (b - a))
            return p + (q - p) * t * t * (3 - 2 * t)
    return points[-1][1]


def shape(climb, sink=0.0, side=((0, 0), (1, 0))):
    return ([mix(climb, s) for s in SHARES], sink, [mix(side, s) for s in SHARES])


UNDER = shape([(0, 30), (0.3, 5), (1, 0)], -9.0)
# Rolled up as it comes, so that what breaks the water is a coil and not a pole.
COMING = shape([(0, 66), (0.3, 116), (0.6, 205), (0.85, 315), (1, 405)], -9.0, [(0, 0), (0.1, 9), (0.26, -13), (0.46, 20), (0.7, 26), (1, -30)])
LYING = shape([(0, 9), (0.1, -4), (0.25, 0), (1, 0)])
# Hooked over to one side as well as back, or from in front of it there is only a post.
REARED = shape([(0, 72), (0.3, 86), (0.62, 128), (0.85, 200), (1, 285)], 0.0, [(0, 0), (0.1, 9), (0.26, -13), (0.46, 20), (0.7, 26), (1, -60)])
POISED = shape([(0, 80), (0.3, 100), (0.62, 146), (0.85, 190), (1, 236)], 0.6, [(0, 0), (0.1, 15), (0.26, -22), (0.46, 27), (0.7, 30), (1, -75)])
BACK = shape([(0, 84), (0.3, 105), (0.62, 152), (0.85, 196), (1, 244)], 0.7, [(0, 0), (0.1, 18), (0.26, -26), (0.46, 30), (0.7, 32), (1, -80)])
WHIP_A = shape([(0, 42), (0.35, 74), (0.7, 120), (1, 176)], 0.2)
WHIP_B = shape([(0, 14), (0.35, 26), (0.7, 62), (1, 112)])
SPLASH = shape([(0, 14), (0.12, -7), (0.35, 9), (0.55, -9), (0.78, 22), (1, 58)])
# It lies as it fell, not ruled. The middle of it is still on the line.
RESTS = shape([(0, 9), (0.1, -4), (0.25, 0), (1, 0)], 0.0, [(0, 0), (0.25, 5), (0.5, -5), (0.75, 7), (1, -22)])
CUT = shape([(0, 20), (0.16, 2), (0.34, 24), (0.5, -28), (0.66, 16), (0.8, 34), (1, 70)], 0.1, [(0, 0), (0.4, 8), (0.7, -14), (1, 20)])
HELD = shape([(0, 20), (0.16, 4), (0.4, -9), (0.6, 3), (0.8, -10), (1, -16)])
TUG = shape([(0, 40), (0.16, 17), (0.4, -21), (0.6, -4), (0.8, -14), (1, -16)], 0.3, [(0, 0), (0.25, 10), (0.5, -13), (0.75, 9), (1, 0)])
TUG_B = shape([(0, 31), (0.16, 12), (0.4, -16), (0.6, -2), (0.8, -12), (1, -16)], 0.2, [(0, 0), (0.25, -8), (0.5, 10), (0.75, -7), (1, 0)])
SLIPS = shape([(0, 13), (0.16, -2), (0.4, 3), (0.6, -5), (0.8, -6), (1, -16)], 0.0, [(0, 0), (0.25, -4), (0.5, 6), (0.75, -4), (1, 0)])
HURT = shape([(0, 70), (0.3, 120), (0.6, 210), (0.85, 330), (1, 420)], 0.2, [(0, 0), (0.12, 16), (0.28, -24), (0.48, 22), (0.72, 26), (1, -30)])
GONE_CURLED = shape([(0, 74), (0.3, 130), (0.6, 230), (0.85, 350), (1, 440)], -15.0, [(0, 0), (0.12, 14), (0.28, -20), (0.48, 20), (0.72, 24), (1, -30)])
SWUNG = [shape([(0, 12), (0.15, -4), (0.4, 0), (1, 2)], 0.0, [(0, 0), (0.2, -8 * d), (0.6, -26 * d), (1, -52 * d)]) for d in (1, -1)]
# All of it from where it crosses the edge up off the floor like a raised scythe, hooked at the top, near enough to the middle to be seen.
COILED = [shape([(0, 20), (0.14, 10), (0.24, 26), (0.36, 62), (0.5, 92), (0.64, 138), (0.8, 205), (1, 300)], 0.1, [(0, 0), (0.25, 10 * d), (0.6, 24 * d), (1, 30 * d)]) for d in (1, -1)]
TRAILED = [shape([(0, 12), (0.15, -4), (0.4, 0), (1, 0)], 0.0, [(0, 0), (0.3, 7 * d), (0.7, 20 * d), (1, 34 * d)]) for d in (1, -1)]

# The root comes up first, with the end of it still lying on the stone. Then it rolls up from the tip and goes under.
DRAGS = shape([(0, 24), (0.25, 9), (0.5, -12), (0.72, -15), (1, -12)], 0.0, [(0, 0), (0.25, 10), (0.5, -12), (0.75, 14), (1, -34)])
PEELS = shape([(0, 27), (0.22, 5), (0.42, -11), (0.6, 2), (0.78, 70), (1, 200)], -0.3, [(0, 0), (0.22, 14), (0.45, -18), (0.72, 18), (1, -30)])
ROLLS = shape([(0, 28), (0.22, 6), (0.42, 12), (0.68, 118), (1, 320)], -0.9, [(0, 0), (0.22, 16), (0.45, -20), (0.72, 18), (1, -26)])

# name: (seconds, [(time, pose, ease)], how much it writhes)
CLIPS = {
    "slam_warns": (1.35, [(0, COMING, 1), (0.62, REARED, 0), (1.12, POISED, 2), (1.35, BACK, 2)], 1.5),
    "slams": (0.9, [(0, BACK, 2), (0.05, WHIP_A, 2), (0.11, WHIP_B, 1), (0.16, LYING, 1), (0.27, SPLASH, 0), (0.42, LYING, 1), (0.62, RESTS, 2), (0.9, RESTS, 2)], 0.12),
    "stuck": (1.3, [(0, HELD, 2), (0.56, TUG, 2), (0.64, TUG, 2), (0.76, SLIPS, 1), (1.06, TUG_B, 2), (1.16, SLIPS, 1), (1.3, HELD, 2)], 0.5),
    "flinch": (0.34, [(0, HELD, 2), (0.07, CUT, 0), (0.14, CUT, 2), (0.34, HELD, 2)], 0.0),
    "hurt": (1.1, [(0, HELD, 2), (0.22, HURT, 0), (0.5, HURT, 2), (1.1, GONE_CURLED, 1)], 1.0),
    "leaves": (1.1, [(0, RESTS, 2), (0.2, DRAGS, 2), (0.52, PEELS, 2), (0.84, ROLLS, 2), (1.1, GONE_CURLED, 1)], 0.5),
}
for i, side in enumerate("lr"):
    CLIPS["sweep_warns_" + side] = (1.25, [(0, UNDER, 1), (0.48, COILED[i], 0), (1.25, COILED[i], 2)], 0.8)
    CLIPS["sweeps_" + side] = (1.55, [(0, COILED[i], 2), (0.14, SWUNG[i], 1), (0.85, SWUNG[i], 2), (1.25, TRAILED[i], 0), (1.55, LYING, 2)], 0.25)


def at(keys, t):
    for (a, p, _), (b, q, how) in zip(keys, keys[1:]):
        if t <= b:
            u = (t - a) / (b - a)
            u = 1 - (1 - u) ** 2.4 if how == 0 else u ** 1.9 if how == 1 else u * u * (3 - 2 * u)
            return ([x + (y - x) * u for x, y in zip(p[0], q[0])], p[1] + (q[1] - p[1]) * u, [x + (y - x) * u for x, y in zip(p[2], q[2])])
    return keys[-1][1]


def thick(s):
    """Stout where it leaves the water, and no more than knee high where it crosses the dais."""
    return THICK * (0.06 + 0.94 * (1 - s) ** 1.35)


def build():
    sides, rings = 16, JOINTS * 4 + 1
    verts, faces = [], []
    # A length behind the root, that goes on down into the water however it stands.
    back = 6
    for i in range(back, 0, -1):
        for k in range(sides):
            a = math.tau * k / sides
            verts.append((math.cos(a) * THICK, -1.1 * i, math.sin(a) * THICK * 0.8 + 0.72 - 0.035 * i * i))
    for i in range(rings):
        s = i / (rings - 1)
        r = thick(s)
        if i == rings - 1:
            r = 0.02
        for k in range(sides):
            a = math.tau * k / sides
            # Flat underneath, where the suckers are, with a low keel along its back.
            x, z = math.cos(a) * r, math.sin(a) * r * (0.86 if math.sin(a) > 0 else 0.7)
            z += 0.1 * r * max(0, math.sin(a)) ** 8
            verts.append((x, s * LONG, z + 0.5 * (1 - s) ** 1.6 + 0.1))
    rings += back
    for i in range(rings - 1):
        for k in range(sides):
            j = (k + 1) % sides
            faces.append((i * sides + k, (i + 1) * sides + k, (i + 1) * sides + j, i * sides + j))
    mesh = bpy.data.meshes.new("Arm")
    mesh.from_pydata(verts, [], faces)
    uv = mesh.uv_layers.new(name="UVMap").data
    for p in mesh.polygons:
        p.use_smooth = True
        i, k = divmod(p.index, sides)
        for loop, (u, v) in zip(p.loop_indices, ((k, i), (k, i + 1), (k + 1, i + 1), (k + 1, i))):
            uv[loop].uv = (u / sides, (v - back) / (rings - 1 - back) * LONG)
    skin = bpy.data.materials.new("Feeler")
    skin.use_nodes = True
    mesh.materials.append(skin)
    body = bpy.data.objects.new("Arm", mesh)
    # Two rows of suckers under it.
    bits_v, bits_f = [], []
    for i in range(46):
        s = 0.1 + 0.86 * i / 46
        r = thick(s)
        for d in (-1, 1):
            c = Vector((d * r * 0.42, s * LONG, 0.5 * (1 - s) ** 1.6 + 0.1 - r * 0.66))
            first = len(bits_v)
            for ring, (w, z) in enumerate(((0.3, 0.02), (0.26, -0.09), (0.13, -0.09), (0.1, -0.01))):
                for k in range(10):
                    a = math.tau * k / 10
                    bits_v.append(c + Vector((math.cos(a) * r * w, math.sin(a) * r * w, z * r * 1.5)))
            for ring in range(3):
                for k in range(10):
                    j = (k + 1) % 10
                    bits_f.append((first + ring * 10 + k, first + ring * 10 + j, first + ring * 10 + 10 + j, first + ring * 10 + 10 + k))
    cups = bpy.data.meshes.new("Cups")
    cups.from_pydata(bits_v, [], bits_f)
    cups.uv_layers.new(name="UVMap")
    pale = bpy.data.materials.new("Cups")
    pale.use_nodes = True
    pale.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.45, 0.4, 0.46, 1)
    cups.materials.append(pale)
    under = bpy.data.objects.new("Cups", cups)
    rig = bpy.data.objects.new("Rig", bpy.data.armatures.new("Rig"))
    for o in (body, under, rig):
        bpy.context.scene.collection.objects.link(o)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    last = None
    for j in range(JOINTS):
        b = rig.data.edit_bones.new(f"link_{j:02d}")
        b.head = (0, j * LONG / JOINTS, 0.5 * (1 - j / JOINTS) ** 1.6 + 0.1)
        b.tail = b.head + Vector((0, 0.5, 0))
        b.roll = 0
        b.parent = last
        last = b
    bpy.ops.object.mode_set(mode="OBJECT")
    for o in (body, under):
        y = np.array([v.co.y for v in o.data.vertices]) / LONG * JOINTS - 0.5
        for j in range(JOINTS):
            g = o.vertex_groups.new(name=f"link_{j:02d}")
            w = np.clip(1 - abs(np.clip(y, 0, JOINTS - 1) - j), 0, 1)
            for i in np.nonzero(w > 0.002)[0]:
                g.add([int(i)], float(w[i]), "REPLACE")
        o.parent = rig
        o.modifiers.new("rig", "ARMATURE").object = rig
    return rig


def animate(rig):
    rig.animation_data_create()
    for b in rig.pose.bones:
        b.rotation_mode = "XYZ"
    for name, (seconds, keys, writhe) in CLIPS.items():
        action = bpy.data.actions.new(name)
        rig.animation_data.action = action
        for frame in range(round(seconds * FPS) + 1):
            t = min(frame / FPS, seconds)
            climb, sink, side = at(keys, t)
            # It writhes along its length, and is still at both ends of every clip.
            calm = math.sin(math.pi * t / seconds) ** 0.6 if 0 < t < seconds else 0.0
            up = [c + writhe * calm * 7 * s * math.sin(9 * s - t * 7) for c, s in zip(climb, SHARES)]
            out = [c + writhe * calm * 9 * s * math.sin(7 * s - t * 5 + 1) for c, s in zip(side, SHARES)]
            for j, b in enumerate(rig.pose.bones):
                b.rotation_euler = (math.radians(up[j] - (up[j - 1] if j else 0)), 0, math.radians(out[j] - (out[j - 1] if j else 0)))
                b.keyframe_insert("rotation_euler", frame=frame)
            root = rig.pose.bones[0]
            root.location = (0, 0, sink)
            root.keyframe_insert("location", frame=frame)
        track = rig.animation_data.nla_tracks.new()
        track.name = name
        track.strips.new(name, 0, action)
        rig.animation_data.action = None


bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.scene.render.fps = FPS
made = build()
animate(made)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "arm.glb"), export_format="GLB", export_animation_mode="NLA_TRACKS",
                          export_force_sampling=True, export_optimize_animation_size=True)
if "--blend" in sys.argv:
    bpy.ops.wm.save_as_mainfile(filepath=sys.argv[sys.argv.index("--blend") + 1])
