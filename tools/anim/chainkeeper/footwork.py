"""Blender 4.4 -b --factory-startup -P tools/anim/chainkeeper/footwork.py -- SOURCE.blend OUT.glb

The Chainkeeper's spin, wheel, wheel_left and escape with real footwork (#1180). Only the hips
and the legs are made again, over the arms, back and head of the clips he already has: those
carry the fight's timing, and nothing here moves it.

spin: a hammer thrower's turn. He steps his left foot in under his own weight, shoves off with
the right, goes round once on the ball of the left foot with the other leg trailing, and stamps
the right down wide to stop the iron. wheel: the same pivot, half as far, one shove and one
stamp. escape: he sinks, peels off his toes, reaches for the ground, and his knees take the
weight over five frames, the left foot a frame before the right.

Contacts (frames at 30 Hz), in the world while the game turns him:
  spin    R down 0-19 and from 44, L down 0-3, on its ball at the middle 10-49, home from 55
  wheel   R down 0-5 and from 12, L on its ball at the middle 5-11, home from 16
  escape  both down 0-13; L from 29, R from 30
Local forward is -Y, his left is +X, and a turn to his left is positive.
"""
import sys
from math import cos, pi, radians, sin, sqrt
from pathlib import Path

import bpy
from mathutils import Matrix, Quaternion, Vector as V

SOURCE, OUT = sys.argv[sys.argv.index("--") + 1:][:2]
CLIPS = ("spin", "wheel", "wheel_left", "escape")
HOME = V((.49, -.024, .22))
# From the ankle to the ball of the foot, flat on the floor.
BALL = V((0, -.24, -.22))

bpy.ops.wm.open_mainfile(filepath=SOURCE)
scene = bpy.context.scene
rig = bpy.data.objects["Chainkeeper"]
rest = {b.name: b.head_local.copy() for b in rig.data.bones}


def ease(t):
    t = min(1, max(0, t))
    return t * t * (3 - 2 * t)


def curve(keys, t):
    """Through every key with no overshoot (Fritsch and Carlson)."""
    if t <= keys[0][0]:
        return keys[0][1]
    if t >= keys[-1][0]:
        return keys[-1][1]
    x, y = [k[0] for k in keys], [k[1] for k in keys]
    d = [(y[i + 1] - y[i]) / (x[i + 1] - x[i]) for i in range(len(x) - 1)]
    m = [0.0] + [0 if d[i - 1] * d[i] <= 0 else 2 * d[i - 1] * d[i] / (d[i - 1] + d[i])
                 for i in range(1, len(d))] + [0.0]
    i = max(j for j in range(len(d)) if x[j] <= t)
    h = x[i + 1] - x[i]
    u = (t - x[i]) / h
    return ((2*u**3 - 3*u*u + 1) * y[i] + (u**3 - 2*u*u + u) * h * m[i]
            + (3*u*u - 2*u**3) * y[i + 1] + (u**3 - u*u) * h * m[i + 1])


def about(z):
    return Matrix.Rotation(z, 3, "Z")


class Foot:
    """`plants` are (from, to, ball in the world, toes in the world at each end). Between two he
    swings, leaving and arriving at the speed the ground was going under him."""

    def __init__(self, turned, slid, plants, lift, heel, bulge=()):
        self.turned, self.slid = turned, slid
        self.plants, self.lift, self.heel, self.bulge = plants, lift, heel, bulge

    def planted(self, plant, t):
        start, end, ball, first, last = plant
        u = ease((t - start) / max(.01, end - start)) if first != last else 0
        # A foot he goes round on turns with him, and only loses a little to the floor.
        toes = first + (last - first) * u - self.turned(t)
        spot = about(-self.turned(t)) @ (V((ball[0], ball[1], 0)) + V((0, self.slid(t), 0)))
        return V((spot.x, spot.y, toes))

    def at(self, t):
        for plant in self.plants:
            if plant[0] <= t <= plant[1]:
                return self.planted(plant, t)
        before = max((p for p in self.plants if p[1] < t), key=lambda p: p[1])
        after = min((p for p in self.plants if p[0] > t), key=lambda p: p[0])
        a, b = before[1], after[0]
        h, u = b - a, (t - a) / (b - a)
        p, q = self.planted(before, a), self.planted(after, b)
        # Ground speed, shared out so a short step doesn't throw the leg past its mark.
        dp = (p - self.planted(before, a - .5)) * 2 * .55
        dq = (self.planted(after, b + .5) - q) * 2 * .55
        got = (p * (2*u**3 - 3*u*u + 1) + dp * h * (u**3 - 2*u*u + u)
               + q * (3*u*u - 2*u**3) + dq * h * (u**3 - u*u))
        for start, out in self.bulge:
            if start == a:
                got += V(out) * sin(pi * u) ** 2
        return got

    def pose(self, t):
        """Ankle, and how the foot is turned."""
        x, y, toes = self.at(t)
        # Below nought the heel is up and he is on the ball. Above it the toes are, and he comes
        # down heel first.
        tipped = radians(curve(self.heel, t))
        turn = about(toes) @ Matrix.Rotation(-tipped, 3, "X")
        ball = V((x, y, (self.lift(t) if callable(self.lift) else curve(self.lift, t)) + .40 * sin(max(0, tipped))))
        return ball - turn @ BALL, turn, toes


