"""Puts right the blink, smile and speaking shapes of a grafted face, in its GLB (#1006).

    py tools/character/face_shapes.py check NAME [NAME ...]
    py tools/character/face_shapes.py mend NAME OUT.glb [--lash=MM --brow=MM]

NAME is a file in data/characters/cast. `mend` only ever writes a new file:
the art is hardlinked between worktrees, so a file that exists may be the approved one.
- A shape with fewer points than the face it belongs to is ignored by Godot, so nothing moves:
  the points missing are given the movement of the points they stand on.
- A lid that pulls the eyebrow down with it makes a scowl of every blink: the pull now fades
  out between the lash and the bottom of the brow, which are found in the paint. Where the paint
  misleads it (pale brows, a heavy lash), give both, in mm above the middle of the eye. Always
  look at the blink half shut and shut before using it.
- The inside of the mouth lies just behind the lips and comes forward as they part. Points put
  down at the wrong depth stay buried in the lips and leave a ragged hole: they are laid again.
"""
import io
import json
import os
import re
import struct
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
KINDS = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
WIDE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
BLINK = "Fcl_EYE_Close"
MOUTH = "Fcl_MTH_"
# Millimetres: skin kept with the lid above the lash, clear of the brow below it, and how far
# a brow may ride down with a blink before it reads as a scowl.
WITH_THE_LID, UNDER_THE_BROW, TOO_FAR = 2.0, 1.0, 3.0
# Metres: how far the mouth's inside comes forward, and the most any of it should move.
FORWARD, THROWN = 0.0032, 0.015


class Glb:
    def __init__(self, path):
        with open(path, "rb") as f:
            whole = f.read()
        size = struct.unpack("<I", whole[12:16])[0]
        self.json = json.loads(whole[20:20 + size])
        self.bytes = bytearray(whole[28 + size:28 + size + struct.unpack("<I", whole[20 + size:24 + size])[0]])

    def _raw(self, view, offset, kind, count, wide):
        view, kind = self.json["bufferViews"][view], np.dtype(KINDS[kind])
        at, step = view.get("byteOffset", 0) + offset, view.get("byteStride", 0) or kind.itemsize * wide
        rows = np.lib.stride_tricks.as_strided(np.frombuffer(self.bytes, np.uint8)[at:], (count, kind.itemsize * wide), (step, 1))
        return rows.copy().view(kind).reshape(count, wide)

    def read(self, index):
        a = self.json["accessors"][index]
        wide = WIDE[a["type"]]
        out = np.zeros((a["count"], wide), KINDS[a["componentType"]])
        if "bufferView" in a:
            out = self._raw(a["bufferView"], a.get("byteOffset", 0), a["componentType"], a["count"], wide)
        if "sparse" in a:
            s = a["sparse"]
            where, what = s["indices"], s["values"]
            at = self._raw(where["bufferView"], where.get("byteOffset", 0), where["componentType"], s["count"], 1).ravel()
            out[at] = self._raw(what["bufferView"], what.get("byteOffset", 0), a["componentType"], s["count"], wide)
        return out

    def add(self, rows):
        self.bytes += b"\0" * (-len(self.bytes) % 4)
        rows = np.ascontiguousarray(rows, np.float32)
        self.json["bufferViews"].append({"buffer": 0, "byteOffset": len(self.bytes), "byteLength": rows.nbytes})
        self.bytes += rows.tobytes()
        self.json["accessors"].append({"bufferView": len(self.json["bufferViews"]) - 1, "componentType": 5126, "type": "VEC3",
                                       "count": len(rows), "min": rows.min(0).tolist(), "max": rows.max(0).tolist()})
        return len(self.json["accessors"]) - 1

    def save(self, path):
        self.bytes += b"\0" * (-len(self.bytes) % 4)
        self.json["buffers"][0]["byteLength"] = len(self.bytes)
        head = json.dumps(self.json, separators=(",", ":")).encode()
        head += b" " * (-len(head) % 4)
        with open(path, "xb") as f:
            f.write(struct.pack("<5I", 0x46546C67, 2, 28 + len(head) + len(self.bytes), len(head), 0x4E4F534A) + head)
            f.write(struct.pack("<2I", len(self.bytes), 0x004E4942) + bytes(self.bytes))

    def shaped(self):
        """(primitive, shape names) for every mesh with shapes, the face before the mouth's inside."""
        found = [(p, (m.get("extras") or {}).get("targetNames", [])) for m in self.json["meshes"]
                 for p in m["primitives"] if p.get("targets")]
        return sorted(found, key=lambda f: -self.json["accessors"][f[0]["attributes"]["POSITION"]]["count"])

    def paint(self, primitive):
        """How light the paint is under each point, 0 to 255."""
        paint = self.json["materials"][primitive["material"]]["pbrMetallicRoughness"]["baseColorTexture"]["index"]
        view = self.json["bufferViews"][self.json["images"][self.json["textures"][paint]["source"]]["bufferView"]]
        at = view.get("byteOffset", 0)
        light = np.asarray(Image.open(io.BytesIO(bytes(self.bytes[at:at + view["byteLength"]]))).convert("L"), float)
        uv = self.read(primitive["attributes"]["TEXCOORD_0"]) % 1.0
        return light[(uv[:, 1] * light.shape[0]).astype(int), (uv[:, 0] * light.shape[1]).astype(int)]


