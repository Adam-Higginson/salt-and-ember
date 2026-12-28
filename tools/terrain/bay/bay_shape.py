"""Shapes the woodland bay's ground from the approved painting (#1154).

    py tools/terrain/bay/bay_shape.py <base.raw> <out folder> [--picture <concept.png>]

Everything is written the way the painting is read: r metres to the right of the painter and d
metres in front of them. The painter stands at PAINTER, looking along AHEAD. <base.raw> is the
island's own heights (32 bit floats, SIZE x SIZE, from X0, Z0, a step apart). Writes heights and
ground textures as raw files for lay_bay.gd, and a preview seen from where the painter stood.
"""
import argparse
import numpy as np
from scipy.interpolate import RBFInterpolator
from scipy.ndimage import gaussian_filter

X0, Z0, STEP, SIZE = -124.0, 20.0, 0.5, 264
PAINTER = np.array([-84.0, 60.0])
AHEAD = np.array([0.7, 0.714]) / np.hypot(0.7, 0.714)
RIGHT = np.array([-AHEAD[1], AHEAD[0]])
EYE, FOCAL, HORIZON = 4.2, 1330.0, 430.0
# The texture slots of data/terrain/home_island/assets.tres. 255: whatever the slope says.
GRASS, ROCK, WET_ROCK, EARTH, STREAM_BED, SAND, AUTO = 0, 1, 2, 5, 6, 8, 255

# The waterline, land on the left, from beside the painter round the headland and behind it.
SHORE = [(-5, -22), (-3, -12), (-1.0, -4), (-0.2, 3), (-0.4, 8.0), (-1.0, 9.6), (-2.0, 10.6),
         (-3.0, 11.7), (-3.7, 13), (-4.2, 15), (-4.0, 17), (-3.3, 19), (-2.7, 21.5), (-1.7, 24),
         (0.6, 27), (4.8, 30.4), (11, 32.9), (13.6, 36.2),
         (17.6, 39), (23.4, 42.2), (26.6, 46), (28.5, 53), (30, 61), (28.5, 70), (23, 79), (14, 86),
         (4, 92), (-10, 96), (-60, 96), (-60, -22)]
# The grass and sand between the sea and the cliffs: right, ahead, height.
GROUND = [
    (-2.4, 21, .2), (-3.6, 16, .2), (-3.6, 13, .2), (-2.6, 9, .2), (-1.8, 3, .2), (-3, -6, .2),
    (0, 28.6, .28), (5, 32, .3), (11, 34.6, .4), (-4, 25.5, .8), (0, 31.5, .85), (5, 34.6, .9),
    (-8, 15, 1.9), (-9.2, 17, 2.9), (-9.7, 20.3, 3.3), (-11.8, 20.8, 2.6),
    (-12, 25.6, 2.5), (-5.2, 20, .55), (-6.4, 16, .55), (-6, 11, .6), (-5, 5, .7), (-6, -4, .9), (-2, 33.4, 1.3),
    (3, 36, 1.45), (-6, 27, 1.55), (9, 37, 1.3), (-10.1, 27, 2.2), (-9.4, 32, 2.9),
    (-10.8, 39, 6.5), (-9.1, 41.5, 7.6), (-8.2, 23.2, 1.7), (-10.4, 18, 3.2), (-13, 24, 2.6),
    (-12.8, 27.5, 2.8), (-14, 19, 2.8), (-16.5, 28, 3.2), (-20, 22, 3.6), (-18, 12, 3.4),
    (-11, 8, 1.9), (-10, 1, 1.8), (-20, 0, 3.8), (-24, 34, 8), (-13.6, 34, 6.3), (-15, 41, 8.6),
    (-6.6, 36, 3.8), (-6.6, 39.6, 5.8), (-7, 32, 2.6), (-9, 45.5, 8.5), (0.3, 42, 7.6),
    (0.5, 45, 8.3), (3.2, 41, 5.2), (5, 38.6, 2.7), (3.5, 44.5, 7.8), (6.6, 41.5, 4.6),
    (-13, 49, 11), (-5, 49, 10), (2, 50, 10), (-4, 54, 13), (4, 56, 13), (7, 51, 9.8),
    (8, 55.5, 11.7), (12, 58.5, 13.3), (18.5, 60, 14.5), (22, 57, 13.8), (16, 53, 12.6),
    (24, 65, 14.3), (14, 66, 16), (9, 62, 15), (18, 73, 14), (9, 45, 7.4), (10, 48, 7.8),
    # The wood goes on climbing behind the bridge until it meets the shrine wood.
    (-15, 58, 21.5), (-11, 55, 17.5), (-9, 58, 19.5), (-5, 58, 17.6), (0, 57, 15.2), (-10, 66, 22.6),
    (-4, 66, 20.8), (1, 65, 19.2), (6, 64, 16.6), (0, 72, 19.5), (8, 72, 17), (-8, 74, 21)]
