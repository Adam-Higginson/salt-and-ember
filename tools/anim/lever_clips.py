"""Two hands on the Great Mooring's machines (#1180): its levers and its capstan.

blender -b --factory-startup --python tools/anim/lever_clips.py -- MODEL POSES OUT [CLIP ...]
POSES has Cal:0 and Idle:0, as for opening_clips.py. Import like reef_build.py.

Pull_Lever     "This is heavier than me, so I'll use all of me." The eyes find the bar, the left foot
               steps in, both hands go over the top of it, the hips drop back and take the arms with
               them, and only then do the elbows bend. It lands, they open their hands, lift them
               clear of the bar and step back out.
Hold_Lever     A loop from the end of that pull, for the one who has to keep it there: hanging off the
               bar, breathing, with one look across at whoever they're waiting for.
Tug_Lever      "It won't come." Two heaves, the second further back, and a shake of the head.
Heave_Capstan  "Come on, round you go." Steps in behind the post, both hands on it, shoulders down. Then
               two driving steps carry it a sixth of a turn. The game goes back to CATCH for each
               further turn, so the pose there and the one at TURNED are the same.
Slip_Capstan   Too heavy for one: the back boot skids, they hang on, sag, and look for some help.
Turn_Wheel     A valve wheel half round, clockwise. One hand at a time goes back for a new hold while
               the other keeps it moving.
Tug_Wheel      The same wheel, locked: two heaves, then up to see what's holding it.

The props are said here and in scripts/great_mooring/hands_on.gd: change both. The game carries the
body round with the capstan, so in that clip the hands stay where they are and the ground goes by.
Every bar is 17 mm in radius, and the fingers are fitted until they touch it: ON_BAR and ON_POST.
"""
import json
import math
import os
import sys

import bpy
from mathutils import Vector, Quaternion

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import opening_clips as O
import reef_clips as R
import ring_grip as G
import lift_clips as L

UP, LEFT, AHEAD = O.UP, O.LEFT, O.AHEAD
SOURCE = O.solve
CATCH, TURNED, LETS_GO = 10 / 30, 1.0, 34 / 30
# The lever: how far ahead its pivot is, how high, how long it is to the bar, how far it leans.
STAND, PIVOT, ARM, SWING = .50, .42, .52, .50
BAR_GOES, BAR_LANDS = .30, .767
# When the bar is still again and could be held there, and when the hands are off it.
HOLD_AT = 26 / 30
# How far it gives when it won't come, by the time, in radians. The capstan's is in degrees.
TUG_GIVES = [(.30, 0), (.46, .085), (.64, .01), (.78, .12), (.92, .105), (1.04, 0)]
SLIP_GIVES = [(CATCH, 0), (.44, 2.6), (.80, 2.2), (.96, 0)]
# A wheel: how far ahead its rim is, how high its middle, how big. How far round, by the time.
RIM, HUB, WIDE = .40, .90, .30
WHEEL_GOES, WHEEL_LANDS = .30, 1.70
WHEEL = [(.30, 0), (.66, 62), (.90, 76), (1.14, 105), (1.60, 177), (1.70, 180)]
WHEEL_GIVES = [(.30, 0), (.46, 7), (.64, 1), (.78, 9), (.90, 7), (1.02, 0)]
# Where on it each hand takes hold, clockwise from the top.
AT = {"Left": -105, "Right": 45}
# The capstan: how far ahead the post is, how far out it is from the middle, a turn.
POST, OUT, TURN = .71, .92, 60.0


def bar_angle(t):
    """The lever's lean, in radians: away, then towards you, with a knock as it lands."""
    u = max(0.0, min(1.0, (t - BAR_GOES) / (BAR_LANDS - BAR_GOES)))
    knock = max(0.0, min(1.0, (t - BAR_LANDS) / .10))
    return SWING * (2 * O.ease(u ** 1.25) - 1) - .045 * math.sin(math.pi * knock)


def steps(keys, t):
    """From one to the next, stopping at each. hands_on.gd has the same."""
    for (t0, a), (t1, b) in zip(keys, keys[1:]):
        if t < t1:
            return a + (b - a) * O.ease((t - t0) / (t1 - t0))
    return keys[-1][1]


def bar_at(body, t, tugged=False):
    a = steps(TUG_GIVES, t) - SWING if tugged else bar_angle(t)
    return Vector((0, PIVOT + ARM * math.cos(a) - body.boot, STAND - ARM * math.sin(a)))


def turned_by(t):
    """How far round the capstan has gone, in degrees."""
    return TURN * O.ease((t - CATCH) / (TURNED - CATCH))


def ramp(t, a, b):
    return O.ease((t - a) / (b - a))


def place_foot(pose, body, side, way, move, yaw=0.0, heel=0.0, lift=0.0, about=None):
    """A boot from where it is in the idle: moved, then carried round `about`, rolled on its ball (heel up)
    or on its heel (toes up)."""
    foot, toes = side + "Foot", side + "Toes"
    ankle, ball = body.idle[foot][0], body.idle[toes][0]
    pivot = ball if heel > 0 else Vector((ankle.x, ball.y, ankle.z - .035))
    spin = O.turned(UP, yaw)
    roll = O.turned(LEFT, heel)
    at = pivot + roll @ (ankle - pivot) + move
    at = about + spin @ (at - about) if about else ball + move + spin @ (at - ball - move)
    at += UP * lift
    knee = spin @ Vector((way * .30, 0, 1))
    far = pose.limb(side + "UpperLeg", side + "LowerLeg", foot, at, knee)
    pose.set_turn(foot, spin @ roll @ body.idle[foot][1])
    # Toes on the ground stay on it as the heel comes up.
    bent = O.turned(LEFT, heel * (.15 + .65 * O.ease(lift / .03 if heel > 0 else 1)))
    pose.set_turn(toes, spin @ bent @ body.idle[toes][1])
    return far


