"""The twins' sitting clips as the game has them, written out so their hands can be laid down (#1006).

    godot_console.exe --headless --path . res://tools/anim/sample_poses.tscn -- \
        res://data/characters/cast/twin_boy.tres POSES_JSON Cal Sitting_Enter Sitting_Idle Sitting_Exit Sitting_Talking
    blender -b --factory-startup --python tools/anim/lap_clips.py -- MODEL_GLB POSES_JSON OUT_FOLDER
    blender -b --python tools/anim/bench_clips.py -- OUT_FOLDER/Sitting_Idle.glb LAID_FOLDER --onto --near
        (and --lands for Sitting_Enter)
    py tools/character/clip.py add twin_boy Sitting_Idle LAID_FOLDER/Sitting_Idle_Thigh.glb --kind=meshy_fingers

The bought clips are on the library's bones, or fitted to a twin as the game loads. This writes each one
on that twin's own bones, unchanged, which is what bench_clips.py lays hands on. 
Cal is not among the approved clips: make it first (opening_clips.py with the clip name Cal, and
clip.py add it), and give sample_poses that candidate's .tres in place of the cast file.
"""

import json
import os
import sys

from mathutils import Quaternion, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import opening_clips as O  # noqa: E402

CLIPS = ("Sitting_Enter", "Sitting_Idle", "Sitting_Exit", "Sitting_Talking")


def main():
    words = sys.argv[sys.argv.index("--") + 1:]
    model, said, folder = os.path.abspath(words[0]), words[1], os.path.abspath(words[2])
    os.makedirs(folder, exist_ok=True)
    with open(said, encoding="utf-8") as handle:
        read = json.load(handle)
    body = O.Body(read)
    rest = {n: Quaternion(b["rest"][3:]).normalized() for n, b in read["bones"].items()}
    body.rests = {n: rest[p].inverted() @ rest[n] if (p := body.parent[n]) else rest[n] for n in rest}
    enter = body.clips["Sitting_Enter"]
    # CharacterModel moves every other seated clip to where Sitting_Enter ends: not twice.
    back = (enter[-1]["Hips"][0] - enter[0]["Hips"][0]) * 1.0
    back.y = 0.0
    for name in CLIPS:
        frames = body.clips[name]
        moved = Vector() if name == "Sitting_Enter" else back

        def solve(at, _spec, t, frames=frames, name=name, moved=moved):
            turns = at.locals_of(name, t)
            i = min(int(round(t * O.FPS)), len(frames) - 1)
            return O.Pose(at, turns, frames[i]["Hips"][0] - moved, turns["Hips"]), {}

        O.solve = solve
        O.CLIPS[name] = lambda _body, frames=frames: dict(length=(len(frames) - 1) / O.FPS, views=())
        O.make(name, body, model, folder, False)


if __name__ == "__main__":
    main()
