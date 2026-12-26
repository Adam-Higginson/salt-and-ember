"""The twins' moment on the bench in the opening film, made here in Blender (#865, no bought clips).

    blender -b --python tools/anim/bench_clips.py -- UAL1_GLB OUT_FOLDER [CLIP ...]

UAL1_GLB is assets/third_party/meshy/kid_anims/ual1.glb, whose Sitting_Idle_Loop the film
already seats them with. Each clip is that pose, breathing as it does, with the back, the head
and the arms moved on top, so the legs and the seat never change and it blends in and out of
the other seated clips. Writes one GLB per clip for tools/character/clip.py:

    python tools/character/clip.py add twin_boy Bench_Nudge_Thigh OUT_FOLDER/Bench_Nudge_Thigh.glb --kind=ual

What is written has `_Thigh` on the end (Bench_Nudge_Thigh): the hands lie flat on the thighs (#989),
where Sitting_Idle_Loop holds them in the air. Bench_Sit_Thigh is that sitting still, going round.
The film doesn't play these as they are: the twins' thick trousers stand well above where a hand laid
over the thigh bone goes, so lap_fit.py lays the hands again on each twin's own skin (`_Lap`, #1068).

The sibling sits on the player's left. The two halves of each pair start on the same beat:

    Bench_Nudge / Bench_Nudged            a shoulder bump, a nudge back, then leaning together
    Bench_Rest_Left / Bench_Rest_Right    staying like that, round and round

Bench_Breath is opening_clips.py's: its hands are laid down on a twin's own approved clip,

    blender -b --python tools/anim/bench_clips.py -- approved/Bench_Breath.glb OUT_FOLDER --onto
    python tools/character/clip.py add twin_boy Bench_Breath_Thigh OUT_FOLDER/Bench_Breath_Thigh.glb --kind=meshy_fingers

Arrive_Sit is the same with `--onto --settle`: its own hands until it has sat down.
`--onto --near` is for sitting down, talking and getting up (tools/anim/lap_clips.py): a hand lies on
its thigh whenever they are seated and it is close to it, and is its own when it lifts away. Sitting
down also takes `--lands`: a hand that was still out to the side is brought in over the thigh by the end.

Angles are in degrees. `lean` tips the body towards the other twin, rocking on the seat with the
legs left where they are, `bend` curls the back forward. The children's backs are short: it takes
a lean of 30 to carry the head a hand's width.
The head is said outright, whatever the back does: `tilt` towards the other twin, `nod` down,
`turn` towards them. `slide` shifts the seat along the bench towards them, in centimetres of the
library's grown-up (about two thirds of that on a child), with the knees and feet left where they
are. `elbow` swings the near elbow out at them, the hand staying in the lap. Leaning alone never
brings the arms together, because the hands hold the elbows back (#899). Times are in seconds.
"""

import math
import os
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector

FPS = 30
IDLE = "Sitting_Idle_Loop"
# Where each hand lies on its own thigh: how far from hip to knee the wrist and the fingers'
# aim are, how far inwards the fingers turn, and how long one small stir of it takes, in
# seconds. Not alike, so the two hands never move as one.
LAP = {"l": (0.46, 0.80, 0.03, 4.3), "r": (0.36, 0.71, 0.08, 5.7)}
# How far above the thigh bone the wrist and the fingers' aim sit, in the library's metres.
WRIST_HIGH, AIM_HIGH = 0.105, 0.085
# How far out from the hip each hand lies, so the two never crowd between the legs.
SPREAD = 0.04
# A clip that ends sitting keeps its own hands until this long before its end, and has them
# laid down by this long before it, in seconds.
SETTLE_FROM, SETTLE_BY = 1.5, 0.5
# With --near, a hand this close to its place on the thigh (metres, on a grown-up) lies on it, and one
# this far off is its own. And how level a thigh is (0 upright, 1 level) as they come to be seated.
NEAR, FAR = 0.16, 0.34
RISING, SEATED = 0.55, 0.92
# With --lands, a hand still away starts in this long before the end and is down by this long before it,
# in seconds, rising this far on the way so it comes down on the thigh and not through its side.
LAND_FROM, LAND_BY, LAND_OVER = 0.62, 0.06, 0.07
# How far a hand creeps along the thigh and back.
STIR = 0.025
# The library's own thigh, hip to knee, in metres: the offsets above are for it.
THIGH = 0.43
# The bones `lap` and `keep_hand` ask for, as a twin's own rig calls them.
OWN = {"thigh": "UpLeg", "calf": "Leg", "upperarm": "Arm", "lowerarm": "ForeArm", "hand": "Hand",
       "middle_01": "MiddleProximal", "index_01": "IndexProximal", "pinky_01": "LittleProximal"}
