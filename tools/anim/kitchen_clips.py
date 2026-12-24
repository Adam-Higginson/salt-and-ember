"""Clem at Nell's pot, and the flag on the quay. Made here in Blender, on the twins' own rigs.

    blender -b --factory-startup --python tools/anim/kitchen_clips.py -- MODEL_GLB POSES_JSON OUT_FOLDER [--film] [CLIP ...]

POSES_JSON is from tools/anim/sample_poses.tscn and needs Cal:0 and Idle (see opening_clips.py, whose
body, curves and hands these are). For each of twin_boy and twin_girl:

    py tools/character/clip.py add twin_boy Stir_Pot OUT_FOLDER/Stir_Pot.glb --kind=meshy_fingers

    Stir_Pot     stood at the pot, the right fist going round with the spoon (loops, two turns)
    Flag_Ready   the flag held by its two top corners in front of the chest, waiting (loops)
    Flag_Wave    up over their head and swung from side to side (loops, one swing each way)

The spoon and the flag aren't in the clips: the game hangs them from the hands.
"""

import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import opening_clips as O  # noqa: E402

TURN = 1.3


def every(length, value, steps=40):
    """Keys for a function of the time, all round a loop."""
    return [(length * k / steps, value(length * k / steps)) for k in range(steps + 1)]


def planted(body):
    """Feet where Idle has them."""
    out = {}
    for side in ("Left", "Right"):
        p, r = body.clips["Idle"][0][side + "Foot"]
        way = (r @ body.cal[side + "Foot"][1].inverted()) @ O.AHEAD
        out[side + "Foot"] = [(0, p.x, p.y, p.z, math.degrees(math.atan2(way.x, way.z)), 0)]
    return out


def standing(body, length, say, **hands):
    rest = body.cal["Hips"][0]
    hips = body.clips["Idle"][0]["Hips"][0]
    said = dict(face=0, x=hips.x - rest.x, z=hips.z - rest.z, look=0, twist=0, tilt=0)
    said.update(say)
    # Godot puts a clip's first frame over the character's own spot.
    for k in "xz":
        off = O.curve(said[k], 0.0)
        said[k] = off if isinstance(said[k], (int, float)) else said[k]
    return dict(length=length, loops=True, say=said, views=((2.4, 1.3, 1.6), (.3, 1.6, -3.0)),
                **{"from": [("Idle", None, 1)]}, **planted(body), **hands)


def stir(body):
    """The fist goes round over the pot; the shoulders and the head follow it a little."""
    length = 2 * TURN
    round_ = lambda t: 2 * math.pi * t / TURN
    hip = body.clips["Idle"][0]["Hips"][0]
    say = dict(
        x=every(length, lambda t: .012 * math.sin(round_(t) - .6)),
        z=every(length, lambda t: .025 + .012 * math.cos(round_(t) - .6)),
        y=hip.y - .012,
        bend=every(length, lambda t: 19 + 2.0 * math.cos(round_(t) - .4)),
        lean=every(length, lambda t: -3.5 * math.sin(round_(t) - .5)),
        twist=every(length, lambda t: 7 + 4.0 * math.sin(round_(t) - .3)),
        shrug_R=every(length, lambda t: 5 + 2.5 * math.cos(round_(t))),
        nod=every(length, lambda t: 27 + 1.5 * math.sin(round_(t) - 1)),
        look=every(length, lambda t: -6 + 3.0 * math.sin(round_(t) - .8)),
        tilt=every(length, lambda t: 6 + 2.0 * math.sin(2 * math.pi * t / length)),
    )
    right = dict(
        held=1, grip=.86,
        wrist=(every(length, lambda t: -.075 + .060 * math.sin(round_(t))),
               every(length, lambda t: .875 + .012 * math.sin(round_(t) + 1)),
               every(length, lambda t: .300 + .050 * math.cos(round_(t)))),
        fingers=(.55, -.20, .80), palm=(.60, -.70, -.35), elbow=(-1.0, -.45, -.25))
    # The other rests on the front of the range.
    left = dict(held=1, grip=.30, wrist=(.175, .780, .215), fingers=(-.25, -.30, .92), palm=(0, -1, -.2),
                elbow=(1.0, -.35, -.5))
    return standing(body, length, say, LeftHand=left, RightHand=right)


def _corner(side, x, y, z):
    """A fist on a top corner of the flag, knuckles away from them."""
    way = 1 if side == "Left" else -1
    return dict(held=1, grip=.84, wrist=(x, y, z), fingers=(-way * .55, .45, .70), palm=(-way * .35, -.20, .92),
                elbow=(way * 1.0, -.55, -.35))


def ready(body):
    """Held out in front, breathing, a little jiggle to see."""
    length = 2.4
    hip = body.clips["Idle"][0]["Hips"][0]
    breath = lambda t: math.sin(2 * math.pi * t / length)
    say = dict(y=every(length, lambda t: hip.y + .004 * breath(t)), bend=every(length, lambda t: 1 - 1.5 * breath(t)),
               lean=every(length, lambda t: 3.5 * breath(t + .3)), shrug=every(length, lambda t: 2 + 2 * breath(t - .2)),
               nod=-4)
    hands = {side + "Hand": _corner(side, every(length, lambda t, way=way: way * .205 + .030 * breath(t + .3)),
                                   every(length, lambda t, way=way: .945 + .025 * breath(t - .15) + way * .018 * breath(t + .6)), .235)
             for side, way in (("Left", 1), ("Right", -1))}
    return standing(body, length, say, **hands)


def wave(body):
    """Both arms up and over: the hips go one way as the flag goes the other, up on their toes at each end."""
    length = 1.1
    hip = body.clips["Idle"][0]["Hips"][0]
    swing = lambda t, late=0.0: math.sin(2 * math.pi * (t - late) / length)
    say = dict(
        x=every(length, lambda t: -.028 * swing(t)),
        y=every(length, lambda t: hip.y - .018 + .030 * abs(swing(t, .04))),
        bend=-7, lean=every(length, lambda t: 10 * swing(t, .03)), twist=every(length, lambda t: 9 * swing(t, .07)),
        shrug=15, swell=5,
        nod=-11, look=every(length, lambda t: 4 * swing(t, .1)), tilt=every(length, lambda t: -6 * swing(t, .12)),
    )
    hands = {}
    for side, way in (("Left", 1), ("Right", -1)):
        x = every(length, lambda t, way=way: way * .265 + .105 * swing(t, .02))
        # The hand on the side they swing towards drops, the other goes higher.
        y = every(length, lambda t, way=way: 1.375 - way * .045 * swing(t, .02) - .025 * swing(t, .02) ** 2)
        hands[side + "Hand"] = _corner(side, x, y, .115)
    return standing(body, length, say, **hands)


CLIPS = {"Stir_Pot": stir, "Flag_Ready": ready, "Flag_Wave": wave}


def main():
    words = sys.argv[sys.argv.index("--") + 1:]
    film = "--film" in words
    words = [w for w in words if w != "--film"]
    model, said, folder = os.path.abspath(words[0]), words[1], os.path.abspath(words[2])
    os.makedirs(folder, exist_ok=True)
    with open(said, encoding="utf-8") as handle:
        body = O.Body(json.load(handle))
    for name in words[3:] or CLIPS:
        O.CLIPS[name] = CLIPS[name]
        O.make(name, body, model, folder, film)


if __name__ == "__main__":
    main()
