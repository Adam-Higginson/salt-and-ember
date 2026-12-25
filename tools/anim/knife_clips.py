"""Grandad's knife, from Nell's hand to yours.

    blender -b --factory-startup --python tools/anim/knife_clips.py -- MODEL_GLB POSES_JSON WHO OUT_FOLDER [--film]

WHO is nell or a twin (twin_boy, twin_girl). POSES_JSON has that character's Cal:0 and Idle:0
(tools/anim/sample_poses.tscn); the body, curves and hands are opening_clips.py's. Then, for each:

    py tools/character/clip.py add nell Knife_Offer OUT_FOLDER/Knife_Offer.glb --kind=meshy_fingers

    Knife_Offer    Nell brings it up and out, handle towards you, and leans down to you (holds)
    Knife_Let_Go   your fingers close; hers go over them a moment; she draws back and stands up
    Knife_Reach    your hand comes out, open, palm up (holds)
    Knife_Take     it closes on the handle and draws the knife in, to look at it (holds)

The game plays a twin's Knife_Take as knife_grip.py leaves it (registered as Knife_Grasp),
with the fingers and thumb round the handle.

The two stand APART metres apart, facing each other, and meet on the line between them: she holds
it by the blade's back just ahead of the handle, you by the handle. `Knife` (the game's prop) rides
whichever hand has it, lying along the line the closed fingers make.
"""

import json
import os
import sys

from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import opening_clips as O  # noqa: E402

# Metres between where the two stand.
APART = 0.70
# How high the knife changes hands, and how far ahead of each the hand then is.
HEIGHT = 0.83
AHEAD_YOURS, AHEAD_HERS = 0.29, 0.32
# Nell stands this much higher in the game than the rig posed here (her hips 0.98, not 0.88):
# her hand is said that much lower, to meet yours.
NELL_SINK = 0.10
# From the wrist to the middle of what the hand holds, as HandHold has it.
ALONG, OUT = 0.072, 0.028


def wrist_for(at, fingers, palm):
    """Where the wrist goes to hold something at `at` with the hand lying so."""
    return Vector(at) - Vector(fingers).normalized() * ALONG - Vector(palm).normalized() * OUT


def channels(keys):
    """[(t, vector)] as three lists of keys."""
    return tuple([(t, v[k]) for t, v in keys] for k in range(3))


def hand(keys, grip, held=1, **more):
    """Keys: (t, where the held thing is, fingers, palm, elbow)."""
    return dict(held=held, grip=grip, **more,
                wrist=channels([(t, wrist_for(at, f, p)) for t, at, f, p, _ in keys]),
                fingers=channels([(t, Vector(f).normalized()) for t, _, f, _, _ in keys]),
                palm=channels([(t, Vector(p).normalized()) for t, _, _, p, _ in keys]),
                elbow=channels([(t, Vector(e)) for t, _, _, _, e in keys]))


def hangs(keys, grip):
    """An arm with nothing to do: keys of (t, where the wrist is). It hangs from the shoulder, straight
    down however far the back leans over it, and gets there after the back does."""
    return dict(held=[(0, 0), (.30, 1)], grip=grip, wrist=channels([(t, Vector(at)) for t, at in keys]),
                fingers=(-.12, -1, .16), palm=(-1, .1, -.25), elbow=(.45, -.2, -1), late=LATE)


# Seconds after the first each finger closes or opens: a hand shuts from the little finger up.
LATE = {"Little": 0, "Ring": .035, "Middle": .07, "Index": .10}
plain_solve = O.solve


def solve(body, spec, t):
    pose, missed = plain_solve(body, spec, t)
    for side in ("Left", "Right"):
        said = spec.get(side + "Hand") or {}
        for finger, late in said.get("late", {}).items():
            every, O.FINGERS = O.FINGERS, (finger,)
            O.close(body, pose, side, O.curve(said["grip"], max(0, t - late)), O.curve(said["held"], t))
            O.FINGERS = every
    return pose, missed


O.solve = solve


def stance(body, side):
    """A foot where Idle has it."""
    p = body.clips["Idle"][0][side + "Foot"][0]
    way = body.clips["Idle"][0][side + "Toes"][0] - p
    return [(0, p.x, p.y, p.z, O.math.degrees(O.math.atan2(way.x, way.z)), 0)]


def whole(body, length, say, **hands):
    hips = body.clips["Idle"][0]["Hips"][0]
    rest = body.cal["Hips"][0]
    base = dict(face=0, x=hips.x - rest.x, z=hips.z - rest.z, y=hips.y)
    for k, v in say.items():
        if k in ("y", "z"):
            base[k] = [(t, base[k] + d) for t, d in v]
        else:
            base[k] = v
    return dict(length=length, say=base, views=((-3.4, 1.1, 0.25), (-1.9, 1.3, 2.8)), **hands, **{
        "from": [("Idle", None, 1)], "LeftFoot": stance(body, "Left"), "RightFoot": stance(body, "Right")})


