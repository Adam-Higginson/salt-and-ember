"""Makes the two seamless pictures the island's waterfalls are drawn with.

    py tools/textures/make_falling_water.py

Both tile both ways, and hold numbers rather than colours (one in each channel), so they are
imported as data. Change a recipe here and run it again; don't edit the pictures by hand.

- fall_strands.png, for water in the air. v runs down the fall. R: broad braided ropes of water.
  G: fine threads. B: slow, soft lumps, for bending and thinning the rest.
- fall_wet.png and fall_wet_shine.png, laid over the rock beside a fall: how dark the wet makes it
  (with its ragged edge in alpha), and how it shines (G is roughness).
- fall_foam.png, for water that has landed, and mist. R: lace, the thin walls between bubbles.
  G: close froth. B: soft cloud.
"""
import os

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates
from scipy.spatial import cKDTree

SIZE = 512
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))),
                   "assets", "placeholder", "textures", "water")
RNG = np.random.default_rng(860)


def level(a, low=1.0, high=99.0):
    """Stretches a picture to 0..1, leaving out its few extremes."""
    bottom, top = np.percentile(a, [low, high])
    return np.clip((a - bottom) / (top - bottom), 0.0, 1.0)


def noise(across, down, fall_off=3.2):
    """Seamless noise with about `across` by `down` lumps to the tile, and finer ones over them."""
    white = np.fft.fft2(RNG.standard_normal((SIZE, SIZE)))
    v = np.fft.fftfreq(SIZE, 1.0 / SIZE)[:, None] / down
    u = np.fft.fftfreq(SIZE, 1.0 / SIZE)[None, :] / across
    far = np.sqrt(u * u + v * v)
    shape = far ** 2 / (1.0 + far ** (2.0 + fall_off))
    return level(np.real(np.fft.ifft2(white * shape)))


def bent(a, sideways, along):
    """`a` pushed about by two pictures of offsets, in pixels, wrapping round."""
    v, u = np.mgrid[0:SIZE, 0:SIZE].astype(float)
    return map_coordinates(a, [v + along, u + sideways], order=1, mode="grid-wrap")


def bubbles(across):
    """How far each pixel is into its bubble: 0 on the wall between two, 1 in the middle.

    One bubble to each square of an `across` by `across` grid, so no two sit on each other."""
    corner = np.stack(np.meshgrid(np.arange(across), np.arange(across), indexing="ij"), -1)
    points = (corner.reshape(-1, 2) + 0.06 + 0.88 * RNG.random((across * across, 2))) / across
    v, u = np.mgrid[0:SIZE, 0:SIZE] / SIZE
    near, _ = cKDTree(points, boxsize=1.0).query(np.stack([v.ravel(), u.ravel()], 1), k=2)
    return level((near[:, 1] - near[:, 0]).reshape(SIZE, SIZE), 0.0, 99.0)


def ridges(a):
    return 1.0 - np.abs(a * 2.0 - 1.0)


def strands():
    # Ropes that lean into one another and part again: long lumps, bent by slower ones.
    push = (noise(3, 2) - 0.5) * 58.0
    ropes = bent(noise(9, 1.3, 2.6), push, 0.0)
    ropes = level(ropes * 0.72 + bent(ridges(noise(16, 1.8)), push * 1.3, 0.0) * 0.38)
    threads = bent(noise(34, 2.0, 2.6), push * 0.7, 0.0)
    threads = level(threads * 0.6 + ridges(bent(noise(22, 2.0), push, 0.0)) ** 2 * 0.5)
    return ropes, threads, noise(3, 3, 3.4)


def foam():
    push = (noise(5, 5) - 0.5) * 34.0
    other = (noise(5, 5) - 0.5) * 34.0
    # Big bubbles with smaller ones in their walls, as foam breaks up.
    # The walls run from thick to nearly nothing, so it doesn't look like cracked glass.
    patch = noise(5, 5)
    thick = 0.05 + 0.34 * noise(7, 7) ** 1.6
    wall = np.exp(-(bubbles(8) / thick) ** 1.5)
    small = np.exp(-(bubbles(20) / (thick * 1.3)) ** 1.5)
    lace = np.maximum(wall, small * np.clip(patch * 1.7 - 0.45, 0.0, 1.0))
    lace = level(gaussian_filter(bent(lace, push, other), 1.6, mode="wrap"), 0.0, 99.5)
    froth = level(0.5 * (1.0 - bubbles(30)) + 0.35 * (1.0 - bubbles(16)) + 0.55 * noise(12, 12))
    cloud = level(noise(4, 4, 2.3))
    return lace, bent(froth, push * 0.4, other * 0.4), cloud


def wet():
    v, u = np.mgrid[0:SIZE, 0:SIZE] / (SIZE - 1.0)
    runs = noise(12, 1.6)
    edge = np.minimum(1.0 - np.abs(u * 2.0 - 1.0), 0.6 * np.minimum(v * 2.0, (1.0 - v) * 2.0) + 0.02)
    there = np.clip((edge - 0.03 - runs * 0.26) / 0.26, 0.0, 1.0)
    there = there * there * (3.0 - 2.0 * there)
    ones = np.ones((SIZE, SIZE))
    dark = [ones * 0.20, ones * 0.18, ones * 0.185]
    shine = [ones, 0.30 + 0.34 * noise(20, 6), ones * 0.0]
    return dark + [there * (0.72 + 0.20 * runs)], shine


def save(name, channels):
    picture = np.stack(channels, 2)
    path = os.path.join(OUT, name)
    Image.fromarray((picture * 255.0 + 0.5).astype(np.uint8), "RGBA" if len(channels) == 4 else "RGB").save(path, optimize=True)
    print(path)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    save("fall_strands.png", strands())
    save("fall_foam.png", foam())
    dark, shine = wet()
    save("fall_wet.png", dark)
    save("fall_wet_shine.png", shine)
