"""A twin's own skin, posed as the game drew it, and how far one part of it is from another (#1068).

tools/anim/skin_dump.gd writes it down: each mesh once (corners, weights, triangles and the pose each
bone was bound in), then every bone's place on every frame. Distances are in metres in the world,
and negative inside.
"""

import json

import numpy as np
from scipy.spatial import cKDTree

# How deep, in metres, a point may be found before it is checked that it is inside at all.
DOUBT = 0.004
# Points this close together are inside or outside together, in metres.
BOX = 0.012
FINGERS = ("Thumb", "Index", "Middle", "Ring", "Little")
SIDES = ("Left", "Right")


class Dump:
    def __init__(self, folder):
        meta = json.load(open(folder + "/meta.json"))
        self.bones = [b["name"] for b in meta["bones"]]
        self.parent = [b["parent"] for b in meta["bones"]]
        self.index = {n: i for i, n in enumerate(self.bones)}
        frames = np.fromfile(folder + "/frames.bin", np.float32).reshape(-1, len(self.bones), 3, 4)
        self.frames = np.tile(np.eye(4), (len(frames), len(self.bones), 1, 1))
        self.frames[:, :, :3] = frames
        self.clips = [dict(c, first=c["start"] // (len(self.bones) * 12)) for c in meta.get("clips", [])]
        self.names = meta.get("names", [])
        points, holds, weights, triangles, binds, bound_to = [], [], [], [], [], []
        seen = 0
        for mesh in meta["meshes"]:
            first = len(bound_to)
            for bind in mesh["binds"]:
                pose = np.eye(4)
                pose[:3] = np.array(bind["pose"]).reshape(3, 4)
                binds.append(pose)
                bound_to.append(bind["bone"])
            for surface in mesh["surfaces"]:
                v = np.array(surface["v"]).reshape(-1, 3)
                each = len(surface["bones"]) // len(v)
                pad = ((0, 0), (0, 8 - each))
                points.append(v)
                holds.append(np.pad(np.array(surface["bones"], int).reshape(-1, each) + first, pad))
                weights.append(np.pad(np.array(surface["weights"]).reshape(-1, each), pad))
                triangles.append(np.array(surface["tri"], int).reshape(-1, 3) + seen)
                seen += len(v)
        points = np.concatenate(points)
        self.points = np.concatenate([points, np.ones((len(points), 1))], 1)
        self.holds, self.weights = np.concatenate(holds), np.concatenate(weights)
        self.triangles = np.concatenate(triangles)
        self.binds, self.bound_to = np.array(binds), np.array(bound_to)
        strongest = self.holds[np.arange(len(points)), self.weights.argmax(1)]
        self.owner = np.array([self.bones[b] for b in self.bound_to[strongest]])
        arm = ("UpperArm", "LowerArm", "Hand") + FINGERS
        self.hand, self.forearm = {}, {}
        for side in SIDES:
            self.hand[side] = np.array([o.startswith(side) and any(k in o for k in ("Hand",) + FINGERS)
                                        for o in self.owner])
            self.forearm[side] = self.owner == side + "LowerArm"
        body = np.array([not (any(k in o for k in arm) or o in ("Head", "Neck") or "Eye" in o)
                         for o in self.owner])
        # Everything a hand could sink into: the clothes and the trunk, not the arms or head.
        self.body = self.triangles[body[self.triangles].all(1)]

    def rest(self, bone):
        """Where [param bone] stood when the skin was bound to it."""
        at = int(np.nonzero(self.bound_to == self.index[bone])[0][0])
        return np.linalg.inv(self.binds[at])

    def skin(self, pose, corners=None):
        """The corners [param corners] (all of them) with the bones at [param pose]."""
        if corners is None:
            corners = slice(None)
        moved = pose[self.bound_to] @ self.binds
        return np.einsum("vk,vkij,vj->vi", self.weights[corners], moved[self.holds[corners]][:, :, :3],
                         self.points[corners])

    def patch(self, side):
        """A hand's corners, and its triangles counted among them."""
        corners = np.flatnonzero(self.hand[side])
        own = self.triangles[self.hand[side][self.triangles].all(1)]
        among = np.full(len(self.hand[side]), -1)
        among[corners] = np.arange(len(corners))
        return corners, among[own]


def closest(p, a, b, c):
    """For points p (n, 3) and their triangles (n, k, 3): squared distances (n, k) and the places."""
    p = p[:, None, :]
    ab, ac, ap, bp, cp = b - a, c - a, p - a, p - b, p - c
    d1, d2 = (ab * ap).sum(-1), (ac * ap).sum(-1)
    d3, d4 = (ab * bp).sum(-1), (ac * bp).sum(-1)
    d5, d6 = (ab * cp).sum(-1), (ac * cp).sum(-1)
    va, vb, vc = d3 * d6 - d5 * d4, d5 * d2 - d1 * d6, d1 * d4 - d3 * d2
    den = va + vb + vc
    den = np.where(np.abs(den) < 1e-18, 1e-18, den)
    q = a + ab * (vb / den)[..., None] + ac * (vc / den)[..., None]

    def put(mask, value):
        nonlocal q
        q = np.where(mask[..., None], value, q)

    with np.errstate(all="ignore"):
        along = np.nan_to_num((d4 - d3) / ((d4 - d3) + (d5 - d6)))
        put((va <= 0) & ((d4 - d3) >= 0) & ((d5 - d6) >= 0), b + (c - b) * along[..., None])
        put((vb <= 0) & (d2 >= 0) & (d6 <= 0), a + ac * np.nan_to_num(d2 / (d2 - d6))[..., None])
        put((vc <= 0) & (d1 >= 0) & (d3 <= 0), a + ab * np.nan_to_num(d1 / (d1 - d3))[..., None])
    put((d6 >= 0) & (d5 <= d6), c)
    put((d3 >= 0) & (d4 <= d3), b)
    put((d1 <= 0) & (d2 <= 0), a)
    return ((p - q) ** 2).sum(-1), q


def winding(points, t):
    """How many times the triangles t are wrapped round each point: 0 outside, 1 inside."""
    a, b, c = (t[None, :, i] - points[:, None] for i in range(3))
    la, lb, lc = (np.linalg.norm(x, axis=-1) for x in (a, b, c))
    triple = np.einsum("pti,pti->pt", a, np.cross(b, c))
    below = la * lb * lc + (a * b).sum(-1) * lc + (b * c).sum(-1) * la + (c * a).sum(-1) * lb
    return np.abs(np.arctan2(triple, below).sum(-1)) / (2 * np.pi)


class Surface:
    """The triangles within reach of one place, to measure many points against."""

    def __init__(self, v, triangles, about, within=0.18):
        self.whole = v[triangles]
        t = self.whole
        t = t[((t.max(1) >= about - within) & (t.min(1) <= about + within)).all(1)]
        n = np.cross(t[:, 2] - t[:, 0], t[:, 1] - t[:, 0]) if len(t) else np.zeros((0, 3))
        length = np.linalg.norm(n, axis=1)
        ok = length > 1e-12
        self.t, self.n = t[ok], n[ok] / length[ok, None]
        self.tree = cKDTree(self.t.mean(1)) if len(self.t) else None

    def signed(self, points, reach=0.07, nearest=40, doubt=DOUBT):
        """How far each point is from the surface, negative inside. No further than reach."""
        if self.tree is None or not len(points):
            return np.full(len(points), reach)
        _, near = self.tree.query(points, min(nearest, len(self.t)))
        near = near.reshape(len(points), -1)
        t = self.t[near]
        d2, q = closest(points, t[:, :, 0], t[:, :, 1], t[:, :, 2])
        least = d2.min(1)
        # At an edge or a corner several triangles tie: they say which side together.
        facing = ((d2 <= least[:, None] * 1.02 + 1e-10)[..., None] * self.n[near]).sum(1)
        at = q[np.arange(len(points)), d2.argmin(1)]
        sign = np.where(((points - at) * facing).sum(1) < 0, -1.0, 1.0)
        found = np.minimum(np.sqrt(least) * sign, reach)
        # Past an open edge (a hem, a cuff) the nearest triangle can face away from a point that
        # is outside everything. A deep one is only believed if the clothes are round it.
        deep = np.flatnonzero(found < -doubt)
        if len(deep):
            # Once for each little box of points: a hand has hundreds close together.
            boxes, first, which = np.unique(np.floor(points[deep] / BOX), axis=0, return_index=True,
                                            return_inverse=True)
            stand = points[deep[first]]
            around = np.concatenate([winding(stand[i:i + 32], self.whole) for i in range(0, len(stand), 32)])
            out = deep[around[which.ravel()] < 0.5]
            found[out] = -found[out]
        return found


def samples(skin, triangles):
    """A hand's corners and the middle of each of its triangles."""
    return np.concatenate([skin, skin[triangles].mean(1)])
