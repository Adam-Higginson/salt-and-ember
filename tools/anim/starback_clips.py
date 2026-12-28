"""The Starback asleep in the Dark Cut, stirring, turning over, and waking and rising (#1143).

    "C:/Program Files/Blender Foundation/Blender 4.4/blender.exe" -b --factory-startup \
        --python tools/anim/starback_clips.py -- [--film=FOLDER]

Writes assets/placeholder/anims/reef/starback.glb: bones only, our own, for the Starback's model in
assets/third_party (which it reads and never writes). --film draws each clip from the side and the front.

What she wants, clip by clip:
  Sleep  Nothing. She hangs in the water, and it lifts her with each breath. ReefCut.BREATH long.
  Stir   Something touched her dream. Her breath catches, a shudder runs down her, she lets it go.
  Turn   Leave me be. She rolls her back to it, and her tail moves the whole room's water.
  Rise   She looks, first. Then she gathers, and goes home the way whales do: unhurried, tail last.

Nothing touches anything: she floats. The head leads and the tail comes last (LAG), because water holds
every part of her back. Her bones run head to tail, so turning Head turns all of her.
"""
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

BODY = "assets/third_party/tripo/starback/Starback_01.glb"
OUT = "assets/placeholder/anims/reef/starback.glb"
FPS = 30
SPINE = ["Head", "Chest", "Spine", "Arch", "Peduncle.01", "Peduncle.02", "Tail", "Flukes", "Tips"]
JOINTS = [-6.0, -3.0, 0.0, 2.0, 4.0, 5.6, 7.0, 8.4, 9.6, 10.8]
# Seconds later that a part moves, for each metre behind the head.
LAG = 0.085


def ease(a, b, x):
    k = min(max((x - a) / (b - a), 0.0), 1.0)
    return k * k * k * (k * (k * 6 - 15) + 10)


def bump(a, top, b, x):
    """Up from a to 1 at top and down again by b."""
    return ease(a, top, x) * (1 - ease(top, b, x))


def breath(t, length=11.0):
    """ReefCut.breath_at: slowly in, held, slowly out, and a rest."""
    share = (t % length) / length
    return ease(0.0, 0.36, share) * (1 - ease(0.46, 0.88, share))


class Pose:
    """One frame: where the head's joint is, which way each spine bone points, and the fins."""

    def __init__(self):
        self.at = Vector((0, JOINTS[0], 0))
        self.pitch = [0.0] * 9   # up at the head end, degrees
        self.yaw = [0.0] * 9     # towards the lantern's side (+x)
        self.roll = [0.0] * 9    # showing her belly to the lantern's side
        self.fins = {"Fin.L": [0.0, 0.0, 0.0], "Fin.R": [0.0, 0.0, 0.0]}  # down, back, twist


def asleep(t):
    """The pose she sleeps in, t seconds into a breath."""
    p = Pose()
    for i in range(9):
        late = t - LAG * (JOINTS[i] - JOINTS[0])
        full = breath(late)
        far = i / 8.0
        # Hung in the water: heavy at both ends, and lifted in the middle as she fills.
        p.pitch[i] = -5 + 11 * far + (3.2 - 5.5 * far) * full
        p.roll[i] = 4.0 - 2.0 * far + 1.2 * full
        p.yaw[i] = 3.0 * math.sin(far * 2.6)
    p.at.z = -0.35 + 0.42 * breath(t - 0.25)
    for name, side, late in (("Fin.R", 1, 0.5), ("Fin.L", -1, 0.8)):
        full = breath(t - late)
        p.fins[name] = [34 - 7 * full + (3 if side < 0 else 0), 10 - 3 * full, 4 * full]
    return p