HIPS_SHARE = 0.3
THIGHS = ("thigh_l", "thigh_r")
CALVES = ("calf_l", "calf_r")
BACK = ("spine_01", "spine_02", "spine_03")
ZERO = dict(lean=0.0, bend=0.0, tilt=0.0, nod=4.0, turn=0.0, slide=0.0, elbow=0.0)

# Leaning on each other: the sibling's temple against the player's, the player's head over it.
LEFT_REST = dict(lean=22.0, bend=8.0, tilt=23.0, nod=0.0, turn=3.0)
RIGHT_REST = dict(lean=3.0, bend=0.0, tilt=12.0, nod=-2.0, turn=2.0)

CLIPS = {
    # Just sitting, before the other comes: a slow shift of the back and a look about.
    "Bench_Sit": ("right", True, [
        (0.0, ZERO),
        (1.6, dict(lean=3.0, bend=3.0, nod=7.0, turn=5.0)),
        (3.4, dict(lean=-2.0, bend=-1.0, nod=2.0, turn=-3.0)),
        (5.0, ZERO)]),
    # The sibling, who starts it.
    "Bench_Nudge": ("left", False, [
        # Out of sitting down without a stop: the weight lands, rocks onto the far hip as the
        # hand comes off the bench, and shuffles in close, already on the way to the gather.
        (0.0, dict(ZERO, bend=7.0, nod=7.0)),
        (0.35, dict(lean=-1.5, bend=9.0, nod=7.0)),
        (0.8, dict(lean=-6.0, bend=3.0, nod=4.0, slide=-1.0)),
        (1.3, dict(lean=5.0, bend=1.0, slide=3.0, elbow=6.0)),
        (1.8, dict(lean=1.5, bend=0.0, slide=2.0, elbow=6.0)),
        # A small gather away, then the elbow lands on the piano's accent and pushes through.
        (2.63, dict(lean=-11.0, tilt=-4.0, slide=-1.0, elbow=12.0)),
        (2.97, dict(lean=20.0, tilt=-9.0, bend=3.0, slide=7.0, elbow=36.0)),
        (3.17, dict(lean=26.0, tilt=-10.0, bend=4.0, slide=11.0)),
        (3.56, dict(lean=13.0, tilt=0.0, bend=1.0, slide=6.0, elbow=16.0)),
        (4.11, dict(lean=3.0, tilt=0.0, bend=0.0, slide=1.5, elbow=0.0)),
        (5.01, dict(slide=0.0)),
        # Nudged back: still until the elbow arrives, then carried away by it.
        (5.69, dict(lean=4.0, tilt=0.0)),
        (5.94, dict(lean=-8.0, tilt=0.0, slide=-3.0)),
        (6.19, dict(lean=-17.0, tilt=9.0, slide=-4.0)),
        (6.71, dict(lean=2.0, tilt=0.0, slide=-1.0)),
        (7.31, dict(lean=4.0, tilt=1.0, slide=0.0)),
        # And down onto them.
        (8.91, LEFT_REST),
        (9.41, dict(lean=20.8, tilt=21.8)),
        (10.01, LEFT_REST),
        (13.01, LEFT_REST)]),
    # The player, who gives it back.
    "Bench_Nudged": ("right", False, [
        (0.0, ZERO),
        # The bench gives as the other lands on it, and there is room to be made.
        (0.3, dict(lean=4.0, bend=3.0)),
        (0.85, dict(lean=-4.0, bend=1.0, slide=-1.5)),
        (1.5, dict(lean=1.0, bend=0.0, slide=0.0)),
        (2.2, dict(lean=1.5)),
        # Not pushed until the elbow arrives, then carried away by it.
        (2.93, dict(ZERO)),
        (3.17, dict(lean=-9.0, tilt=0.0, slide=-3.0)),
        (3.43, dict(lean=-20.0, tilt=10.0, slide=-4.0)),
        (3.96, dict(lean=3.0, tilt=-2.0, slide=-1.0)),
        (4.41, dict(lean=0.0, tilt=0.0, slide=0.0)),
        (5.29, dict(lean=-9.0, tilt=-4.0, slide=-1.0, elbow=12.0)),
        (5.74, dict(lean=18.0, tilt=-9.0, bend=3.0, slide=5.0, elbow=30.0)),
        (5.94, dict(lean=24.0, tilt=-10.0, slide=9.5)),
        (6.33, dict(lean=11.0, tilt=0.0, bend=0.0, slide=6.0, elbow=16.0)),
        (6.91, dict(lean=2.0, slide=1.5, elbow=0.0)),
        # Takes the weight, then settles against them.
        (7.81, dict(slide=0.0)),
        (8.31, dict(lean=0.0)),
        (8.76, dict(lean=-5.0, tilt=-1.0)),
        (10.31, RIGHT_REST),
        (13.01, RIGHT_REST)]),
    # One slow breath and sway between them. Both go the same way, so the heads stay together.
    "Bench_Rest_Left": ("left", True, [
        (0.0, LEFT_REST),
        (2.6, dict(lean=15.0, bend=2.5, tilt=19.5)),
        (5.0, LEFT_REST)]),
    "Bench_Rest_Right": ("right", True, [
        (0.0, RIGHT_REST),
        (2.6, dict(lean=10.0, bend=-5.0, tilt=13.5)),
        (5.0, RIGHT_REST)]),
}


