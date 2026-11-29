"""Turns Meshy's R2 prime rowing take into one relaxed, looping stroke (#291).

    blender --background --python tools/anim/prep_rowing_clip.py -- IN.fbx OUT.glb
        [--seconds=2.7] [--drive=0.333] [--catch-lean=22] [--finish-lean=-8]
        [--pelvis-share=0.5] [--hips-keep=0.4] [--hang=0.32] [--hand-lift=0.06]
        [--pin-feet=1] [--sweep=32] [--hand-height=H] [--oarlock-side=S --inboard=R]

IN is a Meshy text-to-motion FBX (prime mode, the SMPL skeleton). OUT is the
clip's GLB; the game names a clip for its file (R2_stroke.glb plays as
R2_stroke) and loops it. Beside it goes OUT's name with .json, the stroke's
contacts for the game. Then import it the way tools/meshy/motion_to_glb.py
says: import once, run tools/meshy/retarget_import.py motion_smpl
--moves-only OUT.glb in its folder, and import again.

What it does, in order:
1. Loads the take as motion_to_glb.py does (skeleton only, grounded).
2. Measures it in a fixed boat frame: the trunk's lean (pelvis to neck, from
   upright; the rest pose is the zero), the hands' reach fore and aft and
   their height, from the seat (midway between the hip joints). Catches are
   the furthest reaches, finishes the nearest. It takes the cycle (catch to
   catch, or finish to finish) whose ends match best, over the bones the kids
   get (retarget_import.py's bone map: no fingers).
3. Closes the loop: whatever differs between the cycle's two ends is spread
   evenly over it, so the last frame is the first. It then starts the cycle
   at its catch.
4. Calms the hips' bob on the seat to --hips-keep of the take's.
5. Remaps the trunk's lean so the catch leans --catch-lean degrees forward and
   the finish --finish-lean (minus is back): the take's lean scaled and
   shifted, so the swing keeps its shape. The pelvis turns --pelvis-share of
   the change, about the seat, and the three spine bones the rest; the thighs
   turn back so the legs stay put. Repeated until both ends are within half a
   degree, as turning a spine bone moves the neck less than its own turn.
6. Retimes it to --seconds a stroke, the drive (catch to finish) taking
   --drive of it, through a smooth time warp: the drive starts slow and speeds
   up, the recovery glides, and the last --hang seconds before the catch slow
   to a hang. Poses are interpolated between the take's frames (slerp), never
   filtered, so nothing goes floaty.
7. Puts the hands on an oar's path: the take's hands sit lowest at the catch
   and highest after the finish, which would put the blades in the water on
   the recovery. Both wrists move up or down together (fore-aft and sideways
   untouched) to a box: up --hand-lift metres in the 4 frames after the catch
   (the blade drops in), level through the drive, down in the 4 frames before
   the finish (it comes out), level through the recovery. A two-bone solve
   bends the arms to reach (the raw elbow as the pole, each hand's own turn
   kept). --hand-lift=0 keeps the take's arms. --hand-height sets the
   recovery level (metres above the seat, in the take's units) instead of
   the take's own, so the hands ride at the boat's handles (#291).
   With --oarlock-side and --inboard (metres, the take's units) the wrists
   also move sideways onto the handles' path: each handle turns about an
   oarlock that far out from the seat, the hand that far in from it, so the
   hands draw apart towards the catch and the finish. --sweep is the oars'
   swing either side of square, in degrees (Rowboat.oar_sweep_degrees).
8. With --pin-feet (on by default), the same solve holds each ankle at its
   average place, so the feet stay braced.
9. Writes the clip (30 fps, last key = first) and the contacts JSON. It prints
   what it measured on the way.
"""

import json
import math
import os
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "meshy"))
import motion_to_glb  # noqa: E402  (beside us in tools/meshy)
import retarget_import  # noqa: E402

FPS = 30
TRUNK = ("Pelvis", "Neck")
SPINE = ("Spine1", "Spine2", "Spine3")
HIPS = ("L_Hip", "R_Hip")
HANDS = ("L_Wrist", "R_Wrist")
ARMS = (("L_Shoulder", "L_Elbow", "L_Wrist"), ("R_Shoulder", "R_Elbow", "R_Wrist"))
LEGS = (("L_Hip", "L_Knee", "L_Ankle"), ("R_Hip", "R_Knee", "R_Ankle"))
# The bones the kids get; the take's fingers are dropped on import.
KEPT = set(retarget_import.MAPS["motion_smpl"].values())
# Rowboat.oar_sweep_degrees: the oar's angle either side of square (--sweep).
SWEEP_DEGREES = 32.0
# Frames the hands take to rise at the catch and to drop at the release.
HAND_RAMP = 4


