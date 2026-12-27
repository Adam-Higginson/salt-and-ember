"""What otter Nell has on her head besides fur: ears, whiskers and gold hoops."""
import math

import numpy as np

import head as H
from shapes import ellipsoid, join, mesh, mix, noise, only, painted, picture, points_of, rgb, smooth, solid, vec
import bpy

EAR = np.array([83.0, 2.0, 5.0])
SHAPES = ("Basis", "Fcl_EYE_Close", "Fcl_ALL_Joy", "Fcl_ALL_Fun", "Fcl_ALL_Sorrow", "Fcl_ALL_Angry", "Fcl_ALL_Surprised", "Fcl_MTH_A")
ACROSS = 48.0


def ear(p):
    q = p.copy()
    q[..., 0] = np.abs(q[..., 0])
    w = q - vec(*EAR)
    # Round, cupped, and turned a little to the front.
    w = np.stack([w[..., 0], w[..., 1] + 0.30 * w[..., 0], w[..., 2]], -1)
    d = ellipsoid(w, (0, 0, 0), (17.5, 7.5, 17.5))
    d = -join(-d, ellipsoid(w, (1.5, 9.5, -0.5), (11.5, 9.5, 12)), 3)
    return join(d, ellipsoid(w, (-13, -1, -3), (10, 7, 12)), 6)


def ears():
    o = solid(lambda p: ear(H.local(p).astype(np.float32)) / 1000, (-.122, -.028, 1.38), (.122, .028, 1.456), .0011, "Ears")
    only(o)
    m = o.modifiers.new("thin", "DECIMATE")
    m.ratio = 2600 / (2 * len(o.data.polygons))
    bpy.ops.object.modifier_apply(modifier="thin")
    o.data.shade_smooth()
    # Each ear is painted flat, front on the left half and back on the right.
    size = 512
    g = ((np.arange(size) + 0.5) / size - 0.5) * ACROSS
    x, z = np.meshgrid(g, g)
    sheets = []
    for way in (1, -1):
        p = np.stack([x + EAR[0], np.full_like(x, EAR[1] + way * 22 - 0.30 * 0), z + EAR[2]], -1)
        for _ in range(40):
            p[..., 1] -= way * np.clip(ear(p.astype(np.float32)), -2, 2) * 0.7
        p[..., 1] = np.clip(p[..., 1], EAR[1] - 14, EAR[1] + 14)
        sheets.append(p)
    p = np.concatenate(sheets, axis=1)
    e = 0.8
    n = np.stack([ear((p + vec(*(e * d))).astype(np.float32)) - ear((p - vec(*(e * d))).astype(np.float32)) for d in np.eye(3)], -1)
    n /= np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-6)

    def inner(p):
        w = p - EAR
        return smooth(12.5, 7.5, np.hypot(w[..., 0] - 1, w[..., 2])) * smooth(-3, 3, p[..., 1] - EAR[1] + 0.3 * w[..., 0])

    def lie(p, n):
        v = (p - EAR) * [1, 0, 1] + np.array([0.5, 0, 0])
        v = v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-6) + np.array([0.2, -0.3, 0.0])
        v = v - n * (v * n).sum(-1, keepdims=True)
        return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-6)

    def strokes(p):
        w = p - EAR
        a, s = np.arctan2(w[..., 0], w[..., 2]), np.hypot(w[..., 0], w[..., 2])
        side = np.sign(p[..., 1] - EAR[1])
        return 2 * (0.6 * noise(np.stack([np.cos(a) * 9, np.sin(a) * 9, s * 0.10 + side], -1), 1.0, 3)
                    + 0.4 * noise(np.stack([np.cos(a) * 20, np.sin(a) * 20, s * 0.16 + side], -1), 1.0, 8) - 0.5)

    def long(p):
        w = p - EAR
        return np.clip(0.16 + 0.34 * smooth(9, 17, np.hypot(w[..., 0], w[..., 2])), 0, 1) * (1 - 0.65 * inner(p))
    stroke = strokes(p)
    c = np.broadcast_to(rgb("80503a"), p.shape).copy()
    c = mix(c, rgb("a5694a"), 0.55 * smooth(10, 17, np.hypot(p[..., 0] - EAR[0], p[..., 2] - EAR[2])))
    c = mix(c, rgb("c6bab0"), 0.42 * smooth(-4, -15, p[..., 0] - EAR[0]) * smooth(-0.4, 0.6, stroke))
    c = mix(c, rgb("4a2c23"), 0.85 * inner(p)) * (1 + 0.16 * stroke[..., None])
    shade = 1 - 0.45 * inner(p)
    H.maps("otter_ears", p, n, shade, long, strokes, lambda p, s, l: 0.25 * s)
    o.data.materials.append(painted("Fur ears", picture("otter_ears", np.clip(c, 0, 1)), 0.8))
    layer = o.data.uv_layers.new(name="UVMap")
    for f in o.data.polygons:
        back = f.normal[1] > 0
        for k in f.loop_indices:
            q = H.local(np.array(o.data.vertices[o.data.loops[k].vertex_index].co))
            u = (abs(q[0]) - EAR[0]) / ACROSS + 0.5
            layer.data[k].uv = ((np.clip(u, 0.01, 0.99) + back) / 2, np.clip((q[2] - EAR[2]) / ACROSS + 0.5, 0.01, 0.99))
    return o


