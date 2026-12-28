"""The twins in the water (#1143): treading, paddling, crawling, stroking, gliding, diving and
climbing out, each on that twin's own bones, made here in Blender.

    py tools/anim/reef_build.py [CLIP ...]      # builds, imports and lists them for both twins

Everything lies upright, head +Y and belly +Z: scripts/reef/reef_swimmer.gd lays the body along the
way it swims, so "ahead" in a stroke is +Y here and "down, under the body" is +Z.

What is said, and how. A wrist is where it is from its own shoulder, in arm's lengths, as (out from
the body, towards the head, in front of the chest); an ankle is the same from its hip, in leg's
lengths. Elbows and knees say which way they point. `point` straightens a foot: 0 is a foot flat on
the ground, 80 is a pointed toe. `curl` is how shut the hand is: 1 is a hand at rest.
Keys are (share of the clip, value). Every part has its own lateness, as things in water do: a limb
is pulled from its root, and the hand, the foot and each finger come after.

Intents, one each:
    Reef_Tread   keeping your chin up and having a look round, quite happy
    Reef_Paddle  head-up breaststroke, a child who learned in this harbour
    Reef_Crawl   racing somebody to the buoy
    Reef_Stroke  one long pull and a longer glide: the water does half of it
    Reef_Dolphin showing off: the whole body is one wave
    Reef_Glide   being carried, arms swept back, fingers trailing
    Reef_Hover   hanging in the quiet, looking at something
    Reef_Rise    up to the light, hands sweeping down past the hips
    Reef_Sink    letting go, hands floating up
    Reef_Turn_L, Reef_Turn_R   leaning round a corner, the inside hand on the water like a rudder
    Reef_Duck    folding at the waist, and the legs go up and follow you down
    Reef_Header  off the edge with your arms out, and then all in a line
    Reef_Gasp    up into the air, and the water wiped out of your eyes
    Reef_Tossed  too much water: arms out, legs left behind
    Reef_Climb   hands on the edge, a heave, a knee, and up
"""
import json
import math
import os
import sys

from mathutils import Quaternion, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import drink_clips as D  # noqa: E402
import opening_clips as O  # noqa: E402

UP, AHEAD, LEFT = O.UP, O.AHEAD, O.LEFT
SIDES = (("Left", 1), ("Right", -1))
# How far behind the hips each part comes, in seconds.
LATE = dict(hips=0, pitch=0, spin=0, sway=0, bend=.03, twist=.04, lean=.04, nod=.10, look=.08, tilt=.10,
            wrist=.03, elbow=.03, fingers=.075, palm=.06, curl=.11,
            ankle=.05, knee=.05, point=.12, splay=.10)
# How far behind the left side the right one is, always, so nothing is ever a mirror.
APART = .025
# A hand at rest, finger by finger, as the game's own (ArmReach.RESTING_CURL), and when each follows.
REST = dict(Index=(5, 17, 9), Middle=(9, 23, 12), Ring=(13, 28, 14), Little=(16, 31, 15), Thumb=(9, 11, 8))
AFTER = dict(Index=.03, Middle=0, Ring=.025, Little=.055, Thumb=.04)
# How far apart they part, in degrees, from the middle one.
SPREAD = dict(Index=5, Middle=0, Ring=-4, Little=-9)
CHANNELS = ("wrist", "elbow", "fingers", "palm", "curl", "ankle", "knee", "point", "splay", "part")


def mixed(a, b, w):
    return tuple(x + (y - x) * w for x, y in zip(a, b)) if isinstance(a, tuple) else a + (b - a) * w


def along(keys, u, loops):
    """Smoothly through the keys, never past a turning point; round and round if it loops."""
    if not isinstance(keys, list):
        return keys
    many = isinstance(keys[0][1], tuple)
    parts = range(len(keys[0][1])) if many else (None,)
    if loops:
        u %= 1.0
        keys = [k for k in keys if k[0] < 1.0]
        n = len(keys)
        keys = [(k[0] - 1, k[1]) for k in keys[-2:]] + keys + [(k[0] + 1, k[1]) for k in keys[:2]] \
            if n > 1 else [(0, keys[0][1]), (1, keys[0][1])]
    else:
        u = min(max(u, 0.0), 1.0)
    got = [O.curve([(k[0], k[1] if p is None else k[1][p]) for k in keys], u) for p in parts]
    return tuple(got) if many else got[0]


class Said:
    def __init__(self, spec, t):
        self.spec, self.t = spec, t

    def get(self, name, other, side=None):
        spec, late = self.spec, LATE.get(name, 0) * self.spec.get("drag", 1.0)
        keys = spec.get(name, other)
        shift = 0.0
        if side:
            keys = spec.get(name + "_" + side[0], keys)
            if side == "Right":
                late += APART if spec.get("drag", 1.0) > 0 else 0
                shift = spec.get("apart", {}).get(name, 0.0)
        return along(keys, (self.t - late) / spec["length"] + shift, spec["loops"])


def twist_about(q, axis):
    """How far `q` turns about `axis`, in radians."""
    angle = 2 * math.atan2(Vector((q.x, q.y, q.z)).dot(axis), q.w)
    return (angle + math.pi) % (2 * math.pi) - math.pi


def laid(pose, body, bone, was_way, was_side, way, side):
    """Turns a bone so it runs along `way` with its hinge at `side`, from how it stood in `Cal`."""
    q = O.basis(way, side) @ O.basis(was_way, was_side).inverted() @ body.cal[bone][1]
    pose.set_turn(bone, q)


def bent_limb(pose, body, upper, lower, end, goal, pole, front, most=.985):
    """Two bones to a place, each with its hinge kept square, so no elbow or knee ever turns inside out."""
    top = pose.at[upper][0].copy()
    a = (body.cal[lower][0] - body.cal[upper][0]).length
    b = (body.cal[end][0] - body.cal[lower][0]).length
    line = goal - top
    far = max(min(line.length, (a + b) * most), abs(a - b) + .02)
    way = line.normalized()
    pole = (pole - way * pole.dot(way)).normalized()
    ahead = (a * a - b * b + far * far) / (2 * far)
    joint = top + way * ahead + pole * math.sqrt(max(a * a - ahead * ahead, 0))
    end_at = top + way * far
    first, second = (joint - top).normalized(), (end_at - joint).normalized()
    hinge = way.cross(-pole).normalized()
    was = (body.cal[lower][0] - body.cal[upper][0]).normalized()
    was_hinge = was.cross(front).normalized()
    laid(pose, body, upper, was, was_hinge, first, hinge)
    was = (body.cal[end][0] - body.cal[lower][0]).normalized()
    laid(pose, body, lower, was, was.cross(front).normalized(), second, hinge)
    return second, hinge


