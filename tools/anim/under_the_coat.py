"""Keeps the captain's feathers under his coat (#1006).

    py tools/anim/under_the_coat.py HERON_GLB OUT_GLB

Meshy tied the coat, its lining and the feathers beneath to his hips and thighs in three different
ways, so they came out through one another whenever he bent. Round his hips all of them now move by
where they are, whichever layer they're in, and the hidden ones are drawn in a little: the cloth is
a few big flat triangles, which cut the corner of any bend. In his sleeves the feathers follow the
cloth over them, and those too deep to see are left out. The front of the skirt stays as it was: it
has to lie over his lap when he sits. No clip changes.
The shells are told apart by being separate pieces, the coat being the one that spans COAT. Never
write over a file under assets/third_party/ before `art.py unshare`.
"""

import json
import struct
import sys

import numpy as np

COAT = (0.88, 1.56)  # how high its hem and collar are, in the rest pose
HEM = 0.93
DEEP = 1.02  # what is wholly over this and under the coat is never seen
WINGS = 0.27  # further out than this is wing, inside a sleeve
KINDS = {5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
WIDTHS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


MIDDLE = (0.0, -0.03)  # of his body under the coat, across and front to back


def behind(points):
    """1 at his back, 0 at his front."""
    return 1 - smooth(-0.05, 0.03, points[..., 2])


def smooth(low, high, x):
    u = np.clip((x - low) / (high - low), 0, 1)
    return u * u * (3 - 2 * u)


def pieces(points, triangles):
    """Which connected piece each vertex is in."""
    seen = {}
    weld = [seen.setdefault(tuple(np.round(p, 4)), len(seen)) for p in points]
    up = list(range(len(seen)))

    def top(a):
        while up[a] != a:
            up[a] = up[up[a]]
            a = up[a]
        return a

    for a, b, c in triangles:
        up[top(weld[a])] = top(weld[b])
        up[top(weld[b])] = top(weld[c])
    return np.array([top(a) for a in weld])


def drawn_in(points, triangles, coat, sleeve):
    """The points, with the lining and what is inside it nearer his middle than they were."""
    high = points[:, 1]
    out_from = points[:, [0, 2]] - np.array(MIDDLE)
    a, b, c = (points[triangles[:, k]] for k in range(3))
    facing = np.cross(b - a, c - a)
    inward = np.zeros(len(points))
    for k in range(3):
        np.add.at(inward, triangles[:, k], (facing[:, [0, 2]] * out_from[triangles[:, k]]).sum(1))
    lining = coat & (inward < 0) & (sleeve < 0.3)
    within = ~coat & (abs(points[:, 0]) < WINGS) & (high < 1.15) & (points[:, 2] < 0.07)
    by = np.where(lining, 0.24 * smooth(0.95, 1.03, high) * (1 - smooth(1.2, 1.3, high)), 0) \
        + np.where(within, 0.55 * smooth(0.90, 0.99, high), 0)
    out = points.copy()
    out[:, [0, 2]] -= out_from * (by * behind(points))[:, None]
    return out


def coat_spans(mine, cloth, points):
    """Whether a piece is inside the coat, and not a toggle sewn on the front of it."""
    front = points[cloth[:, 0]][:, 2]
    return not (mine[:, 2].min() > 0.07 and front.max() > 0.07)


def tucked(points, triangles, weights, arms):
    """The weights, a column a bone, with everything under the coat following it."""
    piece, high = pieces(points, triangles), points[:, 1]
    left_out = np.zeros(len(points), bool)
    spans = {p: (high[piece == p].min(), high[piece == p].max()) for p in np.unique(piece)}
    coat = piece == next(p for p, (low, top) in spans.items()
                         if low > COAT[0] and top < COAT[1] and (piece == p).sum() > 500)
    cloth = triangles[coat[triangles[:, 0]]]
    a, b, c = (points[cloth[:, k]] for k in range(3))

    def over(p):
        """The weights of the cloth at the very spot nearest to p."""
        ab, ac, ap = b - a, c - a, p - a
        d1, d2, d3 = (ab * ab).sum(1), (ab * ac).sum(1), (ac * ac).sum(1)
        d4, d5 = (ap * ab).sum(1), (ap * ac).sum(1)
        flat = np.maximum(d1 * d3 - d2 * d2, 1e-12)
        v, w = (d3 * d4 - d2 * d5) / flat, (d1 * d5 - d2 * d4) / flat
        share = np.stack([1 - v - w, v, w], 1)
        # Past an edge, near enough: back onto the triangle.
        share = np.clip(share, 0, None)
        share /= share.sum(1, keepdims=True)
        spot = a * share[:, :1] + b * share[:, 1:2] + c * share[:, 2:]
        best = np.argmin(((spot - p) ** 2).sum(1))
        return (weights[cloth[best]] * share[best][:, None]).sum(0)

    # One answer for every layer at a spot: the cloth's, smoothed over its width and height.
    sleeve = weights[:, arms].sum(1)
    body = coat & (sleeve < 0.3)
    round_hips = weights[body].copy()
    round_hips[:, arms] = 0
    round_hips /= round_hips.sum(1, keepdims=True)

    def layer(p):
        x, y = p[0], max(p[1], HEM)
        near = np.exp(-((points[body, 0] - x) / 0.045) ** 2 - ((np.maximum(high[body], HEM) - y) / 0.045) ** 2) + 1e-12
        return (round_hips * near[:, None]).sum(0) / near.sum()

    out = weights.copy()
    for v in np.flatnonzero(coat):
        by_place = (1 - smooth(1.14, 1.30, high[v])) * (1 - smooth(0.1, 0.5, sleeve[v])) * behind(points[v])
        if by_place > 0:
            out[v] = weights[v] * (1 - by_place) + layer(points[v]) * by_place
    for p, (low, top) in spans.items():
        mine = np.flatnonzero(piece == p)
        if coat[mine[0]] or low > 1.15 or not coat_spans(points[mine], cloth, points):
            continue
        left_out[mine] = (high[mine] > DEEP) & (abs(points[mine, 0]) > WINGS)
        aside = abs(points[mine, 0]).min() > WINGS
        if not aside and low > 0.55 and top < 1.12:  # a tail or skirt feather hangs from the hem
            much = behind(points[mine].mean(0))  # whole, so that none is bent across its middle
            out[mine] = [weights[v] * (1 - much) + layer(points[v]) * much for v in mine]
            continue
        for v in mine:
            wing = abs(points[v, 0]) > WINGS
            under = smooth(0.95, 1.04, high[v]) if wing else smooth(0.80, 0.92, high[v])
            if not wing:
                under *= behind(points[v])
            if under > 0:
                out[v] = weights[v] * (1 - under) + (over if wing else layer)(points[v]) * under
    return out, left_out, drawn_in(points, triangles, coat, sleeve)


def main(words):
    if len(words) != 2:
        print(__doc__)
        return 2
    with open(words[0], "rb") as f:
        data = f.read()
    size = struct.unpack("<I", data[12:16])[0]
    said, start, new = json.loads(data[20:20 + size]), 28 + size, bytearray(data)

    def rows(i):
        a = said["accessors"][i]
        view, wide = said["bufferViews"][a["bufferView"]], WIDTHS[a["type"]]
        kind = np.dtype(KINDS[a["componentType"]])
        step = view.get("byteStride", 0) or wide * kind.itemsize
        at = start + view.get("byteOffset", 0) + a.get("byteOffset", 0)
        return at, step, kind, np.stack([np.frombuffer(data, kind, wide, at + k * step) for k in range(a["count"])])

    part = said["meshes"][0]["primitives"][0]
    named = part["attributes"]
    at_p, step_p, kind_p, points = rows(named["POSITION"])
    points = points.astype(float)
    at_j, step_j, kind_j, joints = rows(named["JOINTS_0"])
    at_w, step_w, kind_w, share = rows(named["WEIGHTS_0"])
    full = np.zeros((len(points), int(joints.max()) + 1))
    for k in range(4):
        full[np.arange(len(points)), joints[:, k]] += share[:, k]
    at_i, step_i, kind_i, corners = rows(part["indices"])
    triangles = corners.astype(int).reshape(-1, 3)
    bones = [said["nodes"][k].get("name", "") for k in said["skins"][0]["joints"]]
    arms = [k for k, name in enumerate(bones[:full.shape[1]]) if "Arm" in name or "Hand" in name or "Shoulder" in name]
    after, left_out, moved = tucked(points, triangles, full, arms)
    gone = np.flatnonzero(left_out[triangles].all(axis=1))
    for each in gone:  # a triangle with one corner draws nothing
        new[at_i + 3 * each * step_i:at_i + 3 * (each + 1) * step_i] = \
            np.repeat(triangles[each][:1], 3).astype(kind_i).tobytes()
    for v in np.flatnonzero(abs(moved - points).max(axis=1) > 1e-5):
        new[at_p + v * step_p:at_p + v * step_p + 3 * kind_p.itemsize] = moved[v].astype(kind_p).tobytes()
    changed = np.flatnonzero(abs(after - full).max(axis=1) > 1e-4)
    for v in changed:
        best = np.argsort(-after[v])[:4]
        value = after[v][best] / after[v][best].sum()
        new[at_j + v * step_j:at_j + v * step_j + 4 * kind_j.itemsize] = best.astype(kind_j).tobytes()
        new[at_w + v * step_w:at_w + v * step_w + 4 * kind_w.itemsize] = value.astype(kind_w).tobytes()
    with open(words[1], "wb") as f:
        f.write(new)
    print("%d of %d points tied afresh, %d hidden triangles left out" % (len(changed), len(points), len(gone)))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