# Where the turf breaks off: the high headland, then the shelf under it.
HIGH = [(8.5, 50.5), (11.5, 51.2), (15, 50.6), (18.2, 52), (20.8, 54.8), (22.6, 60), (23.4, 66),
        (21.5, 74), (15, 80), (-40, 90), (-40, -30), (-4, -30), (-3, 38), (4, 44), (7, 48)]
SHELF = [(7.6, 42.4), (11, 41.2), (14.6, 41.6), (17, 43.2), (19.6, 47.5), (22.2, 53.5), (24.6, 62),
         (24, 71), (20, 78), (12, 84), (-40, 92), (-40, -30), (-4, -30), (-3, 34), (3, 37.5)]
SHELF_HEIGHT, FOOT_HEIGHT = 5.7, 1.0
# The brook, spring to sea: right, ahead, bed height. Each short drop is one fall.
BROOK = [(-6.4, 50, 8.0), (-5.6, 47.6, 7.3), (-4.6, 44.5, 6.5),
         (-4.2, 41.0, 6.2), (-3.8, 40.2, 5.0), (-3.0, 38.7, 4.85), (-2.6, 37.9, 3.7),
         (-1.5, 36.9, 3.55), (-1.0, 36.1, 2.5), (-0.2, 35.2, 2.35), (0.1, 34.4, 1.35),
         (0.3, 33.2, 0.36),
         # Over the sand it lies in a shallow channel, which the sea comes up to meet.
         (0.7, 32, 0.22), (0.7, 30.8, 0.12), (0.3, 29.6, 0.04), (0.4, 28.4, -0.06),
         (0.9, 27.2, -0.24), (1.2, 25.6, -0.48), (1.4, 24, -0.75)]
# What feet follow: the beach to the bridge, the bridge to the hut, the hut to the wood.
PATHS = {
    "beach": [(-5.6, 19.6, 0.75), (-7.8, 22.9, 1.3), (-8.5, 25, 1.9), (-9.2, 28, 2.3), (-9.0, 31.5, 2.8),
              (-9.6, 33.5, 3.7), (-11.1, 36, 5.0), (-12.1, 38.5, 6.4), (-12.1, 40.6, 7.25),
              (-10.8, 41.9, 7.5),
              (-8.9, 42.0, 7.65)],
    "headland": [(-0.6, 42.0, 7.65), (3.1, 45.2, 7.9), (6.6, 50.2, 9.6), (8.6, 53.6, 11.6),
                 (12.2, 54.2, 13.0), (15.2, 54.8, 14.0), (17.2, 55.8, 14.4)],
    "wood": [(8.6, 53.6, 11.6), (5.4, 58.6, 14.8), (0.4, 61.4, 17.8), (-6, 62, 20.6), (-12.6, 60.9, 22.5),
             (-18, 59.6, 23.6), (-22.4, 54, 22.4), (-24, 48.4, 22.2), (-22.6, 43, 21.5)],
}


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def along(line, r, d):
    """How far each spot is from the line, and the line's height there."""
    best, height = np.full(r.shape, 1e9), np.zeros(r.shape)
    for a, b in zip(line, line[1:]):
        span = np.array(b[:2], float) - a[:2]
        t = np.clip(((r - a[0]) * span[0] + (d - a[1]) * span[1]) / (span @ span), 0, 1)
        gap = np.hypot(r - a[0] - t * span[0], d - a[1] - t * span[1])
        near = gap < best
        best = np.where(near, gap, best)
        if len(a) > 2:
            height = np.where(near, a[2] + (b[2] - a[2]) * t, height)
    return best, height


def inside(shape, r, d):
    """Metres inside a closed outline (negative outside it)."""
    closed = shape + shape[:1]
    gap, _ = along(closed, r, d)
    within = np.zeros(r.shape, bool)
    for (ax, ay), (bx, by) in zip(closed, closed[1:]):
        cross = (ay > d) != (by > d)
        within ^= cross & (r < (bx - ax) * (d - ay) / ((by - ay) or 1e-9) + ax)
    return np.where(within, gap, -gap)