def stir(t):
    p = asleep(0.0)
    gone = 1 - ease(5.0, 6.4, t)
    # The breath catches before anything moves.
    p.at.z += 0.22 * bump(0.0, 0.45, 1.5, t) + 0.35 * bump(0.6, 2.0, 5.6, t)
    for i in range(9):
        u = t - 2.2 * LAG * (JOINTS[i] - JOINTS[0])
        far = i / 8.0
        p.pitch[i] += (1 - far) * 6.5 * bump(0.35, 1.5, 4.8, u)
        p.yaw[i] += (1 - far) * 7.0 * bump(0.6, 1.9, 5.2, u)
        # The shudder, down the length of her.
        p.pitch[i] += (1.5 + 6.0 * far) * math.sin(u * 4.2) * bump(0.4, 1.4, 3.6, u) * gone
        p.roll[i] += 5.0 * bump(0.5, 1.6, 5.0, u)
    for name, late, much in (("Fin.R", 0.25, 1.0), ("Fin.L", 0.6, 0.7)):
        u = t - late
        p.fins[name][0] += much * (-15 * bump(0.1, 0.9, 2.3, u) + 9 * bump(1.2, 2.6, 5.4, u))
        p.fins[name][1] += much * 12 * bump(0.5, 1.9, 5.0, u)
    return p


def turn(t):
    p = asleep(0.0)
    p.at.z += 0.9 * bump(0.5, 2.8, 7.6, t)
    p.at.x -= 0.6 * bump(0.8, 3.2, 8.0, t)
    for i in range(9):
        u = t - 1.6 * LAG * (JOINTS[i] - JOINTS[0])
        far = i / 8.0
        # A little towards you first, then away.
        p.roll[i] += -6 * bump(0.0, 0.7, 1.7, u) + (30 - 8 * far) * bump(0.8, 2.9, 7.4, u)
        p.yaw[i] += (5 - 13 * (1 - far)) * bump(0.6, 2.6, 7.2, u)
        p.pitch[i] += (1 - far) * 5 * bump(0.5, 2.0, 6.5, u)
        # Her tail gathers up, and comes down through the water: the swell is timed by it.
        p.pitch[i] += far * far * (-15 * bump(0.5, 1.7, 2.7, u) + 21 * bump(1.7, 2.9, 5.6, u))
    for name, late, much in (("Fin.R", 0.0, 1.0), ("Fin.L", 0.45, 0.6)):
        u = t - late
        p.fins[name][0] += much * (-30 * bump(0.5, 2.2, 5.0, u) + 12 * bump(2.6, 4.2, 7.8, u))
        p.fins[name][1] += much * 16 * bump(1.2, 3.0, 7.0, u)
    return p


# The way out, for the head's joint: over the west rim, round to her right and away over the drop.
# (towards the lantern's side, backwards along her, up): in the reef that is (z, x, y) from ReefCut.BED.
WAY = [(0, 10.8, 0), (0, 6, 0), (0, 0, 0), (0, JOINTS[0], 0), (-0.4, -10, 1.0), (-2.4, -15, 3.4), (-7.5, -19.5, 5.6),
       (-15, -21.5, 7.0), (-24, -21.0, 7.2), (-34, -19, 6.0), (-46, -16, 2.0), (-60, -12, -5.0), (-76, -8, -14.0)]
RISE = 27.0


def smooth_way():
    pts = [Vector(w) for w in WAY]
    fine = []
    for i in range(1, len(pts) - 2):
        a, b, c, d = pts[i - 1:i + 3]
        for k in range(60):
            u = k / 60.0
            fine.append(0.5 * ((2 * b) + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u * u
                               + (-a + 3 * b - 3 * c + d) * u ** 3))
    total, out = 0.0, [(0.0, fine[0])]
    for one, two in zip(fine, fine[1:]):
        total += (two - one).length
        out.append((total, two))
    return out


LINE = smooth_way()


def along(s):
    if s <= LINE[0][0]:
        return LINE[0][1] + (LINE[1][1] - LINE[0][1]).normalized() * s
    for (a, p), (b, q) in zip(LINE, LINE[1:]):
        if s <= b:
            return p.lerp(q, (s - a) / (b - a))
    return LINE[-1][1]


def start_of_line():
    return min(LINE, key=lambda e: (e[1] - Vector((0, JOINTS[0], 0))).length)[0]


BEGIN = start_of_line()


