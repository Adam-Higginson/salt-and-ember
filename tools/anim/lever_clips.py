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
Every bar is 17 mm in radius, and the fingers are fitted until they touch it: ON_BAR,
ON_POST and ON_RIM.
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
# The lever has slack in it: a third of the way over, and there it jams.
TUG_GIVES = [(.32, 0), (.52, .22), (.70, .07), (.90, .40), (1.10, .37), (1.26, 0)]
SLIP_GIVES = [(CATCH, 0), (.44, 2.6), (.80, 2.2), (.96, 0)]
# A wheel: how far ahead its rim is, how high its middle, how big. How far round, by the time.
RIM, HUB, WIDE = .40, .90, .30
WHEEL_GOES, WHEEL_LANDS = .30, 1.70
WHEEL = [(.30, 0), (.66, 62), (.90, 76), (1.14, 105), (1.60, 177), (1.70, 180)]
WHEEL_GIVES = [(.30, 0), (.48, 7), (.68, 0), (.86, 10), (1.04, 8), (1.18, 0)]
# Where on it each hand takes hold, clockwise from the top.
AT = {"Left": -105, "Right": 45}
# The capstan: how far ahead the post is, how far out it is from the middle, a turn.
POST, OUT, TURN = .87, .92, 60.0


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


def place_foot(pose, body, side, way, move, yaw=0.0, heel=0.0, lift=0.0, about=None, out=17, soft=False):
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
    knee = spin @ Vector((way * math.tan(math.radians(out)), 0, 1))
    if soft:
        # A long stride: the knee eases towards straight, and the boot gives up the last of it.
        top = pose.at[side + "UpperLeg"][0]
        whole = body.offset[side + "LowerLeg"].length + body.offset[foot].length
        near, span = whole * .93, (at - top).length
        if span > near:
            at = top + (at - top) * ((near + whole * .055 * (1 - math.exp((near - span) / (whole * .055)))) / span)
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
        most = .964 * (body.offset[side + "LowerArm"].length + body.offset[side + "Hand"].length)
        line = wrists[side] - top
        # It eases in just before the arm is out straight, so nothing catches.
        far = line.length - soft * math.log1p(math.exp(min(30, (line.length - most) / soft)))
        across = math.hypot(line.x, line.y)
        needed.append(line.z - math.sqrt(max(far * far - across * across, 0)))
    move = AHEAD * (soft * math.log1p(sum(math.exp(min(30, n / soft)) for n in needed)) * share)
    for n in pose.at:
        pose.at[n] = (pose.at[n][0] + move, pose.at[n][1])


def grip(body, pose, side, way, t, bar, along, palm, pole, hold, closes, opens, protract, fitted, slack=0.0):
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
        # The thumb lets go first, then they peel off from the little finger to the first.
        early = .016 * (3 - i) if finger != "Thumb" else -.05
        squeeze = ramp(t, closes[0] + late, closes[1] + late) * (1 - ramp(t, opens[0] + early, opens[1] + early))
        # Settling the grip: the fingers ease a little, one after another.
        squeeze *= 1 - .3 * math.sin(math.pi * max(0, min(1, slack * 1.6 - .15 * i))) if slack else 1
        parent = hand
        # A hand that isn't holding anything is still a hand: it keeps a curl, more to the little finger.
        going = t > .6
        loose = -5 if finger == "Thumb" else 2 * i + (27 if going else 13)
        corrections = fitted[body.who + "-" + side].get(finger, [(0, 0, 0)] * 3)
        for k, (joint, bend, adjust) in enumerate(zip(joints, shape[finger], corrections)):
            about, most = bend.to_axis_angle()
            most = math.degrees(most)
            # Wide at the knuckles on the way in, and the thumb well out of it both ways.
            least = min(.8, (0 if finger != "Thumb" and k == 0 and not going else
                             loose if k < 2 else max(0, loose * .6)) / max(most, 1))
            if finger == "Thumb":
                # It straightens before its root swings it clear.
                early = .0 if k == 0 else -.06
                squeeze = ramp(t, closes[0] + .05 - .02 * k, closes[1] + .05 - .02 * k) \
                    * (1 - ramp(t, opens[0] + early, opens[1] + early))
            shut = least + (1 - least) * squeeze
            # The thumb swings out from the iron, not back through it.
            kept = 1.0 if finger == "Thumb" else shut
            n = side + finger + joint
            pose.set_turn(n, pose.at[parent][1] @ body.local(body.cal, n)[1])
            facing = pose.at[parent][1] @ body.cal[parent][1].inverted() @ O.STAND.inverted()
            pose.turn(n, facing @ Quaternion(about, math.radians(most * shut)) @ facing.inverted())
            delta = Vector(adjust)
            if delta.length > 0:
                pose.set_turn(n, pose.at[n][1] @ O.turned(delta.normalized(), kept * delta.length))
            if finger == "Thumb" and k == 0 and squeeze < 1:
                # Held back behind the palm while it's open, so the bar comes in past it.
                points = pose.at[side + finger + joints[2]][0] - pose.at[n][0]
                pose.turn(n, O.turned(points.cross(-palm).normalized(), 9 * (1 - squeeze)))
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
        'Thumb': [[1.6, -5.0, 16.5], [13.8, 0.0, 0.8], [21.6, 0.4, 0.2]]},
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