def wrist_for(body, side, bar, along, palm):
    """Where the wrist is when the palm meets a bar at `bar`."""
    return bar - along.normalized() * (body.offset[side + "MiddleProximal"].length + G.ALONG) \
        - palm.normalized() * body.holds[side][0]


def hang(body, pose, wrists, protract, share):
    """Nobody's arms stretch: brings the whole body along until both hands reach what they hold."""
    if share <= 0:
        return
    soft, needed = .010, []
    for side, way in (("Left", 1), ("Right", -1)):
        root = pose.at[side + "Shoulder"][0]
        top = root + O.turned(UP, -way * protract) @ (pose.at[side + "UpperArm"][0] - root)
        most = .958 * (body.offset[side + "LowerArm"].length + body.offset[side + "Hand"].length)
        line = wrists[side] - top
        # It eases in just before the arm is out straight, so nothing catches.
        far = line.length - soft * math.log1p(math.exp(min(30, (line.length - most) / soft)))
        across = math.hypot(line.x, line.y)
        needed.append(line.z - math.sqrt(max(far * far - across * across, 0)))
    move = AHEAD * (soft * math.log1p(sum(math.exp(min(30, n / soft)) for n in needed)) * share)
    for n in pose.at:
        pose.at[n] = (pose.at[n][0] + move, pose.at[n][1])


def grip(body, pose, side, way, t, bar, along, palm, pole, hold, closes, opens, protract, fitted):
    """One hand round a bar at `bar`: the wrist goes where the palm meets it, then the fingers shut one
    after another between `closes` and open between `opens`. `fitted` is what they need for this one."""
    if hold <= 0:
        return 0.0
    upper, fore, hand = [side + bone for bone in ("UpperArm", "LowerArm", "Hand")]
    old = {n: body.local(pose.at, n)[1] for n in pose.below(upper)}
    shape = body.holds[side][1]
    along, palm = along.normalized(), palm.normalized()
    turn = O.hand_turn(body, side, along, palm)
    pose.turn(side + "Shoulder", O.turned(UP, -way * protract * hold))
    goal = wrist = wrist_for(body, side, bar, along, palm)
    # An arm on its way never quite straightens: the elbow would snap as it bent again.
    top = pose.at[upper][0]
    whole = body.offset[fore].length + body.offset[hand].length
    near, away = whole * .962, (wrist - top).length
    if away > near:
        wrist = top + (wrist - top) * ((near + whole * .026 * (1 - math.exp((near - away) / (whole * .026)))) / away)
    axis, _ = R.bent_limb(pose, body, upper, fore, hand, wrist, pole, AHEAD, .985)
    straight = pose.at[fore][1] @ body.cal[fore][1].inverted() @ body.cal[hand][1]
    roll = R.twist_about(turn @ straight.inverted(), axis)
    pose.turn(fore, Quaternion(axis, roll * .83))
    pose.set_turn(hand, turn)
    miss = (pose.at[hand][0] - goal).length
    held = closes[1] <= t <= opens[0]
    if held and round(t * 30) % 3 == 0 or held and miss > .002:
        print("HELD", side, round(t, 3), "short", round(miss * 1000, 1), "mm, wrist",
              round(math.degrees(axis.angle(along))), "roll", round(math.degrees(roll)),
              "elbow", round(math.degrees((pose.at[upper][0] - pose.at[fore][0]).angle(
                  pose.at[hand][0] - pose.at[fore][0]))))
    for i, finger in enumerate(("Index", "Middle", "Ring", "Little", "Thumb")):
        joints = G.H.THUMB if finger == "Thumb" else G.H.JOINTS
        late = .016 * i if finger != "Thumb" else .03
        early = .010 * (3 - i) if finger != "Thumb" else -.015
        squeeze = ramp(t, closes[0] + late, closes[1] + late) * (1 - ramp(t, opens[0] + early, opens[1] + early))
        parent = hand
        corrections = fitted[body.who + "-" + side].get(finger, [(0, 0, 0)] * 3)
        for joint, bend, adjust in zip(joints, shape[finger], corrections):
            n = side + finger + joint
            pose.set_turn(n, pose.at[parent][1] @ body.local(body.cal, n)[1])
            facing = pose.at[parent][1] @ body.cal[parent][1].inverted() @ O.STAND.inverted()
            pose.turn(n, facing @ Quaternion().slerp(bend, squeeze) @ facing.inverted())
            delta = Vector(adjust)
            if delta.length > 0:
                pose.set_turn(n, pose.at[n][1] @ O.turned(delta.normalized(), squeeze * delta.length))
            parent = n
    if hold < 1:
        for n in body.order:
            if n in old:
                pose.set_turn(n, pose.at[body.parent[n]][1] @ old[n].slerp(body.local(pose.at, n)[1], hold))
    return miss if held else 0.0