def solve(body, spec, t):
    if spec["loops"] and t >= spec["length"] - 1e-6:
        t = 0.0
    spec = dict(spec, **spec.get(body.who, {}))
    say = Said(spec, t)
    turns = {n: body.local(body.cal, n)[1] for n in body.order}
    x, y, z = say.get("hips", (0.0, 0.0, 0.0))
    q = O.turned(UP, say.get("spin", 0.0)) @ O.turned(LEFT, say.get("pitch", 0.0)) \
        @ O.turned(AHEAD, -say.get("sway", 0.0))
    stood = body.cal["Hips"]
    pose = O.Pose(body, turns, stood[0] + Vector((x, y, z)), q @ stood[1])
    # The back comes round one bone after another, from the hips to the neck.
    for k, bone in enumerate(O.BACK):
        after = Said(spec, t - .025 * k * spec.get("drag", 1.0))
        now = pose.at[bone][1] @ body.cal[bone][1].inverted()
        pose.turn(bone, O.turned(now @ UP, after.get("twist", 0.0) / 3)
                  @ O.turned(now @ LEFT, after.get("bend", 0.0) / 3)
                  @ O.turned(now @ AHEAD, -after.get("lean", 0.0) / 3))
    chest = pose.at["UpperChest"][1] @ body.cal["UpperChest"][1].inverted()
    for bone in ("Neck", "Head"):
        pose.turn(bone, O.turned(chest @ UP, say.get("look", 0.0) / 2)
                  @ O.turned(chest @ LEFT, say.get("nod", 0.0) / 2)
                  @ O.turned(chest @ AHEAD, -say.get("tilt", 0.0) / 2))
    for side, way in SIDES:
        arm(pose, body, say, side, way, chest, t)
        leg(pose, body, say, side, way)
    return pose, {}


def planted(say, t, side):
    """Where the edge they are climbing is from their own feet (up, ahead), and how firmly this hand is on it."""
    if "edge" not in say.spec:
        return None
    u = t / say.spec["length"]
    return along(say.spec["edge"], u, False), along(say.spec["planted_" + side[0]], u, False)


def near_to(way, other, most):
    """`way`, brought back to within `most` degrees of `other`; eased, so it never catches."""
    apart = math.degrees(way.angle(other))
    if apart < 1e-3:
        return way
    keeps = most * math.tanh(apart / most)
    return Quaternion(other.cross(way).normalized(), math.radians(keeps)) @ other


def arm(pose, body, say, side, way, chest, t):
    def out(v):
        return chest @ Vector((v[0] * way, v[1], v[2]))
    upper, lower, hand = side + "UpperArm", side + "LowerArm", side + "Hand"
    long = (body.cal[hand][0] - body.cal[lower][0]).length + (body.cal[lower][0] - body.cal[upper][0]).length
    goal = say.get("wrist", (.35, -.88, .1), side)
    # An arm that goes up or across takes its shoulder with it.
    lift = max(goal[1], 0.0) * 21 + min(goal[1], 0.0) * -2
    pose.turn(side + "Shoulder", O.turned(chest @ UP, -way * 16 * max(goal[2], 0) + way * 12 * max(-goal[2], 0))
              @ O.turned(chest @ AHEAD, way * lift))
    pole = out(say.get("elbow", (.5, -.3, -1), side)).normalized()
    place = pose.at[upper][0] + out(goal) * long
    edge = planted(say, t, side)
    if edge:
        place = place.lerp(Vector((.23 * way, edge[0][0], edge[0][1])), edge[1])
    along_fore, _ = bent_limb(pose, body, upper, lower, hand, place, pole, AHEAD)
    # The hand follows the forearm: water bends a wrist a little, and folds nobody's.
    fingers = near_to(out(say.get("fingers", (.1, -1, .1), side)).normalized(), along_fore.normalized(),
                      say.spec.get("wrist_most", 34))
    palm = out(say.get("palm", (-1, 0, 0), side)).normalized()
    turn = O.hand_turn(body, side, fingers, palm)
    if edge:
        flat = O.hand_turn(body, side, Vector((-.14 * way, 0, 1)).normalized(), Vector((0, -1, 0)))
        turn = turn.slerp(flat, edge[1])
        # Weight on a flat palm takes a wrist to about a right angle and no further: the heel lifts.
        points = turn @ body.cal[hand][1].inverted() @ (body.cal[side + "MiddleProximal"][0] - body.cal[hand][0]).normalized()
        turn = points.rotation_difference(near_to(points, along_fore.normalized(), 84)) @ turn
    # A turned hand turns the forearm: the wrist itself hardly twists.
    straight = pose.at[lower][1] @ body.cal[lower][1].inverted() @ body.cal[hand][1]
    pose.turn(lower, Quaternion(along_fore, twist_about(turn @ straight.inverted(), along_fore) * .72))
    pose.set_turn(hand, turn)
    fist = D.FISTS[body.who]["axis"].normalized()
    axis = fist.copy() if way < 0 else Vector((fist.x, -fist.y, -fist.z))
    shut = {}
    for finger, bends in REST.items():
        after = Said(say.spec, t - AFTER[finger] * say.spec.get("drag", 1.0))
        much = after.get("curl", 1.0, side)
        # The first joint opens before the last ones do.
        shut[finger] = [bend * max(much * (1.12 if k == 0 else 1.0), .12) for k, bend in enumerate(bends)]
    D.bend_fingers(body, pose, side, shut, axis)
    part = say.get("part", .6, side)
    facing = pose.at[hand][1] @ body.cal[hand][1].inverted()
    across = body.cal[side + "IndexProximal"][0] - body.cal[side + "LittleProximal"][0]
    down = body.cal[side + "MiddleProximal"][0] - body.cal[hand][0]
    square = (facing @ down.cross(across)).normalized()
    for finger, degrees in SPREAD.items():
        pose.turn(side + finger + "Proximal", O.turned(square, -degrees * part))