def turned(axis, degrees):
    return Quaternion(Vector(axis), math.radians(degrees))


def smooth(a, b, c, d, u):
    """From b to c with an even flow through them (a and d are the poses either side)."""
    m0, m1 = (c - a) / 2.0, (d - b) / 2.0
    # Never past a pose that is a turning point: it is meant to be the furthest.
    if (b - a) * (c - b) <= 0:
        m0 = 0.0
    if (c - b) * (d - c) <= 0:
        m1 = 0.0
    u2, u3 = u * u, u * u * u
    return (2 * u3 - 3 * u2 + 1) * b + (u3 - 2 * u2 + u) * m0 + (-2 * u3 + 3 * u2) * c + (u3 - u2) * m1


def pose_at(keys, time):
    filled, last = [], dict(ZERO)
    for at, change in keys:
        last = dict(last, **change)
        filled.append((at, last))
    if time >= filled[-1][0]:
        return filled[-1][1]
    i = max(k for k, (at, _) in enumerate(filled) if at <= time)
    span = filled[i + 1][0] - filled[i][0]
    u = (time - filled[i][0]) / span if span else 1.0
    a, d = filled[max(i - 1, 0)][1], filled[min(i + 2, len(filled) - 1)][1]
    return {k: smooth(a[k], filled[i][1][k], filled[i + 1][1][k], d[k], u) for k in ZERO}


def about(point, turn):
    return Matrix.Translation(point) @ turn.to_matrix().to_4x4() @ Matrix.Translation(-point)


def across_line(way, to):
    return (to - way * to.dot(way)).normalized()


