"""Clem calls down to the hero in the Great Mooring, and shows them where to go (#1180).

blender -b --factory-startup --python tools/anim/hail_clips.py -- MODEL POSES OUT
POSES has Cal:0 and Idle:0, as for opening_clips.py. Import like lever_clips.py's.

Hail_Below  "Are you all right? Over there!" A foot steps in and the weight goes over it. One hand is a wall beside
            the mouth, the other waves from the elbow, wide, three times. Then that arm comes over and down and one
            finger points below, the head following it, and is held long enough to be read.

Nothing is touched, so it plays at a rail, on a pier or at the top of a shaft. scripts/great_mooring/spaces/space.gd
turns them to face what they are calling to. x is their left, y up, z ahead, in metres.
"""
import json
import math
import os
import sys

from mathutils import Quaternion, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import opening_clips as O  # noqa: E402
import lever_clips as V  # noqa: E402
from drink_clips import LIPS, share_turn  # noqa: E402
from rail_clips import relaxed  # noqa: E402

LENGTH = 2.6
# The wave: when it starts and ends, how long a swing over and back takes, and how far to each side.
WAVES, STOPS, SWING, WIDE = .30, 1.32, .36, 35
# The arm on its way to the point, and when it has landed; when it's taken back.
GOES, LANDS, BACK = 1.30, 1.56, 2.12
# Where the finger points: ahead, and well below level.
DOWN = Vector((.05, -.60, .80)).normalized()


def ramp(t, a, b):
    return O.ease((t - a) / (b - a))


def hail(body):
    stood = body.idle["Hips"][0].y
    beat = [WAVES + SWING / 2 * i for i in range(6)]
    return dict(length=LENGTH, **{"from": [("Idle", None, 1.0)]}, limbs=limbs, say={
        "y": [(0, stood), (.12, stood - .022), (.34, stood - .020), (1.24, stood - .016), (1.40, stood - .010), (1.60, stood - .052), (BACK, stood - .046), (2.35, stood - .012), (LENGTH, stood)],
        "x": [(0, 0), (.10, -.020), (.34, .022), (1.3, .024), (1.6, .028), (BACK, .026), (LENGTH, 0)],
        "z": [(0, 0), (.08, -.006), (.34, .085), (1.3, .080), (1.62, .125), (BACK, .120), (LENGTH, 0)],
        "tip": [(0, 0), (.34, 6), (1.28, 4), (1.62, 11), (BACK, 10), (LENGTH, 0)],
        "bend": [(0, 0), (.12, -4), (.40, 6), (.8, 2), (1.10, 6), (1.36, -3), (1.64, 14), (BACK, 12), (LENGTH, 0)],
        "twist": [(0, 0), (.30, -8), (1.24, -6), (1.38, -13), (1.62, 15), (BACK, 13), (LENGTH, 0)],
        # The middle sways against the arm.
        "lean": [(0, 0)] + [(b, (-1) ** i * 3.5) for i, b in enumerate(beat)] + [(1.6, 3), (BACK, 2), (LENGTH, 0)],
        "nod": [(0, 2), (.16, 6), (.40, -4), (.80, 1), (1.12, -4), (1.38, 2), (1.70, 25), (BACK, 23), (LENGTH, 2)],
        "tilt": [(0, 0), (.4, 5), (.8, -3), (1.2, 5), (1.65, -4), (LENGTH, 0)],
        "look": [(0, 0), (.30, 8), (1.24, 6), (1.66, -14), (1.96, -12), (2.14, -4), (LENGTH, 0)],
        "shrug": [(0, 0), (.30, 7), (1.2, 5), (1.60, 1), (LENGTH, 0)]})


def arm(body, side):
    return body.offset[side + "LowerArm"].length, body.offset[side + "Hand"].length


def waving(body, pose, t):
    """The elbow is out and up and stays about there; the forearm swings on it, and the hand trails."""
    upper, fore = arm(body, "Right")
    shoulder = pose.at["RightUpperArm"][0]
    big = lambda s: O.curve([(WAVES - .1, 0), (WAVES + .1, 1), (1.10, .9), (STOPS, 0)], s)
    over = lambda s: math.radians(6 + WIDE * big(s) * math.sin(math.tau * (s - WAVES) / SWING))
    a, late = over(t), over(t - .067)
    out = Vector((-.86, .16 - .10 * math.sin(a), .34)).normalized()
    # Leaning over it opens the wrist a little: the fingers are always the last to turn round.
    hand = late + (late - a) * .35
    return (shoulder + out * upper + Vector((-math.sin(a), math.cos(a), .16)).normalized() * fore * .99,
            Vector((-math.sin(hand), math.cos(hand), .10)), Vector((0, -.1, 1)), out)


def pointing(body, pose, t):
    """Out straight from the shoulder, forearm, hand and finger in one line. It lands a touch far and settles."""
    past = .03 * math.sin(math.pi * max(0, min(1, (t - LANDS + .06) / .22)))
    way = (DOWN + Vector((0, -past, 0))).normalized()
    return (pose.at["RightUpperArm"][0] + way * sum(arm(body, "Right")) * (.965 + past * .5),
            way, Vector((.35, -.80, -.60)), Vector((-1, -.55, 0)))


