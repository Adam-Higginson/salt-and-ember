"""Keeps one person's feet where they land, in a Kimodo clip cut by cut_take.py.

    blender -b --python pin_feet.py -- POSES.json RAW.glb TAKE.npz OUT.glb CLIP FIRST LAST [loop]

Run by `moves.py fit`. POSES.json is what that person really plays (tools/anim/sample_poses): the
clip, and their Idle, which says how their feet stand. The T-pose can't: its toes are level, in the
air. The take says when each foot is down. Where a leg can't reach, the hips come down to it. With
loop the clip goes round on the spot.
"""
import json
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Quaternion, Vector

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, "..", "meshy"))
import motion_to_glb  # noqa: E402
from feet import SIDES, runs  # noqa: E402

THEIRS = {"UpperLeg": "Leg", "LowerLeg": "Shin", "Foot": "Foot"}
STRAIGHT = .995
# How far out a knee is, as a share of the leg, before the take is trusted for which way it points:
# not at all, and wholly.
KNEE = (.03, .11)
# How each joint's own axes in the game lie in a Kimodo clip's. Measured on both twins over five
# clips, the same each time: it belongs to the two skeletons, not to the person or the move.
AXES = {
    ("Left", "UpperLeg"): (0, 0, -1, .0092), ("Right", "UpperLeg"): (0, 0, 1, -.0092),
    ("Left", "LowerLeg"): (.9992, -.0411, 0, 0), ("Right", "LowerLeg"): (.9992, -.0411, 0, 0),
    ("Left", "Foot"): (0, 0, -1, 0), ("Right", "Foot"): (0, 0, 1, 0),
}
# The most, in degrees, a clip's joints may turn differently from what AXES says.
AXES_MISS = 3.0


def quat(p):
    return Quaternion(p[3:]).normalized()


def spot(p):
    return Vector(p[:3])


def ease(u):
    return u * u * (3 - 2 * u)


def between(spans, values, t, mix, none):
    """A correction that is held over each span and eased from one to the next."""
    last = next_ = None
    for k, (a, b) in enumerate(spans):
        if a <= t <= b:
            return values[k](t)
        if b < t:
            last = k
        elif next_ is None:
            next_ = k
    if last is None and next_ is None:
        return none
    if last is None:
        return values[next_](spans[next_][0])
    if next_ is None:
        return values[last](spans[last][1])
    a, b = spans[last][1], spans[next_][0]
    return mix(values[last](a), values[next_](b), ease((t - a) / (b - a)))


def heading(pose, side):
    way = spot(pose[side + "Toes"]) - spot(pose[side + "Foot"])
    return Quaternion((0, 1, 0), math.atan2(way.x, way.z))