def easy_elbow(now, side, part):
    """Where the elbow points: its own way, and by `part` out, back and a little down, as an arm hangs
    with its hand on the lap. A nearly straight arm's elbow can swing right round in a few frames, so it
    is turned early (by a third of the way), before the arm bends enough for it to show."""
    shoulder, elbow, hand = (now["%s_%s" % (b, side)].translation for b in ("upperarm", "lowerarm", "hand"))
    own = across_line((hand - shoulder).normalized(), elbow - shoulder)
    out = 0.5 if side == "l" else -0.5
    return own.lerp(Vector((out, 0.8, -0.3)).normalized(), eased(0.0, 0.35, part))


def keep_hand(now, side, wrist, hand_turn, swing=0.0, outward=None, pole=None):
    """Bends the arm so the hand stays in the lap while the shoulder moves. `swing` turns the
    elbow about the line from shoulder to wrist, towards `outward`; `pole` says where it points."""
    upper, lower, hand = ("%s_%s" % (b, side) for b in ("upperarm", "lowerarm", "hand"))
    shoulder, elbow, old = (now[b].translation.copy() for b in (upper, lower, hand))
    a, b = (elbow - shoulder).length, (old - elbow).length
    line = wrist - shoulder
    reach = min(line.length, (a + b) * 0.999)
    way = line.normalized()
    out = across_line(way, pole or elbow - shoulder)
    along = (a * a - b * b + reach * reach) / (2 * reach)
    if swing:
        aside = way.cross(out)
        out = out * math.cos(math.radians(swing)) \
            + aside * math.copysign(math.sin(math.radians(swing)), aside.dot(outward))
    joint = shoulder + way * along + out * math.sqrt(max(a * a - along * along, 0.0))
    first = about(shoulder, (elbow - shoulder).rotation_difference(joint - shoulder))
    now[upper] = first @ now[upper]
    moved = first @ now[lower]
    swung = first @ old
    second = about(joint, (swung - joint).rotation_difference(wrist - joint))
    now[lower] = second @ moved
    size = now[hand].to_scale()
    now[hand] = Matrix.LocRotScale(joint + (wrist - joint).normalized() * b, hand_turn, size)


def frame_of(fingers, across):
    """A hand's axes: along the fingers, across the knuckles, and out of the palm's back."""
    y = fingers.normalized()
    x = (across - y * across.dot(y)).normalized()
    return Matrix((x, y, x.cross(y))).transposed()


def lap(now, rest, side, seconds, idle_seconds):
    """Where the wrist goes, and how the hand turns, to lie on its thigh."""
    wrist_at, aim_at, inward, period = LAP[side]
    # A whole number of stirs to the clip's round, so a loop closes.
    period = idle_seconds / max(1, round(idle_seconds / period))
    stir = math.sin(seconds * math.tau / period) * STIR
    hip, knee = (now["%s_%s" % (b, side)].translation for b in ("thigh", "calf"))
    size = (knee - hip).length / THIGH
    stir *= size
    other = now["thigh_%s" % ("r" if side == "l" else "l")].translation
    up = Vector((0, 0, 1))
    wrist = hip.lerp(knee, wrist_at + stir) + up * WRIST_HIGH * size
    aim = hip.lerp(knee, aim_at + stir) + up * AIM_HIGH * size
    aim += (other - hip) * inward * 0.5
    out = (hip - other).normalized() * SPREAD * size
    wrist, aim = wrist + out, aim + out
    at = rest["hand_" + side].translation
    fingers = rest["middle_01_" + side].translation - at
    across = rest["index_01_" + side].translation - rest["pinky_01_" + side].translation
    was = frame_of(fingers, across)
    # In the rest pose the palms face down: so should they on the lap.
    goal = frame_of(aim - wrist, Vector((0, -1, 0)).cross(up) * (1 if side == "l" else -1))
    flip = was.col[2].dot(up) * goal.col[2].dot(up)
    if flip < 0:
        goal = frame_of(aim - wrist, -goal.col[0])
    turn = (goal @ was.inverted()).to_quaternion() @ rest["hand_" + side].to_quaternion()
    return wrist, turn


