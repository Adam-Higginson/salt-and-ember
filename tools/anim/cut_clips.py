"""The twins' knife swings, with their boots on the ground, and a follow-through for every one (#1006).

    blender -b --factory-startup --python tools/anim/cut_clips.py -- MODEL.glb POSES.json OUT_FOLDER [CLIP ...]

POSES.json is from sample_poses.gd (Cal, Idle, and the library's Sword_ clips as the twins play them). The
library's swings were made for a longer-legged body: on the twins the boots hang up to a hand above the floor.
The swing itself is kept. A boot that should be down is put flat, or on its ball with the heel up, and the hips
come down with it.

A cut slides its feet on purpose, because the game carries the body forward as it lands. A follow-through doesn't move:
there the feet stay where the cut left them, step home one after the other, and end in Idle to the last
finger. The heavy cut's and the spin's come out of the part of the library's clip that the game never plays.
"""

import json
import math
import os
import sys

from mathutils import Quaternion, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import opening_clips as O  # noqa: E402

SIDES = ("Left", "Right")
# clip: the library's clip, from, to; when each boot is down, in seconds of the new clip; and, for a
# follow-through, when each boot steps home and when the body starts to settle into standing.
ALWAYS = [(-1.0, 9.0)]
CLIPS = {
    "Sword_Idle": dict(of="Sword_Idle", start=0.0, end=50 / 30, down=(ALWAYS, ALWAYS), loops=True),
    "Sword_Regular_A": dict(of="Sword_Regular_A", start=0.0, end=0.43, down=(ALWAYS, ALWAYS)),
    "Sword_Regular_A_Rec": dict(of="Sword_Regular_A_Rec", start=0.0, end=0.9,
                                home=((0.16, 0.42), (0.40, 0.62)), settles=0.42),
    "Sword_Regular_B": dict(of="Sword_Regular_B", start=0.0, end=0.53, down=(ALWAYS, ALWAYS)),
    "Sword_Regular_B_Rec": dict(of="Sword_Regular_B_Rec", start=0.1, end=1.03,
                                home=((0.24, 0.56), (0.54, 0.76)), settles=0.5),
    "Sword_Heavy_Combo": dict(of="Sword_Heavy_Combo", start=2.2, end=2.8,
                              down=(ALWAYS, [(-1.0, 0.03), (0.40, 9.0)])),
    "Sword_Heavy_Rec": dict(of="Sword_Heavy_Combo", start=3.07, end=4.17,
                            home=((0.20, 0.54), (0.50, 0.74)), settles=0.5),
    "Sword_Regular_C": dict(of="Sword_Regular_C", start=0.0, end=0.75,
                            down=([(-1.0, 0.05), (0.65, 9.0)], [(-1.0, 0.30)])),
    "Sword_Regular_C_Rec": dict(of="Sword_Regular_C", start=0.97, end=1.95,
                                home=((0.40, 0.62), (0.10, 0.42)), settles=0.42),
    # Up off their back once they've been knocked over. The boots are the clip's own until they are both under them.
    "Get_Up": dict(of="LayToIdle", start=0.42, end=1.52, down=([(0.24, 9.0)], [(0.24, 9.0)]),
                   homes=0.62, home=((0.76, 0.95), (0.90, 1.10)), settles=0.70),
}
# How far a boot is off the ground as it steps home, in metres, and how long one takes to come down or leave.
STEP, SOFT = 0.055, 0.07
# How high the ankle is over the sole, in metres.
SOLE = 0.121
# How far the heel peels up as a boot leaves, in degrees.
PEEL = 20.0
# A heel lower than this (degrees) is a flat boot.
FLAT = 7.0
# How far the hips go over the boot that has the weight, in metres.
SWAY = 0.03
# How straight a leg may be.
REACH = 0.985


def smooth(u):
    u = min(max(u, 0.0), 1.0)
    return u * u * (3 - 2 * u)


def heading(way):
    return math.degrees(math.atan2(way.x, way.z))


