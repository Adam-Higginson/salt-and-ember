"""A drink from the flask, in the middle of a fight (#950). Made here in Blender, on each twin's own rig.

    blender -b --factory-startup --python tools/anim/drink_clips.py -- MODEL_GLB POSES_JSON WHO OUT_FOLDER [--poses] [--film]

WHO is twin_boy or twin_girl. POSES_JSON is from tools/anim/sample_poses.tscn and needs Cal:0 and Idle
(see opening_clips.py, whose body and curves these are, and rail_clips.py for Cal). --poses writes the bones as numbers instead
of a GLB, in a few seconds, for trying things. Then, for each twin:

    py tools/character/clip.py add twin_boy Drink_Flask OUT_FOLDER/Drink_Flask.glb --kind=meshy_fingers

    Drink_Flask  starts where CarriedStack3D holds the flask; up in front of the chest; the right hand
                 pulls the cork; the rim to the lips and past level; two gulps; down, and a breath out

It is the flask that is animated: where the middle of the grip is, and which way its neck points. The
left hand is put round it, always in the same place, so it can never slip. While it is at the lips it
is the rim that is placed, on the mouth of the pose the head has by then. The numbers of the grip are
the same as in scripts/player/carried_stack_3d.gd: change one, change the other.
"""

import json
import math
import os
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import opening_clips as O  # noqa: E402

LENGTH = 44 / 30

# ---------------------------------------------------------------------- the flask, and hands on it
# How far up it is held, and its rim and the middle of its cork from there.
HELD_AT = .060
RIM = .178 - HELD_AT
CORK = .189 - HELD_AT
# How the left hand goes round it: from the wrist to the middle of the flask, along the hand and out
# from the palm; each finger joint's bend, in degrees; and the thumb's, about an axis of its own.
# `foot` is the way the flask's foot points in the hand's own space, across it to the little finger.
# The fingers were worked out from each twin's own bones, for the pads to lie on leather 4.95 cm from its
# middle; the thumb with its skin as well, by grip_thumb.py, because touch alone tore it off (#1006).
GRIPS = {
    "twin_boy": dict(along=.086, out=.060, curl=(26, 10, 15), thumb=(10, 45, 40), axis=Vector((-.816, .062, .575)),
                     foot=Vector((1, -.250, -.109))),
    "twin_girl": dict(along=.078, out=.060, curl=(20, 10, 30), thumb=(28, 45, 45), axis=Vector((-.919, .372, .132)),
                      foot=Vector((1, -.216, -.250))),
}
# Where it is carried, how the fingers lie there and which way its neck points.
CARRIED = Vector((.19, .86, .27))
CARRIED_FINGERS = Vector((-.25, -.35, 1))
CARRIED_NECK = Vector((-.06, 1, .35))
# Where it is when it is put away.
STOWED = Vector((.105, .705, -.165))

# The right hand: hanging, reaching for the cork, on it, and shut round it (near, middle, end joint).
LOOSE = dict(Index=(10, 15, 6), Middle=(15, 21, 9), Ring=(20, 26, 12), Little=(25, 29, 14), Thumb=(11, 12, 8))
OPEN = dict(Index=(8, 18, 10), Middle=(12, 22, 12), Ring=(28, 36, 20), Little=(36, 42, 24), Thumb=(0, 4, 4))
# On the cork, two fingers one side of it and the thumb the other: where its middle is from the wrist
# (across to the thumb's side, along the hand, out from the palm) and how far its foot tips to the palm.
PINCHES = {
    "twin_boy": dict(cork=Vector((.0210, .0938, .0594)), tips=56, axis=Vector((.634, .652, -.416)),
                     shape=dict(Index=(2, 32, 33), Middle=(2, 40, 32), Ring=(48, 62, 34), Little=(58, 68, 36), Thumb=(64, 27, 2))),
    "twin_girl": dict(cork=Vector((.0190, .0985, .0617)), tips=59, axis=Vector((.214, -.054, -.975)),
                      shape=dict(Index=(20, 13, 23), Middle=(9, 45, 6), Ring=(48, 62, 34), Little=(58, 68, 36), Thumb=(30, 38, 13))),
}
# Then it shuts round the cork. Each twin's fist is said finger by finger, because the knuckle joints of
# these hands don't sit in a row (the middle one is well back in the palm): the same bends for all gave a
# straight index finger, and one through the palm (#1006). Worked out for the knuckles to line up, with
# the thumb across the first two fingers. Bends are near, middle and end joint, in degrees.
FISTS = {
    "twin_boy": dict(Index=(66, 110, 45), Middle=(52, 112, 45), Ring=(79, 107, 45), Little=(68, 112, 45),
                     Thumb=(17, 68, 34), axis=Vector((.517, .036, -.855))),
    "twin_girl": dict(Index=(58, 112, 45), Middle=(39, 112, 45), Ring=(80, 103, 45), Little=(40, 112, 45),
                      Thumb=(16, 71, 27), axis=Vector((.456, -.346, -.820))),
}
FIRMLY = .96
SHUTS = [(.98, 0), (1.24, 1)]
# The little finger leads and the thumb comes last, a frame or so apart.
TRAILS = dict(Little=0, Ring=.02, Middle=.04, Index=.06, Thumb=.09)

