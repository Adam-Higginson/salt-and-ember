"""The rescue at the old stone: the grab, the grip that slips, the moment it breaks, and after.

    blender -b --factory-startup --python tools/anim/shrine_clips.py -- SAID_JSON POSES_JSON MADE_JSON

SAID_JSON is the recorded shots, from `shrine_film.gd -- read`, and MADE_JSON goes back in with
`shrine_film.gd -- write`. Always read them from the shots as they were first recorded (git show
04815c7a:data/art/night/shrine_pull.res): the grip is laid over what is there. POSES_JSON is a
twin's, from sample_poses.tscn, with Cal:0 and Idle.

    startle  (kneel)  both on their feet: Clem steps back from it with a hand up, the player reaches
    wrap     (pull)   the strand comes, and the hand is drawn back from it too late
    catch, brace, hold (pull)  the hands: wrist to wrist, thumbs across; it slips twice, and holds
    ..._loose         the same, as they are while nobody is hauling
    free     (pull)   one last heave, it breaks, Clem is flung in on the player, down on their knees
    push     (kneel)  ducking from it, turned from the flash, up to look, and the breath let go
    rest     (kneel)  leaning together, breathing (loops)

Everything but `startle` is in metres from the foot of the stone: +X across to Clem's side, +Y up,
+Z towards the camera. `startle` is in each one's own space, as opening_clips.py has it.
"""

import json
import math
import os
import sys

from mathutils import Quaternion, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import opening_clips as O  # noqa: E402

FPS = 30
# Frames of the strand coming before `wrap` as it was recorded.
LEAD = 13
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
WHO = ("Hero", "Clem")
LIMBS = (("UpperArm", "LowerArm", "Hand"), ("UpperLeg", "LowerLeg", "Foot"))
turned, curve = O.turned, O.curve


class Bones:
    """The skeleton as it rests, for opening_clips' Pose and hands."""

    def __init__(self, said):
        self.parent = {n: b["parent"] for n, b in said.items()}
        depth = lambda n: 0 if not self.parent[n] else 1 + depth(self.parent[n])
        self.order = sorted(self.parent, key=depth)
        self.cal = {n: (Vector(b["rest"][:3]), Quaternion(b["rest"][3:]).normalized()) for n, b in said.items()}
        self.offset, self.still = {}, {}
        for n in self.order:
            at, turn = self.cal[n]
            if self.parent[n]:
                p, q = self.cal[self.parent[n]]
                at, turn = q.inverted() @ (at - p), q.inverted() @ turn
            self.offset[n], self.still[n] = at, turn


def local(pose):
    """What a pose is made of: the hips' place, and every bone's turn in its parent."""
    parent = pose.b.parent
    return pose.at["Hips"][0].copy(), {
        n: pose.at[n][1].copy() if not parent[n] else pose.at[parent[n]][1].inverted() @ pose.at[n][1]
        for n in pose.b.order}


def built(bones, state):
    hips, turns = state
    return O.Pose(bones, turns, hips, turns["Hips"])


def mixed(a, b, share):
    return a[0].lerp(b[0], share), {n: a[1][n].slerp(b[1][n], share) for n in a[1]}


def recorded(bones, shot, who, frame):
    tracks = shot["tracks"]
    frame = min(frame, len(tracks[who + ":Hips|1"]) - 1)
    turns = {n: Quaternion(tracks[f"{who}:{n}|2"][frame]) if f"{who}:{n}|2" in tracks else bones.still[n].copy()
             for n in bones.order}
    return Vector(tracks[who + ":Hips|1"][frame]), turns


def ahead(pose):
    way = pose.at["Hips"][1] @ pose.b.cal["Hips"][1].inverted() @ Z
    return Vector((way.x, 0, way.z)).normalized()


def shape(pose, bend=0, lean=0, twist=0, nod=0, look=0, tilt=0, shrug=0, back=0):
    """More of each on top of what the pose has. Degrees, in the body's own directions: bend and nod
    are forward, lean and tilt to their left, twist and look to their left, back tips the hips."""
    front = ahead(pose)
    left = Y.cross(front)
    if back:
        pose.turn("Hips", turned(left, -back))
    for n in O.BACK:
        pose.turn(n, turned(Y, twist / 3) @ turned(left, bend / 3) @ turned(front, -lean / 3))
    for side, way in (("Left", 1), ("Right", -1)):
        if shrug:
            pose.turn(side + "Shoulder", turned(front, way * shrug))
    for n in ("Neck", "Head"):
        pose.turn(n, turned(Y, look / 2) @ turned(left, nod / 2) @ turned(front, -tilt / 2))


