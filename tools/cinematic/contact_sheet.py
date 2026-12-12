"""Lay the frames from film.gd out as one numbered contact sheet.

The pictures film.gd saves are named film_<seconds>.png, so they sort into
playing order on their own. This puts them in a grid with the second of the
track written on each, which is what you need to see whether the cuts land
where the music does.

    python tools/cinematic/contact_sheet.py <folder of frames> <out.png> \
        [--across 5] [--width 360] [--cue tools/cinematic/cues.txt]

The optional cue file has one "<seconds> <caption>" line per shot; each frame
is captioned with the last cue at or before its time.
"""
from __future__ import annotations

import argparse
import pathlib
import re
import sys

from PIL import Image, ImageDraw, ImageFont

PAD = 10
BAR = 26
BACK = (24, 20, 30)
INK = (242, 236, 228)


def read_cues(path: str | None) -> list[tuple[float, str]]:
    if not path:
        return []
    cues: list[tuple[float, str]] = []
    for line in pathlib.Path(path).read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        when, _, caption = line.partition(" ")
        try:
            cues.append((float(when), caption.strip()))
        except ValueError:
            continue
    return sorted(cues)


def caption_for(when: float, cues: list[tuple[float, str]]) -> str:
    found = ""
    for at, caption in cues:
        if at <= when + 0.001:
            found = caption
        else:
            break
    return found


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("folder")
    ap.add_argument("out")
    ap.add_argument("--across", type=int, default=5)
    ap.add_argument("--width", type=int, default=360)
    ap.add_argument("--cue", default=None)
    args = ap.parse_args()

    frames = sorted(pathlib.Path(args.folder).glob("film_*.png"))
    if not frames:
        print("no film_*.png in %s" % args.folder, file=sys.stderr)
        return 1
    cues = read_cues(args.cue)

    first = Image.open(frames[0])
    cell_w = args.width
    cell_h = round(first.height * cell_w / first.width)
    down = (len(frames) + args.across - 1) // args.across
    sheet = Image.new(
        "RGB",
        (args.across * (cell_w + PAD) + PAD, down * (cell_h + BAR + PAD) + PAD),
        BACK,
    )
    draw = ImageDraw.Draw(sheet)
    try:
        font = ImageFont.truetype("seguisb.ttf", 15)
    except OSError:
        font = ImageFont.load_default()

    for i, frame in enumerate(frames):
        seconds = float(re.search(r"film_([\d.]+)\.png", frame.name).group(1))
        x = PAD + (i % args.across) * (cell_w + PAD)
        y = PAD + (i // args.across) * (cell_h + BAR + PAD)
        sheet.paste(Image.open(frame).resize((cell_w, cell_h), Image.LANCZOS), (x, y))
        label = "%2d.  %5.1fs" % (i + 1, seconds)
        said = caption_for(seconds, cues)
        if said:
            label += "   " + said
        draw.text((x + 2, y + cell_h + 5), label, fill=INK, font=font)

    sheet.save(args.out)
    print("CONTACT SHEET: %s (%d frames)" % (args.out, len(frames)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