# The wheel's rim curves away from the post's line, and his left thumb came out through it.
ON_RIM = {**ON_POST, 'boy-Left': {**ON_POST['boy-Left'],
        'Thumb': [[-0.9, -3.6, 15.6], [25.5, -0.2, 0.9], [19.3, 0.4, 0.4]]}}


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
    return dict(length=1.5, **{"from": [("Idle", None, 1.0)]}, limbs=pull_limbs, say={
        "y": [(0, stood), (.10, stood - .018), (.27, .700), (.42, .655), (.60, .632), (.77, .650), (HOLD_AT, .650), (1.08, .668), (1.29, .738), (1.5, stood)],
        "x": [(0, 0), (.12, -.022), (.28, .004), (.55, -.006), (.80, -.020), (1.22, -.026), (1.5, 0)],
        "z": [(0, 0), (.08, .016), (.28, .226), (.34, .232), (.42, .200), (.50, .135), (.60, .005), (.70, -.095), (.80, -.128), (HOLD_AT, -.128), (1.08, -.114), (1.27, -.050), (1.5, 0)],
        "tip": [(0, 0), (.28, 17), (.42, 14), (.60, -9), (.74, -18), (HOLD_AT, -18), (1.10, -11), (1.5, 0)],
        "bend": [(0, 0), (.10, 5), (.30, 25), (.44, 22), (.60, 4), (.72, -7), (HOLD_AT, -5), (1.08, 5), (1.5, 0)],
        "twist": [(0, 0), (.22, -3), (.48, -4), (.72, -7), (1.12, -4), (1.5, 0)],
        "lean": [(0, 0), (.25, 3), (.6, -3), (1.0, -1), (1.5, 0)],
        # Eyes to the bar first, then a scowl of effort, then up to see what it did.
        "nod": [(0, 2), (.14, 24), (.32, 15), (.52, 20), (.74, 2), (HOLD_AT, 6), (1.02, 10), (1.24, -5), (1.5, 2)],
        "tilt": [(0, 0), (.3, -3), (.6, 6), (1.0, 2), (1.5, 0)],
        "look": [(0, 0), (.16, 4), (.5, -4), (.9, -7), (1.5, 0)],
        "shrug": [(0, 0), (.28, 5), (.5, 9), (.76, -3), (1.5, 0)]})


