"""Blender 4.4 -b --factory-startup -P tools/anim/rockclaw/falls.py -- rockclaw.glb OUT.glb

Two clips for Adam's Rockclaw, kept apart from his own (#1180).

Threat: "Look how big I am." He sinks, heaves himself up on his hind legs with the great claw
flung wide, snaps it twice at you and comes down into the start of the Slam. His feet stay put.

Turnover: a heavy thing knocked off its feet. The blow rocks him back, the claw side lifts while
the legs under him hold and then buckle, he goes over the edge of his shell, lands on his back,
bounces once, and the great claw comes down after him. It ends on the first frame of his Flipped.

His front is -Y, the great claw is on -X, and he goes over towards +X.
"""
import sys
from math import cos, exp, pi, radians, sin, sqrt
from pathlib import Path

import bpy
from mathutils import Matrix, Quaternion, Vector as V

SOURCE, OUT = sys.argv[sys.argv.index("--") + 1:][:2]
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.fps = 24
bpy.ops.import_scene.gltf(filepath=SOURCE)
rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
skin = bpy.data.objects["Rockclaw"]
NAMES = [b.name for b in rig.data.bones]
REST = {b.name: b.matrix_local.copy() for b in rig.data.bones}
PARENT = {b.name: b.parent.name if b.parent else None for b in rig.data.bones}


def skin_of(*wanted):
    at = {g.index for g in skin.vertex_groups if g.name in wanted}
    return [v.index for v in skin.data.vertices if any(g.group in at and g.weight > .5 for g in v.groups)]


SHELL = skin_of("Body")
CLAW = skin_of("Wrist", "Pinch")
TIPS = {i: min((skin.data.vertices[v].co.copy() for v in skin_of("Toe%d" % i)), key=lambda p: p.z)
        for i in range(8)}


def ease(t):
    t = min(1, max(0, t))
    return t * t * (3 - 2 * t)


def curve(t, *keys):
    if t <= keys[0][0]:
        return keys[0][1]
    if t >= keys[-1][0]:
        return keys[-1][1]
    x, y = [k[0] for k in keys], [k[1] for k in keys]
    d = [(y[i + 1] - y[i]) / (x[i + 1] - x[i]) for i in range(len(x) - 1)]
    m = [0.0] + [0 if d[i - 1] * d[i] <= 0 else 2 * d[i - 1] * d[i] / (d[i - 1] + d[i])
                 for i in range(1, len(d))] + [0.0]
    i = max(j for j in range(len(d)) if x[j] <= t)
    h = x[i + 1] - x[i]
    u = (t - x[i]) / h
    return ((2*u**3 - 3*u*u + 1) * y[i] + (u**3 - 2*u*u + u) * h * m[i]
            + (3*u*u - 2*u**3) * y[i + 1] + (u**3 - u*u) * h * m[i + 1])


def turned(x=0, y=0, z=0):
    return (Matrix.Rotation(radians(z), 3, "Z") @ Matrix.Rotation(radians(y), 3, "Y")
            @ Matrix.Rotation(radians(x), 3, "X")).to_quaternion()


def use(action):
    rig.animation_data.action = action
    if action.slots:
        rig.animation_data.action_slot = action.slots[0]


def read(clip, frame):
    use(bpy.data.actions[clip])
    scene.frame_set(frame)
    return {b.name: (b.location.copy(), b.matrix_basis.to_quaternion(), b.scale.copy())
            for b in rig.pose.bones}


def stand(pose):
    """Where every joint is, for a pose."""
    got = {}
    for name in NAMES:
        loc, q, size = pose[name]
        basis = Matrix.LocRotScale(loc, q, size)
        parent = PARENT[name]
        got[name] = (got[parent] @ REST[parent].inverted() @ REST[name] if parent else REST[name]) @ basis
    return got


def put(pose, got, name, world):
    """Turn one joint so that it faces `world`, and say where it then is."""
    parent = PARENT[name]
    frame = got[parent] @ REST[parent].inverted() @ REST[name]
    loc, _q, size = pose[name]
    pose[name] = (loc, (frame.to_quaternion().inverted() @ world).normalized(), size)
    got[name] = frame @ Matrix.LocRotScale(loc, pose[name][1], size)


