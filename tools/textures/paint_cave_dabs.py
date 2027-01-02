"""Paints the brush marks the cave rock is laid on with (#1180): py tools/textures/paint_cave_dabs.py

A tile of flat, square-ended strokes, big ones first and small ones on top.
R is the tone of the paint, G a finer, wandering roughness for chipped edges,
B how near a stroke's own edge is, where a loaded brush leaves a ridge.
"""
import math
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SIZE = 1024
OUT = "assets/placeholder/textures/terrain/cave_dabs.webp"
random.seed(1180)
rng = np.random.default_rng(1180)


def clouds(power, seed):
    """Smooth noise that tiles, from 0 to 1."""
    made = np.random.default_rng(seed).normal(size=(SIZE, SIZE))
    f = np.fft.fftfreq(SIZE)[:, None] ** 2 + np.fft.fftfreq(SIZE)[None, :] ** 2
    f[0, 0] = 1.0
    made = np.real(np.fft.ifft2(np.fft.fft2(made) / f ** (power / 2)))
    made -= made.min()
    return made / made.max()


def stroke(x, y, long, wide, turn):
    """A stroke with a ragged end and a slight bow."""
    line = []
    bow = random.uniform(-0.18, 0.18) * wide
    for side in (-1, 1):
        for i in range(5):
            t = (i / 4 * 2 - 1) * side
            fray = random.uniform(-0.12, 0.12) * wide
            line.append((t * long / 2 + (random.uniform(-0.1, 0.1) * long if abs(t) == 1 else 0),
                         side * wide / 2 + fray + bow * (1 - t * t)))
    c, s = math.cos(turn), math.sin(turn)
    return [(x + a * c - b * s, y + a * s + b * c) for a, b in line]


def lay(tone, ridge, points, value):
    xs, ys = [p[0] for p in points], [p[1] for p in points]
    for dx in (-SIZE, 0, SIZE):
        for dy in (-SIZE, 0, SIZE):
            if max(xs) + dx < 0 or min(xs) + dx > SIZE or max(ys) + dy < 0 or min(ys) + dy > SIZE:
                continue
            at = [(x + dx, y + dy) for x, y in points]
            tone.polygon(at, fill=value)
            ridge.polygon(at, fill=0)
            ridge.line(at + [at[0]], fill=255, width=2)


big = clouds(1.7, 7)
lean = clouds(3.4, 8)
tone = Image.new("L", (SIZE, SIZE), 128)
ridge = Image.new("L", (SIZE, SIZE), 0)
paint, edge = ImageDraw.Draw(tone), ImageDraw.Draw(ridge)
for long, wide, count, stray in ((250, 120, 260, 0.16), (150, 64, 620, 0.2), (84, 34, 900, 0.26),
                                 (46, 16, 700, 0.34)):
    for _ in range(count):
        x, y = random.uniform(0, SIZE), random.uniform(0, SIZE)
        here = big[int(y) % SIZE, int(x) % SIZE]
        turn = (lean[int(y) % SIZE, int(x) % SIZE] - 0.5) * 3.2 + 0.5 + random.gauss(0, 0.3)
        value = 0.5 + (here - big.mean()) * 1.5 + random.gauss(0, stray * 0.5)
        size = random.uniform(0.7, 1.3)
        lay(paint, edge, stroke(x, y, long * size, wide * size, turn), int(np.clip(value, 0.04, 0.96) * 255))


def soften(image, by):
    wide = Image.new("L", (SIZE * 3, SIZE * 3))
    for i in range(9):
        wide.paste(image, (i % 3 * SIZE, i // 3 * SIZE))
    return wide.filter(ImageFilter.GaussianBlur(by)).crop((SIZE, SIZE, SIZE * 2, SIZE * 2))


chips = np.clip(clouds(1.35, 9) * 0.6 + np.asarray(soften(tone, 2)) / 255.0 * 0.4, 0, 1)
low, high = np.percentile(chips, (1, 99))
chips = np.clip((chips - low) / (high - low), 0, 1)
made = Image.merge("RGB", (soften(tone, 1.1), Image.fromarray((chips * 255).astype(np.uint8)), soften(ridge, 1.2)))
made.save(OUT, quality=92)