# What brings the skin of each finger just on to the iron, per twin (a turn for each
# joint, about its own axes, in degrees). Found by trying: see hand_picture.py for how it looks.
ON_BAR = {
    'boy-Left': {
        'Index': [[-11.1, 0.3, -0.3], [7.3, 0.0, -0.2], [-21.7, -0.1, 0.7]],
        'Middle': [[8.0, -1.1, 0.2], [-0.3, 0.0, 0.0], [-40.9, 1.6, 0.9]],
        'Ring': [[-3.6, 0.4, -0.2], [2.7, -0.1, -0.1], [-28.2, 1.3, 0.6]],
        'Little': [[-1.9, 0.1, -0.0], [-0.0, -0.0, 0.0], [-10.8, -0.1, 0.4]],
        'Thumb': [[-7.2, 9.2, -10.8], [15.4, 0.4, -0.4], [25.3, 0.7, -0.0]]},
    'boy-Right': {
        'Index': [[-10.6, 0.8, -0.4], [6.2, -0.6, 0.3], [-39.2, 3.6, -2.1]],
        'Middle': [[-1.9, 0.0, -0.1], [13.5, -0.8, 0.7], [-44.1, 2.6, -2.3]],
        'Ring': [[-1.7, -0.0, 0.0], [-1.5, 0.0, -0.1], [-18.2, 0.0, -1.0]],
        'Little': [[0.4, -0.0, 0.0], [-4.2, -0.0, -0.3], [-3.1, -0.0, -0.2]],
        'Thumb': [[-21.9, -20.3, 9.6], [20.7, -2.4, 1.8], [26.4, -0.6, 1.5]]},
    'girl-Left': {
        'Index': [[-23.7, 4.1, -4.5], [0.4, -0.0, 0.0], [-45.2, 4.1, -4.4]],
        'Middle': [[-12.4, 2.3, -2.4], [7.9, -0.8, 0.8], [-21.8, 2.1, -2.2]],
        'Ring': [[-7.1, 1.1, -1.3], [5.9, -0.5, 0.6], [-14.4, 1.2, -1.4]],
        'Little': [[13.2, -1.4, 2.1], [-24.7, 1.3, -2.2], [-10.3, 0.6, -0.9]],
        'Thumb': [[6.1, -8.5, 14.7], [21.0, 0.8, 1.6], [30.6, 0.8, 0.4]]},
    'girl-Right': {
        'Index': [[-22.2, -3.6, 2.6], [6.8, 0.3, -0.2], [-46.5, -2.2, 1.3]],
        'Middle': [[-16.7, -2.8, 1.9], [7.6, 0.4, -0.2], [-37.8, -1.8, 1.0]],
        'Ring': [[11.8, 0.5, -1.6], [-27.6, 0.0, 0.7], [11.5, -0.0, -0.3]],
        'Little': [[12.2, 0.1, -0.9], [-21.3, 0.8, 0.3], [-18.8, 0.7, 0.3]],
        'Thumb': [[15.1, 14.4, 2.9], [17.0, -0.4, -6.6], [9.6, -0.6, -3.2]]}}

ON_POST = {
    'boy-Left': {
        'Index': [[-29.9, 0.8, -0.8], [6.3, 0.0, -0.2], [-25.7, -0.1, 0.8]],
        'Middle': [[-4.6, 0.6, -0.1], [-10.5, 0.4, 0.2], [-35.2, 1.3, 0.8]],
        'Ring': [[-21.0, 2.4, -1.3], [-4.0, 0.2, 0.1], [-4.7, 0.2, 0.1]],
        'Little': [[-21.2, 0.8, -0.1], [-11.1, -0.1, 0.4], [-2.8, -0.0, 0.1]],
        'Thumb': [[-3.3, 4.3, -8.1], [10.4, 0.1, -0.2], [14.5, 0.5, -0.2]]},
    'boy-Right': {
        'Index': [[-10.4, 0.8, -0.4], [1.6, -0.1, 0.1], [-38.6, 3.6, -2.1]],
        'Middle': [[4.0, -0.0, 0.1], [0.7, -0.0, 0.0], [-43.7, 2.6, -2.2]],
        'Ring': [[-8.0, -0.2, 0.1], [-5.1, 0.0, -0.3], [-1.7, 0.0, -0.1]],
        'Little': [[-10.9, 0.1, -0.9], [-4.6, -0.0, -0.3], [-4.2, -0.0, -0.3]],
        'Thumb': [[8.5, -15.8, -12.1], [20.6, -1.8, -0.3], [23.4, -1.0, 0.1]]},
    'girl-Left': {
        'Index': [[-12.5, 2.2, -2.3], [-16.7, 1.5, -1.6], [-34.7, 3.2, -3.4]],
        'Middle': [[-11.0, 2.0, -2.1], [0.9, -0.1, 0.1], [-19.3, 1.9, -1.9]],
        'Ring': [[-6.9, 1.1, -1.2], [-2.3, 0.2, -0.2], [-11.0, 0.9, -1.1]],
        'Little': [[7.8, -0.8, 1.3], [-24.2, 1.3, -2.2], [-11.9, 0.6, -1.1]],
        'Thumb': [[-0.8, -2.1, 16.9], [23.5, 0.7, 1.2], [22.9, 0.6, 0.6]]},
    'girl-Right': {
        'Index': [[-10.8, -1.8, 1.3], [-5.8, -0.3, 0.2], [-42.4, -2.0, 1.2]],
        'Middle': [[-11.5, -1.9, 1.3], [-1.9, -0.1, 0.1], [-34.5, -1.6, 1.0]],
        'Ring': [[7.5, 0.3, -1.0], [-26.7, 0.0, 0.6], [7.6, -0.0, -0.2]],
        'Little': [[5.4, 0.1, -0.4], [-23.8, 0.9, 0.4], [1.9, -0.1, -0.0]],
        'Thumb': [[4.1, 22.9, 0.3], [17.3, 1.4, -4.6], [9.1, 0.3, -1.9]]}}


def fit(body):
    rig = next(o for o in bpy.context.scene.objects if o.type == "ARMATURE")
    bpy.context.view_layer.update()
    body.holds = {}
    for side in ("Left", "Right"):
        hand = G.Hand(rig, side)
        body.holds[side] = ((hand.place.translation - hand.middle).dot(hand.palm), hand.shapes()[1])


