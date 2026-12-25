"""The skin of a hand, bent as the game bends it (#1006), for motion.py to judge.

Every joint of a finger can be within a person's range while the skin is torn, a finger is inside
the palm or the thumb sticks out of a fist. HandSkin (scripts/art/hand_skin.gd) writes the skin down
once for a character; here it is bent by a clip's own turns, in the hand's space, many frames at once.
"""

import json

import numpy as np

FINGERS = ("Index", "Middle", "Ring", "Little")


def matrices(turn, at):
    """4x4s from turns (x, y, z, w) and places."""
    x, y, z, w = np.moveaxis(turn / np.linalg.norm(turn, axis=-1, keepdims=True), -1, 0)
    m = np.zeros(turn.shape[:-1] + (4, 4))
    m[..., 0, :3] = np.stack([1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], -1)
    m[..., 1, :3] = np.stack([2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], -1)
    m[..., 2, :3] = np.stack([2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)], -1)
    m[..., :3, 3] = at
    m[..., 3, 3] = 1
    return m


class Hand:
    def __init__(self, side, said):
        self.side, self.bones = side, [b["name"] for b in said["bones"]]
        self.parent = [b["parent"] for b in said["bones"]]
        self.at = np.array([b["at"] for b in said["bones"]]) * said["size"]
        self.rest = np.array([b["rest"] for b in said["bones"]])
        self.index = {n: i for i, n in enumerate(self.bones)}
        points, who, much, holds, triangles, seen = [], [], [], [], [], 0
        for skin in said["skins"]:
            corners = np.array(skin["corners"]).reshape(-1, 3)
            each, bone = skin["each"], np.array(skin["bone"])
            bind = np.tile(np.eye(4), (len(bone), 1, 1))
            bind[:, :3] = np.array(skin["holds"]).reshape(-1, 3, 4)
            bind[:, :3] *= said["size"]
            follow = np.array(skin["who"]).reshape(-1, each)
            weight = np.array(skin["much"]).reshape(-1, each)
            four = np.concatenate([corners, np.ones((len(corners), 1))], 1)
            held = np.einsum("pkij,pj->pki", bind[np.maximum(follow, 0)], four)
            pad = 8 - each
            points.append(np.pad(held, ((0, 0), (0, pad), (0, 0))))
            who.append(np.pad(np.where(follow < 0, 0, bone[np.maximum(follow, 0)]), ((0, 0), (0, pad))))
            much.append(np.pad(weight, ((0, 0), (0, pad))))
            triangles.append(np.array(skin["triangles"], int).reshape(-1, 3) + seen)
            seen += len(corners)
        self.points, self.who, self.much = (np.concatenate(v) for v in (points, who, much))
        self.triangles = np.concatenate(triangles)
        edges = np.concatenate([self.triangles[:, [0, 1]], self.triangles[:, [1, 2]], self.triangles[:, [2, 0]]])
        self.edges = np.unique(np.sort(edges, axis=1), axis=0)
        strongest = self.much.argmax(axis=1)
        self.owner = self.who[np.arange(len(self.who)), strongest]
        self.flat = self.bend(self.rest[None])[0][0]
        self.lengths = np.linalg.norm(self.flat[self.edges[:, 0]] - self.flat[self.edges[:, 1]], axis=1)

    def bend(self, turns):
        """The skin, and each bone's place, for turns (frames, bones, 4), in the hand's space."""
        local = matrices(turns, self.at)
        local[:, 0] = np.eye(4)
        whole = local.copy()
        for i in range(1, len(self.bones)):
            whole[:, i] = whole[:, self.parent[i]] @ local[:, i]
        skin = np.zeros((len(turns), len(self.points), 3))
        for k in range(self.who.shape[1]):
            if self.much[:, k].any():
                skin += np.einsum("fpij,pj->fpi", whole[:, self.who[:, k]], self.points[:, k])[..., :3] * self.much[:, k, None]
        return skin, whole[:, :, :3, 3]

    def pulled(self, skin):
        """How far the thumb's skin is pulled past its own length, as a share of the hand's length.
        The fingers' isn't judged: the backs of the knuckles stretch as far in a good fist."""
        thumb = [i for i, n in enumerate(self.bones) if "Thumb" in n]
        edges = np.isin(self.owner[self.edges], thumb).any(axis=1)
        a, b = self.edges[edges].T
        now = np.linalg.norm(skin[:, a] - skin[:, b], axis=2) - self.lengths[edges]
        return np.sort(now, axis=1)[:, -4:].mean(axis=1) / np.ptp(self.flat, axis=0).max()

    def reach(self, skin, at):
        """How far up the hand each fingertip and the thumb's is: 0 at the wrist, 1 at the knuckles."""
        knuckle = at[:, self.index[self.side + "MiddleProximal"]]
        out = {}
        for finger in FINGERS + ("Thumb",):
            mine = np.where(self.owner == self.index[self.side + finger + "Distal"])[0]
            end = mine[np.argsort(np.linalg.norm(self.flat[mine], axis=1))[-5:]]
            out[finger] = np.sum(skin[:, end].mean(axis=1) * knuckle, axis=1) / np.sum(knuckle ** 2, axis=1)
        return out


def load(path):
    """Each hand that has every finger. A hand with fewer bones (three of the cast) has no fist to judge."""
    with open(path, encoding="utf-8") as f:
        hands = {side: Hand(side, said) for side, said in json.load(f).items() if said["skins"]}
    return {side: hand for side, hand in hands.items()
            if all(side + f + "Distal" in hand.index and side + f + "Proximal" in hand.index for f in FINGERS + ("Thumb",))}
