"""The twins' moves for fishing (#873), keyed here in Blender (no bought clips).

    blender -b --python tools/anim/fish_clips.py -- OUT_FOLDER [CLIP ...]

Poses are written as in grave_clips.py, whose rig and keying this uses.
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import grave_clips as G  # noqa: E402
import hook_clips as H  # noqa: E402
import overlap  # noqa: E402

# Heels dug in, sat back against the chain, both hands on it.
BRACE = dict(ra=(-0.22, -0.90, -0.38), rf=(0.10, -0.98, 0.08), rh=(0.05, -1, 0.05),
             la=(0.42, -0.62, -0.66), lf=(-0.30, -0.92, 0.18), lh=(-0.2, -0.95, 0.1),
             lt=(0.22, -0.78, -0.58), ls=(0.08, -0.12, -0.99), lo=(0.12, -0.86, 0.30),
             rt=(-0.26, -0.40, -0.88), rs=(-0.10, 0.34, -0.94), ro=(-0.25, -0.92, -0.30),
             bend=8, twist=10, lean=0, nod=6, turn=-8, loll=0, tip=-20, hips=(0, 0.10, -0.17))


def against(way):
    """Leaning hard to one side: `way` 1 for the body's left, -1 for its right."""
    return dict(BRACE, roll=22 * way, lean=12 * way, twist=10 - 12 * way, turn=-8 + 22 * way,
                loll=-10 * way, tip=-14, hips=(0.13 * way, 0.09, -0.21),
                lt=(0.42 + 0.12 * way, -0.55, -0.70), rt=(-0.42 + 0.12 * way, -0.45, -0.78))


def held(pose):
    """Straining on the spot, giving a little and taking it back."""
    give = dict(bend=pose["bend"] + 7, tip=pose["tip"] + 5, nod=pose["nod"] - 6,
                hips=(pose["hips"][0] * 0.8, pose["hips"][1] - 0.04, pose["hips"][2] + 0.02),
                rf=(0.08, -0.99, 0.0))
    return [(0, pose), (8, dict(pose, **give)), (14, pose),
            (23, dict(pose, bend=pose["bend"] - 4, tip=pose["tip"] - 4)), (32, pose)]


DUG_IN = {"l": [(0, 0)], "r": [(0, 0)]}
FEET = {"Fish_Brace": DUG_IN, "Fish_Lean_Left": DUG_IN, "Fish_Lean_Right": DUG_IN,
        "Fish_Yank": DUG_IN, "Net_Scoop": DUG_IN,
        # Knocked back: the far foot steps under them first, then the one that was dug in.
        "Fish_Catch": {"r": [(4, 0), (11, 22)], "l": [(11, 0), (20, 22)]}}


def settle(clip):
    loops, keys = G.CLIPS[clip]
    G.CLIPS[clip] = (loops, overlap.settle(
        keys, loops, FEET[clip], None if clip in ("Fish_Yank", "Net_Scoop") else overlap.PULLED))
    G.SETTLED |= {clip, clip + "_L"}


G.CLIPS.clear()
G.CLIPS.update({
    "Fish_Brace": (True, held(BRACE)),
    "Fish_Lean_Left": (True, held(against(1))),
    "Fish_Lean_Right": (True, held(against(-1))),
    # Down and forward to gather it, then everything thrown back and the arms up over.
    "Fish_Yank": (False, [
        (0, BRACE),
        (4, dict(ra=(-0.15, -0.94, -0.30), rf=(0, -0.96, -0.28), rh=(0, -0.95, -0.3),
                 la=(0.25, -0.85, -0.46), lf=(-0.15, -0.95, -0.27), bend=34, tip=4, nod=-12,
                 lt=(0.24, -0.72, -0.65), ls=(0.08, 0.30, -0.95), hips=(0, 0.0, -0.24))),
        (9, dict(ra=(-0.52, -0.35, 0.30), rf=(0.06, -0.70, 0.71), rh=(0.05, -0.5, 0.85),
                 la=(0.62, -0.42, 0.10), lf=(-0.28, -0.72, 0.64), lh=(-0.2, -0.5, 0.8),
                 bend=-16, tip=-24, nod=18, twist=-6, turn=4,
                 lt=(0.20, -0.86, -0.46), ls=(0.06, -0.30, -0.95),
                 rt=(-0.22, -0.18, -0.96), rs=(-0.08, 0.16, -0.98), hips=(0, 0.13, -0.12))),
        (13, dict(bend=-10, tip=-20, nod=12)),
        (20, BRACE)]),
    # Both arms round it, knocked back a step by the weight.
    "Fish_Catch": (False, [
        (0, dict(BRACE, ra=(-0.5, -0.80, 0.30), rf=(0.20, -0.60, 0.77), la=(0.5, -0.80, 0.30),
                 lf=(-0.20, -0.60, 0.77), tip=-6, nod=16, bend=-6, hips=(0, 0.03, -0.10))),
        (5, dict(ra=(-0.42, -0.62, -0.66), rf=(0.62, -0.72, 0.30), rh=(0.8, -0.5, 0.2),
                 la=(0.42, -0.62, -0.66), lf=(-0.62, -0.72, 0.30), lh=(-0.8, -0.5, 0.2),
                 bend=22, tip=-10, nod=-16, hips=(0, 0.14, -0.20))),
        (12, dict(bend=2, tip=-6, nod=-4, hips=(0, 0.10, -0.08))),
        (22, dict(lt=G.REST["lt"], ls=G.REST["ls"], lo=G.REST["lo"], rt=G.REST["rt"],
                  rs=G.REST["rs"], ro=G.REST["ro"], bend=0, tip=0, nod=-8, hips=(0, 0, 0)))]),
})