class Swing:
    """One clip: where its boots go and how low its hips come, all worked out before any frame is written."""

    def __init__(self, body, spec):
        self.b, self.s = body, spec
        self.idle = body.clips["Idle"][0]
        self.length = spec["end"] - spec["start"]
        self.frames = int(round(self.length * O.FPS))
        self.drops = self.lowered()

    def source(self, t):
        """The clip's pose, over the spot the player stands on. The game starts every clip with its hips there, so
        a clip that has wandered off by its end makes the body slide back as the next one begins."""
        pose, first, last = self.raw(t), self.raw(0.0), self.raw(self.length)
        here, begun, ended = (p.at["Hips"][0] for p in (pose, first, last))
        stand = self.idle["Hips"][0]
        if self.homing(0.0):
            place = stand + Vector((SWAY * self.over(t), 0, 0))
            off = place - here
        else:
            off = (stand - begun).lerp(stand - ended, smooth(t / self.length))
        off.y = 0
        for n, (p, q) in pose.at.items():
            pose.at[n] = (p + off, q)
        return pose

    def homing(self, t):
        """Whether the boots are on their way home, or waiting to be, and not where the clip has them."""
        return "home" in self.s and t >= self.s.get("homes", 0.0)

    def over(self, t):
        """Which boot the weight is on as the other steps home: 1 for the left, -1 for the right."""
        out = 0.0
        for (begun, done), way in zip(self.s["home"], (-1, 1)):
            if begun < t < done:
                out += way * math.sin(math.pi * (t - begun) / (done - begun)) ** 2
        return out

    def raw(self, t):
        at = self.s["start"] + min(max(t, 0.0), self.length)
        frames = self.b.clips[self.s["of"]]
        at = min(at * O.FPS, len(frames) - 1)
        i = int(at)
        a, b = frames[i]["Hips"], frames[min(i + 1, len(frames) - 1)]["Hips"]
        pose = O.Pose(self.b, self.b.locals_of(self.s["of"], at / O.FPS), a[0].lerp(b[0], at - i),
                      a[1].slerp(b[1], at - i))
        if "settles" not in self.s:
            return pose
        # Home by the end: every joint a stander's, a little after the feet have started back.
        share = smooth((t - self.s["settles"]) / (self.length - self.s["settles"]))
        turns, stand = {n: self.b.local(pose.at, n)[1] for n in self.b.order}, self.b.locals_of("Idle", 0.0)
        return O.Pose(self.b, {n: turns[n].slerp(stand[n], share) for n in self.b.order},
                      pose.at["Hips"][0].lerp(self.idle["Hips"][0], share),
                      pose.at["Hips"][1].slerp(self.idle["Hips"][1], share))

    def boot(self, ball, yaw, heel, side, high=0.0):
        """The ankle and the toes of a boot whose ball is at `ball`, pointing along `yaw`, its heel up."""
        stood = self.idle
        flat = O.turned(O.UP, yaw - heading(stood[side + "Toes"][0] - stood[side + "Foot"][0]))
        toes = Vector((ball.x, stood[side + "Toes"][0].y + high, ball.z))
        across = O.turned(O.UP, yaw) @ O.LEFT
        foot = O.turned(across, heel) @ flat @ stood[side + "Foot"][1]
        ankle = toes - O.turned(across, heel) @ flat @ (stood[side + "Toes"][0] - stood[side + "Foot"][0])
        return ankle, foot, flat @ stood[side + "Toes"][1]

    def heel_of(self, pose, side):
        """How far the clip has the heel up, against a boot standing flat."""
        def slope(at):
            way = at[side + "Toes"][0] - at[side + "Foot"][0]
            return math.degrees(math.atan2(-way.y, math.hypot(way.x, way.z)))
        up = slope(pose.at) - slope(self.idle)
        return 0.0 if up < FLAT else up if up > 2 * FLAT else 2 * (up - FLAT)

    def wanted(self, pose, side, t):
        """Where a boot goes at `t`: (ankle, foot, toes), and how much of it is ours and not the clip's."""
        i = SIDES.index(side)
        if self.homing(t):
            begun, done = self.s["home"][i]
            first, stood = self.source(self.s.get("homes", 0.0)), self.idle
            ball, end = first.at[side + "Toes"][0], stood[side + "Toes"][0]
            yaw = heading(ball - first.at[side + "Foot"][0])
            turn = (heading(end - stood[side + "Foot"][0]) - yaw + 180) % 360 - 180
            u = min(max((t - begun) / (done - begun), 0.0), 1.0)
            gone = smooth(u)
            # The heel peels up first, trails through the step and is down just after the ball.
            heel = self.heel_of(first, side)
            peel = O.curve([(begun - 0.12, 0), (begun, 1), (done - 0.10, 0.15), (done + 0.03, 0)], t)
            heel = max(heel * (1 - smooth((t - begun) / (done - begun))), PEEL * peel)
            high = STEP * math.sin(math.pi * u) ** 1.2 if 0 < u < 1 else 0.0
            return self.boot(ball.lerp(end, gone), yaw + turn * gone, heel, side, high), 1.0
        share = 0.0
        for begun, done in self.s["down"][i]:
            share = max(share, smooth((t - begun) / SOFT + 1) * smooth((done - t) / SOFT + 1))
        ball = pose.at[side + "Toes"][0]
        return self.boot(ball, heading(ball - pose.at[side + "Foot"][0]), self.heel_of(pose, side), side), share

    def sunk(self, ankle, foot, side):
        """How far the sole of a boot is under the ground."""
        flat = foot @ self.idle[side + "Foot"][1].inverted()
        ahead = O.turned(O.UP, heading(self.idle[side + "Toes"][0] - self.idle[side + "Foot"][0]))
        floor = self.idle[side + "Foot"][0].y - SOLE
        return floor - min((ankle + flat @ (ahead @ Vector((0, -SOLE, z)))).y for z in (-0.06, 0.12))

    def lowered(self):
        """How far the hips move, up or down, frame by frame: with the boots, and low enough for both to reach."""
        needs = []
        for k in range(self.frames + 1):
            t = k / O.FPS
            pose = self.source(t)
            moved, held, most = 0.0, 0.0, 9.0
            for side in SIDES:
                (ankle, _f, _t), share = self.wanted(pose, side, t)
                if not self.homing(t):
                    moved += share * (ankle.y - pose.at[side + "Foot"][0].y)
                    held += share
                hip, knee = pose.at[side + "UpperLeg"][0], pose.at[side + "LowerLeg"][0]
                leg = REACH * ((knee - hip).length + (pose.at[side + "Foot"][0] - knee).length)
                out = math.hypot(hip.x - ankle.x, hip.z - ankle.z)
                if share > 0.5:
                    most = min(most, ankle.y + math.sqrt(max(leg * leg - out * out, 0.01)) - hip.y)
            needs.append((moved / max(held, 1.0), most))
        if self.s.get("loops"):
            mean = sum(min(n) for n in needs) / len(needs)
            return [mean] * len(needs)
        asked = [min(n) for n in needs]
        for _ in range(2):  # soft, but never higher than the legs can reach
            asked = [(asked[max(i - 1, 0)] + 2 * asked[i] + asked[min(i + 1, len(asked) - 1)]) / 4 for i in range(len(asked))]
        return [min(a, n[1]) for a, n in zip(asked, needs)]

    def pose(self, t):
        pose = self.source(t)
        at = min(max(t * O.FPS, 0), self.frames)
        i = min(int(at), self.frames - 1)
        drop = self.drops[i] + (self.drops[i + 1] - self.drops[i]) * (at - i)
        goals = {side: self.wanted(pose, side, t) for side in SIDES}
        for n, (p, q) in pose.at.items():
            pose.at[n] = (p + Vector((0, drop, 0)), q)
        missed = {}
        for side in SIDES:
            (ankle, foot, toes), share = goals[side]
            if share < 1:
                # Wherever the clip has a boot, it isn't in the ground.
                ankle, foot = (pose.at[side + "Foot"][0].lerp(ankle, share), pose.at[side + "Foot"][1].slerp(foot, share))
                toes, share = pose.at[side + "Toes"][1].slerp(toes, share), max(share, 1e-3)
                sunk = self.sunk(ankle, foot, side)
                if sunk <= 0 and share <= 1e-3:
                    continue
                ankle, share = ankle + Vector((0, max(sunk, 0), 0)), 1.0
            upper, lower, end = side + "UpperLeg", side + "LowerLeg", side + "Foot"
            was = {n: pose.at[n][1].copy() for n in (end, side + "Toes")}
            hip, knee = pose.at[upper][0], pose.at[lower][0]
            toe = foot @ self.idle[end][1].inverted() @ (self.idle[side + "Toes"][0] - self.idle[end][0])
            over = Vector((toe.x, 0, toe.z)).normalized()
            pole = knee - (hip + pose.at[end][0]) / 2
            if self.homing(t):
                # The clip's own knee is bent for a step it takes somewhere else: over the toes, soon after leaving.
                pole = pole.normalized().lerp(over, smooth((t - self.s.get("homes", 0.0)) / 0.3))
            else:
                # A nearly straight leg says nothing about which way its knee goes.
                pole += over * 0.05
            far = pose.limb(upper, lower, end, ankle, pole, share)
            if share > 0.99:
                missed[side] = far
            pose.set_turn(end, was[end].slerp(foot, share))
            pose.set_turn(side + "Toes", was[side + "Toes"].slerp(toes, share))
        return pose, missed


def main():
    words = sys.argv[sys.argv.index("--") + 1:]
    model, said, folder = (os.path.abspath(w) for w in words[:3])
    os.makedirs(folder, exist_ok=True)
    with open(said, encoding="utf-8") as handle:
        body = O.Body(json.load(handle))
    swings = {}

    def solve(at, spec, t):
        name = spec["clip"]
        if name not in swings:
            swings[name] = Swing(at, CLIPS[name])
        return swings[name].pose(t)

    O.solve = solve
    for name in words[3:] or CLIPS:
        said = CLIPS[name]
        O.CLIPS[name] = lambda _body, name=name, said=said: dict(
            length=said["end"] - said["start"], views=(), loops=said.get("loops", False), clip=name)
        O.make(name, body, model, folder, False)


if __name__ == "__main__":
    main()
