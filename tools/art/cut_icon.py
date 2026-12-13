"""Cuts the game's icon from the voyage painting: the lantern spirit on a deep blue tile.

    py tools/art/cut_icon.py
    py tools/art/cut_icon.py --sheet C:/somewhere/sheet.png

Writes icon.png at the repo root. --sheet also saves it at 1024, 256, 48, 32 and
16px, to look over before it lands. Needs Pillow. Run `godot --headless --import`
afterwards.
"""

import argparse
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[2]
PAINTING = ROOT / "assets/placeholder/voyage/dusk.png"
ICON = ROOT / "icon.png"

# The framing was traced on the first painting, 1672x941. It is mapped onto
# whatever size the painting is now, so a bigger one only adds sharpness.
TRACED_ON = (1672, 941)
# The part of that painting holding the lantern: left, top, width, height.
CROP = (1204, 188, 267, 395)
K = 6  # working pixels per traced-on painting pixel
M = K / 3  # working pixels per outline unit (the outline is traced at 3x the crop)

# The lantern without its hanging ring.
OUTLINE = [
    (428, 95), (455, 90), (470, 108), (500, 118), (535, 140), (548, 175), (575, 200),
    (578, 235), (600, 262), (625, 300), (645, 340), (672, 385), (690, 405), (735, 450),
    (752, 478), (748, 505), (725, 530), (690, 548), (650, 556), (632, 552), (648, 610),
    (660, 660), (668, 740), (664, 800), (650, 860), (628, 900), (590, 935), (580, 945),
    (602, 968), (600, 995), (585, 1000), (588, 1030), (582, 1085), (575, 1100),
    (578, 1125), (560, 1138), (500, 1145), (420, 1140), (300, 1125), (200, 1105),
    (120, 1085), (65, 1068), (48, 1050), (50, 1028), (68, 1018), (62, 1000), (75, 950),
    (90, 920), (78, 905), (80, 885), (110, 870), (120, 862), (100, 830), (85, 790),
    (76, 740), (80, 700), (95, 660), (120, 610), (150, 550), (170, 492), (150, 470),
    (100, 435), (78, 400), (76, 380), (95, 362), (130, 340), (165, 318), (175, 300),
    (200, 275), (240, 240), (280, 215), (310, 200), (300, 180), (305, 165), (345, 145),
    (370, 120), (400, 110), (425, 105),
]
# The eyes are painted again, larger, so they survive at 16px:
# centre x, centre y, width, height, lean (degrees clockwise from upright).
EYES = [(299, 629, 82, 132, 13), (450, 668, 82, 132, 13)]
FACE = (385, 635)  # what sits in the middle of the tile
TILT = 8  # degrees anticlockwise, to stand the hanging lantern nearly upright

SIZE = 2048  # supersampled tile
OUT_SIZE = 1024  # the largest any platform asks for (macOS)
ZOOM = 0.585 * (SIZE / 512) / M  # tile pixels per working pixel

DEEP_BLUE = (7, 25, 43)  # the loading screen's colour


def lantern() -> Image.Image:
    """The lantern alone, at working size, on transparency."""
    painting = Image.open(PAINTING).convert("RGB")
    sx, sy = painting.width / TRACED_ON[0], painting.height / TRACED_ON[1]
    left, top, width, height = CROP
    box = (left * sx, top * sy, (left + width) * sx, (top + height) * sy)
    art = painting.resize((width * K, height * K), Image.LANCZOS, box=box)
    art = art.filter(ImageFilter.UnsharpMask(radius=3, percent=40, threshold=2))

    for x, y, w, h, lean in EYES:
        pad = 30
        eye = Image.new("RGBA", (int(w * M) + pad * 2, int(h * M) + pad * 2), (0, 0, 0, 0))
        draw = ImageDraw.Draw(eye)
        outer = [pad, pad, pad + int(w * M), pad + int(h * M)]
        draw.ellipse(outer, fill=(150, 72, 14, 255))
        inner = [outer[0] + 9, outer[1] + 9, outer[2] - 9, outer[3] - 9]
        draw.ellipse(inner, fill=(46, 17, 6, 255))
        eye = eye.filter(ImageFilter.GaussianBlur(2.5)).rotate(-lean, Image.BICUBIC, expand=True)
        art.paste(eye, (int(x * M - eye.width / 2), int(y * M - eye.height / 2)), eye)

    mask = Image.new("L", art.size, 0)
    ImageDraw.Draw(mask).polygon([(x * M, y * M) for x, y in OUTLINE], fill=255)
    art.putalpha(mask.filter(ImageFilter.GaussianBlur(3)))
    return art


