"""The crossing: the twin on the jetty waving a lamp, and the twin in the boat who sees it, and then doesn't.

    blender -b --factory-startup --python tools/anim/cross_clips.py -- MODEL_GLB POSES_JSON WHO OUT_FOLDER [--film] [CLIP ...]

WHO is twin_boy or twin_girl. POSES_JSON has that twin's Cal:0 and Idle:0 (tools/anim/sample_poses.tscn;
see opening_clips.py, whose body, curves and hands these are) and Row_Rest:0, the rower as rowboat.tscn
really shows them with the oars at rest, the RowingRig's hands and feet included; and `marks`, where the
oars' grips and ends, the oarlocks and the braces are, all in the skeleton's own space. Then, for each:

    py tools/character/clip.py add twin_boy Lamp_Wave OUT_FOLDER/Lamp_Wave.glb --kind=meshy_fingers

    Lamp_Wave            the lamp low in the left hand, a dip, up on their toes with it, and big loose
                         waves (3.4 s; 0.9 to 3.4 goes round)
    Lamp_Cheer           they have been seen: a crouch, a spring, the lamp punched up and a
                         smaller bounce after (3.4 s; 0.9 to 3.4 goes round)
    Lamp_Wave_Desperate  from the same start: higher, faster, too far out over the edge, a foot thrown
                         back to stay up, and at it again (3.4 s; 0.9 to 3.4 goes round)
    Row_Relief           hands loosen, shoulders drop, the breath goes out; then the chin comes up (3.0 s)
    Row_Dread            from the end of that: the lift goes, nothing moves, the water, the oars (3.0 s)
    Hold_Tighter         under water, from Swim_Hold: each hand lets go and grips again, then he is hauled
                         in to the chest and the head goes down over him (4.5 s; 2.5 to 4.5 goes round)

Hold_Tighter also needs Swim_Hold, whole, in POSES_JSON. IntoTheGrave hangs the lantern between the two
wrists, so that is where he is, and goes, in this clip: the ring in the pictures is put the same way.

The rower's hips are at the same place all through both, so one follows the other without a slide.
An arm that is up is said from its own shoulder, so it goes with the body: `rise` is how far above level
it points, `round` is the way it points from straight out to the side (0) to straight ahead (90), and
`reach` is how straight it is.
"""

import json
import math
import os
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import opening_clips as O  # noqa: E402

FPS = O.FPS
START, WHOLE = .9, 3.4
AROUND = WHOLE - START
# IntoTheGrave's You/Chest, which the lantern is held off from.
CHEST = (0, .72, .05)
THUMB = ("ThumbMetacarpal", "ThumbProximal", "ThumbDistal")
plain_solve = O.solve


# ---------------------------------------------------------------------- keys
def framed(length, at):
    """A function of the time as one key a frame."""
    return [(f / FPS, at(f / FPS)) for f in range(int(round(length * FPS)) + 1)]


def going_round(keys, start=START, around=AROUND):
    """Keys said from the start of the loop, as a function of the clip's time that comes round."""
    out = {}
    for off in (-around, 0, around):
        for t, v in keys:
            out[round(t + off, 4)] = v
    out = sorted(out.items())
    return lambda t: O.curve(out, (t - start) % around)


def into(first, loop, a=.50, b=START, whole=WHOLE):
    """`first` until `a`, all `loop` from `b`: the clip's end and the loop's start are then one pose at one speed."""
    return framed(whole, lambda t: O.curve(first, t) + (loop(t) - O.curve(first, t)) * O.ease((t - a) / (b - a)))


def ways(*keys):
    """Keyed directions as three lists of keys."""
    return tuple([(t, v[k]) for t, v in keys] for k in range(3))


# ---------------------------------------------------------------------- the body
def ball_foot(body, side, spec, t):
    """A foot that rolls on the ball of itself: the ankle, the heel's lift and how far it is off the ground."""
    ankle, toe = body.cal[side + "Foot"][0], body.cal[side + "Toes"][0]
    get = lambda k: O.curve(spec.get(k, 0), t)
    yaw, heel, up = get("yaw"), get("heel"), get("up")
    back = O.turned(O.LEFT, heel) @ Vector((0, ankle.y - toe.y, -spec["sole"]))
    # The boot's toe bends a little into the boards as the heel comes up.
    ball = Vector((spec["ball"][0] + get("x"), toe.y + .008 * O.ease(heel / 25) + up, spec["ball"][1] + get("z")))
    return ball + O.turned(O.UP, yaw) @ back, yaw, heel, up


def solve(body, spec, t):
    pose, missed = plain_solve(body, spec, t)
    say = {k: O.curve(v, t) for k, v in spec["say"].items()}
    for side, way in (("Left", 1), ("Right", -1)):
        foot = spec.get(side + "Ball")
        if foot:
            where, yaw, heel, up = ball_foot(body, side, foot, t)
            level = O.turned(O.UP, yaw)
            missed[side + "Foot"] = pose.limb(side + "UpperLeg", side + "LowerLeg", side + "Foot", where,
                                              O.turned(O.UP, yaw * .8) @ O.AHEAD)
            pose.set_turn(side + "Foot", O.turned(level @ O.LEFT, heel) @ level @ body.cal[side + "Foot"][1])
            # Flat on the boards until the foot is off them, then they trail.
            pose.set_turn(side + "Toes", O.turned(level @ O.LEFT, heel * min(up / .05, 1) * .8) @ level @ body.cal[side + "Toes"][1])
        if spec.get("braced"):
            rest = body.clips["Row_Rest"][0]
            hip, knee, ankle = (rest[side + n][0] for n in ("UpperLeg", "LowerLeg", "Foot"))
            missed[side + "Foot"] = pose.limb(side + "UpperLeg", side + "LowerLeg", side + "Foot", ankle, knee - (hip + ankle) / 2)
            for n in ("Foot", "Toes"):
                pose.set_turn(side + n, rest[side + n][1])
        if "tuck_" + side[0] in say:
            # A knee drawn up, and the shin left trailing.
            pose.turn(side + "UpperLeg", O.turned(O.LEFT, -say["tuck_" + side[0]]))
            pose.turn(side + "LowerLeg", O.turned(O.LEFT, 1.7 * say["tuck_" + side[0]]))
        arm = spec.get(side + "Arm")
        if arm:
            get = lambda k, other=0.0: O.curve(arm.get(k, other), t)
            chest = O.turned(O.UP, say.get("face", 0) + say.get("twist", 0))
            rise, around = math.radians(get("rise")), math.radians(get("round"))
            along = Vector((way * math.cos(rise) * math.cos(around), math.sin(rise), math.cos(rise) * math.sin(around)))
            joints = [pose.at[side + n][0] for n in ("UpperArm", "LowerArm", "Hand")]
            size = (joints[1] - joints[0]).length + (joints[2] - joints[1]).length
            pole = chest @ Vector([O.curve(k, t) for k in arm["elbow"]])
            missed[side + "Hand"] = pose.limb(side + "UpperArm", side + "LowerArm", side + "Hand",
                                              joints[0] + chest @ along * size * get("reach", .95), pole)
            fingers, palm = (chest @ Vector([O.curve(k, t) for k in arm[n]]) for n in ("fingers", "palm"))
            pose.set_turn(side + "Hand", O.hand_turn(body, side, fingers, palm))
            O.close(body, pose, side, get("grip"), 1.0)
        if spec.get("fan_" + side[0]):
            fan(body, pose, side, O.curve(spec["fan_" + side[0]], t))
        # The fingers' helper leaves the thumb out: it is round an oar, or loose, or between.
        if "thumb_" + side[0] in say:
            for n in THUMB:
                n = side + n
                if n in pose.at:
                    shut, loose = (body.local(body.clips[c][0], n)[1] for c in ("Row_Rest", "Idle"))
                    p, q = pose.at[body.parent[n]]
                    pose.at[n] = (p + q @ body.offset[n], (q @ loose.slerp(shut, say["thumb_" + side[0]])).normalized())
    return pose, missed