def gone_by(t):
    """How far along the way she is at t: she drifts, then each beat of the tail adds to it."""
    k = max(t - 8.6, 0.0)
    pace = 3.7
    slow = 4.2
    return pace * (k - slow * (1 - math.exp(-k / slow))) if k > 0 else 0.0


def lift(t):
    """The room's height she floats up before she swims."""
    return 7.4 * ease(6.6, 15.5, t)


def beat(t, far):
    """Her tail, up and down: 4.6 seconds a beat, growing towards the flukes."""
    return ease(8.0, 11.5, t) * far ** 1.5 * math.sin(2 * math.pi * (t - 8.4) / 4.6)


def rise(t):
    p = asleep(0.0)
    swims = ease(7.2, 12.5, t)
    here = BEGIN + gone_by(t)
    # Her way out already bends a little where she lies: she comes to it from her sleep, not in one frame.
    joins = ease(0.0, 2.5, t)
    p.at = along(here) + Vector((0, 0, p.at.z + 0.9 * ease(1.2, 5.6, t) + lift(t)))
    for i in range(9):
        middle = 0.5 * (JOINTS[i] + JOINTS[i + 1]) - JOINTS[0]
        half = max(0.5 * (JOINTS[i + 1] - JOINTS[i]), 1.6)
        ahead, behind = along(here - middle + half), along(here - middle - half)
        # Every part of her is lifted a little after the one before it, so she goes up nose first.
        way = ahead - behind + Vector((0, 0, lift(t - LAG * (middle - half)) - lift(t - LAG * (middle + half))))
        flat = math.hypot(way.x, way.y)
        far = i / 8.0
        u = t - LAG * middle
        keep = 1 - ease(3.0, 9.0, u)
        p.pitch[i] = p.pitch[i] * keep + joins * math.degrees(math.atan2(way.z, flat))
        p.yaw[i] = p.yaw[i] * keep + joins * math.degrees(math.atan2(way.x, -way.y))
        # The look: her head comes round to whoever is there, stays, and lets them go.
        look = bump(1.4, 4.2, 9.4, u) * (1 - far) ** 1.5
        p.yaw[i] += 15 * look
        p.pitch[i] += 6 * look
        # Gathered for the first beat: her back rounds.
        p.pitch[i] += (far - 0.35) * 16 * bump(5.2, 7.6, 10.4, u)
        p.pitch[i] -= 15 * beat(u, far)
        # Over on her side through the turn, belly to the room she slept in.
        p.roll[i] = p.roll[i] * keep + 27 * bump(12.0, 17.0, 23.5, u)
    for name, late, side in (("Fin.R", 0.0, 1), ("Fin.L", 0.35, -1)):
        u = t - late
        f = p.fins[name]
        opens = ease(2.6, 6.4, u)
        # They open, press the water down once to lift her, and then only steer.
        f[0] += -24 * opens * (1 - swims) + 26 * bump(6.4, 9.6, 13.5, u) - 6 * swims
        f[0] += 5 * swims * math.sin(2 * math.pi * (u - 9.2) / 4.6)
        f[1] += -7 * opens + 12 * swims
        f[2] += side * 6 * bump(12.0, 16.5, 23.0, u)
    return p


CLIPS = {"Starback_Sleep": (asleep, 11.0), "Starback_Stir": (stir, 6.6), "Starback_Turn": (turn, 8.6),
         "Starback_Rise": (rise, RISE)}


def heading(pitch, yaw, roll):
    """A spine bone's turn: its length runs backwards along +y, so nose up is a turn about -x."""
    return (Matrix.Rotation(math.radians(yaw), 3, "Z") @ Matrix.Rotation(math.radians(-pitch), 3, "X")
            @ Matrix.Rotation(math.radians(roll), 3, "Y"))


