"""Paints the Tideglass beside the purse's count on the HUD (assets/placeholder/hud/tideglass.png):
a drop of green glass in a brass band with a wave cut in it, like tools/art/tideglass.py's model,
in the journal icons' style: a thick dark outline and dry brush marks. Run it from the project's
root: py tools/textures/paint_tideglass.py
"""
import math
import random

from PIL import Image, ImageChops, ImageDraw, ImageFilter

BIG = 1024
SMALL = 256
OUT = "assets/placeholder/hud/tideglass.png"
INK = (22, 24, 16)
# How wide the glass is at each height, from its point (-1) to its crown (1): the model's own.
PROFILE = [(-1, 0.018), (-0.965, 0.08), (-0.70, 0.32), (-0.45, 0.52), (-0.20, 0.674), (0.02, 0.74),
           (0.24, 0.742), (0.46, 0.695), (0.67, 0.59), (0.84, 0.42), (0.96, 0.23), (1, 0.04)]
TALL = 440
BAND = (-0.17, 0.21)


def width_at(height):
    for (low, a), (high, b) in zip(PROFILE, PROFILE[1:]):
        if height <= high:
            return a + (b - a) * (height - low) / (high - low)
    return 0


def spot(x, height):
    return BIG / 2 + x * TALL, BIG / 2 - height * TALL


def drop(low=-1.0, high=1.0, grow=0, bulge=0.0):
    """The glass between two heights, as a mask."""
    steps = [low + (high - low) * i / 90 for i in range(91)]
    right = [spot(width_at(h) + bulge, h) for h in steps]
    left = [spot(-width_at(h) - bulge, h) for h in reversed(steps)]
    mask = Image.new("L", (BIG, BIG), 0)
    draw = ImageDraw.Draw(mask)
    draw.polygon(right + left, 255)
    if grow:
        for x, y in right + left:
            draw.ellipse((x - grow, y - grow, x + grow, y + grow), fill=255)
    return mask


def brushed(dark, light, seed, strokes=1500):
    """Colour laid on with a dry brush, lit from the top left like the other icons."""
    rng = random.Random(seed)
    paint = Image.new("RGB", (BIG, BIG), tuple((a + b) // 2 for a, b in zip(dark, light)))
    draw = ImageDraw.Draw(paint)
    for _ in range(strokes):
        x, y = rng.uniform(0, BIG), rng.uniform(0, BIG)
        lit = 1.05 - (0.62 * x + 0.5 * y) / BIG + rng.uniform(-0.15, 0.15)
        lit = min(1, max(0, lit))
        colour = tuple(int(a + (b - a) * lit) for a, b in zip(dark, light))
        long = rng.uniform(40, 130)
        turn = math.radians(rng.uniform(50, 80))
        draw.line((x, y, x + long * math.cos(turn), y + long * math.sin(turn)), colour,
                  rng.randint(12, 30))
    return paint.filter(ImageFilter.GaussianBlur(2.2))


def wave():
    mask = Image.new("L", (BIG, BIG), 0)
    points = []
    for i in range(121):
        x = -0.66 + 1.32 * i / 120
        points.append(spot(x, 0.02 + 0.062 * math.sin(x * 11)))
    ImageDraw.Draw(mask).line(points, 255, 30, "curve")
    return mask


def main():
    icon = Image.new("RGBA", (BIG, BIG), INK + (0,))
    icon.paste(INK + (255,), mask=ImageChops.lighter(drop(grow=46),
                                                     drop(*BAND, grow=46, bulge=0.05)))
    icon.paste(brushed((2, 74, 62), (74, 226, 148), 4), mask=drop())
    # Light through the foot of the glass, opposite the highlight.
    glow = Image.new("L", (BIG, BIG), 0)
    ImageDraw.Draw(glow).ellipse((500, 640, 690, 830), fill=190)
    glow = glow.filter(ImageFilter.GaussianBlur(46))
    icon.paste((150, 255, 190), mask=ImageChops.multiply(glow, drop()))
    icon.paste(INK, mask=drop(BAND[0] - 0.045, BAND[1] + 0.045, bulge=0.05))
    icon.paste(brushed((176, 92, 22), (255, 220, 118), 9), mask=drop(*BAND, bulge=0.05))
    icon.paste((84, 40, 12), mask=wave())
    gleam = Image.new("L", (BIG, BIG), 0)
    draw = ImageDraw.Draw(gleam)
    draw.line([spot(-0.47, 0.34), spot(-0.43, 0.52), spot(-0.31, 0.68)], 240, 62, "curve")
    draw.ellipse((*spot(-0.19, 0.83), *spot(-0.07, 0.71)), fill=240)
    icon.paste((232, 255, 240), mask=gleam.filter(ImageFilter.GaussianBlur(5)))
    icon.resize((SMALL, SMALL), Image.LANCZOS).save(OUT)


if __name__ == "__main__":
    main()