def pull_limbs(body, pose, t, missed, tugged=False, grasp=0.0, heels=0.0):
    """`tugged`: it won't come, so they stay where they are and hold on to it."""
    reach = {side: bar_hand(body, t, side, way, tugged) for side, way in (("Left", 1), ("Right", -1))}
    protract = O.curve([(0, 0), (.28, 22), (.46, 23), (.76, 4 if not tugged else 14), (1.5, 0)], t)
    hang(body, pose, {side: wrist_for(body, side, *reach[side]) for side in reach}, protract,
         ramp(t, .12, .30) * (1 - ramp(t, 1.30 if tugged else 1.02, 1.66 if tugged else 1.34)))
    # In on the left foot; the right goes up on its ball and comes down again as the weight falls back.
    if tugged:
        # The left boot goes up against the plinth, toes up, and the right comes in after it.
        step, back, near = ramp(t, .02, .27), ramp(t, 1.42, 1.72), ramp(t, .12, .32) - ramp(t, 1.58, 1.84)
        dug = ramp(t, .24, .46) * (1 - ramp(t, 1.24, 1.44))
        missed["LeftFoot"] = place_foot(pose, body, "Left", 1, Vector((.03, 0, .185)) * (step - back),
                                        heel=10 * math.sin(math.pi * step) - 17 * dug,
                                        lift=.05 * math.sin(math.pi * step) + .035 * math.sin(math.pi * back), out=16)
        missed["RightFoot"] = place_foot(pose, body, "Right", -1, Vector((-.03, 0, .150)) * near,
                                         heel=8 * math.sin(math.pi * near) - 8 * dug,
                                         lift=.03 * math.sin(math.pi * max(0, min(1, near))), out=20)
    else:
        step, back = ramp(t, .02, .27), ramp(t, 1.13, 1.42)
        high = .045 * math.sin(math.pi * step) + .035 * math.sin(math.pi * back)
        heel = 12 * math.sin(math.pi * step) + 3 * math.sin(math.pi * back) \
            - 9 * ramp(t, .44, .66) * (1 - ramp(t, 1.02, 1.28))
        missed["LeftFoot"] = place_foot(pose, body, "Left", 1, Vector((-.012, 0, .185)) * (step - back),
                                        heel=heel - 12 * heels, lift=high)
        missed["RightFoot"] = place_foot(pose, body, "Right", -1, Vector(),
                                         heel=30 * ramp(t, .08, .27) * (1 - ramp(t, .33, .52)))
    for side, way in (("Left", 1), ("Right", -1)):
        lag = .017 if side == "Left" else 0.0
        hold = ramp(t, lag, (.30 if tugged else .26) + lag) * (1 - (ramp(t, 1.47 + lag, 1.89) if tugged else ramp(t, 1.20 + lag, 1.47)))
        pole = Vector((way * O.curve([(0, .5), (.3, .75), (.77, .55), (1.4, .5)], t), -1,
                       O.curve([(0, -.6), (.3, -.1), (.77, -.8), (1.4, -.6)], t)))
        missed[side + "Hand"] = grip(body, pose, side, way, t, *reach[side], pole, hold,
                                     (.20 + lag, .35 + lag), (1.27 + lag, 1.39 + lag) if tugged else (.925 + lag, 1.045 + lag), protract, ON_BAR,
                                     grasp if side == "Right" else 0.0)


def bar_hand(body, t, side, way, tugged):
    """What one hand is doing about the lever's bar: where, and which way its fingers and palm are."""
    lag = .017 if side == "Left" else 0.0
    bar = bar_at(body, t, tugged) + Vector((way * (.128 if way > 0 else .136), 0, 0))
    # Over the top of the bar on the way in. On the way out, up off it, then back, and only
    # then down.
    far = 1 - ramp(t, .03 + lag, (.29 if tugged else .26) + lag)
    later = .345 if tugged else 0.0
    up = ramp(t - later, .99 + lag, 1.13 + lag)
    away = ramp(t, 1.395 + lag, 1.715 + lag) if tugged else ramp(t, 1.09 + lag, 1.31 + lag)
    bar += Vector((way * (.03 * far + .03 * up), .100 * far + .058 * up, -.26 * far - (.25 if tugged else .16) * away))
    lying = [(0, 0), (.20, 26), (.31, 8), (.52, 0), (.70, 0), (.90, 10), (1.25, 0), (1.40, 18), (1.6, 14)] if tugged else \
        [(0, 0), (.20, 26), (.31, 8), (.5, 6), (.767, 30), (1.0, 32), (1.3, 8)]
    rise = math.radians(O.curve(lying, t))
    return bar, Vector((-way * .10, math.sin(rise), math.cos(rise))), Vector((0, -math.cos(rise), math.sin(rise)))


