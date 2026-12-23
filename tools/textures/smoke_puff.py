"""Paints the four soft puffs heather smoke is made of (#907), two by two on one sheet:
overlapping brush dabs with a warm lit top and a cooler belly, so a cloud of them looks
painted. Run it again with:

    py tools/textures/smoke_puff.py assets/placeholder/vfx/smoke_puff.png
"""
import math
import random
import sys

from PIL import Image, ImageFilter

SIZE = 256
LIT, BELLY = (255, 246, 232), (186, 164, 204)


def puff(rng):
    dabs = [(rng.uniform(-.1, .1), rng.uniform(-.05, .1), rng.uniform(.42, .5))]
    for _ in range(rng.randint(9, 13)):
        a, far = rng.uniform(0, math.tau), rng.uniform(.18, .5)
        r = rng.uniform(.14, .34)
        dabs.append((math.cos(a) * far, math.sin(a) * far * .8, min(r, .86 - far)))
    slant = rng.uniform(-6, 6)
    image = Image.new("RGBA", (SIZE, SIZE))
    pixels = image.load()
    for y in range(SIZE):
        for x in range(SIZE):
            u, v = (x + .5) / SIZE * 2 - 1, (y + .5) / SIZE * 2 - 1
            clear, tone, weight = 1.0, 0.0, 0.0
            for dx, dy, r in dabs:
                d = math.hypot(u - dx, v - dy) / r
                if d < 1.2:
                    k = min(1, max(0, (1.2 - d) / .75))
                    k = k * k * (3 - 2 * k)
                    clear *= 1 - k * .7
                    tone += k * (.5 - .55 * (v - dy) / r)
                    weight += k
            lit = tone / weight if weight else .5
            # Bristles.
            lit += .07 * math.sin(u * 15 + v * slant + 2 * math.sin(v * 6 + u * 3)) - .3 * v
            lit = min(1, max(0, lit))
            edge = min(1, max(0, (.97 - math.hypot(u, v)) / .15))
            pixels[x, y] = tuple(int(b + (a - b) * lit) for a, b in zip(LIT, BELLY)) + (int(245 * (1 - clear) * edge),)
    return image.filter(ImageFilter.GaussianBlur(2))


def main(out):
    rng = random.Random(907)
    sheet = Image.new("RGBA", (SIZE * 2, SIZE * 2), BELLY + (0,))
    for i in range(4):
        sheet.paste(puff(rng), (i % 2 * SIZE, i // 2 * SIZE))
    sheet.save(out)


main(sys.argv[1])
