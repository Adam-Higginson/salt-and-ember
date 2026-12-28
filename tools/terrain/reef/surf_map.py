"""When each wave gets to each spot of the Living Reef's coast (#1143), for ReefSurf.

  py tools/terrain/reef/surf_map.py REEF.f32.bed SURF.f32 [PICTURE.png]

REEF.f32.bed is what reef_shape.py writes. A straight line of swell sets out from the open sea
and is followed in, slower where the water is shallower, so it bends round to face the beaches
by itself. Written a metre apart, four numbers a spot: seconds until it gets there; seconds
until it reaches the waterline nearest there; how open the spot is to the sea, 0 to 1; and
which way the wave is going (its x; its z is always towards the island).
lay_reef.gd -- surf SURF.f32 puts it in the game.
"""
import heapq
import sys
import numpy as np

WIDE, LONG = 256, 384
FROM = -128.0
# The way the swell comes in, x and z, and the row it sets out from.
HEADING = np.array([0.22, 0.975])
START_Z = -75.0
SLOWEST, FASTEST = 1.6, 4.4


def pace(depth):
    """Metres a second over [depth] of water: slower than real, as a painted sea is."""
    return np.clip(1.5 + 1.8 * np.sqrt(np.maximum(depth, 0.0)), SLOWEST, FASTEST)


def march(slow, known):
    """First arrival everywhere, from the spots in [known] (cell -> seconds)."""
    got = np.full(slow.shape, np.inf)
    done = np.zeros(slow.shape, bool)
    queue = []
    for cell, when in known.items():
        got[cell] = when
        heapq.heappush(queue, (when, cell))
    while queue:
        when, (z, x) = heapq.heappop(queue)
        if done[z, x]:
            continue
        done[z, x] = True
        for dz, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nz, nx = z + dz, x + dx
            if not (0 <= nz < slow.shape[0] and 0 <= nx < slow.shape[1]) or done[nz, nx]:
                continue
            a = min(got[nz - 1, nx] if nz else np.inf, got[nz + 1, nx] if nz + 1 < slow.shape[0] else np.inf)
            b = min(got[nz, nx - 1] if nx else np.inf, got[nz, nx + 1] if nx + 1 < slow.shape[1] else np.inf)
            s = slow[nz, nx]
            if abs(a - b) >= s:
                t = min(a, b) + s
            else:
                t = 0.5 * (a + b + np.sqrt(2.0 * s * s - (a - b) ** 2))
            if t < got[nz, nx]:
                got[nz, nx] = t
                heapq.heappush(queue, (t, (nz, nx)))
    return got


def soften(field, times):
    for _ in range(times):
        p = np.pad(field, 1, mode="edge")
        field = (p[1:-1, 1:-1] * 4 + p[:-2, 1:-1] + p[2:, 1:-1] + p[1:-1, :-2] + p[1:-1, 2:]) / 8.0
    return field


def nearest_shore(when, wet):
    """The arrival at the waterline nearest each spot."""
    p = np.pad(wet, 1, mode="edge")
    line = wet & ~(p[:-2, 1:-1] & p[2:, 1:-1] & p[1:-1, :-2] & p[1:-1, 2:])
    zs, xs = np.nonzero(line)
    out = when.copy()
    gz, gx = np.mgrid[0:LONG, 0:WIDE]
    best = np.full(when.shape, np.inf)
    for z, x in zip(zs, xs):
        far = (gz - z) ** 2 + (gx - x) ** 2
        near = far < best
        best[near] = far[near]
        out[near] = when[z, x]
    return out, np.sqrt(best)


def main():
    bed = np.fromfile(sys.argv[1], np.float32).reshape(LONG, WIDE, 2)[..., 0]
    speed = pace(soften(-bed, 2))
    first = int(START_Z - FROM)
    known = {(first, x): (x + FROM + 64.0) * HEADING[0] / FASTEST + 20.0 for x in range(WIDE)}
    slow = 1.0 / speed
    when = march(slow, known)
    # Behind the start line it is the same straight swell, sooner.
    for z in range(first):
        when[z] = when[first] - (first - z) * HEADING[1] / FASTEST
    when = soften(when, 3)
    gz, gx = np.gradient(when)
    along = np.hypot(gz, gx) + 1e-6
    way_x = gx / along
    way_z = gz / along
    # Open to the sea: how clear a run the swell has from the north, over three headings.
    clear = np.zeros(bed.shape)
    for lean in (-0.35, -0.05, 0.25, 0.55):
        run = np.ones(bed.shape)
        for z in range(1, LONG):
            back = np.arange(WIDE) - lean
            low = np.clip(np.floor(back).astype(int), 0, WIDE - 2)
            part = np.clip(back - low, 0, 1)
            before = run[z - 1, low] * (1 - part) + run[z - 1, low + 1] * part
            run[z] = before * np.where(bed[z] > 0.6, 0.5, 1.0)
        clear += run / 4.0
    open_to = soften(np.clip(clear, 0, 1) * np.clip(way_z * 1.6, 0, 1), 6)
    shore, _ = nearest_shore(when, bed < 0.0)
    shore = soften(shore, 4)
    out = np.stack([when, shore, open_to, way_x], -1).astype(np.float32)
    out.tofile(sys.argv[2])
    print("SURF: %.0f to %.0f s, open %.2f at most" % (when.min(), when[bed < 0].max(), open_to.max()))
    if len(sys.argv) > 3:
        picture(bed, out, sys.argv[3])


def picture(bed, out, path):
    from PIL import Image
    lines = np.abs(((out[..., 0] / 6.5) % 1.0) - 0.5) < 0.06
    base = np.where(bed > 0, 120, 30 + 90 * np.exp(bed / 6.0))
    im = np.stack([base, base + out[..., 2] * 60, base + 60], -1)
    im[lines & (bed < 0)] = (255, 255, 255)
    crop = im[60:240, 30:220].clip(0, 255).astype(np.uint8)
    Image.fromarray(crop).resize((crop.shape[1] * 5, crop.shape[0] * 5), 0).save(path)


if __name__ == "__main__":
    main()
