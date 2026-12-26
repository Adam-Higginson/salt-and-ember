"""Prints every picture made from the voyage woodcut (#1115), from the pieces beside it.

    py tools/art/voyage_print/print.py
    py tools/art/voyage_print/print.py --sheet C:/somewhere/icon_sheet.png

The pieces were painted one at a time, large, and cut out, so the picture is sharp at 4K
and no join shows. places.json says where each one's top left corner goes, in 4K pixels:
move a piece there, or paint it again under the same name, and run this. It writes:

    assets/voyage/print.png        the print, with no name on it
    assets/voyage/print_lights.png where its lights fall, for the dark one (voyage_cover.gdshader)
    assets/voyage/splash.png       the print with its name: what the engine shows as it starts
    assets/voyage/logo.png         the name in cream, to go over the game
    icon.png                       the lantern on a tile

Needs Pillow and numpy. Run `godot --headless --import` afterwards.
"""

import argparse
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = Path(__file__).resolve().parent
PIECES = HERE / "pieces"
ROOT = HERE.parents[2]
OUT = ROOT / "assets/voyage"
WIDE, HIGH = 3840, 2160

NAVY, CREAM, AMBER = (16, 42, 86), (253, 216, 170), (230, 136, 12)
# The sea in the legend's pictures: the wave on the name, where navy would be lost in the sky.
BLUE = (52, 108, 156)
# From the back to the front.
ORDER = ["ribbons", "fog_left", "fog_right", "sea", "glint", "island", "beacon_rays", "flame",
         "beacon", "chain", "beacon_ring", "lantern_rays", "pole", "lantern", "boat"]
# What isn't there while the lights are out.
LIGHTS = {"glint", "beacon_rays", "flame", "lantern_rays"}
# The name on the splash. A screen of another shape loses up to an eighth of the picture at
# the sides (4:3) or at the top and foot (ultrawide), and the engine can't be told otherwise:
# the name stays inside that.
NAME_AT, NAME_SIZE = (490, 300), 0.78
# Somewhere in the wave that breaks against the S, in the name's own pixels.
IN_THE_WAVE = (190, 480)
# The middles of his eyes, in the pixels of lantern_large.png.
EYES = [(276, 910), (430, 910)]


def piece(name: str) -> np.ndarray:
    return np.asarray(Image.open(PIECES / f"{name}.png").convert("RGBA"), "f4") / 255.0


def lay(under: np.ndarray, name: str, places: dict) -> tuple:
    """Where a piece goes on a 4K sheet, and how solid it is there."""
    part = piece(name)
    x, y = places[name]
    part = part[: HIGH - y, : WIDE - x]
    return under[y : y + part.shape[0], x : x + part.shape[1]], part


