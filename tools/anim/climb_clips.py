"""The twins climbing a ladder, made here in Blender (no bought clips).

    blender -b --factory-startup --python tools/anim/climb_clips.py -- OUT_FOLDER [CLIP ...]

    Climb_Ladder   up two rungs, hand over hand and foot over foot (loops)
    Climb_Over     from hanging at the rail, up on to it and down the other side (once)
                   (its arms and hands are then said again, on each twin, by rail_clips.py)
    Cling          soaked and worn out, both arms over something floating (loops)

And what someone clinging there does, each from the start of Cling and back to it:

    Surface_Gasp   up out of the water with one arm over it: a breath, two coughs (once)
    Cling_Kick     kicking it along, the right leg the more tired of the two (loops)
    Look_Round     the head up off the arm, one way and then the other (once)
    Hear_Bell      everything stops, and the head comes up towards it (once, held)
    Hull_Jolt      what they hold runs into something (once, held looking up)

Shares its skeleton and key poses with grave_clips.py. A climb is said the other way round: not
which way a limb points but where the hand or the boot is, and the limb is bent to put it there.
So each hand stays on one rung while the body rises past it, and goes up two rungs at a time.

One turn of the loop climbs two rungs. scripts/player/ladder_climb.gd carries the body up and
puts the hands and boots on the real, swaying rungs: STEPS there and here must say the same.
"""

import math
import os
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import grave_clips as G  # noqa: E402

RUNG = 0.3
LENGTH = 40
# When each limb lets go of its rung and has the next one, as shares of the loop.
STEPS = {"la": (0.02, 0.30), "rt": (0.10, 0.40), "ra": (0.52, 0.80), "lt": (0.60, 0.90)}
# How high each limb is when it has just taken a rung, and how far in front of the hips.
HAND_TOP, BOOT_TOP = 1.30, 0.62
HAND_OUT, BOOT_OUT = -0.27, -0.17
SIDE = {"la": 0.10, "ra": -0.10, "lt": 0.075, "rt": -0.075}
CHAINS = {"la": ("LeftArm", "LeftForeArm", "LeftHand"), "ra": ("RightArm", "RightForeArm", "RightHand"),
          "lt": ("LeftUpLeg", "LeftLeg", "LeftFoot"), "rt": ("RightUpLeg", "RightLeg", "RightFoot")}


def smooth(t):
    t = min(max(t, 0.0), 1.0)
    return t * t * (3 - 2 * t)


def limb_at(limb, share):
    """Where a hand or an ankle is in the body's space, and how far through a step it is."""
    leaves, lands = STEPS[limb]
    top = HAND_TOP if limb[1] == "a" else BOOT_TOP
    out = HAND_OUT if limb[1] == "a" else BOOT_OUT
    since = (share - lands) % 1.0  # since it last took a rung
    held = 1.0 - (lands - leaves)
    if since <= held:
        return Vector((SIDE[limb], out, top - 2 * RUNG * since)), 0.0
    t = (since - held) / (1.0 - held)
    low = top - 2 * RUNG * held
    away = math.sin(math.pi * t) * (0.07 if limb[1] == "a" else 0.13)
    return Vector((SIDE[limb] * (1 + 0.25 * math.sin(math.pi * t)), out + away, low + (top - low) * smooth(t))), t


def places(way, hips):
    """Where every bone starts, for these turns."""
    at = {"Hips": Vector(G.BONES["Hips"][1]) + hips}
    for name in G.ORDER[1:]:
        parent, head, _ = G.BONES[name]
        at[name] = at[parent] + way[parent] @ (Vector(head) - Vector(G.BONES[parent][1]))
    return at


def bent(root, goal, upper, lower, pole):
    """Which way each half of a limb points to put its end on goal, its joint towards pole."""
    line = goal - root
    far = min(max(line.length, abs(upper - lower) + 0.01), upper + lower - 0.002)
    along = line.normalized()
    out = (upper * upper - lower * lower + far * far) / (2 * far)
    pole = (pole - along * pole.dot(along)).normalized()
    joint = root + along * out + pole * math.sqrt(max(upper * upper - out * out, 0.0))
    return (joint - root).normalized(), (root + along * far - joint).normalized()