def options():
    args = sys.argv[sys.argv.index("--") + 1:]
    found = {"seconds": 2.7, "drive": 1.0 / 3.0, "catch-lean": 22.0, "finish-lean": -8.0,
             "pelvis-share": 0.5, "hips-keep": 0.4, "hang": 0.32, "hand-lift": 0.06,
             "pin-feet": 1.0, "sweep": 32.0, "hand-height": -1.0, "oarlock-side": 0.0,
             "inboard": 0.0}
    paths = []
    for arg in args:
        if arg.startswith("--"):
            key, _, value = arg[2:].partition("=")
            if key not in found:
                raise SystemExit("unknown option --" + key)
            found[key] = float(value)
        else:
            paths.append(arg)
    return paths[0], paths[1], found


# --- Measuring --------------------------------------------------------------------------


class Frame:
    """The boat frame: a fixed up, fore (the way the rower faces) and side axis."""

    def __init__(self, arm):
        world = arm.matrix_world
        heads = {b.name: world @ b.head_local for b in arm.data.bones}
        self.up = Vector((0.0, 0.0, 1.0))
        side = heads["L_Hip"] - heads["R_Hip"]
        side.z = 0.0
        self.side = side.normalized()
        self.fore = self.up.cross(self.side).normalized()
        # The rest pose stands upright: its pelvis-to-neck lean is the zero.
        self.lean_zero = 0.0
        self.lean_zero = self.lean(heads)

    def lean(self, heads):
        """The trunk's lean in degrees from upright, forward positive."""
        trunk = heads[TRUNK[1]] - heads[TRUNK[0]]
        return math.degrees(math.atan2(trunk.dot(self.fore), trunk.dot(self.up))) - self.lean_zero

    def face_hands(self, hands_ahead):
        """Points fore the way the hands reach on average."""
        if hands_ahead < 0.0:
            self.fore = -self.fore
            self.side = -self.side
            self.lean_zero = -self.lean_zero


def measure(arm, frames, frame):
    """Per frame: trunk lean, the hands' reach and height, the seat, the joints."""
    scene = bpy.context.scene
    world = arm.matrix_world
    rows = []
    for f in frames:
        scene.frame_set(f)
        heads = {pb.name: world @ pb.head for pb in arm.pose.bones}
        rows.append({
            "frame": f,
            "lean": frame.lean(heads),
            "hands": (heads[HANDS[0]] + heads[HANDS[1]]) * 0.5,
            "seat": (heads[HIPS[0]] + heads[HIPS[1]]) * 0.5,
            "heads": heads,
        })
    # Reach and height are from the seat's average place: the seat is fixed.
    seat = sum((r["seat"] for r in rows), Vector()) / len(rows)
    for r in rows:
        r["fore"] = (r["hands"] - seat).dot(frame.fore)
        r["height"] = (r["hands"] - seat).dot(frame.up)
    return rows


def extremes(values, kind, reach=6):
    """Indices of local maxima (kind=max) or minima of a series."""
    found = []
    for i in range(reach, len(values) - reach):
        window = values[i - reach:i + reach + 1]
        if values[i] == (max(window) if kind == "max" else min(window)):
            found.append(i)
    return found


def joint_spread(rows, bone):
    """How far a joint strays from its average place over the rows, in metres."""
    places = [r["heads"][bone] for r in rows]
    mean = sum(places, Vector()) / len(places)
    return max((p - mean).length for p in places)


def bend(rows, chain):
    """The joint angle (degrees) at the middle of a three-bone chain, per row."""
    angles = []
    for r in rows:
        a, b, c = (r["heads"][n] for n in chain)
        angles.append(math.degrees((a - b).angle(c - b)))
    return angles


# --- Poses as data ---------------------------------------------------------------------


def sample(arm, frames):
    """Each bone's local rotation and location at each frame, signs kept continuous."""
    scene = bpy.context.scene
    rots = {pb.name: [] for pb in arm.pose.bones}
    locs = {pb.name: [] for pb in arm.pose.bones}
    for f in frames:
        scene.frame_set(f)
        for pb in arm.pose.bones:
            q = pb.rotation_quaternion.copy()
            if rots[pb.name] and rots[pb.name][-1].dot(q) < 0.0:
                q.negate()
            rots[pb.name].append(q)
            locs[pb.name].append(pb.location.copy())
    return rots, locs


def write_action(arm, name, rots, locs):
    """Replaces the armature's action with the pose data, a key a frame from frame 0."""
    old = arm.animation_data.action
    action = bpy.data.actions.new(name)
    arm.animation_data.action = action
    if old is not None:
        bpy.data.actions.remove(old)
    action.name = name
    count = len(next(iter(rots.values())))
    moving = {n for n, values in locs.items() if max((v - values[0]).length for v in values) > 1e-6}
    for f in range(count):
        for pb in arm.pose.bones:
            pb.rotation_quaternion = rots[pb.name][f]
            pb.keyframe_insert("rotation_quaternion", frame=f)
            pb.location = locs[pb.name][f]
            if pb.name in moving or f == 0:
                pb.keyframe_insert("location", frame=f)
    for curve in action_curves(action):
        for key in curve.keyframe_points:
            key.interpolation = "LINEAR"
    scene = bpy.context.scene
    scene.frame_start = 0
    scene.frame_end = count - 1
    return list(range(count))


