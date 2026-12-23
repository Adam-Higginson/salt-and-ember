"""Cuts the slip the current objective is written on out of the journal's own blank paper, and
lifts the supper page's two drawings off theirs.

    py tools/textures/cut_objective_slip.py

Reads assets/journal/supper.png (the empty foot of its right-hand page) and writes
assets/journal/objective_slip.png: torn down the left side, straight at the top and bottom, and
running off to the right, where the edge of the screen hides it. Four pixels to one HUD pixel.
Also slip_herring.png and slip_thyme.png, from the drawings in originals/: only the pencil, so
they can be drawn on any paper.
"""
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

JOURNAL = Path(__file__).resolve().parents[2] / "assets" / "journal"
ORIGINALS = Path(__file__).resolve().parent / "originals"
WIDTH, HEIGHT = 600, 320
PAD = 12
EDGE = (58, 38, 27)


def wander(rng: random.Random, length: int, reach: float, step: int) -> list[float]:
    """A wobbling line: big slow bends with a little fibre on top."""
    knots = [rng.uniform(-reach, reach) for _ in range(length // step + 3)]
    line = []
    for i in range(length):
        at, part = divmod(i, step)
        part = part / step
        part = part * part * (3 - 2 * part)
        line.append(knots[at] * (1 - part) + knots[at + 1] * part + rng.uniform(-0.7, 0.7))
    return line


def lift(name: str, skip: int = 0) -> None:
    """Makes the paper under a drawing clear, by how far each pixel is from the paper's colour.
    The first [skip] rows are cleared whatever is on them."""
    drawing = Image.open(ORIGINALS / f"list_{name}.png").convert("RGB")
    pixels = [drawing.getpixel((x, y)) for y in range(drawing.height) for x in range(drawing.width)]
    paper = tuple(sorted(band)[len(band) * 3 // 4] for band in
            ([p[i] for p in pixels] for i in range(3)))
    lifted = []
    for pixel in pixels:
        apart = max(abs(got - of) for got, of in zip(pixel, paper)) / 255
        lifted.append(pixel + (round(255 * min(1.0, max(0.0, (apart - 0.11) * 4.0))),))
    out = Image.new("RGBA", drawing.size)
    out.putdata(lifted)
    if skip > 0:
        out.paste((0, 0, 0, 0), (0, 0, out.width, skip))
    out.save(JOURNAL / f"slip_{name}.png", optimize=True)


def main() -> None:
    lift("herring")
    # The page's own handwriting shows along the top of the thyme.
    lift("thyme", 6)
    rng = random.Random(7)
    page = Image.open(JOURNAL / "supper.png").convert("RGB")
    paper = page.crop((835, 500, 1435, 820)).resize((WIDTH, HEIGHT), Image.LANCZOS)
    left = [a + b for a, b in zip(wander(rng, HEIGHT, 5, 34), wander(rng, HEIGHT, 2.5, 9))]
    top, bottom = wander(rng, WIDTH, 1.6, 70), wander(rng, WIDTH, 2.2, 55)
    outline = [(PAD + 8 + left[y], y) for y in range(HEIGHT - PAD - 1, PAD, -1)]
    outline += [(x, PAD + top[x]) for x in range(PAD + 10, WIDTH)]
    outline += [(x, HEIGHT - PAD + bottom[x]) for x in range(WIDTH - 1, PAD + 10, -1)]
    big = Image.new("L", (WIDTH * 4, HEIGHT * 4), 0)
    ImageDraw.Draw(big).polygon([(x * 4, y * 4) for x, y in outline], fill=255)
    mask = big.resize((WIDTH, HEIGHT), Image.LANCZOS)

    # Worn brown towards the edges like the page's own, and a pale torn lip on the left.
    inner = mask.filter(ImageFilter.GaussianBlur(9)).point(lambda v: max(0, (v - 128) * 2))
    paper = Image.composite(paper, Image.blend(paper, Image.new("RGB", paper.size,
            (196, 134, 82)), 0.55), inner)
    lip = Image.new("L", mask.size, 0)
    lip.paste(mask, (0, 0))
    moved = Image.new("L", mask.size, 0)
    moved.paste(mask, (7, 0))
    torn = Image.composite(Image.new("L", mask.size, 0), lip, moved)
    paper.paste((255, 241, 220), mask=torn.point(lambda v: v * 3 // 4))

    # The dark painted line round it that the HUD's other pictures have.
    line = mask.filter(ImageFilter.MaxFilter(7)).filter(ImageFilter.GaussianBlur(0.8))
    slip = Image.new("RGBA", mask.size, EDGE + (0,))
    slip.paste(EDGE + (255,), mask=line)
    slip.paste(paper, mask=mask)
    slip.save(JOURNAL / "objective_slip.png", optimize=True)


if __name__ == "__main__":
    main()