def glow(centre: tuple, radius: float, colour: tuple, strength: float) -> Image.Image:
    """A soft round glow on a transparent layer the size of the tile."""
    diameter = int(radius * 2)
    falloff = Image.radial_gradient("L").point(
        lambda v: int(255 * strength * max(0.0, 1.0 - v / 181.0 * 1.414) ** 1.6)
    )
    alpha = Image.new("L", (SIZE, SIZE), 0)
    alpha.paste(
        falloff.resize((diameter, diameter), Image.BICUBIC),
        (int(centre[0] - radius), int(centre[1] - radius)),
    )
    layer = Image.new("RGBA", (SIZE, SIZE), colour + (0,))
    layer.putalpha(alpha)
    return layer


def rounded(inset: int, corner: int) -> Image.Image:
    mask = Image.new("L", (SIZE, SIZE), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        [inset, inset, SIZE - inset, SIZE - inset], radius=corner, fill=255
    )
    return mask


def icon() -> Image.Image:
    top = (22, 48, 88)
    ramp = Image.new("RGB", (1, SIZE))
    for y in range(SIZE):
        t = y / (SIZE - 1)
        ramp.putpixel((0, y), tuple(round(a + (b - a) * t) for a, b in zip(top, DEEP_BLUE)))
    tile = ramp.resize((SIZE, SIZE)).convert("RGBA")
    tile.alpha_composite(glow((SIZE / 2, SIZE / 2), SIZE * 0.66, (255, 136, 40), 0.85))

    art = lantern()
    art = art.rotate(TILT, Image.BICUBIC, center=(FACE[0] * M, FACE[1] * M))
    art = art.resize((round(art.width * ZOOM), round(art.height * ZOOM)), Image.LANCZOS)
    at = (round(SIZE / 2 - FACE[0] * M * ZOOM), round(SIZE / 2 - FACE[1] * M * ZOOM))
    placed = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    placed.paste(art, at, art)
    tile.alpha_composite(placed)

    # A little bloom so the glass reads as the light source.
    tile.alpha_composite(glow((SIZE / 2, SIZE * 0.52), SIZE * 0.3, (255, 214, 130), 0.22))
    tile = ImageEnhance.Contrast(tile.convert("RGB")).enhance(1.06).convert("RGBA")

    margin, corner, border = 24, 450, 30
    shape = rounded(margin, corner)
    # A deep blue edge keeps the silhouette crisp where the lantern runs off the tile.
    edge = Image.new("RGBA", (SIZE, SIZE), DEEP_BLUE + (255,))
    edge.putalpha(ImageChops.subtract(shape, rounded(margin + border, corner - border)))
    tile.alpha_composite(edge)
    tile.putalpha(shape)
    return tile.resize((OUT_SIZE, OUT_SIZE), Image.LANCZOS)


def sheet(made: Image.Image, path: Path) -> None:
    """The icon at the sizes it is seen at, on light and dark."""
    page = Image.new("RGB", (1700, 2140), (236, 236, 236))
    draw = ImageDraw.Draw(page)
    font = ImageFont.load_default(size=22)
    rows = [((243, 243, 243), (20, 20, 20), 0), ((32, 32, 32), (230, 230, 230), 1090)]
    for background, ink, top in rows:
        draw.rectangle([0, top, 1700, top + 1090], fill=background)
        x = 30
        for size in (1024, 256, 48, 32, 16):
            small = made.resize((size, size), Image.LANCZOS)
            page.paste(small, (x, top + 1040 - size), small)
            draw.text((x, top + 1050), f"{size}px", fill=ink, font=font)
            x += size + (60 if size > 48 else 70)
    page.save(path)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--sheet", type=Path, help="also save a sheet of the small sizes here")
    args = parser.parse_args()
    made = icon()
    made.save(ICON, optimize=True)
    if args.sheet:
        sheet(made, args.sheet)


if __name__ == "__main__":
    main()