# -------------------------------------------------------------------- the lever
def pull(body):
    fit(body)
    stood = body.idle["Hips"][0].y
    return dict(length=1.4, **{"from": [("Idle", None, 1.0)]}, limbs=pull_limbs, say={
        "y": [(0, stood), (.10, stood - .018), (.27, .700), (.42, .655), (.60, .632), (.77, .650), (HOLD_AT, .650), (1.02, .672), (1.20, .738), (1.4, stood)],
        "x": [(0, 0), (.12, -.022), (.28, .004), (.55, -.006), (.80, -.020), (1.15, -.026), (1.4, 0)],
        "z": [(0, 0), (.08, .016), (.28, .226), (.34, .232), (.42, .200), (.50, .135), (.60, .005), (.70, -.095), (.80, -.128), (HOLD_AT, -.128), (1.02, -.112), (1.18, -.050), (1.4, 0)],
        "tip": [(0, 0), (.28, 17), (.42, 14), (.60, -9), (.74, -18), (HOLD_AT, -18), (1.03, -11), (1.4, 0)],
        "bend": [(0, 0), (.10, 5), (.30, 25), (.44, 22), (.60, 4), (.72, -7), (HOLD_AT, -5), (1.0, 5), (1.4, 0)],
        "twist": [(0, 0), (.22, -3), (.48, -4), (.72, -1), (1.05, 2), (1.4, 0)],
        "lean": [(0, 0), (.25, 3), (.6, -3), (1.0, -1), (1.4, 0)],
        # Eyes to the bar first, then a scowl of effort, then up to see what it did.
        "nod": [(0, 2), (.14, 24), (.32, 15), (.52, 20), (.74, 2), (HOLD_AT, 6), (.98, 10), (1.16, -5), (1.4, 2)],
        "tilt": [(0, 0), (.3, -3), (.6, 6), (1.0, 2), (1.4, 0)],
        "look": [(0, 0), (.16, 4), (.5, -4), (.9, -7), (1.4, 0)],
        "shrug": [(0, 0), (.28, 5), (.5, 9), (.76, -3), (1.4, 0)]})


def pull_limbs(body, pose, t, missed, tugged=False):
    """`tugged`: it won't come, so they stay where they are and hold on to it."""
    reach = {side: bar_hand(body, t, side, way, tugged) for side, way in (("Left", 1), ("Right", -1))}
    protract = O.curve([(0, 0), (.28, 22), (.46, 23), (.76, 4 if not tugged else 16), (1.4, 0)], t)
    hang(body, pose, {side: wrist_for(body, side, *reach[side]) for side in reach}, protract,
         ramp(t, .12, .30) * (1 - ramp(t, 1.00 if tugged else .95, 1.40 if tugged else 1.22)))
    # In on the left foot; the right goes up on its ball and comes down again as the weight falls back.
    step, back = ramp(t, .02, .27), ramp(t, 1.03, 1.32)
    out = step - back
    high = .045 * math.sin(math.pi * step) + .035 * math.sin(math.pi * back)
    heel = 12 * math.sin(math.pi * step) + 3 * math.sin(math.pi * back) \
        - 9 * ramp(t, .44, .66) * (1 - ramp(t, .92, 1.18))
    missed["LeftFoot"] = place_foot(pose, body, "Left", 1, Vector((-.012, 0, .185)) * out,
                                    heel=heel, lift=high)
    missed["RightFoot"] = place_foot(pose, body, "Right", -1, Vector(),
                                     heel=30 * ramp(t, .08, .27) * (1 - ramp(t, .33, .52)))
    for side, way in (("Left", 1), ("Right", -1)):
        lag = .017 if side == "Left" else 0.0
        hold = ramp(t, lag, .26 + lag) * (1 - (ramp(t, 1.17 + lag, 1.46) if tugged else ramp(t, 1.12 + lag, 1.38)))
        pole = Vector((way * O.curve([(0, .5), (.3, .75), (.77, .55), (1.4, .5)], t), -1,
                       O.curve([(0, -.6), (.3, -.1), (.77, -.8), (1.4, -.6)], t)))
        missed[side + "Hand"] = grip(body, pose, side, way, t, *reach[side], pole, hold,
                                     (.20 + lag, .35 + lag), (1.0 + lag, 1.12 + lag) if tugged else (HOLD_AT + .01 + lag, .99 + lag), protract, ON_BAR)


def bar_hand(body, t, side, way, tugged):
    """What one hand is doing about the lever's bar: where, and which way its fingers and palm are."""
    lag = .017 if side == "Left" else 0.0
    bar = bar_at(body, t, tugged) + Vector((way * (.128 if way > 0 else .136), 0, 0))
    # Over the top of the bar on the way in. On the way out, up off it, then back, and only
    # then down.
    far = 1 - ramp(t, .03 + lag, .26 + lag)
    later = .10 if tugged else 0.0
    up, away = ramp(t - later, .95 + lag, 1.09 + lag), ramp(t - later, 1.02 + lag, 1.24 + lag)
    bar += Vector((way * (.03 * far + .05 * up), .085 * far + .095 * up, -.26 * far - (.24 if tugged else .16) * away))
    lying = [(0, 0), (.20, 26), (.31, 8), (.5, 0), (1.0, 0), (1.12, 22), (1.3, 14)] if tugged else \
        [(0, 0), (.20, 26), (.31, 8), (.5, 6), (.767, 30), (1.0, 32), (1.3, 8)]
    rise = math.radians(O.curve(lying, t))
    return bar, Vector((-way * .10, math.sin(rise), math.cos(rise))), Vector((0, -math.cos(rise), math.sin(rise)))