def reach(pose, side, end, goal, share=1.0, out=None):
    """The hand or foot at `goal`, the elbow or knee kept on the side it is."""
    upper, lower, tip = (side + n for n in LIMBS[0 if end == "Hand" else 1])
    turn = pose.at[tip][1].copy()
    pole = out or (pose.at[lower][0] - pose.at[upper][0].lerp(pose.at[tip][0], .5))
    if pole.length < .01:
        pole = Vector((0, -1, 0))
    missed = pose.limb(upper, lower, tip, goal, pole, share)
    pose.set_turn(tip, turn)
    return missed


def thumb(pose, side, much):
    """The thumb across, against the fingers."""
    turn = pose.at[side + "Hand"][1] @ pose.b.cal[side + "Hand"][1].inverted()
    cal = pose.b.cal
    along = (turn @ (cal[side + "MiddleProximal"][0] - cal[side + "Hand"][0])).normalized()
    across = (turn @ (cal[side + "IndexProximal"][0] - cal[side + "LittleProximal"][0])).normalized()
    palm = along.cross(across) * (1 if side == "Left" else -1)
    # Along the wrist it holds, then in against it.
    ways = (across * .75 + along * .8 + palm * .35 * much, along * 1.0 + across * .15 + palm * .55 * much,
            along * .8 - across * .35 * much + palm * .75 * much)
    for n, want in zip(("ThumbMetacarpal", "ThumbProximal", "ThumbDistal"), ways):
        n = side + n
        child = {"ThumbMetacarpal": "ThumbProximal", "ThumbProximal": "ThumbDistal"}.get(n[len(side):])
        was = (pose.at[side + child][0] - pose.at[n][0]).normalized() if child else last
        want = want.normalized()
        q = was.rotation_difference(want)
        pose.turn(n, q)
        last = want


def held_hand(pose, side, wrist, fingers, palm, grip, share, pole=None):
    upper, lower, tip = (side + n for n in LIMBS[0])
    pole = pole or (pose.at[lower][0] - pose.at[upper][0].lerp(pose.at[tip][0], .5))
    pose.limb(upper, lower, tip, wrist, pole, share)
    pose.set_turn(tip, pose.at[tip][1].slerp(O.hand_turn(pose.b, side, fingers, palm), share))
    O.close(pose.b, pose, side, grip, share)
    if share > .5:
        thumb(pose, side, min(1, grip * 1.6))


# How far up the other's arm each palm lies, how thick an arm is, and how far a palm is from its wrist.
ARM, PALM = .037, .056


def clasp(hero, clem, slid, grip, share=1.0, middle=None, open_hand=None):
    """The player's left hand and Clem's right, each round the other's wrist. `slid` is how far past
    the wrist they have hold: .07 the forearm, .02 the wrist, -.03 the hand, -.07 the fingers."""
    a, b = hero.at["LeftHand"][0], clem.at["RightHand"][0]
    line = (clem.at["RightUpperArm"][0] - hero.at["LeftUpperArm"][0]).normalized()
    line = Vector((line.x, line.y, line.z * .4)).normalized()
    over = (Y - line * Y.dot(line)).normalized()
    near = line.cross(over)
    # Aslant, so that fingers and thumb go round and don't lie along.
    slant = max(.25, .62 - max(0, -slid) * 4)
    mine = (line - near * slant - over * .10).normalized()
    theirs = (-line + near * slant + over * .10).normalized()
    apart = line * slid + over * ARM - mine * PALM
    middle = middle or a.lerp(b, .5)
    held_hand(hero, "Left", middle + apart * .5, mine, -over, grip if open_hand is None else open_hand, share)
    held_hand(clem, "Right", middle - apart * .5, theirs, over, grip, share)


def planted(state_pose, was):
    """Keeps both feet where they were."""
    for side in ("Left", "Right"):
        reach(state_pose, side, "Foot", was.at[side + "Foot"][0])


