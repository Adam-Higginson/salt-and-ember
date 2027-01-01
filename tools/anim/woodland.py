"""blender -b --factory-startup -P tools/anim/woodland.py -- /path/to/woodland.blend

Clem is hurrying to claim the net. The other twin hangs back to listen.
Animate root paths, lens and fall without copying the actors into public art.
The feet of the existing Walk cycles follow distance travelled to their marks.
Clem slows first at f90, both stop by f106. The fist strikes at f0 on the
fall track, feet leave the ground by f3, shoulder lands at f13, weight settles
by f21. Body contact and recovery come from the cast's LayToIdle.
"""
import sys
from pathlib import Path
import bpy

FPS = 24
OUT = Path(__file__).resolve().parents[2] / "assets/placeholder/anims/first_voyage/woodland.tres"
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.fps = FPS
scene.frame_start, scene.frame_end = 0, 202


def marks(name, keys, kind="PLAIN_AXES"):
    marker = bpy.data.objects.new(name, None)
    marker.empty_display_type = kind
    marker.empty_display_size = .22
    scene.collection.objects.link(marker)
    for frame, x, y, z in keys:
        marker.location = (x, -z, y)
        marker.keyframe_insert(data_path="location", frame=frame)
    return marker


clem = marks("Clem", [
    (0, -1.36, 0, -6.29), (30, -.99, 0, -5.12), (68, -.29, 0, -3.56),
    (81, .03, 0, -3.0), (90, .16, 0, -2.77)])
hero = marks("Twin", [
    (0, -.30, 0, -7.50), (38, .03, 0, -6.24), (80, .48, 0, -4.73),
    (98, .96, 0, -4.11), (106, 1.03, 0, -3.99)])
eye = marks("Push", [
    (0, -.8, 1.77, -10.68), (55, -.65, 1.44, -8.51),
    (110, -.78, 1.4, -7.18), (141, -1.18, 1.39, -6.89)])
aim = marks("Pan", [
    (0, -.68, .79, -6.41), (58, -.37, .83, -4.34),
    (106, .25, .83, -2.98), (141, .4, .94, -2.47)])
insert = marks("Net insert", [
    (0, -1.02, 1.1, -2.61), (35, -.91, 1.25, -2.36), (61, -.80, 1.33, -2.17)])
fall = marks("Impact", [
    (0, .16, 0, -1.02), (3, -.12, .083, -1.39), (6, -.41, .136, -1.81),
    (10, -.76, .055, -2.31), (13, -.93, -.029, -2.54),
    (16, -1.02, .031, -2.69), (21, -1.07, 0, -2.75)])
for event, at in [("Over shoulders", 0), ("Clem sees it", 99), ("Rack to net", 140), ("Quiet", 200)]:
    scene.timeline_markers.new(event, frame=at)

# Derive walk-cycle clocks from arc length, including the deceleration onto
# the last footfall. Only the lens decelerates early, giving the twins the lead.
lines = ['[gd_resource type="Animation" format=3]', '', '[resource]', 'length = 8.5']
for index, (marker, end) in enumerate([(clem, 90), (hero, 106), (eye, 141), (aim, 141),
                                       (insert, 61), (fall, 21)]):
    keys, prev, dist = [], None, 0
    for frame in range(end+1):
        scene.frame_set(frame)
        point = marker.matrix_world.translation.copy()
        if prev is not None:
            jump = (point - prev).length
            assert jump < (.23 if marker == fall else .1), (marker.name, frame, jump)
            dist += jump
        prev = point
        keys.extend([frame / FPS, 1, point.x, dist if index < 2 else point.z, -point.y])
    prefix = f"tracks/{index}/"
    lines.extend([prefix+'type = "position_3d"', prefix+f'path = NodePath("{marker.name}")',
                  prefix+'keys = PackedFloat32Array('+', '.join(f'{k:.6g}' for k in keys)+')'])
    print(marker.name, "path", round(dist, 3), "m")
OUT.write_text("\n".join(lines)+"\n", encoding="utf-8")
if "--" in sys.argv:
    bpy.ops.wm.save_as_mainfile(filepath=sys.argv[sys.argv.index("--")+1])