def wheel(t, degrees=150, frames=16):
    return radians(degrees) * ease(t / frames)


def spun(t):
    return 2 * pi * ease((t - 18) / 29)


def still(_t):
    return 0.0


def flown(t):
    """How high his hips are in the leap, over the line from take-off to landing."""
    u = min(1, max(0, (t - 13) / 15.7))
    return 3.2 * u * (1 - u)


def leapt(t, off, on, tuck):
    """A foot goes up and comes down with the hips, and is drawn up a little on the way."""
    if not off < t < on:
        return 0
    u = (t - off) / (on - off)
    # He reaches for the ground, and his knee is already giving when he meets it.
    v = max(0, (t - on + 7) / 7)
    return 3.2 * u * (1 - u) + tuck * sin(pi * u) ** 2 - .14 * 6.75 * v * v * (1 - v)


# The ball of each foot where it stands at home.
L0, R0 = (HOME.x, HOME.y + BALL.y), (-HOME.x, HOME.y + BALL.y)


def in_world(turned, slid, t, spot):
    p = about(turned(t)) @ V((spot[0], spot[1], 0)) - V((0, slid(t), 0))
    return p.x, p.y


def plan(clip):
    if clip == "spin":
        def slid(t):
            return .30 * ease((t - 3) / 12)
        full = 2 * pi
        home = lambda spot: in_world(spun, slid, 66, spot)
        # Wide, and a little ahead of him, to meet the turn.
        wide = in_world(spun, slid, 47, (-.60, -.20))
        middle = in_world(spun, slid, 30, (.04, -.03))
        left = Foot(spun, slid, [
            (-9, 3, L0, 0, 0), (10, 49, middle, radians(34), full + radians(6)),
            (55, 80, home(L0), full, full)],
            [(3, 0), (6.5, .13), (10, 0), (49, 0), (52, .09), (55, 0)],
            [(0, 0), (4, -16), (8, 6), (10, 0), (17, 0), (21, -24), (41, -22), (47, -4),
             (49, -12), (51, -20), (54, 5), (55.5, 0)])
        right = Foot(spun, slid, [
            (-9, 5, R0, 0, 0), (11, 20, (-.60, -.42), radians(-8), radians(-8)),
            (44, 57, wide, full - radians(14), full - radians(14)),
            (63, 80, home(R0), full, full)],
            [(5, 0), (8, .10), (11, 0), (20, .0), (25, .17), (33, .26), (40, .20), (44, 0),
             (57, 0), (60, .06), (63, 0)],
            [(4, 0), (6, -14), (10, 5), (11, 0), (15, 0), (20, -30), (26, -38), (35, -30),
             (41, 8), (44, 5), (46, 0), (55, 0), (58, -12), (62, 3), (63, 0)],
            [(20, (-.16, .30, radians(-10)))])
        hips = {  # side, forward, drop, lean on, tip over, turn on, on top of what he has
            "x": [(0, 0), (4, -.06), (9, -.05), (16, .0), (21, .05), (30, .06), (38, .04),
                  (45, -.14), (52, -.13), (58, -.04), (66, 0)],
            "y": [(0, 0), (16, .02), (22, -.03), (36, -.05), (46, .03), (54, .03), (66, 0)],
            "z": [(0, 0), (8, .0), (16, -.02), (22, .05), (32, .045), (40, .02), (47, -.085),
                  (53, .0), (66, 0)],
            "tip": [(0, 0), (16, 0), (24, 7), (36, 8), (44, 2), (48, -5), (56, -1), (66, 0)],
        }
        return left, right, hips
    if clip == "wheel":
        full = radians(150)
        home = lambda spot: in_world(wheel, still, 16, spot)
        left = Foot(wheel, still, [
            (-9, 0, L0, 0, 0), (5, 11, (.103, .124), radians(50), full - radians(16)),
            (16, 30, home(L0), full, full)],
            [(0, 0), (2.5, .08), (5, 0), (11, 0), (13.5, .06), (16, 0)],
            [(0, 0), (2, -7), (5, 0), (7, -10), (9.5, -12), (11, -9), (14, -5), (16, 0)])
        right = Foot(wheel, still, [
            (-9, 5, R0, 0, 0), (12, 30, home(R0), full, full)],
            [(0, 0), (4, 0), (5, .01), (8.5, .17), (12, 0), (16, 0)],
            [(0, 0), (1, 0), (5, -22), (8, -24), (11.5, 3), (13, 0)],
            [(5, (-.10, .10, 0))])
        hips = {
            "x": [(0, 0), (2.5, -.14), (5, -.02), (8, .10), (10.5, .03), (13, -.12), (16, 0)],
            "y": [(0, 0), (16, 0)],
            "z": [(0, 0), (4, .0), (8, .03), (12, .01), (13.5, -.02), (16, 0)],
            "tip": [(0, 0), (3, -2), (8, 6), (12.5, -4), (16, 0)],
        }
        return left, right, hips
    # escape: the game carries him forward from 13 to 29. He is still going as he lands.
    left = Foot(still, still, [(-9, 13, L0, 0, 0), (29, 60, L0, 0, 0)],
        lambda t: leapt(t, 13, 29, .36),
        [(0, 0), (10, 0), (13, -26), (17, -40), (21, -22), (25, 0), (28.5, 5), (31.5, 0), (40, 0)],
        [(13, (.12, -.04, radians(14)))])
    right = Foot(still, still, [(-9, 13.6, R0, 0, 0), (29.8, 60, R0, 0, 0)],
        lambda t: leapt(t, 13.6, 29.8, .48),
        [(0, 0), (10, 0), (13.6, -28), (18, -46), (22, -30), (26, -4), (29.5, 6), (32.3, 0),
         (40, 0)],
        [(13.6, (-.14, .30, radians(-16)))])
    return left, right, {
        # These stand in for his own: up off the toes, a true arc, then the knees take him.
        "rise": [(0, 0), (8, -.34), (10, -.26), (11.5, -.11), (13, .06)],
        "forward": [(0, 0), (9, .03), (13, -.10), (20, -.03), (27, .07), (29, .05), (32, -.15),
                    (35, -.13), (40, 0)],
        "pitch": [(0, 0), (9, 5), (13, 12), (19, 2), (26, -7), (29, -3), (32.5, 8), (36, 5),
                  (40, 0)],
    }