# From the head's joint to between the lips, on the approved models.
LIPS = {"twin_boy": Vector((.003, .031, .094)), "twin_girl": Vector((.0, .027, .092))}
# The rim's middle from there: the lower lip is under it.
RIM_AT = Vector((0, -.013, -.008))


def spec_for(body, who):
    idle = body.locals_of("Idle", 0)
    stood = body.clips["Idle"][0]
    rest = body.cal["Hips"][0]
    hips = stood["Hips"][0]
    way = idle["Hips"] @ O.AHEAD
    facing = math.degrees(math.atan2(way.x, way.z))
    y = hips.y
    say = dict(
        face=facing,
        # Down and back off the front foot, up into the drink, and let go.
        x=[(0, hips.x - rest.x), (.13, hips.x - rest.x + .012), (.34, hips.x - rest.x - .008), (.56, hips.x - rest.x - .020),
           (1.0, hips.x - rest.x - .022), (1.2, hips.x - rest.x + .006), (LENGTH, hips.x - rest.x)],
        z=[(0, hips.z - rest.z), (.13, hips.z - rest.z - .012), (.34, hips.z - rest.z - .004), (.56, hips.z - rest.z + .028),
           (1.0, hips.z - rest.z + .034), (1.18, hips.z - rest.z - .006), (LENGTH, hips.z - rest.z)],
        y=[(0, y), (.12, y - .034), (.30, y - .026), (.52, y - .006), (.70, y - .012), (.80, y - .006), (.92, y - .013), (1.02, y - .006),
           (1.17, y - .036), (1.32, y - .010), (LENGTH, y - .001)],
        bend=[(0, 0), (.12, 11), (.28, 9), (.40, 3), (.55, -11), (.68, -11), (.755, -8), (.83, -12), (.90, -12), (.965, -9), (1.03, -12),
              (1.17, 12), (1.32, 5), (LENGTH, 0)],
        twist=[(0, 0), (.13, 9), (.25, -6), (.33, 7), (.55, -7), (1.0, -8), (1.17, 5), (LENGTH, 0)],
        lean=[(0, 0), (.14, 3), (.33, -3), (.56, -2), (1.0, -3), (1.18, 2), (LENGTH, 0)],
        swell=[(0, 0), (.4, 2), (.58, 4), (.68, 3), (.75, -3), (.83, 4), (.89, 3), (.96, -4), (1.03, 3), (1.18, -6), (1.32, 3), (LENGTH, 0)],
        # The shoulders lift and drop with each swallow, a frame behind the flask.
        shrug=[(0, 0), (.13, 5), (.34, 4), (.55, 3), (.68, 3), (.755, 14), (.83, 3), (.89, 3), (.965, 15), (1.04, 3), (1.17, -5), (1.32, 2), (LENGTH, 0)],
        # The chin goes down to the cork, then right back; it bobs with each swallow.
        held=[(0, 0), (.12, 1), (1.18, 1), (LENGTH, 0)],
        nod=[(0, 6), (.13, 20), (.28, 18), (.38, 4), (.52, -25), (.61, -27), (.70, -27), (.755, -21), (.83, -28), (.90, -28), (.965, -21.5), (1.03, -27),
             (1.16, 15), (1.30, 7), (LENGTH, 4)],
        look=[(0, 0), (.14, 9), (.30, 5), (.50, 0), (1.1, 0), (LENGTH, 0)],
        tilt=[(0, 0), (.14, 4), (.30, -4), (.52, 2), (1.0, 3), (1.2, -3), (LENGTH, 0)],
    )
    feet = {}
    for side in ("Left", "Right"):
        p, r = stood[side + "Foot"]
        q = r @ body.cal[side + "Foot"][1].inverted()
        ahead = q @ O.AHEAD
        feet[side + "Foot"] = [(0, p.x, p.y, p.z, math.degrees(math.atan2(ahead.x, ahead.z)),
                                math.degrees(math.asin(max(-1, min(1, -ahead.y)))))]
    return dict(length=LENGTH, say=say, who=who, body=body, views=(),
                **feet, **{"from": [("Idle", 0, 1)]})


