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
    cloth = Image.composite(Image.new("RGB", (w, h), "#1f4a6b"), Image.new("RGB", (w, h), "#10304f"),
            ImageChops.blend(cloud((7, 5), 1), cloud((60, 9), 2), .45))
    weave = ImageDraw.Draw(cloth, "RGBA")
    for _ in range(900):  # brush strokes along the cloth
        x, y, long = R.uniform(0, w), R.uniform(0, h), R.uniform(60, 380)
        tone = R.choice([(60, 110, 150, 16), (8, 24, 44, 20), (110, 150, 180, 8)])
        weave.line([(x, y), (x + long, y + R.uniform(-9, 9))], fill=tone, width=R.randrange(4, 16))
    badge = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(badge)
    s = h / 620
    cx, base = 400 * s, 474 * s

    def poly(points):
        d.polygon([(cx + x * s, base - y * s) for x, y in points], fill=255)
    r, mid = 178 * s, base - 158 * s
    d.arc([cx - r, mid - r, cx + r, mid + r], 180, 360, fill=255, width=round(17 * s))
    poly([(-46, 30), (46, 30), (28, 196), (-28, 196)])                 # the tower
    poly([(-43, 196), (43, 196), (43, 209), (-43, 209)])               # its gallery
    poly([(-25, 209), (25, 209), (25, 250), (-25, 250)])               # the lamp room
    poly([(-34, 250), (34, 250), (0, 282)])
    poly([(-5, 280), (5, 280), (5, 298), (-5, 298)])
    poly([(-132, 0), (-96, 13), (-60, 30), (62, 31), (104, 12), (138, 0), (70, -9), (-70, -8)])  # the rock
    dark = Image.new("L", (w, h), 0)
    k = ImageDraw.Draw(dark)
    for box in ((-9, 90, 9, 116), (-7, 148, 7, 168), (-13, 216, -3, 244), (3, 216, 13, 244)):
        k.rectangle([cx + box[0] * s, base - box[3] * s, cx + box[2] * s, base - box[1] * s], fill=255)
    k.pieslice([cx - 15 * s, base - 76 * s, cx + 15 * s, base - 46 * s], 180, 360, fill=255)
    k.rectangle([cx - 15 * s, base - 62 * s, cx + 15 * s, base - 30 * s], fill=255)
    badge = ImageChops.subtract(badge, dark).filter(ImageFilter.GaussianBlur(1.6))
    thread = cloud((90, 50), 5).point(lambda v: 205 + v // 5)
    gold = Image.composite(Image.new("RGB", (w, h), "#f0c565"), Image.new("RGB", (w, h), "#cd9436"), cloud((30, 24), 4))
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
