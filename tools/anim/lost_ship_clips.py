"""The twins' own moves for the lost ship, made here in Blender (no bought clips).

    blender -b --factory-startup --python tools/anim/lost_ship_clips.py -- OUT_FOLDER [CLIP ...]

    Stand_Him_Up   both hands to something fallen on a table, and up on to its hook (once)
    Dip_Pot        a pot over the rim of a waist-high tub, and up again heavy (once)
    Flare_Flinch   a great flame catches in front of you: back a step, arm up, then awe (once)
    Lurch_To_Him   a step and a hand out to someone who is falling (once)
    Reach_Use      one hand out to a door, a latch or a log (once)

Uses the skeleton of grave_clips.py and the reaching of climb_clips.py: a pose says where each
wrist and ankle is, in metres in the body's own space (+x its left, -y its front, +z up, feet
at 0), and how the back, hips and head are. Whatever a pose leaves out stays as it was.
"""

import math
import os
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import climb_clips as C  # noqa: E402
import grave_clips as G  # noqa: E402

STAND = dict(la=(0.205, -0.045, 0.76), ra=(-0.205, -0.045, 0.76), lt=(0.10, 0.0, 0.121), rt=(-0.10, 0.0, 0.121),
             lh=(0.10, -0.25, -1), rh=(-0.10, -0.25, -1), lp=(0.6, 1, -0.4), rp=(-0.6, 1, -0.4),
             bend=2, lean=0, twist=0, tip=0, nod=2, turn=0, loll=0, hips=(0, 0, -0.012))
# How far each part is behind the keys, in seconds: they never all set off and arrive together. The head
# and the hips go first, the back after them, and a hand is dragged by its wrist. A key's time is the
# leading hand's, which is what the game times things by, and two hands on one thing stay together.
LATE = dict(nod=-.06, turn=-.05, hips=-.05, twist=-.02, bend=.0, tip=.0, lean=.03, loll=.07, lt=-.02, rt=.02,
            lh=.05, rh=.05, lp=.03, rp=.03)
FREE_ARM = {"Flare_Flinch": dict(la=.05, lh=.0, lp=.05), "Lurch_To_Him": dict(la=.08, lh=.13, lp=.10),
            "Reach_Use": dict(la=.08, lh=.13, lp=.10)}
HOLDING = dict(la=(0.11, -0.25, 0.90), ra=(-0.11, -0.25, 0.90), lh=(-0.1, -1, 0), rh=(0.1, -1, 0),
               lp=(1, 0.3, -0.8), rp=(-1, 0.3, -0.8))

