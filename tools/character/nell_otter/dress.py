"""Otter Nell's own cardigan: human Nell's, stitch for stitch, in a rust that has been
washed a few hundred times, and painted finer because the camera comes closer to her."""
import numpy as np

import wardrobe as W
from shapes import fbm, mix, noise, rgb, smooth

light, bake = W.light, W.bake


def paint(p, n):
    _, h = W.knit(p)
    c = W.wool("87392a", p, h)
    c = mix(c, rgb("4f1d16"), 0.32 * smooth(0.0, -0.9, n[..., 2]))
    c = mix(c, rgb("a65a40"), 0.30 * smooth(0.2, 0.9, n[..., 2]))
    # Paler where it has rubbed: elbows, cuffs, and the tops of the cables.
    worn = smooth(0.45, 0.75, fbm(p, 9, 3)) * smooth(0.45, 0.95, h)
    c = mix(c, rgb("b4735a"), 0.30 * worn)
    c = c * (0.95 + 0.10 * noise(p, 900))[..., None]
    return mix(c, rgb("431a14"), smooth(-0.004, -0.007, W.cardigan_plain(p)) * 0.6)


def under(p, n):
    """The shirt, but her own rust where the cardigan covers it, right up to the shoulder:
    leaning or reaching creases the wool at the armpit, and cream would show through."""
    e, _ = W.edge_of(p)
    covered = np.maximum(smooth(0.000, 0.003, e) * (p[..., 2] < 1.262), smooth(0.098, 0.108, np.abs(p[..., 0])))
    wool = rgb("6b2a1f") * (0.94 + 0.12 * noise(p, 400))[..., None]
    return mix(W.shirt_paint(p, n), wool, covered)


def cuff(p):
    """Her blouse's cuff, turned back once, showing below the wool at each wrist."""
    x, y, z = np.abs(p[..., 0]), p[..., 1], p[..., 2] - 1.186
    round_ = np.arctan2(z, y)
    big = 0.0440 + 0.0013 * np.sin(round_ * 3 + 0.7) + 0.0008 * np.sin(round_ * 7 + x * 60) + 0.05 * (x - 0.55)
    away = np.hypot(y * 1.04, z)
    inner = np.maximum(np.abs(away - big) - 0.0016, np.abs(x - 0.530) - 0.0335)
    fold = np.maximum(np.abs(away - big - 0.0034) - 0.0018, np.abs(x - 0.532) - 0.0320)
    return -W.melt(-np.minimum(inner, fold), np.full_like(x, 0.02), 0.002)


def cuff_paint(p, n):
    x = np.abs(p[..., 0])
    c = mix(np.broadcast_to(rgb("ecdcbf"), p.shape), rgb("d2bd9a"), 0.7 * smooth(0.4, 0.75, fbm(p * np.array([0.4, 1, 1], dtype=np.float32), 60)))
    c = mix(c, rgb("a8926f"), 0.55 * np.exp(-((x - 0.5585) / 0.0009) ** 2) * (noise(p, 700) > 0.42))
    return mix(c, rgb("8d6f52"), 0.75 * smooth(0.546, 0.530, x))


def build():
    W.cardigan_paint, W.under_cardigan = paint, under
    # The wool keeps human Nell's count: any finer and thinning folds slivers over, dark slits in it.
    W.light = lambda o, count, *rest: light(o, {2600: 3400, 900: 1400}.get(count, count), *rest)

    def with_cuffs(highs, low, name, wide, **how):
        for s in (1, -1):
            lo, hi = sorted((s * 0.490, s * 0.572))
            made = W.fine("Cuff", cuff, (lo, -0.056, 1.130), (hi, 0.056, 1.242), 0.0012, cuff_paint)
            highs, low = highs + [made], W.join([low, light(made, 1100)], "Cardigan")
        return bake(highs, low, "otter_cardigan", 3072, **how)
    W.bake = with_cuffs
    made = W.cardigan_top()
    # Under the arms the shirt is well inside, or a swinging arm pushes it through the wool.
    # Only there: lower down it has to stay right behind the cardigan's edge.
    for v in made.data.vertices:
        x, y, z = abs(v.co.x), v.co.y, v.co.z
        if x > 0.070 and y < 0.03 and float(W.shirt_plain(np.array(v.co, dtype=np.float32)[None], False)[0]) < 0.004:
            high = float(smooth(1.26, 1.21, z)) * float(smooth(1.07, 1.14, z))
            v.co.y += 0.022 * float(smooth(0.070, 0.095, x)) * high
            v.co.x *= 1 - 0.14 * float(smooth(0.080, 0.100, x)) * high
