"""Paints the coin beside the purse's count on the HUD (assets/placeholder/hud/coin.png):
a gold coin with a lantern struck on it, in the journal icons' style: a thick dark
outline, warm gold and dry brush marks. Run it from the project's root:
py tools/textures/paint_coin.py
"""
import math
import random

from PIL import Image, ImageChops, ImageDraw, ImageFilter

BIG = 1024
SMALL = 256
OUT = "assets/placeholder/hud/coin.png"
INK = (43, 20, 10)


def disc(radius, at=(BIG / 2, BIG / 2)):
    mask = Image.new("L", (BIG, BIG), 0)
    x, y = at
    ImageDraw.Draw(mask).ellipse((x - radius, y - radius, x + radius, y + radius), fill=255)
    return mask


def lantern(grow=0):
    mask = Image.new("L", (BIG, BIG), 0)
    draw = ImageDraw.Draw(mask)
    c = BIG / 2
    draw.arc((c - 92 - grow, 232 - grow, c + 92 + grow, 432 + grow), 180, 360, 255, 34 + 2 * grow)
    draw.rounded_rectangle((c - 104 - grow, 352 - grow, c + 104 + grow, 408 + grow), 22, 255)
    draw.polygon([(c - 84 - grow, 400), (c + 84 + grow, 400), (c + 132 + grow, 530),
                  (c + 92 + grow, 668), (c - 92 - grow, 668), (c - 132 - grow, 530)], 255)
    draw.rounded_rectangle((c - 122 - grow, 656 - grow, c + 122 + grow, 722 + grow), 24, 255)
    return mask


def flame():
    mask = Image.new("L", (BIG, BIG), 0)
    c = BIG / 2
    points = []
    for step in range(80):
        turn = step / 80 * math.tau
        up = math.cos(turn)
        wide = 58 * math.sin(turn) * (1 - 0.45 * max(up, 0))
        points.append((c + wide, 560 - (118 if up > 0 else 66) * up))
    ImageDraw.Draw(mask).polygon(points, 255)
    return mask


def brushed(dark, light, seed, strokes=1500):
    """Gold laid on with a dry brush: short curved strokes round the coin."""
    rng = random.Random(seed)
    paint = Image.new("RGB", (BIG, BIG), tuple((a + b) // 2 for a, b in zip(dark, light)))
    draw = ImageDraw.Draw(paint)
    for _ in range(strokes):
        radius = rng.uniform(20, BIG * 0.5)
        start = rng.uniform(0, 360)
        # Lit from the top left, like the other icons.
        lit = 0.5 + 0.42 * math.cos(math.radians(start - 225)) * radius / (BIG * 0.5)
        lit = min(1, max(0, lit + rng.uniform(-0.17, 0.17)))
        colour = tuple(int(a + (b - a) * lit) for a, b in zip(dark, light))
        c = BIG / 2
        draw.arc((c - radius, c - radius, c + radius, c + radius), start,
                 start + rng.uniform(9, 34), colour, rng.randint(9, 26))
    return paint.filter(ImageFilter.GaussianBlur(2.2))


def main():
    coin = Image.new("RGBA", (BIG, BIG), INK + (0,))
    coin.paste(INK + (255,), mask=disc(494))
    coin.paste(brushed((190, 104, 22), (255, 226, 120), 3), mask=disc(446))
    coin.paste((112, 54, 14), mask=disc(366))
    coin.paste(brushed((206, 122, 28), (252, 200, 84), 8), mask=disc(348))
    # The lantern: a dark cut, then raised gold, then its flame.
    coin.paste((96, 44, 12), mask=lantern(20))
    coin.paste(brushed((236, 160, 48), (255, 238, 160), 5), mask=lantern())
    coin.paste((112, 50, 12), mask=flame())
    small = flame().resize((BIG * 6 // 10,) * 2)
    inner = Image.new("L", (BIG, BIG), 0)
    inner.paste(small, ((BIG - small.width) // 2, int(585 - 0.6 * 560)))
    coin.paste((255, 244, 196), mask=inner)
    # A soft gleam on the rim.
    gleam = ImageChops.subtract(disc(428), disc(392))
    wedge = Image.new("L", (BIG, BIG), 0)
    ImageDraw.Draw(wedge).pieslice((0, 0, BIG, BIG), 200, 252, fill=235)
    coin.paste((255, 252, 226), mask=ImageChops.multiply(gleam, wedge).filter(
        ImageFilter.GaussianBlur(5)))
    coin.resize((SMALL, SMALL), Image.LANCZOS).save(OUT)


if __name__ == "__main__":
    main()