def action_curves(action):
    curves = list(getattr(action, "fcurves", []))
    if curves:
        return curves
    found = []
    for layer in getattr(action, "layers", []):
        for strip in layer.strips:
            for bag in strip.channelbags:
                found.extend(bag.fcurves)
    return found


def copy_pose(rots, locs):
    return ({n: [q.copy() for q in v] for n, v in rots.items()},
            {n: [x.copy() for x in v] for n, v in locs.items()})


def turn_to(rots, name, i, now, wanted):
    """Turns bone `name` at frame i from orientation `now` to `wanted` (armature space)."""
    local = (now.inverted() @ wanted).to_quaternion()
    q = rots[name][i] @ local
    if q.dot(rots[name][i]) < 0.0:
        q.negate()
    rots[name][i] = q


# --- The edits -------------------------------------------------------------------------


def close_loop(rots, locs):
    """Spreads the difference between the last frame and the first over the cycle."""
    for values in rots.values():
        last = len(values) - 1
        gap = values[0] @ values[last].inverted()
        if gap.w < 0.0:
            gap.negate()
        identity = Quaternion()
        for i in range(len(values)):
            values[i] = identity.slerp(gap, i / last) @ values[i]
            if i and values[i].dot(values[i - 1]) < 0.0:
                values[i].negate()
    for values in locs.values():
        last = len(values) - 1
        gap = values[0] - values[last]
        for i in range(len(values)):
            values[i] = values[i] + gap * (i / last)


def rotate_cycle(rots, locs, start):
    """Makes index `start` of a closed cycle its first frame."""
    for table in (rots, locs):
        for name, values in table.items():
            body = values[:-1]
            turned = body[start:] + body[:start]
            table[name] = turned + [turned[0].copy()]
    for values in rots.values():
        for i in range(1, len(values)):
            if values[i].dot(values[i - 1]) < 0.0:
                values[i].negate()


def calm_hips(locs, keep):
    values = locs["Pelvis"]
    mean = sum(values, Vector()) / len(values)
    locs["Pelvis"] = [mean + (v - mean) * keep for v in values]


def turn_trunk(arm, frames, frame, changes, share, rots, locs):
    """Leans the trunk forward by changes[i] degrees at each frame of the written action."""
    world3 = arm.matrix_world.to_3x3().normalized()
    axis = (world3.inverted() @ frame.side).normalized()
    # Which way round the side axis leans forward.
    sign = 1.0 if (Matrix.Rotation(0.1, 3, frame.side) @ frame.up).dot(frame.fore) > 0.0 else -1.0
    scene = bpy.context.scene
    pelvis_rest = arm.data.bones["Pelvis"].matrix_local
    for i, f in enumerate(frames):
        scene.frame_set(f)
        change = sign * math.radians(changes[i])
        pelvis_turn = Matrix.Rotation(change * share, 3, axis)
        spine_turn = Matrix.Rotation(change * (1.0 - share) / len(SPINE), 3, axis)
        bones = arm.pose.bones
        # The pelvis turns about the seat, between the hip joints.
        m = bones["Pelvis"].matrix.copy()
        seat = (bones[HIPS[0]].head + bones[HIPS[1]].head) * 0.5
        moved = (Matrix.Translation(seat + pelvis_turn @ (m.translation - seat))
                 @ (pelvis_turn @ m.to_3x3()).to_4x4())
        basis = pelvis_rest.inverted() @ moved
        q = basis.to_quaternion()
        if q.dot(rots["Pelvis"][i]) < 0.0:
            q.negate()
        rots["Pelvis"][i] = q
        locs["Pelvis"][i] = basis.translation.copy()
        # Each spine bone adds its share on top of what its parent carried;
        # turning a bone by a world turn is the same whatever its parent did.
        for name in SPINE:
            now = bones[name].matrix.to_3x3().normalized()
            turn_to(rots, name, i, now, spine_turn @ now)
        # The thighs keep their place in the world.
        for name in HIPS:
            now = bones[name].matrix.to_3x3().normalized()
            turn_to(rots, name, i, pelvis_turn @ now, now)


