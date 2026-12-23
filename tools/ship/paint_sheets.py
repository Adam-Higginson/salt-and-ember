"""Carve and paint the sheets the Salt and Ember is made of.

    py tools/ship/paint_sheets.py [timber metal cloth rope]

Each material is carved first, as a height in metres, and everything else comes
from the carving, so light and paint agree. Two pictures for each:

    <name>_relief.png  the carving as a normal map
    <name>_paint.png   red: how light the brushwork is (half is the body colour)
                       green: how open the surface is (black in seams and cracks)
                       blue: worn edges, and where paint wears through
                       alpha: where old paint or salt lies in patches

There is no colour here: the materials beside the model say what colour the
dark, middle and light of each paint are, for the ghost and for the kept ship.

The timber sheet is 4 m square, boards running across it. ROWS is shared with
make_salt_and_ember.py, which gives every face the row nearest its real width.
"""
from math import pi, tau
from pathlib import Path
import sys

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

OUT = Path(__file__).resolve().parents[2] / "assets/placeholder/ship"
WIDE = 4.0
ROWS = [.45] * 3 + [.34] * 3 + [.22] * 4 + [.11] * 3
END = .42  # end grain fills what's left, in tiles this long


def noise(r, x, y, cx, cy, wx, wy):
    """Soft noise in blobs of cx by cy metres, repeating every wx by wy."""
    nx, ny = max(1, round(wx / cx)), max(1, round(wy / cy))
    field = r.normal(size=(ny, nx))
    a, b = x / wx * nx, y / wy * ny
    i, j = np.floor(a).astype(int), np.floor(b).astype(int)
    s, t = a - i, b - j
    s, t = s * s * (3 - 2 * s), t * t * (3 - 2 * t)
    p, q, m, n = i % nx, (i + 1) % nx, j % ny, (j + 1) % ny
    return (1 - t) * ((1 - s) * field[m, p] + s * field[m, q]) + t * ((1 - s) * field[n, p] + s * field[n, q])


def soft(x, lo, hi):
    t = np.clip((x - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


def save(name, height, tone, wear, patch, size, cavity=None, strength=1.0, blur=3.0):
    """Turn a carving and its brushwork into the two pictures."""
    n = height.shape[0]
    metre = size / n
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) / (2 * metre)
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) / (2 * metre)
    k = strength * 2.0
    normal = np.dstack((-dx * k, dy * k, np.ones_like(dx)))
    normal /= np.linalg.norm(normal, axis=2, keepdims=True)
    Image.fromarray((normal * 127.5 + 127.5).round().astype(np.uint8)).save(OUT / f"{name}_relief.png", optimize=True)
    if cavity is None:
        around = gaussian_filter(height, blur * .004 / metre, mode="wrap")
        cavity = 1 - soft((around - height) * 1000, .1, 2.2)
    four = np.dstack((tone, cavity, wear, patch))
    Image.fromarray((np.clip(four, 0, 1) * 255).round().astype(np.uint8), "RGBA").save(OUT / f"{name}_paint.png", optimize=True)
    print(name, n, "steepest", round(float(np.abs(dy).max() * k), 2))