def person(name):
    with open(os.path.join(ROOT, "data/characters/cast", name + ".tres"), encoding="utf-8") as f:
        cast = f.read()
    model = re.search(r'(?m)^whole = "res://([^"]+)"', cast).group(1)
    eyes = [re.search(r"%s = Vector4\(([^)]*)\)" % k, cast) for k in ("eye_centres", "eye_shape")]
    return os.path.join(ROOT, model), [[float(x) for x in e.group(1).split(",")] for e in eyes if e]


def fill(rows, points):
    """A shape's rows for every point: those left out move as the nearest point does."""
    if len(rows) == len(points):
        return rows
    known = points[:len(rows)]
    near = [int(np.argmin(((known - p) ** 2).sum(1))) for p in points[len(rows):]]
    return np.vstack([rows, rows[near]])


def brow_line(points, light, centre, across, lid):
    """(xs, lash tops, brow bottoms) over one eye, from the paint, in mm above the eye's middle."""
    x, h = points[:, 0] * 1000 - centre[0], points[:, 1] * 1000 - centre[1]
    front = points[:, 2] > np.percentile(points[abs(h) < 20][:, 2], 55)
    skin = np.percentile(light[front & (abs(x) < across) & (h > lid + 2) & (h < lid + 14)], 75)
    xs, lash, brow = np.arange(-1.6, 1.61, 0.2) * across, [], []
    for at in xs:
        column, bare, dark = front & (abs(x - at) < across * 0.16), np.nan, np.nan
        for low in np.arange(lid - 1.0, 36.0, 1.0):
            here = light[column & (h >= low) & (h < low + 2.0)]
            if len(here) < 3:
                continue
            # Lashes are as dark as a brow: there has to be skin between.
            if np.isnan(bare) and np.median(here) > skin * 0.8:
                bare = low
            if not np.isnan(bare) and np.median(here) < skin * 0.72:
                dark = low
                break
        lash.append(bare if not np.isnan(dark) else np.nan)
        brow.append(dark)
    if np.isnan(brow).sum() > len(brow) * 0.6:
        return None
    return xs, even(xs, lash), even(xs, brow)


def even(xs, heights):
    """A line with its gaps filled and its odd ones out dropped."""
    heights = np.array(heights)
    good = ~np.isnan(heights)
    good &= abs(heights - np.nanmedian(heights)) < 7.0
    heights = np.interp(xs, xs[good], heights[good])
    middle = np.array([np.median(heights[max(0, i - 2):i + 3]) for i in range(len(xs))])
    return np.convolve(np.pad(middle, 1, "edge"), [0.25, 0.5, 0.25], "valid")


def lids(points, light, eyes, blink, given=None):
    """(how much of the blink each point keeps, how far the brows ride down with it now in mm)."""
    keep, drags = np.ones(len(points)), []
    centres, (across, lid) = eyes[0], eyes[1][:2]
    middle = (centres[0] + centres[2]) / 2
    sides = [brow_line(points, light, c, across, lid) for c in (centres[:2], centres[2:])]
    if given:
        ends = np.array([-1.6, 1.6]) * across
        sides = [(ends, np.full(2, given[0]), np.full(2, given[1]))] * 2
    if not any(sides):
        return keep, 0.0
    for side, centre in enumerate((centres[:2], centres[2:])):
        # A strand of hair or a heavy lash can hide one brow: the other eye, mirrored, has a say.
        mine, other = sides[side], sides[1 - side]
        other = other and (other[0], other[1][::-1], other[2][::-1])
        line = (mine or other) if not (mine and other) else (
            mine[0], np.maximum(mine[1], other[1]), np.maximum(mine[2], other[2]))
        x, h = points[:, 0] * 1000 - centre[0], points[:, 1] * 1000 - centre[1]
        mine = (points[:, 0] * 1000 < middle) == (centre[0] < middle)
        # The lash goes down whole, or it smears; the lid is never held open.
        xs, lash, brows = line
        low = np.maximum(np.interp(x, xs, lash), lid) + WITH_THE_LID
        top = np.maximum(np.interp(x, xs, brows) - UNDER_THE_BROW, low + 3.0)
        t = np.clip((h - low) / (top - low), 0.0, 1.0)
        keep = np.where(mine, 1.0 - t * t * (3.0 - 2.0 * t), keep)
        brow = mine & (abs(x) < across) & (h > top) & (h < top + 4)
        drags.append(float(np.mean(-blink[brow][:, 1]) * 1000) if brow.any() else 0.0)
    return keep, max(drags, default=0.0)


