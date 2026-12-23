"""Paints the soft puff heather smoke is made of (#907): a few overlapping brush dabs with
a lit top and a cooler belly, so a cloud of them looks painted. Run it again with:

    py tools/textures/smoke_puff.py assets/placeholder/vfx/smoke_puff.png
"""
import math
import random
import sys

from PIL import Image, ImageFilter

SIZE = 256


def main(out):
    rng = random.Random(907)
    dabs = [(0, 0, .5)]
    for i in range(9):
        a = i * 2.4 + rng.uniform(-.2, .2)
        r = rng.uniform(.22, .4)
        dabs.append((math.cos(a) * r, math.sin(a) * r, rng.uniform(.2, .32)))
    image = Image.new("RGBA", (SIZE, SIZE))
    pixels = image.load()
    for y in range(SIZE):
        for x in range(SIZE):
            u, v = (x + .5) / SIZE * 2 - 1, (y + .5) / SIZE * 2 - 1
            thick, light = 0.0, 0.0
            for dx, dy, r in dabs:
                d = math.hypot(u - dx, v - dy) / r
                if d < 1.25:
                    # A crisp-ish brushed edge, not a blur.
                    k = min(1, max(0, (1.12 - d) / .45))
                    k = k * k * (3 - 2 * k)
                    thick = 1 - (1 - thick) * (1 - k * .75)
                    light = max(light, k * (.5 - .5 * (v - dy) / r))
            stroke = .04 * math.sin(u * 17 + v * 9 + 3 * math.sin(v * 5))
            tone = min(1, max(0, .74 + .3 * light + stroke))
            edge = min(1, max(0, (1 - math.hypot(u, v)) / .18))
            c = int(tone * 255)
            pixels[x, y] = (c, int(c * .985), min(255, int(c * 1.01) + 2), int(255 * thick * edge * .92))
    image.filter(ImageFilter.GaussianBlur(1.6)).save(out)


main(sys.argv[1])