def hold(body):
    """Round in 48 frames, from the pull's own pose at HOLD_AT."""
    said, length = pull(body)["say"], 1.6
    frames = [k / 30 for k in range(49)]
    wave = lambda t, turns, by=0.0: math.sin(2 * math.pi * (t / length * turns - by))
    glance = [(0, 0), (.50, 0), (.68, 1), (1.02, 1), (1.24, 0), (1.6, 0)]
    adds = {"y": lambda t: -.005 * (1 - wave(t, 1, -.25)) * .5 - .003 * (1 - wave(t, 2, -.25)) * .5,
            "z": lambda t: -.006 * (1 - wave(t, 1, -.25)) * .5,
            "tip": lambda t: -1.0 * (1 - wave(t, 1, -.25)) * .5,
            "bend": lambda t: 2.4 * (1 - wave(t, 1, -.18)) * .5 - 2.4 * (1 - wave(0, 1, -.18)) * .5,
            "look": lambda t: 48 * O.curve(glance, t),
            "nod": lambda t: -7 * O.curve(glance, t) + 2.0 * (1 - wave(t, 1, -.25)) * .5,
            "tilt": lambda t: 5 * O.curve(glance, t),
            "shrug": lambda t: 2.0 * (1 - wave(t, 1, -.25)) * .5}
    return dict(length=length, loops=True, **{"from": [("Idle", None, 1.0)]},
                limbs=lambda b, pose, t, missed: pull_limbs(b, pose, HOLD_AT, missed),
                say={k: [(t, O.curve(v, HOLD_AT) + adds.get(k, lambda _: 0)(t)) for t in frames]
                     for k, v in said.items()})


def tug(body):
    fit(body)
    stood = body.idle["Hips"][0].y
    # The seat goes back and the arms go straight: `hang` sees to how far.
    return dict(length=1.5, **{"from": [("Idle", None, 1.0)]},
                limbs=lambda b, pose, t, missed: pull_limbs(b, pose, t, missed, True), say={
        "y": [(0, stood), (.10, stood - .018), (.27, .700), (.46, .640), (.54, .650), (.63, .680), (.77, .570), (.92, .585), (1.02, .610), (1.20, .705), (1.5, stood)],
        "x": [(0, 0), (.12, -.022), (.28, .004), (.55, -.010), (.80, .012), (1.15, -.020), (1.5, 0)],
        "z": [(0, 0), (.08, .016), (.27, .215), (.30, .215), (.46, .120), (.54, .130), (.63, .190), (.77, .020), (.92, .040), (1.12, .055), (1.45, 0)],
        "tip": [(0, 0), (.28, 17), (.46, 21), (.54, 20), (.63, 16), (.77, 27), (.92, 25), (1.16, 8), (1.5, 0)],
        "bend": [(0, 0), (.10, 5), (.30, 25), (.46, 20), (.63, 24), (.77, 17), (.92, 18), (1.08, 14), (1.5, 0)],
        "twist": [(0, 0), (.22, -3), (.42, -6), (.62, 0), (.76, 8), (1.0, 2), (1.5, 0)],
        "lean": [(0, 0), (.42, -4), (.62, 0), (.76, 5), (1.0, 0), (1.5, 0)],
        "nod": [(0, 2), (.14, 24), (.32, 15), (.44, 24), (.62, 12), (.77, 30), (.96, 18), (1.2, 10), (1.5, 2)],
        "tilt": [(0, 0), (.42, -6), (.62, 0), (.76, 7), (1.0, 0), (1.5, 0)],
        # No.
        "look": [(0, 0), (.16, 4), (.5, -4), (.94, 0), (1.05, -16), (1.17, 16), (1.28, -10), (1.38, 4), (1.5, 0)],
        "shrug": [(0, 0), (.28, 5), (.42, -4), (.62, 6), (.75, -5), (.92, -2), (1.06, -7), (1.5, 0)]})


# ------------------------------------------------------------------ the capstan
# How the body stands to push, then what each turn adds to that, by its share of the turn.
SHOVE = {"y": -.105, "z": .195, "x": .0, "tip": 24, "bend": 22, "twist": -5, "lean": 2, "nod": 30, "tilt": 3, "look": 0, "shrug": 3}
EACH = {
    "y": [(0, 0), (.14, -.022), (.36, .004), (.60, -.040), (.82, .006), (1, 0)],
    "z": [(0, 0), (.12, .030), (.40, -.006), (.62, .022), (.86, -.004), (1, 0)],
    "x": [(0, 0), (.25, .026), (.60, .0), (.78, -.024), (1, 0)],
    "tip": [(0, 0), (.16, 5), (.5, 0), (.66, 3), (1, 0)],
    "bend": [(0, 0), (.20, 6), (.46, -3), (.70, 3), (1, 0)],
    "twist": [(0, 0), (.30, 9), (.56, 6), (.84, -3), (1, 0)],
    "lean": [(0, 0), (.3, -4), (.75, 3), (1, 0)],
    "nod": [(0, 0), (.16, 9), (.5, -5), (.75, -9), (1, 0)],
    "tilt": [(0, 0), (.3, -5), (.8, 3), (1, 0)],
    "look": [(0, 0), (.5, 7), (1, 0)],
    "shrug": [(0, 0), (.18, 6), (.55, 0), (.72, 3), (1, 0)],
}
LATE = {"y": 0, "z": 0, "x": 0, "tip": .01, "bend": .03, "twist": .03, "lean": .02, "nod": -.05, "tilt": 0, "look": -.06, "shrug": .04}


