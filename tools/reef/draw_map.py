"""Draws the annotated map of the reef (#1143) from its real heights and what is really set out on it.

	py tools/reef/draw_map.py GROUND.f32 OUT.png
"""
import math
import re
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

S = 9          # pixels a metre
X0, X1, Z0, Z1 = -84, 84, -124, 72
g = np.fromfile(sys.argv[1], dtype=np.float32).reshape(768, 512)
z, x = np.mgrid[Z0:Z1:1 / S, X0:X1:1 / S]
from scipy.ndimage import map_coordinates
h = map_coordinates(g, [(z + 128) * 2, (x + 128) * 2], order=1)
stops = [(-170, (6, 10, 28)), (-60, (9, 20, 52)), (-30, (15, 44, 92)), (-16, (24, 84, 130)), (-9, (40, 128, 160)),
         (-4, (92, 188, 190)), (-1, (196, 226, 200)), (0, (238, 224, 186)), (1.5, (176, 178, 122)), (12, (128, 142, 92)),
         (30, (150, 140, 124)), (60, (196, 184, 172))]
rgb = np.stack([np.interp(h, [s[0] for s in stops], [s[1][i] for s in stops]) for i in range(3)], -1)
gz, gx = np.gradient(h, 1 / S)
light = np.clip(1.0 + (gx * .5 + gz * .6) * -.35, .62, 1.3)[..., None]
im = Image.fromarray(np.clip(rgb * light, 0, 255).astype("uint8"))
d = ImageDraw.Draw(im, "RGBA")


def at(px, pz):
    return ((px - X0) * S, (pz - Z0) * S)


def font(size, bold=False):
    return ImageFont.truetype("C:/Windows/Fonts/" + ("segoeuib.ttf" if bold else "segoeui.ttf"), size)


for depth in (-3, -12, -20, -40):   # contour lines
    edge = (h > depth) & (np.roll(h, 1, 0) <= depth) | (h > depth) & (np.roll(h, 1, 1) <= depth)
    edge[:2] = edge[:, :2] = False
    for py, px in zip(*np.nonzero(edge)):
        if (px + py) // 5 % 2:
            im.putpixel((int(px), int(py)), (225, 240, 245))

text = open("scenes/prototype/intro/reef_garden.tscn", encoding="utf-8").read()
COLOURS = {"rock": (92, 74, 84, 235), "coral": (240, 128, 92, 190), "kelp": (196, 176, 60, 200),
           "eel": (112, 186, 92, 200), "stone_lantern": (255, 200, 90, 255), "other": (230, 215, 190, 230)}
for block in text.split("[node ")[1:]:
    where = re.search(r"position = Vector3\(([-\d.]+), ([-\d.]+), ([-\d.]+)\)", block)
    what = re.search(r'piece = "(\w+)"', block) or re.search(r'pieces = PackedStringArray\("(\w+)"', block)
    if not where or not what:
        continue
    px, pz = at(float(where[1]), float(where[3]))
    kind = next((k for k in COLOURS if what[1].startswith(k)), "other")
    across = re.search(r"across = Vector2\(([-\d.]+), ([-\d.]+)\)", block)
    if across:
        ax, az = float(across[1]) * S * .8, float(across[2]) * S * .8
        c = COLOURS[kind][:3] + (62,)
        d.ellipse([px - ax, pz - az, px + ax, pz + az], fill=c)
    else:
        size = float((re.search(r"scale = Vector3\(([-\d.]+)", block) or [0, 1])[1])
        r = {"rock_arch": 26, "rock_spire": 13, "stone_lantern": 7, "cave_roof": 0, "barnacles": 0}.get(what[1], 9) * size
        d.ellipse([px - r, pz - r, px + r, pz + r], fill=COLOURS[kind], outline=(255, 255, 255, 90))


def route(points, colour, wide=5, dash=16):
    points = [at(*p) for p in points]
    for a, b in zip(points, points[1:]):
        n = max(int(math.dist(a, b) / dash), 1)
        for i in range(n):
            t, u = i / n, (i + .58) / n
            d.line([a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[0] + (b[0] - a[0]) * u,
                    a[1] + (b[1] - a[1]) * u], fill=colour, width=wide)
    a, b = points[-2], points[-1]
    w = math.atan2(b[1] - a[1], b[0] - a[0])
    d.polygon([b, (b[0] - 20 * math.cos(w - .45), b[1] - 20 * math.sin(w - .45)),
               (b[0] - 20 * math.cos(w + .45), b[1] - 20 * math.sin(w + .45))], fill=colour)


