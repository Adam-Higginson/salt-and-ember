"""Paints the terrain's sand (#905): warm, softly rippled, with brush strokes in a few
close tones and a scatter of broken shell. Seamless. Height goes in the alpha, as
Terrain3D wants, and roughness in the normal map's.

    py tools/textures/paint_sand.py
"""
import numpy as np
from PIL import Image

OUT = "assets/placeholder/textures/terrain/sand_%s.webp"
SIZE = 2048
rng = np.random.default_rng(905)


def noise(size, low, high, stretch=1.0, power=1.0):
    """Seamless noise with waves between low and high to a tile, longer across."""
    fy = np.fft.fftfreq(size)[:, None] * size
    fx = np.fft.fftfreq(size)[None, :] * size * stretch
    f = np.hypot(fx, fy)
    band = (f >= low) & (f <= high)
    spectrum = np.fft.fft2(rng.standard_normal((size, size)))
    out = np.fft.ifft2(spectrum * band / np.maximum(f, 1) ** power).real
    return out / out.std()


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


y, x = np.mgrid[0:SIZE, 0:SIZE] / SIZE
bend = noise(SIZE, 1, 5) * 0.030
patch = smooth(-1.4, 0.7, noise(SIZE, 1, 4))
# Ripples the sea left: soft on one side, steeper on the other, wandering.
phase = (y + bend) * 11
wave = np.sin(2 * np.pi * phase + 0.6 * np.sin(2 * np.pi * phase))
ripple = wave * (0.25 + 0.75 * patch)
grain = noise(SIZE, 30, 160, 2.0, 0.6)
stroke = noise(SIZE, 5, 30, 3.5, 0.8)

shade = np.array([176, 138, 112.0])
body = np.array([219, 184, 142.0])
light = np.array([241, 212, 168.0])
tone = 0.5 + 0.20 * ripple + 0.13 * stroke + 0.035 * grain
# A few flat steps with soft edges, as a brush would leave them.
steps = tone * 5
tone = 0.45 * tone + 0.55 * (np.floor(steps) + smooth(0.3, 0.7, steps % 1)) / 5
tone = np.clip(tone, 0, 1)[..., None]
colour = np.where(tone < 0.5, shade + (body - shade) * tone * 2,
                  body + (light - body) * (tone * 2 - 1))
height = 0.5 + 0.17 * ripple + 0.02 * stroke

# Shell and pebble, small and few, never on the seam.
for i in range(90):
    cx, cy = rng.uniform(0.02, 0.98, 2) * SIZE
    r = rng.uniform(4, 11)
    turn = rng.uniform(0, np.pi)
    x0, x1 = int(cx - 16), int(cx + 17)
    y0, y1 = int(cy - 16), int(cy + 17)
    gy, gx = np.mgrid[y0:y1, x0:x1]
    u = (gx - cx) * np.cos(turn) + (gy - cy) * np.sin(turn)
    v = -(gx - cx) * np.sin(turn) + (gy - cy) * np.cos(turn)
    d = np.hypot(u / r, v / (r * rng.uniform(0.5, 0.85)))
    inside = 1 - smooth(0.8, 1.05, d)
    tint = [np.array(c, float) for c in ([247, 232, 214], [222, 158, 138], [150, 134, 142])][
        rng.choice(3, p=[0.5, 0.2, 0.3])]
    lit = 1.0 - 0.16 * smooth(-0.6, 0.9, (gy - cy) / r)
    part = colour[y0:y1, x0:x1]
    colour[y0:y1, x0:x1] = part + (tint * lit[..., None] - part) * inside[..., None]
    height[y0:y1, x0:x1] += inside * 0.12

height = np.clip(height, 0, 1)
rgba = np.dstack([np.clip(colour, 0, 255), height * 255]).astype(np.uint8)
Image.fromarray(rgba, "RGBA").save(OUT % "albedo", quality=92, method=6)

small = np.asarray(Image.fromarray((height * 65535).astype(np.uint16)).convert("F").resize(
    (1024, 1024), Image.BOX)) / 65535
dx = (np.roll(small, -1, 1) - np.roll(small, 1, 1)) * 14
dy = (np.roll(small, -1, 0) - np.roll(small, 1, 0)) * 14
n = np.dstack([-dx, dy, np.ones_like(dx)])
n /= np.linalg.norm(n, axis=2, keepdims=True)
rough = np.full(small.shape, 0.88)
Image.fromarray((np.dstack([n * 0.5 + 0.5, rough]) * 255).astype(np.uint8), "RGBA").save(
    OUT % "normal", quality=92, method=6)
print("painted")
