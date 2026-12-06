"""Lays photographs from the character comparison stage out as one labelled sheet.

    python tools/vroid/sheet.py SHOTS_DIR OUT.png ROW [ROW ...] [--scale 0.5]

Each ROW is a comma-separated list of picture names in SHOTS_DIR (without
.png); a name that isn't there leaves a gap. Needs Pillow.
"""
import os
import sys

from PIL import Image, ImageDraw

args = sys.argv[1:]
scale = 0.5
if "--scale" in args:
    at = args.index("--scale")
    scale = float(args[at + 1])
    del args[at:at + 2]
folder, out, rows = args[0], args[1], [row.split(",") for row in args[2:]]
tiles, size = {}, None
for row in rows:
    for name in row:
        path = os.path.join(folder, name + ".png")
        if not os.path.exists(path):
            continue
        tile = Image.open(path).convert("RGB")
        tile = tile.resize((int(tile.width * scale), int(tile.height * scale)), Image.LANCZOS)
        ImageDraw.Draw(tile).text((6, 4), name, fill=(255, 255, 255), stroke_width=2, stroke_fill=(0, 0, 0))
        tiles[name], size = tile, tile.size
page = Image.new("RGB", (max(len(row) for row in rows) * size[0], len(rows) * size[1]), (30, 30, 30))
for down, row in enumerate(rows):
    for across, name in enumerate(row):
        if name in tiles:
            page.paste(tiles[name], (across * size[0], down * size[1]))
page.save(out)
print("wrote", out, page.size)