MAIN, LOW, HIGH = (255, 236, 150, 255), (150, 235, 255, 255), (255, 170, 200, 255)
route([(37.8, 3), (33, -6), (28.6, -13.5), (24, -21), (16, -29), (13, -36), (4, -42), (0, -53), (-9, -63), (-13, -78)], MAIN)
route([(37.8, 3), (44, -9), (47, -22), (52, -27), (42, -38), (30, -46), (20, -58)], LOW)
route([(17, 5), (17, -6), (16, -16), (9, -25), (-2, -32), (-10, -38), (-22, -30), (-34, -24)], HIGH)
route([(16, -16), (10, -12), (6, -6), (2.9, 3.8), (4.2, 17.6)], (170, 255, 170, 255))
route([(-34, -22), (-47, -12), (-58, 6), (-65, 24), (-61, 38), (-53, 34)], HIGH)
route([(20, -27), (13, -33), (6, -39), (0, -44)], (255, 200, 90, 255), 4, 10)

# The boundary: where the water starts to turn you.
for a in range(0, 360, 2):
    way = np.array([math.cos(math.radians(a)), math.sin(math.radians(a))])
    r = 30.0
    while r < 150:
        q = np.array([0, 5.0]) + way * r
        i, j = int((q[1] + 128) * 2), int((q[0] + 128) * 2)
        if not (0 <= i < 768 and 0 <= j < 512) or g[i, j] < -34:
            break
        r += 1
    q = at(*(np.array([0, 5.0]) + way * (r + 20)))
    d.ellipse([q[0] - 3, q[1] - 3, q[0] + 3, q[1] + 3], fill=(255, 255, 255, 130))

n, small = font(21, True), font(17)
LABELS = [((37.8, 7), "Jetty", "Leap from the end: 2.7 m under it", 1), ((28.6, -13.5), "The gate", "first arch, 7 m", 1),
          ((16, -16), "The garden", "3.6 m, the brightest coral", -1), ((8.6, -39.2), "Second arch", "15 m, in the ravine", 1),
          ((-2, -43), "The drowned landing", "discovery: a stair into nothing, 6 to 17 m", -1),
          ((-34, -22), "The quiet pool", "13.5 m, dark and still", -1), ((53, -28), "The lost boat", "10.5 m, kelp round it", 1),
          ((5, -5), "Under the falls", "cave, 7 m, to the breathing hole", -1), ((4.2, 17.6), "Thrown up here", "shortcut: sea to hill, 9 m up", 1),
          ((-9, -63), "The last gate", "21 m, the lip", -1), ((-16, -86), "The great chain", "from 44 m down, out of sight", -1),
          ((28, -31), "The crest", "2 to 5 m, thickest coral", 1), ((26, -55), "The slope", "ridges and sand channels", 1),
          ((-62, 37), "The west gate", "to the back of the beach", -1), ((-10, -36), "The table", "5.5 m, spires round it", -1),
          ((46, -12), "The sand road", "kelp both sides, 5 to 9 m", 1), ((-19.5, 4), "The beach", "wade in", -1)]
for (px, pz), name, note, side in LABELS:
    a = at(px, pz)
    w = max(d.textlength(name, n), d.textlength(note, small)) + 16
    left = a[0] + 26 if side > 0 else a[0] - 26 - w
    left = min(max(left, 4), im.width - w - 4)
    d.line([a, (left if side > 0 else left + w, a[1])], fill=(255, 255, 255, 220), width=2)
    d.rounded_rectangle([left, a[1] - 25, left + w, a[1] + 25], 7, fill=(12, 24, 40, 205))
    d.text((left + 8, a[1] - 25), name, font=n, fill=(255, 244, 214))
    d.text((left + 8, a[1] + 0), note, font=small, fill=(205, 226, 232))
KEY = [(MAIN, "From the jetty to the edge"), (LOW, "The sand road, round the east"),
       (HIGH, "The heights and the west"), ((170, 255, 170, 255), "The hidden way home"), ((255, 200, 90, 255), "Where the lantern fish lead"),
       ((255, 255, 255, 200), "Dots: currents turn you back"), ((240, 128, 92, 255), "Coral"),
       ((196, 176, 60, 255), "Kelp"), ((112, 186, 92, 255), "Seagrass"), ((255, 180, 60, 255), "Lantern")]
d.rounded_rectangle([12, 12, 372, 62 + 30 * len(KEY)], 10, fill=(12, 24, 40, 215))
d.text((26, 18), "The Living Reef", font=font(26, True), fill=(255, 244, 214))
for i, (c, words) in enumerate(KEY):
    d.rectangle([28, 66 + i * 30, 58, 76 + i * 30], fill=c)
    d.text((70, 58 + i * 30), words, font=small, fill=(225, 236, 240))
d.line([im.width - 130, im.height - 40, im.width - 130 + 10 * S, im.height - 40], fill=(255, 255, 255, 255), width=4)
d.text((im.width - 130, im.height - 72), "10 m", font=small, fill=(255, 255, 255))
d.text((im.width - 130, 16), "North is up", font=small, fill=(255, 255, 255))
im.save(sys.argv[2])
print(im.size)