def fan(body, pose, side, much):
    """An open hand isn't a paddle: the fingers part, and curl a little more towards the last."""
    turn = pose.at[side + "Hand"][1] @ body.cal[side + "Hand"][1].inverted()
    along = body.cal[side + "MiddleProximal"][0] - body.cal[side + "Hand"][0]
    across = body.cal[side + "IndexProximal"][0] - body.cal[side + "LittleProximal"][0]
    out = along.cross(across) * (1 if side == "Left" else -1)
    curl, across = (turn @ along.cross(out)).normalized(), (turn @ across).normalized()
    # Whichever way round the palm swings a finger towards the first one.
    palm = (turn @ along).normalized().cross(across)
    for finger, part, more in (("Index", 9, -5), ("Middle", 1, 2), ("Ring", -7, 9), ("Little", -15, 13)):
        pose.turn(side + finger + "Proximal", O.turned(curl, more * much) @ O.turned(palm, part * much))
        pose.turn(side + finger + "Intermediate", O.turned(curl, more * 1.3 * much))


O.solve = solve


# ---------------------------------------------------------------------- on the jetty
def stance(body, side, **more):
    """A foot where Idle has it, so nothing slides coming out of it."""
    p, r = body.clips["Idle"][0][side + "Foot"]
    toe = body.clips["Idle"][0][side + "Toes"][0]
    way = toe - p
    cal = body.cal[side + "Toes"][0] - body.cal[side + "Foot"][0]
    out = dict(yaw=math.degrees(math.atan2(way.x, way.z)), sole=math.hypot(cal.x, cal.z), ball=(toe.x, toe.z))
    out.update(more)
    return out


# Low at the side with the lamp hanging from it.
LOW = dict(rise=-70, round=32, reach=.95)


