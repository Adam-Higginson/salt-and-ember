"""Lays a rehearsal's frames out in order as one labelled strip, so the motion can be read.

    python tools/rehearsal/strip.py OUT_DIR NAME [--scale 0.4] [--columns 8]

Reads OUT_DIR/frames_NAME.txt (written by the rehearsal room) and writes
OUT_DIR/strip_NAME.png. Needs Pillow.
"""
import os
import sys

from PIL import Image, ImageDraw

args = sys.argv[1:]
scale, columns = 0.4, 8
for flag, kind in (("--scale", float), ("--columns", int)):
    if flag in args:
        at = args.index(flag)
        value = kind(args[at + 1])
        del args[at:at + 2]
        if flag == "--scale":
            scale = value
        else:
            columns = value
folder, name = args[0], args[1]
with open(os.path.join(folder, "frames_%s.txt" % name)) as listed:
    frames = [line.strip() for line in listed if line.strip()]
tiles = []
for frame in frames:
    path = os.path.join(folder, frame + ".png")
    if not os.path.exists(path):
        continue
    tile = Image.open(path).convert("RGB")
    tile = tile.resize((int(tile.width * scale), int(tile.height * scale)), Image.LANCZOS)
    ImageDraw.Draw(tile).text((6, 4), frame.replace(name + "_", "", 1), fill=(255, 255, 255),
                              stroke_width=2, stroke_fill=(0, 0, 0))
    tiles.append(tile)
if not tiles:
    sys.exit("no frames found for " + name)
width, height = tiles[0].size
rows = (len(tiles) + columns - 1) // columns
page = Image.new("RGB", (columns * width, rows * height), (30, 30, 30))
for number, tile in enumerate(tiles):
    page.paste(tile, ((number % columns) * width, (number // columns) * height))
out = os.path.join(folder, "strip_%s.png" % name)
page.save(out)
print("wrote", out, page.size)
