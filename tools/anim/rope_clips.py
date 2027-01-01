"""The poses of the rope swing (#1204), keyed here in Blender (no bought clips).

    blender -b --python tools/anim/rope_clips.py -- OUT_FOLDER

Writes Rope_Swing.glb, which isn't a movement but three poses a third of a second apart,
for RopePose to go between as the stick asks, with its own lag on top:

Rope_Hang is a loop for a rope that is nearly still: a breath, a foot that drifts, a look
down at the water.

Rope_Swing's frames:
    0    hang   both hands up in front, long in the back, one knee slack
    10   tuck   legs thrown forward, knees up, the chest curled over them
    20   arch   legs trailing behind, back hollowed, chin up

The arms here only say how the elbows like to lie: the game pins both hands to the rope.
Poses are written as in grave_clips.py, whose rig this uses (+x the body's left, -y its
front, +z towards the head).
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import grave_clips as G  # noqa: E402

APART = 10

# Hands meet in front of the face, right above left, elbows out and down.
ARMS = dict(ra=(-0.38, -0.80, 0.30), rf=(0.50, -0.30, 0.80), rh=(0.35, -0.25, 0.90),
            la=(0.38, -0.82, 0.12), lf=(-0.50, -0.34, 0.76), lh=(-0.35, -0.28, 0.88))
# Not matched: the right knee hangs softer than the left, and that foot lags.
HANG = dict(ARMS, lt=(0.09, -0.12, -0.99), ls=(0.04, 0.16, -0.99), lo=(0.08, -0.40, -0.92),
            rt=(-0.08, -0.34, -0.94), rs=(-0.05, 0.42, -0.90), ro=(-0.12, -0.25, -0.96),
            bend=2, lean=0, twist=5, nod=-12, turn=0, loll=3, tip=0, hips=(0, 0, 0))
TUCK = dict(ARMS, lt=(0.12, -0.98, -0.16), ls=(0.05, -0.50, -0.86), lo=(0.06, -0.93, -0.36),
            rt=(-0.15, -0.90, -0.42), rs=(-0.06, -0.20, -0.98), ro=(-0.14, -0.88, -0.45),
            bend=12, lean=0, twist=3, nod=-8, turn=0, loll=0, tip=-12, hips=(0, 0.02, 0.02))
ARCH = dict(ARMS, lt=(0.07, 0.26, -0.96), ls=(0.04, 0.76, -0.65), lo=(0.05, 0.62, -0.78),
            rt=(-0.08, 0.10, -0.99), rs=(-0.05, 0.56, -0.83), ro=(-0.08, 0.34, -0.94),
            bend=-12, lean=0, twist=6, nod=-22, turn=0, loll=2, tip=5, hips=(0, -0.02, 0.0))
IN = dict(HANG, bend=-1, nod=-15, rs=(-0.05, 0.48, -0.88), ls=(0.04, 0.19, -0.98))
DRIFTED = dict(HANG, bend=3, nod=-8, loll=5, rt=(-0.08, -0.40, -0.91), rs=(-0.05, 0.30, -0.95),
               ls=(0.04, 0.24, -0.97))
DOWN = dict(HANG, bend=5, nod=12, turn=14, loll=4, rs=(-0.05, 0.38, -0.92))
BREATHING = [(0, HANG), (24, IN), (48, DRIFTED), (60, IN), (78, DOWN), (96, HANG)]


def main():
    out = os.path.abspath(sys.argv[sys.argv.index("--") + 1])
    os.makedirs(out, exist_ok=True)
    G.CLIPS.clear()
    # The same rig and export as every other clip, with no bobbing of the hips between keys.
    G.SETTLED.update(("Rope_Swing", "Rope_Hang"))
    G.CLIPS["Rope_Swing"] = (False, [(0, HANG), (APART, TUCK), (APART * 2, ARCH)])
    G.CLIPS["Rope_Hang"] = (True, BREATHING)
    G.ease = lambda rig, loops: None
    G.make("Rope_Swing", out)
    G.make("Rope_Hang", out)


if __name__ == "__main__":
    main()
