"""Works out the shape of the seabed round the home island, for the Living Reef (#1143).

    py tools/terrain/reef/reef_shape.py GROUND.f32 OUT.f32 [MAP.png]

GROUND is the island's ground as lay_reef.gd wrote it down (one float every half metre). Nothing
at or above KEEP is ever changed: the island you can walk on is the island there was. Out from the
shore there are four places, each a feeling: the shallows (play), the reef (wonder), the lip, and
the drop (unease). The numbers that say where things are live in PLACES, which the scene uses too.
"""
import json
import os
import sys

import numpy as np
from scipy import ndimage

# The ground's grid: x from -128 to 128, z from -128 to 256, half a metre apart.
STEP, X0, Z0, NX, NZ = 0.5, -128.0, -128.0, 512, 768
KEEP = -0.45
ABYSS = -170.0
PLACES = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "places.json")))


def noise(shape, metres, seed):
    """Smooth lumps about `metres` across, from -1 to 1."""
    rng = np.random.default_rng(seed)
    cells = (int(shape[0] * STEP / metres) + 4, int(shape[1] * STEP / metres) + 4)
    big = ndimage.zoom(rng.uniform(-1, 1, cells), (shape[0] / (cells[0] - 3), shape[1] / (cells[1] - 3)),
                       order=3)
    return np.clip(big[:shape[0], :shape[1]] * 1.4, -1, 1)