def plant(pose, got, i, was, tip, hold=1.0):
    """Keep a claw's tip where it is. The last joint straightens only when the others run out."""
    hip, knee, toe = "Hip%d" % i, "Knee%d" % i, "Toe%d" % i
    frame = got["Body"] @ REST["Body"].inverted() @ REST[hip]
    got[hip] = frame @ Matrix.LocRotScale(*pose[hip])
    h = got[hip] @ REST[hip].inverted() @ REST[knee].translation
    k0, t0 = was[knee].translation, was[toe].translation
    p0 = was[toe] @ REST[toe].inverted() @ TIPS[i]
    upper, last = (t0 - k0).length, (p0 - t0).length
    # Two links from the knee: it hangs from a hip that hardly turns. Share the rest with the hip.
    h0 = was[hip].translation
    first = (k0 - h0).length
    root = got[hip].translation
    out = V((tip.x - root.x, tip.y - root.y, 0)).normalized()
    up = V((0, 0, 1))
    rest_lean = (t0 - p0)
    a0 = radians(0)
    inward = -out
    lean = V((rest_lean.dot(inward), rest_lean.z))
    span = (first + upper) * .972
    joint = tip + inward * lean.x + up * lean.y
    for _ in range(60):
        if (joint - root).length <= span:
            break
        a0 += radians(1)
        x = lean.x * cos(a0) + lean.y * sin(a0)
        y = lean.y * cos(a0) - lean.x * sin(a0)
        joint = tip + inward * x + up * y
    reach = joint - root
    far = min(reach.length, (first + upper) * .995)
    unit = reach.normalized()
    pole = (up - unit * unit.z).normalized()
    along = (far * far + first * first - upper * upper) / (2 * far)
    k = root + unit * along + pole * sqrt(max(0, first * first - along * along))
    t = root + unit * far
    for name, old, new in ((hip, k0 - h0, k - root), (knee, t0 - k0, t - k), (toe, p0 - t0, tip - t)):
        world = old.rotation_difference(new) @ was[name].to_quaternion()
        put(pose, got, name, world)


def turn(pose, name, **by):
    loc, q, size = pose[name]
    pose[name] = (loc, turned(**by) @ q, size)


def bake(clip, poses):
    old = bpy.data.actions[clip]
    action = bpy.data.actions.new("new")
    action.use_fake_user = True
    rig.animation_data.action = action
    before = {}
    for f, pose in enumerate(poses, 1):
        for name, (loc, q, size) in pose.items():
            bone = rig.pose.bones[name]
            bone.rotation_mode = "QUATERNION"
            if name in before and before[name].dot(q) < 0:
                q = -q
            before[name] = q.copy()
            bone.location, bone.rotation_quaternion, bone.scale = loc, q, size
            for channel in ("location", "rotation_quaternion", "scale"):
                bone.keyframe_insert(channel, frame=f, group=name)
    bpy.data.actions.remove(old)
    action.name = clip
    return action


