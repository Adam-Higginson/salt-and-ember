"""Paints the supper page as it stands before you've heard of everything on it (#1036).

    py tools/art/supper_pages.py

assets/journal/supper.png is the whole list. This rubs out the herring, the spice or both,
and leaves the rest of the page where it is, so nothing already written moves when a line
is added. Change the whole page and run it again; don't paint on what it makes.
"""
import os

import numpy as np
from PIL import Image, ImageFilter

HERE = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "journal")
# Left, top, right, bottom of each line's writing.
HERRING = (44, 490, 724, 568)
SPICE = (44, 622, 426, 698)
# Bare paper to take the grain from, and the thyme's tip that reaches up beside the spice.
BARE = (830, 560)
SPRIG = (366, 683, 446, 700)
EDGE = 7


def rub_out(page, box, keep=None):
    left, top, right, bottom = box
    height, width = bottom - top, right - left
    grain = page[BARE[1]:BARE[1] + height, BARE[0]:BARE[0] + width]
    soft = Image.fromarray(grain.astype(np.uint8)).filter(ImageFilter.GaussianBlur(20))
    grain = grain - np.asarray(soft, dtype=float)
    # The colour of the paper just above and just below, carried across.
    above = np.median(page[top - 5:top], axis=(0, 1))
    below = np.median(page[bottom:bottom + 5], axis=(0, 1))
    down = np.linspace(0, 1, height)[:, None, None]
    paper = above * (1 - down) + below * down + grain
    mask = np.zeros((height, width))
    mask[EDGE:-EDGE, EDGE:-EDGE] = 255
    mask = np.asarray(Image.fromarray(mask.astype(np.uint8)).filter(
        ImageFilter.GaussianBlur(EDGE / 2)), dtype=float)[:, :, None] / 255
    if keep is not None:
        mask = mask.copy()
        mask[max(keep[1] - top, 0):, max(keep[0] - left, 0):] = 0
    page[top:bottom, left:right] = page[top:bottom, left:right] * (1 - mask) + paper * mask


def main():
    whole = np.asarray(Image.open(os.path.join(HERE, "supper.png")).convert("RGB"), dtype=float)
    for name, lines in {"supper_thyme": (HERRING, SPICE), "supper_no_spice": (SPICE,),
                        "supper_no_herring": (HERRING,)}.items():
        page = whole.copy()
        for line in lines:
            rub_out(page, line, SPRIG if line is SPICE else None)
        Image.fromarray(page.clip(0, 255).astype(np.uint8)).save(
            os.path.join(HERE, name + ".png"), optimize=True)


if __name__ == "__main__":
    main()