# ------------------------------------------------------------------ the shots
def gripped(bones, shot, name, loose=False):
    frames = len(shot["tracks"]["Hero:Hips|1"])
    out = []
    for i in range(frames):
        t = i / FPS
        hero, clem = (built(bones, recorded(bones, shot, w, i)) for w in WHO)
        if loose:
            give(hero, clem, bones, {"catch": .4, "brace": 1, "hold": 1}[name])
        slip = .05 if loose else 0
        if name == "catch":
            # The hand comes down open and shuts as it lands.
            share = curve([(.12, 0), (.36, 1)], t)
            slid = curve([(.3, .03), (.4, .085), (.6, .07)], t)
            grip = curve([(.26, .05), (.4, .72), (.5, .62)], t)
            clasp(hero, clem, slid - slip * O.ease((t - .45) / .2), max(.3, grip), share, open_hand=grip)
        elif name == "brace":
            clasp(hero, clem, .07 - slip, .64)
        else:
            slid, grip, share, middle = hold_at(hero, clem, bones, t)
            clasp(hero, clem, slid - slip * (1 - .75 * O.ease((.05 - slid) / .08)), grip, share, middle)
        if name in ("brace", "hold"):
            # The other hand clamped over the first, until the first slip tears it off.
            on = 1 - (O.ease((t - 1.40) / .16) if name == "hold" else 0)
            wrist = clem.at["RightHand"][0]
            up = (clem.at["RightLowerArm"][0] - wrist).normalized()
            if on > 0:
                held_hand(hero, "Right", wrist + up * .015 + Vector((-.035, -.05, .045)), Vector((.5, .85, -.1)),
                          Vector((.1, .05, -1)), .5, on, Vector((-.1, -1, .3)))
        out.append((local(hero), local(clem)))
    return out


def give(hero, clem, bones, much):
    """With nobody hauling: Clem goes a little to the fog, and the player is dragged after."""
    for pose, way, more in ((clem, Vector((.045, .004, -.006)), dict(lean=-3, nod=-5)),
                            (hero, Vector((.026, -.004, 0)), dict(bend=8, nod=-3, shrug=5))):
        was = built(bones, local(pose))
        pose.at = {n: (p + way * much, q) for n, (p, q) in pose.at.items()}
        shape(pose, **{k: v * much for k, v in more.items()})
        planted(pose, was)


def seen_coming(bones, shot):
    """`wrap`, with a moment before it: the hand drawn back from what's coming for it."""
    out = []
    for i in range(LEAD + len(shot["tracks"]["Hero:Hips|1"])):
        t = i / FPS
        hero, clem = (built(bones, recorded(bones, shot, w, max(0, i - LEAD))) for w in WHO)
        back = curve([(0, .35), (.3, 1), (.4, .9), (.5, -.12), (.62, 0)], t)
        if abs(back) > .001:
            reach(clem, "Left", "Hand", clem.at["LeftHand"][0] + Vector((-.075, .05, .01)) * back)
            shape(clem, bend=-3 * back, twist=-3 * back, shrug=5 * back)
        out.append((local(hero), local(clem)))
    return out


def hold_at(hero, clem, bones, t):
    """Two jerks: off the forearm to the wrist, off the wrist to the hand. Then it holds."""
    slid = curve([(0, .07), (1.36, .058), (1.47, .012), (1.56, .02), (2.0, .012), (2.12, -.044), (2.22, -.034), (2.4, -.036)], t)
    gone = .07 - slid
    was = built(bones, local(clem))
    middle = hero.at["LeftHand"][0].lerp(clem.at["RightHand"][0], .5) + X * gone * .35
    clem.at = {n: (p + X * gone * .9 - Y * gone * .15, q) for n, (p, q) in clem.at.items()}
    planted(clem, was)
    jolt = curve([(1.36, 0), (1.45, 1), (1.7, 0), (2.02, 0), (2.11, 1), (2.4, .35)], t)
    shape(clem, nod=-8 * jolt, look=-6 * jolt)
    shape(hero, bend=5 * jolt, nod=4 * jolt)
    grip = curve([(0, .62), (1.38, .58), (1.45, .42), (1.62, .66), (2.02, .6), (2.09, .45), (2.2, .8)], t)
    return slid, grip, 1.0, middle