# The flask: the middle of the grip, the neck's way and the fingers' way, till it is at the lips.
# Afterwards it goes down past the belt and round behind the hip, where the game puts it away.
GRIP = [(0, CARRIED), (.07, CARRIED + Vector((-.010, -.026, -.005))), (.20, Vector((.090, .870, .222))), (.265, Vector((.092, .858, .222))),
        (.33, Vector((.100, .875, .228))), (.52, Vector((.05, 1.16, .25))),
        (1.02, Vector((.05, 1.16, .25))), (1.15, Vector((.150, .870, .225))), (1.26, Vector((.235, .735, .060))), (1.32, Vector((.195, .700, -.085))), (1.38, STOWED), (LENGTH, STOWED)]
NECK = [(0, CARRIED_NECK), (.20, Vector((-.62, 1, .20))), (.265, Vector((-.60, 1, .22))), (.34, Vector((-.10, 1, -.10))),
        (.45, Vector((-.05, .75, -.75))), (1.04, Vector((-.05, .2, -1))), (1.16, Vector((-.10, 1, .05))), (1.26, Vector((0, .45, .9))),
        (1.32, Vector((-.15, .25, 1))), (1.38, Vector((-.7, .2, .75))), (LENGTH, Vector((-.7, .2, .75)))]
LIE = [(0, CARRIED_FINGERS), (.21, Vector((-.80, .1, .75))), (.35, Vector((-.45, .2, .9))), (.50, Vector((-.13, 1, .05))),
       (1.02, Vector((-.13, 1, .05))), (1.17, Vector((-.25, .1, 1))), (1.26, Vector((-.1, -.9, .3))), (1.32, Vector((-.05, -1, -.1))), (1.38, Vector((-.1, -1, -.3))), (LENGTH, Vector((-.1, -1, -.3)))]
# How much of it is the lips' to say, and how far its foot is above level there.
AT_LIPS = [(.38, 0), (.52, 1), (1.02, 1), (1.12, 0)]
TIP = [(.40, -30), (.52, 1), (.60, 5), (.67, 5), (.75, 16), (.82, 8), (.88, 9), (.96, 20), (1.03, 13), (1.1, 6)]
# And how far round to the hand's own side it comes in from, in degrees: straight on, the arm has to cross.
ASIDE = 36
LEFT_ELBOW = [(0, Vector((.75, -1, -.45))), (.21, Vector((1, -.8, -.1))), (.36, Vector((.8, -.9, .1))), (.52, Vector((.16, -1, .1))),
              (1.02, Vector((.16, -1, .1))), (1.17, Vector((.7, -1, -.2))), (1.26, Vector((.5, -.6, -1))), (LENGTH, Vector((.4, -.5, -1)))]
# The hand lets go once it is behind them, and hangs as it does in Idle.
# It has let go of nothing yet when the clip ends: the game's own blend takes the arm the rest of the way.
LEFT_HELD = [(0, 1), (1.385, 1), (1.62, 0)]
OFF_LEFT = (12, 15, 6)

# The right hand on the cork, from the cork: fingers down its far side, thumb on the near one.
RIGHT_HELD = [(0, 0), (.06, .1), (.17, 1), (.33, 1), (.50, 0)]
PULL = [(0, Vector((-.06, -.12, -.02))), (.12, Vector((-.05, .005, 0))), (.19, Vector((0, 0, 0))), (.29, Vector((-.004, 0, 0))),
        (.34, Vector((-.075, -.005, .01))), (.40, Vector((-.17, -.14, .0))), (.52, Vector((-.17, -.32, -.05)))]