def read(clip):
    """Every joint of the clip he has, by frame."""
    action = bpy.data.actions[clip]
    rig.animation_data.action = action
    if action.slots:
        rig.animation_data.action_slot = action.slots[0]
    last = int(round(action.frame_range[1]))
    got = []
    for frame in range(last + 1):
        scene.frame_set(frame)
        got.append({b.name: (b.location.copy(), b.matrix_basis.to_quaternion(), b.matrix.copy())
                    for b in rig.pose.bones})
    return got


def to_frame(aim, pole):
    a = aim.normalized()
    p = (pole - a * pole.dot(a)).normalized()
    return Matrix((a, p, a.cross(p))).transposed()


def leg(side, hips, ankle, toes):
    """The thigh and the shin in his own axes, the knee over the toes."""
    s = 1 if side == "L" else -1
    hip0, knee0, ankle0 = (rest[b + "." + side] for b in ("Thigh", "Shin", "Foot"))
    hip = hips @ hip0
    upper, lower = (knee0 - hip0).length, (ankle0 - knee0).length
    reach = ankle - hip
    far = reach.length
    full = upper + lower
    # Ease into a long reach, so the knee never locks and snaps back.
    soft = .93 * full
    if far > soft:
        far = soft + (full * .995 - soft) * (1 - 2.718281828 ** (-(far - soft) / (full * .995 - soft)))
    unit = reach.normalized()
    pole = about(toes * .7) @ V((s * .32, -1, .12))
    pole = (pole - unit * pole.dot(unit)).normalized()
    along = (far * far + upper * upper - lower * lower) / (2 * far)
    knee = hip + unit * along + pole * sqrt(max(1e-6, upper * upper - along * along))
    end = hip + unit * far
    bend0 = V((0, -1, 0))
    thigh = to_frame(knee - hip, pole) @ to_frame(knee0 - hip0, bend0).transposed()
    shin = to_frame(end - knee, pole) @ to_frame(ankle0 - knee0, bend0).transposed()
    return hip, thigh, knee, shin, end


