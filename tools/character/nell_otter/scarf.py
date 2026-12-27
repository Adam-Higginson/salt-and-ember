"""Otter Nell's headscarf: a square of faded indigo linen, hemmed and starred by
hand, drawn over her crown, behind her ears, and knotted at her nape.

The cloth is painted laid flat, as cloth is made (X across, Y to the front, in
millimetres from the middle of her crown), so the weave runs straight and the
stitches keep their size however it is draped."""
import math

import numpy as np

import head as H
from shapes import ellipsoid, fbm, join, limb, mesh, mix, noise, only, painted, picture, points_of, rgb, smooth, solid, vec
import bpy

MID = np.array([0.0, -20.0, -5.0])
SIDE = 360.0
KNOT_AT = 156.0
#       azimuth, how far down from the crown the hem lies, in degrees
HEM = ((0, 58.5), (22, 60), (42, 65.5), (58, 73), (72, 77), (90, 77), (104, 84), (120, 104), (140, 125), (156, 131), (180, 131))
TAILS = (  # bones run root to tip along each
    dict(long=88.0, wide=16.0, way=(0.84, -0.50, 0.02), hang=56.0, at=(148.0, 24.0), twist=0.35),
    dict(long=74.0, wide=14.0, way=(0.52, -0.82, -0.12), hang=54.0, at=(-148.0, 24.0), twist=-0.45))
PATCH = np.array([155.0, -215.0])
JOINTS = 4


def hem(a):
    """Degrees down from the crown to the hem, at azimuth a (degrees, 0 in front)."""
    t = np.array(HEM, dtype=float)
    a = np.abs((np.asarray(a, dtype=float) + 180) % 360 - 180)
    out = sum(np.interp(np.abs(a + k), t[:, 0], t[:, 1]) * w for k, w in ((-8, .2), (-4, .2), (0, .2), (4, .2), (8, .2)))
    return out


def way_of(a, down):
    a, down = np.radians(a), np.radians(down)
    return np.stack([np.sin(a) * np.sin(down), np.cos(a) * np.sin(down), np.cos(down)], -1)


def reach(d):
    """How far out her head is from MID, looking along d."""
    t = np.full(d.shape[:-1], 60.0)
    for _ in range(40):
        t = t - H.skull((MID + d * t[..., None]).astype(np.float32)) * 0.85
    return t


def inside(p):
    """Millimetres in under the hem (negative: out in the open), for points on her head."""
    v = p - MID
    r = np.linalg.norm(v, axis=-1)
    down = np.degrees(np.arccos(np.clip(v[..., 2] / r, -1, 1)))
    return np.radians(hem(np.degrees(np.arctan2(v[..., 0], v[..., 1]))) - down) * r


def folds(d):
    """The gathers: drawn in to the knot behind, and to where the hem catches over each ear."""
    out = 0.0
    for at, down, lines, tall, wide, seed in ((KNOT_AT, 124, 10.0, 6.6, 1.75, 1.0), (70, 72, 7.0, 4.6, 0.85, 4.0), (-70, 72, 7.0, 4.6, 0.85, 7.0)):
        k = way_of(at, down)
        e1 = np.cross([0, 0, 1.0], k)
        e1 /= np.linalg.norm(e1)
        e2 = np.cross(k, e1)
        far = np.arccos(np.clip(d @ k, -1, 1))
        turn = np.arctan2(d @ e2, d @ e1)
        wander = turn + 0.35 * np.sin(far * 2.3 + seed)
        # Folds are broad backs with narrow valleys between them.
        wave = np.sqrt(np.sin(wander * lines / 2 + seed) ** 2 + 0.05)
        wave = 0.7 * (2 * wave - 1) + 0.3 * np.sin(wander * lines * 1.7 + seed * 3)
        out = out + tall * wave * smooth(wide, wide * 0.30, far) * smooth(0.02, 0.22, far)
    return out


