"""What the home islanders do with their hands, made here in Blender (#885, no bought clips).

    blender -b --factory-startup --python tools/anim/island_clips.py -- UAL1_GLB OUT_FOLDER [CLIP ...]

UAL1_GLB is assets/third_party/meshy/kid_anims/ual1.glb. Each clip stands square to the front
with the back, the head and the right hand moved. The legs and the left arm are not meant to be
seen: the game puts the character's own standing ones under it (CharacterModel.OVER_STANDING), so
nobody shuffles into another stance to wave. Writes one GLB per clip, which a cast file lists
by path like any other.

    Wave         a hand up beside the head, two swings, and down again (once)
    Take_Up      a lean over something at knee height and up again (once). The game's own
                 reach takes the hand to the handle (HeldProp), so only the back is moved here
    Water_Beds   leaning over with a can by its top handle, tipping it along the bed (loops)

The body faces -Y with its left at +X. A hand is said by where the wrist is (metres), the way the
fingers point and the way the thumb points; `held` is how far it follows that (0: the idle's own
hand). The thumb's way is also the way a handle in it points, so it tips a can. `bend` leans the
back forward, `turn` turns it to their left, `nod` looks down, `look` turns the head, in degrees.
"""

import math
import os
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector

FPS = 30
IDLE = "Idle_Loop"
BACK = ("spine_01", "spine_02", "spine_03")
BODY = dict(bend=0.0, turn=0.0, nod=0.0, look=0.0)
NO_HAND = dict(held=0.0, wrist=(-.3, -.1, .95), fingers=(0, 0, -1), thumb=(0, -1, 0), elbow=(0, 0, 0))


def wave():
    up = dict(held=1.0, elbow=(-.8, .2, -1))
    keys = [(0, {}, {}), (.12, {}, dict(NO_HAND))]
    for at, swing in ((.62, 4), (.86, -24), (1.12, 20), (1.38, -22), (1.62, 6)):
        a = math.radians(swing)
        keys.append((at, dict(look=0, nod=-4, turn=-3), dict(up, fingers=(-math.sin(a), -.12, math.cos(a)),
                thumb=(math.cos(a), 0, math.sin(a)), wrist=(-.50 - .06 * math.sin(a), -.20, 1.50))))
    keys.append((2.2, dict(nod=0, turn=0), dict(NO_HAND)))
    keys.append((2.35, {}, dict(NO_HAND)))
    return False, keys


def water():
    def hand(across, tip, height=.92):
        t = math.radians(tip)
        return dict(held=1.0, wrist=(-.24 + across, -.47, height), elbow=(-1, .3, .1),
                fingers=(0, math.sin(t), -math.cos(t)), thumb=(across * .8, -math.cos(t), -math.sin(t)))
    return True, [
        (0, dict(bend=17, nod=26, turn=-6, look=0), hand(-.05, 20)),
        (1.3, dict(bend=20, nod=30, turn=0), hand(.02, 31, .93)),
        (2.6, dict(bend=18, nod=28, turn=7), hand(.09, 28, .92)),
        (4.1, dict(bend=20, nod=30, turn=0), hand(.02, 31, .93)),
        (None, dict(bend=17, nod=26, turn=-6), hand(-.05, 20))]


def take_up():
    return False, [(0, {}, {}), (.45, dict(bend=34, nod=30, turn=-9), {}), (.72, dict(bend=35, nod=30, turn=-9), {}),
            (1.3, dict(bend=0, nod=0, turn=0), {})]


CLIPS = {"Wave": wave, "Take_Up": take_up, "Water_Beds": water}


def filled(keys, whole):
    """Every key said in full, as (time, numbers by name)."""
    out, body, hand = [], dict(BODY), dict(NO_HAND)
    for at, b, h in keys:
        body, hand = dict(body, **b), dict(hand, **h)
        numbers = dict(body, held=hand["held"])
        for part in ("wrist", "fingers", "thumb", "elbow"):
            for i, v in enumerate(hand[part]):
                numbers[part + str(i)] = v
        out.append((whole if at is None else at, numbers))
    return out


