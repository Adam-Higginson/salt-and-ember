"""Draws the two pictures an animal's fur is grown from (FurredStyle, #1146), out of what Painted.furred wrote.

py tools/props/wild/fur.py <name>_fur.npz <folder>/<name> [--size 2048] [--lock 0.0020]

NAME_coat: which way the fur lies along the skin (red, green), how long it is (blue), how tall each lock
stands (alpha). NAME_form: the small shapes of it (red, green), shade (blue), bare skin (alpha)."""
import argparse
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, map_coordinates

MARGIN = 12  # How far past the edge of each piece it is painted on, in pixels, so no seam shows from afar.


def spread(tris, size):
    """Which triangle each pixel belongs to, and where in it (three shares). Row 0 is the top."""
    own = np.full((size, size), -1); share = np.zeros((size, size, 3), np.float32)
    px = tris * size - .5; px[..., 1] = (1 - tris[..., 1]) * size - .5
    for i, ((x0, y0), (x1, y1), (x2, y2)) in enumerate(px):
        d = (y1 - y2) * (x0 - x2) + (x2 - x1) * (y0 - y2)
        if abs(d) < 1e-9: continue
        a, b = int(max(0, np.floor(min(x0, x1, x2)))), int(min(size - 1, np.ceil(max(x0, x1, x2))))
        e, g = int(max(0, np.floor(min(y0, y1, y2)))), int(min(size - 1, np.ceil(max(y0, y1, y2))))
        x, y = np.meshgrid(np.arange(a, b + 1), np.arange(e, g + 1))
        u = ((y1 - y2) * (x - x2) + (x2 - x1) * (y - y2)) / d; v = ((y2 - y0) * (x - x2) + (x0 - x2) * (y - y2)) / d; w = 1 - u - v
        hit = np.minimum(np.minimum(u, v), w) >= -.02
        own[y[hit], x[hit]] = i; share[y[hit], x[hit]] = np.stack([u, v, w], -1)[hit]
    return own, share


def locks(at, lies, lock, seed=5):
    """Painted locks: noise drawn out along the way the fur lies, so they run on over every seam. 0 to 1, evenly."""
    grain = np.random.default_rng(seed).random((96, 96, 96), np.float32); out = np.zeros(len(at), np.float32)
    for wide, share in ((lock * 1.9, .45), (lock, .38), (lock * .5, .17)):
        total = np.zeros(len(at), np.float32); steps = np.linspace(-1, 1, 11)
        for t in steps:
            q = (at + lies * (t * wide * 4.5)) / wide + seed
            total += map_coordinates(grain, q.T, order=1, mode="grid-wrap") * (1 - .75 * abs(t))
        total -= total.mean(); out += share * total / total.std()
    return np.argsort(np.argsort(out)).astype(np.float32) / len(out)


def main():
    ask = argparse.ArgumentParser(); ask.add_argument("source"); ask.add_argument("out"); ask.add_argument("--size", type=int, default=2048); ask.add_argument("--lock", type=float, default=.0020)
    o = ask.parse_args(); d = np.load(o.source); n = o.size
    own, share = spread(d["uv"], n)
    far, (r, k) = distance_transform_edt(own < 0, return_indices=True)
    own, share = own[r, k], share[r, k]; on = far <= MARGIN; i, w = own[on], share[on]
    give = lambda what: np.einsum("nj,nj...->n...", w, what[i])
    at, lies, long, bare = give(d["at"]), give(d["lies"]), give(d["long"]), give(d["bare"])
    lies /= np.maximum(np.linalg.norm(lies, axis=1, keepdims=True), 1e-6)
    # Across and up the picture, as directions in the world, one pair for each triangle.
    p, uv = d["at"], d["uv"]; e1, e2 = p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]; t1, t2 = uv[:, 1] - uv[:, 0], uv[:, 2] - uv[:, 0]
    det = t1[:, 0] * t2[:, 1] - t2[:, 0] * t1[:, 1]; det = np.where(np.abs(det) < 1e-14, 1e-14, det)[:, None]
    across, up = (e1 * t2[:, 1:] - e2 * t1[:, 1:]) / det, (e2 * t1[:, :1] - e1 * t2[:, :1]) / det
    across, up = (v / np.maximum(np.linalg.norm(v, axis=1, keepdims=True), 1e-9) for v in (across, up))
    high = locks(at, lies, o.lock); a, b = (lies * across[i]).sum(1), (lies * up[i]).sum(1)
    coat = np.zeros((n, n, 4), np.float32); coat[..., :2] = .5
    coat[on] = np.stack([a * .5 + .5, b * .5 + .5, long, high], 1)
    lift = np.where(on, coat[..., 3] * coat[..., 2], 0); gx, gy = np.gradient(lift, axis=1), -np.gradient(lift, axis=0)
    inside = far == 0; gx, gy = np.where(inside, gx, 0) * .8, np.where(inside, gy, 0) * .8
    form = np.zeros((n, n, 4), np.float32); form[..., 0], form[..., 1], form[..., 2] = np.clip(.5 - gx, .2, .8), np.clip(.5 - gy, .2, .8), 1; form[on, 3] = bare
    for called, c in (("coat", coat), ("form", form)): Image.fromarray((np.clip(c, 0, 1) * 255 + .5).astype(np.uint8), "RGBA").save(f"{o.out}_{called}.png")
    print("FUR", o.out, f"{inside.mean():.0%} of the picture, long", long.min().round(2), long.max().round(2), "bare", (bare > .5).mean().round(4))


main()