def tail(t, across, which, lift=0.0):
    """A point on a loose end: t from the knot to the tip, across -1 to 1."""
    w = TAILS[which]
    way = np.array(w["way"]) / np.linalg.norm(w["way"])
    out = np.array([0.35, -0.93, 0.1])
    side = np.cross(way, out)
    side /= np.linalg.norm(side)
    out = np.cross(side, way)
    t, across = np.asarray(t, dtype=float), np.asarray(across, dtype=float)
    half = tail_half(t, w)
    turn = w["twist"] * t
    a = np.cos(turn)[..., None] * side + np.sin(turn)[..., None] * out
    b = np.cos(turn)[..., None] * out - np.sin(turn)[..., None] * side
    # Creased down the middle where it leaves the knot, cupped towards the tip.
    crease = 5.0 * np.exp(-t * 3.0) * (0.45 - np.abs(across)) + 2.4 * smooth(0.2, 1, t) * across ** 2 + 1.6 * np.sin(t * 5 + which * 2) * across
    return (KNOT + way * (4 + w["long"] * t)[..., None] + np.array([0, 0, -1.0]) * (w["hang"] * t ** 2)[..., None]
            + a * (half * across)[..., None] + b * (crease + lift)[..., None])


def tail_half(t, w):
    return w["wide"] * np.maximum(0.27 + 0.73 * smooth(0.0, 0.50, t), 0) * (1 - np.clip((t - 0.58) / 0.42, 0, 1) ** 1.25) + 0.25


KNOT = MID + way_of(KNOT_AT, 129.0) * (float(reach(way_of(KNOT_AT, 129.0)[None])[0]) + 10.0)


def drape(rows_of, cols):
    """Where the cloth lies at a fraction of the way from the crown to the hem."""
    a, t = np.meshgrid(cols, rows_of)
    down = hem(a) * t
    d = way_of(a, down)
    r = reach(d)
    # Laid over fur, drawn snug at the hem, with a little ease in it above.
    gone = (1 - t) * np.radians(hem(a)) * r
    ease = 2.6 + 5.5 * smooth(0, 34, gone) * (0.65 + 0.35 * smooth(20, 90, np.abs(a)))
    r = r + ease + folds(d) * smooth(0, 14, gone) + 0.35 * folds(d) * smooth(14, 0, gone)
    return d, r, a


def build():
    cols = np.linspace(-180, 180, 151)
    main = np.r_[0.0, np.linspace(0.06, 0.955, 27)]
    span = np.radians(hem(cols)) * 88.0
    d, r, a = drape(main, cols)
    shape = MID + d * r[..., None]
    # The hem: turned under, rolled and stitched, thicker than the rest.
    rows, tees = [*shape], [np.full(len(cols), t) for t in main]
    for back, lift in ((8.5, 0.15), (7.2, 0.75), (4.4, 0.85), (1.5, 0.95), (0.3, 0.35), (-0.4, -0.7), (0.2, -1.9), (2.0, -2.4), (9.0, -2.2)):
        t = 1 - back / span
        dd, rr, _ = drape_row(t, cols)
        rows.append(MID + dd * (rr + lift)[:, None])
        tees.append(1 - np.maximum(back, 0) / span)
    points = np.concatenate(rows)
    n = len(cols)
    long = np.radians(hem(cols)) * 92.0
    flat = np.concatenate([np.stack([np.sin(np.radians(cols)) * long * t, np.cos(np.radians(cols)) * long * t], -1) for t in tees])
    faces, tags = [], ["cap"] * len(points)
    for i in range(len(rows) - 1):
        for j in range(n - 1):
            q = (i * n + j, (i + 1) * n + j, (i + 1) * n + j + 1, i * n + j + 1)
            faces.append(q)
    # The loose ends, two faces and an edge.
    P, F, T = [*points], [*flat], tags
    for which, w in enumerate(TAILS):
        ts, xs = np.linspace(0, 1, 15), np.linspace(-1, 1, 9)
        grid = {}
        for face, lift in ((0, 0.75), (1, -0.75)):
            for i, t in enumerate(ts):
                for j, x in enumerate(xs):
                    thin = 0.35 if abs(x) == 1 or i == 14 else 1.0
                    grid[face, i, j] = len(P)
                    P.append(tail(t, x, which, lift * thin * (1.35 if 0.7 < abs(x) < 1 else 1)))
                    F.append((w["at"][0] + x * float(tail_half(t, w)), w["at"][1] + t * w["long"]))
                    T.append((which, t))
        for face in (0, 1):
            for i in range(14):
                for j in range(8):
                    q = [grid[face, i, j], grid[face, i, j + 1], grid[face, i + 1, j + 1], grid[face, i + 1, j]]
                    faces.append(q if face == 0 else q[::-1])
        for i in range(14):
            for j in (0, 8):
                q = [grid[0, i, j], grid[0, i + 1, j], grid[1, i + 1, j], grid[1, i, j]]
                faces.append(q if j == 0 else q[::-1])
    o = mesh("Scarf", H.world(np.array(P)), faces)
    knot = tie()
    layer = o.data.uv_layers.new(name="UVMap")
    F = np.array(F)
    for lp in o.data.loops:
        layer.data[lp.index].uv = tuple(F[lp.vertex_index] / SIDE + [0.5, 240 / SIDE])
    # Outward faces, whichever way each piece was wound.
    for group in ("Head", *["Scarf_%d_%d" % (w, j) for w in (0, 1) for j in range(JOINTS)]):
        o.vertex_groups.new(name=group)
    for i, tag in enumerate(T):
        if tag == "cap":
            o.vertex_groups["Head"].add([i], 1.0, "REPLACE")
            continue
        which, t = tag
        at = t * (JOINTS - 1)
        k = min(int(at), JOINTS - 2)
        o.vertex_groups["Scarf_%d_%d" % (which, k)].add([i], 1 - (at - k), "REPLACE")
        if at > k:
            o.vertex_groups["Scarf_%d_%d" % (which, k + 1)].add([i], at - k, "REPLACE")
    colour, form = cloth(shape, main, cols)
    H.write("otter_scarf_form", form)
    o.data.materials.append(painted("Cloth scarf", picture("otter_scarf", colour), 0.85))
    knot.data.materials.append(o.data.materials[0])
    knot.vertex_groups.new(name="Head").add(list(range(len(knot.data.vertices))), 1.0, "REPLACE")
    only(o)
    knot.select_set(True)
    bpy.ops.object.join()
    o.data.shade_smooth()
    return o


