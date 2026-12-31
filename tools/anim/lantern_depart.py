"""Blender acting for the shared look and the hard cut to walking home.

    py tools/anim/lantern_depart_build.py sample build import check

F0..60 continue Lift/Witness at 13s. Cut directly from F60 to F61.
Walk speed is in-place. Godot owns world motion and the dangling lamp.
"""
import json
import math
import sys
from pathlib import Path

import bpy
from mathutils import Quaternion

sys.path.insert(0, str(Path(__file__).resolve().parent))
import opening_clips as O

CUT = 61
LAST = 133
ROOT = Path("reports/lift")


def solve(body, spec, t):
    hero = spec["hero"]
    frame = round(t * O.FPS)
    walk = frame >= CUT
    if walk:
        elapsed = (frame - CUT) / O.FPS
        cycle = elapsed * .76
        stride = (len(body.clips["Walk"]) - 1) / O.FPS
        phase = math.tau * cycle / stride
        source = "Walk"
        at = (cycle + (.13 if hero else .64)) % stride
        angle = (.42 if hero else -.51) * (1 - O.ease(elapsed / .65))
    else:
        source = "Lift" if hero else "Witness"
        at = min(14.96, 13 + t)
        angle = 1.04 * O.ease((at - 13.16) / 1.32) if hero else -1.08 * O.ease((at - 13.) / 1.56)

    # Use the exact approved local arm chain down to the finger tips,
    # only rotating its root about the shoulder as the stride advances.
    turns = body.locals_of(source, at)
    if hero and walk:
        held = body.locals_of("Lift", 14.96)
        for name in body.order:
            joint = name
            while joint and joint != "RightUpperArm":
                joint = body.parent[joint]
            if joint:
                turns[name] = held[name]
    poses = body.clips[source]
    sample = min(len(poses)-1, at * O.FPS)
    i = int(sample)
    hips = poses[i]["Hips"][0].lerp(poses[min(i+1, len(poses)-1)]["Hips"][0], sample-i)
    pose = O.Pose(body, turns, hips, turns["Hips"])
    if hero and walk:
        pose.turn("RightUpperArm", Quaternion(O.AHEAD, .265) @ Quaternion(O.LEFT, .11*math.sin(phase)))
    # Share the turn with the neck. The head still reaches the intended eyeline.
    axis = pose.at["Head"][1] @ O.UP
    pose.turn("Neck", Quaternion(axis, .35 * angle))
    pose.turn("Head", Quaternion(axis, .65 * angle))
    return pose, {}


def save(name, spec, scene, length, folder):
    private = Path(folder)/"editable"
    private.mkdir(exist_ok=True)
    (private/".gdignore").touch()
    scene.frame_set(45)
    scene.timeline_markers.new("Glance", frame=0)
    scene.timeline_markers.new("Cut to beach", frame=CUT)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(private/(name+".blend")), compress=True)


def main():
    actor = sys.argv[sys.argv.index("--")+1]
    folder = ROOT / ("departure_" + actor)
    data = json.loads((folder/"input.json").read_text())
    reference = json.loads((ROOT/("witness_"+actor)/"poses.json").read_text())
    data["clips"]["Cal"] = reference["clips"]["Cal"]
    body = O.Body(data)
    model = Path("assets/third_party/characters")/("twin_"+actor)/"approved/model.glb"
    O.solve = solve
    O.draw = save
    for name in ("Carry", "Return"):
        O.CLIPS[name] = lambda _: {"length": LAST/O.FPS, "hero": name == "Carry"}
        O.make(name, body, str(model.resolve()), str(folder.resolve()), True)
        (folder/(name+".glb")).replace(folder/(name.lower()+"_"+actor+".glb"))


if __name__ == "__main__":
    main()
