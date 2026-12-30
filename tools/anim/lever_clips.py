"""Two hands on the Great Mooring's machines (#1180): its levers and its capstan.

blender -b --factory-startup --python tools/anim/lever_clips.py -- MODEL POSES OUT [CLIP ...]
POSES has Cal:0 and Idle:0, as for opening_clips.py. Import like reef_build.py.

Pull_Lever     "This is heavier than me, so I'll use all of me." The eyes find the bar, the left foot
               steps in, both hands go over the top of it, the hips drop back and take the arms with
               them, and only then do the elbows bend. It lands, they let go and step back out.
Heave_Capstan  "Come on, round you go." Steps in behind the post, both hands on it, shoulders down. Then
               two driving steps carry it a sixth of a turn. The game goes back to CATCH for each
               further turn, so the pose there and the one at TURNED are the same.

The props are said here and in scripts/great_mooring/hands_on.gd: change both. The game carries the
body round with the capstan, so in that clip the hands stay where they are and the ground goes by.
The grip is the shutter's (lift_clips.py), fitted to a bar 17 mm in radius.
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
# The lever: how far ahead its pivot is, how high, how long it is to the bar, how far it leans.
STAND, PIVOT, ARM, SWING = .50, .42, .52, .50
BAR_GOES, BAR_LANDS = .30, .767
# The capstan: how far ahead the post is, how far out it is from the middle, a turn.
POST, OUT, TURN = .56, .92, 60.0
CATCH, TURNED, LETS_GO = 10 / 30, 1.0, 34 / 30


def bar_angle(t):
    """The lever's lean, in radians: away, then towards you, with a knock as it lands."""
    u = max(0.0, min(1.0, (t - BAR_GOES) / (BAR_LANDS - BAR_GOES)))
    knock = max(0.0, min(1.0, (t - BAR_LANDS) / .10))
    return SWING * (2 * O.ease(u ** 1.25) - 1) - .045 * math.sin(math.pi * knock)


def bar_at(body, t):
    a = bar_angle(t)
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


def grip(body, pose, side, way, t, bar, along, palm, pole, hold, closes, opens, protract):
    """One hand round a bar at `bar`: the wrist goes where the palm meets it, then the fingers shut one
    after another between `closes` and open between `opens`."""
    if hold <= 0:
        return 0.0
    upper, fore, hand = [side + bone for bone in ("UpperArm", "LowerArm", "Hand")]
    old = {n: body.local(pose.at, n)[1] for n in pose.below(upper)}
    distance, shape = body.holds[side]
    along, palm = along.normalized(), palm.normalized()
    turn = O.hand_turn(body, side, along, palm)
    pose.turn(side + "Shoulder", O.turned(UP, -way * protract * hold))
    wrist = bar - along * (body.offset[side + "MiddleProximal"].length + G.ALONG) - palm * distance
    # An arm on its way never quite straightens: the elbow would snap as it bent again.
    top = pose.at[upper][0]
    whole = body.offset[fore].length + body.offset[hand].length
    near, away = whole * .945, (wrist - top).length
    if away > near:
        wrist = top + (wrist - top) * ((near + whole * .035 * (1 - math.exp((near - away) / (whole * .035)))) / away)
    axis, _ = R.bent_limb(pose, body, upper, fore, hand, wrist, pole, AHEAD, .985)
    straight = pose.at[fore][1] @ body.cal[fore][1].inverted() @ body.cal[hand][1]
    roll = R.twist_about(turn @ straight.inverted(), axis)
    pose.turn(fore, Quaternion(axis, roll * .83))
    pose.set_turn(hand, turn)
    miss = (pose.at[hand][0] - (bar - along * (body.offset[side + "MiddleProximal"].length + G.ALONG)
                                - palm * distance)).length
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
        corrections = L.SEAT[body.who + "-" + side].get(finger, [(0, 0, 0)] * 3)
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


def fit(body):
    rig = next(o for o in bpy.context.scene.objects if o.type == "ARMATURE")
    bpy.context.view_layer.update()
    body.holds = {}
    for side in ("Left", "Right"):
        hand = G.Hand(rig, side)
        body.holds[side] = ((hand.place.translation - hand.middle).dot(hand.palm), hand.shapes()[0])


# -------------------------------------------------------------------- the lever
def pull(body):
    fit(body)
    stood = body.idle["Hips"][0].y
    return dict(length=1.2, **{"from": [("Idle", None, 1.0)]}, limbs=pull_limbs, say={
        "y": [(0, stood), (.10, stood - .018), (.27, .700), (.42, .655), (.60, .640), (.77, .668), (.86, .662), (1.02, .73), (1.2, stood)],
        "x": [(0, 0), (.12, -.022), (.28, .004), (.55, -.006), (.80, -.020), (1.0, -.026), (1.2, 0)],
        "z": [(0, 0), (.08, .016), (.28, .226), (.34, .232), (.42, .206), (.50, .152), (.60, .040), (.70, -.040), (.80, -.068), (.98, -.045), (1.2, 0)],
        "tip": [(0, 0), (.28, 17), (.42, 15), (.60, -4), (.74, -11), (.88, -6), (1.2, 0)],
        "bend": [(0, 0), (.10, 5), (.30, 25), (.44, 22), (.60, 4), (.72, -9), (.80, -4), (.88, 3), (1.2, 0)],
        "twist": [(0, 0), (.22, -3), (.48, -4), (.72, -1), (.9, 2), (1.2, 0)],
        "lean": [(0, 0), (.25, 3), (.6, -3), (.85, -1), (1.2, 0)],
        # Eyes to the bar first, then a scowl of effort, then up to see what it did.
        "nod": [(0, 2), (.14, 24), (.32, 15), (.52, 20), (.74, 2), (.84, 9), (1.0, -5), (1.2, 2)],
        "tilt": [(0, 0), (.3, -3), (.6, 6), (.88, 2), (1.2, 0)],
        "look": [(0, 0), (.16, 4), (.5, -4), (.8, -7), (1.2, 0)],
        "shrug": [(0, 0), (.28, 5), (.5, 9), (.76, -3), (1.2, 0)]})


