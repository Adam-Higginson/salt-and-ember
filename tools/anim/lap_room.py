"""How far a twin's hands are in their clothes, or off them, on every frame (#1068).

    py tools/anim/lap_room.py DUMP [OUT.json]

DUMP is from tools/anim/skin_dump.gd. For each clip and hand, in millimetres: how deep the deepest
corner of hand or finger goes under the trousers or shirt, how high the whole hand floats above
them when none of it touches, and how deep the bare forearm goes.
"""

import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from skin_room import SIDES, Dump, Surface, samples  # noqa: E402


def frame(dump, patches, pose, cache):
    legs = tuple(np.round(pose[[dump.index[s + n] for s in SIDES for n in ("UpperLeg", "LowerLeg")]
                               + [dump.index["Hips"], dump.index["Chest"]], :3, 3], 3).ravel())
    if legs not in cache:
        skin = dump.skin(pose)
        cache.clear()
        cache[legs] = {side: Surface(skin, dump.body,
                                     (pose[dump.index[side + "UpperLeg"]][:3, 3]
                                      + pose[dump.index[side + "LowerLeg"]][:3, 3]) / 2, 0.3)
                       for side in SIDES}
    said = {}
    for side in SIDES:
        surface = cache[legs][side]
        corners, triangles = patches[side]
        d = surface.signed(samples(dump.skin(pose, corners), triangles))
        arm = surface.signed(dump.skin(pose, np.flatnonzero(dump.forearm[side])))
        said[side] = {"deep": max(0.0, -float(d.min())) * 1000, "off": max(0.0, float(d.min())) * 1000,
                      "arm": max(0.0, -float(arm.min())) * 1000}
    return said


def measure(dump, frames):
    patches = {side: dump.patch(side) for side in SIDES}
    cache = {}
    return [frame(dump, patches, pose, cache) for pose in frames]


def line(name, found):
    said = ["%-28s %4d frames" % (name, len(found))]
    for side in SIDES:
        deep = [f[side]["deep"] for f in found]
        said.append("| %s deep %5.1f (mean %4.1f) off %5.1f arm %5.1f" % (
            side[0], max(deep), np.mean(deep), max(f[side]["off"] for f in found),
            max(f[side]["arm"] for f in found)))
    return " ".join(said)


def main():
    dump = Dump(sys.argv[1])
    said = {}
    for clip in dump.clips:
        said[clip["clip"]] = measure(dump, dump.frames[clip["first"]:clip["first"] + clip["frames"]])
        print(line(clip["clip"], said[clip["clip"]]), flush=True)
    if len(sys.argv) > 2:
        with open(sys.argv[2], "w", encoding="utf-8") as handle:
            json.dump(said, handle)


if __name__ == "__main__":
    main()