def remap_lean(arm, frame, opts, rots, locs):
    """Scales and shifts the trunk's lean to the asked-for catch and finish."""
    frames = write_action(arm, "edit", rots, locs)
    leans = [r["lean"] for r in measure(arm, frames, frame)]
    catch, finish = max(leans), min(leans)
    scale = (opts["catch-lean"] - opts["finish-lean"]) / (catch - finish)
    wanted = [opts["finish-lean"] + (v - finish) * scale for v in leans]
    for attempt in range(6):
        changes = [w - v for w, v in zip(wanted, leans)]
        turn_trunk(arm, frames, frame, changes, opts["pelvis-share"], rots, locs)
        write_action(arm, "edit", rots, locs)
        leans = [r["lean"] for r in measure(arm, frames, frame)]
        worst = max(abs(w - v) for w, v in zip(wanted, leans))
        print("  lean pass %d: worst miss %.2f deg" % (attempt + 1, worst))
        if worst < 0.5:
            break
    return catch, finish, scale


def solve_two_bone(rots, i, bones, chain, target, keep_end=True):
    """Bends a three-joint chain so its end reaches `target` (armature space).

    The middle joint stays in the plane of the root, the target and its old
    place (the raw elbow or knee is the pole). The end bone keeps its turn.
    """
    root, middle, end = (bones[n] for n in chain)
    s, e, w = root.head.copy(), middle.head.copy(), end.head.copy()
    upper, lower = (e - s).length, (w - e).length
    to = target - s
    reach = min(to.length, (upper + lower) * 0.999)
    reach = max(reach, abs(upper - lower) * 1.001)
    u = to.normalized()
    side = (e - s) - u * (e - s).dot(u)
    if side.length < 1e-6:
        side = u.orthogonal()
    v = side.normalized()
    cos_a = (upper * upper + reach * reach - lower * lower) / (2.0 * upper * reach)
    cos_a = max(-1.0, min(1.0, cos_a))
    e_new = s + (u * cos_a + v * math.sqrt(1.0 - cos_a * cos_a)) * upper
    w_new = s + u * reach
    turn1 = (e - s).rotation_difference(e_new - s).to_matrix()
    turn2 = (turn1 @ (w - e)).rotation_difference(w_new - e_new).to_matrix()
    b_root = root.matrix.to_3x3().normalized()
    b_mid = middle.matrix.to_3x3().normalized()
    b_end = end.matrix.to_3x3().normalized()
    turn_to(rots, chain[0], i, b_root, turn1 @ b_root)
    turn_to(rots, chain[1], i, turn1 @ b_mid, turn2 @ turn1 @ b_mid)
    if keep_end:
        turn_to(rots, chain[2], i, turn2 @ turn1 @ b_end, b_end)
    return (w_new - target).length


def hand_box(count, finish, lift):
    """0 on the recovery, `lift` through the drive, with short ramps."""
    shape = []
    for k in range(count):
        if k <= HAND_RAMP:
            x = k / HAND_RAMP
        elif k < finish - HAND_RAMP:
            x = 1.0
        elif k <= finish:
            x = (finish - k) / HAND_RAMP
        else:
            x = 0.0
        shape.append(lift * smooth(x))
    return shape


def handle_sides(rows, oarlock, inboard):
    """How far out from the seat each handle is, per frame: it turns about
    its oarlock, square halfway between the finish and the catch."""
    fore = [r["fore"] for r in rows]
    near, far = min(fore), max(fore)
    sweep = math.radians(SWEEP_DEGREES)
    sides = []
    for v in fore:
        reach = (v - near) / (far - near) if far > near else 0.5
        angle = math.asin(max(-1.0, min(1.0, (2.0 * reach - 1.0) * math.sin(sweep))))
        sides.append(oarlock - inboard * math.cos(angle))
    return sides


def place_hands(arm, frame, rots, locs, finish, lift, height=-1.0, oarlock=0.0, inboard=0.0):
    """Moves both wrists up or down together onto the box path, and with an
    oarlock and inboard given, sideways onto the handles."""
    frames = write_action(arm, "edit", rots, locs)
    rows = measure(arm, frames, frame)
    raw = [r["height"] for r in rows]
    shape = hand_box(len(rows), finish, lift)
    # The recovery height that keeps the biggest correction smallest.
    offs = [s - h for s, h in zip(shape, raw)]
    base = -(max(offs) + min(offs)) * 0.5 if height < 0.0 else height
    sides = handle_sides(rows, oarlock, inboard) if inboard > 0.0 else None
    side_arm = (arm.matrix_world.to_3x3().inverted() @ frame.side)
    wanted = [base + s for s in shape]
    to_arm = arm.matrix_world.inverted()
    up_arm = (arm.matrix_world.to_3x3().inverted() @ frame.up)
    scene = bpy.context.scene
    worst_miss = 0.0
    corrections = []
    for i, f in enumerate(frames):
        scene.frame_set(f)
        shift = wanted[i] - raw[i]
        corrections.append(shift)
        for chain in ARMS:
            wrist = arm.pose.bones[chain[2]].head
            target = wrist + up_arm * shift
            if sides is not None:
                # Each hand stays on its own side of the seat (which way is +side
                # depends on which way the take faces).
                now = (rows[i]["heads"][chain[2]] - rows[i]["seat"]).dot(frame.side)
                sign = 1.0 if now >= 0.0 else -1.0
                target = target + side_arm * (sign * sides[i] - now)
            miss = solve_two_bone(rots, i, arm.pose.bones, chain, target)
            if miss * arm.matrix_world.to_scale()[0] > 0.02:
                print("  frame %d %s short of the handle by %.1f cm" % (
                    i, chain[2], 100 * miss * arm.matrix_world.to_scale()[0]))
            worst_miss = max(worst_miss, miss)
    del to_arm
    seat_height = (sum((r["seat"] for r in rows), Vector()) / len(rows)).dot(frame.up)
    return {"recovery": base, "drive": base + lift, "corrections": corrections,
            "miss": worst_miss * arm.matrix_world.to_scale()[0], "seat_height": seat_height}