def heave(body):
    fit(body)
    stood = body.idle["Hips"][0].y
    said = {}
    for k in SHOVE:
        keys = []
        for frame in range(46):
            t = frame / 30
            on = ramp(t, max(0, .02 + LATE[k]), CATCH - .02 + min(LATE[k], .02)) * (1 - ramp(t, LETS_GO + LATE[k] * .7, 1.48))
            u = (t - CATCH) / (TURNED - CATCH)
            # A breath out as the pawl takes it.
            rest = {"y": -.006, "bend": 1.5, "nod": -3}.get(k, 0) * math.sin(math.pi * max(0, min(1, (t - TURNED) / (LETS_GO - TURNED)))) ** 2
            keys.append((t, SHOVE[k] * on + (O.curve(EACH[k], u) if 0 <= u <= 1 else 0) + rest + (stood if k == "y" else 0) + (2 * (1 - on) if k == "nod" else 0)))
        said[k] = keys
    return dict(length=1.5, **{"from": [("Idle", None, 1.0)]}, limbs=heave_limbs, say=said)


def heave_limbs(body, pose, t, missed):
    middle = Vector((OUT, 0, POST))
    gone = turned_by(t)
    share = (t - CATCH) / (TURNED - CATCH)
    step, back = ramp(t, .02, .30), ramp(t, LETS_GO, 1.45)
    reach = {}
    for side, way in (("Left", 1), ("Right", -1)):
        lag = .017 if side == "Left" else 0.0
        far = 1 - ramp(t, .07 + lag, .29 + lag)
        off = ramp(t, LETS_GO + .035 + lag, 1.36 + lag)
        height = (.870 if side == "Left" else .790) - body.boot
        bar = Vector((way * (.055 * far + .07 * off), height + .02 * far - .05 * off, POST - .06 * far - .07 * off))
        reach[side] = bar, Vector((-way * .22, .06 if side == "Left" else 0, 1)), Vector((-way, 0, -.22))
    hang(body, pose, {side: wrist_for(body, side, *reach[side]) for side in reach}, 14,
         ramp(t, .12, .33) * (1 - ramp(t, LETS_GO, LETS_GO + .30)))
    for side, way, a, b in (("Left", 1, .47, .93), ("Right", -1, .05, .56)):
        u = max(0.0, min(1.0, (share - a) / (b - a)))
        if t >= TURNED:
            u, gone_now = 1.0, TURN
        else:
            gone_now = gone
        ahead = TURN * O.ease(u) - gone_now
        out = Vector((-.008, 0, .20)) * (step - back) if side == "Left" else Vector()
        lift = .055 * math.sin(math.pi * u)
        # A boot goes up on its ball as it's left behind, swings, and lands on its heel.
        on = max(0.0, min(1.0, share))
        if side == "Left":
            heel = O.curve([(0, 0), (.28, 0), (.47, 26), (.58, 30), (.74, 8), (.86, -9), (1, 0)], on)
            lift += .045 * math.sin(math.pi * step) + .035 * math.sin(math.pi * back)
            heel += 12 * math.sin(math.pi * step) + 12 * math.sin(math.pi * back)
        else:
            heel = O.curve([(0, 16), (.12, 29), (.24, 24), (.40, 4), (.52, -9), (.64, 0), (.74, 0), (1, 16)], on)
            heel *= ramp(t, .08, .32) * (1 - ramp(t, LETS_GO - .02, 1.38))
        missed[side + "Foot"] = place_foot(pose, body, side, way, out, yaw=ahead, heel=heel, lift=lift, about=middle)
        lag = .017 if side == "Left" else 0.0
        hold = ramp(t, lag, .27 + lag) * (1 - ramp(t, LETS_GO + .03 + lag, 1.45 + lag))
        missed[side + "Hand"] = grip(body, pose, side, way, t, *reach[side], Vector((way * .85, -1, -.25)), hold,
                                     (.18 + lag, .33 + lag), (LETS_GO - .02 + lag, LETS_GO + .14 + lag), 14, ON_POST)


def slip(body):
    fit(body)
    stood = body.idle["Hips"][0].y
    on = lambda v: SHOVE[v] + (stood if v == "y" else 0)
    return dict(length=1.75, **{"from": [("Idle", None, 1.0)]}, limbs=slip_limbs, say={
        "y": [(0, stood), (.30, on("y")), (.42, on("y") - .012), (.56, on("y") - .045), (.84, on("y") - .038), (1.02, on("y") - .012), (1.36, on("y") + .02), (1.75, stood)],
        "z": [(0, 0), (.30, .205), (.44, .235), (.56, .215), (.84, .218), (1.04, .150), (1.36, .110), (1.75, 0)],
        "x": [(0, 0), (.44, .012), (.60, .02), (.84, .016), (1.1, .0), (1.75, 0)],
        "tip": [(0, 0), (.30, 24), (.46, 29), (.60, 27), (.84, 28), (1.04, 16), (1.36, 10), (1.75, 0)],
        "bend": [(0, 0), (.32, 22), (.50, 28), (.62, 24), (.84, 25), (1.06, 28), (1.36, 17), (1.75, 0)],
        "twist": [(0, 0), (.30, -5), (.50, 3), (.62, -7), (.84, -6), (1.1, 2), (1.75, 0)],
        "lean": [(0, 0), (.32, 2), (.56, -5), (.84, -4), (1.1, 0), (1.75, 0)],
        "nod": [(0, 2), (.12, 20), (.30, 30), (.52, 42), (.84, 40), (1.02, 34), (1.16, 6), (1.44, 4), (1.75, 2)],
        "tilt": [(0, 0), (.5, -6), (.84, -4), (1.1, 4), (1.4, 4), (1.75, 0)],
        # Over the shoulder, to where the other twin ought to be.
        "look": [(0, 0), (.98, 0), (1.18, 52), (1.46, 52), (1.75, 0)],
        "shrug": [(0, 0), (.32, 3), (.50, 9), (.84, 8), (1.06, -9), (1.36, -7), (1.75, 0)]})