def lamp(body, who, desperate):
    boy = who == "twin_boy"
    big = 1.06 if boy else 1.0
    if desperate:
        # Out is +1 and in is -1. Five short waves; the fourth is lost to the stumble.
        beats = [(0, -.75), (.22, .9), (.46, -.95), (.70, 1.0), (.95, -.8), (1.20, .75), (1.52, -.25), (1.84, .55), (2.06, -.6), (2.27, .85), (AROUND, -.75)]
        # How far past the edge they have gone, how hard they have to fight it, and which of it is the catch.
        over = going_round([(0, .35), (.45, .55), (.9, .80), (1.22, 1.28), (1.42, .95), (1.66, -.35), (1.92, -.05), (AROUND, .35)])
        caught = going_round([(0, 0), (1.02, 0), (1.34, .9), (1.52, 1), (1.72, .55), (2.02, 0), (AROUND, 0)])
        kick = going_round([(0, 0), (1.10, 0), (1.38, 1), (1.50, .92), (1.74, 0), (AROUND, 0)])
    else:
        # Each wave its own size and its own time; the last throws a foot off the boards.
        beats = [(0, -.70), (.42, .95), (.84, -1.0), (1.24, .78), (1.64, -.72), (2.09, 1.18), (AROUND, -.70)]
        over = going_round([(0, .2), (.8, -.1), (1.5, .15), (2.1, -.3), (AROUND, .2)])
        caught = lambda t: 0.0
        kick = going_round([(0, 0), (1.74, 0), (2.07, 1), (2.17, .95), (2.44, 0), (AROUND, 0)])
    wave = going_round(beats)
    speed = lambda t: (wave(t + .03) - wave(t - .03)) / .06
    # The feet begin it, then the hips, the ribs, the arm, the hand; the head tries to stay with the boat.
    feet, hips, ribs, hand, head = (lambda t, by=by: wave(t + by) for by in ((.10, .07, .04, -.05, -.07) if desperate else (.17, .13, .07, -.075, -.12)))
    m = dict(
        # hips across, forward, up; lean; twist; arm: rise out and in, round out and in
        x=.020, z=.050, y=.822, lean=7.5, twist=7.0, rise=(42, 66), round=(20, 58)) if desperate else dict(
        x=.046, z=.012, y=.826, lean=14.0 * big, twist=9.0, rise=(24, 63), round=(6, 54))
    between = lambda pair, w: pair[1] + (pair[0] - pair[1]) * (w + 1) / 2
    mid = lambda t: 1 - min(wave(t) ** 2, 1.2)

    # Until the lamp is up: the weight goes back and down, everything folds, and it comes up from the feet.
    d = 1.12 if desperate else 1.0
    q = .93 if desperate else 1.0
    k = lambda *keys: [(t * q, v) for t, v in keys]
    y0 = body.clips["Idle"][0]["Hips"][0].y
    # One of them has the shorter legs.
    m["y"] += (body.cal["Hips"][0].y - .802) * 1.6
    say = dict(
        face=0,
        x=into(k((0, 0), (.14, .004), (.34, .020), (.58, .004), (.8, -.02)), lambda t: m["x"] * hips(t) - .012 * caught(t)),
        z=into(k((0, 0), (.12, -.004), (.33, -.022), (.60, .030), (.8, .035)), lambda t: m["z"] + .040 * over(t) - .015 * abs(wave(t)) + (.012 * caught(t) if desperate else 0)),
        y=into(k((0, y0), (.10, y0 - .002), (.33, y0 - .078 * d), (.62, m["y"] - .006), (.76, m["y"] + .008), (.9, m["y"])),
               lambda t: m["y"] + (.022 if desperate else .018) * (mid(t + .10) - .5) - .046 * caught(t) + (0 if desperate else -.008) * kick(t)),
        tip=into(k((0, 0), (.33, 9), (.60, -1), (.8, 0)), lambda t: (12 + 8.5 * over(t) - 5 * caught(t)) if desperate else 1.5 + 2 * over(t)),
        roll=into(k((0, 0), (.33, 3), (.62, -2), (.9, 0)), lambda t: (-3.0 if desperate else -4.0) * hips(t)),
        bend=into(k((0, 1), (.12, 3), (.36, 23 * d), (.66, -9), (.8, -7)),
                  lambda t: (-3 + 7 * over(t) + 13 * caught(t) - 2 * mid(t)) if desperate else -6.5 + 3.0 * abs(wave(t + .05)) + 2 * over(t)),
        lean=into(k((0, 1), (.14, 2), (.35, 6), (.66, -6), (.8, -7)), lambda t: m["lean"] * ribs(t) - (4 * caught(t) if desperate else 1.0)),
        twist=into(k((0, 3), (.12, 6), (.34, 17), (.66, -8), (.85, -9)), lambda t: m["twist"] * ribs(t) + (9 * caught(t) if desperate else 1.0)),
        swell=into(k((0, 0), (.30, -3), (.72, 8), (.9, 6)), lambda t: (5 if desperate else 6) + 2.0 * math.sin(2 * math.pi * (t - START) / AROUND * (4 if desperate else 2)) - 8 * caught(t)),
        shrug=into(k((0, 0), (.33, -4), (.72, 8), (.9, 6)), lambda t: (9 + 3 * over(t)) if desperate else 4 + 3 * mid(t)),
        shrug_L=into(k((0, -4), (.33, -8), (.62, 14), (.9, 14)), lambda t: 15 + 3 * mid(t) - 5 * caught(t)),
        shrug_R=into(k((0, 0), (.33, 0), (.8, 6)), lambda t: 3 + 4 * wave(t - .1) + 6 * caught(t)),
        # Eyes on the boat: down only with the dip, and straight back up ahead of the lamp.
        look=into(k((0, 0), (.33, 4), (.55, 0), (.9, 0)), lambda t: -2.5 * head(t) * (.6 if desperate else 1) - 4 * caught(t) - .85 * (m["twist"] * ribs(t)) ),
        nod=into(k((0, 2), (.14, 5), (.34, 11), (.58, -9), (.9, -7)), lambda t: (-9 - 2 * over(t) + 17 * caught(t - .05)) if desperate else -7 + 2.5 * abs(head(t))),
        tilt=into(k((0, 0), (.35, 4), (.7, -5), (.9, -4)), lambda t: (3.0 if desperate else 6.5) * head(t) - 5 * caught(t)),
        thumb_L=.9, thumb_R=.05,
    )
    # The arm with the lamp: hangs, is swung back, comes up in front with a bent elbow, and opens at the top.
    lead = lambda pair, w: between(pair, w)
    rise = into(k((0, LOW["rise"]), (.10, -71), (.31, -80), (.46, -34), (.62, 38), (.76, 66), (.9, 62)),
                lambda t: lead(m["rise"], wave(t)) + (3 if desperate else 7) * mid(t) - 20 * caught(t))
    circle = into(k((0, LOW["round"]), (.10, 28), (.31, -8), (.46, 48), (.62, 66), (.9, 66)),
                  lambda t: lead(m["round"], wave(t)) - 14 * caught(t))
    reach = into(k((0, .95), (.31, .965), (.47, .80), (.60, .82), (.76, .97), (.9, .95)),
                 lambda t: (.975 if desperate else .965) + .015 * mid(t) - .13 * caught(t))
    up_way = lambda t: hand_way(lead(m["rise"], hand(t)) + 8 - 12 * caught(t), lead(m["round"], hand(t)) + 5 - 4.0 * speed(t) * (.5 if desperate else 1))
    down = Vector((.10, -.98, .10))
    start = lambda t: _mix([(0, down), (.12 * q, Vector((.10, -.97, .16))), (.33 * q, Vector((.05, -.97, -.24))), (.48 * q, Vector((.10, -.72, .69))),
                            (.62 * q, Vector((.10, .25, .96))), (.78 * q, Vector((.14, .93, .34)))], t)
    fingers = blended(start, up_way)
    palm = blended(lambda t: _mix([(0, Vector((-1, 0, .1))), (.33 * q, Vector((-.98, 0, .2))), (.50 * q, Vector((-.75, -.55, -.1))),
                                   (.66 * q, Vector((-.35, -.75, .55))), (.80 * q, Vector((-.15, -.1, 1)))], t),
                   lambda t: Vector((-.22 + .15 * hand(t), -.25, 1)))
    left = dict(rise=rise, round=circle, reach=reach, fingers=fingers, palm=palm, grip=.86,
                elbow=ways((0, (.35, -.1, -1)), (.33 * q, (.5, -.1, -1)), (.50 * q, (1, -.55, -.35)), (.75 * q, (1, -.25, -.45)), (WHOLE, (1, -.25, -.45))))
    # The other arm has nothing to do but be glad, or be frightened.
    if desperate:
        r_rise = lambda t: 8 + 27 * wave(t - .11) * (1 - caught(t)) + 6 * over(t) + 14 * caught(t + .03)
        r_round = lambda t: 44 - 15 * wave(t - .06) + 9 * over(t) - 66 * caught(t)
        r_reach = lambda t: .84 + .09 * wave(t - .16) + .06 * caught(t)
    else:
        r_rise = lambda t: 24 + 30 * wave(t - .13) + 8 * kick(t)
        r_round = lambda t: 22 - 13 * wave(t - .05)
        r_reach = lambda t: .86 + .06 * wave(t - .2)
    r_first = k((0, -68), (.12, -69), (.33, -62), (.48, -40), (.66, 36), (.78, 44), (.9, 30))
    r_turn = k((0, 40), (.12, 34), (.33, -58), (.48, -20), (.66, 22), (.9, 24))
    r_way = lambda t: hand_way(r_rise(t - .06) + (8 if desperate else 16) - 1.2 * speed(t - .13), r_round(t - .06) + 6, -1)
    r_start = lambda t: _mix([(0, Vector((-.12, -.97, .2))), (.33 * q, Vector((-.2, -.85, -.5))), (.50 * q, Vector((-.55, -.83, 0))), (.70 * q, Vector((-.75, .6, .25)))], t)
    right = dict(rise=into(r_first, r_rise), round=into(r_turn, r_round), reach=into(k((0, .94), (.33, .93), (.5, .80), (.68, .93), (.9, .88)), r_reach),
                 fingers=blended(r_start, r_way),
                 palm=blended(lambda t: _mix([(0, Vector((1, 0, .1))), (.33 * q, Vector((.8, 0, .55))), (.62 * q, Vector((.2, -.6, .8)))], t),
                              (lambda t: Vector((.25, -.50 - .2 * wave(t - .1), .9))) if desperate else (lambda t: Vector((.15, -.45 - .25 * wave(t - .1), .9)))),
                 grip=into(k((0, .34), (.33, .46), (.6, .12), (.72, .03), (.9, .08)), lambda t: (.10 + .06 * wave(t - .2) - .05 * caught(t)) if desperate else .09 - .06 * wave(t - .16)),
                 elbow=ways((0, (-.35, -.1, -1)), (.33 * q, (-.6, -.1, -.9)), (.60 * q, (-.4, -.9, -.5)), (WHOLE, (-.4, -.9, -.5))))
    # On the balls of their feet, more on whichever the weight has left.
    if desperate:
        l_heel = lambda t: 32 - 5 * feet(t) + 5 * over(t) - 21 * caught(t - .04)
        r_heel = lambda t: 34 + 6 * feet(t) + 5 * over(t) + 14 * kick(t) - 17 * caught(t - .24)
        off = dict(up=framed(WHOLE, lambda t: .085 * kick(t) if t > START else 0), z=framed(WHOLE, lambda t: -.15 * kick(t) if t > START else 0),
                   x=framed(WHOLE, lambda t: -.030 * kick(t) if t > START else 0))
    else:
        l_heel = lambda t: 26 - 9 * feet(t) + 7 * mid(t) + 5 * kick(t)
        r_heel = lambda t: 27 + 10 * feet(t) + 6 * mid(t)
        off = dict(up=framed(WHOLE, lambda t: .055 * kick(t) if t > START else 0), x=framed(WHOLE, lambda t: -.075 * kick(t) if t > START else 0),
                   z=framed(WHOLE, lambda t: -.02 * kick(t) if t > START else 0))
    # Flat through the dip; the heels leave last and arrive with the lamp.
    return dict(length=WHOLE, loop=(START, WHOLE), say=say, lamp=True, aim=.98, wide=38, fan_R=[(0, .3), (.35, .3), (.7, 1), (WHOLE, 1)], LeftArm=left, RightArm=right, **{
        "from": [("Idle", None, 1)],
        "LeftBall": stance(body, "Left", heel=into(k((0, 0), (.40, 0), (.62, 24), (.75, 27), (.9, 22)), l_heel)),
        "RightBall": stance(body, "Right", heel=into(k((0, 0), (.36, 0), (.60, 27), (.75, 29), (.9, 22)), r_heel), **off)})


