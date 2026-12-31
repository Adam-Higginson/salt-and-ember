"""Cuts the painted wings out of the model sheet Codex painted, for build.py.

    py tools/props/bay_creatures/cut_wings.py <sheet.png> assets/placeholder/bay_life
"""
import sys
from collections import deque

import numpy as np
from PIL import Image, ImageFilter

SHEET, OUT = sys.argv[1:3]
# left, top, right, bottom: the left wings of each creature seen from above.
CUTS = {"kingfisher": (736, 90, 908, 196), "dragonfly": (756, 560, 921, 680), "butterfly": (748, 794, 924, 998)}


def cut(name, box):
    art = Image.open(SHEET).convert("RGB").crop(box)
    rgb = np.asarray(art).astype(int)
    back = np.median(np.concatenate([rgb[0], rgb[-1], rgb[:, 0]]), 0)
    plain = np.abs(rgb - back).max(-1) < 15
    # Only the paper that can be reached from the edge, so pale panes inside a wing stay.
    out = np.zeros(plain.shape, bool)
    queue = deque((y, x) for y in range(plain.shape[0]) for x in range(plain.shape[1])
                  if (y in (0, plain.shape[0] - 1) or x == 0) and plain[y, x])
    for spot in queue:
        out[spot] = True
    while queue:
        y, x = queue.popleft()
        for j, i in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
            if 0 <= j < plain.shape[0] and 0 <= i < plain.shape[1] and plain[j, i] and not out[j, i]:
                out[j, i] = True
                queue.append((j, i))
    keep = ~out
    keep[:2] = keep[-2:] = False
    keep[:, :2] = False
    # Colours run out past the edge, so no paper shows round a wing.
    spread, known = rgb.astype(float), keep.copy()
    for _ in range(12):
        total, count = np.zeros_like(spread), np.zeros(known.shape)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            near = np.roll(known, (dy, dx), (0, 1))
            total += np.roll(spread, (dy, dx), (0, 1)) * near[..., None]
            count += near
        fresh = ~known & (count > 0)
        spread[fresh] = total[fresh] / count[fresh][:, None]
        known |= fresh
    size = (art.width * 3, art.height * 3)
    colour = Image.fromarray(spread.astype(np.uint8)).resize(size, Image.LANCZOS)
    alpha = Image.fromarray((keep * 255).astype(np.uint8)).resize(size, Image.BICUBIC)
    colour.putalpha(alpha.filter(ImageFilter.GaussianBlur(1.6)))
    colour.save(f"{OUT}/{name}_wing.png")


for name, box in CUTS.items():
    cut(name, box)