def shape(base):
    x, z = np.meshgrid(X0 + np.arange(SIZE) * STEP, Z0 + np.arange(SIZE) * STEP)
    dx, dz = x - PAINTER[0], z - PAINTER[1]
    r, d = dx * RIGHT[0] + dz * RIGHT[1], dx * AHEAD[0] + dz * AHEAD[1]
    ripple = 0.5 * np.sin(r * 0.9 + 1.3 * np.sin(d * 0.6)) + 0.5 * np.sin(d * 1.1 + r * 0.37)
    shore = inside(SHORE, r, d) + 0.25 * ripple * smooth(3, 9, np.abs(d - 18) - 12)

    known = np.array(GROUND, float)
    turf = RBFInterpolator(known[:, :2], known[:, 2], kernel="linear", smoothing=0.15)(
        np.stack([r.ravel(), d.ravel()], 1)).reshape(r.shape)
    turf = gaussian_filter(turf, 1.6)

    jag = 0.55 * np.sin(r * 2.1 + d) + 0.4 * np.sin(d * 2.7 - r * 0.8)
    off_high = -inside(HIGH, r, d) + jag * 0.5
    # The headland's own rock stands here: the ground keeps well inside it.
    off_shelf = -inside(SHELF, r, d) + jag * 0.5 + 4.5 * smooth(7.5, 11, r) * (1 - smooth(47, 51, d))
    off_high = off_high + 1.6 * smooth(8, 12, r) * (1 - smooth(48, 52, d))
    under = np.minimum(turf, SHELF_HEIGHT + 0.12 * ripple)
    foot = np.minimum(turf, FOOT_HEIGHT * smooth(-1, 5, shore) + 0.2)
    land = turf + (under - turf) * smooth(0.0, np.where(r < 9, 3.4, 1.7), off_high)
    land = land + (foot - land) * smooth(0.0, 1.5, off_shelf)
    # The sand meets the water at a fixed slope however the turf above it runs.
    land = np.minimum(land, 0.02 + 0.085 * np.maximum(shore, 0) + 60 * smooth(5, 11, shore)
                      + 60 * smooth(0, 3, r - 12))
    # Behind the cove by the jetty the bank rolls down to the sand.
    roll = smooth(5, 7.5, -r) * (1 - smooth(18, 23, d))
    # All but the painter's flower bank, which stands up beside the giant oak.
    roll *= 1 - 0.85 * smooth(5.4, 11.8, -r) * smooth(9.5, 20, d)
    easy = 0.02 + 0.085 * np.maximum(shore, 0) + 3.2 * smooth(3.5, 14, shore) + 60 * smooth(14, 22, shore)
    land = land + (np.minimum(land, easy) - land) * roll
    # The flower bank is a round turfed one, not a cut face.
    soft = gaussian_filter(land, 3.6)
    land = land + (soft - land) * smooth(6.2, 7.6, -r) * smooth(9, 12, d) * (1 - smooth(25, 28, d)) * smooth(2.0, 4.5, shore)
    out = np.maximum(-shore, 0)
    bed = -0.15 * out - 0.75 * smooth(2.5, 9, out) - 0.3 * smooth(8, 15, out) - 3.2 * smooth(15, 28, out)
    bed -= 0.9 * smooth(0, 3, out) * smooth(13, 17, r)
    ground = np.where(shore > 0, land, bed)

    # The hill behind keeps the island's own shape. The shallows run out into the reef's sea.
    keep = smooth(68, 80, d) * (1 - smooth(1, 9, r - 0.5 * (d - 60)))
    keep = np.maximum(keep, smooth(57, 64, d) * smooth(9, 14, -r))
    keep = np.maximum(keep, smooth(17, 25, -r + 0.12 * (d - 30)))
    keep = np.maximum(keep, smooth(8, 20, -d))
    keep = np.maximum(keep, smooth(24, 34, out))
    ground = ground + (base - ground) * keep
    touched = keep < 0.995

    where = np.full(r.shape, AUTO)
    on_path = np.full(r.shape, 1e9)
    # Where two paths meet, each has its say by how near it is, or one leaves a bank across the other.
    level, said = np.zeros(r.shape), np.zeros(r.shape)
    for line in PATHS.values():
        gap, height = along(line, r, d)
        say = 1 / (gap + 0.3) ** 3
        level, said = level + height * say, said + say
        on_path = np.minimum(on_path, gap)
    ground = ground + (level / said - ground) * (1 - smooth(0.95, 3.0, on_path))
    touched |= on_path < 3
    gap, height = along(BROOK, r, d)
    wide = 1.0 + 0.35 * np.sin(d * 1.7)
    dug = 1 - smooth(wide * 0.75, wide * 0.75 + 1.7, gap)
    ground = np.where(height < ground, ground + (height - ground) * dug, ground)
    ground = np.where((gap < wide * 0.8) & (d > 33), np.minimum(ground, height), ground)

    sandy = (ground < 1.42 + 0.22 * ripple) & (shore < 9.5 + ripple) & (d < 37.5) & (r < 11)
    # Turf comes down between the path and the beach, and along the painter's left.
    sandy &= ~((d > 25 + 0.6 * ripple) & (r < -3.4 + 0.5 * ripple - 0.25 * (32 - d)))
    sandy &= ~((r < -7.0 - 0.45 * np.maximum(16 - d, 0) + 0.4 * ripple) & (d > 9.5) & (ground > 0.75))
    sandy &= ~((r < -7.4) & (d > 13.5 + 0.5 * ripple))
    where = np.where(sandy | (shore <= 0), SAND, where)
    where = np.where((off_high > 0.1) & (off_high < 1.7) & (shore > 0) & (r > 10), ROCK, where)
    where = np.where((off_shelf > 0.0) & (shore > 0) & (r > 7.5), ROCK, where)
    where = np.where((r >= 11) & (shore > 0) & (ground < 1.6) & (d < 60), ROCK, where)
    where = np.where((off_high <= 0.1) & (d > 44) & (r > 6), GRASS, where)
    where = np.where((on_path < 0.95 + 0.12 * ripple) & (ground > 0.9), np.where(d < 58, SAND, EARTH), where)
    # The stair's stones are broader than a path, and no turf grows up through them.
    where = np.where((on_path < 1.4) & (d > 31) & (d < 44) & (r < -7.6), SAND, where)
    where = np.where((gap < wide * 0.95) & (d > 33), STREAM_BED, where)
    where = np.where((where == AUTO) & (d < 78) & (r > -27) & (r < 14), GRASS, where)
    where = np.where(touched, where, -1)
    return ground, where, touched