def cupped(body, pose, t):
    """A wall beside the mouth, fingers up past the cheek, palm in: it never covers the face."""
    at, turn = pose.at["Head"][0], pose.at["Head"][1] @ body.cal["Head"][1].inverted()
    shake = .006 * math.sin(math.tau * 2.6 * t)
    return (at + turn @ (Vector(LIPS[body.who]) + Vector((.108, -.088 + shake, .012))),
            turn @ Vector((-.10, .90, .42)), turn @ Vector((-1, -.05, -.10)), Vector((.8, -1, .15)))


def put(body, pose, side, one, two, share, late, held, fist):
    """A hand between two places: the wrist goes first and the turn of the hand follows."""
    old = {n: body.local(pose.at, n)[1] for n in pose.below(side + "UpperArm")}
    wrist, pole = one[0].lerp(two[0], share), one[3].lerp(two[3], share)
    # Round in front of them, not through them.
    wrist += Vector((0, .02, .10)) * math.sin(math.pi * share)
    short = pose.limb(side + "UpperArm", side + "LowerArm", side + "Hand", wrist, pole)
    a, b = (O.hand_turn(body, side, each[1], each[2]) for each in (one, two))
    pose.set_turn(side + "Hand", a.slerp(b, late))
    share_turn(body, pose, side, .7)
    relaxed(body, pose, side)
    grip, point = fist
    O.close(body, pose, side, grip, 1.0, point)
    if point > 0:
        rest_thumb(body, pose, side, point)
    if held < 1:
        for n in body.order:
            if n in old:
                pose.set_turn(n, pose.at[body.parent[n]][1] @ old[n].slerp(body.local(pose.at, n)[1], held))
    return short if held == 1 else 0.0


def rest_thumb(body, pose, side, share):
    """The thumb laid over the curled middle finger."""
    onto = pose.at[side + "MiddleIntermediate"][0]
    for part, most in (("Metacarpal", 30), ("Proximal", 46), ("Distal", 50)):
        n = side + "Thumb" + part
        tip = pose.at[side + "ThumbDistal"][0] if part != "Distal" else \
            pose.at[n][0] + (pose.at[n][0] - pose.at[side + "ThumbProximal"][0])
        swing = (tip - pose.at[n][0]).rotation_difference(onto - pose.at[n][0])
        axis, angle = swing.to_axis_angle()
        pose.turn(n, Quaternion(axis, min(angle, math.radians(most)) * share))


def limbs(body, pose, t, missed):
    step, home = ramp(t, .04, .32), ramp(t, 2.14, 2.44)
    missed["LeftFoot"] = V.place_foot(pose, body, "Left", 1, Vector((.01, 0, .150)) * (step - home),
                                      heel=10 * math.sin(math.pi * step) + 8 * math.sin(math.pi * home),
                                      lift=.040 * math.sin(math.pi * step) + .032 * math.sin(math.pi * home))
    # The back heel comes up as the weight goes over the front foot, further for the point.
    up = 16 * ramp(t, .16, .40) + 12 * ramp(t, 1.40, 1.64)
    missed["RightFoot"] = V.place_foot(pose, body, "Right", -1, Vector(), heel=up * (1 - ramp(t, 2.06, 2.36)))
    # The one that calls goes up, and drops to the side as the other arm comes over.
    calls = ramp(t, .02, .27) * (1 - ramp(t, 1.30, 1.66))
    cup = cupped(body, pose, t)
    missed["LeftHand"] = put(body, pose, "Left", cup, cup, 0.0, 0.0, calls, (.12, 0))
    share, late = ramp(t, GOES, LANDS), ramp(t, GOES + .05, LANDS + .04)
    held = ramp(t, .04, .32) * (1 - ramp(t, BACK, 2.50))
    fist = ramp(t, GOES + .08, LANDS - .02) * (1 - ramp(t, BACK, BACK + .2))
    missed["RightHand"] = put(body, pose, "Right", waving(body, pose, t), pointing(body, pose, t), share, late, held,
                              (.06 + .98 * fist, fist))


if __name__ == "__main__":
    words = sys.argv[sys.argv.index("--") + 1:]
    model, poses, output = map(os.path.abspath, words[:3])
    os.makedirs(output, exist_ok=True)
    with open(poses, encoding="utf-8") as handle:
        read = json.load(handle)
    who = O.Body(read)
    rest = {n: Quaternion(b["rest"][3:]).normalized() for n, b in read["bones"].items()}
    who.rests = {n: rest[p].inverted() @ rest[n] if (p := who.parent[n]) else rest[n] for n in rest}
    who.who = "twin_boy" if "twin_boy" in model else "twin_girl"
    who.idle = who.clips["Idle"][0]
    who.boot = .041 - min(who.idle[s + "Toes"][0].y for s in ("Left", "Right"))
    O.solve = V.solve
    O.CLIPS["Hail_Below"] = hail
    O.make("Hail_Below", who, model, output, False)