def solve(said, clip, down, walk):
    """How far each leg joint turns from what the clip has, and how far the hips come down, on each frame."""
    # How this person's feet stand in play: their approved idle. (Their T-pose has the toes level, in the air.)
    stand = said["stand"]
    frames, rest = said["clips"][clip], said["bones"]
    n = len(frames)
    poses = [{k: list(v) for k, v in f.items()} for f in frames]
    down = down[:n]
    if walk:
        go = spot(frames[-1]["Hips"]) - spot(frames[0]["Hips"])
        go.y = 0
        poses, tiles = [], []
        for lap in (-1, 0, 1):
            for f in frames[:-1]:
                poses.append({k: [v[0] + go.x * lap, v[1], v[2] + go.z * lap] + v[3:] for k, v in f.items()})
            tiles.append(down[:n - 1])
        down = np.concatenate(tiles)
    # The whole body comes down by what the clip floats.
    floats = [p[s + "Toes"][1] - stand[s + "Toes"][1] for s, at in SIDES.items() for t, p in enumerate(poses)
              if down[t, at + 1] > .5]
    if not floats:
        raise SystemExit("NO FEET: neither foot is ever on the ground in this part of the take")
    float_ = float(np.median(floats))
    for p in poses:
        for v in p.values():
            v[1] -= float_
    goals = {}
    for side, at in SIDES.items():
        foot, toes = side + "Foot", side + "Toes"
        heel, ball = down[:, at] > .5, down[:, at + 1] > .5
        floor = stand[toes][1]
        flat_rest = heading(stand, side).inverted() @ quat(stand[foot])
        sole = flat_rest.inverted() @ (heading(stand, side).inverted() @ (spot(stand[toes]) - spot(stand[foot])))
        stands, flats = runs(ball), runs(heel & ball)
        pins, rolls = [], []
        for a, b in stands:
            xs, zs = (float(np.median([poses[t][toes][k] for t in range(a, b + 1)])) for k in (0, 2))
            pin = Vector((xs, floor, zs))
            pins.append(lambda t, pin=pin, toes=toes: pin - spot(poses[t][toes]))
        for a, b in flats:
            ways = [(spot(poses[t][toes]) - spot(poses[t][foot])) for t in range(a, b + 1)]
            way = sum(ways, Vector())
            yaw = Quaternion((0, 1, 0), math.atan2(way.x, way.z))
            rolls.append(lambda t, yaw=yaw, foot=foot, flat_rest=flat_rest: (yaw @ flat_rest) @ quat(poses[t][foot]).inverted())
        out = []
        for t, pose in enumerate(poses):
            turn = between(flats, rolls, t, lambda p, q, u: p.slerp(q if p.dot(q) >= 0 else -q, u), Quaternion())
            now = turn @ quat(pose[foot])
            toe = spot(pose[toes]) + between(stands, pins, t, lambda p, q, u: p.lerp(q, u), Vector())
            toe.y = max(toe.y, floor)
            ankle = toe - now @ sole
            out.append((ankle, now))
        goals[side] = out
    # The hips come down where a leg can't reach, smoothly.
    need = np.zeros(len(poses))
    for side, out in goals.items():
        long = (spot(rest[side + "LowerLeg"]["rest"]) - spot(rest[side + "UpperLeg"]["rest"])).length + \
               (spot(rest[side + "Foot"]["rest"]) - spot(rest[side + "LowerLeg"]["rest"])).length
        for t, (ankle, _) in enumerate(out):
            line = spot(poses[t][side + "UpperLeg"]) - ankle
            flat = math.hypot(line.x, line.z)
            need[t] = max(need[t], line.y - math.sqrt(max((long * STRAIGHT) ** 2 - flat ** 2, 0)))
    wide = np.array([need[max(0, t - 4):t + 5].max() for t in range(len(need))])
    near = np.exp(-.5 * (np.arange(-6, 7) / 2.0) ** 2)
    near /= near.sum()
    drop = np.maximum(np.convolve(np.pad(wide, 6, mode="edge"), near, "valid"), need)
    turns = []
    for t, pose in enumerate(poses):
        made = {}
        for side in SIDES:
            thigh, shin, foot = side + "UpperLeg", side + "LowerLeg", side + "Foot"
            hip, knee, ankle = (spot(pose[j]) - Vector((0, drop[t], 0)) for j in (thigh, shin, foot))
            goal, now = goals[side][t]
            a, b = (knee - hip).length, (ankle - knee).length
            line = goal - hip
            far = min(line.length, (a + b) * .9995)
            way = line.normalized()
            bend = quat(pose[thigh]) @ quat(rest[thigh]["rest"]).inverted() @ Vector((0, 0, 1))
            out = knee - hip
            out = out - way * out.dot(way)
            # A nearly straight knee points nowhere, and a take's can go a little past straight and point
            # backwards: then the thigh says which way is forwards. Followed there, the knee snaps over.
            bent = (out.length / (a + b) - KNEE[0]) / (KNEE[1] - KNEE[0])
            ahead = (bend - way * bend.dot(way)).normalized()
            out = ahead.lerp(out.normalized(), ease(min(max(bent, 0), 1))).normalized()
            along = (a * a - b * b + far * far) / (2 * far)
            joint = hip + way * along + out * math.sqrt(max(a * a - along * along, 0))
            end = hip + way * far
            thigh_now = (knee - hip).rotation_difference(joint - hip) @ quat(pose[thigh])
            shin_now = (ankle - knee).rotation_difference(end - joint) @ quat(pose[shin])
            hips = quat(pose["Hips"])
            for j, above_was, above_now, was, new in ((thigh, hips, hips, quat(pose[thigh]), thigh_now),
                    (shin, quat(pose[thigh]), thigh_now, quat(pose[shin]), shin_now), (foot, quat(pose[shin]), shin_now, quat(pose[foot]), now)):
                made[j] = (above_was.inverted() @ was).inverted() @ (above_now.inverted() @ new)
        turns.append(made)
    if walk:
        m = n - 1
        keep = list(range(m, 2 * m + 1))
        return [turns[k] for k in keep], [drop[k] + float_ for k in keep], go
    return turns, [d + float_ for d in drop], None