def leg(pose, body, say, side, way):
    hips = pose.at["Hips"][1] @ body.cal["Hips"][1].inverted()

    def out(v):
        return hips @ Vector((v[0] * way, v[1], v[2]))
    upper, lower, foot = side + "UpperLeg", side + "LowerLeg", side + "Foot"
    long = (body.cal[foot][0] - body.cal[lower][0]).length + (body.cal[lower][0] - body.cal[upper][0]).length
    goal = pose.at[upper][0] + out(say.get("ankle", (.03, -.96, .02), side)) * long
    pole = out(say.get("knee", (.12, .1, 1), side)).normalized()
    shin, hinge = bent_limb(pose, body, upper, lower, foot, goal, pole, -AHEAD, .99)
    # `hinge` is the knee's: the front of the shin is square to it.
    front = hinge.cross(shin).normalized()
    if front.dot(pole) < 0:
        front = -front
    # Said as a dancer would; a foot in a boot only goes about 50 degrees.
    point = math.radians(say.get("point", 60.0, side) * .62)
    toes = (front * math.cos(point) + shin * math.sin(point)).normalized()
    toes = Quaternion(shin, math.radians(-way * say.get("splay", 6.0, side))) @ toes
    sole = (shin * math.cos(point) - front * math.sin(point)).normalized()
    laid(pose, body, foot, AHEAD, -UP, toes, sole)
    # The toes give a little behind the foot.
    pose.set_turn(side + "Toes", O.turned(hinge, 0) @ pose.at[foot][1] @ body.cal[foot][1].inverted()
                  @ body.cal[side + "Toes"][1])


def wave(middle, much, at=0.0, times=1, steps=8):
    """A slow swing round `middle`, as keys: numbers, or places."""
    keys = []
    for k in range(steps * times):
        u = k / (steps * times)
        s = math.sin(2 * math.pi * (u * times + at))
        keys.append((u, tuple(m + d * s for m, d in zip(middle, much)) if isinstance(middle, tuple) else middle + much * s))
    return keys


def circle(middle, first, second, at=0.0, times=1, steps=8):
    """Round and round `middle`, out along `first` and then along `second`."""
    keys = []
    for k in range(steps * times):
        turn = 2 * math.pi * (k / steps + at)
        keys.append((k / (steps * times), tuple(m + a * math.cos(turn) + b * math.sin(turn)
                                                 for m, a, b in zip(middle, first, second))))
    return keys


FLOW = dict(fingers=(.06, -1, .12), palm=(-.85, 0, -.35))