def pull_limbs(body, pose, t, missed):
    # In on the left foot; the right goes up on its ball and comes down again as the weight falls back.
    step, back = ramp(t, .02, .27), ramp(t, .87, 1.15)
    out = step - back
    high = .045 * math.sin(math.pi * step) + .035 * math.sin(math.pi * back)
    heel = 12 * math.sin(math.pi * step) + 12 * math.sin(math.pi * back) \
        - 9 * ramp(t, .44, .66) * (1 - ramp(t, .74, .90))
    missed["LeftFoot"] = place_foot(pose, body, "Left", 1, Vector((-.012, 0, .185)) * out,
                                    heel=heel, lift=high)
    missed["RightFoot"] = place_foot(pose, body, "Right", -1, Vector(),
                                     heel=30 * ramp(t, .08, .27) * (1 - ramp(t, .33, .52)))
    for side, way in (("Left", 1), ("Right", -1)):
        lag = .017 if side == "Left" else 0.0
        hold = ramp(t, lag, .25 + lag) * (1 - ramp(t, .87 + lag, 1.17 + lag))
        bar = bar_at(body, t) + Vector((way * (.128 if way > 0 else .136), 0, 0))
        # Over the top of the bar on the way in, and up off it on the way out.
        far = 1 - ramp(t, .06 + lag, .27 + lag)
        off = ramp(t, .855 + lag, 1.05 + lag)
        bar += Vector((way * (.03 * far + .05 * off), .085 * far + .085 * off - .10 * off * off,
                       -.26 * far - .07 * off))
        rise = math.radians(O.curve([(0, -10), (.27, 8), (.5, 6), (.767, 30), (.9, 34), (1.1, 0)], t))
        along = Vector((-way * .10, math.sin(rise), math.cos(rise)))
        palm = Vector((0, -math.cos(rise), math.sin(rise)))
        pole = Vector((way * O.curve([(0, .5), (.3, .75), (.77, .55), (1.2, .5)], t), -1,
                       O.curve([(0, -.6), (.3, -.1), (.77, -.8), (1.2, -.6)], t)))
        missed[side + "Hand"] = grip(body, pose, side, way, t, bar, along, palm, pole, hold,
                                     (.16 + lag, .31 + lag), (.79 + lag, .95 + lag),
                                     O.curve([(0, 0), (.28, 22), (.46, 23), (.76, -10), (1.2, 0)], t))


# ------------------------------------------------------------------ the capstan
# How the body stands to push, then what each turn adds to that, by its share of the turn.
SHOVE = {"y": -.082, "z": .098, "x": .0, "tip": 15, "bend": 17, "twist": -5, "lean": 2, "nod": 17, "tilt": 3, "look": 0, "shrug": 6}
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
    for side, way, a, b in (("Left", 1, .54, .95), ("Right", -1, .05, .60)):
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
            heel = O.curve([(0, 0), (.32, 0), (.54, 24), (.64, 30), (.78, 8), (.88, -9), (1, 0)], on)
            lift += .045 * math.sin(math.pi * step) + .035 * math.sin(math.pi * back)
            heel += 12 * math.sin(math.pi * step) + 12 * math.sin(math.pi * back)
        else:
            heel = O.curve([(0, 16), (.12, 29), (.24, 24), (.40, 4), (.52, -9), (.64, 0), (.74, 0), (1, 16)], on)
            heel *= ramp(t, .08, .32) * (1 - ramp(t, LETS_GO - .02, 1.38))
        missed[side + "Foot"] = place_foot(pose, body, side, way, out, yaw=ahead, heel=heel, lift=lift, about=middle)
        lag = .017 if side == "Left" else 0.0
        hold = ramp(t, lag, .27 + lag) * (1 - ramp(t, LETS_GO + .03 + lag, 1.45 + lag))
        far = 1 - ramp(t, .07 + lag, .29 + lag)
        off = ramp(t, LETS_GO + .035 + lag, 1.36 + lag)
        height = (.955 if side == "Left" else .858) - body.boot
        bar = Vector((way * (.055 * far + .07 * off), height + .02 * far - .05 * off, POST - .06 * far - .07 * off))
        along = Vector((-way * .22, .16 if side == "Left" else .10, 1))
        palm = Vector((-way, 0, -.22))
        pole = Vector((way * .85, -1, -.25))
        missed[side + "Hand"] = grip(body, pose, side, way, t, bar, along, palm, pole, hold,
                                     (.18 + lag, .33 + lag), (LETS_GO - .02 + lag, LETS_GO + .14 + lag), 14)


def solve(body, spec, t):
    pose, missed = SOURCE(body, spec, t)
    spec["limbs"](body, pose, t, missed)
    blend = O.ease(t / .12) * (1 - O.ease((t - spec["length"] + .13) / .13))
    if blend < 1:
        for n in body.order:
            q = body.local(body.idle, n)[1].slerp(body.local(pose.at, n)[1], blend)
            pose.set_turn(n, pose.at[body.parent[n]][1] @ q if body.parent[n] else q)
    return pose, missed


CLIPS = {"Pull_Lever": pull, "Heave_Capstan": heave}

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