def cheer(body, who):
    """They have been seen: a crouch, a spring clean off the boards, both arms flung up, the
    weight taken deep through the knees; then the whole open hand waves side to side while a
    smaller hop kicks one heel up, and round again. No two bounces alike. The hips go first;
    ribs, arms, wrists and head each follow a little later (successive breaking of joints:
    shoulder, elbow, wrist, fingers), and the two arms never match."""
    boy = who == "twin_boy"
    big = 1.08 if boy else 1.0
    start = going_round
    # Height of the bounce (1 top, -1 the bottom of a landing) and how far the feet are off.
    beat = start([(0, .9), (.36, -1.0), (.80, 1.0), (1.20, -.15), (1.46, -.65), (1.86, .6), (2.20, -.3), (AROUND, .9)])
    # Each foot's own time off the boards: both at the big spring; then the right heel
    # alone kicks up, and higher, on the small one.
    air = start([(0, .5), (.22, 0), (.56, 0), (.80, 1.0), (1.04, 0), (1.66, 0), (1.86, .25), (2.04, 0), (2.28, 0), (AROUND, .5)])
    kick = start([(0, .5), (.22, 0), (.56, 0), (.80, .9), (1.06, 0), (1.56, 0), (1.88, 1.25), (2.16, 0), (2.30, 0), (AROUND, .5)])
    sway = start([(0, .5), (.45, .9), (1.0, -.2), (1.45, -1.0), (2.0, -.3), (AROUND, .5)])
    pump = start([(0, .8), (.30, -.9), (.74, 1.0), (1.20, -.5), (1.50, -.8), (1.84, .45), (2.20, -.6), (AROUND, .8)])
    late = lambda f, by: (lambda t: f(t - by))
    hips, ribs, arm, hand, head = beat, late(beat, .05), late(beat, .10), late(beat, .17), late(beat, .13)
    y0 = body.clips["Idle"][0]["Hips"][0].y
    top = .826 + (body.cal["Hips"][0].y - .802) * 1.6
    k = lambda *keys: list(keys)
    say = dict(
        face=0,
        x=into(k((0, 0), (.33, .008), (.9, .01)), lambda t: .044 * sway(t)),
        z=into(k((0, 0), (.33, -.022), (.66, .024), (.9, .03)), lambda t: .020 + .010 * hips(t)),
        y=into(k((0, y0), (.10, y0 - .004), (.34, y0 - .085), (.62, top + .012), (.9, top + .006)),
               lambda t: top - .062 + .078 * hips(t) * big + .065 * air(t) * big),
        tip=into(k((0, 0), (.34, 10), (.62, -2), (.9, -1)), lambda t: 2.0 - 4.0 * ribs(t)),
        roll=into(k((0, 0), (.33, 2), (.9, -2)), lambda t: -6.0 * sway(t)),
        bend=into(k((0, 1), (.34, 22), (.64, -10), (.9, -9)), lambda t: 1.0 - 10.0 * ribs(t)),
        lean=into(k((0, 1), (.34, 3), (.66, -6), (.9, -6)), lambda t: 7.0 * sway(t - .08)),
        twist=into(k((0, 3), (.34, 14), (.66, -9), (.9, -7)), lambda t: 8.0 * sway(t - .14)),
        swell=into(k((0, 0), (.30, -3), (.72, 8), (.9, 7)), lambda t: 4.0 + 3.0 * ribs(t)),
        shrug=into(k((0, 0), (.33, -4), (.70, 9), (.9, 7)), lambda t: 4.0 + 5.0 * arm(t)),
        shrug_L=into(k((0, -4), (.33, -8), (.66, 15), (.9, 13)), lambda t: 12 + 4 * arm(t)),
        shrug_R=into(k((0, 0), (.33, -2), (.8, 8)), lambda t: 2 + 6 * pump(t - .08)),
        look=into(k((0, 0), (.33, 4), (.9, 0)), lambda t: -5.0 * sway(t - .2) - .6 * 8.0 * sway(t - .14)),
        nod=into(k((0, 2), (.34, 12), (.64, -13), (.9, -11)), lambda t: -5.0 - 8.0 * head(t)),
        tilt=into(k((0, 0), (.35, 4), (.9, -5)), lambda t: 7.0 * sway(t - .28)),
        thumb_L=.9, thumb_R=.05,
    )
    rise = into(k((0, LOW["rise"]), (.10, -71), (.33, -82), (.46, -30), (.60, 44), (.74, 72), (.9, 66)),
                lambda t: 46 + 27 * big * arm(t))
    circle = into(k((0, LOW["round"]), (.10, 28), (.33, -10), (.48, 46), (.62, 62), (.9, 56)),
                  lambda t: 36 + 24 * sway(t - .10))
    reach = into(k((0, .95), (.33, .965), (.47, .80), (.60, .84), (.76, .97), (.9, .93)),
                 lambda t: .86 + .11 * hand(t))
    up_way = lambda t: hand_way(46 + 27 * hand(t) + 8, 36 + 24 * sway(t - .18) + 5)
    down = Vector((.10, -.98, .10))
    first = lambda t: _mix([(0, down), (.12, Vector((.10, -.97, .16))), (.33, Vector((.05, -.97, -.24))), (.48, Vector((.10, -.72, .69))),
                            (.62, Vector((.10, .25, .96))), (.78, Vector((.14, .93, .34)))], t)
    left = dict(rise=rise, round=circle, reach=reach, fingers=blended(first, up_way),
                palm=blended(lambda t: _mix([(0, Vector((-1, 0, .1))), (.33, Vector((-.98, 0, .2))), (.50, Vector((-.75, -.55, -.1))),
                                             (.66, Vector((-.35, -.75, .55))), (.80, Vector((-.15, -.1, 1)))], t),
                             lambda t: Vector((-.22 + .12 * sway(t - .2), -.25, 1))),
                grip=.86,
                elbow=ways((0, (.35, -.1, -1)), (.33, (.5, -.1, -1)), (.50, (1, -.55, -.35)), (.75, (1, -.25, -.45)), (WHOLE, (1, -.25, -.45))))
    # The free hand, open: flung up with the spring, trailing down as the knees take the
    # weight, then two swings side to side from the elbow, the second smaller, the wrist
    # and fingers always a little behind. Kept high and forward, clear of whoever is beside.
    r_up = start([(0, 48), (.34, 30), (.78, 74), (.96, 70), (1.22, 30), (1.48, 50), (1.76, 58), (2.04, 46), (2.30, 52), (AROUND, 48)])
    r_side = start([(0, 66), (.34, 58), (.80, 44), (1.20, 62), (1.46, 34), (1.74, 82), (2.02, 46), (2.28, 74), (AROUND, 66)])
    r_long = start([(0, .80), (.34, .70), (.80, .96), (1.22, .68), (1.48, .84), (1.76, .80), (2.04, .84), (2.30, .78), (AROUND, .80)])
    r_way = lambda t: hand_way(min(84.0, r_up(t - .09) + 30), 66 + 1.3 * (r_side(t - .13) - 60), -1)
    r_start = lambda t: _mix([(0, Vector((-.12, -.97, .2))), (.33, Vector((-.2, -.85, -.5))), (.48, Vector((-.3, -.35, .88))), (.64, Vector((-.3, .65, .70)))], t)
    right = dict(rise=into(k((0, -68), (.12, -69), (.33, -72), (.48, -36), (.66, 40), (.78, 66), (.9, 70)), r_up),
                 round=into(k((0, 40), (.12, 34), (.33, -40), (.48, 4), (.66, 36), (.9, 56)), r_side),
                 reach=into(k((0, .94), (.33, .92), (.5, .66), (.68, .74), (.9, .88)), r_long),
                 fingers=blended(r_start, r_way),
                 palm=blended(lambda t: _mix([(0, Vector((1, 0, .1))), (.33, Vector((.8, 0, .55))), (.62, Vector((.4, -.2, .9)))], t),
                              lambda t: Vector((.12 + .22 * math.sin(math.radians(r_side(t - .18) - 60) * 2), -.12, 1))),
                 grip=into(k((0, .34), (.33, .45), (.6, .18), (.9, .04)), lambda t: .07 + .05 * hand(t - .1)),
                 elbow=ways((0, (-.35, -.1, -1)), (.33, (-.6, -.1, -.9)), (.60, (-.9, -.6, -.2)), (WHOLE, (-.9, -.6, -.2))))
    heel = lambda side, up: lambda t: max(0.0, 15 + (13 + 3 * side) * hips(t - .02) - 4 * side * sway(t)) + 16 * up(t)
    lift = lambda by, much, up: framed(WHOLE, lambda t: much * max(0.0, up(t - by)) * O.ease((t - .5) / .4))
    feet = {}
    for name, side, by, much, up in (("Left", 1, 0.0, .072, air), ("Right", -1, .03, .098, kick)):
        feet[name + "Ball"] = stance(body, name, heel=into(k((0, 0), (.40, 0), (.62, 26), (.78, 30), (.9, 24)), heel(side, up)),
                                     up=lift(by, much * big, up), x=framed(WHOLE, lambda t: 0))
    return dict(length=WHOLE, loop=(START, WHOLE), say=say, lamp=True, aim=.98, wide=38, LeftArm=left, RightArm=right,
                **{"from": [("Idle", None, 1)], **feet})