def reach(pose, goals, poles):
    """A pose with its limbs bent to put each hand and ankle on its goal."""
    whole = dict(G.REST, **pose)
    way, hips = G.solve(whole)
    at = places(way, hips)
    for limb, goal in goals.items():
        names = CHAINS[limb]
        lengths = [(Vector(G.BONES[n][2]) - Vector(G.BONES[n][1])).length for n in names]
        first, second = bent(at[names[0]], goal, lengths[0], lengths[1], poles[limb])
        frame = way["Spine"].inverted() if limb[1] == "a" else way["Hips"].inverted()
        whole[limb] = tuple(frame @ first)
        whole[limb[0] + ("f" if limb[1] == "a" else "s")] = tuple(frame @ second)
        end = Vector((0, -0.55, 0.85)) if limb[1] == "a" else Vector((SIDE[limb], -0.95, -0.25))
        whole[limb[0] + ("h" if limb[1] == "a" else "o")] = tuple(frame @ end.normalized())
    return whole


POLES = {"la": Vector((0.7, 0.5, -1)), "ra": Vector((-0.7, 0.5, -1)),
         "lt": Vector((1.0, -0.75, 0.2)), "rt": Vector((-1.0, -0.75, 0.2))}


def climbing(share):
    goals, stepping = {}, {}
    for limb in STEPS:
        goals[limb], stepping[limb] = limb_at(limb, share)
    swing = math.sin(2 * math.pi * (share - 0.03))
    # He pulls towards the hand that holds and stretches after the one that goes; each pull
    # comes in a heave, a little late, and sags after it.
    heave = math.sin(4 * math.pi * (share - 0.12))
    pose = dict(bend=9 - 3 * heave, twist=-9 * swing, lean=-6 * swing, turn=8 * swing, loll=3 * swing,
                nod=-26 + 5 * heave, roll=2.5 * swing,
                hips=(-0.035 * swing, 0.018 * heave, 0.022 * heave))
    return reach(pose, goals, POLES)


def clinging(share):
    """Chest down on a wet hull, arms over it as far as they go, legs hanging in the water."""
    a, b = math.sin(2 * math.pi * share), math.sin(2 * math.pi * share + 1.3)
    return dict(G.REST, la=(0.35, -0.90, 0.42 + 0.03 * a), lf=(0.05, -0.96, -0.10), lh=(0.0, -0.8, -0.6),
                ra=(-0.45, -0.86, 0.30 + 0.03 * a), rf=(0.35, -0.90, -0.05), rh=(0.2, -0.8, -0.6),
                lt=(0.10, 0.10 + 0.10 * b, -1), ls=(0.05, 0.34 + 0.10 * a, -0.94), lo=(0.05, 0.5, -0.8),
                rt=(-0.12, -0.10 - 0.10 * b, -1), rs=(-0.05, 0.42 - 0.10 * a, -0.9), ro=(-0.05, 0.5, -0.8),
                bend=30 + 2.5 * a, tip=12, nod=6 + 3 * b, turn=16, loll=14, hips=(0, 0.0, 0.012 * a))


def lit(pose, **keys):
    """[pose] with some of its numbers changed by a list of (seconds, value added)."""
    out = dict(pose)
    t = keys.pop("t")
    for name, line in keys.items():
        more = along(line, t)[0]
        if name == "rise":
            out["hips"] = (out["hips"][0], out["hips"][1], out["hips"][2] + more)
        else:
            out[name] = out[name] + more
    return out


def between(a, b, share):
    """Limb directions part of the way from a to b."""
    return tuple(Vector(a).normalized().slerp(Vector(b).normalized(), min(max(share, 0.0), 1.0)))