# How far along the neck it has come: a tug, and out.
OUT_BY = [(.12, .035), (.19, 0), (.265, -.001), (.33, .070), (.40, .085)]
# Which way its thumb's side is: towards the body.
RIGHT_THUMB = Vector((.10, .25, -1))
PINCHED = None
RIGHT_SHAPE = [(0, LOOSE), (.08, LOOSE), (.14, OPEN), (.20, PINCHED), (LENGTH, PINCHED)]
# Then it waits by the hip with the cork, drifts a little with each gulp, and closes on it there.
HIP_HELD = [(.34, 0), (.52, 1), (1.32, 1), (LENGTH, 0)]
HIP = [(.34, Vector((-.17, .86, .20))), (.52, Vector((-.245, .735, .130))), (.68, Vector((-.245, .732, .125))), (.76, Vector((-.253, .750, .138))),
       (.84, Vector((-.246, .734, .127))), (.90, Vector((-.246, .734, .127))), (.97, Vector((-.255, .754, .141))), (1.05, Vector((-.243, .728, .115))),
       (1.14, Vector((-.205, .690, .040))), (1.25, Vector((-.200, .685, .030))), (LENGTH, Vector((-.200, .685, .030)))]
HIP_FINGERS = [(.34, Vector((.5, -.3, .8))), (.52, Vector((.35, -.55, .75))), (1.04, Vector((.35, -.55, .75))), (1.14, Vector((.25, -1, .25))), (LENGTH, Vector((.1, -1, .15)))]
HIP_PALM = [(.34, Vector((.6, -.6, 0))), (.52, Vector((1, .1, -.35))), (1.04, Vector((1, .1, -.35))), (1.14, Vector((1, .1, .1))), (LENGTH, Vector((1, 0, 0)))]


def along(keys, t):
    first = keys[0][1]
    if isinstance(first, Vector):
        return Vector([O.curve([(k, v[i]) for k, v in keys], t) for i in range(3)])
    return O.curve(keys, t)


def shape(keys, t, pinched):
    keys = [(k, v or pinched) for k, v in keys]
    return {f: [O.curve([(k, v[f][j]) for k, v in keys], t) for j in range(3)] for f in LOOSE}


def shut(body, pose, side, who, t):
    """From however the fingers are into the fist, each in its turn."""
    fist = FISTS[who]
    for finger, late in TRAILS.items():
        share = O.curve(SHUTS, t - late) * FIRMLY
        parts = ("Metacarpal", "Proximal", "Distal") if finger == "Thumb" else ("Proximal", "Intermediate", "Distal")
        axis = fist["axis"].normalized() if finger == "Thumb" else Vector((1, 0, 0))
        now = [body.local(pose.at, side + finger + part)[1] for part in parts]
        for part, turn, angle in zip(parts, now, fist[finger]):
            n = side + finger + part
            pose.set_turn(n, pose.at[body.parent[n]][1] @ turn.slerp(body.rests[n] @ Quaternion(axis, math.radians(angle)), share))


def laid(fingers, palm):
    """A hand bone's turn: its Y along the fingers and its Z out of the palm, as HandHold has it."""
    return Matrix((fingers.cross(palm), fingers, palm)).transposed().to_quaternion()


def round_flask(hold, neck, lie):
    """The left hand's turn, for a flask whose neck points that way, with the fingers near `lie`."""
    foot = hold["foot"].normalized()
    way = (Vector((0, 1, 0)) - foot * foot.y).normalized()
    here = Matrix((foot, way, foot.cross(way))).transposed()
    there = Matrix((-neck, lie, lie.cross(neck))).transposed()
    return (there @ here.transposed()).to_quaternion()


def bend_fingers(body, pose, side, bends, thumb_axis):
    """As HandHold and ArmReach do it: each joint from its rest, about its own X (the thumb about its axis)."""
    for finger in O.FINGERS + ("Thumb",):
        parts = ("Metacarpal", "Proximal", "Distal") if finger == "Thumb" else ("Proximal", "Intermediate", "Distal")
        axis = thumb_axis if finger == "Thumb" else Vector((1, 0, 0))
        for part, angle in zip(parts, bends[finger]):
            n = side + finger + part
            up = pose.at[body.parent[n]]
            pose.set_turn(n, up[1] @ body.rests[n] @ Quaternion(axis, math.radians(angle)))


