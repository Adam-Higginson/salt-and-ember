"""Paints the great trees' leaf spray and the dappled light under them (#902).

    py tools/props/great_trees_paint.py

leaf_spray.png: a hanging spray of broad leaves; brightness is the paint, alpha the shape.
dapple.png: what the leaves let through, seen from the clearing's Sun. Each patch in PATCHES is a
round of light on the grass (x and z from the clearing's Middle, and how wide), the same list as
CanopyShafts.patches in shrine_wood.tscn: change both together, and SUN and ANGLE with the light.
"""
import math, os, random
from PIL import Image, ImageDraw, ImageFilter, ImageChops

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/placeholder/greatwood")
PATCHES = [(-1.0, 0.4, 2.5), (3.4, -2.6, 1.5), (-4.6, 3.4, 1.7), (2.6, 4.6, 1.9), (-5.4, -2.2, 1.3),
           (7.2, 1.2, 2.0), (-0.8, -6.2, 1.5), (-1.8, 7.6, 1.2), (6.4, -6.0, 1.1), (-8.2, 0.8, 1.2)]
# The Sun's place from Middle, its axes (columns of its basis) and its angle.
SUN = (-6.27, 9.5, -9.02)
AXES = ((-0.82045, 0.0, 0.57171), (0.33621, 0.80881, 0.48248), (-0.46241, 0.58807, -0.66359))
ANGLE = 56.0


def spray():
    n, rnd = 1024, random.Random(4)
    grey, mask = Image.new("L", (n, n), 150), Image.new("L", (n, n), 0)
    leaves = []
    for i in range(46):
        part = i / 45
        reach = rnd.uniform(0.02, 0.37) * (1 - 0.35 * abs(part - 0.4))
        turn = rnd.uniform(0, math.tau)
        x, y = 0.5 + math.cos(turn) * reach, 0.5 + math.sin(turn) * reach * 1.05
        way = math.pi / 2 + (0.5 - x) * 2.4 + rnd.uniform(-.4, .4)
        leaves.append((y, x, way, rnd.uniform(0.075, 0.115)))
    leaves.sort(key=lambda l: -l[0])  # lower ones first, so upper ones shingle over them
    for y, x, way, size in leaves:
        shape = Image.new("L", (n, n), 0)
        pts = []
        for k in range(41):
            t = k / 20 if k <= 20 else (40 - k) / 20
            s = 1 if k <= 20 else -1
            wide = 0.6 * math.sin(math.pi * t ** 0.85) ** 0.8 * (1 - 0.15 * t)
            lx, ly = (t * 2 - 1) * size, s * wide * size
            pts.append(((x + lx * math.cos(way) - ly * math.sin(way)) * n, (y + lx * math.sin(way) + ly * math.cos(way)) * n))
        ImageDraw.Draw(shape).polygon(pts, fill=255)
        tone = rnd.randint(125, 215)
        # A soft edge of shade under each leaf, then the leaf, then one stroke of light down it.
        grey.paste(70, mask=ImageChops.multiply(shape.filter(ImageFilter.GaussianBlur(9)), Image.new("L", (n, n), 170)))
        grey.paste(tone, mask=shape)
        light = Image.new("L", (n, n), 0)
        a = (x - 0.7 * size * math.cos(way) - 0.12 * size * math.sin(way), y - 0.7 * size * math.sin(way) + 0.12 * size * math.cos(way))
        b = (x + 0.75 * size * math.cos(way), y + 0.75 * size * math.sin(way))
        ImageDraw.Draw(light).line([a[0] * n, a[1] * n, b[0] * n, b[1] * n], fill=150, width=int(size * n * 0.2))
        light = ImageChops.multiply(light.filter(ImageFilter.GaussianBlur(7)), shape)
        grey.paste(min(255, tone + 40), mask=light)
        mask = ImageChops.lighter(mask, shape)
    out = Image.merge("RGBA", (grey, grey, grey, mask)).resize((512, 512), Image.LANCZOS)
    out.save(os.path.join(OUT, "leaf_spray.png"))


def dapple():
    n, rnd = 1024, random.Random(9)
    img = Image.new("L", (n, n), 26)
    draw = ImageDraw.Draw(img)
    scale = 1 / math.tan(math.radians(ANGLE))

    def spot(x, z):
        d = (x - SUN[0], -SUN[1], z - SUN[2])
        lx, ly, lz = (sum(a * b for a, b in zip(d, axis)) for axis in AXES)
        if lz > -0.5:
            return None
        return (0.5 + 0.5 * lx / -lz * scale) * n, (0.5 - 0.5 * ly / -lz * scale) * n

    def round_of_light(x, z, wide, tone):
        own = rnd.uniform(0, 6)
        pts = []
        for k in range(36):
            turn = math.tau * k / 36
            r = wide * (1 + 0.16 * math.sin(3 * turn + own) + 0.10 * math.sin(7 * turn + own * 2))
            p = spot(x + r * math.cos(turn), z + r * math.sin(turn))
            if p is None:
                return
            pts.append(p)
        draw.polygon(pts, fill=tone)
    for x, z, wide in PATCHES:
        for _ in range(9):  # crumbs of light round each patch
            turn, far = rnd.uniform(0, 6.28), wide * rnd.uniform(1.15, 1.9)
            round_of_light(x + math.cos(turn) * far, z + math.sin(turn) * far, rnd.uniform(.12, .38), rnd.randint(110, 200))
        round_of_light(x, z, wide, 255)
        for _ in range(8):  # leaves across it
            turn, far = rnd.uniform(0, 6.28), wide * rnd.uniform(.35, .9)
            round_of_light(x + math.cos(turn) * far, z + math.sin(turn) * far, wide * rnd.uniform(.1, .24), 46)
    for _ in range(60):
        round_of_light(rnd.uniform(-12, 12), rnd.uniform(-12, 12), rnd.uniform(.1, .3), rnd.randint(60, 130))
    img = img.filter(ImageFilter.GaussianBlur(2.2))
    Image.merge("RGB", (img, img, img)).save(os.path.join(OUT, "dapple.png"))


spray()
dapple()