# ------------------------------------------------------------------ Nell
# Her right hand, palm down, fingers across: the knife lies along the line between you.
HERS = (1.0, -0.15, 0.25)
DOWN = (0.0, -1.0, 0.1)
HER_ELBOW = (-0.7, -0.6, -0.4)
MEET_HERS = (-0.02, HEIGHT - NELL_SINK, AHEAD_HERS)
SIDE = (-0.20, 0.80, 0.14)
# Where her other wrist hangs as she leans.
HANGING = (.310, .710, .134)


def offer(body):
    say = dict(
        y=[(0, 0), (0.35, -0.004), (1.0, -0.06), (1.6, -0.055)],
        z=[(0, 0), (1.0, 0.025), (1.6, 0.022)],
        bend=[(0, 0), (0.25, -2), (1.0, 23), (1.3, 21), (2.0, 21.5)],
        # Down onto the left leg, and the shoulder over it with her.
        x=[(0, 0), (.25, -.006), (1.05, .022), (2.0, .020)],
        roll=[(0, 0), (.3, .5), (1.1, -2.2), (2.0, -2)],
        lean=[(0, 0), (1.2, 2), (2.0, 2)],
        nod=[(0, 8), (0.5, 3), (1.1, 8), (2.0, 7)],
        tilt=[(0, 0), (1.1, 7), (2.0, 6)],
        look=0,
        twist=[(0, 0), (0.3, -5), (1.0, 3), (1.6, 2)],
    )
    return whole(body, 2.0, say, RightHand=hand([
        (0, SIDE, (0.5, -0.6, 0.6), (0.9, 0, 0), HER_ELBOW),
        (0.35, (-0.17, 0.79, 0.17), (0.8, -0.3, 0.4), DOWN, HER_ELBOW),
        (1.05, MEET_HERS, HERS, DOWN, HER_ELBOW),
        (2.0, MEET_HERS, HERS, DOWN, HER_ELBOW),
    ], grip=[(0, 0.62), (2.0, 0.62)]), LeftHand=hangs([
        (0, (.299, .786, .100)), (.35, (.300, .785, .078)), (.85, (.306, .725, .092)), (1.30, (.312, .708, .150)),
        (1.65, (.310, .710, .128)), (2.0, HANGING)], grip=[(0, .14), (.9, .20), (2.0, .17)]))


def let_go(body):
    say = dict(
        y=[(0, -0.055), (0.9, -0.058), (1.5, -0.075), (2.2, 0)],
        z=[(0, 0.022), (0.9, 0.028), (2.2, 0)],
        bend=[(0, 21.5), (0.5, 24), (1.0, 23), (1.5, 24), (2.2, 1)],
        nod=[(0, 7), (0.45, 11), (1.0, 4), (1.6, 8), (2.2, 6)],
        x=[(0, .020), (1.0, .024), (1.6, .014), (2.2, 0)],
        roll=[(0, -2), (1.0, -2.6), (1.7, -.6), (2.2, 0)],
        lean=[(0, 2), (1.1, 2.6), (2.2, 0)],
        tilt=[(0, 6), (0.9, 9), (2.2, 3)],
        look=0,
        twist=[(0, 2), (2.2, 0)],
    )
    over = (-0.02, HEIGHT - NELL_SINK + 0.045, AHEAD_HERS + 0.085)
    return whole(body, 2.2, say, RightHand=hand([
        (0, MEET_HERS, HERS, DOWN, HER_ELBOW),
        # Both of you have it for a moment; then up off the blade, over your fist, and away.
        (0.80, MEET_HERS, HERS, DOWN, HER_ELBOW),
        (1.00, (-0.02, HEIGHT - NELL_SINK + 0.08, AHEAD_HERS + 0.04), HERS, DOWN, HER_ELBOW),
        # Lands, gives with it, and lies there: a hand that arrives dead still is a machine's.
        (1.28, (over[0], over[1] + .008, over[2] - .008), HERS, DOWN, HER_ELBOW),
        (1.44, (over[0], over[1] - .004, over[2] - .002), HERS, DOWN, HER_ELBOW),
        (1.60, (over[0], over[1] - .001, over[2] - .004), HERS, DOWN, HER_ELBOW),
        (2.2, (-0.18, 0.79, 0.14), (0.5, -0.7, 0.5), (0.8, -0.3, 0), HER_ELBOW),
    ], grip=[(0, 0.62), (0.78, 0.62), (0.98, 0.12), (1.2, 0.2), (1.35, 0.45), (1.5, 0.4), (2.2, 0.25)], late=LATE),
        LeftHand=dict(hangs([(0, HANGING), (.55, (.310, .706, .140)), (1.15, (.311, .700, .148)), (1.65, (.308, .728, .150)),
                             (2.0, (.302, .772, .118)), (2.2, (.299, .784, .098))], grip=[(0, .17), (1.2, .22), (2.2, .14)]), held=1))