def noise(rng: np.random.Generator, size: int, shape: tuple) -> np.ndarray:
    high, wide = shape
    small = rng.normal(0, 1, (high // size + 1, wide // size + 1)).astype("f4")
    return np.asarray(Image.fromarray(small).resize((wide, high), Image.BICUBIC))


def on_paper(ink: np.ndarray) -> np.ndarray:
    """One paper grain over everything."""
    rng = np.random.default_rng(7)
    whole = (HIGH, WIDE)
    grain = noise(rng, 2, whole) * 0.014 + noise(rng, 5, whole) * 0.014 + noise(rng, 40, whole) * 0.006
    flecks = ((noise(rng, 4, whole) - 2.0) * 2.0).clip(0, 1) * 0.2
    grain, flecks = grain[..., None], flecks[..., None]
    return ((ink * (1 - flecks) + flecks * np.array(CREAM) / 255) * (1 + grain)).clip(0, 1)


def picture(values: np.ndarray) -> Image.Image:
    return Image.fromarray((values * 255 + 0.5).clip(0, 255).astype("u1"))


def few_colours(image: Image.Image) -> Image.Image:
    """A handful of inks and their grain fit in 256 colours, at a third of the size."""
    return image.quantize(256, dither=Image.Dither.NONE)


def prints(places: dict) -> None:
    sheet = np.empty((HIGH, WIDE, 3), "f4")
    sheet[:] = np.array(CREAM) / 255
    lights = np.zeros((HIGH, WIDE, 1), "f4")
    for name in ORDER:
        for under, value in ((sheet, None), (lights, 1.0 if name in LIGHTS else 0.0)):
            here, part = lay(under, name, places)
            solid = part[..., 3:]
            here[:] = here * (1 - solid) + (part[..., :3] if value is None else value) * solid
    few_colours(picture(on_paper(sheet))).save(OUT / "print.png", optimize=True)
    half = picture(lights[..., 0]).resize((WIDE // 2, HIGH // 2), Image.BOX)
    half.save(OUT / "print_lights.png", optimize=True)

    name = Image.open(PIECES / "logo.png").convert("RGBA")
    name = name.resize((round(name.width * NAME_SIZE), round(name.height * NAME_SIZE)), Image.LANCZOS)
    part = np.asarray(name, "f4") / 255
    here = sheet[NAME_AT[1] : NAME_AT[1] + name.height, NAME_AT[0] : NAME_AT[0] + name.width]
    here[:] = here * (1 - part[..., 3:]) + part[..., :3] * part[..., 3:]
    few_colours(picture(on_paper(sheet))).save(OUT / "splash.png", optimize=True)


def logo() -> None:
    """The name turned round: cream letters with a navy edge, so it reads on a dark sky."""
    name = piece("logo")
    solid = Image.fromarray((name[..., 3] > 0.5).astype("u1") * 255).copy()
    ImageDraw.floodfill(solid, IN_THE_WAVE, 128)
    wave = np.asarray(solid.point(lambda v: 255 * (v == 128)).filter(ImageFilter.MaxFilter(5))) > 0
    navy, cream, amber, blue = (np.array(c, "f4") / 255 for c in (NAVY, CREAM, AMBER, BLUE))
    colour = name[..., :3]
    # How cream, amber or navy each bit is, so the soft edges between them stay soft.
    near = np.stack([1 / (((colour - c) ** 2).sum(2) + 0.004) ** 2 for c in (navy, cream, amber)], -1)
    near /= near.sum(-1, keepdims=True)
    turned = near[..., :1] * cream + near[..., 1:2] * navy + near[..., 2:] * amber
    broken = near[..., :1] * blue + near[..., 1:2] * cream + near[..., 2:] * amber
    colour = np.where(wave[..., None], broken, turned)
    room = 26
    colour = np.pad(colour, ((room, room), (room, room), (0, 0)))
    solid = np.pad(name[..., 3:], ((room, room), (room, room), (0, 0)))
    edge = picture(solid[..., 0]).filter(ImageFilter.GaussianBlur(9)).point(lambda v: min(255, v * 9))
    edge = np.asarray(edge.filter(ImageFilter.GaussianBlur(1.2)), "f4")[..., None] / 255
    whole = solid + edge * (1 - solid)
    colour = (colour * solid + navy * edge * (1 - solid)) / np.maximum(whole, 1e-3)
    picture(np.dstack([colour, whole])).save(OUT / "logo.png", optimize=True)


def icon() -> Image.Image:
    """The lantern close up on a navy tile, his light cut into it in amber."""
    size = 2048
    middle = size / 2
    tile = Image.new("RGBA", (size, size), NAVY + (255,))
    draw = ImageDraw.Draw(tile)
    for i in range(24):
        turn = np.pi * 2 * (i + 0.5) / 24
        along, across = np.array([np.cos(turn), np.sin(turn)]), np.array([-np.sin(turn), np.cos(turn)])
        near, far = size * 0.36, size * (0.64 if i % 2 else 0.52)
        wide = size * 0.02
        points = [near * along, (near * 0.6 + far * 0.4) * along + wide * across, far * along,
                  (near * 0.6 + far * 0.4) * along - wide * across]
        draw.polygon([tuple(p + middle) for p in points], fill=AMBER + (255,))
    art = Image.open(PIECES / "lantern_large.png").convert("RGBA")
    # His eyes are cut again, larger, so they can be made out at 16 pixels.
    pen = ImageDraw.Draw(art)
    for x, y in EYES:
        pen.ellipse([x - 42, y - 72, x + 42, y + 72], fill=NAVY + (255,))
    zoom = size * 0.8 / art.width
    art = art.resize((round(art.width * zoom), round(art.height * zoom)), Image.LANCZOS)
    at = (round(middle - art.width / 2), round(middle - art.height * 0.6))
    cut = art.getchannel("A").resize((art.width // 4, art.height // 4)).filter(ImageFilter.MaxFilter(9))
    cut = cut.resize(art.size, Image.LANCZOS)
    tile.paste(Image.new("RGBA", art.size, CREAM + (255,)), at, cut)
    tile.paste(art, at, art)

    shape = Image.new("L", (size, size), 0)
    ImageDraw.Draw(shape).rounded_rectangle([24, 24, size - 24, size - 24], radius=450, fill=255)
    inner = Image.new("L", (size, size), 0)
    ImageDraw.Draw(inner).rounded_rectangle([64, 64, size - 64, size - 64], radius=410, fill=255)
    framed = Image.new("RGBA", (size, size), NAVY + (255,))
    framed.paste(tile, (0, 0), inner)
    framed.putalpha(shape)
    return framed.resize((1024, 1024), Image.LANCZOS)


def icon_sheet(made: Image.Image, path: Path) -> None:
    """The icon at the sizes it is seen at, on light and dark."""
    page = Image.new("RGB", (900, 1080), (243, 243, 243))
    ImageDraw.Draw(page).rectangle([0, 540, 900, 1080], fill=(32, 32, 32))
    for top in (0, 540):
        x = 20
        for size in (512, 128, 48, 32, 16):
            small = made.resize((size, size), Image.LANCZOS)
            page.paste(small, (x, top + 526 - size), small)
            x += size + 24
    page.save(path)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--sheet", type=Path, help="also save the icon at its small sizes here")
    args = parser.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    prints(json.loads((PIECES / "places.json").read_text()))
    logo()
    made = icon()
    made.save(ROOT / "icon.png", optimize=True)
    if args.sheet:
        icon_sheet(made, args.sheet)


if __name__ == "__main__":
    main()