def surfacing(share):
    t = share * 2.6
    pose = lit(clinging(0), t=t,
               nod=[(0, 16), (0.1, 10), (0.24, -40), (0.45, -43), (0.62, -36), (0.85, -14), (1.0, 4), (1.16, -6),
                    (1.42, -8), (1.55, 2), (1.75, -12), (2.3, -11), (2.6, 0)],
               bend=[(0, 6), (0.24, -20), (0.45, -23), (0.8, -12), (1.0, 0), (1.18, -5), (1.42, -6), (1.55, 0),
                     (1.75, -5), (2.3, -5), (2.6, 0)],
               turn=[(0, -10), (0.4, -14), (1.0, -14), (1.9, -18), (2.6, 0)],
               loll=[(0, -12), (0.4, -14), (1.6, -8), (2.6, 0)],
               rise=[(0, -0.02), (0.45, 0.02), (1.0, 0), (2.6, 0)])
    # The left arm is still under, and comes over late with all its weight.
    lift = smooth((t - 0.38) / 0.17)
    down = smooth((t - 0.55) / 0.13)
    for limb, under, over in (("la", (0.5, -0.3, -0.8), (0.55, -0.35, 0.95)), ("lf", (0.3, -0.7, -0.6), (0.25, -0.5, 0.95)),
                              ("lh", (0.2, -0.8, -0.5), (0.1, -0.7, 0.8))):
        pose[limb] = between(between(under, over, lift), pose[limb], down)
    # One leg kicks them up and then the other, and both go on treading water, slower and
    # smaller as the breath comes back. The shin is behind the thigh, and the foot behind that.
    # Still at both ends, where other clips join.
    def tread(late):
        since = max(t - late, 0.0)
        still = smooth(since / 0.12) * smooth((2.6 - t) / 0.7)
        return math.sin(2 * math.pi * 1.25 * since * (1 - 0.12 * since)) * math.exp(-0.55 * since) * still

    for side, sign in (("l", 1), ("r", -1)):
        for part, late, far in (("t", 0.0, 0.62), ("s", 0.10, 0.50), ("o", 0.18, 0.45)):
            x, y, z = pose[side + part]
            pose[side + part] = (x, y - sign * far * tread(late + (0.07 if side == "r" else 0.0)), z)
    return pose


def kicking(share):
    """Legs trailing up behind, from the hips. Everything above them only answers."""
    left, right = math.sin(2 * math.pi * share), math.sin(2 * math.pi * share + math.pi)
    late = 2 * math.pi * 0.08
    surge = 0.5 + 0.5 * math.sin(4 * math.pi * share - late)
    pose = dict(clinging(0))

    def leg(side, beat, after, power):
        thigh = math.radians(52 + 20 * power * beat)
        knee = math.radians(25 - 10 * power * after)
        x = 0.09 * side
        shin = thigh + knee
        return ((x, math.sin(thigh), -math.cos(thigh)), (x * 0.5, math.sin(shin), -math.cos(shin)),
                (x * 0.5, math.sin(shin + 0.5 + 0.35 * after), -math.cos(shin + 0.5 + 0.35 * after)))

    trail = 2 * math.pi * 0.14
    pose["lt"], pose["ls"], pose["lo"] = leg(1, left, math.sin(2 * math.pi * share - trail), 1.0)
    pose["rt"], pose["rs"], pose["ro"] = leg(-1, right, math.sin(2 * math.pi * share + math.pi - trail), 0.72)
    pose["bend"] += -7 + 6 * surge
    pose["twist"] = 4 * math.sin(2 * math.pi * share - late)
    pose["roll"] = -3 * left
    pose["turn"] = 5 + 3 * math.sin(2 * math.pi * share - 2 * late)
    pose["loll"] = 5 + 2 * math.sin(2 * math.pi * share - 2 * late)
    pose["nod"] = -19 + 8 * math.sin(4 * math.pi * share - 3.4 * late)
    pose["hips"] = (0.012 * left, -0.01 * surge, 0.02 * surge)
    return pose


