"""Clem at Nell's pot, and the flag on the quay. Made here in Blender, on the twins' own rigs.

    blender -b --factory-startup --python tools/anim/kitchen_clips.py -- MODEL_GLB POSES_JSON OUT_FOLDER [--film] [CLIP ...]

POSES_JSON is from tools/anim/sample_poses.tscn and needs Cal:0 and Idle (see opening_clips.py, whose
body, curves and hands these are). For each of twin_boy and twin_girl:

    py tools/character/clip.py add twin_boy Stir_Pot OUT_FOLDER/Stir_Pot.glb --kind=meshy_fingers

    Stir_Pot     stood at the pot, the right fist going round with the spoon (loops, two turns)
    Flag_Ready   the flag held by its two top corners in front of the chest, waiting (loops)
    Flag_Wave    up over their head and swung from side to side (loops, two swings, the second bigger)

The spoon and the flag aren't in the clips: the game hangs them from the hands.
"""

import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import opening_clips as O  # noqa: E402

TURN = 1.3
# How far above the chest a waving fist is, in metres: under the length of the arm.
REACH = .312


def every(length, value, steps=40):
    """Keys for a function of the time, all round a loop."""
    return [(length * k / steps, value(length * k / steps)) for k in range(steps + 1)]


def planted(body, **heels):
    """Feet where Idle has them. A heel (Left=, Right=, degrees as a function of the time) comes up over
    the ball of its foot, which stays where it is: a foot with no weight on it is never flat."""
    out = {}
    for side in ("Left", "Right"):
        p, r = body.clips["Idle"][0][side + "Foot"]
        flat = r @ body.cal[side + "Foot"][1].inverted()
        way = flat @ O.AHEAD
        yaw = math.degrees(math.atan2(way.x, way.z))
        ball = O.turned(O.UP, yaw) @ (body.cal[side + "Toes"][0] - body.cal[side + "Foot"][0])
        heel = heels.get(side, lambda t: 0.0)

        def foot(t, p=p, yaw=yaw, ball=ball, heel=heel):
            up = max(0.0, heel(t))
            return p + ball - O.turned(O.turned(O.UP, yaw) @ O.LEFT, up) @ ball, yaw, up
        out[side + "Foot"] = foot
    return out


def swung(turn):
    """From one side to the other and back, hanging a little at each end."""
    return math.sin(turn + .22 * math.sin(2 * turn))


def standing(body, length, say, heels=None, **hands):
    rest = body.cal["Hips"][0]
    hips = body.clips["Idle"][0]["Hips"][0]
    said = dict(face=0, x=hips.x - rest.x, z=hips.z - rest.z, look=0, twist=0, tilt=0)
    said.update(say)
    # Godot puts a clip's first frame over the character's own spot.
    for k in "xz":
        off = O.curve(said[k], 0.0)
        said[k] = off if isinstance(said[k], (int, float)) else said[k]
    return dict(length=length, loops=True, say=said, views=((2.4, 1.3, 1.6), (.3, 1.6, -3.0)),
                **{"from": [("Idle", None, 1)]}, **planted(body, **(heels or {})), **hands)


def stir(body):
    """The whole child stirs: the hips go round first, the chest and the shoulder after them, and the fist
    last. A heel comes up as they reach over. Half way through they look up from the pot, to see who saw."""
    length = 2 * TURN
    round_ = lambda t, late=0.0: 2 * math.pi * (t - late) / TURN
    hip = body.clips["Idle"][0]["Hips"][0]
    # Up in a moment and slowly back to the pot.
    glance = lambda t: O.ease(min(max((t - 1.35) / .30, 0), 1)) * (1 - O.ease(min(max((t - 1.95) / .45, 0), 1)))
    fine = lambda value: every(length, value, 80)
    say = dict(
        x=fine(lambda t: .026 * math.sin(round_(t, -.16))),
        z=fine(lambda t: .028 + .024 * math.cos(round_(t, -.16))),
        y=fine(lambda t: hip.y - .016 - .010 * math.cos(round_(t, -.10))),
        bend=fine(lambda t: 18 + 5.0 * math.cos(round_(t, -.06)) - 3 * glance(t)),
        lean=fine(lambda t: -5.5 * math.sin(round_(t, -.05))),
        twist=fine(lambda t: 7 + 7.0 * math.sin(round_(t, -.03))),
        shrug_R=fine(lambda t: 6 + 5.0 * math.cos(round_(t))),
        shrug_L=fine(lambda t: 3 + 2.0 * math.sin(round_(t, .2))),
        nod=fine(lambda t: 27 + 2.5 * math.sin(round_(t, .16)) - 17 * glance(t)),
        look=fine(lambda t: -6 + 4.0 * math.sin(round_(t, .10)) + 26 * glance(t - .03)),
        tilt=fine(lambda t: 6 + 3.0 * math.sin(2 * math.pi * t / length) - 9 * glance(t - .08)),
    )
    right = dict(
        held=1, grip=.86,
        wrist=(fine(lambda t: -.075 + .060 * math.sin(round_(t))),
               fine(lambda t: .875 + .012 * math.sin(round_(t) + 1)),
               fine(lambda t: .300 + .050 * math.cos(round_(t)))),
        fingers=(.55, -.20, .80), palm=(.60, -.70, -.35), elbow=(-1.0, -.45, -.25))
    # The other rests on the front of the range.
    left = dict(held=1, grip=.30, wrist=(.175, .780, .215), fingers=(-.25, -.30, .92), palm=(0, -1, -.2),
                elbow=(1.0, -.35, -.5))
    heels = dict(Left=lambda t: 13 + 11 * math.cos(round_(t, -.10)),
                 Right=lambda t: 7 * max(0.0, math.cos(round_(t, .05))))
    return standing(body, length, say, heels, LeftHand=left, RightHand=right)


