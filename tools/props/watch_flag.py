"""Paints the Imperial Watch's flag: a gold lighthouse under an arch on dark blue, its fly torn.

    py tools/props/watch_flag.py assets/placeholder/watch_house/watch_flag.png

The shader (shaders/watch_flag.gdshader) cuts the torn edge by the picture's alpha.
"""
import math
import random
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter

W, H, UP = 1024, 620, 2
R = random.Random(7)


def cloud(cells, seed):
    luck = random.Random(seed)
    small = Image.new("L", cells)
    small.putdata([luck.randrange(256) for _ in range(cells[0] * cells[1])])
    return small.resize((W * UP, H * UP), Image.BICUBIC)


def paint():
    w, h = W * UP, H * UP
    cloth = Image.composite(Image.new("RGB", (w, h), "#1b4563"), Image.new("RGB", (w, h), "#0f2e4b"),
            ImageChops.blend(cloud((7, 5), 1), cloud((60, 9), 2), .45))
    weave = ImageDraw.Draw(cloth, "RGBA")
    for _ in range(900):  # brush strokes along the cloth
        x, y, long = R.uniform(0, w), R.uniform(0, h), R.uniform(60, 380)
        tone = R.choice([(60, 110, 150, 16), (8, 24, 44, 20), (110, 150, 180, 8)])
        weave.line([(x, y), (x + long, y + R.uniform(-9, 9))], fill=tone, width=R.randrange(4, 16))
    badge = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(badge)
    s = h / 620
    cx, base = 430 * s, 520 * s

    def poly(points):
        d.polygon([(cx + x * s, base - y * s) for x, y in points], fill=255)
    # Bold and simple, with plenty of blue between tower and arch: it is read from the path.
    r, mid = 226 * s, base - 190 * s
    d.arc([cx - r, mid - r, cx + r, mid + r], 180, 360, fill=255, width=round(30 * s))
    poly([(-62, 30), (62, 30), (40, 222), (-40, 222)])                 # the tower
    poly([(-60, 222), (60, 222), (60, 242), (-60, 242)])               # its gallery
    poly([(-36, 242), (36, 242), (36, 294), (-36, 294)])               # the lamp room
    poly([(-50, 294), (50, 294), (0, 338)])
    poly([(-7, 334), (7, 334), (7, 352), (-7, 352)])
    poly([(-186, -6), (-128, 16), (-74, 34), (78, 34), (138, 14), (192, -6), (96, -20), (-96, -18)])  # the rock
    dark = Image.new("L", (w, h), 0)
    k = ImageDraw.Draw(dark)
    for box in ((-11, 104, 11, 136), (-9, 168, 9, 194), (-25, 250, -6, 286), (6, 250, 25, 286)):
        k.rectangle([cx + box[0] * s, base - box[3] * s, cx + box[2] * s, base - box[1] * s], fill=255)
    k.pieslice([cx - 15 * s, base - 76 * s, cx + 15 * s, base - 46 * s], 180, 360, fill=255)
    k.rectangle([cx - 15 * s, base - 62 * s, cx + 15 * s, base - 30 * s], fill=255)
    badge = ImageChops.subtract(badge, dark).filter(ImageFilter.GaussianBlur(1.6))
    thread = cloud((90, 50), 5).point(lambda v: 205 + v // 5)
    gold = Image.composite(Image.new("RGB", (w, h), "#ffd778"), Image.new("RGB", (w, h), "#e6ac48"), cloud((30, 24), 4))
    cloth.paste(gold, (0, 0), ImageChops.multiply(badge, thread))
    d = ImageDraw.Draw(cloth, "RGBA")
    for x in (26, 40):  # the hoist's hem
        d.line([(x * s, 0), (x * s, h)], fill=(8, 22, 38, 150), width=round(3 * s))
    for y in (13, 607):
        d.line([(0, y * s), (w, y * s)], fill=(8, 22, 38, 110), width=round(3 * s))
    # The fly has been out in a good many gales.
    keep = Image.new("L", (w, h), 255)
    d = ImageDraw.Draw(keep)
    edge, y = [(w + 9, -9)], 0.0
    while y < 620:
        edge.append(((1010 - R.uniform(0, 30) - 26 * math.sin(y / 90) ** 2) * s, y * s))
        y += R.uniform(8, 26)
    d.polygon(edge + [(w + 9, h + 9)], fill=0)
    for at, deep, wide in ((96, 215, 26), (226, 96, 22), (322, 265, 30), (430, 130, 20), (540, 190, 34)):
        a, b = [], []
        for i in range(9):
            t = i / 8
            x = 1024 - deep * t
            bend = 14 * math.sin(t * 4 + at)
            a.append((x * s, (at + bend - wide * (1 - t) + R.uniform(-3, 3)) * s))
            b.append((x * s, (at + bend + wide * (1 - t) + R.uniform(-3, 3)) * s))
        d.polygon(a + b[::-1], fill=0)
    d.ellipse([870 * s, 262 * s, 896 * s, 280 * s], fill=0)
    cloth.putalpha(keep)
    return cloth.resize((W, H), Image.LANCZOS)


if __name__ == "__main__":
    paint().save(sys.argv[1], optimize=True)