def looking_round(share):
    t = share * 4.0
    return lit(clinging(0), t=t,
               nod=[(0, 0), (0.4, -24), (0.9, -22), (1.6, -20), (1.95, -13), (2.3, -21), (3.0, -18), (3.55, 6), (4.0, 0)],
               turn=[(0, 0), (0.35, -8), (0.85, -58), (1.65, -60), (1.95, -18), (2.35, 30), (3.0, 34), (3.6, 6), (4.0, 0)],
               twist=[(0, 0), (0.45, 0), (1.05, -12), (1.65, -13), (2.45, 11), (3.05, 12), (3.7, 1), (4.0, 0)],
               loll=[(0, 0), (0.4, -10), (3.0, -11), (3.6, 1), (4.0, 0)],
               bend=[(0, 0), (0.4, -7), (3.0, -5), (3.6, 4), (4.0, 0)])


def hearing(share):
    t = share * 1.6
    return lit(clinging(0), t=t,
               nod=[(0, 0), (0.3, 0), (0.42, -10), (0.56, -22), (0.8, -19), (1.6, -21)],
               turn=[(0, 0), (0.3, 0), (0.56, -50), (0.8, -46), (1.6, -47)],
               loll=[(0, 0), (0.3, 0), (0.56, -13), (1.6, -12)],
               twist=[(0, 0), (0.4, 0), (0.8, -5), (1.6, -7)],
               bend=[(0, 0), (0.3, 0), (0.9, -7), (1.6, -11)],
               rise=[(0, 0), (0.7, 0), (1.6, 0.03)])


def jolted(share):
    t = share * 1.1
    pose = lit(clinging(0), t=t,
               nod=[(0, -14), (0.07, 14), (0.2, -23), (0.45, -26), (1.1, -40)],
               bend=[(0, -5), (0.07, 13), (0.2, -10), (0.45, -8), (1.1, -14)],
               turn=[(0, -10), (0.2, -14), (1.1, -16)],
               loll=[(0, -10), (0.2, -16), (0.6, -13), (1.1, -14)],
               twist=[(0, 0), (0.07, 3), (0.2, -7), (0.5, -2), (1.1, 0)])
    slip = smooth((t - 0.09) / 0.11) * (1 - smooth((t - 0.32) / 0.13))
    for limb, away in (("la", (0.55, -0.80, 0.10)), ("lf", (0.25, -0.85, -0.45)), ("lh", (0.1, -0.6, -0.8))):
        pose[limb] = between(pose[limb], away, slip)
    return pose


# Over the rail. Metres here are the game's, from the middle of the rail's top: how far
# inboard, how high. OVER is where the body's feet are, second by second, and
# ladder_climb.gd carries it along the same line. Then where each hand and ankle is.
OVER = [(0.0, -0.46, -1.42), (0.35, -0.44, -1.15), (0.75, -0.36, -0.66), (1.15, -0.16, -0.32), (1.5, 0.06, -0.16),
        (1.8, 0.50, -0.42), (2.1, 0.80, -1.24), (2.4, 0.84, -1.24), (3.05, 0.85, -1.24)]