def hold(body):
    """Round in 96 frames, from the pull's own pose at HOLD_AT: two breaths, a look across at the other
    twin, a boot dug in again and one hand's grip settled."""
    said, length = pull(body)["say"], 3.2
    frames = [k / 30 for k in range(97)]
    breath = lambda t, by=0.0: (1 - math.cos(2 * math.pi * (t - by) / 1.6)) / 2
    glance = [(0, 0), (.50, 0), (.72, 1), (1.12, 1), (1.36, 0), (3.2, 0)]
    # Slipping a little, then hauled back down.
    sag = [(0, 0), (1.70, 0), (2.02, 1), (2.22, -.6), (2.6, 0), (3.2, 0)]
    once = lambda t, a, b: math.sin(math.pi * max(0, min(1, (t - a) / (b - a)))) ** 2
    adds = {"y": lambda t: -.020 * breath(t) + .012 * O.curve(sag, t),
            "tip": lambda t: -2.5 * breath(t) + 3 * O.curve(sag, t),
            "bend": lambda t: 4.5 * (breath(t, .10) - breath(0, .10)) + 3 * O.curve(sag, t),
            "x": lambda t: .010 * O.curve(sag, t),
            "look": lambda t: 48 * O.curve(glance, t),
            "nod": lambda t: -7 * O.curve(glance, t) + 4 * breath(t) + 8 * once(t, 1.7, 2.5),
            "tilt": lambda t: 5 * O.curve(glance, t),
            "shrug": lambda t: 5 * (breath(t, .06) - breath(0, .06))}
    return dict(length=length, loops=True, **{"from": [("Idle", None, 1.0)]},
                limbs=lambda b, pose, t, missed: pull_limbs(b, pose, HOLD_AT, missed, False,
                                                            (t - 2.36) / .5 if 2.36 < t < 2.86 else 0.0, once(t, 1.98, 2.30)),
                say={k: [(t, O.curve(v, HOLD_AT) + adds.get(k, lambda _: 0)(t)) for t in frames]
                     for k, v in said.items()})


def tug(body):
    """It ought to come, and it won't: two hauls with the weight thrown back off a braced boot, then no."""
    fit(body)
    stood = body.idle["Hips"][0].y
    # The arms are out straight, so where the hips really go is `hang`'s to say.
    return dict(length=1.9, **{"from": [("Idle", None, 1.0)]},
                limbs=lambda b, pose, t, missed: pull_limbs(b, pose, t, missed, True), say={
        "y": [(0, stood), (.10, stood - .018), (.33, .698), (.52, .650), (.70, .690), (.90, .625), (1.10, .628), (1.28, .680), (1.52, .735), (1.9, stood)],
        "x": [(0, 0), (.12, -.022), (.30, .010), (.52, -.006), (.70, .006), (.90, .004), (1.4, .0), (1.9, 0)],
        "z": [(0, 0), (.08, .016), (.28, .245), (.34, .245), (.52, .100), (.70, .235), (.90, -.03), (1.10, -.02), (1.30, .22), (1.52, .17), (1.9, 0)],
        "tip": [(0, 0), (.28, 11), (.34, 10), (.52, -14), (.70, 5), (.90, -24), (1.10, -22), (1.30, 2), (1.55, 3), (1.9, 0)],
        "bend": [(0, 0), (.10, 5), (.30, 18), (.52, 3), (.70, 14), (.90, -8), (1.10, -6), (1.30, 13), (1.60, 8), (1.9, 0)],
        "twist": [(0, 0), (.22, -3), (.50, -5), (.70, 0), (.88, -6), (1.10, -5), (1.35, 0), (1.9, 0)],
        "lean": [(0, 0), (.50, -3), (.70, 0), (.88, 4), (1.10, 3), (1.35, 0), (1.9, 0)],
        "nod": [(0, 2), (.14, 24), (.32, 18), (.50, 4), (.68, 16), (.90, -4), (1.08, 0), (1.30, 18), (1.55, 9), (1.9, 2)],
        "tilt": [(0, 0), (.50, -5), (.70, 0), (.90, 7), (1.10, 6), (1.35, 0), (1.9, 0)],
        # No.
        "look": [(0, 0), (.16, 4), (.5, -4), (1.20, 0), (1.35, -21), (1.51, 21), (1.66, -14), (1.78, 5), (1.9, 0)],
        "shrug": [(0, 0), (.28, 5), (.50, -5), (.70, 5), (.90, -7), (1.10, -5), (1.36, -7), (1.9, 0)]})