def smooth(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def along(points, x, z):
    """How far each spot is from a line of (x, z, depth), and the line's depth there."""
    best = np.full(x.shape, np.inf)
    deep = np.zeros(x.shape)
    for (ax, az, ad), (bx, bz, bd) in zip(points, points[1:]):
        wx, wz = bx - ax, bz - az
        t = np.clip(((x - ax) * wx + (z - az) * wz) / (wx * wx + wz * wz), 0, 1)
        away = np.hypot(x - ax - wx * t, z - az - wz * t)
        near = away < best
        best = np.where(near, away, best)
        deep = np.where(near, ad + (bd - ad) * t, deep)
    return best, deep


def shape(ground):
    z, x = np.mgrid[0:NZ, 0:NX].astype(float)
    x, z = X0 + x * STEP, Z0 + z * STEP
    # Out from the shore, in metres. The stacks and outliers count as land only if they are big.
    land = ndimage.binary_opening(ground > KEEP, iterations=5)
    out = ndimage.distance_transform_edt(~land) * STEP
    # The shelf is wide to the north, where the jetty and the chain are, and narrow behind.
    way = np.degrees(np.arctan2(x - 2, -(z - 34)))
    north = np.exp(-(way / 62.0) ** 4)
    wide = 13 + 57 * north + 5 * noise(x.shape, 34, 3) + 2.5 * noise(x.shape, 11, 4)
    share = out / wide
    # Down from the beach, out over the reef flat, down again to the lip.
    deep_shelf = 6.0 + 9.0 * north
    shelf = -(0.45 + 2.6 * smooth(0, 0.20, share) + 3.2 * smooth(0.16, 0.42, share)
              + (deep_shelf - 5.2) * smooth(0.50, 1.0, share))
    # Spurs of rock running out to sea with sand between them, as a real reef has.
    spur = np.sin(way / 57.3 * 11 + 2.6 * noise(x.shape, 24, 5) + 0.8 * noise(x.shape, 9, 15)) * 0.5 + 0.5
    rough = smooth(0.16, 0.34, share) * (1 - smooth(0.88, 1.0, share))
    shelf += rough * (4.6 * spur ** 1.8 - 1.2) * north
    shelf += rough * (0.95 * noise(x.shape, 7, 6) + 0.28 * noise(x.shape, 2.6, 7))
    # Ripples in the sand of the shallows.
    sand = smooth(0.02, 0.08, share) * (1 - smooth(0.22, 0.40, share))
    shelf += sand * 0.045 * np.sin((z + 1.6 * noise(x.shape, 9, 8)) * 5.2 + x * 0.9)
    for place in PLACES["hollows"]:
        away = np.hypot(x - place["at"][0], z - place["at"][1])
        into = 1 - smooth(place["round"] * 0.45, place["round"], away)
        shelf = shelf * (1 - into) + np.minimum(shelf, place["depth"] + 0.25 * noise(x.shape, 4, 9)) * into
    for place in PLACES["mounds"]:
        away = np.hypot((x - place["at"][0]), (z - place["at"][1])) + 1.2 * noise(x.shape, 6, 10)
        up = 1 - smooth(place["round"] * 0.35, place["round"], away)
        shelf = shelf * (1 - up) + np.maximum(shelf, place["depth"]) * up
    for channel in PLACES["channels"]:
        away, deep = along(channel["line"], x + 1.6 * noise(x.shape, 10, 11), z + 1.6 * noise(x.shape, 10, 12))
        # Wide in one place and pinched in the next, or it reads as a trench someone dug.
        half = channel["wide"] * 0.5 * (1 + 0.45 * noise(x.shape, 13, 16))
        cut = 1 - smooth(half, half + channel["bank"] * (1 + 0.5 * noise(x.shape, 8, 17)), away)
        shelf = shelf * (1 - cut) + np.minimum(shelf, deep + 0.18 * noise(x.shape, 5, 13)) * cut
    # The drop. A wall with ledges in it, never a smooth slope.
    past = out - wide
    ledge = 2.2 * noise(x.shape, 8, 14)
    wall = np.interp(past + ledge, [-1.5, 0.5, 2.0, 4.5, 6.0, 9.0, 11.0, 17.0, 26.0],
                     [0, -4, -17, -22, -44, -52, -90, -112, -150])
    shelf = np.maximum(shelf + wall, ABYSS)
    # A slot in the reef with a room at the end of it, dug after the drop so that nothing fills it in.
    for slot in PLACES["cuts"]:
        wx, wz = x + 0.7 * noise(x.shape, 7, 18), z + 0.7 * noise(x.shape, 7, 19)
        away, deep = along(slot["line"], wx, wz)
        half = slot["wide"] * 0.5
        cut = 1 - smooth(half, half + slot["bank"], away)
        room = slot["room"]
        # How far outside the room's rounded box, in metres.
        side = [np.maximum(np.abs(v - m) - (h - 4), 0) for v, m, h in zip((wx, wz), room["at"], room["half"])]
        inside = 1 - smooth(4, 4 + slot["bank"], np.hypot(*side))
        floor = np.where(inside > 0, np.minimum(deep, room["depth"]), deep) + 0.22 * noise(x.shape, 5, 20)
        cut = np.maximum(cut, inside)
        shelf = shelf * (1 - cut) + np.minimum(shelf, floor) * cut
    # Meet the ground there was: never lower than it near the shore, never touching the land.
    new = np.maximum(shelf, np.where(out < 22, ground, -999))
    free = smooth(KEEP, KEEP - 0.7, ground)
    return np.where(ground >= KEEP, ground, ground * (1 - free) + new * free), out, share


def picture(ground, new, path):
    from PIL import Image
    stops = [(-170, (6, 10, 26)), (-60, (10, 22, 52)), (-18, (24, 62, 104)), (-10, (34, 112, 140)),
             (-5, (74, 170, 172)), (-1.5, (168, 216, 190)), (-0.4, (232, 214, 170)), (1.5, (146, 160, 96)),
             (15, (110, 128, 84)), (40, (190, 180, 168))]
    levels = [s[0] for s in stops]
    rgb = np.stack([np.interp(new, levels, [s[1][i] for s in stops]) for i in range(3)], -1)
    dz, dx = np.gradient(np.maximum(new, -40))
    rgb *= np.clip(1.0 - 0.35 * (dx * 0.6 + dz * 0.6), 0.5, 1.4)[..., None]
    image = Image.fromarray(np.clip(rgb, 0, 255).astype("uint8"))
    image.crop((40, 20, 512, 540)).resize((1416, 1560), Image.LANCZOS).save(path)


def main():
    ground = np.fromfile(sys.argv[1], "<f4").reshape(NZ, NX).astype(float)
    new, out, share = shape(ground)
    new.astype("<f4").tofile(sys.argv[2])
    # A metre apart: the bed's height, and how sheltered the water over it is (waves lie down as it shoals).
    calm = 1 - smooth(0.5, 9.0, -ndimage.gaussian_filter(np.maximum(new, -14), 6))
    np.stack([new, calm], -1)[::2, ::2].astype("<f4").tofile(sys.argv[2] + ".bed")
    kept = ground >= KEEP
    assert np.array_equal(new[kept], ground[kept]), "the land changed"
    print("land points kept exactly:", int(kept.sum()), " sea bed changed:", int((abs(new - ground) > 0.01).sum()))
    if len(sys.argv) > 3:
        picture(ground, new, sys.argv[3])


if __name__ == "__main__":
    main()