def slip_limbs(body, pose, t, missed):
    step, back = ramp(t, .02, .30), ramp(t, 1.42, 1.72)
    # The back boot skids on its ball, a little at a time, and is brought in again at the end.
    skid = .115 * ramp(t, .44, .58)
    home = ramp(t, 1.16, 1.38)
    gone = math.radians(steps(SLIP_GIVES, t))
    reach = {}
    for side, way in (("Left", 1), ("Right", -1)):
        lag = .017 if side == "Left" else 0.0
        far, off = 1 - ramp(t, .07 + lag, .29 + lag), ramp(t, 1.20 + lag, 1.38 + lag)
        height = (.870 if side == "Left" else .790) - body.boot
        bar = Vector((way * (.055 * far + .07 * off) + OUT * (1 - math.cos(gone)), height + .02 * far - .05 * off,
                      POST + OUT * math.sin(gone) - .06 * far - .07 * off))
        reach[side] = bar, Vector((-way * .22, .06 if side == "Left" else 0, 1)), Vector((-way, 0, -.22))
    hang(body, pose, {side: wrist_for(body, side, *reach[side]) for side in reach}, 14,
         ramp(t, .20, .32) * (1 - ramp(t, 1.14, 1.44)))
    missed["LeftFoot"] = place_foot(pose, body, "Left", 1, Vector((-.008, 0, .20)) * (step - back),
                                    heel=12 * math.sin(math.pi * step) + 12 * math.sin(math.pi * back),
                                    lift=.045 * math.sin(math.pi * step) + .035 * math.sin(math.pi * back))
    missed["RightFoot"] = place_foot(pose, body, "Right", -1, Vector((-.01, 0, -skid * (1 - home))),
                                     heel=(18 * ramp(t, .08, .32) + 14 * ramp(t, .44, .54)) * (1 - ramp(t, 1.2, 1.4)),
                                     lift=.03 * math.sin(math.pi * home))
    for side, way in (("Left", 1), ("Right", -1)):
        lag = .017 if side == "Left" else 0.0
        hold = ramp(t, lag, .27 + lag) * (1 - ramp(t, 1.22 + lag, 1.58 + lag))
        missed[side + "Hand"] = grip(body, pose, side, way, t, *reach[side], Vector((way * .85, -1, -.25)), hold,
                                     (.18 + lag, .33 + lag), (1.08 + lag, 1.22 + lag), 14, ON_POST)


# ---------------------------------------------------------------- a valve wheel
def wheel(body):
    fit(body)
    stood = body.idle["Hips"][0].y
    return dict(length=2.1, **{"from": [("Idle", None, 1.0)]}, limbs=wheel_limbs, say={
        "y": [(0, stood), (.28, stood - .045), (.56, stood - .085), (.80, stood - .055), (.94, stood - .05), (1.36, stood - .100), (1.70, stood - .070), (2.1, stood)],
        "x": [(0, 0), (.28, .015), (.60, -.055), (.88, -.010), (1.02, .018), (1.44, -.060), (1.74, -.030), (2.1, 0)],
        "z": [(0, 0), (.28, .075), (.60, .055), (.90, .080), (1.40, .055), (1.74, .040), (2.1, 0)],
        "tip": [(0, 0), (.28, 9), (.60, 5), (.90, 9), (1.40, 5), (1.74, 4), (2.1, 0)],
        "bend": [(0, 0), (.28, 9), (.56, 15), (.90, 8), (1.36, 16), (1.74, 6), (2.1, 0)],
        "twist": [(0, 0), (.28, 8), (.62, -14), (.90, 0), (1.04, 9), (1.50, -16), (1.76, -8), (2.1, 0)],
        "lean": [(0, 0), (.28, -4), (.62, 11), (.92, 1), (1.04, -4), (1.48, 13), (1.76, 6), (2.1, 0)],
        "nod": [(0, 2), (.12, 14), (.30, 8), (.56, 20), (.86, 8), (1.10, 6), (1.40, 22), (1.72, 4), (1.9, -8), (2.1, 2)],
        "tilt": [(0, 0), (.3, 3), (.62, -6), (1.0, 2), (1.44, -8), (2.1, 0)],
        "look": [(0, 0), (.14, 6), (.62, -8), (.76, 12), (1.0, -12), (1.4, -4), (2.1, 0)],
        "shrug": [(0, 0), (.28, 4), (.6, 8), (.9, 2), (1.4, 9), (1.8, 0), (2.1, 0)]})