def free(bones, shots):
    hold = shots["hold"]
    kneel = shots["together"]
    last = len(hold["tracks"]["Hero:Hips|1"]) - 1
    hero0, clem0 = (built(bones, recorded(bones, hold, w, last)) for w in WHO)
    slid, grip, _, middle = hold_at(hero0, clem0, bones, 2.4)
    clasp(hero0, clem0, slid, grip, 1, middle)
    heroK, clemK = (recorded(bones, kneel, w, 0) for w in WHO)
    planted_h, planted_c = built(bones, local(hero0)), built(bones, local(clem0))

    def made(base, hips, hands=(), feet=None, **more):
        pose = built(bones, (Vector(hips), dict(base[1])))
        shape(pose, **more)
        if feet:
            planted(pose, feet)
        for side, goal, fingers, palm, shut in hands:
            held_hand(pose, side, Vector(goal), Vector(fingers), Vector(palm), shut, 1.0,
                      Vector((0, -.6, .5 if (side == "Right") == (base is heroK or base in flight_h) else -.5)))
        return local(pose)
    flight_h = []
    h0, c0 = local(hero0), local(clem0)
    # One last heave: down and back, everything taut.
    p = built(bones, h0)
    p.at = {n: (q + Vector((-.012, -.05, 0)), r) for n, (q, r) in p.at.items()}
    shape(p, back=6, bend=-4, nod=8)
    planted(p, planted_h)
    c = built(bones, c0)
    c.at = {n: (q + Vector((-.02, .005, 0)), r) for n, (q, r) in c.at.items()}
    shape(c, nod=-10, tilt=8)
    planted(c, planted_c)
    clasp(p, c, -.04, .85, 1)
    h1, c1 = local(p), local(c)
    # It gives: Clem comes off the ground after the hand, the freed arm left behind in the air.
    halfC = mixed(c1, clemK, .55)
    c2 = made(halfC, (.04, .13, 3.02), [("Left", (.50, .50, 3.20), (.7, .7, 0), (.6, -.6, .3), .15),
                                         ("Right", (-.30, .37, 2.95), (-1, .1, 0), (0, -1, 0), .3)], bend=8, nod=-14, tilt=6)
    halfH = mixed(h1, heroK, .3)
    h2 = made(halfH, (-.58, .06, 2.99), [("Left", (-.24, .36, 2.95), (1, .1, 0), (0, -1, 0), .4),
                                          ("Right", (-.28, .32, 3.22), (1, .2, 0), (0, 0, -1), .1)], back=10, nod=6)
    # Caught, both going over and down.
    c3 = made(mixed(c1, clemK, .8), (-.16, .06, 3.04), [("Left", (-.62, .34, 3.13), (-.9, 0, -.5), (.3, 0, -1), .3),
                                                         ("Right", (-.60, .36, 2.93), (-.9, 0, .4), (.3, 0, 1), .3)], bend=20, nod=14, tilt=-8)
    h3 = made(mixed(h1, heroK, .65), (-.57, .03, 3.02), [("Left", (-.12, .28, 2.93), (.9, -.1, .4), (-.3, 0, 1), .35),
                                                          ("Right", (-.12, .20, 3.18), (.9, -.1, -.4), (-.3, 0, -1), .35)], back=8, bend=10, nod=8, tilt=8)

    def hug(drop, more):
        ch = (-.115, -.095 - drop, 3.05)
        hh = (-.50, -.05 - drop, 3.04)
        cl = made(clemK, ch, [("Left", (-.60, .20 - drop, 3.14), (-.8, .2, -.6), (.3, 0, -1), .35),
                              ("Right", (-.58, .26 - drop, 2.94), (-.8, .2, .5), (.3, 0, 1), .35)], bend=16 + more, nod=11 + more, look=34, tilt=-10, shrug=8)
        he = made(heroK, hh, [("Left", (-.03, .20 - drop, 2.95), (.8, .1, .6), (-.3, 0, 1), .35),
                              ("Right", (-.02, .12 - drop, 3.17), (.8, .1, -.5), (-.3, 0, -1), .35)], bend=14 + more, nod=-8 + more, look=-30, tilt=6, shrug=6)
        return he, cl
    h4, c4 = hug(.045, 9)
    h5, c5 = hug(-.006, 0)
    h6, c6 = hug(.004, 3)
    # And begins to draw back, to see that it's true.
    c7 = made(clemK, (.05, -.10, 3.05), [("Left", (-.27, .20, 3.20), (-1, .2, -.1), (0, -1, 0), .3),
                                         ("Right", (-.27, .22, 2.99), (-1, .2, .1), (0, -1, 0), .3)], bend=5, nod=2)
    h7 = made(heroK, (-.45, -.05, 3.05), [("Left", (-.12, .20, 2.97), (1, 0, .1), (0, -1, 0), .35),
                                          ("Right", (-.12, .16, 3.20), (1, 0, -.1), (0, -1, 0), .35)], bend=6, nod=4)
    keysH = [(0, h0), (.40, h1), (.55, h2), (.68, h3), (.93, h4), (1.10, h5), (1.42, h6), (2.05, h7)]
    keysC = [(0, c0), (.42, c1), (.56, c2), (.69, c3), (.95, c4), (1.12, c5), (1.45, c6), (2.05, c7)]
    length = 2.0
    out = []
    for i in range(round(length * FPS) + 1):
        t = i / FPS
        out.append((through(keysH, t), through(keysC, t)))
    return length, smoothed(out, .9)


