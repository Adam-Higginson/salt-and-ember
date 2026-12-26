"""Moves a clip's first pose to its very start (#1006).

    py tools/anim/start_at_zero.py CLIP_GLB OUT_GLB

Meshy writes a clip's first pose one frame in, not at 0. Played round and round, the body holds still
for that frame every time: once a stride, in the walk that everybody shares. Every pose is kept as it
is; only the times move. Never write over a file under assets/third_party/ before `art.py unshare`.
"""

import json
import struct
import sys

import numpy as np


def moved(data):
    """The .glb's bytes with each clip starting at 0, and how many seconds each one was late."""
    size = struct.unpack("<I", data[12:16])[0]
    said = json.loads(data[20:20 + size])
    body, out, late = 20 + size + 8, bytearray(data), {}
    for clip in said.get("animations", []):
        inputs = {s["input"] for s in clip["samplers"]}
        times = {}
        for i in inputs:
            each = said["accessors"][i]
            view = said["bufferViews"][each["bufferView"]]
            at = body + view.get("byteOffset", 0) + each.get("byteOffset", 0)
            times[i] = (at, np.frombuffer(data, "<f4", each["count"], at).copy())
        late[clip.get("name", "")] = first = min(float(t[0]) for _at, t in times.values())
        for i, (at, t) in times.items():
            t = np.maximum(t - np.float32(first), 0).astype("<f4")
            out[at:at + t.nbytes] = t.tobytes()
            said["accessors"][i]["min"], said["accessors"][i]["max"] = [float(t[0])], [float(t[-1])]
    text = json.dumps(said, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    rest = bytes(out[20 + size:])
    head = struct.pack("<4sII", b"glTF", 2, 20 + len(text) + len(rest)) + struct.pack("<I4s", len(text), b"JSON")
    return head + text + rest, late


def main(words):
    if len(words) != 2:
        print(__doc__)
        return 2
    with open(words[0], "rb") as f:
        data, late = moved(f.read())
    with open(words[1], "wb") as f:
        f.write(data)
    for name, seconds in late.items():
        print("%s started %.4f s late" % (name, seconds))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