def hand_way(rise, around, way=1):
    rise, around = math.radians(rise), math.radians(around)
    return Vector((way * math.cos(rise) * math.cos(around), math.sin(rise), math.cos(rise) * math.sin(around)))


def _mix(keys, t):
    return Vector([O.curve([(at, v[k]) for at, v in keys], t) for k in range(3)]).normalized()


def blended(first, loop, a=.50, b=START):
    """Two directions, one giving way to the other as `into` does."""
    def at(t):
        w = O.ease((t - a) / (b - a))
        return (loop(t).normalized() if w >= 1 else first(t).lerp(loop(t).normalized(), w)).normalized()
    said = [(f / FPS, at(f / FPS)) for f in range(int(round(WHOLE * FPS)) + 1)]
    return ways(*said)


# ---------------------------------------------------------------------- in the boat
def rowing(body, clip="Row_Rest"):
    """The rower at rest (or whoever is in `clip`): where the wrists are, and the ways the hands lie."""
    rest, out = body.clips[clip][0], {}
    for side in ("Left", "Right"):
        n = side + "Hand"
        turn = rest[n][1] @ body.cal[n][1].inverted()
        along = body.cal[side + "MiddleProximal"][0] - body.cal[n][0]
        across = body.cal[side + "IndexProximal"][0] - body.cal[side + "LittleProximal"][0]
        face = along.cross(across) * (1 if side == "Left" else -1)
        elbow = rest[side + "LowerArm"][0] - (rest[side + "UpperArm"][0] + rest[n][0]) / 2
        out[side] = dict(at=rest[n][0].copy(), fingers=(turn @ along).normalized(), palm=(turn @ face).normalized(), elbow=elbow.normalized())
    ahead = rest["Hips"][1] @ O.AHEAD
    out["face"] = math.degrees(math.atan2(ahead.x, ahead.z))
    out["hips"] = rest["Hips"][0]
    return out


def boat(body, length, say, left, right):
    r = rowing(body)
    rest = body.cal["Hips"][0]
    whole = dict(face=r["face"], x=r["hips"].x - rest.x, y=r["hips"].y, z=r["hips"].z - rest.z)
    whole.update(say)

    def hand(side, h):
        """Said from where that hand is on its oar."""
        base = r[side]
        way = lambda keys, was: ways(*[(t, was if v is None else Vector(v).normalized()) for t, v in keys])
        return dict(held=1, wrist=tuple([(t, base["at"][k] + v[k]) for t, v in h["wrist"]] for k in range(3)),
                    fingers=way(h["fingers"], base["fingers"]), palm=way(h["palm"], base["palm"]), elbow=way(h["elbow"], base["elbow"]),
                    grip=h["grip"])
    return dict(length=length, braced=True, boat=True, aim=.62, wide=30, say=whole,
                LeftHand=hand("Left", left), RightHand=hand("Right", right),
                fan_L=[(t, max(0, 1 - v / .5)) for t, v in left["grip"]], fan_R=[(t, max(0, 1 - v / .5)) for t, v in right["grip"]], **{"from": [("Row_Rest", None, 1)]})


# How Row_Relief leaves them and Row_Dread finds them.
UP = dict(tip=-6, bend=-16, lean=-2.5, twist=5, swell=10, shrug=7, shrug_L=5, shrug_R=1, look=-3, nod=-17, tilt=5)
UP_LEFT = dict(wrist=(.026, .112, .026), fingers=(.16, .86, .48), palm=(-.22, -.46, .86), elbow=(.75, -.75, -.3), grip=.07)
# The other hand only rises to its fingertips on the oar.
UP_RIGHT = dict(wrist=(.006, .024, -.014), fingers=(.22, -.10, .97), palm=(.24, -.96, -.05), elbow=(-.80, -.62, -.30), grip=.33)


def relief(body, who):
    """Still holding their breath from the row. The hands let go before they know why."""
    u, z = UP, (0, 0, 0)
    s = 1.0 if who == "twin_girl" else 1.06
    say = dict(
        tip=[(0, 0), (.34, -1), (1.30, 4.5), (1.62, 5.5), (2.16, u["tip"] - 1.5), (2.55, u["tip"] + .4), (3, u["tip"])],
        bend=[(0, 0), (.32, -2.5), (.62, 0), (1.34, 12 * s), (1.60, 13.5 * s), (2.20, u["bend"] - 3.5), (2.58, u["bend"] + 1), (3, u["bend"])],
        lean=[(0, 0), (.5, .6), (1.3, 2.6), (1.66, 2.2), (2.26, u["lean"] - 1.3), (3, u["lean"])],
        twist=[(0, 0), (.6, -1), (1.35, -4), (1.66, -4), (2.24, u["twist"] + 2), (3, u["twist"])],
        # One last bit of holding on, then all the air goes.
        swell=[(0, 0), (.30, 4), (.55, 3), (1.30, -7), (1.58, -7.5), (2.22, u["swell"] + 3), (2.60, u["swell"] - 1), (3, u["swell"])],
        shrug=[(0, 0), (.30, 4.5), (.50, 4), (.92, -7), (1.42, -9), (1.64, -9), (2.12, u["shrug"] + 5), (2.55, u["shrug"] - 1), (3, u["shrug"])],
        shrug_L=[(0, 0), (.6, 0), (1.1, -2), (1.7, -1), (2.18, u["shrug_L"] + 2), (3, u["shrug_L"])],
        shrug_R=[(0, 0), (.48, 0), (1.0, -3), (1.7, -2), (2.3, u["shrug_R"])],
        # The head goes down after the back and comes up ahead of it.
        held=[(0, 0), (.3, 1), (3, 1)],
        look=[(0, 0), (.8, 1), (1.4, 5), (1.70, 5), (2.15, -4), (3, u["look"])],
        nod=[(0, 13), (.28, 9), (.62, 11), (1.42, 31 * s), (1.62, 32 * s), (2.10, -22), (2.48, -14.5), (3, u["nod"])],
        tilt=[(0, 1), (.7, -1), (1.45, -6), (1.68, -5.5), (2.22, u["tilt"] + 2.5), (3, u["tilt"])],
        thumb_L=[(0, 1), (.40, 1), (.80, .35), (1.7, .4), (2.1, 0), (3, .1)],
        thumb_R=[(0, 1), (.54, 1), (.98, .4), (1.7, .4), (2.2, .1), (3, .15)],
    )
    left = dict(
        # Opens, sinks back along the handle with the breath, and then goes up as if it could answer.
        wrist=[(0, z), (.40, (0, .002, -.002)), (.72, (.004, .010, -.012)), (1.34, (.006, -.004, -.030)), (1.64, (.006, -.006, -.034)),
               (1.86, (.012, .026, -.022)), (2.20, (.030, .134, .034)), (2.56, (.024, .106, .022)), (3, UP_LEFT["wrist"])],
        fingers=[(0, None), (.4, None), (1.34, (-.18, .30, .92)), (1.70, (-.16, .20, .95)), (1.94, (-.05, .05, .99)), (2.30, (.20, .93, .30)), (3, UP_LEFT["fingers"])],
        palm=[(0, None), (.4, None), (1.34, (-.25, -.94, .28)), (1.94, (-.35, -.9, .2)), (2.30, (-.18, -.28, .94)), (3, UP_LEFT["palm"])],
        elbow=[(0, None), (.5, None), (1.4, (.62, -.75, -.25)), (2.2, (.85, -.55, -.3)), (3, UP_LEFT["elbow"])],
        grip=[(0, .5), (.38, .5), (.50, .53), (.86, .20), (1.4, .26), (1.7, .30), (2.16, .02), (2.6, .08), (3, UP_LEFT["grip"])])
    right = dict(
        wrist=[(0, z), (.52, (0, .001, -.002)), (.90, (-.004, .008, -.010)), (1.42, (-.004, -.008, -.022)), (1.70, (-.004, -.010, -.024)),
               (1.96, (.006, .012, -.026)), (2.32, (.008, .034, -.010)), (2.66, (.006, .022, -.015)), (3, UP_RIGHT["wrist"])],
        fingers=[(0, None), (.52, None), (1.42, (.14, .18, .97)), (1.80, (.18, .10, .97)), (2.36, (.22, -.04, .97)), (3, UP_RIGHT["fingers"])],
        palm=[(0, None), (.52, None), (1.42, (.20, -.96, .18)), (2.36, (.24, -.96, 0)), (3, UP_RIGHT["palm"])],
        elbow=[(0, None), (.6, None), (1.5, (-.60, -.78, -.2)), (2.3, (-.9, -.5, -.35)), (3, UP_RIGHT["elbow"])],
        grip=[(0, .5), (.52, .5), (.62, .53), (1.04, .27), (1.5, .30), (1.8, .33), (2.28, .22), (2.7, .32), (3, UP_RIGHT["grip"])])
    return boat(body, 3.0, say, left, right)