def wheel_limbs(body, pose, t, missed, locked=False):
    end = 1.0 if locked else WHEEL_LANDS
    step, back = ramp(t, .02, .27), ramp(t, end + .08, end + .36)
    missed["LeftFoot"] = place_foot(pose, body, "Left", 1, Vector((.03, 0, .10)) * (step - back),
                                    heel=10 * math.sin(math.pi * step) + 10 * math.sin(math.pi * back),
                                    lift=.035 * (math.sin(math.pi * step) + math.sin(math.pi * back)))
    missed["RightFoot"] = place_foot(pose, body, "Right", -1, Vector())
    gone = steps(WHEEL_GIVES, t) if locked else O.curve(WHEEL, t)
    middle = Vector((0, HUB - body.boot, RIM))
    for side, way in (("Left", 1), ("Right", -1)):
        lag = .017 if side == "Left" else 0.0
        # The left goes back for more first, then the right.
        leaves, lands = (.66, .90) if side == "Left" else (.92, 1.14)
        round_, open_, off = AT[side] + gone, (end + lag, end + .12 + lag), 0.0
        closes = (.19 + lag, .33 + lag)
        if not locked:
            u = ramp(t, leaves + .03, lands - .01)
            if t >= leaves:
                here = AT[side] + O.curve(WHEEL, max(t, lands)) - O.curve(WHEEL, lands)
                round_ = (round_ if t < lands else here) * (1 - u) + here * u
                off = math.sin(math.pi * max(0, min(1, (t - leaves) / (lands - leaves)))) ** .8
            if t < (leaves + lands) / 2:
                open_ = (leaves - .07, leaves + .08)
            else:
                closes = (lands - .12, lands + .03)
        far, away = 1 - ramp(t, .07 + lag, .27 + lag), ramp(t, end + .08 + lag, end + .28 + lag)
        a = math.radians(round_)
        outward = Vector((-math.sin(a), math.cos(a), 0))
        # Clear of the rim: out from it, and back towards themselves.
        bar = middle + outward * (WIDE + .09 * far + .055 * off + .07 * away) \
            + Vector((0, 0, -.18 * far - .075 * off - .14 * away))
        # The hand turns about the rim until it is in line with the arm.
        line = bar - pose.at[side + "UpperArm"][0]
        in_line = max(-.3, min(1.1, .85 * math.atan2(line.dot(outward), line.z)))
        along = AHEAD * math.cos(in_line) + outward * math.sin(in_line)
        palm = AHEAD * math.sin(in_line) - outward * math.cos(in_line)
        pole = Vector((way * 1.0, -.9, -.35))
        hold = ramp(t, lag, .25 + lag) * (1 - ramp(t, end + .14 + lag, end + .38))
        missed[side + "Hand"] = grip(body, pose, side, way, t, bar, along, palm, pole, hold, closes, open_, 12, ON_POST)


def tug_wheel(body):
    fit(body)
    stood = body.idle["Hips"][0].y
    return dict(length=1.5, **{"from": [("Idle", None, 1.0)]},
                limbs=lambda b, pose, t, missed: wheel_limbs(b, pose, t, missed, True), say={
        "y": [(0, stood), (.28, stood - .045), (.44, stood - .085), (.60, stood - .055), (.76, stood - .110), (.92, stood - .095), (1.1, stood - .03), (1.5, stood)],
        "x": [(0, 0), (.28, .015), (.44, -.045), (.60, -.010), (.76, -.065), (.94, -.05), (1.5, 0)],
        "z": [(0, 0), (.28, .075), (.44, .050), (.60, .070), (.76, .035), (.94, .04), (1.5, 0)],
        "tip": [(0, 0), (.28, 9), (.44, 4), (.60, 8), (.76, 2), (.94, 3), (1.5, 0)],
        "bend": [(0, 0), (.28, 9), (.44, 15), (.60, 10), (.76, 18), (.94, 14), (1.1, 4), (1.5, 0)],
        "twist": [(0, 0), (.28, 8), (.44, -8), (.60, 2), (.76, -13), (.94, -10), (1.5, 0)],
        "lean": [(0, 0), (.28, -4), (.44, 7), (.60, 1), (.76, 11), (.94, 9), (1.5, 0)],
        # Then up at the pawl.
        "nod": [(0, 2), (.12, 14), (.30, 8), (.45, 20), (.60, 10), (.76, 26), (.94, 18), (1.10, -22), (1.30, -22), (1.5, 2)],
        "tilt": [(0, 0), (.44, -5), (.60, 0), (.76, -8), (1.1, 4), (1.5, 0)],
        "look": [(0, 0), (.44, -6), (.76, -8), (1.1, -4), (1.5, 0)],
        "shrug": [(0, 0), (.28, 4), (.44, 9), (.60, 3), (.76, 11), (1.0, -4), (1.5, 0)]})


def solve(body, spec, t):
    pose, missed = SOURCE(body, spec, t)
    spec["limbs"](body, pose, t, missed)
    if spec.get("loops"):
        return pose, missed
    blend = O.ease(t / .12) * (1 - O.ease((t - spec["length"] + .13) / .13))
    if blend < 1:
        for n in body.order:
            q = body.local(body.idle, n)[1].slerp(body.local(pose.at, n)[1], blend)
            pose.set_turn(n, pose.at[body.parent[n]][1] @ q if body.parent[n] else q)
    return pose, missed


CLIPS = {"Pull_Lever": pull, "Hold_Lever": hold, "Tug_Lever": tug, "Heave_Capstan": heave,
         "Slip_Capstan": slip, "Turn_Wheel": wheel, "Tug_Wheel": tug_wheel}

if __name__ == "__main__":
    words = sys.argv[sys.argv.index("--") + 1:]
    model, poses, output = map(os.path.abspath, words[:3])
    os.makedirs(output, exist_ok=True)
    with open(poses, encoding="utf-8") as handle:
        body = O.Body(json.load(handle))
    body.who = "boy" if "twin_boy" in model else "girl"
    body.idle = body.clips["Idle"][0]
    body.boot = .041 - min(body.idle[s + "Toes"][0].y for s in ("Left", "Right"))
    O.solve = solve
    for name in words[3:] or list(CLIPS):
        O.CLIPS[name] = CLIPS[name]
        O.make(name, body, model, output, False)
