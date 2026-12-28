"""Evens out the painted pictures our own props are drawn with (#834).

    py tools/props/paints.py tools/props/originals assets/placeholder/night/paint
    py tools/props/paints.py assets/third_party/elevenlabs/inn assets/placeholder/inn/paint png

The second line is the inn's own limewash, oak and slate (#1154), whose originals are kept
with the private art.

A stroke picture is laid over a prop's own colours, so it is made seamless and
brought to an average of mid grey; a wrap is only trimmed to size.
"""
import sys

import numpy as np
from PIL import Image, ImageFilter

SRC, OUT = sys.argv[1], sys.argv[2]
KIND = sys.argv[3] if len(sys.argv) > 3 else "jpg"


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
    im = Image.open(f"{SRC}/{name}.{KIND}").convert("RGB")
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


def raised(name):
    """How the strokes of a finished paint stand up: its light and dark as height, kept as the
    slope each way, mid grey for level."""
    grey = Image.open(f"{OUT}/{name}.webp").convert("L")
    h = np.asarray(Image.merge("L", [grey]).filter(ImageFilter.GaussianBlur(1.6))) / 255.
    across = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / 2
    down = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / 2
    rg = np.clip(np.stack([across, down, across * 0], 2) * 4 + .5, 0, 1)
    Image.fromarray((rg * 255).astype("uint8")).save(f"{OUT}/{name}_relief.png")


def low_sun():
    """What the last of the sun throws on the floor: the bay's panes, and the arch of the door."""
    from PIL import ImageDraw
    n = 1024
    panes = Image.new("L", (n, n), 0)
    draw = ImageDraw.Draw(panes)
    for i in range(6):
        for j, (top, tall) in enumerate(((180, 150), (366, 150), (552, 150), (738, 150))):
            x = 106 + i * 138
            draw.rounded_rectangle((x, top, x + 104, top + tall), 8, fill=255 - 14 * ((i * 3 + j * 5) % 4))
    panes.filter(ImageFilter.GaussianBlur(5)).convert("RGB").save(f"{OUT}/light_window.png")
    arch = Image.new("L", (n, n), 0)
    draw = ImageDraw.Draw(arch)
    draw.ellipse((230, 90, 794, 654), fill=255)
    draw.rectangle((230, 372, 794, 960), fill=255)
    arch.filter(ImageFilter.GaussianBlur(9)).convert("RGB").save(f"{OUT}/light_door.png")


def marks():
    """Cuts the sheet of marks people and weather leave into one picture each."""
    sheet = Image.open(f"{SRC}/marks.png").convert("RGBA")
    w, h = sheet.width // 4, sheet.height // 2
    names = ("fallen_plaster", "damp", "crack", "soot", "footprints", "spill", "grit", "scuffs")
    for i, name in enumerate(names):
        cell = sheet.crop((i % 4 * w, i // 4 * h, i % 4 * w + w, i // 4 * h + h))
        a = np.asarray(cell).astype(float) / 255
        see = a[..., 3]
        if name == "footprints":
            # Nobody here has a patterned sole: the tread runs together, and the sand is patchy.
            see = np.asarray(cell.getchannel("A").filter(ImageFilter.GaussianBlur(9))) / 255.
            luck = np.random.default_rng(3).random((24, 24)) * 255
            worn = np.asarray(Image.fromarray(luck.astype("uint8")).resize((w, h), Image.BICUBIC)) / 255.
            see = np.clip((see - .3) * 3, 0, 1) * np.clip(worn * 1.7 - .15, 0, 1)
            a[..., :3] = np.array([.80, .70, .55])
        if name == "fallen_plaster":
            # Its rim goes into the wall it broke from, or it looks stuck on.
            inner = np.asarray(cell.getchannel("A").filter(ImageFilter.MinFilter(15)).filter(
                    ImageFilter.GaussianBlur(9))) / 255.
            see = see * np.clip(inner * 1.25, 0, 1)
        # Colour spreads under the clear part, or the edges go dark where they blur.
        solid = a[..., :3][see > .5].mean(0)
        a[..., :3] = np.where(see[..., None] > .02, a[..., :3], solid)
        a[..., 3] = np.where(see < .02, 0, see)
        Image.fromarray((np.clip(a, 0, 1) * 255).astype("uint8")).save(f"{OUT}/{name}.webp", quality=90, exact=True)
        if name == "fallen_plaster":
            Image.fromarray((np.clip(a[:, ::-1], 0, 1) * 255).astype("uint8")).save(
                    f"{OUT}/{name}_other.webp", quality=90, exact=True)


if KIND == "png":
    # Square bites of wide pictures, so nothing is stretched but the oak, along its grain.
    strokes("limewash", "limewash", 1024, .9, 1.35, (0, 0, .5625, 1))
    strokes("oak", "oak", 1024, .55, 1.1)
    strokes("slate", "slate", 1024, 1.0, 1.15, (.1, 0, .6625, 1))
    for paint in ("limewash", "oak", "slate"):
        raised(paint)
    marks()
    low_sun()
    sys.exit()

strokes("stone", "stone", 1024, .8)
strokes("wood", "wood", 1024, .3)
strokes("cloth", "cloth", 1024, .7)
# The plain corner of the tin's picture: scratched, rubbed enamel.
strokes("tin", "enamel", 512, .0, 1.0, (.54, .56, .98, .96))
for wrap in ("mug", "tin"):
    Image.open(f"{SRC}/{wrap}.jpg").convert("RGB").resize((1024, 1024), Image.LANCZOS) \
        .save(f"{OUT}/{wrap}.webp", quality=92)
Image.open(f"{SRC}/cloth.jpg").convert("RGB").resize((512, 512), Image.LANCZOS).save(f"{OUT}/linen.webp", quality=88)