def share_turn(body, pose, side, share=.6):
    """A hand turned on a still forearm pinches at the wrist: the forearm takes some of it (HandHold does the same)."""
    fore, hand = side + "LowerArm", side + "Hand"
    at, turn = pose.at[hand]
    way = (at - pose.at[fore][0]).normalized()
    straight = pose.at[fore][1] @ body.rests[hand]
    q = turn @ straight.inverted()
    roll = 2 * math.atan2(Vector((q.x, q.y, q.z)).dot(way), q.w)
    roll = (roll + math.pi) % (2 * math.pi) - math.pi
    pose.turn(fore, Quaternion(way, roll * share))
    pose.set_turn(hand, turn)
    q = turn @ (pose.at[fore][1] @ body.rests[hand]).inverted()
    return math.degrees(2 * math.acos(min(1, abs(q.w))))


def lips_of(body, pose, who):
    p, r = pose.at["Head"]
    q = r @ body.cal["Head"][1].inverted()
    return p + q @ LIPS[who], q


def flask_at(body, pose, who, t):
    """The middle of the grip, the neck's way, the fingers' way."""
    grip, neck, lie = along(GRIP, t), along(NECK, t).normalized(), along(LIE, t)
    sip = O.curve(AT_LIPS, t)
    if sip > 0:
        lips, q = lips_of(body, pose, who)
        up = math.radians(O.curve(TIP, t))
        ahead = q @ O.AHEAD
        ahead = O.turned(O.UP, ASIDE) @ Vector((ahead.x, 0, ahead.z)).normalized()
        neck = neck.lerp(-ahead * math.cos(up) - O.UP * math.sin(up), sip).normalized()
        grip = grip.lerp(lips + q @ RIM_AT - neck * RIM, sip)
    lie = (lie - neck * lie.dot(neck)).normalized()
    return grip, neck, lie


plain_solve = O.solve
plain = [None]
CORK_OUT, CORK_AWAY, AWAY = .26, 1.22, 1.385
# Only its head shows till it is out. Then it is drawn this far up between the fingers, as the game does it.
SEATED = .015
REPORT = {}


# To the cork, and from there to the hip, the right arm goes straight from one hold to the other. With both
# only part held it hangs from neither, and the elbow dropped from the shoulder to the ribs in one frame.
CROSSES = [(.02, .19), (.34, .56)]


def solve(body, spec, t):
    if "who" not in spec:
        return plain_solve(body, spec, t)
    pose, missed = held_at(body, spec, t)
    for start, end in CROSSES:
        if start < t < end:
            first, last = (held_at(body, spec, at)[0] for at in (start, end))
            for n in ("RightUpperArm", "RightLowerArm", "RightHand"):
                a, b = body.local(first.at, n)[1], body.local(last.at, n)[1]
                if a.dot(b) < 0:
                    b.negate()
                pose.set_turn(n, pose.at[body.parent[n]][1] @ a.slerp(b, O.ease((t - start) / (end - start))))
    return pose, missed