def pin_feet(arm, frame, rots, locs):
    """Holds each ankle at its average place over the cycle."""
    frames = write_action(arm, "edit", rots, locs)
    rows = measure(arm, frames, frame)
    to_arm = arm.matrix_world.inverted()
    homes = []
    for chain in LEGS:
        places = [r["heads"][chain[2]] for r in rows]
        homes.append(to_arm @ (sum(places, Vector()) / len(places)))
    scene = bpy.context.scene
    for i, f in enumerate(frames):
        scene.frame_set(f)
        for chain, home in zip(LEGS, homes):
            solve_two_bone(rots, i, arm.pose.bones, chain, home)


# --- Retiming --------------------------------------------------------------------------


def pchip_slopes(xs, ys):
    """Fritsch-Carlson slopes: a monotone cubic through the knots."""
    n = len(xs)
    d = [(ys[i + 1] - ys[i]) / (xs[i + 1] - xs[i]) for i in range(n - 1)]
    m = [0.0] * n
    m[0], m[-1] = d[0], d[-1]
    for i in range(1, n - 1):
        if d[i - 1] * d[i] <= 0.0:
            m[i] = 0.0
        else:
            h0, h1 = xs[i] - xs[i - 1], xs[i + 1] - xs[i]
            w1, w2 = 2 * h1 + h0, h1 + 2 * h0
            m[i] = (w1 + w2) / (w1 / d[i - 1] + w2 / d[i])
    return m


def warp(knots, period_out, period_in):
    """A smooth, increasing map from clip time to take frame, repeating each period."""
    xs = [knots[-2][0] - period_out] + [k[0] for k in knots] + [knots[1][0] + period_out]
    ys = [knots[-2][1] - period_in] + [k[1] for k in knots] + [knots[1][1] + period_in]
    m = pchip_slopes(xs, ys)

    def at(x):
        for i in range(len(xs) - 1):
            if xs[i] <= x <= xs[i + 1]:
                h = xs[i + 1] - xs[i]
                t = (x - xs[i]) / h
                h00, h10 = 2 * t ** 3 - 3 * t ** 2 + 1, t ** 3 - 2 * t ** 2 + t
                h01, h11 = -2 * t ** 3 + 3 * t ** 2, t ** 3 - t ** 2
                return h00 * ys[i] + h10 * h * m[i] + h01 * ys[i + 1] + h11 * h * m[i + 1]
        raise ValueError(x)
    return at


def resample(rots, locs, positions):
    out_r = {n: [] for n in rots}
    out_l = {n: [] for n in locs}
    last = len(next(iter(rots.values()))) - 1
    for s in positions:
        s = min(max(s, 0.0), float(last))
        i = min(int(math.floor(s)), last - 1)
        t = s - i
        for n in rots:
            q = rots[n][i].slerp(rots[n][i + 1], t)
            if out_r[n] and out_r[n][-1].dot(q) < 0.0:
                q.negate()
            out_r[n].append(q)
            out_l[n].append(locs[n][i].lerp(locs[n][i + 1], t))
    return out_r, out_l


# --- Checks ----------------------------------------------------------------------------


def seam_report(rots, joins):
    """Pose gap at the loop's end, and the jump in turn rate at each join frame.

    The turn-rate jump is how much a bone's rate of turning changes across a
    frame (degrees per frame); a join shows if it jumps more than elsewhere.
    """
    pose_gap = 0.0
    jumps = {j: (0.0, "") for j in joins}
    typical = []
    worst = (0.0, "", 0)
    for n, values in rots.items():
        if n not in KEPT:
            continue
        last = len(values) - 1
        pose_gap = max(pose_gap, math.degrees(values[0].rotation_difference(values[last]).angle))
        rates = [values[i + 1] @ values[i].inverted() for i in range(last)]
        for j in joins:
            # The step into frame j against the step out of it (frame 0 wraps).
            before = rates[j - 1] if j > 0 else rates[-1]
            jumps[j] = max(jumps[j], (math.degrees(before.rotation_difference(rates[j]).angle), n))
        for i in range(len(rates)):
            jump = math.degrees(rates[i - 1].rotation_difference(rates[i]).angle)
            typical.append(jump)
            if jump > worst[0]:
                worst = (jump, n, i)
    typical.sort()
    return pose_gap, jumps, typical[int(len(typical) * 0.95)], worst