CLIPS = {
    # The legs do an eggbeater, one after the other; the hands press figures of eight.
    "Reef_Tread": dict(
        length=1.6, loops=True, apart=dict(ankle=.5, knee=.5, point=.5, wrist=.12, fingers=.12, palm=.12, curl=.12),
        hips=circle((0, 0, 0), (.010, 0, 0), (0, .014, 0), 0, 1), pitch=wave(7, 1.5), spin=wave(0, 5), sway=wave(0, 2.2, .1),
        bend=wave(7, 2.5, .2), twist=wave(0, -5, .05), nod=wave(-6, 2, .3), look=wave(0, 5, .55), tilt=wave(0, 2.5, .3),
        wrist=[(0, (.54, -.28, .54)), (.25, (.76, -.34, .38)), (.5, (.84, -.24, .30)), (.75, (.60, -.18, .52))],
        elbow=(.75, -.75, -.35), wrist_most=42,
        fingers=[(0, (.12, .10, 1)), (.25, (.72, .02, .68)), (.5, (.80, .26, .55)), (.75, (.25, .30, .93))],
        palm=[(0, (.45, -.88, -.05)), (.25, (.42, -.90, -.1)), (.5, (-.42, -.90, .15)), (.75, (-.45, -.88, .1))],
        curl=[(0, .45), (.25, .3), (.5, .35), (.75, .5)], part=.6,
        ankle=circle((.20, -.66, .02), (.17, .02, .02), (0, .06, .20)), knee=wave((.72, .15, .8), (.10, 0, 0)),
        point=[(0, 18), (.3, 28), (.6, 62), (.85, 40)], splay=[(0, 34), (.35, 22), (.65, 4), (.85, 20)]),
    # Out, round and in under the chin; the legs a frog's. The head stays up.
    "Reef_Paddle": dict(
        length=1.25, loops=True,
        hips=[(0, (0, 0, 0)), (.25, (0, -.012, .012)), (.5, (0, 0, .02)), (.72, (0, .018, -.004)), (.88, (0, .01, -.006))],
        pitch=[(0, 0), (.3, -5), (.52, -3), (.74, 5), (.9, 2)],
        bend=[(0, -14), (.32, -25), (.55, -16), (.75, -8), (.9, -10)], sway=wave(0, 1.2), twist=wave(0, 2.2, .1),
        nod=[(0, -42), (.3, -34), (.55, -40), (.75, -48), (.9, -46)], tilt=wave(0, 2),
        # The body lies at the surface with the chest about 45 degrees from upright, so "in front" points
        # down as much as ahead: a hand stays below the chin while it is no higher up than it is in front.
        wrist=[(0, (.03, .58, .76)), (.14, (.34, .48, .72)), (.30, (.66, .20, .56)), (.43, (.36, -.10, .60)),
               (.54, (.06, -.12, .57)), (.68, (.03, .14, .68)), (.84, (.03, .44, .78))],
        elbow=[(0, (.8, -.5, -.3)), (.3, (.95, -.3, -.2)), (.5, (.8, -.6, .1)), (.7, (.7, -.7, .1)), (.85, (.8, -.55, -.25))],
        fingers=[(0, (-.05, .64, .77)), (.14, (.34, .55, .76)), (.30, (.28, .20, .94)), (.43, (-.40, .22, .88)),
                 (.54, (-.22, .30, .93)), (.70, (-.08, .65, .76))],
        palm=[(0, (.12, -.74, .66)), (.14, (.50, -.66, .52)), (.30, (.10, -.96, .2)), (.43, (-.45, -.82, .1)),
              (.54, (-.75, -.40, .45)), (.70, (-.2, -.55, .8))],
        # Open as they reach, shut on the water as they pull.
        curl=[(0, .2), (.16, .3), (.32, .95), (.46, 1.05), (.60, .75), (.80, .3)],
        part=[(0, .55), (.14, .5), (.3, .05), (.5, .15), (.75, .4)],
        ankle=[(0, (.0, -.97, -.04)), (.34, (.02, -.93, -.08)), (.50, (.18, -.56, -.20)), (.60, (.32, -.60, -.16)),
               (.72, (.28, -.87, -.04)), (.84, (.06, -.98, .0))],
        knee=[(0, (.15, 0, 1)), (.36, (.3, .1, 1)), (.52, (.95, .2, .75)), (.64, (.85, .1, .7)), (.84, (.2, 0, 1))],
        point=[(0, 78), (.36, 66), (.52, 12), (.63, 4), (.76, 48), (.88, 78)],
        splay=[(0, 4), (.38, 12), (.55, 46), (.66, 44), (.80, 10)]),
    # Over, in, reach, pull. The hips roll to let each arm out; six small kicks to a round.
    "Reef_Crawl": dict(
        length=1.15, loops=True, drag=.7,
        apart=dict(wrist=.5, elbow=.5, fingers=.5, palm=.5, curl=.5, part=.5, ankle=.5, point=.5),
        spin=wave(0, 24, .02), twist=wave(0, 15, -.02), sway=wave(0, 2.5, .2), bend=wave(-9, 2, 0, 2, 6), lean=wave(0, -4, .05),
        nod=wave(-34, 4, .1, 2, 6), look=wave(0, -17, -.03), tilt=wave(0, 5, .1),
        wrist=[(0, (.26, .95, .08)), (.12, (.18, .95, .20)), (.27, (.16, .52, .62)), (.40, (.02, -.12, .70)),
               (.52, (.18, -.80, .30)), (.62, (.42, -.68, -.26)), (.74, (.86, -.04, -.44)), (.86, (.84, .52, -.12)), (.94, (.58, .82, -.02))],
        elbow=[(0, (.9, 0, -.35)), (.14, (.95, .2, -.2)), (.28, (.95, .35, -.05)), (.42, (.9, -.1, -.35)), (.54, (.6, .1, -.9)),
               (.68, (.45, .45, -1)), (.86, (.7, .4, -.9))],
        fingers=[(0, (.0, 1, .12)), (.12, (.0, .92, .4)), (.27, (-.10, .12, 1)), (.40, (-.12, -.45, .9)), (.52, (.05, -1, .15)),
                 (.62, (.25, -.85, -.35)), (.74, (.5, .1, .15)), (.87, (.12, .92, .25))],
        palm=[(0, (.12, -.15, 1)), (.12, (.1, -.45, .9)), (.27, (-.05, -1, .15)), (.40, (.05, -.9, -.4)), (.52, (-.25, -.1, -.95)),
              (.62, (-.9, -.2, .1)), (.74, (-.55, -.25, .80)), (.87, (-.1, -.2, 1))],
        curl=[(0, .35), (.2, .4), (.42, .5), (.56, .7), (.70, .75), (.85, .6)], part=[(0, .3), (.3, .1), (.6, .5), (.75, .9)],
        ankle=wave((.05, -.955, -.05), (0, .008, .135), .05, 3, 6), knee=(.14, 0, 1),
        point=wave(66, 13, .0, 3, 6), splay=-6),
    # The long one. Arms sweep right back to the hips, everything slides, and then they steal forward.
    "Reef_Stroke": dict(
        length=1.55, loops=True, apart=dict(wrist=-.012, ankle=.012),
        hips=[(0, (0, 0, 0)), (.3, (0, -.01, .012)), (.55, (0, .018, 0)), (.8, (0, .006, -.006))],
        pitch=[(0, 0), (.2, 4), (.42, -4), (.62, 2), (.85, 0)],
        bend=[(0, -8), (.16, -14), (.36, 9), (.50, 13), (.64, -5), (.85, -10)], twist=wave(0, 3), sway=wave(0, 1.8, .3),
        nod=[(0, -14), (.18, -24), (.38, -20), (.55, -4), (.70, -10), (.9, -14)], tilt=wave(0, 2.5, .2),
        wrist=[(0, (-.10, .97, .06)), (.12, (.28, .91, .12)), (.24, (.72, .55, .22)), (.36, (.50, -.42, .42)),
               (.46, (.16, .02, .55)), (.56, (-.12, .52, .42)), (.68, (-.12, .92, .16)), (.85, (-.11, .97, .07))],
        elbow=[(0, (.9, -.1, -.3)), (.24, (.8, .45, -.35)), (.36, (.95, -.1, -.35)), (.48, (.85, -.6, -.1)), (.60, (.8, -.5, .1)), (.8, (.9, -.2, -.2))],
        fingers=[(0, (-.08, 1, .02)), (.12, (.42, .9, .1)), (.24, (.55, .22, .7)), (.36, (.0, -.62, .75)), (.46, (-.55, .35, .75)),
                 (.56, (-.28, .88, .3)), (.70, (-.1, 1, .05))],
        palm=[(0, (.2, 0, 1)), (.12, (.72, -.3, .6)), (.24, (.35, -.92, .1)), (.35, (-.30, -.92, -.2)), (.46, (-.70, -.55, .15)),
              (.56, (-.65, -.1, .7)), (.70, (.0, 0, 1))],
        curl=[(0, .45), (.15, .35), (.32, .55), (.45, .55), (.60, .5), (.80, .5)], part=[(0, .35), (.25, .1), (.48, .8), (.75, .5)],
        ankle=[(0, (-.01, -.985, .0)), (.26, (.01, -.97, -.03)), (.42, (.14, -.60, -.10)), (.51, (.32, -.57, -.05)),
               (.60, (.33, -.82, .02)), (.69, (.10, -.97, .02)), (.82, (-.01, -.985, .0))],
        knee=[(0, (.12, 0, 1)), (.28, (.3, .1, 1)), (.44, (.9, .3, .8)), (.56, (.85, .2, .7)), (.72, (.2, 0, 1))],
        point=[(0, 80), (.28, 72), (.43, 14), (.52, 2), (.62, 36), (.74, 80)], splay=[(0, 3), (.30, 8), (.46, 48), (.56, 46), (.70, 8)]),
    # One wave, from the fingertips to the toes.
    "Reef_Dolphin": dict(
        length=.74, loops=True, drag=.6,
        hips=wave((0, 0, 0), (0, .006, .038), .50), pitch=wave(0, 13, .30), bend=wave(-3, 19, .02), nod=wave(-16, 9, .82),
        sway=wave(0, 1.0), twist=wave(0, 1.6, .3),
        wrist=wave((-.13, .955, .08), (0, .01, .085), .86), elbow=(.95, -.1, -.3),
        fingers=wave((-.10, 1, .06), (0, 0, .16), .70), palm=(.15, -.05, 1), curl=wave(.45, .16, .6), part=.25,
        ankle=wave((.0, -.905, -.075), (0, .045, .17), .10), knee=(.10, 0, 1), point=wave(66, 17, .80), splay=2),
    "Reef_Glide": dict(
        length=2.6, loops=True, apart=dict(wrist=.18, curl=.18, fingers=.18, ankle=.5, point=.5),
        hips=wave((0, 0, 0), (.004, .010, .016)), pitch=wave(0, 5, .2), bend=wave(-11, 7, .1), twist=wave(0, 9, .4), sway=wave(0, 6, .25), spin=wave(0, 11, .15),
        nod=wave(-20, 5, .5), look=wave(0, 7, .1), tilt=wave(0, 4, .6),
        wrist=wave((.48, -.77, -.05), (.15, .06, .17)), elbow=(.75, .1, -.7),
        fingers=wave((.20, -1, .06), (.14, 0, .34), -.12), palm=wave((-.35, .12, -.95), (.18, 0, 0), .2), curl=wave(.72, .32, -.15), part=wave(.7, .3),
        ankle=wave((.05, -.90, -.06), (.02, .055, .20)), knee=(.14, 0, 1), point=wave(58, 10, -.12), splay=3),
    "Reef_Hover": dict(
        length=3.6, loops=True, apart=dict(wrist=.09, fingers=.09, palm=.09, curl=.09, ankle=.5, point=.5),
        hips=circle((0, 0, 0), (.016, 0, .016), (0, .030, 0)), pitch=wave(5, 5, .1), spin=wave(0, 8), sway=wave(0, 5, .3),
        bend=wave(11, 5, .05, 2, 6), twist=wave(0, 8, .4), nod=wave(2, 6, .15), look=wave(0, 14, .3), tilt=wave(0, 4, .55),
        wrist=[(0, (.55, -.42, .48)), (.12, (.78, -.44, .30)), (.25, (.84, -.32, .20)), (.38, (.62, -.26, .42)),
               (.5, (.52, -.40, .50)), (.62, (.74, -.46, .34)), (.75, (.82, -.34, .22)), (.88, (.64, -.27, .40))],
        elbow=(.6, -.7, -.5),
        fingers=[(0, (.3, -.15, .9)), (.12, (.75, -.35, .5)), (.25, (.9, .10, .35)), (.38, (.5, .22, .8)),
                 (.5, (.28, -.12, .9)), (.62, (.72, -.36, .5)), (.75, (.88, .08, .36)), (.88, (.5, .2, .8))],
        palm=[(0, (.35, -.92, 0)), (.12, (.35, -.92, 0)), (.25, (-.30, -.95, .1)), (.38, (-.38, -.92, .1)),
              (.5, (.35, -.92, 0)), (.62, (.35, -.92, 0)), (.75, (-.30, -.95, .1)), (.88, (-.38, -.92, .1))],
        curl=wave(.95, .30, 0, 2, 6), part=wave(.8, .25, .3, 2, 6),
        ankle=circle((.13, -.72, -.06), (.05, .05, .30), (.02, .12, -.03), 0), knee=(.32, 0, 1), point=wave(42, 16, -.12), splay=12),
    # Hand over hand, as up a rope that isn't there: one arm reaches while the other presses down to the hip.
    "Reef_Rise": dict(
        length=1.45, loops=True, drag=.7,
        apart=dict(ankle=.5, point=.5, wrist=.5, elbow=.5, fingers=.5, palm=.5, curl=.5, part=.5),
        hips=wave((0, 0, 0), (0, .016, .006), .1, 2, 6), pitch=wave(2, 3), bend=wave(-7, 5, .1), twist=wave(0, 14, .04), spin=wave(0, 9, .02),
        sway=wave(0, 6, .02), nod=wave(-24, 3, .4), look=wave(0, -8, .04), tilt=wave(0, 5, .1),
        # One long overhead while the other presses down along the side; it comes back up the side too,
        # elbow first and out from the face.
        wrist=[(0, (.32, .94, -.14)), (.11, (.36, .92, -.06)), (.25, (.70, .40, .34)), (.39, (.60, -.42, .30)),
               (.50, (.36, -.88, .10)), (.62, (.36, -.76, .22)), (.76, (.54, -.24, .40)), (.87, (.64, .56, .14)), (.95, (.38, .91, -.10))],
        elbow=[(0, (.9, -.1, -.3)), (.25, (.95, -.2, -.1)), (.40, (.9, .1, -.5)), (.52, (.7, .1, -.8)),
               (.70, (.95, -.1, -.4)), (.86, (.95, -.3, -.2))],
        fingers=[(0, (.0, 1, .1)), (.14, (.10, .80, .55)), (.26, (.35, .15, .92)), (.40, (.20, -.70, .65)), (.52, (.08, -1, .05)),
                 (.66, (-.05, -.92, .35)), (.78, (-.15, -.45, .85)), (.90, (.0, .78, .6))],
        palm=[(0, (.1, -.2, 1)), (.14, (.0, -.75, .65)), (.26, (.0, -1, .1)), (.40, (-.2, -.75, -.6)), (.52, (-.75, -.1, -.65)),
              (.66, (-.95, -.1, -.1)), (.78, (-.9, -.35, .2)), (.90, (-.3, -.3, .9))],
        curl=[(0, .25), (.16, .4), (.3, .95), (.45, .85), (.56, .6), (.72, 1.0), (.9, .55)],
        part=[(0, .7), (.2, .1), (.45, .2), (.72, .45), (.9, .6)],
        ankle=circle((.06, -.80, -.05), (0, .03, .30), (0, .10, .05), .05, 1), knee=(.18, 0, 1), point=wave(60, 18, -.10), splay=0),
    "Reef_Sink": dict(
        length=2.4, loops=True, apart=dict(wrist=.14, fingers=.14, curl=.14, ankle=.4, point=.4),
        hips=wave((0, 0, 0), (.014, .016, .008)), pitch=wave(-3, 5), bend=wave(10, 6, .2), sway=wave(0, 6, .1), twist=wave(0, 8, .5),
        nod=wave(16, 5, .3), look=wave(0, 11), tilt=wave(0, 5, .4),
        # Left behind by the body: both below the shoulders and a little back, one higher than the other.
        wrist_L=wave((.66, -.26, -.14), (.07, .14, .09)), wrist_R=wave((.52, -.56, -.24), (.09, .11, .12), .36),
        elbow=(.6, -.25, -1), fingers_L=wave((.85, .30, .05), (.08, .22, .12), -.12), fingers_R=wave((.70, -.25, .05), (.1, .25, .15), .22),
        palm=wave((0, -1, .25), (.2, 0, .2), .1), curl=wave(.55, .20, -.1), part=.6,
        ankle=wave((.10, -.80, -.05), (.03, .10, .25)), knee=(.3, 0, 1), point=wave(46, 14, -.12), splay=8),
    "Reef_Duck": dict(
        length=.72, loops=False, drag=.35,
        hips=[(0, (0, 0, 0)), (.3, (0, .05, -.05)), (.6, (0, .02, -.02)), (1, (0, 0, 0))],
        pitch=[(0, 0), (.3, 14), (.6, 0), (1, 0)], bend=[(0, -6), (.28, 58), (.55, 34), (.8, -4), (1, -8)],
        nod=[(0, -20), (.25, 26), (.55, 10), (1, -12)], twist=[(0, 0), (.4, 5), (1, 0)],
        wrist=[(0, (.45, .30, .55)), (.22, (.40, .70, .52)), (.45, (.10, .95, .20)), (1, (-.10, .97, .07))], elbow=(.9, -.15, -.3),
        fingers=[(0, (.3, .5, .8)), (.25, (.1, .85, .5)), (.5, (-.08, 1, .05)), (1, (-.08, 1, .02))],
        palm=[(0, (.2, -.85, .5)), (.3, (.3, -.4, .85)), (.6, (.2, 0, 1)), (1, (.2, 0, 1))], curl=[(0, .8), (.3, .4), (1, .45)], part=.35,
        ankle_L=[(0, (.12, -.75, .05)), (.3, (.05, -.72, -.12)), (.55, (.02, -.97, .04)), (1, (-.01, -.985, .0))],
        ankle_R=[(0, (.10, -.80, .0)), (.36, (.06, -.80, -.02)), (.64, (.02, -.96, .06)), (1, (-.01, -.98, .01))],
        knee=(.2, 0, 1), point=[(0, 40), (.35, 60), (.7, 80), (1, 80)], splay=5),
    "Reef_Header": dict(
        length=.9, loops=False, drag=.5,
        pitch=[(0, 0), (.25, -4), (.5, 3), (1, 0)], bend=[(0, 6), (.2, -17), (.46, 10), (.7, 2), (1, -3)],
        nod=[(0, -4), (.24, -26), (.5, -6), (.75, 8), (1, 8)], twist=[(0, 5), (.35, -3), (1, 0)],
        # Out wide only for a beat: by half way both arms are over the head, and they stay in line.
        wrist=[(0, (.35, -.70, -.15)), (.16, (.80, -.05, .10)), (.32, (.70, .62, .16)), (.50, (.24, .92, .16)), (.72, (-.08, .96, .12)), (1, (-.13, .965, .10))],
        elbow=[(0, (.5, 0, -1)), (.22, (.4, -.5, -.9)), (.48, (.9, -.2, -.4)), (1, (.95, -.1, -.3))],
        fingers=[(0, (.2, -1, -.1)), (.18, (1, .05, .15)), (.35, (.72, .78, .1)), (.54, (.10, 1, .08)), (1, (-.10, 1, .03))],
        palm=[(0, (-.8, -.1, -.4)), (.18, (.1, -.9, .4)), (.35, (.45, -.4, .8)), (.54, (.25, 0, 1)), (1, (.15, 0, 1))],
        curl=[(0, 1), (.2, .35), (.5, .4), (1, .4)], part=[(0, .7), (.24, .9), (.6, .4), (1, .25)],
        ankle_L=[(0, (.08, -.72, .28)), (.22, (.05, -.74, -.26)), (.48, (.02, -.93, -.10)), (1, (-.01, -.985, .0))],
        ankle_R=[(0, (.08, -.88, -.20)), (.22, (.07, -.66, -.30)), (.52, (.02, -.94, -.12)), (1, (-.01, -.98, -.01))],
        knee=(.15, 0, 1), point=[(0, 30), (.25, 48), (.6, 60), (1, 62)], splay=3),
    # Up through the top of it, a great breath, the wet fringe pushed back off the forehead and over the hair, the
    # hand flicked out and the head shaken. Keys past 1 leave everything still on its way when it hands over to treading.
    # The wiping hand has to touch, and the twins' heads differ: each has its own (WIPE, fitted to its own mesh).
    "Reef_Gasp": dict(
        length=1.35, loops=False, drag=1.3, apart=dict(),
        hips=[(0, (0, -.08, 0)), (.14, (0, .075, -.01)), (.34, (0, -.05, .008)), (.56, (0, .025, 0)), (.78, (0, -.02, 0)), (1.12, (0, .006, 0))],
        pitch=[(0, 6), (.15, -9), (.36, 9), (.55, 2), (.75, 8), (1.15, 6)],
        bend=[(0, 14), (.15, -20), (.34, 13), (.52, -5), (.72, 11), (.9, 3), (1.15, 8)],
        nod=[(0, 6), (.14, -30), (.30, 6), (.44, 18), (.57, 8), (.70, -10), (.82, 6), (1.15, -5)],
        look=[(0, 0), (.30, 8), (.44, 8), (.70, -2), (.81, -12), (.89, 9), (.96, -4), (1.12, 2)],
        tilt=[(0, 0), (.30, 4), (.44, 8), (.70, 4), (.81, -11), (.89, 9), (.96, -4), (1.12, 0)],
        twist=[(0, 4), (.3, -9), (.6, 4), (.8, 10), (1.12, -1)],
        wrist_L=[(0, (.45, -.55, .32)), (.16, (.86, -.02, .28)), (.36, (.68, -.52, .44)), (.55, (.62, -.20, .54)), (.75, (.84, -.40, .28)), (1.12, (.58, -.26, .54))],
        elbow_L=[(0, (.75, -.75, -.35)), (.2, (.9, -.3, -.3)), (.5, (.7, -.8, -.3)), (1.12, (.75, -.75, -.35))],
        fingers_L=[(0, (.6, -.3, .75)), (.2, (.85, .25, .45)), (.45, (.4, -.1, .9)), (.75, (.85, 0, .5)), (1.12, (.2, .05, 1))],
        palm_L=[(0, (0, -1, 0)), (.3, (.2, -.95, .2)), (.6, (-.2, -.95, .2)), (1.12, (0, -1, 0))],
        curl=[(0, 1.0), (.16, .25), (.34, .4), (.44, .55), (.70, .55), (.80, .1), (.9, .9), (1.12, .6)],
        part=[(0, .5), (.18, 1.0), (.34, .5), (.44, .25), (.70, .3), (.80, 1.0), (1.0, .5)],
        ankle_L=[(0, (.06, -.95, -.08)), (.2, (.20, -.60, .24)), (.42, (.08, -.86, -.18)), (.64, (.34, -.58, .12)), (.86, (.16, -.82, -.12)), (1.12, (.30, -.66, .08))],
        ankle_R=[(0, (.06, -.95, .04)), (.16, (.08, -.86, -.24)), (.36, (.30, -.58, .16)), (.58, (.10, -.84, -.18)), (.80, (.32, -.60, .14)), (1.12, (.08, -.76, -.04))],
        knee=(.6, .1, .9), point=[(0, 72), (.2, 26), (.42, 60), (.64, 22), (.86, 50), (1.12, 24)], splay=18),
    # Turned over by it: the chest goes first, the arms are flung after and the legs come last, and no two alike.
    "Reef_Tossed": dict(
        length=1.5, loops=True, drag=1.7, apart=dict(wrist=.12, fingers=.12, palm=.2, curl=.3, ankle=.45, point=.45),
        hips=circle((0, 0, 0), (.035, 0, .03), (0, .045, -.015)), pitch=wave(9, 13, .1), sway=wave(0, 13, .3), spin=wave(0, 16, .05),
        bend=wave(16, 22, .2), twist=wave(0, 17, .55), lean=wave(0, 10, .4), nod=wave(2, 17, .5), look=wave(0, 17, .2), tilt=wave(0, 12, .7),
        wrist_L=circle((.56, .52, .30), (.16, .36, .14), (-.26, .12, .32), .05),
        wrist_R=circle((.66, -.20, .34), (.22, .24, -.08), (.04, -.26, .34), .40),
        elbow=(.7, -.65, -.25), wrist_most=42,
        fingers_L=circle((.40, .75, .40), (.2, .35, .1), (-.2, .1, .55), -.10),
        fingers_R=circle((.60, .10, .60), (.2, .5, .1), (-.1, .2, .55), .27),
        palm=wave((.1, -.7, .6), (.3, .2, .2)), curl=wave(.65, .6, .2), part=wave(.8, .45),
        ankle_L=circle((.16, -.70, -.08), (.05, .14, .08), (.02, .04, .30)),
        ankle_R=circle((.12, -.78, -.14), (.03, .10, .04), (.02, .03, .22), .12),
        knee=(.35, .1, 1), point=wave(48, 20), splay=10),
    # Said to go with the game's lift (ReefSwimmer._climbing): the edge is under the hands until two thirds of the way.
    "Reef_Climb": dict(
        length=1.1, loops=False, drag=.3,
        hips=[(0, (0, 0, 0)), (.30, (0, 0, .02)), (.50, (0, -.02, -.06)), (.66, (0, -.18, -.05)), (.82, (0, -.24, .02)), (1, (0, -.012, 0))],
        pitch=[(0, 4), (.28, 2), (.48, 20), (.66, 36), (.82, 24), (1, 0)], bend=[(0, -4), (.25, -10), (.5, 22), (.7, 34), (.85, 22), (1, 3)],
        nod=[(0, -18), (.3, -24), (.55, -14), (.75, -22), (1, 0)], twist=[(0, 0), (.4, 6), (.65, -9), (1, 0)], sway=[(0, 0), (.45, 4), (.7, -4), (1, 0)],
        # The palms are planted on one place on the edge, and the body goes up past them. The edge is
        # where `_start_climb` and `CLIMB_TIMES` in reef_swimmer.gd put it: change them together.
        edge=[(0, (1.32, .20)), (.30, (1.09, .20)), (.46, (.79, .16)), (.62, (.46, .12)), (.75, (.25, -.02)), (1, (.04, -.35))],
        planted_L=[(0, 0), (.12, .15), (.24, 1), (.62, 1), (.82, 0), (1, 0)],
        planted_R=[(0, 0), (.15, .15), (.27, 1), (.65, 1), (.85, 0), (1, 0)],
        wrist_L=[(0, (.35, .30, .60)), (.14, (.24, .82, .42)), (.27, (.24, .06, .74)), (.38, (.24, -.34, .68)), (.50, (.24, -.70, .52)), (.62, (.25, -.90, .36)), (.72, (.30, -.86, .28)), (.86, (.34, -.86, .16)), (1, (.30, -.90, .08))],
        wrist_R=[(0, (.35, .25, .60)), (.17, (.24, .82, .42)), (.29, (.24, .06, .74)), (.38, (.24, -.34, .68)), (.50, (.24, -.70, .52)), (.62, (.25, -.90, .36)), (.75, (.30, -.85, .30)), (.88, (.34, -.84, .18)), (1, (.30, -.90, .05))],
        elbow=[(0, (.8, -.6, -.2)), (.3, (.8, -.6, .1)), (.46, (.85, .1, -.8)), (.62, (.6, .1, -1)), (.8, (.6, .1, -1)), (1, (.4, 0, -1))],
        fingers=[(0, (.1, .7, .6)), (.15, (.0, .85, .5)), (.27, (-.12, .10, 1)), (.5, (-.16, .10, 1)), (.68, (-.18, .06, 1)), (.82, (.1, -.75, .6)), (1, (.05, -1, .12))],
        palm=[(0, (.1, -.6, .8)), (.15, (0, -.5, .85)), (.27, (0, -1, .1)), (.5, (0, -1, .1)), (.68, (0, -1, .06)), (.83, (-.7, -.3, -.4)), (1, (-1, 0, -.05))],
        curl=[(0, .8), (.15, .35), (.27, .30), (.66, .30), (.82, .9), (1, 1)], part=[(0, .5), (.27, .95), (.66, .95), (1, .5)],
        ankle_L=[(0, (.05, -.94, -.06)), (.3, (.04, -.90, -.14)), (.5, (.05, -.93, -.10)), (.68, (.05, -.82, -.30)), (.80, (.07, -.52, -.12)), (.92, (.07, -.82, .06)), (1, (.05, -.985, .02))],
        ankle_R=[(0, (.05, -.90, .06)), (.3, (.05, -.86, -.04)), (.5, (.12, -.50, .22)), (.64, (.16, -.42, .42)), (.80, (.10, -.66, .16)), (1, (.05, -.985, -.02))],
        knee=[(0, (.15, 0, 1)), (.55, (.45, .2, 1)), (.8, (.25, 0, 1)), (1, (.1, 0, 1))],
        point_L=[(0, 64), (.5, 62), (.7, 58), (.86, 20), (1, 0)], point_R=[(0, 60), (.42, 30), (.6, 4), (.8, 8), (1, 0)], splay=[(0, 5), (1, 9)]),
}