for each in list(G.CLIPS):
    settle(each)

# With the launcher in the other hand. Mirrored, a lean goes the other way too.
FLIPPED = {"Fish_Lean_Left": "Fish_Lean_Right", "Fish_Lean_Right": "Fish_Lean_Left"}
for clip in list(G.CLIPS):
    loops, keys = G.CLIPS[FLIPPED.get(clip, clip)]
    G.CLIPS[clip + "_L"] = (loops, [(frame, H.mirrored(pose)) for frame, pose in keys])

# The net: the right hand at the back of the pole, the left partway up it.
READY = dict(ra=(-0.42, 0.30, -0.86), rf=(0.10, -0.80, -0.58), rh=(0.1, -0.85, -0.5),
             la=(0.10, -0.80, -0.60), lf=(-0.22, -0.92, -0.32), lh=(-0.1, -0.95, -0.3),
             lt=(0.16, -0.50, -0.85), ls=(0.05, 0.30, -0.95), lo=(0.1, -0.92, -0.38),
             rt=(-0.20, 0.10, -0.97), rs=(-0.08, 0.42, -0.90), ro=(-0.3, -0.85, -0.42),
             bend=20, twist=-14, nod=-6, turn=12, hips=(0, 0, -0.07))
G.CLIPS["Net_Scoop"] = (False, [
    (0, READY),
    # Back and up on the right.
    (6, dict(ra=(-0.52, 0.62, -0.58), rf=(-0.10, -0.40, -0.91), la=(-0.10, -0.90, 0.02),
             lf=(-0.45, -0.82, 0.34), bend=6, twist=-30, turn=24, nod=-10,
             hips=(-0.02, 0.03, -0.04))),
    # In, deep, reaching.
    (11, dict(ra=(-0.57, 0.64, -0.26), rf=(0.16, -0.80, -0.48), la=(0.03, -0.82, -0.57),
              lf=(-0.05, -0.77, -0.63), bend=35, twist=-14, turn=8, nod=-18,
              lt=(0.18, -0.78, -0.60), ls=(0.05, 0.18, -0.98), hips=(0, -0.05, -0.17))),
    # Across to the left, under them.
    (16, dict(ra=(-0.54, 0.70, -0.28), rf=(0.24, -0.80, -0.46), la=(0.16, -0.82, -0.55),
              lf=(0.05, -0.82, -0.56), bend=32, twist=2, turn=-8, nod=-16)),
    # And up, heavy.
    (23, dict(ra=(-0.36, 0.52, -0.77), rf=(0.16, -0.90, -0.40), la=(0.16, -0.95, -0.22),
              lf=(-0.10, -0.93, 0.34), lh=(-0.05, -0.9, 0.4), bend=-4, twist=12, turn=-6, nod=-8,
              lt=(0.14, -0.30, -0.94), ls=(0.05, 0.16, -0.98), hips=(0, 0.04, -0.05))),
    (32, dict(lf=(-0.10, -0.97, 0.20), bend=2, twist=8, nod=-12)),
])
settle("Net_Scoop")

# Only the right arm of this one is used: the pole held palm up in front of the hip, leant
# out to the side. It breathes a little, since Godot drops a track that never moves.
CARRY = dict(ra=(-0.34, 0.06, -0.94), rf=(-0.16, -0.90, -0.34), rh=(-0.10, -0.92, -0.34))
G.CLIPS["Net_Carry"] = (True, [
    (0, CARRY),
    (30, dict(ra=(-0.36, 0.04, -0.94), rf=(-0.17, -0.91, -0.29), rh=(-0.12, -0.93, -0.28))),
    (60, CARRY),
])

if __name__ == "__main__":
    G.main()