def through(keys, t):
    """Through poses on time, not stopping at those on the way."""
    k = max(i for i, key in enumerate(keys) if key[0] <= t + 1e-6)
    if k == len(keys) - 1:
        return keys[k][1]
    (t0, a), (t1, b) = keys[k], keys[k + 1]
    u = (t - t0) / (t1 - t0)
    prev = keys[k - 1] if k else None
    follow = keys[k + 2] if k + 2 < len(keys) else None
    e = O.ease(u)
    # Half eased, half straight through, in the quick ones.
    quick = t1 - t0 < .3
    share = (u * .6 + e * .4) if quick else e
    hips = Vector([curve([(q[0], q[1][0][axis]) for q in (prev, keys[k], keys[k + 1], follow) if q], t) for axis in range(3)])
    return hips, {n: a[1][n].slerp(b[1][n], share) for n in a[1]}


def smoothed(frames, wide):
    """Takes the corners off."""
    out = []
    for i in range(len(frames)):
        pair = []
        for who in range(2):
            total, hips, turns = 0, Vector(), None
            for d in range(-2, 3):
                j = min(max(i + d, 0), len(frames) - 1)
                w = math.exp(-.5 * (d / wide) ** 2)
                total += w
                there = frames[j][who]
                hips += there[0] * w
                turns = dict(there[1]) if turns is None else {n: turns[n].slerp(there[1][n], w / total) for n in turns}
            pair.append((hips / total, turns))
        out.append(tuple(pair))
    return out


def huddled(bones, shot, base_at, say):
    """The two of them in the huddle, with more laid over it. Hands stay where they lay."""
    out = []
    pair = [built(bones, recorded(bones, shot, w, round(base_at * FPS))) for w in WHO]
    was = [built(bones, local(p)) for p in pair]
    # Where the player's left hand lies on Clem's back.
    on = was[1].at["UpperChest"]
    spot = on[1].inverted() @ (was[0].at["LeftHand"][0] - on[0])
    turn = on[1].inverted() @ was[0].at["LeftHand"][1]
    for pose, first, more in zip(pair, was, say):
        sink = more.pop("y", 0)
        pose.at = {n: (p + Y * sink, q) for n, (p, q) in pose.at.items()}
        shape(pose, **more)
        for side in ("Left", "Right"):
            # The knees and feet don't move: they are on the ground.
            reach(pose, side, "Foot", first.at[side + "Foot"][0])
            if not (pose is pair[0] and side == "Left"):
                goal = first.at[side + "Hand"][0] + Y * sink
                turn_was = first.at[side + "Hand"][1]
                reach(pose, side, "Hand", goal)
                pose.set_turn(side + "Hand", turn_was)
    now = pair[1].at["UpperChest"]
    reach(pair[0], "Left", "Hand", now[0] + now[1] @ spot)
    pair[0].set_turn("LeftHand", now[1] @ turn)
    return local(pair[0]), local(pair[1])


def push_say(t):
    """The fog leans in for 2.3 s, then the bell, and it runs. Lengths as night_shrine.gd has them."""
    duck = curve([(.35, 0), (.6, -.12), (1.05, .8), (1.7, .85), (2.2, 1.08), (2.34, 1.0), (2.75, .15), (3.1, 0)], t)
    duck_c = curve([(.25, 0), (.48, -.1), (.92, .9), (1.6, .92), (2.15, 1.15), (2.38, 1.05), (2.95, .2), (3.3, 0)], t)
    flash = curve([(2.28, 0), (2.42, 1), (2.62, .8), (3.05, 0)], t)
    follow = curve([(2.7, 0), (3.2, 1), (4.1, .7), (4.9, 0)], t)
    breath = curve([(3.3, 0), (3.95, 1), (4.15, 1), (4.85, -1), (5.5, -.55), (6.4, -.6)], t)
    breath_c = curve([(3.5, 0), (4.15, 1), (4.35, 1), (5.05, -1), (5.7, -.6), (6.4, -.65)], t)
    lean = curve([(4.5, 0), (5.35, 1.08), (5.8, 1)], t)
    hero = dict(y=-.02 * duck - .006 * max(0, -breath), bend=15 * duck - 4 * max(0, breath) + 5 * max(0, -breath),
                lean=9 * duck + 3 * lean, nod=22 * duck - 5 * follow + 3 * max(0, -breath), tilt=10 * duck + 6 * lean,
                look=-26 * flash + 16 * follow, shrug=10 * duck + 7 * breath)
    clem = dict(y=-.024 * duck_c - .006 * max(0, -breath_c), bend=17 * duck_c - 4 * max(0, breath_c) + 5 * max(0, -breath_c),
                lean=-9 * duck_c - 5 * lean, nod=24 * duck_c - 6 * follow + 4 * lean, tilt=-10 * duck_c - 8 * lean,
                look=-30 * flash + 12 * follow, shrug=11 * duck_c + 7 * breath_c)
    return [hero, clem]


