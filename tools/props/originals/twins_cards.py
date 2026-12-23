"""Draws the twins' home-made playing cards: seven faces and a back, four across.

    py tools/props/originals/twins_cards.py
"""
import math
import os
import random

from PIL import Image, ImageDraw, ImageFilter

W, H, S = 256, 368, 3
R = random.Random(23)
INK, RED, BLUE, GOLD, GREEN = "#3b2a2c", "#c4412f", "#2f6f93", "#dd9a34", "#4d7f4a"


def wash(im, size, amount):
    """The unevenness of a brush, over everything."""
    noise = Image.effect_noise((im.width // size, im.height // size), amount).resize(im.size, Image.BICUBIC)
    return Image.composite(im, Image.blend(im, Image.new("RGB", im.size, "#8a5a3a"), .35), noise.point(lambda v: min(255, max(0, 200 + (v - 128) * 2))))


def card(colour="#f2e2bd"):
    im = Image.new("RGB", (W * S, H * S), colour)
    return im, ImageDraw.Draw(im)


def line(d, pts, fill, width):
    pts = [(x * S + R.uniform(-2, 2), y * S + R.uniform(-2, 2)) for x, y in pts]
    d.line(pts, fill=fill, width=int(width * S), joint="curve")
    for x, y in pts:
        r = width * S / 2
        d.ellipse((x - r, y - r, x + r, y + r), fill=fill)


def blob(d, pts, fill):
    d.polygon([(x * S, y * S) for x, y in pts], fill=fill)


def oval(d, x, y, a, b, fill):
    d.ellipse(((x - a) * S, (y - b) * S, (x + a) * S, (y + b) * S), fill=fill)


def border(d, colour):
    line(d, [(18, 20), (238, 17), (240, 350), (16, 351), (18, 20)], colour, 4)


def fish(d, x, y, s, fill, way=1):
    pts = [(x + way * s * math.cos(t) * 1.1, y + s * .5 * math.sin(t)) for t in [i * math.tau / 24 for i in range(24)]]
    blob(d, pts, fill)
    blob(d, [(x - way * s, y), (x - way * s * 1.65, y - s * .55), (x - way * s * 1.5, y), (x - way * s * 1.65, y + s * .55)], fill)
    oval(d, x + way * s * .65, y - s * .12, s * .09, s * .09, INK)


def faces():
    im, d = card()  # Two herring.
    border(d, BLUE)
    fish(d, 135, 120, 62, BLUE)
    fish(d, 121, 245, 62, BLUE, -1)
    yield im
    im, d = card()  # The lantern.
    border(d, GOLD)
    oval(d, 128, 190, 82, 82, "#f7cf73")
    blob(d, [(92, 130), (164, 130), (176, 245), (80, 245)], RED)
    blob(d, [(104, 146), (152, 146), (158, 230), (98, 230)], "#ffe9a3")
    blob(d, [(128, 160), (142, 200), (128, 222), (114, 200)], GOLD)
    line(d, [(100, 128), (108, 92), (148, 92), (156, 128)], INK, 7)
    line(d, [(76, 248), (180, 248)], INK, 9)
    yield im
    im, d = card()  # Three shells.
    border(d, RED)
    for x, y in ((128, 98), (80, 232), (176, 236)):
        pts = [(x + 44 * math.sin(a), y + 18 - 52 * math.cos(a)) for a in [-1.15 + i * .23 for i in range(11)]]
        blob(d, [(x, y + 34)] + pts, "#e4785c")
        for px, py in pts[1:-1:2]:
            line(d, [(x, y + 30), (px, py)], "#f8d9bd", 3)
    yield im
    im, d = card()  # The boat.
    border(d, GREEN)
    blob(d, [(52, 232), (204, 232), (176, 278), (80, 278)], "#8a5230")
    line(d, [(126, 236), (126, 82)], INK, 6)
    blob(d, [(134, 88), (196, 218), (134, 218)], RED)
    blob(d, [(118, 112), (68, 218), (118, 218)], "#e9b85a")
    for y in (292, 312):
        line(d, [(36 + i * 23, y + (8 if i % 2 else 0)) for i in range(9)], BLUE, 5)
    yield im
    for tone, count in ((GREEN, 3), (GOLD, 5), (BLUE, 4)):
        im, d = card()
        border(d, tone)
        for i in range(count):
            oval(d, 80 + 96 * (i % 2), 85 + 95 * (i // 2), 24, 24, tone)
        yield im
    im, d = card("#a93526")  # The back: a net, and a star in the middle.
    border(d, "#f0cf8a")
    for i in range(-6, 10):
        line(d, [(28 + i * 34, 30), (28 + i * 34 + 200, 340)], "#cf6a49", 3)
        line(d, [(228 - i * 34, 30), (28 - i * 34, 340)], "#cf6a49", 3)
    d.rectangle((0, 0, 12 * S, H * S), fill="#a93526")
    d.rectangle(((W - 12) * S, 0, W * S, H * S), fill="#a93526")
    border(d, "#f0cf8a")
    blob(d, [(128 + (62 if i % 2 == 0 else 26) * math.sin(i * math.pi / 5), 184 - (62 if i % 2 == 0 else 26) * math.cos(i * math.pi / 5)) for i in range(10)], "#f0cf8a")
    yield im


sheet = Image.new("RGB", (W * 4, H * 2))
for i, face in enumerate(faces()):
    face = wash(face.filter(ImageFilter.GaussianBlur(1.6)), 40, 40).resize((W, H), Image.LANCZOS)
    sheet.paste(face, (W * (i % 4), H * (i // 4)))
sheet.save(os.path.join(os.path.dirname(os.path.abspath(__file__)), "twins_cards.png"))
