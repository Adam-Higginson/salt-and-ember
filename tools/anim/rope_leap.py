"""Leaping off the rope swing (#1204), keyed here in Blender (no bought clips).

    blender -b --python tools/anim/rope_leap.py -- OUT_FOLDER

Intent: "I let go at the top and I'm flying." The hips go first, the chest opens, the arms
come off the rope and out for balance, the legs never match; then the feet look for the
ground, the knees take it and they come up ready to run.

Writes two GLBs. RopeLeap plays them in time with the real flight, so the seconds here are
only the spacing of the poses; RopeLeap's constants name the same frames.

Rope_Leap, a whole big leap with contacts only from TOUCH on (both feet):
    0 spring   4 open   9 fly   18 drift   27 late   34 reach   40 touch   45 deep   58 up
Rope_Leap_Else, still poses for the other ways of leaving:
    0 hop (a small swing)   10 back (flying the way you aren't facing)   20 fall (a drop)

Poses are written as in grave_clips.py, whose rig this uses (+x the body's left, -y its
front, +z towards the head).
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import grave_clips as G  # noqa: E402

# The last pull: elbows drawn back past the ribs, legs kicked through.
SPRING = dict(ra=(-0.45, -0.45, -0.55), rf=(0.35, -0.80, 0.45), rh=(0.2, -0.7, 0.6),
              la=(0.40, -0.60, -0.40), lf=(-0.35, -0.75, 0.55), lh=(-0.2, -0.65, 0.7),
              lt=(0.10, -0.80, -0.60), ls=(0.05, -0.35, -0.94), lo=(0.06, -0.80, -0.60),
              rt=(-0.12, -0.58, -0.80), rs=(-0.05, 0.10, -0.99), ro=(-0.12, -0.60, -0.80),
              bend=4, lean=0, twist=5, nod=-10, turn=0, loll=2, tip=-14, hips=(0, -0.02, 0))
# Hips lead, chest opens, the hands are off and going down and out past the shoulders.
OPEN = dict(ra=(-0.88, -0.22, -0.12), rf=(-0.74, -0.67, -0.02), rh=(-0.68, -0.73, -0.06),
            la=(0.82, -0.05, -0.57), lf=(0.70, -0.50, -0.51), lh=(0.65, -0.55, -0.52),
            lt=(0.10, -0.45, -0.89), ls=(0.05, 0.25, -0.97), lo=(0.07, -0.40, -0.92),
            rt=(-0.12, 0.25, -0.96), rs=(-0.06, 0.75, -0.66), ro=(-0.08, 0.22, -0.97),
            bend=-20, twist=8, nod=-18, turn=0, loll=4, tip=6, hips=(0, -0.04, 0))
# The top: one arm flung high ahead, the other out behind, a knee up and a leg long.
FLY = dict(ra=(-0.45, -0.42, 0.79), rf=(-0.30, -0.62, 0.72), rh=(-0.28, -0.66, 0.70),
           la=(0.87, 0.36, -0.34), lf=(0.85, 0.0, -0.52), lh=(0.82, -0.12, -0.56),
           lt=(0.14, -0.92, -0.36), ls=(0.08, 0.15, -0.99), lo=(0.08, -0.45, -0.89),
           rt=(-0.10, 0.55, -0.83), rs=(-0.08, 0.80, -0.59), ro=(-0.08, 0.20, -0.98),
           bend=-32, lean=0, twist=12, nod=-18, turn=6, loll=6, tip=16, hips=(0, -0.02, 0))
# Still up there: everything has moved on, nothing is held.
DRIFT = dict(FLY, ra=(-0.75, -0.35, 0.55), rf=(-0.60, -0.70, 0.38), rh=(-0.55, -0.78, 0.3),
             la=(0.62, 0.55, -0.56), lf=(0.70, 0.18, -0.69), lh=(0.7, 0.0, -0.71),
             lt=(0.13, -0.52, -0.84), ls=(0.07, 0.55, -0.83), rt=(-0.10, -0.10, -0.99),
             rs=(-0.08, 0.96, -0.27), ro=(-0.08, 0.55, -0.83), bend=-16, twist=2, nod=-4,
             turn=-2, loll=-1, tip=10)
# Long in the air: the arms come round again, the back leg swings under.
LATE = dict(DRIFT, ra=(-0.82, -0.10, 0.56), rf=(-0.56, -0.48, 0.68), rh=(-0.5, -0.55, 0.66),
            la=(0.85, 0.15, -0.50), lf=(0.70, -0.32, -0.64), lh=(0.65, -0.4, -0.65),
            lt=(0.13, -0.86, -0.49), ls=(0.07, 0.02, -1.0), rt=(-0.10, 0.0, -1.0),
            rs=(-0.08, 0.65, -0.76), ro=(-0.08, -0.05, -1.0), bend=-8, twist=6, nod=2,
            turn=4, loll=3, tip=5)
# Feet looking for the ground: one hand ahead at the shoulder, the other low by the hip.
REACH = dict(ra=(-0.45, -0.80, -0.40), rf=(-0.25, -0.92, 0.28), rh=(-0.2, -0.95, 0.2),
             la=(0.55, -0.15, -0.82), lf=(0.32, -0.74, -0.59), lh=(0.28, -0.8, -0.54),
             lt=(0.13, -0.66, -0.74), ls=(0.07, -0.22, -0.97), lo=(0.08, -0.80, -0.58),
             rt=(-0.12, -0.34, -0.93), rs=(-0.06, 0.18, -0.98), ro=(-0.10, -0.62, -0.78),
             bend=5, twist=8, nod=6, turn=0, loll=3, tip=-5, hips=(0, 0, 0))
# First the feet.
TOUCH = dict(ra=(-0.52, -0.62, -0.35), rf=(-0.25, -0.92, -0.10), rh=(-0.2, -0.92, -0.25),
             la=(0.60, -0.50, -0.48), lf=(0.36, -0.88, -0.22), lh=(0.25, -0.9, -0.35),
             lt=(0.15, -0.62, -0.78), ls=(0.06, 0.28, -0.96), lo=(0.14, -0.85, -0.50),
             rt=(-0.15, -0.50, -0.87), rs=(-0.06, 0.40, -0.92), ro=(-0.18, -0.85, -0.50),
             bend=14, twist=2, nod=4, loll=0, tip=3)
# The knees take the weight, the chest comes after them, a hand nearly to the ground.
DEEP = dict(ra=(-0.45, -0.55, -0.70), rf=(-0.18, -0.75, -0.62), rh=(-0.1, -0.6, -0.8),
            la=(0.72, -0.25, -0.64), lf=(0.45, -0.72, -0.52), lh=(0.35, -0.7, -0.62),
            lt=(0.24, -0.97, -0.08), ls=(0.06, 0.64, -0.77), lo=(0.14, -0.84, -0.52),
            rt=(-0.22, -0.92, -0.36), rs=(-0.06, 0.70, -0.71), ro=(-0.20, -0.84, -0.52),
            bend=32, twist=-2, nod=-6, tip=8)
UP = dict(ra=(-0.40, -0.05, -0.92), rf=(-0.24, -0.35, -0.90), rh=(-0.2, -0.3, -0.93),
          la=(0.36, 0.02, -0.93), lf=(0.26, -0.22, -0.94), lh=(0.2, -0.2, -0.96),
          lt=(0.09, -0.10, -0.99), ls=(0.05, 0.10, -0.99), lo=(0.12, -0.86, -0.48),
          rt=(-0.10, -0.06, -0.99), rs=(-0.05, 0.08, -0.99), ro=(-0.14, -0.86, -0.48),
          bend=3, twist=0, nod=0, turn=0, loll=0, tip=0)

# A small swing: arms well down, legs nearly under them.
HOP = dict(FLY, ra=(-0.65, -0.15, -0.75), rf=(-0.52, -0.58, -0.63), rh=(-0.48, -0.65, -0.59),
           la=(0.62, 0.15, -0.77), lf=(0.48, -0.38, -0.79), lh=(0.45, -0.45, -0.77),
           lt=(0.12, -0.70, -0.70), ls=(0.06, 0.34, -0.94), lo=(0.08, -0.55, -0.83),
           rt=(-0.09, -0.05, -1.0), rs=(-0.06, 0.48, -0.87), ro=(-0.08, 0.20, -0.98),
           bend=2, twist=6, nod=-6, turn=0, loll=3, tip=1)
# Going backwards: rounded, elbows in and bent, knees up, looking over a shoulder to where
# they'll come down.
BACK = dict(FLY, ra=(-0.48, -0.50, -0.72), rf=(0.05, -0.86, 0.50), rh=(0.08, -0.9, 0.42),
            la=(0.52, -0.40, -0.75), lf=(-0.08, -0.90, 0.42), lh=(-0.1, -0.93, 0.34),
            lt=(0.13, -0.90, -0.42), ls=(0.06, 0.10, -1.0), lo=(0.07, -0.65, -0.76),
            rt=(-0.12, -0.70, -0.71), rs=(-0.06, 0.50, -0.87), ro=(-0.10, -0.30, -0.95),
            bend=26, twist=24, nod=4, turn=58, loll=5, tip=-8)
# Just letting go: arms out and low with soft elbows, looking down at the water.
FALL = dict(ra=(-0.80, -0.15, -0.58), rf=(-0.70, -0.48, -0.52), rh=(-0.66, -0.55, -0.5),
            la=(0.82, -0.04, -0.57), lf=(0.70, -0.36, -0.62), lh=(0.65, -0.42, -0.63),
            lt=(0.10, -0.48, -0.87), ls=(0.05, 0.36, -0.93), lo=(0.07, -0.50, -0.86),
            rt=(-0.09, -0.12, -0.99), rs=(-0.05, 0.46, -0.89), ro=(-0.08, -0.05, -1.0),
            bend=6, twist=4, nod=20, turn=0, loll=2, tip=0, hips=(0, 0, 0))

CLIPS = {
    "Rope_Leap": (False, [(0, SPRING), (4, OPEN), (9, FLY), (18, DRIFT), (27, LATE), (34, REACH),
                          (40, TOUCH), (45, DEEP), (58, UP)]),
    "Rope_Leap_Else": (False, [(0, HOP), (10, BACK), (20, FALL)]),
}


def main():
    out = os.path.abspath(sys.argv[sys.argv.index("--") + 1])
    os.makedirs(out, exist_ok=True)
    G.CLIPS.clear()
    G.CLIPS.update(CLIPS)
    # No bobbing of the hips between keys.
    G.SETTLED.update(CLIPS)
    for name in CLIPS:
        G.make(name, out)


if __name__ == "__main__":
    main()
