"""The kid wants to be through before the heavy gate can fall again (#1180).

blender -b --factory-startup --python tools/anim/lift_clips_new.py -- MODEL POSES OUT
POSES has Cal:0 and Idle:0, as for opening_clips.py. Import like reef_build.py.
Eyes go first. Both soles stay planted in their idle stagger. The child folds,
catches the bar (frames 15/16), dips again to get under it, then drives with
the legs and follows the counterweight up. Fingers peel off from frame 47
and the bar clears both palms at 48. The head follows it up, then peers ahead.
A second version of lift_clips.py, to compare: more strain, and the arms drop elbow first.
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

UP, LEFT, AHEAD = O.UP, O.LEFT, O.AHEAD
SOURCE = O.solve
# When the bar has left both palms, and when each part of the arm starts down and for how long.
LET_GO = 1.68
DOWN = ((1.64, .36), (1.74, .48), (1.70, .46))
G.ROUND = 0.017
G.EASY = (2, 5, 7)
# Small rotations in the imported finger bones' local frames, in degrees.
# Seat the pads on this thicker handle using the measured skinned vertices
# (motion.py film). Keep the thumb on the opposite side of the bar.
SEAT = {'boy-Left': {'Index': [[0.8, -2.8, -1.1], [7.4, -0.7, -0.8], [1.5, -0.2, -0.0]],
              'Middle': [[20.1, -11.0, -1.1], [1.5, -2.5, -2.9], [-5.2, -0.5, -0.6]],
              'Ring': [[2.6, 4.5, 1.9], [6.0, 1.0, 0.8], [1.9, -0.3, 0.5]],
              'Little': [[2.5, 5.6, 3.7], [6.1, 1.6, 2.5], [2.8, 0.9, 1.0]]},
 'boy-Right': {'Index': [[3.3, 6.2, 5.9], [8.7, 1.9, 2.1], [-1.0, -0.2, -0.0]],
               'Middle': [[21.6, 23.5, 8.5], [1.8, -1.0, 9.6], [-7.8, -0.6, 1.5]],
               'Ring': [[2.1, -3.3, 0.0], [6.2, -0.7, -0.1], [2.8, -0.4, -0.0]],
               'Little': [[3.7, 2.2, 2.4], [4.0, 3.9, 0.9], [1.6, 0.2, 0.9]]},
 'girl-Left': {'Index': [[14.0, 0.4, 3.8], [4.2, -0.1, 1.2], [-14.3, -1.5, -0.4]],
               'Middle': [[-0.2, -2.4, 2.1], [10.5, 0.7, 1.3], [-1.6, 1.3, -0.1]],
               'Ring': [[2.3, -4.2, -0.5], [9.2, -3.7, -0.3], [2.0, -0.1, -0.5]],
               'Little': [[17.0, -5.1, 3.5], [-18.3, 8.5, -1.8], [7.4, 2.4, 1.3]]},
 'girl-Right': {'Index': [[25.6, 24.0, -5.2], [-9.4, -4.2, 7.1], [-8.1, -0.6, 2.5]],
                'Middle': [[18.0, 13.0, -1.0], [-1.6, -2.5, 0.9], [-1.6, -2.4, -0.3]],
                'Ring': [[15.8, 7.6, 0.7], [-16.4, -2.1, -0.7], [3.3, -1.1, 0.5]],
                'Little': [[13.5, 2.3, -1.1], [-15.9, -3.9, -0.5], [3.6, -3.4, -0.6]]}}


def shape(body):
    rig = next(o for o in bpy.context.scene.objects if o.type == "ARMATURE")
    bpy.context.view_layer.update()
    body.holds = {}
    for side in ("Left", "Right"):
        hand = G.Hand(rig, side)
        body.holds[side] = ((hand.place.translation - hand.middle).dot(hand.palm), hand.shapes()[0])
    return dict(length=2.4, **{"from": [("Idle", None, 1.0)]}, say={
        "y": [(0, body.idle["Hips"][0].y), (.11, .757), (.47, .483), (.57, .486),
              (.74, .429), (.85, .431), (1.0, .470), (1.17, .535), (1.27, .612), (1.45, .728), (1.6, .752),
              (1.76, .738), (1.95, .716), (2.2, .757), (2.4, body.idle["Hips"][0].y)],
        "x": [(0, 0), (.19, .02), (.53, .009), (.75, -.022), (1.23, .013), (1.63, .031), (2.4, 0)],
        "z": [(0, 0), (.18, .015), (.53, -.032), (.74, -.048), (1, -.005),
              (1.37, .072), (1.61, .105), (1.88, .017), (2.4, 0)],
        "tip": [(0, 0), (.49, 24), (.75, 21), (1.33, 4), (1.74, 0), (2.1, 4), (2.4, 0)],
        "bend": [(0, 0), (.36, 12), (.54, 10), (.78, 8), (1.12, 4), (1.31, 4), (1.52, 1), (1.6, -1), (1.79, -8), (1.98, 5), (2.4, 0)],
        "twist": [(0, 0), (.29, 7), (.6, -1), (.79, 2), (1.41, -3), (2.04, 4), (2.4, 0)],
        "nod": [(0, 2), (.24, 34), (.55, 26), (.84, 12), (1.22, 5), (1.5, -2), (1.74, -34), (1.92, -24), (2.24, 0), (2.4, 3)],
        "tilt": [(0, 0), (.49, 5), (1.34, -4), (1.82, -7), (2.4, 0)],
        "look": [(0, 0), (.22, -8), (.78, 2), (1.43, -2), (2.17, 4), (2.4, 0)],
        "shrug": [(0, 0), (.39, 5), (.64, 0), (.83, -7), (1.47, 19), (1.66, 24), (2.1, -3), (2.4, 0)]})


def lift(t):
    return .48 + .90 * O.ease((t - .80) / .90) + 1.65 * O.ease((t - 1.60) / .50)


def arms(body, pose, t, side, way):
    lag = .041 if side == "Left" else 0.
    now = t
    t = min(t, LET_GO)
    # One hand comes down after the other.
    late = .05 if side == "Left" else 0.
    hold = O.ease((t - .08 - lag) / .39)
    if hold == 0:
        return 0.
    upper, fore, hand = [side + bone for bone in ("UpperArm", "LowerArm", "Hand")]
    old = {n: body.local(pose.at, n)[1] for n in pose.below(upper)}
    distance, shape = body.holds[side]
    # The palms roll round the bar. Follow through into the space it vacates.
    angle = O.curve([(0, -42), (.51, -12), (.77, 0), (1.07, 21), (1.4, 37),
                     (1.61, 42), (1.75, 44), (1.97, 13), (2.22, -32)], t)
    along = O.turned(LEFT, -angle) @ AHEAD
    palm = O.turned(LEFT, -angle) @ UP
    turn = O.hand_turn(body, side, along, palm)
    width = .172 if way > 0 else .182
    up = lift(min(t, 1.60)) - body.boot
    out = .36
    if t < .49 + lag:
        v = 1 - O.ease((t - .17 - lag) / .32)
        up += O.curve([(0, .16), (.18, .12), (.39, -.027), (.49, 0)], t - lag)
        out -= .19 * v
        width += .065 * v
    elif t > 1.60:
        up -= .03 * O.ease((t - 1.6) / .1)
        out -= .045 * O.ease((t - 1.6) / .1)
    # The exporter's tiny per-track turns affect the reach when fully extended.
    out += .0025 * O.ease((t - 1.21) / .39)
    up += .0010 - .0035 * O.ease((t - .89) / .70)
    bar = Vector((way * width, up, out))
    wrist = bar - along * (body.offset[side + "MiddleProximal"].length + G.ALONG) - palm * distance
    pole = Vector((way * O.curve([(0, 1.1), (.55, .42), (1.14, .01), (1.67, .3)], t),
                   -1, O.curve([(0, -1.3), (.47, -1.3), (1.20, -.38), (1.56, .25)], t)))
    pose.turn(side + "Shoulder", O.turned(UP, -way * 21 * hold))
    axis, _ = R.bent_limb(pose, body, upper, fore, hand, wrist, pole, AHEAD, .985)
    straight = pose.at[fore][1] @ body.cal[fore][1].inverted() @ body.cal[hand][1]
    roll = R.twist_about(turn @ straight.inverted(), axis)
    pose.turn(fore, Quaternion(axis, roll * .83))
    pose.set_turn(hand, turn)
    wrist_bend = math.degrees(axis.angle(along))
    miss = (pose.at[hand][0] - wrist).length
    if .43 <= t <= 1.71 and (miss > .003 or wrist_bend > 64 or int(t*30)%5==0):
        print("WRIST", side, round(t, 3), round(miss * 1000), round(wrist_bend), round(math.degrees(roll)))
    # Each phalanx takes its own rotation, fitted to the skin by ring_grip.
    for i, finger in enumerate(("Index", "Middle", "Ring", "Little", "Thumb")):
        joints = G.H.THUMB if finger == "Thumb" else G.H.JOINTS
        squeeze = O.ease((t - .465 - lag - .023 * i) / .169) * (1 - O.ease((now - 1.53 - .012 * i) / .16))
        parent = hand
        corrections = SEAT[body.who + "-" + side].get(finger, [(0, 0, 0)] * 3)
        if finger == "Thumb":
            squeeze = O.ease((t - .26 - lag) / .29) * (1 - O.ease((now - 1.52) / .15))
        # Before and after, a loose hand is still a little curled, the small fingers most.
        rest = (.3 + .045 * i) * O.ease((t - .2 - lag) / .2)
        seat = squeeze
        squeeze = max(squeeze, rest if finger != "Thumb" else .3 * rest)
        for joint, bend, adjust in zip(joints, shape[finger], corrections):
            n = side + finger + joint
            # At ease the fingers hang as they do standing, never flat.
            shown = max(squeeze, O.ease((t - .16 - lag) / .2) * (1 - O.ease((now - 1.56) / .3)))
            loose = body.local(body.idle, n)[1].slerp(body.local(body.cal, n)[1], shown)
            pose.set_turn(n, pose.at[parent][1] @ loose)
            facing = pose.at[parent][1] @ body.cal[parent][1].inverted() @ O.STAND.inverted()
            pose.turn(n, facing @ Quaternion().slerp(bend, squeeze) @ facing.inverted())
            delta = Vector(adjust)
            if delta.length > 0:
                pose.set_turn(n, pose.at[n][1] @ O.turned(delta.normalized(), seat * delta.length))
            # Lead with the open thumb so the late hand clears the rod.
            if n == "LeftThumbMetacarpal" and body.who == "boy":
                fan = O.ease((t - .32) / .14) * (1 - O.ease((t - .485) / .085))
                axis = Vector((-8, -11, 22))
                pose.set_turn(n, pose.at[n][1] @ O.turned(axis.normalized(), fan * axis.length))
            parent = n
    # Afterwards the weight of the arm takes it down: elbow first, then the forearm, then the
    # hand, each joint going straight from where it let go to how it hangs.
    for n in body.order:
        if n not in old:
            continue
        begins, takes = DOWN[0] if n == upper else DOWN[1] if n == fore else DOWN[2]
        still = hold * (1 - O.ease((now - begins - late) / takes))
        if still < 1:
            turn = old[n].slerp(body.local(pose.at, n)[1], still)
            pose.set_turn(n, pose.at[body.parent[n]][1] @ turn)
    # With the load gone the elbow folds, so the hands drop past the chest, not out in front.
    fold = 46 * O.ease((now - 1.64 - late) / .19) * (1 - O.ease((now - 1.86 - late) / .36))
    if fold > 0:
        hinge = (pose.at[fore][0] - pose.at[upper][0]).cross(pose.at[hand][0] - pose.at[fore][0])
        pose.turn(fore, O.turned(hinge.normalized(), fold))
    return miss if .53 <= now <= 1.60 else 0.


def solve(body, spec, t):
    pose, missed = SOURCE(body, spec, t)
    for side, way in (("Left", 1), ("Right", -1)):
        foot = side + "Foot"
        at, turn = body.idle[foot]
        other = body.idle[("Right" if side == "Left" else "Left") + foot[len(side):]][0]
        ball, flat = body.idle[side + "Toes"]
        if at.z < other.z:
            # The back heel comes up over its ball as they push, and down as they let go.
            peel = O.turned(LEFT, 15 * O.ease((t - 1.12) / .3) * (1 - O.ease((t - 1.62) / .3)))
            at, turn = ball + peel @ (at - ball), peel @ turn
        missed[foot] = pose.limb(side + "UpperLeg", side + "LowerLeg", foot, at,
                                  Vector((way * .35, 0, 1)))
        pose.set_turn(foot, turn)
        pose.set_turn(side + "Toes", flat)
        missed[side + "Hand"] = arms(body, pose, t, side, way)
    blend = O.ease(t / .17) * (1 - O.ease((t - 2.21) / .19))
    if blend < 1:
        for n in body.order:
            q = body.local(body.idle, n)[1].slerp(body.local(pose.at, n)[1], blend)
            pose.set_turn(n, pose.at[body.parent[n]][1] @ q if body.parent[n] else q)
    return pose, missed


if __name__ == "__main__":
    model, poses, output = map(os.path.abspath, sys.argv[sys.argv.index("--") + 1:])
    os.makedirs(output, exist_ok=True)
    with open(poses, encoding="utf-8") as handle:
        body = O.Body(json.load(handle))
    body.who = "boy" if "twin_boy" in model else "girl"
    body.idle = body.clips["Idle"][0]
    body.boot = .041 - min(body.idle[s + "Toes"][0].y for s in ("Left", "Right"))
    O.solve = solve
    O.CLIPS["Lift_Shutter"] = shape
    O.make("Lift_Shutter", body, model, output, False)