CLIPS = {
    "Stand_Him_Up": [
        (0.0, dict(STAND, nod=20, bend=6)),
        (0.25, dict(nod=24, bend=5, hips=(0, 0.012, -0.02), la=(0.20, -0.10, 0.82), ra=(-0.20, -0.10, 0.82))),
        (0.62, dict(la=(0.24, -0.40, 1.02), ra=(-0.24, -0.40, 1.02), lh=(-0.15, -1, -0.1), rh=(0.15, -1, -0.1),
                    lp=(0.5, 0.3, -1), rp=(-0.5, 0.3, -1), bend=22, tip=6, nod=14, hips=(0, -0.05, -0.03))),
        (0.92, dict(la=(0.165, -0.47, 0.95), ra=(-0.165, -0.47, 0.95), bend=27, tip=8, nod=12, hips=(0, -0.07, -0.045))),
        (1.12, dict(bend=29, tip=9, hips=(0, -0.07, -0.06))),
        (1.42, dict(la=(0.09, -0.40, 1.12), ra=(-0.24, -0.40, 1.12), bend=12, tip=4, nod=6, lean=-3, twist=-7, turn=-5,
                    hips=(-0.02, -0.05, -0.01))),
        (1.75, dict(la=(-0.075, -0.33, 1.02), ra=(-0.405, -0.29, 1.02), bend=14, twist=-15, turn=-7, nod=10,
                    hips=(-0.035, -0.05, -0.015))),
        (2.05, dict(bend=15, nod=13)),
        (2.6, dict(la=(0.16, -0.20, 0.90), ra=(-0.24, -0.20, 0.90), bend=6, tip=1, twist=-6, nod=14, loll=5,
                   hips=(-0.01, -0.02, -0.012)))],
    "Dip_Pot": [
        (0.0, dict(STAND, **HOLDING)),
        (0.3, dict(la=(0.12, -0.36, 1.00), ra=(-0.12, -0.36, 1.00), bend=8, nod=16, hips=(0.012, -0.03, 0.01),
                   lt=(0.10, 0.0, 0.125), rt=(-0.10, 0.0, 0.15))),
        (0.55, dict(la=(0.12, -0.47, 0.90), ra=(-0.12, -0.47, 0.90), bend=24, tip=8, twist=4, hips=(0.024, -0.05, 0.015), rt=(-0.10, 0.0, 0.165))),
        (0.72, dict(la=(0.12, -0.48, 0.70), ra=(-0.12, -0.48, 0.70), bend=40, tip=16, nod=8, lean=2, twist=6, hips=(0.03, -0.05, -0.006), rt=(-0.10, 0.0, 0.172))),
        (0.95, dict(la=(0.12, -0.47, 0.66), ra=(-0.12, -0.47, 0.68), bend=43, tip=17, lean=4, loll=3)),
        (1.15, dict(la=(0.12, -0.45, 0.72), ra=(-0.12, -0.45, 0.72), bend=36, tip=12, lean=-2, twist=0, nod=4, loll=0, hips=(0.0, 0.02, -0.05),
                    lt=(0.10, 0.0, 0.121), rt=(-0.10, 0.0, 0.121))),
        (1.45, dict(la=(0.12, -0.34, 0.96), ra=(-0.12, -0.34, 0.96), bend=4, tip=-2, nod=12, lean=-4, twist=-3, hips=(-0.022, 0.03, -0.03))),
        (1.8, dict(HOLDING, bend=0, tip=-1, nod=8, lean=0, twist=0, hips=(0, 0.005, -0.015)))],
    "Flare_Flinch": [
        (0.0, dict(STAND, nod=12, bend=4)),
        (0.13, dict(la=(0.25, -0.15, 0.90), ra=(-0.25, -0.17, 0.95), lh=(0.2, -0.6, 0.6), rh=(-0.2, -0.6, 0.6),
                    bend=-8, tip=-3, nod=-14, hips=(0, 0.02, 0.006), rt=(-0.10, 0.02, 0.125))),
        (0.24, dict(rt=(-0.11, 0.14, 0.185), ra=(-0.16, -0.25, 1.18), hips=(0, 0.06, -0.01), nod=2, bend=0)),
        (0.36, dict(rt=(-0.12, 0.24, 0.125), ra=(0.045, -0.225, 1.335), rh=(0.9, -0.2, 0.25), rp=(-1, -0.35, -0.25),
                    la=(0.33, -0.17, 0.86), lh=(0.4, -0.7, 0.5), lp=(1, 0.6, -0.3), bend=10, twist=12, turn=10, nod=16, lean=-4,
                    hips=(0, 0.13, -0.055))),
        (0.6, dict(ra=(0.045, -0.235, 1.33), bend=12, nod=17, hips=(0, 0.135, -0.062))),
        (0.95, dict(ra=(0.03, -0.24, 1.32), bend=10, nod=14, hips=(0, 0.125, -0.05))),
        (1.2, dict(ra=(-0.04, -0.28, 1.21), rh=(0.4, -0.7, 0.4), bend=4, twist=8, turn=3, nod=4, lean=-2, la=(0.30, -0.14, 0.82))),
        (1.55, dict(ra=(-0.17, -0.24, 0.98), rh=(0.0, -0.9, 0.2), rp=(-0.8, 0.6, -0.6), bend=-3, twist=3, turn=0, nod=-10, lean=0,
                    la=(0.25, -0.11, 0.80), lh=(0.2, -0.6, -0.5), hips=(0, 0.11, -0.03))),
        (2.1, dict(ra=(-0.22, -0.14, 0.84), rh=(-0.1, -0.7, -0.5), bend=-6, nod=-16, hips=(0, 0.10, -0.02))),
        (3.0, dict(bend=-5, nod=-15, hips=(0, 0.098, -0.022)))],
    "Lurch_To_Him": [
        (0.0, dict(STAND)),
        (0.14, dict(la=(0.24, -0.10, 0.84), ra=(-0.24, -0.12, 0.88), nod=-6, bend=-3, hips=(0, 0.015, 0.0))),
        (0.4, dict(lt=(0.10, -0.26, 0.125), rt=(-0.10, 0.03, 0.15), ra=(-0.10, -0.52, 1.03), rh=(0, -1, 0.35),
                   la=(0.24, -0.26, 0.96), lh=(0.1, -0.9, 0.4), rp=(-0.8, 0.2, -0.9), lp=(1, 0.4, -0.6),
                   bend=17, tip=8, twist=9, nod=-8, hips=(0, -0.17, -0.055))),
        (0.62, dict(ra=(-0.10, -0.54, 1.02), hips=(0, -0.175, -0.06), nod=-5)),
        (1.3, dict(ra=(-0.10, -0.47, 0.98), la=(0.22, -0.24, 0.92), bend=13, tip=6, nod=2, hips=(0, -0.16, -0.05)))],
    "Reach_Use": [
        (0.0, dict(STAND)),
        (0.12, dict(ra=(-0.21, -0.06, 0.82), nod=5, hips=(0, 0.008, -0.014))),
        (0.36, dict(ra=(-0.07, -0.42, 1.02), rh=(0.1, -1, 0.1), rp=(-0.9, 0.2, -0.9), bend=10, tip=4, twist=10, nod=2,
                    la=(0.24, 0.05, 0.79), hips=(-0.022, -0.045, -0.018), lt=(0.10, 0.0, 0.15))),
        (0.55, dict(ra=(-0.06, -0.46, 1.00), bend=13, tip=5, lean=-3, hips=(-0.03, -0.055, -0.022), lt=(0.10, 0.0, 0.158))),
        (1.0, dict(STAND))],
}