def print_rows(label, rows, step=6):
    print("---", label)
    for r in rows[::step]:
        print("  f%4d lean %6.1f fore %6.3f height %6.3f" % (r["frame"], r["lean"], r["fore"], r["height"]))


def worst_step(values):
    return max(abs(values[i + 1] - values[i]) for i in range(len(values) - 1))


# --- Contacts --------------------------------------------------------------------------


def contacts(rows, finish_index):
    """Blade times and oar curves from the hands' path through the finished clip."""
    times = [i / FPS for i in range(len(rows))]
    fore = [r["fore"] for r in rows]
    height = [r["height"] for r in rows]
    catch_fore, finish_fore = fore[0], min(fore)
    reach = [(v - finish_fore) / (catch_fore - finish_fore) for v in fore]
    sweep = math.radians(SWEEP_DEGREES)
    # Handles turn about the oarlock: fore offset = inboard * sin(angle), with
    # square halfway between the finish and the catch.
    angle = [math.degrees(math.asin(max(-1.0, min(1.0, (2.0 * x - 1.0) * math.sin(sweep)))))
             for x in reach]
    swing = [a / SWEEP_DEGREES for a in angle]
    # The hands rise just after the catch (the blade drops in) and drop at
    # the release (it lifts out): the halfway crossings of their height.
    drive = height[:finish_index + 1]
    high = max(drive)
    top = drive.index(high)
    low = min(height)
    blade_in = crossing(times, height, 0, top, low + 0.5 * (high - low), rising=True)
    blade_out = crossing(times, height, top, len(height) - 1, low + 0.5 * (high - low),
                         rising=False)
    blade = [min(max((h - low) / (high - low), 0.0), 1.0) for h in height]
    return {
        "times": times, "reach": reach, "oar_degrees": angle, "swing": swing, "blade": blade,
        "hand_height": height, "hand_fore": fore, "blade_in": blade_in, "blade_out": blade_out,
    }


def crossing(times, values, start, end, level, rising):
    for i in range(start, end):
        a, b = values[i], values[i + 1]
        if (rising and a < level <= b) or (not rising and a > level >= b):
            return times[i] + (times[i + 1] - times[i]) * (level - a) / (b - a)
    return times[start]


def smooth(x):
    x = min(max(x, 0.0), 1.0)
    return x * x * (3.0 - 2.0 * x)


# --- Main ------------------------------------------------------------------------------


