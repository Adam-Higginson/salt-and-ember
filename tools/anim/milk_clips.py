"""The low seat for milking a goat (#1239): the approved sitting loop with the hips down on a small stool,
the feet wide, and the body leant right in with the head turned to her flank.

    blender -b --factory-startup --python tools/anim/milk_clips.py -- SITTING_IDLE.glb OUT.glb

Intent: close, patient work. Contacts: both soles on the ground all through, the seat under the hips. The
hands belong to the teats, and the game puts them there (HandClasp), so the arms are only carried forward.
"""
import math, sys
import bpy
from mathutils import Matrix, Quaternion, Vector

SRC, OUT = sys.argv[sys.argv.index("--") + 1:]
DROP, LEAN, WIDE, AHEAD = .13, 34., .13, .05   # metres, degrees, metres, metres
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene; scene.render.fps = 30
bpy.ops.import_scene.gltf(filepath=SRC)
rig = next(o for o in scene.objects if o.type == "ARMATURE"); action = bpy.data.actions[0]
for track in list(rig.animation_data.nla_tracks): rig.animation_data.nla_tracks.remove(track)
rig.animation_data.action = action
first, last = (int(round(v)) for v in action.frame_range)
B = rig.pose.bones; W = rig.matrix_world
spine = [b for b in ("Spine", "Spine01", "Spine02") if b in B] or [b.name for b in B if b.name.startswith("Spine")]
print("MILK bones", [b.name for b in B][:40], "spine", spine, "frames", first, last)


def put(bone, where):
    """Its world matrix, which its children follow."""
    bone.matrix = W.inverted() @ where
    bpy.context.view_layer.update()


def turn(bone, axis, degrees):
    m = W @ bone.matrix; at = m.to_translation()
    put(bone, Matrix.Translation(at) @ Quaternion(axis, math.radians(degrees)).to_matrix().to_4x4() @ Matrix.Translation(-at) @ m)


def aim(bone, to):
    """Points it at a place by the shortest way."""
    m = W @ bone.matrix; at = m.to_translation(); child = (W @ B[CHILD[bone.name]].matrix).to_translation()
    q = (child - at).rotation_difference(to - at)
    put(bone, Matrix.Translation(at) @ q.to_matrix().to_4x4() @ Matrix.Translation(-at) @ m)


CHILD = {s + a: s + b for s in ("Left", "Right") for a, b in (("UpLeg", "Leg"), ("Leg", "Foot"))}


def leg(side, ankle, sole, out):
    hip, knee, foot = (B[side + n] for n in ("UpLeg", "Leg", "Foot"))
    a, k, f = ((W @ b.matrix).to_translation() for b in (hip, knee, foot))
    upper, lower = (k - a).length, (f - k).length; way = ankle - a; far = min(way.length, (upper + lower) * .985)
    along = (upper ** 2 - lower ** 2 + far ** 2) / (2 * far); bend = math.sqrt(max(upper ** 2 - along ** 2, 0))
    pole = (Vector((out * .75, -1, .55)) - way.normalized() * Vector((out * .75, -1, .55)).dot(way.normalized())).normalized()
    aim(hip, a + way.normalized() * along + pole * bend); aim(knee, ankle)
    put(foot, Matrix.Translation(ankle) @ sole)


keys = []
for frame in range(first, last + 1):
    scene.frame_set(frame); t = (frame - first) / max(1, last - first); breath = math.sin(math.tau * 2 * t)
    feet = {}
    for side, out in (("Left", 1), ("Right", -1)):
        m = W @ B[side + "Foot"].matrix
        out = math.copysign(1, m.to_translation().x)
        feet[side] = (m.to_translation() + X * out * WIDE - Y * AHEAD, Quaternion(Z, math.radians(-16 * out * -1)).to_matrix().to_4x4() @ m.to_quaternion().to_matrix().to_4x4(), out)
    hips = B["Hips"]; m = W @ hips.matrix
    put(hips, Matrix.Translation(-Z * DROP) @ m)
    turn(hips, X, LEAN * .30)
    for i, name in enumerate(spine): turn(B[name], X, LEAN * .7 / len(spine) + .5 * breath)
    # The neck gives back some of the lean, and the cheek goes to her side.
    if "neck" in B: turn(B["neck"], X, -LEAN * .25)
    turn(B["Head"], X, -LEAN * .15 + 1.0 * math.sin(math.tau * t + 1)); turn(B["Head"], Z, 14 + 2 * math.sin(math.tau * t)); turn(B["Head"], Y, 8)
    for side, (at, sole, out) in feet.items(): leg(side, at, sole, out)
    keys.append({b.name: (b.matrix_basis.to_translation(), b.matrix_basis.to_quaternion()) for b in B})
was = {}
for n, said in enumerate(keys):
    for name, (at, q) in said.items():
        bone = B[name]; bone.rotation_mode = "QUATERNION"
        if name in was and was[name].dot(q) < 0: q.negate()
        was[name] = q; bone.rotation_quaternion = q; bone.keyframe_insert("rotation_quaternion", frame=first + n)
        if name == "Hips": bone.location = at; bone.keyframe_insert("location", frame=first + n)
scene.frame_start, scene.frame_end = first, last
scene.frame_set(first + (last - first) // 2)
for n in ("Hips", "Head", "LeftLeg", "LeftFoot", "RightFoot", "LeftShoulder"):
    if n in B: print("MILK", n, [round(v, 3) for v in (W @ B[n].matrix).to_translation()])
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_animations=True, export_frame_range=True, export_force_sampling=True, export_animation_mode="ACTIVE_ACTIONS", export_yup=True)