def smooth(a, b, c, d, u):
    m0, m1 = (c - a) / 2, (d - b) / 2
    if (b - a) * (c - b) <= 0:
        m0 = 0
    if (c - b) * (d - c) <= 0:
        m1 = 0
    u2, u3 = u * u, u * u * u
    return (2 * u3 - 3 * u2 + 1) * b + (u3 - 2 * u2 + u) * m0 + (-2 * u3 + 3 * u2) * c + (u3 - u2) * m1


def pose_at(keys, time, loops):
    if time >= keys[-1][0]:
        return keys[-1][1]
    i = max(k for k, (at, _) in enumerate(keys) if at <= time)
    u = (time - keys[i][0]) / (keys[i + 1][0] - keys[i][0])
    n = len(keys)
    a = keys[i - 1 if i else (n - 2 if loops else 0)][1]
    d = keys[i + 2 if i + 2 < n else (1 if loops else n - 1)][1]
    return {k: smooth(a[k], keys[i][1][k], keys[i + 1][1][k], d[k], u) for k in a}


def turned(axis, degrees):
    return Quaternion(Vector(axis), math.radians(degrees))


def about(point, turn):
    return Matrix.Translation(point) @ turn.to_matrix().to_4x4() @ Matrix.Translation(-point)


def frame_of(fingers, thumb):
    """The turn whose Y runs along the fingers and X towards the thumb."""
    y = fingers.normalized()
    x = (thumb - y * thumb.dot(y)).normalized()
    return Matrix((x, y, x.cross(y))).transposed().to_quaternion()


def reach(now, names, wrist, out, facing):
    """Bends the arm to put the wrist there, its elbow the way `out` points."""
    upper, lower, hand = names
    shoulder, elbow, old = (now[b].translation.copy() for b in names)
    a, b = (elbow - shoulder).length, (old - elbow).length
    line = wrist - shoulder
    far = min(line.length, (a + b) * .995)
    way = line.normalized()
    side = (out - way * out.dot(way)).normalized()
    along = (a * a - b * b + far * far) / (2 * far)
    joint = shoulder + way * along + side * math.sqrt(max(a * a - along * along, 0))
    wrist = shoulder + way * far
    first = about(shoulder, (elbow - shoulder).rotation_difference(joint - shoulder))
    now[upper] = first @ now[upper]
    moved, swung = first @ now[lower], first @ old
    now[lower] = about(joint, (swung - joint).rotation_difference(wrist - joint)) @ moved
    # The forearm takes half the hand's roll, or the wrist would wring.
    length = (wrist - joint).normalized()
    ahead = now[lower].to_quaternion() @ now[lower + "_offset"]
    roll = facing @ ahead.inverted()
    twist = Quaternion((roll.w, *(length * Vector((roll.x, roll.y, roll.z)).dot(length)))).normalized()
    if twist.w < 0:
        twist.negate()
    now[lower] = about(joint, Quaternion().slerp(twist, .5)) @ now[lower]
    now[hand] = Matrix.LocRotScale(wrist, facing, now[hand].to_scale())


