"""The herring gull's dive (#1238): a stoop made from the wings it already folds when it settles,
with the legs away as in its glide and the head stretched out. Only the movement is written, to a
file of its own, so the approved gull is never touched.

    blender -b --factory-startup --python tools/props/wild/gull_dive.py"""
import math, os
import bpy
from mathutils import Matrix

ROOT = os.environ.get("SALT_ROOT") or os.path.abspath(os.path.join(os.path.dirname(__file__), "../../.."))
GULL = os.path.join(ROOT, "assets/third_party/meshy/herring_gull")
LENGTH = 12                     # frames at 24 a second, and round again

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=os.path.join(GULL, "candidates/002/model.glb"))
scene = bpy.context.scene
rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
for track in rig.animation_data.nla_tracks: track.mute = True


def held(clip, frame):
    rig.animation_data.action = bpy.data.actions[clip]
    if bpy.data.actions[clip].slots: rig.animation_data.action_slot = bpy.data.actions[clip].slots[0]
    scene.frame_set(int(math.floor(frame)), subframe=frame % 1.0)
    bpy.context.view_layer.update()
    return {b.name: b.matrix.copy() for b in rig.pose.bones}


glide = held("Glide", 0)
frames = []
for f in range(LENGTH + 1):
    # The air shakes the folded wings a little, quickest at the tips.
    shiver = 11.2 + 0.45 * math.sin(math.tau * 2 * f / LENGTH)
    wings = held("Settle", shiver)
    frames.append({n: (wings if "Wing" in n else glide)[n] for n in glide})

stoop = bpy.data.actions.new("Stoop")
for track in list(rig.animation_data.nla_tracks): rig.animation_data.nla_tracks.remove(track)
rig.animation_data.action = stoop
for f, pose in enumerate(frames):
    for bone in rig.pose.bones:
        m = pose[bone.name]
        if bone.name == "DEF-Head":
            # Stretched down the line of the dive: turned about its own root.
            at = m.translation.copy()
            m = Matrix.Translation(at) @ Matrix.Rotation(math.radians(24), 4, "X") @ Matrix.Translation(-at) @ m
        bone.matrix = m
        bpy.context.view_layer.update()
        for path in ("location", "rotation_quaternion", "scale"): bone.keyframe_insert(path, frame=f)
for o in list(bpy.data.objects):
    if o != rig: bpy.data.objects.remove(o)
for a in list(bpy.data.actions):
    if a != stoop: bpy.data.actions.remove(a)
rig.animation_data.action = None
track = rig.animation_data.nla_tracks.new()
track.name = "Stoop"
track.strips.new("Stoop", 0, stoop).name = "Stoop"
scene.frame_start, scene.frame_end = 0, LENGTH
scene.render.fps = 24
out = os.path.join(GULL, "moves/dive.glb")
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_animations=True,
    export_animation_mode="NLA_TRACKS", export_force_sampling=True, export_optimize_animation_size=False)
print("WROTE", out, os.path.getsize(out))
