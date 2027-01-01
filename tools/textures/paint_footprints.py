"""Paints the prints left in sand (#1210): a height for each kind of foot, turned into the two
pictures a Decal wants. Run again after changing a shape:

    py tools/textures/paint_footprints.py

Each picture's top is the way the foot points. NAME_normal.png is the relief, NAME_press.png the
shade (its alpha is how much of the sand it covers).
"""
import os

import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "../../assets/placeholder/footprints")
SIZE = 128
FINE = 4
N = SIZE * FINE
V, U = np.mgrid[0:N, 0:N]
X = (U + 0.5) / N * 2 - 1
Y = 1 - (V + 0.5) / N * 2


def oval(x, y, w, h, turn=0.0):
    """Roughly the distance outside an oval, in half-pictures: below 0 is inside."""
    c, s = np.cos(np.radians(turn)), np.sin(np.radians(turn))
    a, b = X - x, Y - y
    a, b = a * c + b * s, -a * s + b * c
    return (np.hypot(a / w, b / h) - 1) * min(w, h)


def join(*parts, soft=0.05):
    """Shapes run together, the softer the rounder."""
    return -soft * np.log(sum(np.exp(-np.clip(p, -2, 2) / soft) for p in parts))


def line(x0, y0, x1, y1, wide):
    dx, dy = x1 - x0, y1 - y0
    t = np.clip(((X - x0) * dx + (Y - y0) * dy) / (dx * dx + dy * dy), 0, 1)
    return np.hypot(X - x0 - t * dx, Y - y0 - t * dy) - wide


def sole():
    """A left shoe: the toe leans in to the right, the waist is narrow."""
    return join(oval(0.03, 0.34, 0.37, 0.45, -6), oval(-0.03, -0.5, 0.29, 0.29),
                line(-0.06, -0.3, -0.04, 0.1, 0.2), soft=0.06)


def paw():
    toes = [oval(x, y, 0.13, 0.19, t) for x, y, t in
            ((-0.47, 0.2, 18), (-0.17, 0.5, 6), (0.17, 0.5, -6), (0.47, 0.2, -18))]
    return np.minimum.reduce([join(oval(0, -0.28, 0.36, 0.27), oval(0, -0.1, 0.2, 0.2))] + toes)


def bounds():
    """One bound of a rabbit or squirrel: long hind feet ahead, small forefeet behind."""
    return np.minimum.reduce([oval(-0.42, 0.4, 0.13, 0.33, -6), oval(0.42, 0.4, 0.13, 0.33, 6),
                              oval(-0.15, -0.45, 0.1, 0.14), oval(0.15, -0.62, 0.1, 0.14)])


def pricks():
    """One step of a crab: three toes a side."""
    return np.minimum.reduce([line(s * x, y, s * (x + 0.12), y + 0.07 * up, 0.042)
                              for s in (-1, 1) for x, y, up in
                              ((0.5, 0.5, 1), (0.66, 0.02, 0), (0.5, -0.46, -1))])


def web():
    toes = [line(0, -0.55, x, y, 0.06) for x, y in ((-0.52, 0.42), (0, 0.66), (0.52, 0.42))]
    skin = np.maximum.reduce([np.abs(X) * 0.86 - (Y + 0.55) * 0.47, Y - 0.38 + 0.25 * np.abs(X),
                              -0.55 - Y]) + 0.03
    return np.minimum(np.minimum.reduce(toes), skin + 0.035)


def stump():
    return join(oval(0, 0, 0.52, 0.48), *[line(0, 0, 0.72 * np.cos(a), 0.72 * np.sin(a), 0.1)
                for a in np.radians((20, 75, 130, 200, 265, 325))], soft=0.07)


def boot():
    """A great blunt boot, near enough round."""
    return join(oval(0, 0.1, 0.62, 0.56), oval(0, -0.3, 0.5, 0.4), soft=0.08)


def scrape():
    """A heel dragged to a stop, the sand pushed up at the far end."""
    return join(oval(0, 0.3, 0.27, 0.4), oval(0, -0.3, 0.2, 0.6), soft=0.08)


def grain(seed, cells):
    rng = np.random.default_rng(seed)
    small = Image.fromarray((rng.random((cells, cells)) * 255).astype(np.uint8))
    return np.asarray(small.resize((N, N), Image.BICUBIC), dtype=float) / 255 - 0.5


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def paint(name, shape, deep=0.1, seed=1):
    shape = shape + grain(seed, 18) * 0.05 + grain(seed + 9, 48) * 0.025
    wall = min(0.1, deep)
    pressed = smooth(wall * 0.5, -wall, shape)
    rim = np.exp(-((shape - wall * 0.95) / (wall * 0.62)) ** 2)
    height = -pressed + 0.42 * rim + grain(seed + 3, 40) * 0.1 * pressed
    edge = 1 - smooth(0.82, 0.98, np.maximum(np.abs(X), np.abs(Y)))
    height *= edge
    step = 2.0 / N
    down, across = np.gradient(height, step)
    nx, ny = -across * deep, down * deep
    nz = 1 / np.sqrt(nx ** 2 + ny ** 2 + 1)
    normal = np.dstack([nx * nz, ny * nz, nz]) * 0.5 + 0.5
    cover = np.clip(pressed + 0.5 * rim, 0, 1) * edge
    # Darkest in under the wall, where no sky gets in; the pushed-up rim keeps the full colour.
    under = np.exp(-((shape + wall * 0.7) / (wall * 1.1)) ** 2)
    tone = 1 - pressed * (0.42 + 0.3 * under)
    press = np.dstack([tone, tone, tone, np.clip(pressed + 0.6 * rim, 0, 1) * edge])
    relief = np.dstack([normal, cover])
    for kind, picture in (("normal", relief), ("press", press)):
        image = Image.fromarray((np.clip(picture, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA")
        image.resize((SIZE, SIZE), Image.LANCZOS).save(os.path.join(OUT, f"{name}_{kind}.png"))


if __name__ == "__main__":
    paint("sole", sole(), 0.16, 1)
    paint("paw", paw(), 0.075, 2)
    paint("bounds", bounds(), 0.06, 3)
    paint("pricks", pricks(), 0.04, 4)
    paint("web", web(), 0.05, 5)
    paint("stump", stump(), 0.16, 6)
    paint("scrape", scrape(), 0.16, 7)
    paint("boot", boot(), 0.16, 8)