OVER_LIMBS = {
    "la": [(0.0, -0.10, 0.05), (1.4, -0.06, 0.05), (1.7, 0.28, 0.10), (2.1, 1.12, -0.52), (2.4, 1.10, -0.60), (3.05, 0.86, -0.62)],
    "ra": [(0.0, -0.10, 0.05), (1.5, -0.02, 0.05), (1.8, 0.36, 0.06), (2.1, 1.14, -0.70), (2.4, 1.12, -0.82), (3.05, 0.86, -0.62)],
    "rt": [(0.0, -0.22, -1.385), (0.15, -0.22, -1.385), (0.45, -0.24, -0.785), (0.7, -0.24, -0.785), (0.95, -0.30, -0.10), (1.2, -0.02, 0.09), (1.55, 0.02, 0.09), (1.85, 0.62, -0.62), (2.1, 0.92, -1.15), (3.05, 0.88, -1.15)],
    "lt": [(0.0, -0.22, -1.085), (0.3, -0.22, -1.085), (0.6, -0.24, -0.485), (0.95, -0.24, -0.485), (1.2, -0.42, -0.30), (1.45, 0.02, 0.12), (1.75, 0.52, -0.28), (2.1, 0.74, -1.15), (3.05, 0.82, -1.15)],
}
OVER_BODY = [(0.0, 9, -26, 0.0), (0.7, 24, -20, 0.0), (1.1, 48, -22, 0.02), (1.5, 56, -18, 0.05),
             (1.8, 30, 6, 0.04), (2.1, 34, 14, -0.10), (2.35, 46, 20, -0.24), (3.05, 4, 0, 0.0)]


def along(keys, t):
    """Where a line of (time, values...) is, passing smoothly through every one."""
    if t <= keys[0][0]:
        return keys[0][1:]
    if t >= keys[-1][0]:
        return keys[-1][1:]
    i = next(i for i in range(len(keys) - 1) if t <= keys[i + 1][0])
    a, b = keys[i], keys[i + 1]
    before, after = keys[max(i - 1, 0)], keys[min(i + 2, len(keys) - 1)]
    span = b[0] - a[0]
    u = (t - a[0]) / span
    out = []
    for k in range(1, len(a)):
        m0 = (b[k] - before[k]) / (b[0] - before[0]) * span if i > 0 else 0.0
        m1 = (after[k] - a[k]) / (after[0] - a[0]) * span if i + 2 < len(keys) else 0.0
        out.append((2 * u**3 - 3 * u**2 + 1) * a[k] + (u**3 - 2 * u**2 + u) * m0
                   + (3 * u**2 - 2 * u**3) * b[k] + (u**3 - u**2) * m1)
    return tuple(out)


def over(share):
    t = share * OVER[-1][0]
    f, y = along(OVER, t)
    goals = {}
    for limb, keys in OVER_LIMBS.items():
        lf, ly = along(keys, t)
        wide = SIDE[limb] * (1.5 if limb[1] == "a" and t > 1.85 else 1.0)
        goals[limb] = Vector((wide, -(lf - f), (ly - y)))
    bend, nod, drop = along(OVER_BODY, t)
    return reach(dict(bend=bend, nod=nod, tip=bend * 0.35, twist=0, turn=0,
                      hips=(0, 0.05 * math.sin(math.pi * share), drop + 0.004 * math.sin(9 * share))), goals, POLES)


CLIPS = {"Climb_Over": (over, 92), "Climb_Ladder": (climbing, LENGTH), "Cling": (clinging, 96),
         "Surface_Gasp": (surfacing, 78), "Cling_Kick": (kicking, 39), "Look_Round": (looking_round, 120),
         "Hear_Bell": (hearing, 48), "Hull_Jolt": (jolted, 33)}


def make(name, out):
    pose_at, length = CLIPS[name]
    rig = G.build_rig()
    rig.animation_data_create()
    action = bpy.data.actions.new(name)
    rig.animation_data.action = action
    for frame in range(0, length + 1):
        G.key(rig, frame, pose_at(frame / length))
    for bone in rig.pose.bones:
        if "last" in bone:
            del bone["last"]
    scene = bpy.context.scene
    scene.frame_start, scene.frame_end = 0, length
    path = os.path.join(out, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_animations=True,
                              export_frame_range=True, export_force_sampling=True,
                              export_animation_mode="ACTIONS", export_yup=True)
    print("CLIP", name, length, "frames", path)


if __name__ == "__main__":
    words = sys.argv[sys.argv.index("--") + 1:]
    folder = os.path.abspath(words[0])
    os.makedirs(folder, exist_ok=True)
    for each in words[1:] or CLIPS:
        make(each, folder)