def make(name, source, out):
    side, loops, keys = CLIPS[name]
    # The body faces -Y with its left at +X, so towards the other twin is -X for
    # the one on the left and +X for the one on the right.
    way = -1.0 if side == "left" else 1.0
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
    length = int(round(keys[-1][0] * FPS)) if keys else round_
    if loops and length % round_:
        raise SystemExit("%s goes round, so it must last a whole number of idles (%d frames)" % (name, round_))
    bones = rig.data.bones
    order = [b.name for b in bones]
    order.sort(key=lambda n: len(bones[n].parent_recursive))
    rest = {n: bones[n].matrix_local.copy() for n in order}
    frames = []
    for frame in range(length + 1):
        scene.frame_set(first + frame % round_)
        base = {n: rig.pose.bones[n].matrix.copy() for n in order}
        pose = pose_at(keys, frame / FPS) if keys else dict(ZERO, nod=4.0)
        now = {}
        for n in order:
            parent = bones[n].parent
            now[n] = base[n].copy() if parent is None \
                else now[parent.name] @ base[parent.name].inverted() @ base[n]
            if n == "pelvis":
                now[n] = Matrix.Translation((way * pose["slide"] / 100.0, 0.0, 0.0)) @ now[n]
                turn = turned((0, 1, 0), way * pose["lean"] * HIPS_SHARE)
                now[n] = about(now[n].translation, turn) @ now[n]
            elif n in THIGHS:
                now[n] = Matrix.LocRotScale(now[n].translation, base[n].to_quaternion(), base[n].to_scale())
                if pose["slide"]:
                    # From where the hip is now to where the knee was.
                    hip, knee = now[n].translation.copy(), base[CALVES[THIGHS.index(n)]].translation
                    was = base[n].translation
                    now[n] = about(hip, (knee - was).rotation_difference(knee - hip)) @ now[n]
            elif n in CALVES:
                now[n] = Matrix.LocRotScale(now[n].translation, base[n].to_quaternion(), base[n].to_scale())
            elif n in BACK:
                turn = turned((0, 1, 0), way * pose["lean"] * (1 - HIPS_SHARE) / 3) @ turned((1, 0, 0), pose["bend"] / 3)
                now[n] = about(now[n].translation, turn) @ now[n]
            elif n in ("neck_01", "Head"):
                goal = turned((0, 0, 1), way * pose["turn"]) @ turned((0, 1, 0), way * pose["tilt"]) \
                    @ turned((1, 0, 0), pose["nod"]) @ rest[n].to_quaternion()
                share = 0.5 if n == "neck_01" else 1.0
                place, facing, size = now[n].decompose()
                now[n] = Matrix.LocRotScale(place, facing.slerp(goal, share), size)
        for s in ("l", "r"):
            hand = "hand_" + s
            near = (s == "r") == (side == "left")
            wrist, hand_turn = lap(now, rest, s, frame / FPS, length / FPS)
            keep_hand(now, s, wrist, hand_turn,
                      pose["elbow"] if near else 0.0, Vector((way, 0, 0)))
            for n in order:
                if n != hand and bones[hand] in bones[n].parent_recursive:
                    parent = bones[n].parent.name
                    now[n] = now[parent] @ base[parent].inverted() @ base[n]
        frames.append(now)
    write(rig, order, frames, name + "_Thigh", out)


def own_name(ual):
    """The twin's rig's bone for one of the library's names."""
    what, side = ual.rsplit("_", 1)
    who = "Left" if side == "l" else "Right"
    return who + OWN[what]


def eased(low, high, value):
    part = min(max((value - low) / (high - low), 0.0), 1.0)
    return part * part * (3 - 2 * part)


def nearness(now, side, wrist):
    """How much a hand lies on its thigh: 1 seated with the hand by its place, 0 standing or lifted."""
    hip, knee = (now["%s_%s" % (b, side)].translation for b in ("thigh", "calf"))
    level = 1.0 - abs((knee - hip).normalized().z)
    off = (now["hand_" + side].translation - wrist).length / ((knee - hip).length / THIGH)
    return eased(RISING, SEATED, level) * (1.0 - eased(NEAR, FAR, off))


