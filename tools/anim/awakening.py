"""blender -b --factory-startup -P tools/anim/awakening.py

Bake the root performance of the sleeping Stumpback for the woodland reveal.
The rig's existing pose already sinks its trunk 38 cm at full sleep.
"""
from pathlib import Path

import bpy

FPS = 30
OUT = Path(__file__).resolve().parents[2] / "assets/placeholder/anims/first_voyage/awakening.tres"
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.fps = FPS
scene.frame_start, scene.frame_end = 0, 540
root = bpy.data.objects.new("Awakening", None)
scene.collection.objects.link(root)
root.empty_display_type = 'ARROWS'
root["asleep"] = 1.0

# Seconds, roll in radians, lift in metres, sleep weight. The stump first
# tips clockwise under the seed, then rocks back as the other root tears free.
for seconds, roll, lift, asleep in [
    (0, 0, -.19, 1), (7, 0, -.19, 1),
    (7.3, .006, -.195, 1), (7.5, -.017, -.179, 1),
    (7.7, -.009, -.185, 1), (8.1, -.011, -.184, 1),
    (8.4, -.026, -.172, .994), (8.6, -.018, -.179, .994),
    (9, -.019, -.179, .994),
    (9.8, -.051, -.165, .954), (10.7, -.116, -.143, .877),
    (11.3, -.131, -.137, .859), (12.4, -.153, -.126, .798),
    (13, -.156, -.125, .788),
    # Compress, break loose, briefly hang over the planted leg, catch weight.
    (13.3, -.18, -.156, .837), (13.7, -.057, -.059, .444),
    (14.1, .117, .019, .123), (14.3, .134, .034, .054),
    (14.6, .059, -.025, .078), (14.9, -.021, .004, .013),
    (15.2, -.009, -.003, .004), (15.8, 0, 0, 0), (18, 0, 0, 0),
]:
    frame = round(seconds * FPS)
    root.rotation_euler.y = roll
    root.location.z = lift
    root["asleep"] = float(asleep)
    for channel in ("rotation_euler", "location", '["asleep"]'):
        root.keyframe_insert(data_path=channel, frame=frame)

for name, second in [("Roots", 7), ("Tilt", 9), ("Seed leaves", 13), ("Ready", 15.8)]:
    scene.timeline_markers.new(name, frame=round(second * FPS))

keys = []
peaks = [0.0] * 3
previous = None
for frame in range(scene.frame_end + 1):
    scene.frame_set(frame)
    sample = (root.rotation_euler.y, root.location.z, root["asleep"])
    assert 0 <= sample[2] <= 1
    if frame <= 210 or frame >= 474:
        hold = (0, -.19, 1) if frame <= 210 else (0, 0, 0)
        assert all(abs(a-b) < 1e-7 for a, b in zip(sample, hold)), (frame, sample)
    if previous is not None:
        peaks = [max(peak, abs(a-b)) for peak, a, b in zip(peaks, sample, previous)]
    previous = sample
    keys.extend([frame / FPS, 1, *sample])
print("Samples", len(keys)//5, "peak per frame (radians, metres, sleep)", peaks)
assert all(p < limit for p, limit in zip(peaks, (.03, .02, .06)))
lines = ['[gd_resource type="Animation" format=3]', '', '[resource]', 'length = 18.0',
         'tracks/0/type = "position_3d"', 'tracks/0/path = NodePath("Awakening")',
         'tracks/0/keys = PackedFloat32Array(' + ', '.join(f'{k:.7g}' for k in keys) + ')']
OUT.write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")
