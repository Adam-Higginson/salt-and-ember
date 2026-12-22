"""Evens out the painted pictures our own props are drawn with (#834).

    py tools/props/paints.py tools/props/originals assets/placeholder/night/paint

A stroke picture is laid over a prop's own colours, so it is made seamless and
brought to an average of mid grey; a wrap is only trimmed to size.
"""
import sys

import numpy as np
from PIL import Image

SRC, OUT = sys.argv[1], sys.argv[2]


def linear(a):
    return np.where(a <= .04045, a / 12.92, ((a + .055) / 1.055) ** 2.4)


def seen(a):
    a = np.clip(a, 0, 1)
    return np.where(a <= .0031308, a * 12.92, 1.055 * a ** (1 / 2.4) - .055)


def seamless(a, share=.16):
    """Fades each edge into what would lie beyond it."""
    for axis in (0, 1):
        n = a.shape[axis]
        band = int(n * share)
        a = np.moveaxis(a, axis, 0)
        t = np.linspace(0, 1, band)[:, None, None]
        t = t * t * (3 - 2 * t)
        body = a[:n - band].copy()
        body[:band] = a[:band] * t + a[n - band:] * (1 - t)
        a = np.moveaxis(body, 0, axis)
    return a


def level(a, broad=.6):
    """Takes out the big light and dark patches, which show where a tile repeats."""
    small = Image.fromarray((seen(a) * 255).astype("uint8")).resize((5, 5), Image.BOX)
    wide = np.asarray(small.resize((a.shape[1], a.shape[0]), Image.BICUBIC)) / 255
    wide = linear(wide)
    return a / (wide / wide.mean((0, 1))) ** broad


def strokes(name, out, size, colour, contrast=1.0, box=None):
    im = Image.open(f"{SRC}/{name}.jpg").convert("RGB")
    if box:
        w, h = im.size
        im = im.crop([int(b * s) for b, s in zip(box, (w, h, w, h))])
    a = seamless(level(linear(np.asarray(im) / 255.)))
    a = a / a.mean((0, 1))
    grey = (a * (.3, .6, .1)).sum(2, keepdims=True)
    a = grey + (a - grey) * colour
    a = np.clip(a, 1e-4, None) ** contrast
    a = a / a.mean() * .5
    Image.fromarray((seen(a) * 255).astype("uint8")).resize((size, size), Image.LANCZOS) \
        .save(f"{OUT}/{out}.webp", quality=90)


strokes("stone", "stone", 1024, .8)
strokes("wood", "wood", 1024, .3)
strokes("cloth", "cloth", 1024, .7)
# The plain corner of the tin's picture: scratched, rubbed enamel.
strokes("tin", "enamel", 512, .0, 1.0, (.54, .56, .98, .96))
for wrap in ("mug", "tin"):
    Image.open(f"{SRC}/{wrap}.jpg").convert("RGB").resize((1024, 1024), Image.LANCZOS) \
        .save(f"{OUT}/{wrap}.webp", quality=92)
Image.open(f"{SRC}/cloth.jpg").convert("RGB").resize((512, 512), Image.LANCZOS).save(f"{OUT}/linen.webp", quality=88)