def put(arm, pose, rest):
    bones = arm.pose.bones
    turns = [heading(pose.pitch[i], pose.yaw[i], pose.roll[i]) for i in range(9)]
    for i, name in enumerate(SPINE):
        own = turns[i] if i == 0 else turns[i - 1].inverted() @ turns[i]
        # In the bone's own axes.
        local = rest[name].inverted() @ own @ rest[name]
        bones[name].rotation_quaternion = local.to_quaternion()
    bones["Travel"].location = rest["Travel"].inverted() @ (pose.at - Vector((0, JOINTS[0], 0)))
    for name, side in (("Fin.R", 1), ("Fin.L", -1)):
        down, back, twist = pose.fins[name]
        own = (Matrix.Rotation(math.radians(side * back), 3, "Z") @ Matrix.Rotation(math.radians(side * down), 3, "Y")
               @ Matrix.Rotation(math.radians(twist), 3, "X"))
        bones[name].rotation_quaternion = (rest[name].inverted() @ own @ rest[name]).to_quaternion()


def bake(arm, name, make, seconds, rest):
    action = bpy.data.actions.new(name)
    arm.animation_data_create()
    arm.animation_data.action = action
    last = {}
    for frame in range(round(seconds * FPS) + 1):
        put(arm, make(frame / FPS), rest)
        for bone in arm.pose.bones:
            q = bone.rotation_quaternion
            if bone.name in last and q.dot(last[bone.name]) < 0:
                bone.rotation_quaternion = -q
            last[bone.name] = bone.rotation_quaternion.copy()
            bone.keyframe_insert("rotation_quaternion", frame=frame)
            if bone.name == "Travel":
                bone.keyframe_insert("location", frame=frame)
    track = arm.animation_data.nla_tracks.new()
    track.name = name
    track.strips.new(name, 0, action).name = name
    track.mute = True
    arm.animation_data.action = None
    return action


def film(arm, folder):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "SINGLE"
    scene.display.shading.single_color = (0.45, 0.5, 0.7)
    scene.render.resolution_x, scene.render.resolution_y = 480, 300
    eye = bpy.data.objects.new("eye", bpy.data.cameras.new("eye"))
    scene.collection.objects.link(eye)
    scene.camera = eye
    os.makedirs(folder, exist_ok=True)
    for name, (make, seconds) in CLIPS.items():
        arm.animation_data.action = bpy.data.actions[name]
        wide = 1.9 if name == "Starback_Rise" else 1.0
        for k in range(12):
            scene.frame_set(round(seconds * FPS * k / 11))
            for view, at, to in (("side", (27 * wide, 0, 3), (0, 0, 0)), ("front", (13 * wide, -21 * wide, 5), (0, 0, 0))):
                to = Vector(to)
                if wide > 1:
                    to = arm.pose.bones["Travel"].location * 0.0 + Vector((-8, -8, 5))
                eye.location = Vector(at)
                eye.rotation_euler = (to - eye.location).to_track_quat("-Z", "Y").to_euler()
                scene.render.filepath = "%s/%s_%s_%02d.png" % (folder, name[9:], view, k)
                bpy.ops.render.render(write_still=True)


def main():
    words = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = FPS
    bpy.ops.import_scene.gltf(filepath=os.path.abspath(BODY))
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    arm.animation_data_clear()
    for old in list(bpy.data.actions):
        bpy.data.actions.remove(old)
    rest = {b.name: b.matrix_local.to_3x3() for b in arm.data.bones}
    for bone in arm.pose.bones:
        bone.matrix_basis.identity()
    for name, (make, seconds) in CLIPS.items():
        bake(arm, name, make, seconds, rest)
        print("CLIP", name, seconds)
    for word in words:
        if word.startswith("--film="):
            film(arm, word[7:])
            arm.animation_data.action = None
    for drawn in [o for o in bpy.data.objects if o.type != "ARMATURE"]:
        bpy.data.objects.remove(drawn)
    for track in arm.animation_data.nla_tracks:
        track.mute = False
    for bone in arm.pose.bones:
        bone.matrix_basis.identity()
    bpy.ops.export_scene.gltf(filepath=os.path.abspath(OUT), export_format="GLB", export_animations=True,
                              export_animation_mode="NLA_TRACKS", export_force_sampling=True,
                              export_optimize_animation_size=False)
    print("WROTE", OUT, os.path.getsize(OUT))


main()