# The wiping hand of Reef_Gasp, one twin at a time: fitted so the fingers lie on that head from the hairline back.
WIPE = {
    "twin_girl": dict(
        wrist_most=48,
        wrist_R=[(0, (0.45, -0.55, 0.32)), (0.16, (0.62, 0.02, 0.46)), (0.3, (0.158, 0.204, 0.314)),
            (0.43, (-0.175, 0.502, 0.567)), (0.5, (-0.151, 0.547, 0.608)), (0.57, (-0.092, 0.889, 0.362)),
            (0.64, (-0.12, 0.927, 0.268)), (0.71, (0.242, 0.802, 0.069)), (0.81, (0.736, 0.09, 0.502)),
            (0.91, (0.529, -0.574, 0.547)), (1.12, (0.54, -0.28, 0.54))],
        elbow_R=[(0, (0.7, -0.7, -0.3)), (0.3, (0.848, 0.81, 0.309)), (0.43, (0.75, -0.301, 0.231)),
            (0.71, (0.852, -0.243, 0.238)), (0.83, (1.075, -0.392, 0.04)), (1.12, (0.75, -0.75, -0.35))],
        fingers_R=[(0, (0.5, -0.3, 0.8)), (0.2, (0, 0.7, 0.6)), (0.3, (-0.189, 0.771, 0.211)),
            (0.43, (0.078, 1.013, -0.349)), (0.5, (-0.08, 0.59, -0.487)), (0.57, (0.022, -0.568, -0.73)),
            (0.64, (-0.393, 0.593, -0.785)), (0.71, (-0.182, 0.194, -1.223)), (0.81, (-0.426, 0.336, 0.348)),
            (0.89, (0.289, 0.193, 0.46)), (1.12, (0.25, 0.1, 1))],
        palm_R=[(0, (0, -1, 0)), (0.2, (-0.4, -0.4, -0.7)), (0.3, (-0.415, -0.174, 0.227)),
            (0.43, (-0.34, -0.287, -1.438)), (0.5, (-0.298, -0.556, -0.79)), (0.57, (-0.307, -0.741, -0.298)),
            (0.64, (-0.282, -0.963, -0.3)), (0.71, (-1.445, -1.299, -0.236)), (0.81, (-0.883, 0.09, -0.166)),
            (0.89, (-0.96, 0.417, 0.413)), (1.12, (0, -1, 0.1))],
    ),
    "twin_boy": dict(
        wrist_most=48,
        wrist_R=[(0, (0.45, -0.55, 0.32)), (0.16, (0.62, 0.02, 0.46)), (0.3, (0.158, 0.199, 0.331)),
            (0.43, (-0.169, 0.502, 0.586)), (0.5, (-0.161, 0.61, 0.613)), (0.57, (-0.046, 0.679, 0.583)),
            (0.64, (-0.105, 0.909, 0.358)), (0.71, (0.21, 1.023, 0.237)), (0.81, (0.891, 0.107, -0.343)),
            (0.91, (0.776, -0.51, -0.127)), (1.12, (0.54, -0.28, 0.54))],
        elbow_R=[(0, (0.7, -0.7, -0.3)), (0.3, (0.927, 0.817, 0.408)), (0.43, (0.938, -0.412, 0.21)),
            (0.71, (0.226, -0.227, 0.522)), (0.83, (-0.03, -0.428, 1.094)), (1.12, (0.75, -0.75, -0.35))],
        fingers_R=[(0, (0.5, -0.3, 0.8)), (0.2, (0, 0.7, 0.6)), (0.3, (-0.188, 0.79, 0.276)),
            (0.43, (-0.359, 1.14, -0.474)), (0.5, (-0.175, 0.573, -0.426)), (0.57, (-0.286, 0.438, -0.445)),
            (0.64, (-0.027, -0.349, -1.159)), (0.71, (0.275, 2.221, -1.455)), (0.81, (1.122, 0.271, -0.236)),
            (0.89, (0.832, 0.404, 0.585)), (1.12, (0.25, 0.1, 1))],
        palm_R=[(0, (0, -1, 0)), (0.2, (-0.4, -0.4, -0.7)), (0.3, (-0.292, -0.19, 0.07)),
            (0.43, (-0.289, -0.104, -1.076)), (0.5, (-0.178, -0.651, -0.782)), (0.57, (0.12, -1.128, -0.624)),
            (0.64, (-0.141, -0.776, -0.047)), (0.71, (0.094, -0.66, 0.135)), (0.81, (-0.488, 0.307, -0.996)),
            (0.89, (-0.3, 0.667, -0.349)), (1.12, (0, -1, 0.1))],
    ),
}