def threat():
    length = 60
    was = [read("Threat", f) for f in range(1, length + 1)]
    start, end = was[0], read("Slam", 1)
    ground = stand(start)
    tips = {i: ground["Toe%d" % i] @ REST["Toe%d" % i].inverted() @ TIPS[i] for i in range(8)}
    made = []
    for f in range(1, length + 1):
        w = ease((f - 48) / 12)
        pose = {}
        for name in NAMES:
            a, b = start[name], end[name]
            if name[:3] in ("Eye", "Gaz", "Lid"):
                a = was[f - 1][name]
            pose[name] = (a[0].lerp(b[0], w), a[1].slerp(b[1], w), a[2].lerp(b[2], w))
        # Down to load, up over his hind legs, two lunges with the snaps, and down.
        rise = curve(f, (1, 0), (8, -.24), (11, -.22), (20, .36), (24, .29), (30, .33), (32, .24),
                     (38, .33), (41, .22), (47, .27), (60, 0))
        nose = curve(f, (1, 0), (9, 8), (21, -25), (25, -21), (29, -24), (32, -12), (38, -23),
                     (41, -10), (47, -15), (60, 0))
        roll = curve(f, (1, 0), (9, -5), (22, 9), (32, 5), (39, 10), (48, 6), (60, 0))
        ahead = curve(f, (1, 0), (9, .07), (21, .20), (30, .22), (32.5, .02), (38, .20), (41.5, 0),
                      (48, .07), (60, 0))
        loc, q, size = pose["Body"]
        pose["Body"] = (loc + V((0, ahead, rise)), turned(x=nose, y=roll) @ q, size)
        # The claw follows the body two frames late, the wrist after the elbow.
        turn(pose, "Shoulder", z=curve(f, (1, 0), (10, 9), (22, -13), (30, -14), (33, 8), (39, -12),
                                       (42, 10), (49, 2), (60, 0)))
        turn(pose, "Elbow", y=curve(f, (1, 0), (10, -13), (23, 20), (27, 15), (31, 19), (34, 8),
                                    (40, 19), (43, 7), (50, 9), (60, 0)),
             x=curve(f, (1, 0), (10, 6), (23, -9), (30, -9), (33, 9), (39, -7), (42, 10), (60, 0)))
        turn(pose, "Wrist", y=curve(f, (1, 0), (12, 14), (25, -21), (29, -18), (34, -4), (41, -18),
                                    (44, -3), (60, 0)),
             x=curve(f, (1, 0), (12, 2), (25, 17), (30, 13), (33.5, 37), (40, 14), (43, 36),
                     (51, 14), (60, 0)))
        turn(pose, "Pinch", y=curve(f, (1, 0), (10, -9), (21, 27), (25, 23), (30, 31), (33, -13),
                                    (35, -11), (40, 29), (42.5, -13), (46, -11), (54, 5), (60, 0)))
        small = f - 3
        turn(pose, "Small arm", y=curve(small, (1, 0), (9, 8), (21, -17), (33, -8), (40, -16), (57, 0)),
             z=curve(small, (1, 0), (21, 12), (31, 14), (34, -7), (41, 10), (57, 0)))
        turn(pose, "Small pinch", y=curve(small, (1, 0), (21, -12), (29, -14), (31, 6), (36, -12),
                                          (39, 6), (57, 0)))
        # The eyes stay on you while the rest of him tips back.
        for s in "01":
            late = f - (1 if s == "0" else 2)
            turn(pose, "Look" + s, x=curve(late, (1, 0), (9, -4), (22, 15), (30, 14), (33, 6), (39, 14),
                                           (42, 5), (58, 0)))
        got = stand(pose)
        for i in range(8):
            tip = tips[i].copy()
            # The front pair come off the floor as he rears, paw at it, and stamp as he drops.
            if i in (0, 4):
                n = f - (2 if i == 4 else 0)
                up = curve(n, (12, 0), (20, .52), (28, .40), (33, .30), (38, .48), (47, .24), (54, 0))
                tip += V((0, -.16 * up, up))
            plant(pose, got, i, ground, tip)
        made.append(pose)
    return bake("Threat", made)


