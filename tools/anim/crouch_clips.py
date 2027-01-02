"""Crouching down to somebody small (#1240): holding out a fish to a cat, or stroking it.

    blender -b --factory-startup --python tools/anim/crouch_clips.py -- STANDING.glb OUT.glb

Intent: make yourself small and keep still. Contacts: the front sole flat and the back foot up on its toes
all through, the left forearm across the left thigh. The right hand belongs to what is in it, and the game
puts it there (HandClasp), so that arm is only carried forward. Made from the first frame of a standing clip.
"""
import math, sys
import bpy
from mathutils import Matrix, Quaternion, Vector

SRC, OUT = sys.argv[sys.argv.index("--") + 1:]
LONG = 96                                      # frames, at 30 a second: two slow breaths
SINK, LEAN, WIDE = .60, 30., .05               # share of the leg, degrees, metres
AHEAD, BEHIND, HEEL = .13, .13, 48.            # metres, metres, degrees
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene; scene.render.fps = 30
bpy.ops.import_scene.gltf(filepath=SRC)
rig = next(o for o in scene.objects if o.type == "ARMATURE"); action = bpy.data.actions[0]
for track in list(rig.animation_data.nla_tracks): rig.animation_data.nla_tracks.remove(track)
rig.animation_data.action = action
scene.frame_set(int(round(action.frame_range[0])))
B = rig.pose.bones; W = rig.matrix_world
spine = [b for b in ("Spine", "Spine01", "Spine02") if b in B] or [b.name for b in B if b.name.startswith("Spine")]
CHILD = {s + a: s + b for s in ("Left", "Right") for a, b in (("UpLeg", "Leg"), ("Leg", "Foot"), ("Arm", "ForeArm"), ("ForeArm", "Hand"))}


def at(name): return (W @ B[name].matrix).to_translation()
def put(bone, where):
    bone.matrix = W.inverted() @ where
    bpy.context.view_layer.update()
def turn(bone, axis, degrees):
    m = W @ bone.matrix; p = m.to_translation()
    put(bone, Matrix.Translation(p) @ Quaternion(axis, math.radians(degrees)).to_matrix().to_4x4() @ Matrix.Translation(-p) @ m)
def aim(bone, to):
    m = W @ bone.matrix; p = m.to_translation(); q = (at(CHILD[bone.name]) - p).rotation_difference(to - p)
    put(bone, Matrix.Translation(p) @ q.to_matrix().to_4x4() @ Matrix.Translation(-p) @ m)
def reach(upper, lower, end, goal, pole):
    """Two bones to a place, bending towards the pole."""
    a, k, f = at(upper), at(lower), at(end); one, two = (k - a).length, (f - k).length
    way = goal - a; far = min(way.length, (one + two) * .99); way.normalize()
    along = (one ** 2 - two ** 2 + far ** 2) / (2 * far); bend = math.sqrt(max(one ** 2 - along ** 2, 0))
    side = (pole - way * pole.dot(way)).normalized()
    aim(B[upper], a + way * along + side * bend); aim(B[lower], a + way * far)


rest = {b.name: b.matrix_basis.copy() for b in B}
stood = {s: (W @ B[s + "Foot"].matrix).copy() for s in ("Left", "Right")}
toes = {s: at(s + "ToeBase") if s + "ToeBase" in B else at(s + "Foot") - Y * .1 for s in ("Left", "Right")}
leg_long = (at("LeftUpLeg") - at("LeftLeg")).length + (at("LeftLeg") - at("LeftFoot")).length
hands = {s: (W @ B[s + "Hand"].matrix).copy() for s in ("Left", "Right")}
keys = []
for frame in range(LONG + 1):
    t = frame / LONG; breath = math.sin(math.tau * 2 * t); sway = math.sin(math.tau * t)
    for b in B: b.matrix_basis = rest[b.name]
    bpy.context.view_layer.update()
    hips = B["Hips"]
    put(hips, Matrix.Translation(-Z * (SINK * leg_long + .003 * breath) + Y * .045 + X * .006 * sway) @ W @ hips.matrix)
    turn(hips, X, LEAN * .35)
    for name in spine: turn(B[name], X, LEAN * .65 / len(spine) + .6 * breath)
    if "neck" in B: turn(B["neck"], X, -LEAN * .30)
    turn(B["Head"], X, -LEAN * .15 + .8 * math.sin(math.tau * t + 1)); turn(B["Head"], Y, 2.5 * sway)
    # Blender looks along -Y, so ahead is less. The left foot is the one in front, its knee up for the arm.
    for side in ("Left", "Right"):
        out = math.copysign(1, stood[side].to_translation().x); front = side == "Left"
        m = Matrix.Translation(X * out * WIDE - Y * (AHEAD if front else -BEHIND)) @ stood[side]
        if not front:
            pivot = toes[side] + X * out * WIDE + Y * BEHIND; pivot.z = 0
            m = Matrix.Translation(pivot) @ Quaternion(X, math.radians(HEEL)).to_matrix().to_4x4() @ Matrix.Translation(-pivot) @ m
        reach(side + "UpLeg", side + "Leg", side + "Foot", m.to_translation(), Vector((out * .55, -1, .35 if front else -.15)))
        put(B[side + "Foot"], m)
    knee, hip = at("LeftLeg"), at("LeftUpLeg"); out = math.copysign(1, knee.x - at("Hips").x)
    reach("LeftArm", "LeftForeArm", "LeftHand", knee + Vector((-out * .05, -.015, .075)), Vector((out * 1, .5, -.5)))
    turn(B["LeftHand"], X, 26)
    shoulder = at("RightArm"); reach("RightArm", "RightForeArm", "RightHand", shoulder + Vector((out * .03, -.30, -.17 + .003 * breath)), Vector((-out * .6, .3, -.7)))
    keys.append({b.name: (b.matrix_basis.to_translation(), b.matrix_basis.to_quaternion()) for b in B})
rig.animation_data.action = bpy.data.actions.new("Crouch_Offer"); was = {}
for n, said in enumerate(keys):
    for name, (p, q) in said.items():
        bone = B[name]; bone.rotation_mode = "QUATERNION"
        if name in was and was[name].dot(q) < 0: q.negate()
        was[name] = q; bone.rotation_quaternion = q; bone.keyframe_insert("rotation_quaternion", frame=1 + n)
        if name == "Hips": bone.location = p; bone.keyframe_insert("location", frame=1 + n)
scene.frame_start, scene.frame_end = 1, LONG + 1; scene.frame_set(20)
for n in ("Hips", "Head", "LeftLeg", "RightLeg", "LeftFoot", "RightFoot", "LeftHand", "RightHand", "RightArm"): print("CROUCH", n, [round(v, 3) for v in at(n)])
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_animations=True, export_frame_range=True, export_force_sampling=True, export_animation_mode="ACTIVE_ACTIONS", export_yup=True)