def held_at(body, spec, t):
    who = spec["who"]
    pose, missed = plain_solve(body, spec, t)
    grip, neck, lie = flask_at(body, pose, who, t)
    hold, pinch = GRIPS[who], PINCHES[who]
    held = round_flask(hold, neck, lie)
    wrist = grip - held @ Vector((0, hold["along"], hold["out"]))
    has = O.curve(LEFT_HELD, t)
    if has > 0:
        missed["LeftHand"] = pose.limb("LeftUpperArm", "LeftLowerArm", "LeftHand", wrist, along(LEFT_ELBOW, t), has)
        pose.set_turn("LeftHand", pose.at["LeftHand"][1].slerp(held, has))
    wrung = share_turn(body, pose, "Left", .6 * has)
    curl = [b + (a - b) * has for a, b in zip(hold["curl"], OFF_LEFT)]
    bend_fingers(body, pose, "Left", dict({f: curl for f in O.FINGERS}, Thumb=[a * has for a in hold["thumb"]]), hold["axis"].normalized())
    waits = O.curve(HIP_HELD, t)
    if waits > 0:
        missed["RightHand"] = pose.limb("RightUpperArm", "RightLowerArm", "RightHand", along(HIP, t), Vector((-.7, -.3, -1)), waits)
        f = along(HIP_FINGERS, t).normalized()
        p = along(HIP_PALM, t)
        turn = laid(f, (p - f * p.dot(f)).normalized())
        pose.set_turn("RightHand", pose.at["RightHand"][1].slerp(turn, waits))
    share = O.curve(RIGHT_HELD, t)
    wrung_right = 0
    if share > 0:
        # Pulled straight out along the neck, and then away with the hand.
        thumb = (RIGHT_THUMB - neck * RIGHT_THUMB.dot(neck)).normalized()
        tip = Quaternion(thumb, -math.radians(pinch["tips"]))
        f, p = tip @ -neck, tip @ thumb.cross(-neck)
        goal = grip + neck * (CORK + O.curve(OUT_BY, t)) + along(PULL, t) - laid(f, p) @ pinch["cork"]
        missed["RightHand"] = pose.limb("RightUpperArm", "RightLowerArm", "RightHand", goal, Vector((-1, -.5, -.2)), share)
        pose.set_turn("RightHand", pose.at["RightHand"][1].slerp(laid(f, p), share))
    if share > 0 or waits > 0:
        wrung_right = share_turn(body, pose, "Right", .6 * max(share, waits))
    bend_fingers(body, pose, "Right", shape(RIGHT_SHAPE, t, pinch["shape"]), pinch["axis"].normalized())
    shut(body, pose, "Right", who, t)
    lips, _ = lips_of(body, pose, who)
    REPORT[t] = (((grip + neck * RIM) - lips).length * 100, wrung, wrung_right, bent(pose, "Left"), bent(pose, "Right"), {k: v for k, v in missed.items() if v > .003})
    return pose, missed


def bent(pose, side):
    """How far the elbow is bent, and how far below the shoulder it is, in degrees."""
    s, e, h = (pose.at[side + n][0] for n in ("UpperArm", "LowerArm", "Hand"))
    return math.degrees((e - s).angle(h - e)), math.degrees(math.asin((s - e).normalized().y))


def write_poses(body, spec, path):
    frames = []
    for frame in range(int(round(spec["length"] * O.FPS)) + 1):
        pose, _ = solve(body, spec, frame / O.FPS)
        said = {n: list(body.local(pose.at, n)[1]) for n in body.order if body.parent[n] and n in body.moved or n == "Hips"}
        said["at"] = list(pose.at["Hips"][0])
        frames.append(said)
    with open(path, "w", encoding="utf-8") as handle:
        json.dump(dict(fps=O.FPS, frames=frames), handle)