def turnover():
    length = 48
    start, end = read("Turnover", 1), read("Flipped", 1)
    was = [read("Turnover", f) for f in range(1, length + 1)]
    ground = stand(start)
    tips = {i: ground["Toe%d" % i] @ REST["Toe%d" % i].inverted() @ TIPS[i] for i in range(8)}
    last_z = end["Body"][0].z
    made, held = [], {}
    for f in range(1, length + 1):
        w = ease((f - 27) / 15)
        pose = {name: (start[name][0].lerp(end[name][0], w), start[name][1].slerp(end[name][1], w),
                       start[name][2]) for name in NAMES}
        for name in NAMES:
            if name[:3] in ("Eye", "Gaz", "Lid", "Loo"):
                pose[name] = was[f - 1][name]
        over = curve(f, (1, 0), (3.5, -9), (7, 5), (12, 38), (17, 84), (22, 141), (26, 184),
                     (28, 189), (32, 172), (36, 183), (40, 179), (44, 180), (48, 180))
        nose = curve(f, (1, 0), (4, -8), (12, -11), (20, 9), (26, 5), (29, -7), (34, 4), (40, 0))
        yaw = curve(f, (1, 0), (4, 5), (16, -14), (27, -6), (36, 0))
        slide = curve(f, (1, 0), (3.5, -.10), (12, .22), (20, .46), (27, .50), (34, .38))
        pose["Body"] = (V((slide, curve(f, (1, 0), (4, .12), (20, .08), (36, 0)), 0)),
                        turned(x=nose, y=over, z=yaw), V((1, 1, 1)))
        left = exp(-max(0, f - 28) / 7) * (1 - ease((f - 40) / 7))
        # What the blow does to the arms: they are left behind, then come down after him.
        free = 1 - w

        def face(name, x=None, y=None, z=None):
            def at(keys):
                return curve(f, *keys) if keys else 0
            loc, _q, size = pose[name]
            mine = turned(x=at(x), y=at(y), z=at(z))
            pose[name] = (loc, mine.slerp(end[name][1], ease((f - 37) / 8)), size)

        face("Shoulder", z=[(1, 0), (5, 8), (12, -10), (20, 6), (27, 27), (31, 39), (35, 34), (40, 35)])
        face("Elbow", y=[(1, -8), (5, -15), (11, 11), (15, 9), (21, -24), (26, -52), (30.5, -36),
                         (34, -43), (38, -39)])
        face("Wrist", y=[(1, -8), (4, 3), (9, -19), (14, -12), (21, -58), (26, -100), (30.5, -85),
                         (34, -93), (40, -89)])
        face("Pinch", y=[(1, -6), (5, 12), (12, 15), (25, 11), (31, -13), (34, 6), (38, -2)])
        face("Small arm", y=[(1, 2), (5, 12), (13, -18), (22, 10), (28, 19), (32, -9), (38, 0)],
             z=[(1, 0), (12, 14), (24, -9), (33, 6), (38, 0)])
        face("Small elbow", y=[(1, 6), (7, -14), (17, 16), (27, 24), (32, -12), (38, 0)])
        for s, by in (("0", 1), ("1", .8)):
            turn(pose, "Look" + s, x=by * curve(f - int(s), (1, 0), (4, -14), (9, 11), (20, -8),
                                                (27, -6), (30, 16), (34, -7), (39, 3), (44, 0)),
                 y=by * curve(f, (1, 0), (5, 10), (14, -16), (25, -10), (30, 9), (37, 0)))
        # Height: on his legs, then a short throw, then on his shell for good.
        use_z = curve(f, (1, -.02), (4, -.16), (7, -.10), (12, .12))
        pose["Body"][0].z = 0
        for name, (loc, q, size) in pose.items():
            bone = rig.pose.bones[name]
            bone.rotation_mode = "QUATERNION"
            bone.location, bone.rotation_quaternion, bone.scale = loc, q, size
        bpy.context.view_layer.update()
        mesh = skin.evaluated_get(bpy.context.evaluated_depsgraph_get()).data
        claw = min(mesh.vertices[i].co.z for i in CLAW)
        floor = -min(mesh.vertices[i].co.z for i in SHELL)
        thrown = .30 * sin(pi * min(1, max(0, (f - 10) / 15.5))) + .07 * sin(pi * min(1, max(0, (f - 27) / 6)))
        lain = floor + thrown
        go = ease((f - 8) / 7)
        z = max(use_z * (1 - go) + lain * go, floor)
        sunk = ease((f - 30) / 12)
        pose["Body"][0].z = z + (last_z - z) * sunk
        got = stand(pose)
        for i in range(8):
            claw_side = i < 4
            off = (4.5 + .6 * (i % 4)) if claw_side else (10 + .8 * (i % 4))
            hip, knee, toe = "Hip%d" % i, "Knee%d" % i, "Toe%d" % i
            if f <= off:
                plant(pose, got, i, ground, tips[i])
                held[i] = {n: pose[n][1].copy() for n in (hip, knee, toe)}
                continue
            # Free: what holds them up is gone. They trail, flop as he lands and kick for the floor.
            s = -1 if claw_side else 1
            beat = f * .62 + i * 1.35
            air = ease((f - off) / 5) * (1 - ease((f - 27) / 4))
            kick = ease((f - 27) / 3) * left
            flop = curve(f, (25, 0), (28, 1), (32, -.45), (36, .15), (40, 0))
            u = ease((f - off) / (27 - off))
            for name, trail, by, drop in ((hip, 9, 9, 7), (knee, 24, 21, 20), (toe, 30, 25, 24)):
                late = {hip: 0, knee: .5, toe: 1.0}[name]
                # A positive turn about Y lifts a leg on the claw side.
                wave = s * (-trail * air * (.75 + .25 * sin(beat - late)) + by * kick * sin(beat - late)
                            + drop * flop)
                loc, _q, size = pose[name]
                q = held[i][name].slerp(end[name][1], u)
                pose[name] = (loc, turned(y=wave, z=s * 5 * kick * cos(beat)) @ q, size)
        made.append(pose)
        print("FALL %d shell %.2f claw %.2f" % (f, z - floor, claw + pose["Body"][0].z))
    made[-1] = {n: (l.copy(), q.copy(), z.copy()) for n, (l, q, z) in end.items()}
    return bake("Turnover", made)


use(bpy.data.actions["Idle"])
over = turnover()
up = threat()
if OUT.endswith(".blend"):
    bpy.ops.wm.save_as_mainfile(filepath=OUT, compress=True)
    sys.exit()
for action in list(bpy.data.actions):
    if action not in (over, up):
        bpy.data.actions.remove(action)
for thing in list(bpy.data.objects):
    if thing != rig:
        bpy.data.objects.remove(thing, do_unlink=True)
use(up)
Path(OUT).parent.mkdir(parents=True, exist_ok=True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_animation_mode="ACTIONS",
                          export_force_sampling=True, export_optimize_animation_size=False,
                          export_yup=True, export_rest_position_armature=True,
                          export_frame_range=False)