CLIPS["Reef_Gasp"].update(WIPE)


def turning(way):
    """Leaning round a corner. `way` is 1 to their left: said on the glide, so the two run together."""
    inside, outside = ("L", "R") if way > 0 else ("R", "L")
    spec = dict(CLIPS["Reef_Glide"], length=1.5, apart=dict(ankle=.5, point=.5))
    spec.update({
        "lean": wave(24 * way, 3), "twist": wave(16 * way, 3, .3), "look": wave(20 * way, 3, .2), "tilt": 10 * way, "bend": wave(-9, 3),
        "wrist_" + inside: wave((.72, .34, .36), (.06, .11, .09)), "elbow_" + inside: (.55, -.75, -.4),
        "fingers_" + inside: wave((.72, .62, .30), (.05, .08, .1), -.1), "palm_" + inside: (.25, -.62, .72), "curl_" + inside: wave(.5, .12),
        "wrist_" + outside: wave((.26, .85, .26), (.07, .05, .12), .3), "elbow_" + outside: (.9, -.2, -.3),
        "fingers_" + outside: wave((-.05, 1, .12), (.05, 0, .12), .2), "palm_" + outside: (.3, -.25, .9), "curl_" + outside: wave(.55, .12, .3)})
    return spec


CLIPS["Reef_Turn_L"], CLIPS["Reef_Turn_R"] = turning(1), turning(-1)


def main():
    words = sys.argv[sys.argv.index("--") + 1:]
    model, said, folder, who = os.path.abspath(words[0]), words[1], os.path.abspath(words[2]), words[3]
    os.makedirs(folder, exist_ok=True)
    with open(said, encoding="utf-8") as handle:
        read = json.load(handle)
    body = O.Body(read)
    rest = {n: Quaternion(b["rest"][3:]).normalized() for n, b in read["bones"].items()}
    body.rests = {n: rest[p].inverted() @ rest[n] if (p := body.parent[n]) else rest[n] for n in rest}
    body.who = who
    O.solve = solve
    for name in words[4:] or CLIPS:
        O.CLIPS[name] = lambda _body, name=name: dict(CLIPS[name], views=())
        O.make(name, body, model, folder, False)


if __name__ == "__main__":
    main()