def main():
    source, target, opts = options()
    global SWEEP_DEGREES
    SWEEP_DEGREES = opts["sweep"]
    name = os.path.splitext(os.path.basename(target))[0]
    arm = motion_to_glb.load_clip(source, name + "_take")
    scene = bpy.context.scene
    scene.render.fps = FPS
    report = {}
    frame = Frame(arm)
    all_frames = list(range(scene.frame_start, scene.frame_end + 1))
    rows = measure(arm, all_frames, frame)
    frame.face_hands(sum(r["fore"] for r in rows))
    rows = measure(arm, all_frames, frame)
    fore = [r["fore"] for r in rows]
    catches, finishes = extremes(fore, "max"), extremes(fore, "min")
    print("catches at frames", [all_frames[i] for i in catches],
          "finishes at", [all_frames[i] for i in finishes])
    rots_all, locs_all = sample(arm, all_frames)
    candidates = []
    for marks, kind in ((catches, "catch"), (finishes, "finish")):
        for a, b in zip(marks, marks[1:]):
            gaps = sorted(((math.degrees(rots_all[n][a].rotation_difference(rots_all[n][b]).angle), n)
                           for n in rots_all if n in KEPT), reverse=True)
            candidates.append((gaps[0][0], a, b, kind, gaps[0][1]))
            print("cycle %s to %s f%d-f%d: %d frames (%.2f s), worst bone gap %.1f deg (%s)"
                  % (kind, kind, all_frames[a], all_frames[b], b - a, (b - a) / FPS,
                     gaps[0][0], gaps[0][1]))
    gap, a, b, kind, gap_bone = min(candidates)
    print("using f%d-f%d" % (all_frames[a], all_frames[b]))
    report["cycle"] = {"kind": kind, "first": all_frames[a], "last": all_frames[b],
                       "raw_gap_degrees": round(gap, 2), "raw_gap_bone": gap_bone,
                       "catches": [all_frames[i] for i in catches],
                       "finishes": [all_frames[i] for i in finishes]}
    window = rows[a:b + 1]
    print_rows("raw cycle", window)
    for side in ("L_Ankle", "R_Ankle"):
        print("raw %s spread %.1f cm" % (side, 100 * joint_spread(window, side)))
    rots = {n: [q.copy() for q in v[a:b + 1]] for n, v in rots_all.items()}
    locs = {n: [x.copy() for x in v[a:b + 1]] for n, v in locs_all.items()}
    close_loop(rots, locs)
    count = b - a + 1
    # Where the take's ends meet, as an index into the cycle (before turning it).
    join = 0
    if kind == "finish":
        frames = write_action(arm, "edit", rots, locs)
        fore = [r["fore"] for r in measure(arm, frames, frame)]
        start = max(range(count - 1), key=lambda i: fore[i])
        rotate_cycle(rots, locs, start)
        join = (count - 1) - start
    calm_hips(locs, opts["hips-keep"])
    catch, finish, scale = remap_lean(arm, frame, opts, rots, locs)
    print("take's lean: catch %.1f, finish %.1f; scaled by %.2f" % (catch, finish, scale))
    report["raw_lean"] = {"catch_forward": round(catch, 1), "finish_back": round(-finish, 1)}
    frames = write_action(arm, "edit", rots, locs)
    edited = measure(arm, frames, frame)
    for side in ("L_Ankle", "R_Ankle"):
        print("after hips and lean: %s spread %.1f cm" % (side, 100 * joint_spread(edited, side)))
    fore = [r["fore"] for r in edited]
    finish_at = min(range(count), key=lambda i: fore[i])
    print_rows("edited cycle (take's pace)", edited)
    n = count - 1
    seconds, drive_s, hang = opts["seconds"], opts["seconds"] * opts["drive"], opts["hang"]
    # (clip seconds, take frame): the drive starts slow and speeds up, the
    # recovery glides, the last frames before the catch stretch into a hang.
    knots = [
        (0.0, 0.0),
        (0.42 * drive_s, 0.30 * finish_at),
        (drive_s, float(finish_at)),
        (seconds - hang, n - 0.11 * (n - finish_at)),
        (seconds, float(n)),
    ]
    at = warp(knots, seconds, float(n))
    out_count = int(round(seconds * FPS))
    positions = [at(k / FPS) for k in range(out_count + 1)]
    positions[-1] = float(n)
    speeds = [positions[k + 1] - positions[k] for k in range(out_count)]
    print("take frames per clip frame: min %.2f max %.2f" % (min(speeds), max(speeds)))
    print("speed profile:", " ".join("%.2f" % s for s in speeds[::3]))
    join_out = min(range(out_count + 1), key=lambda k: abs(positions[k] - join))
    rots, locs = resample(rots, locs, positions)
    finish_out = int(round(drive_s * FPS))
    hands = place_hands(arm, frame, rots, locs, finish_out, opts["hand-lift"],
                        opts["hand-height"], opts["oarlock-side"], opts["inboard"]) \
        if opts["hand-lift"] > 0.0 else None
    if opts["pin-feet"] > 0.0:
        pin_feet(arm, frame, rots, locs)
    final_frames = write_action(arm, name, rots, locs)
    for other in list(bpy.data.actions):
        if other.name != name:
            bpy.data.actions.remove(other)
    final = measure(arm, final_frames, frame)
    print_rows("final clip", final, 3)
    leans = [r["lean"] for r in final]
    pose_gap, jumps, typical95, worst = seam_report(rots, [0, join_out])
    final_fore = [r["fore"] for r in final]
    finish_real = min(range(out_count + 1), key=lambda i: final_fore[i])
    found = contacts(final, finish_real)
    print("final lean: %.1f forward to %.1f back" % (max(leans), -min(leans)))
    print("finish (hands nearest) at %.2f s: drive %.2f s, recovery %.2f s"
          % (finish_real / FPS, finish_real / FPS, seconds - finish_real / FPS))
    print("seam: pose gap %.3f deg; turn-rate jump at 0.00 s %.2f (%s), at the take's join %.2f s %.2f "
          "(%s) deg/frame; elsewhere 95%% %.2f, worst %.2f (%s, frame %d)"
          % (pose_gap, jumps[0][0], jumps[0][1], join_out / FPS, jumps[join_out][0],
             jumps[join_out][1], typical95, worst[0], worst[1],
             worst[2]))
    elbow = [worst_step(bend(final, chain)) for chain in ARMS]
    knee = [worst_step(bend(final, chain)) for chain in LEGS]
    print("worst elbow bend step %.1f / %.1f deg, knee %.1f / %.1f deg" % (*elbow, *knee))
    ankles = [joint_spread(final, chain[2]) for chain in LEGS]
    print("ankle spread %.2f / %.2f cm" % (100 * ankles[0], 100 * ankles[1]))
    if hands is not None:
        print("hands: recovery %.3f, drive %.3f m above the seat; corrections %.1f to %.1f cm; "
              "solve miss %.2f cm" % (hands["recovery"], hands["drive"],
                                      100 * min(hands["corrections"]),
                                      100 * max(hands["corrections"]), 100 * hands["miss"]))
    print("blade_in %.3f s, blade_out %.3f s" % (found["blade_in"], found["blade_out"]))
    print("oar swing", " ".join("%.2f" % s for s in found["swing"][::3]))
    print("hand height", " ".join("%.3f" % s for s in found["hand_height"][::3]))
    motion_to_glb.export(target)
    report.update({
        "lean_degrees": {"catch_forward": round(max(leans), 2), "finish_back": round(-min(leans), 2)},
        "seam": {"pose_degrees": round(pose_gap, 3),
                 "turn_rate_jump_at_loop": round(jumps[0][0], 3),
                 "turn_rate_jump_at_take_join": round(jumps[join_out][0], 3),
                 "take_join_seconds": round(join_out / FPS, 4),
                 "turn_rate_jump_95th_elsewhere": round(typical95, 3)},
        "worst_elbow_step_degrees": round(max(elbow), 2),
        "worst_knee_step_degrees": round(max(knee), 2),
        "ankle_spread_cm": round(100 * max(ankles), 2),
    })
    if hands is not None:
        report["hand_corrections_cm"] = [round(100 * min(hands["corrections"]), 2),
                                         round(100 * max(hands["corrections"]), 2)]
    write_contacts(target, name, source, opts, found, finish_real, seconds, hands, report)


