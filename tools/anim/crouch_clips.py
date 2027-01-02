"""Crouching down to somebody small (#1240): holding out a fish to a cat, or stroking it.

    blender -b --factory-startup --python tools/anim/crouch_clips.py -- STANDING.glb OUT.glb [CLIP]

Intent: make yourself small and keep still. Contacts: the front sole flat and the back foot up on its toes
all through, the left forearm across the left thigh. The right hand belongs to what is in it, and the game
puts it there (HandClasp), so that arm is only carried forward. Made from the first frame of a standing clip.

CLIP is Crouch_Offer (the default: still, and breathing), Crouch_Down (from standing into it: the head and
chest go first, the front foot steps out, the weight sinks between them and settles), Crouch_Rise (the chest
comes forward over the front foot, which takes the weight, then the legs push) or Crouch_Stroke (the same
crouch, the shoulder and chest going out with each stroke of the hand and back).
"""
import math, sys
import bpy
from mathutils import Matrix, Quaternion, Vector

SRC, OUT, CLIP = (sys.argv[sys.argv.index("--") + 1:] + ["Crouch_Offer"])[:3]
# Frames, at 30 a second: two slow breaths, or two strokes.
LONG = {"Crouch_Offer": 96, "Crouch_Stroke": 96, "Crouch_Down": 23, "Crouch_Rise": 20}[CLIP]
GOING = .62                                    # the share of a stroke that the hand is on the way out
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


def ease(t, a, b):
    q = max(0., min(1., (t - a) / (b - a))); return q * q * (3 - 2 * q)
def parts(t):
    """How far down, how far bent, each foot out and off the ground, and the arms there, from 0 to 1."""
    if CLIP == "Crouch_Down":
        down = ease(t, .10, .84) + .035 * math.sin(math.pi * max(0., (t - .72) / .28))
        return down, ease(t, 0, .62) + .25 * math.sin(math.pi * ease(t, 0, .9)), ease(t, .04, .46), ease(t, .30, .74), ease(t, .12, .90)
    if CLIP == "Crouch_Rise":
        return 1 - ease(t, .14, .84), 1 - ease(t, .32, 1) + .30 * math.sin(math.pi * ease(t, 0, .8)), 1 - ease(t, .58, 1), 1 - ease(t, .22, .68), 1 - ease(t, .08, .88)
    return 1., 1., 1., 1., 1.
def stroke(t):
    """How far along it the hand is: 0 on the brow, 1 at the nape. cat_offering.gd has the same."""
    if CLIP != "Crouch_Stroke": return 0.
    q = (2 * t) % 1; return ease(q, 0, GOING) if q < GOING else 1 - ease(q, GOING, 1)


rest = {b.name: b.matrix_basis.copy() for b in B}
stood = {s: (W @ B[s + "Foot"].matrix).copy() for s in ("Left", "Right")}
toes = {s: at(s + "ToeBase") if s + "ToeBase" in B else at(s + "Foot") - Y * .1 for s in ("Left", "Right")}
leg_long = (at("LeftUpLeg") - at("LeftLeg")).length + (at("LeftLeg") - at("LeftFoot")).length
hands = {s: (W @ B[s + "Hand"].matrix).copy() for s in ("Left", "Right")}
keys = []
for frame in range(LONG + 1):
    t = frame / LONG; breath = math.sin(math.tau * 2 * t); sway = math.sin(math.tau * t)
    down, bent, front_out, back_out, armed = parts(t); along = stroke((t - .02) % 1)
    if CLIP in ("Crouch_Down", "Crouch_Rise"): breath = sway = 0.
    turned = math.sin(math.tau * t + 1) if CLIP in ("Crouch_Offer", "Crouch_Stroke") else math.sin(1)
    for b in B: b.matrix_basis = rest[b.name]
    bpy.context.view_layer.update()
    hips = B["Hips"]
    put(hips, Matrix.Translation(-Z * (SINK * leg_long * down + .003 * breath) + Y * (.045 * down - .020 * along) + X * .006 * sway) @ W @ hips.matrix)
    turn(hips, X, LEAN * .35 * bent + 1.5 * along)
    for name in spine: turn(B[name], X, LEAN * .65 / len(spine) * bent + .6 * breath + 2.2 * along); turn(B[name], Z, 1.8 * along)
    if "neck" in B: turn(B["neck"], X, -LEAN * .30 * bent - 2. * along)
    turn(B["Head"], X, -LEAN * .15 * bent + .8 * turned * down + 2. * along); turn(B["Head"], Y, 2.5 * sway)
    # Blender looks along -Y, so ahead is less. The left foot is the one in front, its knee up for the arm.
    for side in ("Left", "Right"):
        out = math.copysign(1, stood[side].to_translation().x); front = side == "Left"; gone = front_out if front else back_out
        up = Z * (.045 if front else .02) * math.sin(math.pi * gone)
        m = Matrix.Translation(X * out * WIDE * gone - Y * (AHEAD if front else -BEHIND) * gone + up) @ stood[side]
        if not front:
            pivot = toes[side] + X * out * WIDE * gone + Y * BEHIND * gone; pivot.z = up.z
            m = Matrix.Translation(pivot) @ Quaternion(X, math.radians(HEEL * max(gone, 0) * (.35 + .65 * min(down, 1)))).to_matrix().to_4x4() @ Matrix.Translation(-pivot) @ m
        reach(side + "UpLeg", side + "Leg", side + "Foot", m.to_translation(), Vector((out * .55, -1, .35 if front else -.15)))
        put(B[side + "Foot"], m)
    hung = {n: B[n].matrix_basis.copy() for n in ("LeftArm", "LeftForeArm", "LeftHand", "RightArm", "RightForeArm", "RightHand")}
    knee, hip = at("LeftLeg"), at("LeftUpLeg"); out = math.copysign(1, knee.x - at("Hips").x)
    reach("LeftArm", "LeftForeArm", "LeftHand", knee + Vector((-out * .05, -.015, .075)), Vector((out * 1, .5, -.5)))
    turn(B["LeftHand"], X, 26)
    shoulder = at("RightArm"); reach("RightArm", "RightForeArm", "RightHand", shoulder + Vector((out * .03, -.30, -.17 + .003 * breath)), Vector((-out * .6, .3, -.7)))
    for n, was_hung in hung.items():
        B[n].matrix_basis = Matrix.LocRotScale(was_hung.to_translation(), was_hung.to_quaternion().slerp(B[n].matrix_basis.to_quaternion(), armed), was_hung.to_scale())
    bpy.context.view_layer.update()
    keys.append({b.name: (b.matrix_basis.to_translation(), b.matrix_basis.to_quaternion()) for b in B})
rig.animation_data.action = bpy.data.actions.new(CLIP); was = {}
for n, said in enumerate(keys):
    for name, (p, q) in said.items():
        bone = B[name]; bone.rotation_mode = "QUATERNION"
        if name in was and was[name].dot(q) < 0: q.negate()
        was[name] = q; bone.rotation_quaternion = q; bone.keyframe_insert("rotation_quaternion", frame=1 + n)
        if name == "Hips": bone.location = p; bone.keyframe_insert("location", frame=1 + n)
scene.frame_start, scene.frame_end = 1, LONG + 1; scene.frame_set(LONG // 2)
for n in ("Hips", "Head", "LeftLeg", "RightLeg", "LeftFoot", "RightFoot", "LeftHand", "RightHand", "RightArm"): print("CROUCH", n, [round(v, 3) for v in at(n)])
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_animations=True, export_frame_range=True, export_force_sampling=True, export_animation_mode="ACTIVE_ACTIONS", export_yup=True)