def lay_mouth(inside, face):
    """Where the mouth's inside belongs at rest: at its own spot, just behind the front of the face."""
    front = face[face[:, 2] > np.median(inside[:, 2]) - 0.03]
    depth = []
    for point in inside:
        near = front[((front[:, :2] - point[:2]) ** 2).sum(1) < 0.004 ** 2]
        depth.append(np.percentile(near[:, 2], 80) if len(near) else np.nan)
    depth = np.array(depth)
    # A mouth goes evenly round the face, whatever a lip or a tooth does under it.
    good = ~np.isnan(depth)
    curve = np.polyfit(inside[good, 0], depth[good], 2)
    laid = inside.copy()
    laid[:, 2] = np.polyval(curve, inside[:, 0]) - FORWARD
    return laid


def faults(name):
    path, eyes = person(name)
    glb, said = Glb(path), []
    for primitive, names in glb.shaped():
        count = glb.json["accessors"][primitive["attributes"]["POSITION"]]["count"]
        points = glb.read(primitive["attributes"]["POSITION"])
        for called, target in zip(names, primitive["targets"]):
            rows = glb.read(target["POSITION"])
            if len(rows) != count:
                said.append("%s has %d points for a face of %d: Godot ignores it" % (called, len(rows), count))
            if called.startswith(MOUTH) and count < 1000 and np.linalg.norm(rows, axis=1).max() > THROWN:
                said.append("%s throws part of the mouth %d mm" % (called, 1000 * np.linalg.norm(rows, axis=1).max()))
            if called == BLINK and count > 1000 and len(eyes) == 2:
                drag = lids(points, glb.paint(primitive), eyes, fill(rows, points))[1]
                if drag > TOO_FAR:
                    said.append("a blink pulls the eyebrows down %.1f mm" % drag)
    return said


def mend(name, out, given=None):
    path, eyes = person(name)
    if os.path.lexists(out):
        raise SystemExit("face_shapes: %s is there already: give a new file" % out)
    glb = Glb(path)
    for index, (primitive, names) in enumerate(glb.shaped()):
        points = glb.read(primitive["attributes"]["POSITION"])
        keep = np.ones(len(points))
        if index == 0 and len(eyes) == 2:
            blink = fill(glb.read(primitive["targets"][names.index(BLINK)]["POSITION"]), points)
            keep, drag = lids(points, glb.paint(primitive), eyes, blink, given)
            if drag <= TOO_FAR and not given:
                keep = np.ones(len(points))
        for called, target in zip(names, primitive["targets"]):
            for part in list(target):
                rows = fill(glb.read(target[part]), points)
                if called == BLINK and index == 0:
                    rows = rows * keep[:, None]
                target[part] = glb.add(rows)
        moves = [(target, glb.read(target["POSITION"])) for called, target in zip(names, primitive["targets"])
                 if called.startswith(MOUTH)]
        thrown = [m for m in moves if np.linalg.norm(m[1], axis=1).max() > THROWN]
        if index and thrown:
            primitive["attributes"]["POSITION"] = glb.add(lay_mouth(points, face))
            # Every shape that made up for the wrong depth would now overshoot by as much.
            for target, moved in thrown:
                moved[:, 2] = FORWARD
                target["POSITION"] = glb.add(moved)
        face = points if index == 0 else face
    glb.save(out)


if __name__ == "__main__":
    plain = [w for w in sys.argv[1:] if not w.startswith("--")]
    if len(plain) > 1 and plain[0] == "check":
        wrong = {who: faults(who) for who in plain[1:]}
        for who, said in wrong.items():
            print("%-12s %s" % (who, "; ".join(said) or "ok"))
        sys.exit(1 if any(wrong.values()) else 0)
    elif len(plain) == 3 and plain[0] == "mend":
        by_hand = dict(w[2:].split("=", 1) for w in sys.argv[1:] if w.startswith("--"))
        mend(plain[1], plain[2], (float(by_hand["lash"]), float(by_hand["brow"])) if by_hand else None)
        print("wrote", plain[2])
    else:
        sys.exit(__doc__)