def rest_say(t):
    """From where `push` leaves them, a slow breath each, not together."""
    a, b = math.sin(math.tau * t / 4), math.sin(math.tau * (t / 4 - .18)) - math.sin(math.tau * -.18)
    end = push_say(6.4)
    end[0].update(bend=end[0]["bend"] - 1.6 * a, shrug=end[0]["shrug"] + 2.2 * a, nod=end[0]["nod"] + .9 * a)
    end[1].update(bend=end[1]["bend"] - 1.7 * b, shrug=end[1]["shrug"] + 2.2 * b, tilt=end[1]["tilt"] - .8 * b)
    return end


def startled(body):
    """On their feet, each in their own space, with the fog coming from ahead of them both."""
    flat = body.cal["LeftFoot"][0].y
    lf, rf = (body.clips["Idle"][0][s + "Foot"][0] for s in ("Left", "Right"))
    base = body.clips["Idle"][0]["Hips"][0] - body.cal["Hips"][0]
    high = body.clips["Idle"][0]["Hips"][0].y
    # Clem gives ground: the head back first, then a half step, a hand up between.
    clem = dict(length=2.4, say=dict(
        face=[(0, 0), (.45, 0), (.95, -16), (1.5, -20), (2.4, -22)],
        x=[(0, base.x), (.5, base.x + .02), (.9, base.x - .02), (2.4, base.x - .02)],
        z=[(0, base.z), (.32, base.z + .01), (.85, base.z - .13), (1.2, base.z - .15), (1.9, base.z - .16), (2.4, base.z - .19)],
        y=[(0, high), (.35, high + .004), (.62, high - .035), (.95, high - .012), (1.15, high - .035), (2.4, high - .05)],
        bend=[(0, 0), (.3, -3), (.75, -7), (1.2, 5), (1.8, 8), (2.4, 11)],
        lean=[(0, 0), (.6, -4), (1.2, -3), (2.4, -4)],
        twist=[(0, 0), (.6, -8), (1.1, -16), (2.4, -20)],
        look=[(0, 0), (.4, 4), (.9, 20), (1.3, 26), (2.4, 32)],
        nod=[(0, 0), (.25, 7), (.6, -4), (1.1, 6), (1.8, 9), (2.4, 12)],
        tilt=[(0, 0), (.3, 5), (.9, -5), (2.4, -8)],
        shrug=[(0, 0), (.5, 7), (1.2, 10), (2.4, 13)],
        out_R=[(0, 0), (.6, 14), (1.2, 9), (2.4, 10)], swing_R=[(0, 0), (.7, -16), (1.4, -10), (2.4, -12)],
        elbow_R=[(0, 0), (.7, 18), (2.4, 24)]), **{
        "from": [("Idle", None, 1)],
        "LeftFoot": [(0, lf.x, flat, lf.z, 6, 0), (1.42, .03), (1.72, lf.x - .01, flat, lf.z - .09, -4, 0)],
        "RightFoot": [(0, rf.x, flat, rf.z, -8, 0), (.48, .055), (.82, rf.x - .02, flat, rf.z - .27, -46, 0)],
        "LeftHand": dict(carried=True, held=[(.55, 0), (1.05, 1)],
                         wrist=([(.55, .24), (1.05, .13), (2.4, .10)], [(.55, -.2), (1.0, .06), (1.2, .12), (2.4, .11)],
                                [(.55, .12), (1.0, .27), (1.2, .30), (1.9, .27), (2.4, .25)]),
                         fingers=([(.55, 0), (1.05, -.25)], [(.55, -.8), (1.05, 1)], [(.55, .6), (1.05, .15)]),
                         palm=([(.55, -1), (1.05, 0)], [(.55, 0), (1.05, 0)], [(.55, 0), (1.05, 1)]), elbow=(.8, -.9, .1), grip=[(.6, .3), (1.05, .08), (2.4, .18)])})
    # The player sees it later, looks from it to Clem, and goes.
    hero = dict(length=2.4, say=dict(
        face=[(0, 0), (1.3, 0), (2.4, 4)],
        x=[(0, base.x), (1.1, base.x + .02), (1.7, base.x - .01), (2.4, base.x)],
        z=[(0, base.z), (.55, base.z - .015), (1.15, base.z - .03), (1.6, base.z + .10), (2.0, base.z + .22), (2.4, base.z + .26)],
        y=[(0, high), (.55, high + .002), (1.2, high - .045), (1.65, high - .05), (2.4, high - .085)],
        bend=[(0, 0), (.55, -4), (1.2, 7), (1.8, 15), (2.4, 19)],
        lean=[(0, 0), (1.3, -3), (2.0, 2)],
        twist=[(0, 0), (1.15, 7), (1.75, -18), (2.4, -20)],
        look=[(0, 0), (.6, 0), (1.2, -4), (1.8, 14), (2.4, 16)],
        nod=[(0, 0), (.35, 5), (.6, -5), (1.2, -2), (1.9, -8), (2.4, -10)],
        shrug=[(0, 0), (.6, 6), (1.3, 3), (2.4, 5)],
        out_R=[(0, 0), (1.3, 6), (2.0, 20), (2.4, 18)], swing_R=[(0, 0), (1.2, 8), (1.9, -28), (2.4, -24)],
        elbow_R=[(0, 0), (1.9, 30), (2.4, 28)]), **{
        "from": [("Idle", None, 1)],
        "LeftFoot": [(0, lf.x, flat, lf.z, 6, 0), (1.32, .06), (1.72, lf.x - .01, flat, lf.z + .33, 2, 0)],
        "RightFoot": [(0, rf.x, flat, rf.z, -8, 0), (1.95, .0), (2.4, rf.x, flat + .03, rf.z + .02, -10, 22)],
        "LeftHand": dict(carried=True, held=[(1.2, 0), (1.75, 1)],
                         wrist=([(1.2, .22), (1.8, .10), (2.4, .08)], [(1.2, -.25), (1.75, .02), (2.4, .02)],
                                [(1.2, .10), (1.75, .36), (2.05, .42), (2.4, .41)]),
                         fingers=([(1.2, 0), (1.8, 0)], [(1.2, -.7), (1.8, .1)], [(1.2, .7), (1.8, 1)]),
                         palm=([(1.2, -1), (1.8, -.5)], [(1.2, 0), (1.8, -.8)], (0)), elbow=(.6, -1, 0), grip=[(1.2, .3), (1.8, .06), (2.4, .1)])})
    out = []
    for i in range(round(2.4 * FPS) + 1):
        pair = []
        for spec in (hero, clem):
            pose, _ = O.solve(body, spec, i / FPS)
            hips, turns = local(pose)
            pair.append((hips, turns))
        out.append(tuple(pair))
    return out