def drape_row(t, cols):
    down = hem(cols) * t
    d = way_of(cols, down)
    r = reach(d)
    return d, r + 2.4 + 0.35 * folds(d), cols


def tie():
    """The knot: the cloth wound once round itself, with the two ends drawn through."""
    a, b = (np.array(w["way"]) / np.linalg.norm(w["way"]) for w in TAILS)

    def shape(p):
        q = p - KNOT
        d = ellipsoid(q, (0, 0, 0), (10.5, 8.5, 10.5))
        # The band over the top, and the bunched cloth running in and out.
        band = np.hypot(np.hypot(q[..., 1] * 1.0, q[..., 0] * 0.55 + q[..., 2] * 0.85) - 9.0, (q[..., 0] * 0.85 - q[..., 2] * 0.55) * 0.55) - 3.4
        d = join(d, band, 2.5)
        for way in (a, b):
            d = join(d, limb(q, (0, 0, 0), tuple(way * 15), 6.0, 4.0), 4)
        inward = MID - KNOT
        inward = inward / np.linalg.norm(inward)
        for lean in ((-0.9, 0.35, 0.55), (0.75, 0.4, 0.6)):
            way = np.array(lean) + inward * 0.35
            d = join(d, limb(q, (0, 0, 0), tuple(way / np.linalg.norm(way) * 21), 7.0, 4.0), 5)
        run = np.arctan2(q[..., 2], q[..., 0])
        return d + 0.75 * np.sin(run * 7 + q[..., 1] * 0.35) * smooth(3, 9, np.linalg.norm(q, axis=-1))
    lo, hi = H.world(KNOT + [-30, 26, -28]), H.world(KNOT + [30, -24, 28])
    o = solid(lambda p: shape(H.local(p).astype(np.float32)) / 1000, tuple(np.minimum(lo, hi)), tuple(np.maximum(lo, hi)), .0011, "Knot")
    only(o)
    m = o.modifiers.new("thin", "DECIMATE")
    m.ratio = 2200 / (2 * len(o.data.polygons))
    bpy.ops.object.modifier_apply(modifier="thin")
    layer = o.data.uv_layers.new(name="UVMap")
    for lp in o.data.loops:
        q = H.local(np.array(o.data.vertices[lp.vertex_index].co)) - KNOT
        layer.data[lp.index].uv = ((PATCH[0] + q[0] * 0.8 + q[1] * 0.3) / SIDE + 0.5, (PATCH[1] + q[2] * 0.8 + 240) / SIDE)
    return o