def plank(r, x, v, w, knots, hewn):
    """One board's carving and paint: x along it, v across it, w wide (metres)."""
    q = v / w
    # The grain runs along the board, wandering, and parts round the knots.
    flow = v + .012 * noise(r, x, v, 1.0, .2, WIDE, 4) + .003 * noise(r, x, v, .33, .06, WIDE, 4)
    lump = np.zeros_like(x)
    ringed = np.zeros_like(x)
    for u0, v0, size in knots:
        dx = (x - u0 + WIDE / 2) % WIDE - WIDE / 2
        dy = v - v0
        d2 = (dx * .42) ** 2 + dy ** 2
        flow = flow - dy * size ** 2 * 1.5 / (d2 + size ** 2 * .55)
        d = np.sqrt((dx * .72) ** 2 + dy ** 2) / size * (1 + .1 * noise(r, x, v, .03, .03, WIDE, 4))
        inside = 1 - soft(d, .75, 1.0)
        lump += inside * .0016 - np.exp(-((d - 1.0) / .22) ** 2) * .0016 * (.6 + .5 * noise(r, x, v, .02, .02, WIDE, 4))
        ringed = np.maximum(ringed, inside * (.55 + .45 * np.cos(d * 15)))
    broad = noise(r, x, flow, .5, .05, WIDE, 4)
    grain = noise(r, x, flow, .3, .013, WIDE, 4)
    groove = np.clip(-noise(r, x, flow, .24, .0085, WIDE, 4) - .8, 0, 2)
    hair = noise(r, x, flow, .16, .0045, WIDE, 4)
    h = .0028 * (1 - (2 * q - 1) ** 2) + lump
    h += .0009 * broad + .00042 * grain - .0009 * groove + .00012 * hair
    if hewn:  # flats left by the adze, in overlapping scoops
        h += .0022 * np.abs(noise(r, x, v, .17, .13, WIDE, 4)) ** .8
    # Splits run with the grain and close at both ends.
    crack = np.zeros_like(x)
    for _ in range(r.integers(1, 4)):
        long, at, across = r.uniform(.22, .6), r.uniform(0, WIDE), w * r.uniform(.15, .85)
        t = ((x - at + WIDE / 2) % WIDE - WIDE / 2) / long
        thick = r.uniform(.0018, .0036) * min(1, w / .2) * np.clip(1 - (2 * t) ** 2, 0, 1) ** .7
        jag = .0025 * noise(r, x, v * 0, .045, 1, WIDE, 4)
        off = np.abs(flow - across + jag)
        crack = np.maximum(crack, np.where(thick > 0, 1 - soft(off, thick * .6, thick * .6 + .0022), 0) * soft(thick, 0, .0012))
    h -= .006 * crack
    # The seam: edges rounded over, never quite straight.
    edge = np.minimum(v, w - v) + .0022 * noise(r, x, v, .16, .1, WIDE, 4) + .0012 * noise(r, x, v, .05, .1, WIDE, 4)
    round_ = min(.013, w * .1)
    h -= .0075 * (1 - soft(edge, -.001, round_)) ** 1.6
    # Paint: a quiet middle in large soft patches, then strokes laid with the grain.
    pool = noise(r, x, v, .55, .11, WIDE, 4)
    lay = noise(r, x + .1 * noise(r, x, v, .3, .05, WIDE, 4), flow, .21, .021, WIDE, 4)
    thin = noise(r, x, flow, .15, .0095, WIDE, 4)
    t = .5 + .1 * pool + .075 * np.tanh(1.5 * lay) + .025 * thin
    t += .04 * np.tanh(grain * 1.2) - .07 * np.clip(groove, 0, 1) - .24 * ringed - .02 * hair
    t = t - .3 * crack
    broken = soft(noise(r, x, v, .17, .06, WIDE, 4) + .5 * noise(r, x, v, .05, .03, WIDE, 4), -.55, .35)
    rim = soft(edge, round_ * .35, round_ * .8) * (1 - soft(edge, round_ * 1.1, round_ * 2.1 + .003)) * broken
    frayed = noise(r, x, v, .5, .16, WIDE, 4) + .55 * noise(r, x, flow, .2, .02, WIDE, 4) + .3 * hair
    open_ = (1 - .92 * crack) * (1 - .4 * np.clip(groove, 0, 1)) * (.2 + .8 * soft(edge, -.001, round_ * .8))
    return h, t, rim, soft(frayed, -1.3, 1.3), open_


def timber(n=2048):
    r = np.random.default_rng(8)
    y, x = (np.mgrid[:n, :n] + .5) * WIDE / n
    parts = [np.zeros((n, n)) for _ in range(5)]
    top = 0.0
    for i, w in enumerate(ROWS):
        lo, hi = round(top / WIDE * n), round((top + w) / WIDE * n)
        knots = [(r.uniform(0, 4), w * r.uniform(.25, .75), min(.034, w * .13) * r.uniform(.7, 1.15))
                 for _ in range([2, 0, 1, 1, 0, 2, 1, 0, 1, 0, 0, 1, 0][i])]
        made = plank(r, x[lo:hi], y[lo:hi] - top, w, knots, i == 3)
        for whole, bit in zip(parts, made):
            whole[lo:hi] = bit
        top += w
    # End grain: rings about an off-centre heart, with checks running out from it.
    lo = round(top / WIDE * n)
    px, py = x[lo:], y[lo:] - top
    tile = np.minimum(np.floor(px / .4), 9).astype(int)
    cx, cy = r.uniform(.1, .3, 10)[tile], r.uniform(-.06, .16, 10)[tile]
    a, b = px - tile * .4 - cx, py - cy
    d = np.hypot(a, b) + .006 * noise(r, px, py, .08, .08, WIDE, 4)
    ring = np.cos(d * tau / .014 + 2 * noise(r, px, py, .1, .1, WIDE, 4))
    turn = np.arctan2(b, a)
    check = np.zeros_like(d)
    for k in range(5):
        way = r.uniform(-pi, pi, 10)[tile]
        off = np.abs((turn - way + pi) % tau - pi) * d
        check = np.maximum(check, (1 - soft(off, .001, .004)) * soft(d, .01, .05) * (1 - soft(d, .12, .3)))
    parts[0][lo:] = .0007 * ring - .005 * check
    parts[1][lo:] = .4 + .07 * ring + .08 * noise(r, px, py, .1, .1, WIDE, 4) - .3 * check
    parts[3][lo:] = .5
    parts[4][lo:] = 1 - .85 * check - .12 * (ring < -.3)
    height, tone, wear, patch, open_ = parts
    save("timber", height, tone, wear, patch, WIDE, open_)