def make(name, source, out):
    loops, keys = CLIPS[name]()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = FPS
    bpy.ops.import_scene.gltf(filepath=source)
    rig = next(o for o in scene.objects if o.type == "ARMATURE")
    idle = next(a for a in bpy.data.actions if a.name.startswith(IDLE))
    rig.animation_data_create()
    for track in list(rig.animation_data.nla_tracks):
        rig.animation_data.nla_tracks.remove(track)
    rig.animation_data.action = idle
    first, last = (int(round(f)) for f in idle.frame_range)
    round_ = last - first
    # A loop lasts a whole number of breaths, so the two come round together.
    length = int(round((keys[-1][0] or keys[-2][0] + 1.2) * FPS))
    if loops:
        length = max(1, round(length / round_)) * round_
        keys = [(at if at is None else at * length / ((keys[-2][0] + 1.2) * FPS), b, h) for at, b, h in keys]
    keys = filled(keys, length / FPS)
    bones = rig.data.bones
    order = sorted((b.name for b in bones), key=lambda n: len(bones[n].parent_recursive))
    rest = {n: bones[n].matrix_local.copy() for n in order}
    arm = ("upperarm_r", "lowerarm_r", "hand_r")
    at = {n: rest[n + "_01_r"].translation for n in ("index", "middle", "pinky")}
    flat = frame_of(at["middle"] - rest["hand_r"].translation, at["index"] - at["pinky"])
    own = flat.inverted() @ rest["hand_r"].to_quaternion()
    offset = rest["lowerarm_r"].to_quaternion().inverted() @ rest["hand_r"].to_quaternion()
    frames = []
    for frame in range(length + 1):
        scene.frame_set(first + frame % round_)
        idles = {n: rig.pose.bones[n].matrix.copy() for n in order}
        base = {}
        for n in order:
            parent = bones[n].parent
            hangs = n in arm or (parent and bones["hand_r"] in bones[n].parent_recursive)
            own_way = idles if hangs else rest
            base[n] = own_way[n].copy() if parent is None \
                else base[parent.name] @ own_way[parent.name].inverted() @ own_way[n]
        pose = pose_at(keys, frame / FPS, loops)
        now = {}
        for n in order:
            parent = bones[n].parent
            now[n] = base[n].copy() if parent is None \
                else now[parent.name] @ base[parent.name].inverted() @ base[n]
            if n in BACK:
                turn = turned((0, 0, 1), pose["turn"] / 3) @ turned((1, 0, 0), pose["bend"] / 3)
                now[n] = about(now[n].translation, turn) @ now[n]
            elif n in ("neck_01", "Head"):
                turn = turned((0, 0, 1), pose["look"] / 2) @ turned((1, 0, 0), (pose["nod"] - pose["bend"] * .5) / 2)
                now[n] = about(now[n].translation, turn) @ now[n]
        if pose["held"] > .001:
            goal = [Vector([pose[k + str(i)] for i in range(3)]) for k in ("wrist", "fingers", "thumb", "elbow")]
            held = max(0, min(1, pose["held"]))
            was = now["hand_r"].copy()
            hangs = (now["lowerarm_r"].translation - (now["upperarm_r"].translation + was.translation) / 2)
            hangs = hangs.normalized() if hangs.length > .01 else Vector((0, 1, 0))
            facing = was.to_quaternion().slerp(frame_of(goal[1], goal[2]) @ own, held)
            now["lowerarm_r_offset"] = offset
            reach(now, arm, was.translation.lerp(goal[0], held), hangs.lerp(goal[3], held), facing)
            del now["lowerarm_r_offset"]
            for n in order:
                if n != "hand_r" and bones["hand_r"] in bones[n].parent_recursive:
                    parent = bones[n].parent.name
                    now[n] = now[parent] @ base[parent].inverted() @ base[n]
                    if name == "Wave":  # an open hand, not the idle's curl
                        open_ = now[parent] @ rest[parent].inverted() @ rest[n]
                        place, was_turn, size = now[n].decompose()
                        now[n] = Matrix.LocRotScale(open_.translation, was_turn.slerp(open_.to_quaternion(), held * .85), size)
        frames.append(now)
    action = bpy.data.actions.new(name)
    rig.animation_data.action = action
    before = {}
    for frame, now in enumerate(frames):
        for n in order:
            bone, parent = rig.pose.bones[n], bones[n].parent
            stands = rest[n] if parent is None else now[parent.name] @ rest[parent.name].inverted() @ rest[n]
            place, facing, _ = (stands.inverted() @ now[n]).decompose()
            if n in before and before[n].dot(facing) < 0:
                facing.negate()
            before[n] = facing
            bone.rotation_mode = "QUATERNION"
            bone.location, bone.rotation_quaternion = place, facing
            bone.keyframe_insert("rotation_quaternion", frame=frame)
            bone.keyframe_insert("location", frame=frame)
    for other in list(bpy.data.actions):
        if other is not action:
            bpy.data.actions.remove(other)
    scene.frame_start, scene.frame_end = 0, length
    path = os.path.join(out, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_animations=True,
                              export_frame_range=True, export_force_sampling=True,
                              export_animation_mode="ACTIVE_ACTIONS", export_yup=True)
    print("CLIP", name, length, "frames", path)


words = sys.argv[sys.argv.index("--") + 1:]
source, out = os.path.abspath(words[0]), os.path.abspath(words[1])
os.makedirs(out, exist_ok=True)
for name in words[2:] or CLIPS:
    make(name, source, out)