def cloth(shape, main, cols):
    """The linen laid flat: its colour (alpha: where thread stands on it), and its form
    (normal in red and green, hollows in blue, how thin and worn it is in alpha)."""
    n = H.WIDE
    g = (np.arange(n) + 0.5) / n * SIDE
    X, Y = np.meshgrid(g - 180, g - 240)
    a = np.degrees(np.arctan2(X, Y))
    s = np.hypot(X, Y)
    t = s / (np.radians(hem(a)) * 92.0)
    # Where on her head each bit of cloth lies, so stitches and stars keep their size.
    i = np.clip(np.interp(t, main, np.arange(len(main))), 0, len(main) - 1.001)
    j = np.clip((a + 180) / 360 * (len(cols) - 1), 0, len(cols) - 1.001)
    i0, j0 = i.astype(int), j.astype(int)
    fi, fj = (i - i0)[..., None], (j - j0)[..., None]
    P = (shape[i0, j0] * (1 - fi) * (1 - fj) + shape[i0 + 1, j0] * fi * (1 - fj) + shape[i0, j0 + 1] * (1 - fi) * fj + shape[i0 + 1, j0 + 1] * fi * fj)
    on_cap = t < 1.02
    flat = np.stack([X, Y, 0 * X], -1)
    # Linen: every thread its own thickness and tone, over and under.
    pitch = 1.15
    warp, weft = X / pitch, Y / pitch
    slub = lambda c, run, seed: noise(np.stack([np.floor(c) * 1.0, run * 0.045, 0 * c + seed], -1), 1.0)
    over = np.sin(warp * math.pi) ** 2 * (0.5 + 0.5 * np.sign(np.sin(weft * math.pi) * np.sin(warp * math.pi)))
    under = np.sin(weft * math.pi) ** 2 * (1 - (0.5 + 0.5 * np.sign(np.sin(weft * math.pi) * np.sin(warp * math.pi))))
    weave = over + under
    tone = 0.5 * slub(warp, Y, 1) + 0.5 * slub(weft, X, 5)
    high = 0.10 * weave + 0.10 * tone
    # Indigo that has been to sea: paler on the crown and the backs of the folds.
    c = np.broadcast_to(rgb("3e4f6d"), X.shape + (3,)).copy()
    broad = fbm(flat, 0.016, 2)
    c = mix(c, rgb("5f7190"), 0.55 * smooth(0.42, 0.72, broad))
    c = mix(c, rgb("2c3951"), 0.45 * smooth(0.50, 0.28, broad))
    c = mix(c, rgb("8391a9"), 0.34 * smooth(70, 5, s) * on_cap)
    way = P - MID
    dip = folds(way / np.maximum(np.linalg.norm(way, axis=-1, keepdims=True), 1e-6)) * on_cap
    c = mix(c, rgb("1f2b44"), 0.62 * smooth(-0.3, -4.0, dip))
    c = mix(c, rgb("8396b4"), 0.32 * smooth(0.8, 4.0, dip))
    c = c * (0.84 + 0.32 * tone)[..., None] * (0.90 + 0.14 * weave)[..., None]
    thread, thin = np.zeros(X.shape), 0.25 + 0.2 * broad
    # The hem: a doubled edge and a line of running stitch, no two quite alike.
    edge = (1 - t) * np.radians(hem(a)) * 92.0
    ring = np.r_[0, np.cumsum(np.linalg.norm(np.diff(shape[-1], axis=0), axis=1))]
    along = np.interp(a, cols, ring)
    pieces = [(np.where(on_cap, edge, 99), along)]
    for w in TAILS:
        ty = (Y - w["at"][1]) / w["long"]
        half = tail_half(np.clip(ty, 0, 1), w)
        slope = np.gradient(tail_half(np.linspace(0, 1, 200), w), w["long"] / 199)
        lean = np.sqrt(1 + np.interp(ty, np.linspace(0, 1, 200), slope) ** 2)
        gap = (half - np.abs(X - w["at"][0])) / lean
        here = (np.abs(X - w["at"][0]) < 24) & (ty > -0.05) & (ty < 1.05)
        pieces.append((np.where(here, gap, 99), Y * lean + 40 * (X > w["at"][0])))
    for gap, run in pieces:
        c = mix(c, rgb("8ea3c4"), 0.42 * smooth(1.5, 0.0, gap) * (0.5 + tone))
        c = mix(c, rgb("2a3b5e"), 0.45 * np.exp(-((gap - 7.4) / 0.8) ** 2))
        high += 0.45 * smooth(7.6, 6.6, gap)
        thin = np.where(gap < 7, 0.1, thin)
        step = 8.2
        k = np.floor(run / step)
        jog = np.sin(k * 12.9898) * 43758.5453
        jog = jog - np.floor(jog)
        u = (run / step - k - 0.5) * step - (jog - 0.5) * 0.8
        v = gap - 4.3 - (jog - 0.5) * 0.55 - u * (jog - 0.5) * 0.09
        size = 2.55 + 0.45 * jog
        lump = np.clip(1 - (np.abs(u) / size) ** 3.2 - (v / 0.80) ** 2, 0, 1)
        thread = np.maximum(thread, smooth(0, 0.22, lump))
        high += 0.55 * lump ** 0.5 + 0.05 * np.sin((u + v * 1.6) * 7) * (lump > 0)
        high -= 0.25 * np.exp(-((np.abs(u) - size) / 0.7) ** 2 - (v / 0.9) ** 2) * (gap < 30)
        c = mix(c, rgb("23324f"), 0.5 * np.exp(-((np.hypot(np.maximum(np.abs(u) - size + 0.6, 0), v)) / 1.25) ** 2) * (gap < 30))
    # Stars, sewn where she fancied one.
    rng = np.random.default_rng(4)
    placed = []
    for x, z in ((-42, 66), (10, 74), (-9, 59), (-62, 45), (42, 60), (63, 44)):
        best = np.argmin(np.where(shape[..., 1] > -10, np.hypot(shape[..., 0] - x, shape[..., 2] - z), 999))
        placed.append(shape.reshape(-1, 3)[best])
    pool = shape[3:21].reshape(-1, 3)
    for k in rng.permutation(len(pool)):
        if all(np.linalg.norm(pool[k] - q) > 31 for q in placed) and pool[k][2] > -40:
            placed.append(pool[k])
    for k, q in enumerate(placed):
        d = P - q
        near = (np.linalg.norm(d, axis=-1) < 9) & on_cap
        out = q - MID
        out = out / np.linalg.norm(out)
        up = np.array([0, 0, 1.0]) if out[2] < 0.93 else np.array([0, 1.0, 0])
        right = np.cross(up, out)
        right /= np.linalg.norm(right)
        up = np.cross(out, right)
        turn = rng.uniform(-0.16, 0.16)
        u, v = d[near] @ right, d[near] @ up
        u, v = u * math.cos(turn) - v * math.sin(turn), u * math.sin(turn) + v * math.cos(turn)
        lump = 0
        for m in range(4):
            r_ = u * math.cos(m * math.pi / 2) + v * math.sin(m * math.pi / 2)
            w_ = -u * math.sin(m * math.pi / 2) + v * math.cos(m * math.pi / 2)
            size = 6.3 * rng.uniform(0.88, 1.08) * (1.1 if m % 2 else 0.95)
            f = np.clip(r_ / size, 0, 1)
            petal = np.clip(1 - (w_ / (1.55 * np.sin(f ** 0.75 * math.pi) ** 0.8 + 1e-3)) ** 2, 0, 1) * (r_ > 0.2) * (r_ < size)
            lump = np.maximum(lump, petal * (0.8 + 0.2 * np.sin(w_ * 9 + r_ * 1.5)))
        thread[near] = np.maximum(thread[near], smooth(0, 0.25, lump))
        high[near] += 0.50 * lump ** 0.5
        c[near] = mix(c[near], rgb("23324f"), 0.35 * smooth(0, 0.1, lump) * (1 - smooth(0.05, 0.3, lump)))
    cream = np.broadcast_to(rgb("ead9b6"), c.shape) * (0.86 + 0.20 * noise(flat, 1.6, 3))[..., None]
    c = mix(c, cream, thread)
    px = SIDE / n
    su, sv = np.clip(np.gradient(high, px, axis=1), -1, 1), np.clip(np.gradient(high, px, axis=0), -1, 1)
    up = 1 / np.sqrt(1 + su * su + sv * sv)
    hollow = np.clip(0.80 + 0.20 * weave - 0.5 * np.maximum(-high, 0), 0, 1)
    form = np.stack([-su * up * 0.5 + 0.5, -sv * up * 0.5 + 0.5, hollow, np.where(thread > 0.4, 0, np.clip(thin, 0, 1))], -1)
    return np.concatenate([np.clip(c, 0, 1), np.clip(thread, 0, 1)[..., None]], -1)[..., :3], form