def dread(body, who):
    """It goes out of the chest first. The hands are the last to hear, and the first to do anything about it."""
    u, z = UP, (0, 0, 0)
    say = dict(
        tip=[(0, u["tip"]), (.12, u["tip"]), (.72, -.5), (1.15, 0), (1.70, 4), (2.35, 5), (3, 5.5)],
        bend=[(0, u["bend"]), (.10, u["bend"]), (.62, -1), (.92, 1.5), (1.16, 1.8), (1.72, 8), (2.40, 10.5), (3, 9.5)],
        lean=[(0, u["lean"]), (.2, u["lean"]), (.8, 0), (1.18, 0), (1.74, 5.5), (2.36, 4), (2.75, 1.5), (3, 1.2)],
        twist=[(0, u["twist"]), (.2, u["twist"]), (.85, 1.5), (1.20, 1.5), (1.78, 9), (2.38, 6), (2.78, -4), (3, -4.5)],
        swell=[(0, u["swell"]), (.08, u["swell"]), (.58, -4), (.90, -5), (1.2, -5), (2.0, -2), (2.6, 2.5), (3, 3)],
        shrug=[(0, u["shrug"]), (.12, u["shrug"]), (.64, -4.5), (.95, -5.5), (1.35, -5), (1.8, -1), (2.45, 12), (2.72, 14), (3, 14.5)],
        shrug_L=[(0, u["shrug_L"]), (.25, u["shrug_L"]), (.85, 0), (1.9, 0), (2.7, 3), (3, 3)],
        shrug_R=[(0, u["shrug_R"]), (.8, 0), (2.0, 1), (2.8, 0), (3, 0)],
        # Stays up, looking, after the rest has gone. Then the water, and it is no help either.
        look=[(0, u["look"]), (.7, u["look"] + 1), (1.12, -1), (1.24, 0), (1.66, 36), (1.86, 40), (2.36, 39), (2.76, -23), (2.90, -27), (3, -27.5)],
        nod=[(0, u["nod"]), (.32, u["nod"]), (.90, 0), (1.12, 2), (1.24, 4), (1.70, 22), (1.92, 24), (2.32, 23.5), (2.56, 17), (2.80, 6), (3, 4)],
        tilt=[(0, u["tilt"]), (.35, u["tilt"]), (.95, 1), (1.2, 1), (1.72, 7), (2.34, 6), (2.80, -4), (3, -4.5)],
        thumb_L=[(0, .1), (.9, .3), (1.8, .1), (2.12, .2), (2.34, 1), (3, 1)],
        thumb_R=[(0, .15), (.9, .3), (1.5, .15), (1.78, .25), (2.0, 1), (3, 1)],
    )
    left = dict(
        # Left up in the air with nothing to do; sinks; feels short of the oar, touches, and takes it.
        wrist=[(0, UP_LEFT["wrist"]), (.30, UP_LEFT["wrist"]), (.92, (.014, .066, -.010)), (1.18, (.012, .060, -.012)), (1.58, (.010, .056, -.022)),
               (1.94, (.002, .030, -.016)), (2.10, (.001, .008, -.004)), (2.24, z), (3, z)],
        fingers=[(0, UP_LEFT["fingers"]), (.35, UP_LEFT["fingers"]), (1.0, (-.10, .08, .99)), (1.5, (-.14, .05, .98)), (1.88, (-.22, .42, .88)), (2.22, None), (3, None)],
        palm=[(0, UP_LEFT["palm"]), (.35, UP_LEFT["palm"]), (1.0, (-.28, -.94, .15)), (1.5, (-.28, -.95, .1)), (2.0, None), (3, None)],
        elbow=[(0, UP_LEFT["elbow"]), (1.0, (.62, -.78, -.2)), (2.1, None), (3, None)],
        grip=[(0, UP_LEFT["grip"]), (.4, UP_LEFT["grip"]), (1.0, .30), (1.55, .28), (1.96, .10), (2.14, .18), (2.36, .54), (2.7, .58), (3, .56)])
    right = dict(
        wrist=[(0, UP_RIGHT["wrist"]), (.24, UP_RIGHT["wrist"]), (.84, (.004, .010, -.022)), (1.16, (.003, .008, -.023)), (1.46, (.003, .026, -.020)),
               (1.74, (.002, .010, -.006)), (1.88, z), (3, z)],
        fingers=[(0, UP_RIGHT["fingers"]), (.3, UP_RIGHT["fingers"]), (.9, (.26, .02, .96)), (1.2, (.25, .02, .96)), (1.52, (.16, .40, .90)), (1.86, None), (3, None)],
        palm=[(0, UP_RIGHT["palm"]), (.3, UP_RIGHT["palm"]), (.9, (.30, -.94, .1)), (1.64, None), (3, None)],
        elbow=[(0, UP_RIGHT["elbow"]), (.9, (-.62, -.78, -.2)), (1.8, None), (3, None)],
        grip=[(0, UP_RIGHT["grip"]), (.4, UP_RIGHT["grip"]), (.9, .32), (1.2, .32), (1.6, .10), (1.76, .18), (1.98, .54), (2.5, .57), (3, .56)])
    return boat(body, 3.0, say, left, right)


