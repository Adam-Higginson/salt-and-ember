"""How islanders go down, or lean in, to pick something up and put it back (#1006), made here in
Blender with the body and the loose arms of react_clips.py: no bought clips.

    blender -b --factory-startup --python tools/anim/react/reach_clips.py -- UAL1_GLB OUT_FOLDER

Writes OUT_FOLDER/<clip>.glb, which a cast file lists by path under the clip's name. The game
closes the right hand on the handle itself (HeldProp), whoever's hand it is, so that arm is not
posed here: it hangs loose. What the body does is bring that shoulder near enough to reach.

    Stoop   down on bent knees to something at shin or knee height, and up again with it
    Stoop_Low   the same, right down on their heels, to something lying by their feet
    Reach   the weight goes forward and that shoulder in, to something at chest height

Take_Up (island_clips.py) is the one between, for a table top. `Islander` picks one by how high the
handle is and has the hand arrive when the body does: say so there (REACHES) if a time changes here.
"""

import os
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import react_clips  # noqa: E402
from react_clips import DOWN, FPS, Body, at, hand  # noqa: E402

# The free hand, out over its own knee: left to hang, it comes across the other one.
FREE = hand(-.37, .16, .92, (-.1, -.25, -1), (.5, -1, 0), (-1, .5, 0), held=.75, spread=.3)
STILL = dict(side=0, back=0, up=0, bend=0, hinge=0, turn=0, tilt=0, nod=0, look=0)


def stoop(_style):
    # The eyes find it, the hips go back and down, and the back folds over last, that shoulder
    # lowest. Coming up, the legs push first and the back straightens after them.
    return [at(0), at(.13, dict(nod=12, bend=2)),
            at(.70, dict(side=.035, back=.15, up=-.42, hinge=32, bend=40, turn=20, tilt=-8, nod=8), None, FREE),
            at(.92, dict(up=-.44, hinge=34, bend=43, turn=21, nod=9)),
            at(1.24, dict(side=.012, back=.09, up=-.21, hinge=20, bend=30, turn=10, tilt=-3, nod=8)),
            at(1.62, dict(side=-.006, back=.015, up=-.012, hinge=2, bend=7, turn=1, tilt=0, nod=3), None, DOWN),
            at(1.95, STILL), at(2.05)]


def stoop_low(_style):
    # The mallets and the needle lie lower than the arm hangs from a stoop. The knees fold
    # further, no more than the arm needs to come down on it nearly straight: any lower and the
    # forearm lies along whatever the thing is on.
    return [at(0), at(.13, dict(nod=12, bend=2)),
            at(.70, dict(side=.035, back=.14, up=-.50, hinge=34, bend=42, turn=23, tilt=-10, nod=6), None, FREE),
            at(.92, dict(up=-.52, hinge=35, bend=44, turn=24, nod=7)),
            at(1.24, dict(side=.012, back=.09, up=-.25, hinge=22, bend=31, turn=11, tilt=-4, nod=7)),
            at(1.62, dict(side=-.006, back=.015, up=-.016, hinge=2, bend=7, turn=1, tilt=0, nod=3), None, DOWN),
            at(1.95, STILL), at(2.05)]


def lean(_style):
    # Over a doorstep they can't stand on: folded at the hips with that shoulder leading, the
    # weight on the balls of the feet, and pushed back upright by the legs.
    return [at(0), at(.12, dict(nod=6)),
            at(.58, dict(side=.015, back=-.035, up=-.035, hinge=18, bend=20, turn=27, tilt=-4, nod=2)),
            at(.78, dict(back=-.038, hinge=19, bend=21, turn=28)),
            at(1.12, dict(side=.004, back=-.012, up=-.012, hinge=6, bend=8, turn=9, tilt=-1, nod=3)),
            at(1.42, dict(side=-.003, back=0, up=-.002, hinge=0, bend=1, turn=1, tilt=0, nod=1)),
            at(1.60, STILL), at(1.70)]


CLIPS = {"Stoop": stoop, "Stoop_Low": stoop_low, "Reach": lean}


def main():
    words = sys.argv[sys.argv.index("--") + 1:]
    source, out = os.path.abspath(words[0]), os.path.abspath(words[1])
    os.makedirs(out, exist_ok=True)
    react_clips.CLIPS = CLIPS
    body = Body(source)
    for clip in CLIPS:
        action, length = body.make(clip, "plain")
        path = os.path.join(out, clip + ".glb")
        body.export(action, length, clip, path)
        print("CLIP", clip, length, "frames", length / FPS, "s", path)


if __name__ == "__main__":
    main()