# ------------------------------------------------------------------ putting it together
def tracks(frames, names, keep=None):
    out = dict(keep or {})
    for who, w in enumerate(WHO):
        out[w + ":Hips|1"] = [[round(v, 5) for v in f[who][0]] for f in frames]
        for n in names:
            out[f"{w}:{n}|2"] = [[round(v, 6) for v in f[who][1][n]] for f in frames]
    return out


def look_from(eye, target):
    """A camera's turn, looking at the target."""
    back = (Vector(eye) - Vector(target)).normalized()
    side = Y.cross(back).normalized()
    return O.Matrix((side, back.cross(side), back)).transposed().to_quaternion()


# Where the camera stands for the grip, and what it looks at: from the first of
# each pair to the second. Clem's far arm, and what has hold of it, stays in view.
SEEN = {
    "catch": (((.16, .56, 4.12), (.20, .30, 2.95)), ((.24, .53, 4.06), (.26, .32, 2.95)), 38, 1.5),
    "brace": (((-.12, .50, 4.62), (.04, .36, 2.95)), ((-.06, .49, 4.52), (.07, .35, 2.95)), 36, 1.9),
    "hold": (((.20, .44, 4.14), (.21, .30, 2.95)), ((.23, .43, 4.04), (.24, .29, 2.95)), 38, 1.5),
}


def lights(shot):
    return {k: v for k, v in shot["tracks"].items() if k.split("|")[0] in
            ("Camera", "Rim", "Fill", "Fog:coil", "Fog:tight", "Fog:coil_a")}


