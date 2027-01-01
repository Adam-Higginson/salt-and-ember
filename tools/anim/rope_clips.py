"""The poses of the rope swing (#1204), keyed here in Blender (no bought clips).

    blender -b --python tools/anim/rope_clips.py -- OUT_FOLDER

Writes Rope_Swing.glb, which isn't a movement but three poses a third of a second apart,
for RopePose to go between as the stick asks, with its own lag on top:

Rope_Hang is a loop for a rope that is nearly still: a breath, a foot that drifts, a look
down at the water.

Rope_Swing's frames:
    0    hang   both hands up in front, long in the back, the rope between crossed legs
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
# The legs take the rope between them: knees up, ankles crossed round its tail. Not matched:
# the right knee rides higher, and the left ankle crosses behind.
HANG = dict(ARMS, lt=(0.15, -0.52, -0.84), ls=(-0.20, 0.34, -0.92), lo=(0.05, -0.55, -0.83),
            rt=(-0.15, -0.68, -0.72), rs=(0.20, 0.20, -0.96), ro=(-0.08, -0.45, -0.89),
            bend=2, lean=0, twist=5, nod=-12, turn=0, loll=3, tip=0, hips=(0, 0, 0))
TUCK = dict(ARMS, lt=(0.24, -0.95, -0.14), ls=(-0.04, -0.46, -0.89), lo=(0.06, -0.93, -0.36),
            rt=(-0.28, -0.88, -0.36), rs=(0.02, -0.18, -0.98), ro=(-0.14, -0.88, -0.45),
            bend=10, lean=0, twist=3, nod=-8, turn=0, loll=0, tip=-12, hips=(0, 0.02, 0.02))
# Chest pushed on past the rope and the knees well bent, so the body hangs along the rope
# and doesn't fly out flat behind it.
ARCH = dict(ARMS, lt=(0.13, 0.10, -0.99), ls=(0.00, 0.90, -0.44), lo=(0.05, 0.70, -0.71),
            rt=(-0.15, -0.16, -0.97), rs=(-0.01, 0.76, -0.65), ro=(-0.08, 0.50, -0.86),
            bend=-9, lean=0, twist=6, nod=-22, turn=0, loll=2, tip=3, hips=(0, -0.02, 0.0))
IN = dict(HANG, bend=-1, nod=-15, rs=(0.20, 0.26, -0.94), ls=(-0.20, 0.38, -0.90))
DRIFTED = dict(HANG, bend=3, nod=-8, loll=5, rt=(-0.15, -0.74, -0.66), rs=(0.20, 0.10, -0.97),
               ls=(-0.20, 0.42, -0.88))
DOWN = dict(HANG, bend=5, nod=12, turn=14, loll=4, rs=(0.20, 0.24, -0.95))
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
