"""Draws First Voyage's journal spreads for the days: views of the game itself, turned into
coloured pencil on the same paper as the boat's page (assets/first_voyage/boat.png).

    py tools/first_voyage/pencil_pages.py FOLDER

FOLDER holds any of jetty.jpg, lantern.jpg, fish.jpg, rope.jpg and wren.jpg (1440x810), 1280x720 pictures of the
game without its HUD.
"""
import os
import sys

import numpy as np
from PIL import Image, ImageFilter

OUT = "assets/first_voyage/"
LEAF = 768
RNG = np.random.default_rng(7)


def blur(a, r):
    return np.asarray(Image.fromarray(np.uint8(np.clip(a, 0, 1) * 255)).filter(
        ImageFilter.GaussianBlur(r)), dtype=float) / 255


def paper():
    """A blank spread: the clean lower half of the boat page's right leaf, over both leaves."""
    boat = Image.open(OUT + "boat.png").convert("RGB")
    low = boat.crop((LEAF, 450, 1536, 1024))
    leaf = Image.new("RGB", (LEAF, 1024))
    leaf.paste(low.transpose(Image.FLIP_TOP_BOTTOM), (0, 0))
    under = np.linspace(0, 1, 124)[:, None] * np.ones((1, LEAF))
    leaf.paste(low, (0, 450), Image.fromarray(np.uint8(np.vstack(
        [under, np.ones((450, LEAF))]) * 255)))
    spread = Image.new("RGB", (1536, 1024))
    spread.paste(leaf, (LEAF, 0))
    spread.paste(leaf.transpose(Image.FLIP_LEFT_RIGHT), (0, 0))
    return spread


def strokes(h, w, angle, grain):
    """Uneven pencil strokes all one way, 0 to 1."""
    side = int((h + w) * 1.2)
    noise = Image.fromarray(np.uint8(RNG.random((side, side // grain)) * 255)).resize(
        (side, side), Image.BICUBIC).rotate(angle, Image.BICUBIC)
    a = (side - h) // 2
    b = (side - w) // 2
    return np.asarray(noise, dtype=float)[a:a + h, b:b + w] / 255


def pencil(view, warm=0.0):
    """Colour laid on in strokes, and an outline. Returns what to multiply the paper by."""
    rgb = np.asarray(view.convert("RGB"), dtype=float) / 255
    h, w, _ = rgb.shape
    luma = rgb @ [0.3, 0.59, 0.11]
    low, high = np.percentile(luma, [2, 97])
    tone = np.clip((luma - low) / (high - low), 0, 1)
    soft = np.stack([blur(rgb[..., i], 2.5) for i in range(3)], -1)
    hue = soft / (soft.max(-1, keepdims=True) + 1e-3)
    if warm:
        light = np.clip((tone - 0.62) / 0.2, 0, 1)[..., None] * warm
        hue = hue * (1 - light) + np.array([1.0, 0.72, 0.28]) * light
    hue = 0.25 + 0.75 * hue
    laid = strokes(h, w, 38, 5) * 0.65 + strokes(h, w, 52, 9) * 0.35
    load = np.clip((1.08 - blur(tone, 1.2)) * 0.95 + (laid - 0.5) * 0.75, 0, 0.74)[..., None]
    colour = 1 - load * (1 - hue * (0.45 + 0.5 * tone[..., None]))
    if warm:
        colour = colour * (1 - light * 0.8) + hue * light * 0.8
    edge = np.clip(blur(tone, 1.0) / (blur(tone, 5.0) + 0.04), 0, 1)
    line = np.clip((0.93 - edge) * 3.2, 0, 0.85) * (0.65 + 0.5 * laid)
    return colour * (1 - np.clip(line, 0, 0.85)[..., None] * np.array([0.72, 0.72, 0.66]))


def ragged(h, w):
    """Where the drawing stops: a loose edge, as of strokes run out."""
    y, x = np.mgrid[0:h, 0:w]
    inside = np.minimum(np.minimum(x, w - x) / 70.0, np.minimum(y, h - y) / 55.0)
    return np.clip((inside - strokes(h, w, 45, 7) * 0.95) * 3.5, 0, 1)[..., None]


def spread(folder, name, box, title, warm=0.0):
    page = np.asarray(paper(), dtype=float) / 255
    view = Image.open(f"{folder}/{name}.jpg").crop(box)
    w = 670
    view = view.resize((w, round(w * view.height / view.width)), Image.LANCZOS)
    drawn = pencil(view, warm)
    mask = ragged(*drawn.shape[:2])
    top = 512 - view.height // 2
    part = page[top:top + view.height, 50:50 + w]
    page[top:top + view.height, 50:50 + w] = part * (1 - mask + mask * drawn)
    Image.fromarray(np.uint8(np.clip(page, 0, 1) * 255)).save(f"{OUT}{title}.png", optimize=True)


# Each view, the part of it drawn, the page it makes and how warm its lights are.
VIEWS = [("jetty", (300, 90, 960, 720), "rested", 0.0),
         ("fish", (700, 80, 1280, 700), "lantern_fish", 1.0),
         ("lantern", (420, 0, 1130, 700), "drowned_lanterns", 0.6),
         ("rope", (250, 20, 950, 700), "oak_rope", 0.0),
         ("wren", (480, 60, 1240, 790), "echo_wren", 0.0),
         ("cat", (500, 70, 1210, 805), "harbour_cat", 0.8)]


if __name__ == "__main__":
    # Only the views in the folder are drawn again.
    if not os.path.exists(OUT + "plain.png"):
        paper().save(OUT + "plain.png", optimize=True)
    for name, box, title, warm in VIEWS:
        if os.path.exists(f"{sys.argv[1]}/{name}.jpg"):
            spread(sys.argv[1], name, box, title, warm)