def write_contacts(target, name, source, opts, found, finish_index, seconds, hands, report):
    def rounded(values, digits=4):
        return [round(v, digits) for v in values]
    sidecar = {
        "clip": name,
        "made_by": "tools/anim/prep_rowing_clip.py",
        "source": os.path.basename(os.path.dirname(source)) + "/" + os.path.basename(source),
        "length": seconds,
        "fps": FPS,
        "loops": True,
        "catch": 0.0,
        "finish": round(finish_index / FPS, 4),
        "drive_seconds": round(finish_index / FPS, 4),
        "recovery_seconds": round(seconds - finish_index / FPS, 4),
        "blade_in": round(found["blade_in"], 4),
        "blade_out": round(found["blade_out"], 4),
        "hand_height_drive": round(hands["drive"], 4) if hands else None,
        "hand_height_recovery": round(hands["recovery"], 4) if hands else None,
        "oar_sweep_degrees": SWEEP_DEGREES,
        "samples": {
            "time": rounded(found["times"]),
            "swing": rounded(found["swing"]),
            "oar_degrees": rounded(found["oar_degrees"], 2),
            "reach": rounded(found["reach"]),
            "blade": rounded(found["blade"]),
            "hand_fore": rounded(found["hand_fore"]),
            "hand_height": rounded(found["hand_height"]),
        },
        "measured": report,
        "options": opts,
        "how": {
            "frame": "Measured on the finished clip, in the source skeleton's metres, in a fixed "
                     "boat frame: up, fore (the way the rower faces, where the hands reach) and "
                     "side. Distances are from the seat: the average place, over the stroke, of "
                     "the point midway between the hip joints.",
            "hand_fore": "Metres fore of the seat, of the point midway between the wrists.",
            "hand_height": "Metres above the seat, of the same point. hand_height_drive and "
                           "hand_height_recovery are its two levels: the hands rise to the "
                           "first just after the catch and drop to the second at the release.",
            "reach": "0 at the finish (hands nearest the seat), 1 at the catch (furthest).",
            "swing": "As Rowboat.oar_swing: 1 at the catch, -1 at the finish. The handles turn "
                     "about the oarlock, so hand_fore = square + inboard * sin(angle); with "
                     "square halfway between finish and catch and the sweep at "
                     "oar_sweep_degrees, angle = asin((2 * reach - 1) * sin(sweep)), and swing "
                     "= angle / sweep. For another sweep, recompute from reach.",
            "oar_degrees": "That angle, degrees from square, plus towards the catch.",
            "blade_in": "When the hands' height, rising just after the catch, crosses halfway "
                        "between its two levels (the blade drops in).",
            "blade_out": "When it falls back through halfway at the release (the blade lifts "
                         "out), just before the finish.",
            "blade": "The blade's depth from the hands' height: 0 at the recovery level, 1 at "
                     "the drive level.",
        },
    }
    path = os.path.splitext(target)[0] + ".json"
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        json.dump(sidecar, f, indent=1)
        f.write("\n")
    print("wrote", path)


main()