# ------------------------------------------------------------------ the capstan
# How the body stands to push, then what each turn adds to that, by its share of the turn.
SHOVE = {"y": -.065, "z": .290, "x": .0, "tip": 27, "bend": 14, "twist": -5, "lean": 2, "nod": 17, "tilt": 3, "look": 0, "shrug": 3}
EACH = {
    "y": [(0, 0), (.14, -.018), (.42, -.034), (.60, -.044), (.84, .002), (1, 0)],
    "z": [(0, 0), (.12, .030), (.40, .020), (.62, .030), (.86, -.004), (1, 0)],
    "x": [(0, 0), (.25, .026), (.60, .0), (.78, -.024), (1, 0)],
    "tip": [(0, 0), (.16, 5), (.5, 0), (.66, 3), (1, 0)],
    "bend": [(0, 0), (.20, 6), (.46, -3), (.70, 3), (1, 0)],
    "twist": [(0, 0), (.30, 9), (.56, 1), (.84, 6), (1, 0)],
    "lean": [(0, 0), (.3, -4), (.75, 3), (1, 0)],
    "nod": [(0, 0), (.16, 7), (.5, -3), (.75, -5), (1, 0)],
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
        for frame in range(49):
            t = frame / 30
            on = ramp(t, max(0, .02 + LATE[k]), CATCH - .02 + min(LATE[k], .02)) * (1 - ramp(t, LETS_GO + (.10 if k == "y" else LATE[k] * .7), 1.58))
            u = (t - CATCH) / (TURNED - CATCH)
            # A breath out as the pawl takes it.
            rest = {"y": -.006, "bend": 1.5, "nod": -3}.get(k, 0) * math.sin(math.pi * max(0, min(1, (t - TURNED) / (LETS_GO - TURNED)))) ** 2
            keys.append((t, SHOVE[k] * on + (O.curve(EACH[k], u) if 0 <= u <= 1 else 0) + rest + (stood if k == "y" else 0) + (2 * (1 - on) if k == "nod" else 0)))
        said[k] = keys
    return dict(length=1.6, **{"from": [("Idle", None, 1.0)]}, limbs=heave_limbs, say=said)


def heave_limbs(body, pose, t, missed):
    middle = Vector((OUT, 0, POST))
    gone = turned_by(t)
    share = (t - CATCH) / (TURNED - CATCH)
    step, back = ramp(t, .02, .30), ramp(t, LETS_GO, 1.45)
    reach = {}
    for side, way in (("Left", 1), ("Right", -1)):
        lag = .017 if side == "Left" else 0.0
        far = 1 - ramp(t, .07 + lag, .29 + lag)
        off = ramp(t, LETS_GO + .185 + lag, 1.49 + lag)
        height = (.870 if side == "Left" else .790) - body.boot
        bar = Vector((way * (.055 * far + .07 * off), height + .02 * far - .05 * off, POST - .06 * far - .07 * off))
        reach[side] = bar, Vector((-way * .22, .06 if side == "Left" else 0, 1)), Vector((-way, 0, -.22))
    hang(body, pose, {side: wrist_for(body, side, *reach[side]) for side in reach}, 14,
         ramp(t, .12, .33) * (1 - ramp(t, LETS_GO + .06, LETS_GO + .38)))
    for side, way, a, b in (("Left", 1, .39, .88), ("Right", -1, .04, .55)):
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
            heel = O.curve([(0, 0), (.18, 0), (.36, 30), (.48, 30), (.68, 8), (.81, -9), (.94, 0), (1, 0)], on)
            lift += .045 * math.sin(math.pi * step) + .035 * math.sin(math.pi * back)
            heel += 12 * math.sin(math.pi * step) + 12 * math.sin(math.pi * back)
        else:
            heel = O.curve([(0, 16), (.11, 29), (.23, 24), (.39, 4), (.51, -9), (.63, 0), (.74, 0), (1, 16)], on)
            heel *= ramp(t, .08, .32) * (1 - ramp(t, LETS_GO + .08, 1.50))
        missed[side + "Foot"] = place_foot(pose, body, side, way, out, yaw=ahead, heel=heel, lift=lift, about=middle, soft=True)
        lag = .017 if side == "Left" else 0.0
        hold = ramp(t, lag, .27 + lag) * (1 - ramp(t, LETS_GO + .21 + lag, 1.58 + lag))
        missed[side + "Hand"] = grip(body, pose, side, way, t, *reach[side], Vector((way * .85, -1, -.25)), hold,
                                     (.18 + lag, .33 + lag), (LETS_GO + .03 + lag, LETS_GO + .13 + lag), 14, ON_POST)


def slip(body):
    fit(body)
    stood = body.idle["Hips"][0].y
    on = lambda v: SHOVE[v] + (stood if v == "y" else 0)
    return dict(length=1.8, **{"from": [("Idle", None, 1.0)]}, limbs=slip_limbs, say={
        "y": [(0, stood), (.30, on("y")), (.42, on("y") - .012), (.56, on("y") - .040), (.84, on("y") - .034), (1.02, on("y") - .036), (1.38, on("y") - .010), (1.80, stood)],
        "z": [(0, 0), (.33, .300), (.44, .322), (.56, .300), (.84, .303), (1.04, .250), (1.36, .170), (1.80, 0)],
        "x": [(0, 0), (.44, .012), (.60, .02), (.84, .016), (1.1, .0), (1.80, 0)],
        "tip": [(0, 0), (.30, 27), (.46, 31), (.60, 29), (.84, 30), (1.04, 19), (1.36, 11), (1.80, 0)],
        "bend": [(0, 0), (.32, 14), (.50, 19), (.62, 16), (.84, 17), (1.06, 24), (1.36, 17), (1.80, 0)],
        "twist": [(0, 0), (.30, -5), (.50, 3), (.62, -3), (.84, -2), (1.1, 2), (1.80, 0)],
        "lean": [(0, 0), (.32, 2), (.56, -5), (.84, -4), (1.1, 0), (1.80, 0)],
        "nod": [(0, 2), (.12, 20), (.30, 17), (.52, 28), (.84, 26), (1.02, 28), (1.16, 6), (1.44, 4), (1.80, 2)],
        "tilt": [(0, 0), (.5, -6), (.84, -4), (1.1, 4), (1.4, 4), (1.80, 0)],
        # Over the shoulder, to where the other twin ought to be.
        "look": [(0, 0), (.98, 0), (1.18, 52), (1.46, 52), (1.80, 0)],
        "shrug": [(0, 0), (.32, 3), (.50, 9), (.84, 8), (1.06, -9), (1.36, -7), (1.80, 0)]})


def slip_limbs(body, pose, t, missed):
    step, back = ramp(t, .02, .30), ramp(t, 1.46, 1.76)
    # The back boot skids on its ball, a little at a time, and is brought in again at the end.
    skid = .090 * ramp(t, .44, .58)
    home = ramp(t, 1.22, 1.46)
    gone = math.radians(steps(SLIP_GIVES, t))
    reach = {}
    for side, way in (("Left", 1), ("Right", -1)):
        lag = .017 if side == "Left" else 0.0
        far, off = 1 - ramp(t, .07 + lag, .29 + lag), ramp(t, 1.365 + lag, 1.55 + lag)
        height = (.870 if side == "Left" else .790) - body.boot
        bar = Vector((way * (.055 * far + .07 * off) + OUT * (1 - math.cos(gone)), height + .02 * far - .05 * off,
                      POST + OUT * math.sin(gone) - .06 * far - .07 * off))
        reach[side] = bar, Vector((-way * .22, .06 if side == "Left" else 0, 1)), Vector((-way, 0, -.22))
    hang(body, pose, {side: wrist_for(body, side, *reach[side]) for side in reach}, 14,
         ramp(t, .08, .33) * (1 - ramp(t, 1.24, 1.58)))
    missed["LeftFoot"] = place_foot(pose, body, "Left", 1, Vector((-.008, 0, .20)) * (step - back),
                                    heel=12 * math.sin(math.pi * step) + 12 * math.sin(math.pi * back),
                                    lift=.045 * math.sin(math.pi * step) + .035 * math.sin(math.pi * back))
    missed["RightFoot"] = place_foot(pose, body, "Right", -1, Vector((-.01, 0, -skid * (1 - home))),
                                     heel=(18 * ramp(t, .08, .32) + 14 * ramp(t, .44, .54)) * (1 - ramp(t, 1.28, 1.56)),
                                     lift=.03 * math.sin(math.pi * home), soft=True)
    for side, way in (("Left", 1), ("Right", -1)):
        lag = .017 if side == "Left" else 0.0
        hold = ramp(t, lag, .31 + lag) * (1 - ramp(t, 1.42 + lag, 1.75 + lag))
        missed[side + "Hand"] = grip(body, pose, side, way, t, *reach[side], Vector((way * .85, -1, -.25)), hold,
                                     (.18 + lag, .33 + lag), (1.20 + lag, 1.31 + lag), 14, ON_POST)


# ---------------------------------------------------------------- a valve wheel
def wheel(body):
    fit(body)
    stood = body.idle["Hips"][0].y
    # Loaded over the left leg, then dropped on to the right as that hand hauls down: twice. The hips go
    # three or four frames before the hands.
    return dict(length=2.25, **{"from": [("Idle", None, 1.0)]}, limbs=wheel_limbs, say={
        "y": [(0, stood), (.22, stood - .020), (.52, stood - .100), (.74, stood - .085), (.98, stood - .028), (1.36, stood - .108), (1.62, stood - .088), (1.84, stood - .062), (2.25, stood)],
        "x": [(0, 0), (.20, .042), (.52, -.080), (.72, -.070), (1.00, .042), (1.36, -.088), (1.62, -.052), (1.86, -.036), (2.25, 0)],
        "z": [(0, 0), (.26, .080), (.58, .050), (.94, .085), (1.38, .045), (1.70, .040), (2.25, 0)],
        "tip": [(0, 0), (.26, 9), (.58, 4), (.94, 9), (1.40, 3), (1.74, 4), (2.25, 0)],
        "bend": [(0, 0), (.26, 7), (.56, 15), (.94, 7), (1.38, 16), (1.74, 7), (2.25, 0)],
        "twist": [(0, 0), (.24, 9), (.62, -14), (1.00, 9), (1.48, -15), (1.84, -9), (2.25, 0)],
        "lean": [(0, 0), (.24, -6), (.60, 14), (.78, 11), (1.02, -6), (1.46, 15), (1.84, 11), (2.25, 0)],
        "roll": [(0, 0), (.24, -2), (.56, 5), (.78, 4), (1.02, -2), (1.42, 5), (1.84, 4), (2.25, 0)],
        "nod": [(0, 2), (.12, 14), (.30, 8), (.56, 20), (.86, 8), (1.10, 6), (1.40, 22), (1.74, 4), (1.96, -8), (2.25, 2)],
        "tilt": [(0, 0), (.3, 3), (.62, -6), (1.0, 2), (1.44, -8), (2.25, 0)],
        "look": [(0, 0), (.14, 6), (.62, -8), (.76, 12), (1.0, -12), (1.4, -4), (2.25, 0)],
        "shrug": [(0, 0), (.28, 4), (.6, 8), (.9, 2), (1.4, 9), (1.8, 0), (2.25, 0)]})


def wheel_limbs(body, pose, t, missed, locked=False):
    end = 1.18 if locked else WHEEL_LANDS
    step, back = ramp(t, .02, .27), ramp(t, end + .14, end + .42)
    missed["LeftFoot"] = place_foot(pose, body, "Left", 1, Vector((.05, 0, .10)) * (step - back),
                                    heel=10 * math.sin(math.pi * step) + 10 * math.sin(math.pi * back),
                                    lift=.035 * (math.sin(math.pi * step) + math.sin(math.pi * back)))
    missed["RightFoot"] = place_foot(pose, body, "Right", -1, Vector())
    gone = steps(WHEEL_GIVES, t) if locked else O.curve(WHEEL, t)
    middle = Vector((0, HUB - body.boot, RIM))
    for side, way in (("Left", 1), ("Right", -1)):
        lag = .017 if side == "Left" else 0.0
        # The left goes back for more first, then the right.
        leaves, lands = (.66, .90) if side == "Left" else (.92, 1.14)
        round_, open_, off = AT[side] + gone, (end + .04 + lag, end + .15 + lag), 0.0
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
        far, away = 1 - ramp(t, .07 + lag, .27 + lag), ramp(t, end + .22 + lag, end + .42 + lag)
        a = math.radians(round_)
        outward = Vector((-math.sin(a), math.cos(a), 0))
        # Clear of the rim: out from it, and back towards themselves.
        bar = middle + outward * (WIDE + .09 * far + .055 * off + .07 * away) \
            + Vector((0, 0, -.18 * far - .075 * off - .24 * away))
        # The hand turns about the rim until it is in line with the arm.
        line = bar - pose.at[side + "UpperArm"][0]
        in_line = max(-.3, min(1.1, .85 * math.atan2(line.dot(outward), line.z)))
        along = AHEAD * math.cos(in_line) + outward * math.sin(in_line)
        palm = AHEAD * math.sin(in_line) - outward * math.cos(in_line)
        pole = Vector((way * 1.0, -.9, -.35))
        hold = ramp(t, lag, .25 + lag) * (1 - ramp(t, end + .29 + lag, end + .52))
        missed[side + "Hand"] = grip(body, pose, side, way, t, bar, along, palm, pole, hold, closes, open_, 12, ON_RIM)


def tug_wheel(body):
    """The weight is hung on the hand that would haul it down, the right one, then thrown on it again."""
    fit(body)
    stood = body.idle["Hips"][0].y
    return dict(length=1.75, **{"from": [("Idle", None, 1.0)]},
                limbs=lambda b, pose, t, missed: wheel_limbs(b, pose, t, missed, True), say={
        "y": [(0, stood), (.24, stood - .020), (.44, stood - .088), (.66, stood - .018), (.84, stood - .108), (1.04, stood - .098), (1.26, stood - .03), (1.75, stood)],
        "x": [(0, 0), (.22, .035), (.44, -.055), (.66, .022), (.84, -.078), (1.04, -.068), (1.75, 0)],
        "z": [(0, 0), (.24, .085), (.46, .020), (.66, .085), (.86, .022), (1.04, .028), (1.28, .05), (1.75, 0)],
        "tip": [(0, 0), (.24, 9), (.46, -1), (.66, 9), (.86, -5), (1.04, -4), (1.28, 4), (1.75, 0)],
        "bend": [(0, 0), (.24, 7), (.46, 12), (.66, 7), (.86, 13), (1.04, 11), (1.26, 3), (1.75, 0)],
        "twist": [(0, 0), (.24, 7), (.46, -9), (.66, 5), (.86, -14), (1.04, -12), (1.75, 0)],
        "lean": [(0, 0), (.24, -4), (.46, 10), (.66, -3), (.86, 14), (1.04, 12), (1.75, 0)],
        "roll": [(0, 0), (.24, -2), (.46, 4), (.66, -1), (.86, 5), (1.04, 4), (1.75, 0)],
        # Then up at the pawl.
        "nod": [(0, 2), (.12, 14), (.30, 8), (.46, 18), (.66, 6), (.86, 22), (1.04, 16), (1.26, -22), (1.48, -22), (1.75, 2)],
        "tilt": [(0, 0), (.46, -5), (.66, 0), (.86, -8), (1.26, 4), (1.75, 0)],
        "look": [(0, 0), (.46, -6), (.86, -8), (1.26, -4), (1.75, 0)],
        "shrug": [(0, 0), (.28, 4), (.46, 9), (.66, 3), (.86, 11), (1.16, -4), (1.75, 0)]})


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