def seen_from(shot, name):
    """The shot's lights and fog as recorded, through a camera that takes in the far arm."""
    keep = {k: v for k, v in lights(shot).items() if not k.startswith("Camera")}
    count = len(shot["tracks"]["Hero:Hips|1"])
    first, last, _, _ = SEEN[name]
    eyes = []
    for i in range(count):
        t, u = i / FPS, i / max(1, count - 1)
        jolt = sum(math.exp(-((t - w) / .05) ** 2) for w in ((1.45, 2.10) if name == "hold" else ()))
        eye, aim = (Vector(a).lerp(Vector(b), u) + Y * .008 * jolt for a, b in zip(first, last))
        eyes.append((eye, look_from(eye, aim)))
    keep["Camera|1"] = [list(e[0]) for e in eyes]
    keep["Camera|2"] = [list(e[1]) for e in eyes]
    return keep


def main():
    words = [os.path.abspath(w) for w in sys.argv[sys.argv.index("--") + 1:]]
    with open(words[0]) as file:
        said = json.load(file)
    with open(words[1]) as file:
        body = O.Body(json.load(file))
    bones = Bones(said["bones"])
    shots = said["shots"]
    names = [k.split(":")[1].split("|")[0] for k in shots["hold"]["tracks"] if k.startswith("Hero:") and k.endswith("|2")]
    made = {}
    wrap = shots["wrap"]
    keep = {k: [v[0]] * LEAD + v for k, v in lights(wrap).items()}
    count = LEAD + len(wrap["tracks"]["Hero:Hips|1"])
    keep["Fog:reach|0"] = [[round(O.ease(i / FPS / .42), 4)] for i in range(count)]
    made["wrap"] = dict(film="pull", length=wrap["length"] + LEAD / FPS, meta=wrap["meta"],
                        tracks=tracks(seen_coming(bones, wrap), names, keep))
    for name in ("catch", "brace", "hold"):
        shot = shots[name]
        made[name + "_loose"] = dict(film="pull", length=shot["length"], meta={},
                                     tracks=tracks(gripped(bones, shot, name, True), names))
        made[name] = dict(film="pull", length=shot["length"],
                          meta=dict(shot["meta"], fov=float(SEEN[name][2]), focus=SEEN[name][3]),
                          tracks=tracks(gripped(bones, shot, name), names, seen_from(shot, name)))
    length, frames = free(bones, shots)
    hold = shots["hold"]
    count = len(frames)
    keep = {k: [v[-1]] * count for k, v in lights(hold).items()}
    eyes = []
    for i in range(count):
        t = i / FPS
        jolt = curve([(.40, 0), (.46, 1), (.56, -.5), (.68, .25), (.93, .7), (1.03, -.2), (1.25, 0)], t)
        eye = Vector((curve([(0, .16), (.42, .20), (.7, .0), (2.0, -.10)], t), .50 + .012 * jolt, curve([(0, 5.0), (.42, 5.05), (1.0, 4.85), (2.0, 4.62)], t)))
        aim = Vector((curve([(0, .14), (.42, .16), (.75, -.12), (2.0, -.22)], t), curve([(0, .24), (.5, .24), (1.0, .10), (2.0, .11)], t) + .02 * jolt, 3.02))
        eyes.append((eye, look_from(eye, aim)))
    keep["Camera|1"] = [list(e[0]) for e in eyes]
    keep["Camera|2"] = [list(e[1]) for e in eyes]
    keep["Rim|1"] = [[.7, 1.1, 2.3]] * count
    keep["Fill|1"] = [[-.3, .9, 4.4]] * count
    keep["Fog:snap|0"] = [[round(1 - (1 - max(0, min(1, (i / FPS - .43) / .45))) ** 2.5, 4)] for i in range(count)]
    made["free"] = dict(film="pull", length=length, meta=dict(hold["meta"], fov=38.0, focus=3.2, rim=3.4, fill=.75, exposure=.6),
                        tracks=tracks(frames, names, keep))
    huddle = shots["huddle"]
    for name, seconds, say in (("push", 6.4, push_say), ("rest", 4.0, rest_say)):
        frames = [huddled(bones, huddle, min(4.2 + i / FPS * .27, 5.9) if name == "push" else 4.2 + 6.4 * .27,
                          say(i / FPS)) for i in range(round(seconds * FPS) + 1)]
        made[name] = dict(film="kneel", length=seconds, meta={}, tracks=tracks(frames, names))
    made["startle"] = dict(film="kneel", length=2.4, meta={}, tracks=tracks(startled(body), names))
    with open(words[2], "w") as file:
        json.dump(made, file)
    print("MADE", ", ".join(made))


if __name__ == "__main__":
    main()
