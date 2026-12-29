"""Paints the leaves, petals and tie cloth of Tess's kitchen garden (#1154).

    py tools/props/tess_leaves.py

One picture, four cells across and four down, each a leaf standing on its stalk. Everything is
drawn here from sums, so it is ours. tools/props/tess_garden.py lays the leaves on by cell.
"""
import math
import os

import numpy as np
from PIL import Image, ImageFilter

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "placeholder", "crops", "tess")
N = 512
Y, X = np.mgrid[0:N, 0:N]
# Across from the midrib, -1 to 1, and up from the stalk, 0 to 1.
U = (X + .5) / N * 2 - 1
V = 1 - (Y + .5) / N
luck = np.random.default_rng(7)


def cloud(size, stretch=1):
    """Soft blotches from -1 to 1. Stretched, they are brush strokes."""
    small = luck.random((max(2, size // stretch), size)) * 255
    im = Image.fromarray(small.astype("uint8")).resize((N, N), Image.BICUBIC)
    return np.asarray(im) / 127.5 - 1


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return a + (b - a) * t[..., None]


def rgb(code):
    return np.array([int(code[i:i + 2], 16) for i in (0, 2, 4)], float)


def leaf(half, dark, mid, light, vein, ribs=6, lean=.55, frill=0.0):
    """[half] answers how wide the leaf is at each height."""
    wide = half(V)
    if frill:
        wide = wide * (1 + frill * (np.sin(V * 46 + np.sign(U) * 1.3) * .5 + np.sin(V * 83 + U) * .3))
    inside = step(0, .012, wide - np.abs(U))
    edge = np.abs(U) / np.maximum(wide, .02)
    # Lighter to the tip and on one side of every rib, the way a gouache leaf is laid in.
    climb = (V - (np.abs(U) * 1.05) ** 1.35 * lean) * ribs
    side = climb - np.floor(climb)
    tone = .40 + .30 * V + .05 * (side - .5) - .16 * step(.72, 1, edge) + .07 * np.sign(U)
    tone += .13 * cloud(9) + .09 * cloud(46, 5)
    a = mix(np.broadcast_to(dark, (N, N, 3)), mid, step(.05, .5, tone))
    a = mix(a, light, step(.5, 1, tone))
    rib = step(.05, .0, np.abs(side - .5) * .17 + .012 * edge) * step(1.0, .35, edge) * .5
    rib = np.maximum(rib, step(.030, .008, np.abs(U) * (1 + V)))
    a = mix(a, vein, rib * .5)
    return a, inside


def over(under, top):
    (a, m), (b, n) = under, top
    return mix(a, b, n), np.maximum(m, n)


def turned(cell, at, angle, size):
    """A cell drawn small and turned, its stalk standing at [at]."""
    a, m = cell
    im = Image.fromarray(np.dstack([np.clip(a, 0, 255), m * 255]).astype("uint8"), "RGBA")
    s = max(2, int(N * size))
    im = im.resize((s, s), Image.LANCZOS)
    sheet = Image.new("RGBA", (s * 2, s * 2))
    sheet.paste(im, (s // 2, 0))
    sheet = sheet.rotate(-math.degrees(angle), Image.BICUBIC, center=(s, s))
    page = Image.new("RGBA", (N, N), (*[int(c) for c in a[N // 2, N // 2]], 0))
    page.alpha_composite(sheet.crop((0, 0, s * 2, s * 2)).crop(
            (max(0, s - int(at[0] * N)), max(0, s - int(at[1] * N)), s * 2, s * 2)),
            (max(0, int(at[0] * N) - s), max(0, int(at[1] * N) - s)))
    b = np.asarray(page).astype(float)
    return b[..., :3], b[..., 3] / 255


def heart(v):
    # Two round shoulders, then a long drawn tip.
    t = np.clip((v - .30) / .70, 0, 1)
    round_ = np.sqrt(np.clip(1 - (np.clip(.30 - v, 0, .30) / .30) ** 2, 0, 1))
    notch = step(.10, .0, v) * step(.34, .0, np.abs(U)) * 1.2
    return .93 * np.where(v < .30, round_, (1 - t ** 1.45) ** 1.12) - notch


def oval(v):
    return .62 * np.sin(np.clip(v, 0, 1) ** .8 * math.pi) ** .8


def leaflet(v):
    return .50 * np.sin(np.clip(v, 0, 1) ** .75 * math.pi) ** .85 * (1 + .20 * (np.mod(v * 7, 1) - .5))


def frond(v):
    return np.clip(.10 + .92 * np.clip(v, 0, 1) ** .62 * np.clip((1.02 - v) * 5, 0, 1) ** .5, 0, .96)


bean = leaf(heart, rgb("2c4a17"), rgb("5f8a24"), rgb("a9c23f"), rgb("c6d86a"), 6)
basil = leaf(oval, rgb("24451a"), rgb("4c7d25"), rgb("93b53a"), rgb("b4cb5e"), 7)
one = leaf(leaflet, rgb("26431a"), rgb("4a7426"), rgb("8aa938"), rgb("a9bf58"), 7)
tomato = (np.broadcast_to(rgb("4a7426"), (N, N, 3)).astype(float), np.zeros((N, N)))
stalk = step(.022, .012, np.abs(U)) * step(.86, .8, V)
tomato = (tomato[0], stalk)
for at, angle, size in (((.5, .84), 1.35, .34), ((.5, .84), -1.25, .33), ((.5, .62), 1.15, .43), ((.5, .60), -1.1, .44),
                        ((.5, .40), .85, .38), ((.5, .39), -.8, .38), ((.5, .46), 0, .46)):
    tomato = over(tomato, turned(one, at, angle, size))
lettuce = leaf(frond, rgb("56801f"), rgb("9cbb34"), rgb("dbe272"), rgb("eef0a8"), 5, .8, .09)
ruby = leaf(frond, rgb("35101f"), rgb("7a2036"), rgb("bd5358"), rgb("d8937c"), 5, .8, .10)
chard = leaf(oval, rgb("1e3f1a"), rgb("3f7024"), rgb("7fa238"), rgb("b0303c"), 6)

# A daisy seen from above, and one crumpled poppy petal.
R, A = np.hypot(U, V * 2 - 1), np.arctan2(V * 2 - 1, U)
rays = .80 + .14 * np.abs(np.cos(A * 6.5)) ** .5
daisy = mix(np.broadcast_to(rgb("fbf6e6"), (N, N, 3)), rgb("cfc7c6"), step(.55, .2, R) * .7 + .3 * step(.4, .0, np.abs(np.cos(A * 6.5))))
daisy = mix(daisy, rgb("eeb32c"), step(.29, .25, R))
daisy = mix(daisy, rgb("a8661a"), step(.12, .29, R) * step(.30, .28, R) * .5)
daisy = (daisy, step(0, .02, rays - R))
poppy = mix(np.broadcast_to(rgb("8c1412"), (N, N, 3)), rgb("d8301c"), step(.1, .95, V + .16 * cloud(30, 5)))
poppy = mix(poppy, rgb("26121b"), step(.24, .10, V))
poppy = (poppy, step(0, .02, np.clip(.22 + .95 * V ** .6, 0, .94) * np.clip((1 - V) * 7, 0, 1) ** .45 - np.abs(U)))

# Tess's old apron red, block-printed with a trail of cream leaves: across is U, along is V.
cloth = mix(np.broadcast_to(rgb("742a2e"), (N, N, 3)), rgb("9a4342"), .5 + .3 * cloud(7) + .16 * cloud(60, 1))
printed = np.zeros((N, N))
# Worked out in metres of cloth, a fifth across and two thirds long, so the leaves aren't stretched.
wide, down = U * .10, V * .66
for k in range(4):
    foot = .035 + k * .160
    stem = .010 * np.sin((down - foot) * 28)
    printed = np.maximum(printed, step(.0030, .0012, np.abs(wide - stem)) * step(.068, .062, np.abs(down - foot - .062)))
    for j in range(4):
        for s in (-1, 1) if j < 3 else (0,):
            tilt = s * .85
            mid = foot + .030 + j * .034 + abs(s) * .010
            du, dv = wide - stem - s * .024, down - mid - (0 if s else -.002)
            along, across = du * math.sin(tilt) + dv * math.cos(tilt), du * math.cos(tilt) - dv * math.sin(tilt)
            printed = np.maximum(printed, step(1, .70, (along / .024) ** 2 + (across / (.0100 - .16 * along)) ** 2))
printed = np.maximum(printed, step(.0032, .0014, np.abs(np.abs(wide) - .083)))
cloth = mix(cloth, rgb("dcb7a0"), printed * np.clip(.46 + .34 * cloud(38) + .22 * cloud(9, 4), .08, .75))
# Years of sun and salt: bleached in patches and along its free end, and thin at the folds.
cloth = mix(cloth, rgb("b87d72"), np.clip(.20 + .34 * cloud(11, 3) + .30 * (1 - V) ** 2, 0, .55))
cloth = mix(cloth, rgb("5e2226"), np.clip(.5 * cloud(16, 7) - .12, 0, .35))
worn = np.minimum(1 - np.abs(U), np.minimum(V, 1 - V) * 2) - .035 - .05 * cloud(60) - .06 * np.clip(cloud(19, 6), 0, 1)
cloth = (cloth, step(0, .02, worn))

plain = (np.full((N, N, 3), 255.0), np.ones((N, N)))
CELLS = [bean, tomato, lettuce, ruby, basil, chard, daisy, poppy, cloth, one, plain, plain, plain, plain, plain, plain]
page = Image.new("RGBA", (N * 4, N * 4))
for i, (a, m) in enumerate(CELLS):
    # The colour runs on under the clear part, or the edges go dark where they blur.
    solid = (a * (m[..., None] > .6)).sum((0, 1)) / max(1, (m > .6).sum())
    full = np.where(m[..., None] > .5, a, solid)
    page.paste(Image.fromarray(np.dstack([np.clip(full, 0, 255), np.clip(m, 0, 1) * 255]).astype("uint8"), "RGBA"),
               (i % 4 * N, i // 4 * N))
page.save(os.path.join(OUT, "leaves.webp"), quality=92, exact=True)
print("LEAVES", page.size)