def check_axes(said, clip, arm, scene):
    """Stops if the clip's joints don't turn as AXES says: pinned by the wrong axes, legs fold up."""
    frames = said["clips"][clip]
    for (side, ours), axes in AXES.items():
        above = {"UpperLeg": "Hips", "LowerLeg": side + "UpperLeg", "Foot": side + "LowerLeg"}[ours]
        turn, worst, was = Quaternion(axes).normalized(), 0.0, None
        for t, f in enumerate(frames):
            scene.frame_set(t)
            game = quat(f[above]).inverted() @ quat(f[side + ours])
            file = arm.pose.bones[side + THEIRS[ours]].matrix_basis.to_quaternion()
            was = was or (game, file)
            said_so = turn @ (was[0].inverted() @ game) @ turn.inverted()
            off = said_so.rotation_difference(was[1].inverted() @ file).angle
            worst = max(worst, min(off, 2 * math.pi - off))
        if math.degrees(worst) > AXES_MISS:
            raise SystemExit("WRONG AXES: %s%s is %.1f degrees off. Is this a Kimodo SOMA take, on a person "
                             "with the game's usual bones?" % (side, ours, math.degrees(worst)))


def main():
    words = sys.argv[sys.argv.index("--") + 1:]
    poses, raw, take, target, clip, first, last = words[:7]
    walk = "loop" in words[7:]
    with open(poses, encoding="utf-8") as handle:
        said = json.load(handle)
    said["stand"] = said["clips"]["Idle"][0]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = 30
    bpy.ops.import_scene.gltf(filepath=raw)
    arm = next(o for o in scene.objects if o.type == "ARMATURE")
    check_axes(said, clip, arm, scene)
    down = np.load(take)["foot_contacts"][int(first):int(last) + 1]
    turns, drop, go = solve(said, clip, down, walk)
    bones, n, was = arm.pose.bones, len(turns), []
    for t in range(n):
        scene.frame_set(t)
        was.append({b.name: (b.matrix_basis.to_quaternion(), b.matrix_basis.to_translation()) for b in bones})
    hips = bones["Hips"]
    world = arm.matrix_world.to_3x3() @ arm.data.bones["Hips"].matrix_local.to_3x3()
    size = (arm.matrix_world @ arm.data.bones["Hips"].head_local).z / said["bones"]["Hips"]["rest"][1]
    away = Vector()
    if go is not None:
        away = world @ (was[-1]["Hips"][1] - was[0]["Hips"][1])
        away.z = 0
    before = {}
    for t in range(n):
        for (side, ours), axes in AXES.items():
            m = Quaternion(axes).normalized()
            b = bones[side + THEIRS[ours]]
            b.rotation_mode = "QUATERNION"
            q = was[t][b.name][0] @ (m @ turns[t][side + ours] @ m.inverted())
            if b.name in before and before[b.name].dot(q) < 0:
                q.negate()
            before[b.name] = q
            b.rotation_quaternion = q
            b.keyframe_insert("rotation_quaternion", frame=t)
        sunk = Vector((0, 0, -drop[t] * size)) - away * (t / max(n - 1, 1))
        hips.location = was[t]["Hips"][1] + world.inverted() @ sunk
        hips.keyframe_insert("location", frame=t)
    scene.frame_start, scene.frame_end = 0, n - 1
    motion_to_glb.export(target)
    print("PINNED %s, hips down at most %.1f cm" % (clip, max(drop) * said["scale"] * 100))


if __name__ == "__main__":
    main()