def mirror(pose):
    ankle, turn, toes = pose
    flip = Matrix.Diagonal((-1, 1, 1))
    return V((-ankle.x, ankle.y, ankle.z)), flip @ turn @ flip, -toes


def make(clip):
    left, right, hips = plan("wheel" if clip == "wheel_left" else clip)
    had = read(clip)
    action = bpy.data.actions.new("new")
    action.use_fake_user = True
    rig.animation_data.action = action
    before = {}
    short = 0
    for frame, pose in enumerate(had):
        waist = pose["Waist"][2].copy()
        if clip == "escape":
            at = waist.translation
            if frame <= 13:
                z = 1.12 + curve(hips["rise"], frame)
            elif frame <= 28.7:
                z = 1.18 - .17 * (frame - 13) / 15.7 + flown(frame)
            else:
                z = 1.01 + curve([(28.7, 0), (29.7, -.08), (31, -.175), (33, -.26),
                                  (34.2, -.25), (36.7, -.08), (40, .11)], frame)
            at = V((at.x, curve(hips["forward"], frame) - .02, z))
            turn = Matrix.Rotation(radians(curve(hips["pitch"], frame)), 3, "X") @ waist.to_3x3()
        else:
            s = -1 if clip == "wheel_left" else 1
            at = waist.translation + V((s * curve(hips["x"], frame), curve(hips["y"], frame),
                                        curve(hips["z"], frame)))
            turn = Matrix.Rotation(radians(s * curve(hips["tip"], frame)), 3, "Y") @ waist.to_3x3()
        body = Matrix.Translation(at) @ turn.to_4x4() @ Matrix.Translation(-rest["Waist"])
        feet = {"L": left.pose(frame), "R": right.pose(frame)}
        if clip == "wheel_left":
            feet = {"L": mirror(feet["R"]), "R": mirror(feet["L"])}
        new = {name: (loc, q) for name, (loc, q, _m) in pose.items()}
        new["Waist"] = (at - rest["Waist"], turn.to_quaternion())
        for side, (ankle, foot, toes) in feet.items():
            _hip, thigh, _knee, shin, end = leg(side, body, ankle, toes)
            short = max(short, (end - ankle).length)
            new["Thigh." + side] = (V(), (turn.transposed() @ thigh).to_quaternion())
            new["Shin." + side] = (V(), (thigh.transposed() @ shin).to_quaternion())
            new["Foot." + side] = (V(), (shin.transposed() @ foot).to_quaternion())
        for name, (loc, q) in new.items():
            bone = rig.pose.bones[name]
            bone.rotation_mode = "QUATERNION"
            if name in before and before[name].dot(q) < 0:
                q = -q
            before[name] = q.copy()
            bone.location, bone.rotation_quaternion = loc, q
            bone.keyframe_insert("location", frame=frame, group=name)
            bone.keyframe_insert("rotation_quaternion", frame=frame, group=name)
    old = bpy.data.actions[clip]
    bpy.data.actions.remove(old)
    action.name = clip
    print("MADE %s, %d frames; a foot falls short by %.3f m at most" % (clip, len(had) - 1, short))


for name in CLIPS:
    make(name)
if OUT.endswith(".blend"):
    bpy.ops.wm.save_as_mainfile(filepath=OUT, compress=True)
    sys.exit()
for action in list(bpy.data.actions):
    if action.name not in CLIPS:
        bpy.data.actions.remove(action)
for thing in list(bpy.data.objects):
    if thing != rig:
        bpy.data.objects.remove(thing, do_unlink=True)
rig.animation_data.action = bpy.data.actions[CLIPS[0]]
Path(OUT).parent.mkdir(parents=True, exist_ok=True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_animation_mode="ACTIONS",
                          export_force_sampling=True, export_optimize_animation_size=False,
                          export_yup=True, export_rest_position_armature=True,
                          export_frame_range=False)