# ------------------------------------------------------------------ you
# Palm up under the handle, fingers across, so closing them takes it.
YOURS = (1.0, 0.05, 0.3)
UP = (0.0, 1.0, -0.05)
YOUR_ELBOW = (-0.7, -0.7, -0.3)
MEET_YOURS = (-0.02, HEIGHT, AHEAD_YOURS)
LOW = (-0.17, 0.62, 0.08)


def reach(body):
    say = dict(
        y=[(0, 0), (1.0, 0.004)],
        z=[(0, 0), (1.0, 0.012)],
        bend=[(0, 0), (0.3, -2), (1.0, 3), (2.0, 2)],
        # Up at Nell, then down to what she has, then up at her again.
        nod=[(0, -8), (0.45, -10), (0.95, 9), (1.45, 10), (1.85, -13), (2.4, -11)],
        tilt=[(0, 0), (1.0, -4), (2.4, -3)],
        look=0,
        swell=[(0, 0), (0.7, 6), (1.4, 2)],
    )
    return whole(body, 2.4, say, RightHand=hand([
        (0, LOW, (0.3, -0.9, 0.3), (1, 0, 0), YOUR_ELBOW),
        (0.45, (-0.13, 0.74, 0.19), (0.8, -0.2, 0.5), (0.4, 0.9, 0), YOUR_ELBOW),
        (0.95, (MEET_YOURS[0], HEIGHT - 0.03, AHEAD_YOURS), YOURS, UP, YOUR_ELBOW),
        (2.4, (MEET_YOURS[0], HEIGHT - 0.025, AHEAD_YOURS), YOURS, UP, YOUR_ELBOW),
    ], grip=[(0, 0.2), (0.5, 0.05), (2.4, 0.08)]))


def take(body):
    close_in = (-0.06, 0.83, 0.20)
    say = dict(
        y=[(0, 0.004), (1.0, 0)],
        z=[(0, 0.012), (1.1, -0.004), (2.2, 0)],
        bend=[(0, 2), (0.5, 4), (1.2, -2), (2.2, 0)],
        nod=[(0, -11), (0.3, 6), (0.7, 12), (1.6, 17), (2.3, 15), (2.8, -10), (3.2, -9)],
        tilt=[(0, -3), (1.4, 6), (2.4, 5), (3.0, -3)],
        look=[(0, 0), (1.3, -5), (2.6, -4), (3.0, 0)],
        swell=[(0, 2), (0.9, 9), (1.7, 3), (2.6, 7), (3.2, 2)],
    )
    return whole(body, 3.2, say, RightHand=hand([
        (0, (MEET_YOURS[0], HEIGHT - 0.025, AHEAD_YOURS), YOURS, UP, YOUR_ELBOW),
        (0.30, MEET_YOURS, YOURS, UP, YOUR_ELBOW),
        (0.75, MEET_YOURS, YOURS, UP, YOUR_ELBOW),
        (1.45, close_in, (0.9, 0.1, 0.45), (0.1, 0.9, -0.4), (-0.6, -0.8, -0.2)),
        (3.2, (close_in[0], close_in[1] + 0.012, close_in[2]), (0.9, 0.2, 0.4), (0.15, 0.85, -0.5), (-0.6, -0.8, -0.2)),
    ], grip=[(0, 0.08), (0.22, 0.12), (0.45, 0.88), (3.2, 0.85)]))


CLIPS = {"nell": {"Knife_Offer": offer, "Knife_Let_Go": let_go}, "twin": {"Knife_Reach": reach, "Knife_Take": take}}


def main():
    words = sys.argv[sys.argv.index("--") + 1:]
    film = "--film" in words
    words = [w for w in words if w != "--film"]
    model, said, who, folder = os.path.abspath(words[0]), words[1], words[2], os.path.abspath(words[3])
    os.makedirs(folder, exist_ok=True)
    with open(said, encoding="utf-8") as handle:
        body = O.Body(json.load(handle))
    for name, maker in CLIPS["nell" if who == "nell" else "twin"].items():
        O.CLIPS[name] = maker
        O.make(name, body, model, folder, film)


if __name__ == "__main__":
    main()