# ---------------------------------------------------------------------- under the water
def tighter(body, who):
    """`(Hold on tighter.)` He is being pulled out of both hands, so it is one hand at a time."""
    start, whole = 2.5, 4.5
    was = rowing(body, "Swim_Hold")
    middle = (was["Left"]["at"] + was["Right"]["at"]) / 2
    # Swim_Hold's own two seconds go on under this one, and come round with it.
    loop = lambda *keys: going_round(list(keys), start, whole - start)
    held = lambda first, *keys: into(first, loop(*keys), 2.05, start, whole)
    # The strain: he is dragged out a little, twice and never the same, and hauled back.
    pull = loop((0, 0), (.42, 1), (.80, -.15), (1.22, .62), (1.62, -.1), (2.0, 0))
    shake = lambda t: math.sin(2 * math.pi * 5.5 * (t - start)) * (.5 + .5 * max(pull(t), 0))
    s = 1.0 if who == "twin_girl" else 1.05
    say = dict(
        tip=into([(0, 0), (.22, -1), (.6, 0), (1.42, 6), (1.62, 4), (2.05, 10), (2.5, 9)], lambda t: 9 - 3 * pull(t), 2.05, start, whole),
        roll=into([(0, 0), (.50, -3), (1.0, 3), (1.6, -1), (2.5, 0)], lambda t: 1.2 * pull(t + .2), 2.05, start, whole),
        bend=into([(0, 0), (.24, -1), (.62, 3), (.80, 1), (1.12, 6), (1.46, 18), (1.64, 13), (2.08, 31 * s), (2.5, 28 * s)],
                  lambda t: 28 * s - 5 * pull(t) + .5 * shake(t), 2.05, start, whole),
        lean=into([(0, 0), (.50, 4), (.78, 1), (1.0, -4), (1.5, 1), (2.5, 2)], lambda t: 2 + 2.2 * pull(t - .1), 2.05, start, whole),
        # The shoulder of whichever hand is moving comes back with it.
        twist=into([(0, 0), (.50, -8), (.76, -2), (1.02, 8), (1.45, -3), (2.0, -5), (2.5, -4)], lambda t: -4 + 3 * pull(t + .05), 2.05, start, whole),
        swell=into([(0, 0), (.3, 4), (1.2, 3), (2.1, -4), (2.5, -3)], lambda t: -3 - 2 * pull(t), 2.05, start, whole),
        shrug=into([(0, 0), (.22, 11), (.7, 8), (1.5, 6), (2.1, 13), (2.5, 12)], lambda t: 12 - 4 * pull(t) + .7 * shake(t + .05), 2.05, start, whole),
        shrug_L=[(0, 0), (.80, 0), (1.0, 6), (1.24, 0), (whole, 0)], shrug_R=[(0, 0), (.32, 0), (.50, 6), (.74, 0), (whole, 0)],
        held=[(0, 0), (.30, 1), (whole, 1)],
        look=into([(0, 0), (.5, -7), (1.0, 6), (1.5, 2), (2.1, 4), (2.5, 5)], lambda t: 5 + 2 * pull(t - .1), 2.05, start, whole),
        # Looking at him till he's in; then it goes down over him, after everything else.
        nod=into([(0, -26), (.30, -22), (.60, -8), (1.05, -4), (1.45, 8), (1.72, 12), (2.22, 41), (2.5, 38)],
                 lambda t: 38 - 6 * pull(t - .08) + .5 * shake(t - .04), 2.12, start, whole),
        tilt=into([(0, 0), (.5, 5), (1.0, -4), (1.6, 2), (2.2, 8), (2.5, 8)], lambda t: 8 + 2 * pull(t - .15), 2.05, start, whole),
        tuck_L=into([(0, 0), (1.2, 0), (1.5, 14), (1.68, 10), (2.15, 40), (2.5, 36)], lambda t: 36 - 9 * pull(t - .12), 2.05, start, whole),
        tuck_R=into([(0, 0), (1.3, 0), (1.6, 7), (1.78, 6), (2.25, 24), (2.5, 22)], lambda t: 22 - 6 * pull(t - .2), 2.05, start, whole),
        thumb_L=[(0, 1), (.78, 1), (.94, .1), (1.10, .1), (1.22, 1), (whole, 1)],
        thumb_R=[(0, 1), (.30, 1), (.46, .1), (.62, .1), (.74, 1), (whole, 1)],
    )
    # Where he is: jerked away, then in to the breastbone in two hauls with a slip between.
    slip, chest = middle + Vector((0, .006, .006)), Vector((0, .965, .182))
    between = lambda u: middle.lerp(chest, u) + Vector((0, 0, .055 * math.sin(math.pi * max(0, min(1, u)))))
    path = [(0, middle), (.24, slip), (.60, middle + Vector((0, -.022, .004))), (1.12, middle + Vector((0, -.030, .010))), (1.46, between(.62)),
            (1.64, between(.50)), (2.05, between(1.03)), (2.5, chest)]
    out = lambda t: Vector((.004, .030, .034)) * pull(t) + Vector((.0012, .0008, 0)) * shake(t)

    def hand(side, opens):
        way = 1 if side == "Left" else -1
        first = was[side]["at"] - middle
        grip_at = Vector((way * .060, 0, 0))
        # Off the ring just far enough to take it again nearer the middle.
        apart = [(0, first), (opens, first), (opens + .14, first.lerp(grip_at, .4) + Vector((way * .022, .012, -.030))),
                 (opens + .28, grip_at + Vector((way * .008, .012, -.008))), (opens + .38, grip_at), (whole, grip_at)]
        spot = [Vector([O.curve([(t, v[k]) for t, v in path], f / FPS) + O.curve([(t, v[k]) for t, v in apart], f / FPS) for k in range(3)])
                for f in range(int(whole * FPS) + 1)]
        spot = [v if f / FPS < 2.05 else v.lerp(chest + grip_at + out(f / FPS), O.ease((f / FPS - 2.05) / .45)) for f, v in enumerate(spot)]
        d = lambda *v: Vector(v).normalized()
        a, b = was[side]["fingers"], was[side]["palm"]
        return dict(held=1, wrist=ways(*[(f / FPS, v) for f, v in enumerate(spot)]),
                    fingers=ways((0, a), (opens, a), (opens + .16, d(-way * .10, .80, .60)), (opens + .38, d(-way * .28, .66, .70)), (1.46, d(-way * .30, .20, .93)),
                                 (2.05, d(-way * .34, -.22, .91)), (whole, d(-way * .34, -.22, .91))),
                    palm=ways((0, b), (opens, b), (opens + .38, d(-way * .1, -.70, .70)), (1.46, d(-way * .1, -.95, .25)), (2.05, d(-way * .1, -.97, -.2)), (whole, d(-way * .1, -.97, -.2))),
                    elbow=ways((0, was[side]["elbow"]), (1.0, was[side]["elbow"]), (1.5, d(way * .7, -.8, -.3)), (2.1, d(way * .42, -.85, -.45)), (whole, d(way * .42, -.85, -.45))),
                    grip=[(0, .80), (opens, .80), (opens + .14, .22), (opens + .26, .25), (opens + .37, .90), (opens + .50, .84), (1.5, .90), (whole, .90)])
    right, left = hand("Right", .32), hand("Left", .82)
    return dict(length=whole, loop=(start, whole), under=True, aim=1.0, wide=34, say=say, LeftHand=left, RightHand=right,
                **{"from": [("Swim_Hold", "loop", 1)]})


CLIPS = {"Lamp_Wave": lambda b, w: lamp(b, w, False), "Lamp_Wave_Desperate": lambda b, w: lamp(b, w, True),
         "Lamp_Cheer": cheer,
         "Row_Relief": relief, "Row_Dread": dread, "Hold_Tighter": tighter}