def draw(name, spec, scene, length, folder):
    """Quick pictures, with the flask in the hand and the cork in the other: the whole body and both hands close."""
    who, hold, pinch = spec["who"], GRIPS[spec["who"]], PINCHES[spec["who"]]
    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
    old = set(scene.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(root, "assets/placeholder/night/flask.glb"))
    parts = {k: next(o for o in scene.objects if o not in old and o.name.startswith(k)) for k in ("Flask", "Cork")}
    for o in parts.values():
        o.parent = None
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "TEXTURE"
    scene.display.shading.show_cavity = True
    scene.render.resolution_x = scene.render.resolution_y = 380
    scene.render.image_settings.file_format = "JPEG"
    camera = bpy.data.objects.new("Eye", bpy.data.cameras.new("Eye"))
    scene.collection.objects.link(camera)
    scene.camera = camera
    camera.data.clip_start = .01
    stand = O.STAND.to_matrix().to_4x4()
    lies = None
    for frame in range(length + 1):
        t = frame / O.FPS
        pose, _ = plain[0](spec["body"], spec, t)
        at, turn = pose.at["LeftHand"]
        down = hold["foot"].normalized()
        way = (Vector((0, 1, 0)) - down * down.y).normalized()
        flask = Matrix.Translation(at + turn @ (Vector((0, hold["along"], hold["out"])) + down * HELD_AT)) \
            @ (turn.to_matrix() @ Matrix((-way, -down, -down.cross(way))).transposed()).to_4x4()
        rat, rturn = pose.at["RightHand"]
        right = Matrix.Translation(rat) @ rturn.to_matrix().to_4x4()
        if t >= CORK_OUT and lies is None:
            lies = right.inverted() @ flask
        # Blender has the flask standing on its Z already.
        parts["Flask"].matrix_world = stand @ flask @ stand.inverted()
        seated = Matrix.Translation(Vector((0, SEATED * O.ease(min(max(t - CORK_OUT, 0) / .14, 1)), 0)))
        parts["Cork"].matrix_world = stand @ (flask if lies is None else right @ lies @ seated) @ stand.inverted()
        parts["Cork"].hide_render = t > CORK_AWAY
        parts["Flask"].hide_render = t > AWAY
        scene.frame_set(frame)
        lh, rh = flask @ Vector((0, .07, 0)), right @ pinch["cork"]
        eyes = dict(front=(Vector((.95, 1.1, 2.0)), Vector((0, .78, 0)), 40), side=(Vector((2.2, 1.0, .25)), Vector((0, .78, .05)), 40),
                    back=(Vector((-.3, 1.5, -2.2)), Vector((0, .8, 0)), 40), face=(Vector((-.8, 1.2, .75)), Vector((0, 1.08, .1)), 34),
                    grip=(lh + Vector((.5, .15, .25)), lh, 32), grip2=(lh + Vector((-.35, .15, .5)), lh, 32),
                    grip3=(lh + Vector((-.36, .22, -.32)), lh, 28),
                    mouth=(pose.at["Head"][0] + Vector((-.35, .06, .30)), pose.at["Head"][0] + Vector((0, .04, .09)), 26),
                    far=(lh + Vector((-.36, .16, .16)), lh + Vector((-.04, .02, .03)), 22),
                    under=(lh + Vector((-.20, -.30, .22)), lh + Vector((-.03, 0, .03)), 24),
                    mouthl=(pose.at["Head"][0] + Vector((.40, -.08, .16)), pose.at["Head"][0] + Vector((0, .04, .09)), 26),
                    cork=(rh + Vector((-.15, .25, .55)), rh, 32), cork2=(rh + Vector((-.45, .3, -.1)), rh, 32))
        for view, (eye, aim, wide) in eyes.items():
            if spec["views"] and view not in spec["views"]:
                continue
            camera.location = O.STAND @ eye
            camera.rotation_euler = (O.STAND @ aim - camera.location).to_track_quat("-Z", "Y").to_euler()
            camera.data.angle = math.radians(wide)
            scene.render.filepath = os.path.join(folder, "film", "%s_%s_%02d.jpg" % (who, view, frame))
            bpy.ops.render.render(write_still=True)


def main():
    words = sys.argv[sys.argv.index("--") + 1:]
    poses, film = "--poses" in words, "--film" in words
    words = [w for w in words if not w.startswith("--")]
    model, said, who, folder = os.path.abspath(words[0]), words[1], words[2], os.path.abspath(words[3])
    os.makedirs(folder, exist_ok=True)
    with open(said, encoding="utf-8") as handle:
        read = json.load(handle)
    body = O.Body(read)
    rest = {n: Quaternion(b["rest"][3:]).normalized() for n, b in read["bones"].items()}
    body.rests = {n: rest[p].inverted() @ rest[n] if (p := body.parent[n]) else rest[n] for n in rest}
    body.moved = [n for n in body.order if n in O.MAPS["meshy_graft"]]
    O.solve = plain[0] = solve
    O.draw = draw
    spec = spec_for(body, who)
    if poses:
        write_poses(body, spec, os.path.join(folder, who + ".pose.json"))
    else:
        O.CLIPS["Drink_Flask"] = lambda b: spec
        O.make("Drink_Flask", body, model, folder, film)
    # The ends of a crossing fall between frames: only what is drawn is said.
    for t in [t for t in sorted(REPORT) if abs(t * O.FPS - round(t * O.FPS)) < 1e-6][::2]:
        far, wrung, right, left_arm, right_arm, missed = REPORT[t]
        print("DRINK %.2f rim-lips %.1f cm  wrist L %.0f R %.0f  elbow L %.0f, %.0f down R %.0f, %.0f down  %s" % (
            t, far, wrung, right, *left_arm, *right_arm, " ".join("%s short %.3f" % m for m in missed.items())))


if __name__ == "__main__":
    main()