def whiskers():
    """Long, white and a little unruly. Each stands on the skin, so her smile carries it."""
    rng = np.random.default_rng(11)
    roots, runs = [], []
    for s in (1, -1):
        for i, (ax, az) in enumerate(H.PORES):
            f = H.surface(*H.aim(np.array([ax, 80.0 - 0.3 * ax, az])))
            roots.append(f * [s, 1, 1])
            rise = (az + 37) * 0.060 + rng.uniform(-0.07, 0.07)
            long = (80 + 26 * smooth(22, 42, ax)) * rng.uniform(0.84, 1.12) * (1 - 0.30 * smooth(-37, -45, az))
            runs.append((s, rise, long, rng.uniform(17, 30), rng.uniform(0.34, 0.60)))
    # And two fine ones over each brow.
    for s in (1, -1):
        for ax, az, long in ((21, 24, 24), (25, 27, 19)):
            f = H.surface(*H.aim(np.array([ax, 70.0, az])))
            roots.append(f * [s, 1, 1])
            runs.append((s, 1.0, long, 9.0, 0.5))
    roots = np.array(roots)
    flat = np.stack(H.aim(roots), -1)
    looks = [H.REST] + [dict(H.FIELDS[k]) for k in SHAPES[1:]]
    n = len(roots)
    moved = [H.pose(roots, flat, np.ones(n, bool), np.zeros(n, bool), ["skin"] * n, w) for w in looks]
    points, faces, uvs = [[] for _ in looks], [], []
    steps, sides = 10, 4
    for i, (s, rise, long, drop, ahead) in enumerate(runs):
        way = np.array([s * 1.0, ahead, rise])
        way /= np.linalg.norm(way)
        base = len(points[0])
        for k in range(steps + 1):
            t = k / steps
            off = way * long * t + np.array([-s * 3.0 * t * t, -24 * t * t * (long / 80), -drop * t ** 2.1])
            # It rides over the fur of her cheek and never dips into it.
            for _ in range(6 if k and long > 40 else 0):
                q = (roots[i] + off).astype(np.float32)[None]
                short = 1.0 + 11.0 * float(smooth(0.0, 0.45, t)) - float(H.skull(q)[0])
                if short <= 0:
                    break
                out = np.array([float((H.skull(q + d) - H.skull(q - d))[0]) for d in np.eye(3, dtype=np.float32)])
                off = off + out / max(np.linalg.norm(out), 1e-6) * short
            r = 0.60 * (1 - t) ** 0.75 + 0.07
            for m in range(sides):
                b = m / sides * math.tau
                ring = r * np.array([0, math.cos(b), math.sin(b)])
                for w, look in enumerate(moved):
                    points[w].append(look[i] - way * 1.5 + off + ring)
                uvs.append((t, (i + 0.5) / n))
            if k:
                for m in range(sides):
                    a, b = base + (k - 1) * sides + m, base + (k - 1) * sides + (m + 1) % sides
                    faces.append((a, b, b + sides, a + sides) if s > 0 else (b, a, a + sides, b + sides))
    o = mesh("Whiskers", H.world(np.array(points[0])), faces)
    layer = o.data.uv_layers.new(name="UVMap")
    for lp in o.data.loops:
        layer.data[lp.index].uv = uvs[lp.vertex_index]
    o.data.materials.append(painted("Whisker white", picture("otter_whisker", np.broadcast_to(rgb("f3ece0"), (4, 4, 3))), 0.5))
    for name, pts in zip(SHAPES, points):
        key = o.shape_key_add(name=name)
        key.data.foreach_set("co", H.world(np.array(pts)).astype(np.float32).ravel())
    return o


def hoops():
    points, faces, uvs = [], [], []
    around, tube = 40, 10
    for s in (1, -1):
        base = len(points)
        for i in range(around + 1):
            a = i / around * math.tau
            # Thickest at the bottom, as a hoop hammered from one wire is.
            r = 1.45 + 1.45 * (0.5 - 0.5 * math.cos(a)) ** 1.2
            for j in range(tube + 1):
                b = j / tube * math.tau
                out = 9.2 + r * math.cos(b)
                points.append((s * (91.2 + 0.32 * out * math.sin(a) + r * 0.9 * math.sin(b)), 7.5 + 0.94 * out * math.sin(a) - r * 0.3 * math.sin(b), -19.0 + out * math.cos(a)))
                uvs.append((i / around, j / tube))
        for i in range(around):
            for j in range(tube):
                a = base + i * (tube + 1) + j
                q = (a, a + 1, a + tube + 2, a + tube + 1)
                faces.append(q if s > 0 else q[::-1])
    o = mesh("Hoops", H.world(np.array(points)), faces)
    layer = o.data.uv_layers.new(name="UVMap")
    for lp in o.data.loops:
        layer.data[lp.index].uv = uvs[lp.vertex_index]
    # Old gold: rubbed bright where it is handled, brown in the dips.
    u, v = np.meshgrid((np.arange(512) + .5) / 512, (np.arange(128) + .5) / 128)
    p = np.stack([np.cos(u * math.tau) * 7, np.sin(u * math.tau) * 7, np.cos(v * math.tau) * 1.2], -1)
    dip = noise(p, 0.55, 2) * 0.6 + noise(p, 1.7, 4) * 0.4
    c = mix(np.broadcast_to(rgb("c8923c"), p.shape), rgb("6e4522"), 0.50 * smooth(0.52, 0.85, dip))
    c = mix(c, rgb("e8bf6a"), 0.40 * smooth(0.48, 0.15, dip))
    o.data.materials.append(painted("Brass hoops", picture("otter_brass", c), 0.35))
    return o


def build():
    return ears(), whiskers(), hoops()
