"""Blender -b --factory-startup -P tools/anim/gull_drop.py -- /path/to/drop.blend
Bake blocking and articulated flight carriers only. Meshes and in-place wing,
jaw and claw actions stay in the game's licensed library.
"""
from math import radians, sin, pi
from pathlib import Path
import sys

import bpy
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/placeholder/anims/first_voyage/gull_drop.tres"
FPS = 24
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.fps = FPS
scene.frame_start, scene.frame_end = 0, 20 * FPS
# Godot: +X along the sand towards the meadow, +Z towards the twins.
axis = Matrix.Rotation(-pi / 2, 3, "X")


def marker(name):
    node = bpy.data.objects.new(name, None)
    scene.collection.objects.link(node)
    node.empty_display_type = "SINGLE_ARROW"
    node.empty_display_size = .35
    node.rotation_mode = "YXZ"
    return node


def pose(node, t, x, y, z, yaw, pitch=0, bank=0):
    node.location = (x, -z, y)
    node.rotation_euler = tuple(map(radians, (pitch, -bank, yaw)))
    for prop in ("location", "rotation_euler"):
        node.keyframe_insert(data_path=prop, frame=round(t*FPS))


bird, fish = marker("Flight"), marker("Herring")
# Leave enough lift for the fish to clear the bill before the wing sweeps down.
for key in [
    (0, 2.4, 3.3, 10.1, 198, 10, 8), (1.1, .6, 2.68, 8.7, 205, 12, -6),
    (2.1, -.8, 2.2, 7.35, 192, 16, -20), (3, -1.32, 2.08, 6, 175, 12, -16),
    (4.1, -1.06, 2.28, 3.5, 160, 14, -7), (5.25, -.53, 2.24, 1.44, 159, 15, 6),
    (6.2, .56, 2.32, -.54, 140, 6, 24), (7.4, 1.8, 2.96, -3.8, 183, 5, 35),
    (8.8, -1.6, 3.65, -6, 263, 14, 36), (10.4, -5.8, 3.1, -.6, 330, 21, 22),
    (11.7, -6.2, 2.45, 3.5, 382, 20, 15), (12.9, -3.8, 1.91, 5.26, 439, 15, 7),
    (13.55, -2.11, 1.24, 5.32, 463, -3, 0), (14, -1.67, 1, 5.3, 482),
    (16.35, -1.67, 1, 5.3, 482), (16.7, -1.67, .97, 5.3, 482, 6),
    (17.15, -1.32, 1.58, 4.97, 523, -7), (18.2, -3, 3.21, 2, 588, 4, 23),
    (20, -11, 5.8, .4, 635, 7, 13),
]:
    pose(bird, *key)

# Follow the bill until release. The fish's long axis is local Z.
for f in range(127):
    scene.frame_set(f)
    tip = axis @ (bird.matrix_world @ Vector((-.015, -.31, .29)))
    pose(fish, f/FPS, *tip, 22 + 7*sin(f*.11), 12*sin(f*.31), 8*sin(f*.3))

# Visual slow motion on the last few inches, then two progressively smaller kicks.
start = axis @ fish.location
for f in range(1, 19):
    t = f/18
    point = start.lerp(Vector((0, .065, 0)), t)
    point.y += 2.42*t*(1-t)
    pose(fish, (126+f)/FPS, *point, 28+62*t, 28*sin(pi*t), 80*t)
for key in [
    (6.08, .02, .08, -.03, 94, 4, 90), (6.25, .03, .15, -.06, 103, -19, 77),
    (6.42, .04, .092, -.07, 101, 5, 88), (6.56, .04, .062, -.075, 98, 0, 91),
    (6.94, .04, .063, -.075, 98, 0, 91), (7.12, .06, .23, -.10, 83, 32, 64),
    (7.29, .08, .105, -.12, 74, -10, 97), (7.42, .09, .06, -.13, 77, 0, 92),
    (8.45, .09, .06, -.13, 77, 0, 92), (8.58, .11, .115, -.13, 86, -11, 79),
    (8.75, .12, .06, -.13, 90, 0, 90), (12, .12, .06, -.13, 90, 0, 90),
]:
    pose(fish, *key)
# One last tail kick as Rockclaw dips. The little claw of the licensed Eat
# clip stays outside the midline. The catch jumps into the lowering mouth.
# X is progress to the jaw, Y is height off the contact line, Z is side slip.
# The unmodified rig's muzzle is .46 m forward at .39 m, measured at scale .34.
bite = marker("Last kick")
for f, progress, rise, slip, tilt, roll in [
    (0, 0, 0, 0, 0, 0), (3, 0, 0, 0, 0, 0), (4, 0, .041, 0, -16, 8),
    (5, .12, .135, .012, -38, 26), (6, .30, .208, .022, -44, 44),
    (7, .49, .236, .027, -27, 65), (8, .68, .212, .024, -8, 81),
    (9, .85, .141, .012, 11, 93), (10, 1, 0, 0, 8, 90),
    (12, 1, -.012, 0, 0, 86), (16, 1, .01, 0, -7, 90),
    (21, 1, .042, 0, 6, 83), (25, 1, .047, 0, -4, 93),
    (30, 1, .017, 0, 3, 85), (34, 1, 0, 0, 0, 90),
]:
    pose(bite, f/FPS, progress, rise, slip, 0, tilt, roll)
# The gull tries to keep the fish. One tightening, then an involuntary
# gape as it slips free. Lower mandible rotates about the bill root.
bill = marker("Bill")
for t, angle in [(0, 40.3), (3, 40.3), (4.6, 40.5), (4.94, 40.1), (5.13, 40.4),
                 (5.25, 52), (5.38, 65), (5.56, 54), (5.84, 0), (20, 0)]:
    pose(bill, t, 0, 0, 0, 0, angle)
for name, t in [("Overhead", 0), ("Bank", 3), ("Release", 5.25), ("Impact", 6),
                ("Rack", 9), ("Control", 12), ("Perch", 14), ("Launch", 16.7)]:
    scene.timeline_markers.new(name, frame=round(t*FPS))
if "--" in sys.argv:
    bpy.ops.wm.save_as_mainfile(filepath=sys.argv[sys.argv.index("--")+1])

# Sample Blender's evaluated curves. Godot plays these natively without
# importing the private art or requiring the glTF scene importer in CI.
lines = ['[gd_resource type="Animation" format=3]', '', '[resource]', 'length = 20.0']
for i, node in enumerate((bird, fish, bite, bill)):
    tracks = [[], []]
    prev = None
    for f in range((20*FPS, 12*FPS, 34, 6*FPS)[i]+1):
        scene.frame_set(f)
        m = node.matrix_world
        v = axis @ m.translation
        q = (axis @ m.to_3x3() @ axis.transposed()).to_quaternion()
        if prev is not None and prev.dot(q) < 0:
            q.negate()
        prev = q
        tracks[0].extend((f/FPS, 1, *v))
        tracks[1].extend((f/FPS, 1, q.x, q.y, q.z, q.w))
    for j, kind in enumerate(("position_3d", "rotation_3d")):
        prefix = f"tracks/{i*2+j}/"
        keys = ", ".join(f"{n:.6g}" for n in tracks[j])
        lines.extend([prefix+f'type = "{kind}"', prefix+f'path = NodePath("{node.name}")',
                      prefix+f'keys = PackedFloat32Array({keys})'])
OUT.parent.mkdir(parents=True, exist_ok=True)
OUT.write_text("\n".join(lines)+"\n", encoding="utf-8")