def _corner(side, x, y, z):
    """A fist on a top corner of the flag, knuckles away from them."""
    way = 1 if side == "Left" else -1
    return dict(held=1, grip=.84, wrist=(x, y, z), fingers=(-way * .55, .45, .70), palm=(-way * .35, -.20, .92),
                elbow=(way * 1.0, -.55, -.35))


def ready(body):
    """Held out in front and hardly able to wait: from one foot to the other, and two little bounces."""
    length = 2.4
    hip = body.clips["Idle"][0]["Hips"][0]
    fine = lambda value: every(length, value, 80)
    side_ = lambda t, late=0.0: swung(2 * math.pi * (t - late) / length)
    breath = lambda t: math.sin(4 * math.pi * t / length)

    def bounce(t):
        u = (t % length - 1.35) / .30
        return math.sin(math.pi * (u % 1)) ** 2 * (1.0 if u < 1 else .7) if 0 <= u < 2 else 0.0
    say = dict(x=fine(lambda t: .026 * side_(t)), y=fine(lambda t: hip.y - .010 + .003 * breath(t) + .024 * bounce(t)),
               bend=fine(lambda t: 2 - 1.5 * breath(t) - 3 * bounce(t - .05)), lean=fine(lambda t: 4 * side_(t, .10)),
               twist=fine(lambda t: 4 * side_(t, .16)),
               shrug=fine(lambda t: 3 + 2 * breath(t - .1) + 6 * bounce(t - .06)),
               nod=fine(lambda t: -4 + 3 * bounce(t - .1)), tilt=fine(lambda t: -5 * side_(t, .22)),
               look=fine(lambda t: 3 * side_(t, .3)))
    hands = {side + "Hand": _corner(
        side, fine(lambda t, way=way: way * .205 + .026 * side_(t, .14)),
        fine(lambda t, way=way: .945 + .010 * breath(t - .15) + way * .012 * side_(t, .24) + .040 * bounce(t - .08)), .235)
        for side, way in (("Left", 1), ("Right", -1))}
    heels = {side: lambda t, way=way: 14 * max(0.0, -way * side_(t, .06)) + 20 * bounce(t)
             for side, way in (("Left", 1), ("Right", -1))}
    return standing(body, length, say, heels, **hands)


def wave(body):
    """Up and over, all of them in it: the hips go first, on to one foot, and the other heel comes up; the
    chest follows, then the arms, then the head. The second swing is bigger than the first."""
    beat = 1.1
    length = 2 * beat
    hip = body.clips["Idle"][0]["Hips"][0]
    fine = lambda value: every(length, value, 88)
    big = lambda t: 1 - .16 * math.cos(2 * math.pi * (t - .2) / length)
    swing = lambda t, late=0.0: big(t - late) * swung(2 * math.pi * (t - late) / beat)
    say = dict(
        x=fine(lambda t: .052 * swing(t)),
        # Down through the middle, up at each end.
        y=fine(lambda t: hip.y - .040 + .046 * abs(swing(t)) ** 1.5),
        bend=fine(lambda t: -4 - 5 * abs(swing(t, .06))), lean=fine(lambda t: 11 * swing(t, .07)),
        twist=fine(lambda t: 10 * swing(t, .10)),
        shrug=fine(lambda t: 13 + 4 * abs(swing(t, .1))), swell=5,
        nod=fine(lambda t: -10 - 4 * abs(swing(t, .15))), look=fine(lambda t: 6 * swing(t, .17)),
        tilt=fine(lambda t: -8 * swing(t, .19)),
    )
    hands = {}
    for side, way in (("Left", 1), ("Right", -1)):
        # One arm a little behind the other: never a pair. Said from the chest, so that however far they
        # sway the elbows never lock: an arm at its full length snaps when it comes back.
        late = .13 if side == "Left" else .16
        x = fine(lambda t, way=way, late=late: way * .235 + .050 * swing(t, late))
        # The hand on the side they swing towards drops, the other goes higher.
        y = fine(lambda t, way=way, late=late: REACH - way * .030 * swing(t, late) - .012 * swing(t, late) ** 2)
        hands[side + "Hand"] = dict(_corner(side, x, y, .055), carried=True)
    heels = {side: lambda t, way=way: 32 * max(0.0, -way * swing(t, .03)) ** 1.3
             for side, way in (("Left", 1), ("Right", -1))}
    return standing(body, length, say, heels, **hands)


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