def onto(source, out, settle=False, near=False, lands=False):
    """A clip already made on a twin's own rig, with its hands laid on the thighs."""
    name = os.path.splitext(os.path.basename(source))[0] + "_Thigh"
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = FPS
    bpy.ops.import_scene.gltf(filepath=source)
    rig = next(o for o in scene.objects if o.type == "ARMATURE")
    first, last = (int(round(f)) for f in rig.animation_data.action.frame_range)
    bones = rig.data.bones
    order = sorted((b.name for b in bones), key=lambda n: len(bones[n].parent_recursive))
    world = rig.matrix_world.copy()
    asked = ["%s_%s" % (what, s) for what in OWN for s in ("l", "r")]
    called = {ual: own_name(ual) for ual in asked}
    rest = {ual: world @ bones[n].matrix_local for ual, n in called.items()}
    frames = []
    for frame in range(first, last + 1):
        scene.frame_set(frame)
        base = {n: world @ rig.pose.bones[n].matrix for n in order}
        now = {ual: base[n].copy() for ual, n in called.items()}
        seconds, length = (frame - first) / FPS, (last - first) / FPS
        for s in ("l", "r"):
            wrist, turn = lap(now, rest, s, seconds, length)
            if settle or near:
                part = nearness(now, s, wrist) if near \
                    else eased(length - SETTLE_FROM, length - SETTLE_BY, seconds)
                landing = eased(length - LAND_FROM, length - LAND_BY, seconds) if lands else 0.0
                over = math.sin(landing * math.pi) * LAND_OVER * (1 - part)
                part = 1 - (1 - part) * (1 - landing)
                if part == 0:
                    continue
                own = now["hand_" + s]
                wrist = own.translation.lerp(wrist, part) + Vector((0, 0, over))
                turn = own.to_quaternion().slerp(turn, part)
            keep_hand(now, s, wrist, turn, pole=easy_elbow(now, s, part) if near else None)
        posed = dict(base)
        for ual, n in called.items():
            if ual.split("_")[0] in ("upperarm", "lowerarm", "hand"):
                posed[n] = now[ual]
        # What hangs off the arm goes with it.
        moved = {called["%s_%s" % (b, s)] for b in ("upperarm", "lowerarm", "hand") for s in ("l", "r")}
        for n in order:
            parent = bones[n].parent
            if n not in moved and parent and any(called["upperarm_" + s] in
                    [p.name for p in bones[n].parent_recursive] for s in ("l", "r")):
                posed[n] = posed[parent.name] @ base[parent.name].inverted() @ base[n]
        frames.append({n: world.inverted() @ m for n, m in posed.items()})
    write(rig, order, frames, name, out)


def write(rig, order, frames, name, out):
    bones = rig.data.bones
    rest = {n: bones[n].matrix_local.copy() for n in order}
    action = bpy.data.actions.new(name)
    rig.animation_data.action = action
    before = {}
    for frame, now in enumerate(frames):
        for n in order:
            bone, parent = rig.pose.bones[n], bones[n].parent
            own = rest[n] if parent is None else now[parent.name] @ rest[parent.name].inverted() @ rest[n]
            place, facing, _ = (own.inverted() @ now[n]).decompose()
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
    bpy.context.scene.frame_start, bpy.context.scene.frame_end = 0, len(frames) - 1
    path = os.path.join(out, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_animations=True,
                              export_frame_range=True, export_force_sampling=True,
                              export_animation_mode="ACTIVE_ACTIONS", export_yup=True)
    print("CLIP", name, len(frames) - 1, "frames", path)


def main():
    words = sys.argv[sys.argv.index("--") + 1:]
    source, out = os.path.abspath(words[0]), os.path.abspath(words[1])
    os.makedirs(out, exist_ok=True)
    if "--onto" in words:
        onto(source, out, "--settle" in words, "--near" in words, "--lands" in words)
        return
    for name in words[2:] or CLIPS:
        make(name, source, out)


if __name__ == "__main__":
    main()