def metal(n=1024, size=2.0):
    """Beaten and brushed: shallow dents of all sizes, scratches, pits, and
    broad soft patches where hands and weather have been."""
    r = np.random.default_rng(5)
    y, x = (np.mgrid[:n, :n] + .5) * size / n
    dents = -np.abs(noise(r, x, y, .07, .06, size, size)) ** 1.5 - .5 * np.abs(noise(r, x, y, .033, .035, size, size)) ** 1.5
    pits = soft(noise(r, x, y, .014, .014, size, size), 2.3, 3)
    broad = noise(r, x, y, .3, .2, size, size)
    brushed = noise(r, x + .02 * noise(r, x, y, .1, .1, size, size), y, .16, .012, size, size)
    h = .0013 * dents + .0014 * broad - .0009 * pits + .00012 * brushed
    tone = .52 + .13 * np.tanh(broad) + .05 * np.tanh(1.4 * brushed)
    wear = soft(noise(r, x, y, .13, .05, size, size) + .4 * brushed, 1.2, 2.2)
    patch = soft(noise(r, x, y, .34, .2, size, size) + .5 * noise(r, x, y, .04, .04, size, size), -1.2, 1.2)
    save("metal", h, tone, wear, patch, size, 1 - .6 * pits - .25 * soft(-dents, .6, 2), 1.0)


def cloth(n=1024, size=2.4):
    """Sewn cloths .6 m wide with raised seams running along it, and a loose weave."""
    r = np.random.default_rng(6)
    y, x = (np.mgrid[:n, :n] + .5) * size / n
    v = (y % .6) - .3
    seam = np.exp(-((np.abs(v) - .29) / .012) ** 2)
    stitch = np.exp(-((np.abs(v) - .268) / .0035) ** 2) * soft(np.sin(x * tau / .04), -.2, .3)
    fold = noise(r, x, y, .8, .09, size, size) + .6 * noise(r, x, y, .3, .2, size, size)
    slub = noise(r, x, y, .1, .0047, size, size) + noise(r, x, y, .0047, .1, size, size)
    h = .004 * fold + .0028 * seam + .0002 * slub - .0016 * stitch
    tone = .52 + .09 * np.tanh(fold) + .07 * noise(r, x, y, .28, .07, size, size) + .03 * slub + .06 * seam - .25 * stitch
    patch = soft(noise(r, x, y, .5, .2, size, size) + .4 * noise(r, x, y, .08, .08, size, size), -1.2, 1.2)
    beside = np.exp(-((np.abs(v) - .262) / .01) ** 2)
    save("cloth", h, tone, seam * .5, patch, size, 1 - .45 * beside - .3 * stitch, .8)


def rope(n=512):
    """Three strands laid over each other; one turn of the lay each way."""
    r = np.random.default_rng(7)
    y, x = (np.mgrid[:n, :n] + .5) / n
    a = (y * 3 + x * 3) % 1
    strand = np.sqrt(np.clip(1 - (2 * a - 1) ** 2, 0, 1))
    fibre = noise(r, (x - y) % 1, a, .5, .07, 1, 1)
    h = (.045 * strand + .0025 * fibre)
    tone = .3 + .3 * strand + .07 * fibre + .05 * noise(r, x, y, .25, .25, 1, 1)
    save("rope", h, tone, soft(strand, .9, 1) * .5, soft(noise(r, x, y, .3, .3, 1, 1), -1.2, 1.2), 1.0, .15 + .85 * soft(strand, .1, .75), 1.2)


if __name__ == "__main__":
    for make in (timber, metal, cloth, rope):
        if len(sys.argv) < 2 or make.__name__ in sys.argv[1:]:
            make()
