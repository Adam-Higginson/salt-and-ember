"""The right arm of a run with the knife out: low by the hip, the blade ahead (#1006).

    blender -b --factory-startup --python tools/anim/knife_run.py -- \
        POSES_JSON data/art/player_layers.tres

Run it after run_clips.py, on the poses of the clips that made (sample_poses.gd, with Cal, Jog_Fwd and
Sprint). An empty hand swings up in front of the chest, and a knife in it points at their own throat. The
game turns the arm by this over the clip only while the knife is out (CharacterModel._layer_motion), so
the empty-handed run keeps its swing. It writes `run_knife` and `sprint_knife` into the layers; the chest,
neck and left arm are the plain `run` layer's. Made on the boy; the girl's arm is near enough the same.
"""

import json
import math
import re
import sys
import os

from mathutils import Quaternion, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import drink_clips as D  # noqa: E402
import opening_clips as O  # noqa: E402

# Which way the blade points in the hand's own space, in the grip the game closes (both twins, to 2 degrees).
BLADE = Vector((0.945, -0.325, -0.04)).normalized()
ARM = ("RightUpperArm", "RightLowerArm", "RightHand")
# How much of the arm's length the wrist hangs below the shoulder, and how far behind and ahead
# of it the wrist swings, in metres.
HANGS = 0.86
# Out with the arm back, and forward: that leg comes forward as the arm goes back, and the blade lies
# along the thigh.
OUT = (0.13, 0.04)
SWING = (-0.20, 0.25)
# How far the wrist bends to the little finger's side, in degrees, to lower the point.
BENT = 20.0
LAYERS = {"Jog_Fwd": "run_knife", "Sprint": "sprint_knife"}


def carried(body, pose, ahead):
    shoulder, elbow, wrist = (pose.at[n][0].copy() for n in ARM)
    length = (elbow - shoulder).length + (wrist - elbow).length
    goal = shoulder + Vector((-(OUT[0] + (OUT[1] - OUT[0]) * ahead), -HANGS * length, SWING[0] + (SWING[1] - SWING[0]) * ahead))
    pose.limb(*ARM, goal, Vector((-0.35, 0, -1)))
    along = (pose.at[ARM[2]][0] - pose.at[ARM[1]][0]).normalized()
    side = along.cross(O.AHEAD).normalized()
    fingers = Quaternion(side, -math.radians(BENT)) @ along
    blade = Quaternion(side, BLADE.angle(Vector((0, 1, 0)))) @ fingers
    # The turn that takes the hand's own fingers and blade to those two.
    first = Vector((0, 1, 0)).rotation_difference(fingers)
    now = first @ BLADE
    flat = lambda v: (v - fingers * v.dot(fingers)).normalized()
    a, b = flat(now), flat(blade)
    turn = Quaternion(fingers, math.atan2(fingers.dot(a.cross(b)), a.dot(b))) @ first
    pose.set_turn(ARM[2], turn)
    pinch = D.share_turn(body, pose, "Right")
    return pose.at[ARM[2]][1] @ BLADE, along, pinch


def unit(q):
    """x, y, z, w to exactly unit length: Blender's own rounding reads as a turn of a tenth of a degree."""
    size = math.sqrt(sum(float(v) ** 2 for v in q))
    return [float(v) / size for v in (q.x, q.y, q.z, q.w)]


def written(name, tracks):
    said = ['[sub_resource type="Animation" id="Animation_%s"]' % name, 'resource_name = "%s"' % name]
    for i, (bone, keys) in enumerate(tracks):
        said += ['tracks/%d/type = "rotation_3d"' % i, "tracks/%d/imported = false" % i,
                 "tracks/%d/enabled = true" % i, 'tracks/%d/path = NodePath("Skeleton3D:%s")' % (i, bone),
                 "tracks/%d/interp = 1" % i, "tracks/%d/loop_wrap = true" % i,
                 "tracks/%d/keys = PackedFloat32Array(%s)" % (i, keys)]
    return "\n".join(said) + "\n\n"


def main():
    said, layers = sys.argv[sys.argv.index("--") + 1:]
    with open(said, encoding="utf-8") as handle:
        read = json.load(handle)
    body = O.Body(read)
    rest = {n: Quaternion(b["rest"][3:]).normalized() for n, b in read["bones"].items()}
    body.rests = {n: rest[p].inverted() @ rest[n] if (p := body.parent[n]) else rest[n] for n in rest}
    with open(layers, encoding="utf-8") as handle:
        text = handle.read()
    plain = re.search(r'&"run": SubResource\("(\w+)"\)', text)[1]
    plain = re.search(r'\[sub_resource type="Animation" id="%s"\](.*?)\n\n' % plain, text, re.S)[1]
    kept = [(bone, keys) for bone, keys in re.findall(
        r'path = NodePath\("Skeleton3D:(\w+)"\).*?keys = PackedFloat32Array\(([^)]*)\)', plain, re.S) if bone not in ARM]
    for clip, name in LAYERS.items():
        frames = body.clips[clip]
        ways = [f["RightHand"][0].z - f["Hips"][0].z for f in frames]
        found = {n: [] for n in ARM}
        for i in range(len(frames)):
            turns = body.locals_of(clip, i / O.FPS)
            pose = O.Pose(body, turns, frames[i]["Hips"][0], turns["Hips"])
            ahead = (ways[i] - min(ways)) / (max(ways) - min(ways))
            blade, along, pinch = carried(body, pose, ahead)
            if i % 4 == 0:
                print("KNIFE", clip, i, "ahead %.2f" % ahead, "blade", [round(v, 2) for v in blade],
                      "forearm up %d" % math.degrees(math.asin(along.y)), "wrist %d" % pinch)
            for n in ARM:
                own = turns[n].inverted() @ body.local(pose.at, n)[1]
                if found[n] and found[n][-1].dot(own) < 0:
                    own.negate()
                found[n].append(own)
        # The loop closes exactly: the last frame is the first again.
        for qs in found.values():
            qs[-1] = qs[0].copy() if qs[0].dot(qs[-2]) >= 0 else -qs[0]
        tracks = kept + [(n, ", ".join("%.5g, 1, %.9g, %.9g, %.9g, %.9g" % (i / (len(qs) - 1), *unit(q))
                                       for i, q in enumerate(qs))) for n, qs in found.items()]
        text = re.sub(r'\[sub_resource type="Animation" id="Animation_%s"\].*?\n\n' % name, "", text, flags=re.S)
        text = re.sub(r'&"%s": SubResource[^\n]*\n' % name, "", text)
        at = text.index("[resource]")
        text = text[:at] + written(name, tracks) + text[at:]
        text = text.replace("_data = {\n", '_data = {\n&"%s": SubResource("Animation_%s"),\n' % (name, name), 1)
    with open(layers, "w", encoding="utf-8", newline="\n") as handle:
        handle.write(text)


if __name__ == "__main__":
    main()