def pose_at(keys, t, late=LATE):
    """Every number of a pose at a moment, passing smoothly through each key that has it."""
    full, whole = [], {}
    for at, change in keys:
        whole = dict(whole, **change)
        full.append((at, whole))
    said = {}
    for name, first in full[0][1].items():
        many = isinstance(first, tuple)
        line = [(at,) + (tuple(p[name]) if many else (p[name],)) for at, p in full]
        # All together at the ends, where another clip takes over.
        behind = late.get(name, 0.0) * min(1.0, t / .15, (full[-1][0] - t) / .15)
        got = C.along(line, max(0.0, t - behind))
        said[name] = got if many else got[0]
    goals = {limb: Vector(said[limb]) for limb in ("la", "ra", "lt", "rt")}
    poles = {"la": Vector(said["lp"]), "ra": Vector(said["rp"]), "lt": Vector((0.25, -1, 0.1)), "rt": Vector((-0.25, -1, 0.1))}
    # A breath, or a held pose is a photograph.
    body = {k: said[k] for k in ("bend", "lean", "twist", "tip", "nod", "turn", "loll")}
    body["bend"] += 0.7 * math.sin(t * 3.4)
    pose = C.reach(dict(body, hips=said["hips"]), goals, poles)
    way, _ = G.solve(pose)
    chest, hips = way["Spine"].inverted(), way["Hips"].inverted()
    for side in "lr":
        pose[side + "h"] = tuple(chest @ Vector(said[side + "h"]).normalized())
        # On your toes when the ankle is off the floor.
        up = min(max((said[side + "t"][2] - 0.121) * 8.0, 0.0), 0.9)
        pose[side + "o"] = tuple(hips @ Vector((0.13 if side == "l" else -0.13, -0.8, -0.55 - up)).normalized())
    return pose


def make(name, out):
    keys = CLIPS[name]
    length = round(keys[-1][0] * G.FPS)
    rig = G.build_rig()
    rig.animation_data_create()
    rig.animation_data.action = bpy.data.actions.new(name)
    for frame in range(length + 1):
        G.key(rig, frame, pose_at(keys, min(frame / G.FPS, keys[-1][0]), dict(LATE, **FREE_ARM.get(name, {}))))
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
