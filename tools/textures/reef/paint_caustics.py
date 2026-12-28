"""Paints the net of light that waves throw on the seabed (#1143), by sending light through them.

    py tools/textures/reef/paint_caustics.py assets/placeholder/reef/caustics.png

A tiling patch of ripples bends 9 million rays; where they land close together it is bright. That
gives the real shape (bright cusps, dark cells) rather than noise that looks a bit like it.
"""
import sys
import numpy as np
from PIL import Image

N, RAYS = 512, 3072
rng = np.random.default_rng(11)
k = np.fft.fftfreq(N) * N
kx, ky = np.meshgrid(k, k)
r = np.hypot(kx, ky)
layers = []
for band, width, depth in ((5.0, 1.6, 1.0), (7.5, 2.2, 0.72)):
    shape = np.exp(-((r - band) / width) ** 2)
    f = np.fft.fft2(rng.normal(size=(N, N))) * shape
    h = np.fft.ifft2(f).real
    gx, gy = np.fft.ifft2(f * 1j * kx).real, np.fft.ifft2(f * 1j * ky).real
    scale = depth * 0.013 / np.hypot(gx, gy).std()
    u, v = np.meshgrid(np.arange(RAYS) / RAYS, np.arange(RAYS) / RAYS)
    from scipy.ndimage import map_coordinates
    at = np.stack([v.ravel() * N, u.ravel() * N])
    dx = map_coordinates(gx, at, order=1, mode="wrap") * scale
    dy = map_coordinates(gy, at, order=1, mode="wrap") * scale
    px, py = (u.ravel() + dx) % 1.0 * N, (v.ravel() + dy) % 1.0 * N
    lit = np.zeros((N, N))
    ix, iy = px.astype(int), py.astype(int)
    fx, fy = px - ix, py - iy
    for ox, oy, w in ((0, 0, (1 - fx) * (1 - fy)), (1, 0, fx * (1 - fy)), (0, 1, (1 - fx) * fy), (1, 1, fx * fy)):
        np.add.at(lit, ((iy + oy) % N, (ix + ox) % N), w)
    lit /= lit.mean()
    # Kept in 0..1 with its mean at a quarter, so the shader can multiply by four and average one.
    layers.append(np.clip(lit * 0.25, 0, 1) ** 0.75)
image = np.stack([layers[0], layers[1], layers[0] * 0 ], -1)
Image.fromarray((image * 255).astype("uint8")).save(sys.argv[1])
print("caustics", [round(float(l.mean()), 3) for l in layers])