def picture(ground, where, path, concept):
    """The bare ground from where the painter stood, over the painting."""
    from PIL import Image
    w, h = 768, 512
    px, py = np.meshgrid((np.arange(w) + .5) * 2 - 768, (np.arange(h) + .5) * 2 - HORIZON)
    hit = np.zeros((h, w)); done = np.zeros((h, w), bool); colour = np.zeros((h, w, 3))
    colour[:] = (250, 180, 140)
    paint = {GRASS: (120, 150, 60), ROCK: (130, 110, 100), EARTH: (190, 130, 80), SAND: (230, 180, 120),
             STREAM_BED: (90, 140, 170), AUTO: (90, 120, 60), -1: (70, 90, 70), WET_ROCK: (80, 70, 80)}
    gy, gx = np.gradient(ground, STEP)
    light = np.clip(0.75 + 0.35 * (-gx * -.5 - gy * .5) / np.sqrt(1 + gx ** 2 + gy ** 2), .35, 1.2)
    for depth in np.concatenate([np.arange(3, 60, .12), np.arange(60, 95, .3)]):
        rr = px / FOCAL * depth
        yy = EYE - py / FOCAL * depth
        x = PAINTER[0] + AHEAD[0] * depth + RIGHT[0] * rr
        z = PAINTER[1] + AHEAD[1] * depth + RIGHT[1] * rr
        i = np.clip(((x - X0) / STEP).round().astype(int), 0, SIZE - 1)
        j = np.clip(((z - Z0) / STEP).round().astype(int), 0, SIZE - 1)
        g = ground[j, i]
        new = ~done & (yy <= np.maximum(g, 0))
        for slot, rgb in paint.items():
            pick = new & (where[j, i] == slot)
            colour[pick] = np.array(rgb) * light[j, i][pick][:, None]
        wet = new & (g < 0)
        colour[wet] = colour[wet] * .35 + np.array((40, 140, 140)) * .65
        done |= new
    mine = Image.fromarray(np.clip(colour, 0, 255).astype("uint8"))
    theirs = Image.open(concept).convert("RGB").resize((w, h))
    sheet = Image.new("RGB", (w * 2, h * 2))
    sheet.paste(mine, (0, 0)); sheet.paste(theirs, (w, 0))
    sheet.paste(Image.blend(mine, theirs, .5), (0, h))
    top = np.clip((ground + 6) / 30, 0, 1)
    plan = Image.fromarray((np.stack([top, top * .9 + .1 * (ground > 0), 1 - top], 2) * 255).astype("uint8"))
    sheet.paste(plan.resize((h, h)), (w, h))
    sheet.save(path)


def main():
    ask = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawTextHelpFormatter)
    ask.add_argument("base"); ask.add_argument("out"); ask.add_argument("--picture")
    said = ask.parse_args()
    base = np.fromfile(said.base, "<f4").reshape(SIZE, SIZE)
    ground, where, touched = shape(base)
    ground.astype("<f4").tofile(said.out + "/bay_ground.raw")
    where.astype("<f4").tofile(said.out + "/bay_paint.raw")
    if said.picture:
        picture(ground, where, said.out + "/bay_shape.png", said.picture)
    print("heights %.1f to %.1f, %d spots changed" % (ground.min(), ground.max(), touched.sum()))


if __name__ == "__main__":
    main()