# ---------------------------------------------------------------------- looking and measuring
def draw(name, spec, scene, length, folder):
    """Quick pictures from two sides, every frame's lamp hanging from the hand as the game hangs it."""
    rig = next(o for o in scene.objects if o.type == "ARMATURE")
    bpy.ops.mesh.primitive_plane_add(size=6)
    floor = bpy.context.object
    stand = lambda p: O.STAND @ Vector(p)
    box = bpy.ops.mesh.primitive_cube_add
    if spec.get("boat"):
        floor.location.z = -.05
        box(size=1, location=stand((0, .25, -.06)))
        bpy.context.object.scale = (1.0, .28, .12)
        marks = spec["marks"]
        for oar in ("OarStarboard", "OarPort"):
            a, b = Vector(marks[oar + "/Oar/HandleEnd"]), Vector(marks[oar])
            way = b - a
            bpy.ops.mesh.primitive_cylinder_add(radius=.024, depth=way.length * 1.5, location=stand(a + way * .75))
            bpy.context.object.rotation_mode = "QUATERNION"
            bpy.context.object.rotation_quaternion = stand(way).to_track_quat("Z", "Y")
        eyes = [(Vector((1.5, 1.05, 2.0)), 0), (Vector((-2.4, .85, .45)), 0)]
    elif spec.get("under"):
        floor.location.z = -1.5
        eyes = [(Vector((1.9, 1.25, 2.3)), 0), (Vector((-3.0, 1.1, .5)), 0)]
    else:
        floor.scale = (.35, 1, 1)
        floor.location = stand((0, 0, -2.72))
        box(size=1, location=stand((0, -.2, .10)))
        bpy.context.object.scale = (2.1, .36, .06)
        eyes = [(Vector((1.7, 1.15, 2.9)), 0), (Vector((-3.3, 1.05, .35)), 0)]
    light = ring = None
    if spec.get("under"):
        bpy.ops.mesh.primitive_torus_add(major_radius=.045, minor_radius=.007)
        ring = bpy.context.object
        ring.rotation_mode = "QUATERNION"
        box(size=1)
        light = bpy.context.object
        light.rotation_mode, light.scale = "QUATERNION", (.13, .13, .17)
        wrists = [next(b for b in rig.pose.bones if b.name == O.MAPS["meshy_graft"][n]) for n in ("LeftHand", "RightHand")]
    if spec.get("lamp"):
        box(size=1)
        light = bpy.context.object
        light.scale = (.10, .10, .15)
        hand = next(b for b in rig.pose.bones if b.name == O.MAPS["meshy_graft"]["LeftMiddleProximal"])
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.world = bpy.data.worlds.new("Sky")
    scene.world.color = (.40, .50, .62)
    shade = scene.display.shading
    shade.background_type, shade.background_color, shade.studio_light = "VIEWPORT", (.55, .62, .70), "paint.sl"
    scene.view_settings.view_transform = "Standard"
    shade.light, shade.color_type, shade.show_cavity, shade.show_shadows = "STUDIO", "TEXTURE", True, True
    scene.render.resolution_x, scene.render.resolution_y = 420, 480
    scene.render.image_settings.file_format = "JPEG"
    low = {}
    for frame in range(0, length + 1, 3):
        scene.frame_set(frame)
        shape = bpy.context.evaluated_depsgraph_get()
        for o in scene.objects:
            if o.type == "MESH" and o.find_armature():
                mesh = o.evaluated_get(shape).to_mesh()
                low[frame] = min(low.get(frame, 9), min((o.matrix_world @ v.co).z for v in mesh.vertices))
    print("  soles: lowest point", " ".join("%.0f" % (1000 * v) for v in low.values()), "mm")
    views = []
    for eye, _ in eyes:
        camera = bpy.data.objects.new("Eye", bpy.data.cameras.new("Eye"))
        scene.collection.objects.link(camera)
        camera.location = stand(eye)
        camera.rotation_euler = (stand((0, spec["aim"], .05)) - camera.location).to_track_quat("-Z", "Y").to_euler()
        camera.data.angle = math.radians(spec["wide"])
        views.append(camera)
    for frame in range(0, length + 1, 2):
        scene.frame_set(frame)
        if light:
            bpy.context.view_layer.update()
            if ring:
                # As IntoTheGrave._keep_hold has it, with the body the way up it is here.
                middle = rig.matrix_world @ ((wrists[0].head + wrists[1].head) / 2)
                chest = stand(CHEST)
                middle += (middle - chest).normalized() * .045
                up = (Vector((0, 0, 1)) + (chest - middle).normalized() * 1.1).normalized()
                turn = up.to_track_quat("Z", "Y")
                ring.location, ring.rotation_quaternion = middle, turn @ O.turned((1, 0, 0), 90)
                light.location, light.rotation_quaternion = middle - up * .14, turn
            else:
                light.location = rig.matrix_world @ hand.head - Vector((0, 0, .17))
        for v, camera in enumerate(views):
            scene.camera = camera
            scene.render.filepath = os.path.join(folder, name, "v%d_%03d.jpg" % (v, frame))
            bpy.ops.render.render(write_still=True)


O.draw = draw


def measure(name, body, spec):
    """What the eye misses in stills: jolts, slides, locked joints and the join of the loop."""
    count = int(round(spec["length"] * FPS))
    poses = [solve(body, spec, f / FPS)[0].at for f in range(count + 1)]
    for n in ("Hips", "UpperChest", "Head", "LeftHand", "RightHand", "LeftLowerLeg", "RightLowerLeg"):
        step = [(poses[f + 1][n][0] - poses[f][n][0]) * FPS for f in range(count)]
        jolt = [((step[f + 1] - step[f]).length * FPS, (f + 1) / FPS) for f in range(count - 1)]
        turn = [(math.degrees(poses[f + 1][n][1].rotation_difference(poses[f][n][1]).angle) * FPS, f / FPS) for f in range(count)]
        turn = [(min(a, 360 * FPS - a), t) for a, t in turn]
        print("  %-14s fastest %.2f m/s  jolt %5.1f m/s2 at %.2f  turns %4.0f deg/s at %.2f" % (n, max(s.length for s in step), *max(jolt), *max(turn)))
    for side in ("Left", "Right"):
        for what, a, b, c in (("elbow", "UpperArm", "LowerArm", "Hand"), ("knee", "UpperLeg", "LowerLeg", "Foot")):
            bent = [(180 - math.degrees((p[side + a][0] - p[side + b][0]).angle(p[side + c][0] - p[side + b][0])), f / FPS) for f, p in enumerate(poses)]
            print("  %s %s bent %.0f (%.2f s) to %.0f (%.2f s)" % (side, what, *min(bent), *max(bent)))
        toe = [p[side + "Toes"][0] for p in poses]
        planted = [f for f in range(count) if toe[f].y < toe[0].y + .004 and toe[f + 1].y < toe[0].y + .004]
        print("  %s ball of the foot: off its place by %.1f mm while down, lifts %.0f mm" % (
            side, 1000 * max((Vector((toe[f].x - toe[0].x, 0, toe[f].z - toe[0].z)).length for f in planted), default=0), 1000 * max(p.y - toe[0].y for p in toe)))
    if spec.get("loop"):
        at = int(round(spec["loop"][0] * FPS))
        a, b, c, d = poses[at], poses[-1], poses[at + 1], poses[-2]
        print("  loop: %.1f mm apart, speed differs by %.2f m/s" % (
            1000 * max((a[n][0] - b[n][0]).length for n in a), max(((c[n][0] - a[n][0]) - (b[n][0] - d[n][0])).length for n in a) * FPS))


def main():
    words = sys.argv[sys.argv.index("--") + 1:]
    film = "--film" in words
    words = [w for w in words if w != "--film"]
    model, said, who, folder = os.path.abspath(words[0]), words[1], words[2], os.path.abspath(words[3])
    os.makedirs(folder, exist_ok=True)
    with open(said, encoding="utf-8") as handle:
        said = json.load(handle)
    body = O.Body(said)
    for name in words[4:] or CLIPS:
        spec = CLIPS[name](body, who)
        spec["marks"] = said["marks"]
        O.CLIPS[name] = lambda _, spec=spec: spec
        O.make(name, body, model, folder, film)
        measure(name, body, spec)


if __name__ == "__main__":
    main()
