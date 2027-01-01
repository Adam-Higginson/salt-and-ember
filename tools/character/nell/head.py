"""Nell's head: one skin with loops round the eyes and mouth, lids that slide
over real eyeballs, lashes, teeth and a tongue, and the shapes her face makes.

Worked in millimetres: x to her left, f forward, z up from the line of her eyes."""
import math
import os

import bpy
import numpy as np
from mathutils import Vector
from mathutils.geometry import delaunay_2d_cdt

from shapes import (chain, dabs, ellipsoid, fbm, hash3, join, limb, mesh, mix, noise, painted, picture, rgb,
                    smooth, vec)

EYE_LINE = 1.400
EYE = (36.5, 47.0, 0.0)
BALL, LID = 21.5, 23.2
HALF = 16.6
MOUTH_Z, MOUTH_HALF = -56.0, 31.0
WIDE = 1024 if os.environ.get("NELL_DRAFT") else 2048


def world(p):
    p = np.asarray(p, dtype=np.float64)
    return np.stack([p[..., 0] / 1000, -p[..., 1] / 1000, EYE_LINE + p[..., 2] / 1000], axis=-1)


def local(p):
    p = np.asarray(p)
    return np.stack([p[..., 0] * 1000, -p[..., 1] * 1000, (p[..., 2] - EYE_LINE) * 1000], axis=-1)


def mouth_z(x):
    return MOUTH_Z + 7.0 * np.minimum(np.abs(x) / MOUTH_HALF, 1.3) ** 2.2 - 1.2 * np.exp(-(x / 6.0) ** 2)


def neck(p):
    d = limb(p, (0, -8, -40), (0, -16, -135), 47, 47)
    return d


def skull(p):
    """The head in one piece, lids and all, as a signed distance."""
    q = p.copy()
    q[..., 0] = np.abs(q[..., 0])
    d = ellipsoid(q, (0, -22, 34), (76, 92, 84))
    d = join(d, ellipsoid(q, (0, 8, -22), (77, 71, 66)), 22)
    d = join(d, ellipsoid(q, (0, 20, -54), (54, 55, 41)), 24)
    # Her jaw runs into her chin in one soft taper.
    d = join(d, ellipsoid(q, (0, 50, -71), (31, 29, 28)), 30)
    d = join(d, ellipsoid(q, (38, 47, -26), (29, 26, 22)), 22)
    d = join(d, ellipsoid(q, (0, 58, -53), (36, 21, 22)), 14)
    # The brow, over a soft socket.
    d = join(d, limb(q, (12, 68, 21), (48, 52, 23), 8, 7), 14)
    socket = ellipsoid(q, (36, 83, 1), (25, 18, 15))
    d = -join(-d, socket, 12)
    # The nose: a low bridge, a round tip and broad wings.
    d = join(d, chain(q, [(0, 69, 16), (0, 75.5, -4), (0, 84, -19)], [8, 9, 10], 5), 11)
    d = join(d, ellipsoid(q, (0, 85.5, -23), (13.5, 11.5, 11)), 7)
    d = join(d, ellipsoid(q, (16, 75, -27.5), (9.5, 11.5, 8.8)), 6)
    # Jowls, and cheeks that have done a lot of laughing.
    d = join(d, ellipsoid(q, (28, 36, -58), (19, 24, 17)), 26)
    d = join(d, ellipsoid(q, (42, 52, -30), (24, 22, 18)), 16)
    d = -join(-d, ellipsoid(q, (7.8, 84.5, -35), (4.5, 5.5, 3.4)), 3)
    # The groove from the nose to the lip, and the lips.
    d = -join(-d, limb(q, (0, 84, -36), (0, 83, -45), 2.6, 3), 5)
    x = q[..., 0]
    line = mouth_z(x)
    upper = q.copy()
    upper[..., 2] -= line - MOUTH_Z
    d = join(d, chain(upper, [(0, 78.5, -50.8), (9, 78, -50.3), (20, 71, -52), (28, 62.5, -54.5)], [3.9, 4.6, 3.4, 1.4], 3), 4)
    d = join(d, chain(upper, [(0, 77.5, -61), (12, 75, -61), (24, 66, -58)], [5.8, 5.2, 2.2], 3), 4.5)
    crease = np.abs(q[..., 2] - line)
    d = d + 1.5 * np.exp(-(crease / 1.7) ** 2) * smooth(MOUTH_HALF + 5, MOUTH_HALF - 3, x) * smooth(45, 60, q[..., 1])
    # The fold from the nose to beside the mouth.
    fold = chain(q, [(24, 74, -24), (33, 66, -38), (38, 58, -56)], [0, 0, 0])
    d = d + 2.6 * np.exp(-(fold / 3.2) ** 2)
    d = join(d, neck(q), 16)
    lids = np.linalg.norm(q - vec(*EYE), axis=-1) - LID
    return join(d, lids, 5.0)


def ray(w):
    """Where a row of the head looks out from, and how steeply."""
    t = np.clip((-50.0 - w) / 50.0, 0, 1)
    origin = np.stack([np.zeros_like(t), 5 - 21 * t, -15 - 110 * t], axis=-1)
    return origin, np.radians(np.where(w > -50, w, -50 * (1 - t)))


def surface(u, w, start=None, steps=44):
    u, w = np.asarray(u, dtype=np.float64), np.asarray(w, dtype=np.float64)
    origin, lift = ray(w)
    a = np.radians(u)
    way = np.stack([np.sin(a) * np.cos(lift), np.cos(a) * np.cos(lift), np.sin(lift)], axis=-1)
    t = np.full(u.shape, 20.0) if start is None else start
    for _ in range(steps):
        d = skull((origin + way * t[..., None]).astype(np.float32))
        t = t - d * 0.85
    return origin + way * t[..., None]


def aim(p):
    """The row and column that looks at a point on the front of the face."""
    p = np.asarray(p, dtype=np.float64)
    f = p[..., 1] - 5
    return (np.degrees(np.arctan2(p[..., 0], f)),
            np.degrees(np.arctan2(p[..., 2] + 15, np.hypot(p[..., 0], f))))


def lid_edge(s, upper, shut=0.0, wide=0.0, low=0.0):
    """The height of a lid's edge at s across the eye, -1 at the nose, 1 outside."""
    s = np.asarray(s, dtype=np.float64)
    lean = 2.2 * s
    top = 8.6 * (1 - np.abs(s + 0.08 * (1 - s * s)) ** 2.3) * (1 + 0.28 * wide)
    bottom = -6.4 * (1 - np.abs(s) ** 2.0) * (1 - low)
    meet = -3.6 * (1 - np.abs(s) ** 2.0)
    return lean + (top + (meet - top) * shut if upper else bottom + (meet - bottom) * shut)


def on_lid(x, z, side):
    out = np.sqrt(np.maximum(LID ** 2 - x ** 2 - z ** 2, 25.0))
    return np.stack([side * (EYE[0] + x), EYE[1] + out, EYE[2] + z], axis=-1)


def build():
    points, edges = [], []

    def add(ps, closed=True):
        start = len(points)
        points.extend([(float(a), float(b)) for a, b in ps])
        n = len(ps)
        edges.extend([(start + i, start + (i + 1) % n) for i in range(n if closed else n - 1)])
        return list(range(start, start + n))

    # Loops round each eye: the lid's edge, then wider and wider.
    N = 28
    t = np.linspace(0, math.pi, N + 1)
    s_top, s_low = -np.cos(t), np.cos(t)[1:-1]
    eye_loops, fences = {}, []
    for side in (1, -1):
        s = np.concatenate([s_top, s_low])
        z = np.concatenate([lid_edge(s_top, True), lid_edge(s_low, False)])
        x = s * HALF
        nx, nz = np.gradient(np.r_[z[-1], z, z[0]])[1:-1], -np.gradient(np.r_[x[-1], x, x[0]])[1:-1]
        length = np.hypot(nx, nz) + 1e-9
        nx, nz = -nx / length, -nz / length
        # Corners point straight out.
        for i, way in ((0, -1), (N, 1)):
            nx[i], nz[i] = way, 0
        for k, off in enumerate((0, 0.9, 2.0, 3.3, 4.9, 7.0, 9.6)):
            xo, zo = x + nx * off, z + nz * off
            ps = np.stack(aim(on_lid(xo, zo, side)), axis=-1)
            loop = add(ps)
            if k == 0:
                eye_loops[side] = loop
        fences.append(ps)
    # The mouth: a slit, and loops round it.
    M = 26
    mx = -np.cos(np.linspace(0, math.pi, M + 1)) * MOUTH_HALF

    def front(x, z):
        """How far forward the face is there, so a point laid out flat lands where it's painted."""
        f = 80 - 14 * (np.abs(x) / MOUTH_HALF) ** 2
        for _ in range(8):
            f = surface(*aim(np.stack([x, f, z], axis=-1)))[..., 1]
        return f
    slit = add(np.stack(aim(np.stack([mx, front(mx, mouth_z(mx)), mouth_z(mx)], axis=-1)), axis=-1), closed=False)
    angle = np.linspace(0, math.tau, 52, endpoint=False)
    for off in (1.4, 3.0, 5.0, 7.4, 10.4, 14.0):
        x = np.cos(angle) * (MOUTH_HALF + off)
        z = mouth_z(np.clip(x, -MOUTH_HALF, MOUTH_HALF)) + np.sin(angle) * off * 1.05
        ps = np.stack(aim(np.stack([x, front(x, z), z], axis=-1)), axis=-1)
        add(ps)
    fences.append(ps)

    def inside(q, fence, grow=1.0):
        c = fence.mean(axis=0)
        f = c + (fence - c) * grow
        hit = False
        for i in range(len(f)):
            (x0, y0), (x1, y1) = f[i], f[i - 1]
            if (y0 > q[1]) != (y1 > q[1]) and q[0] < (x1 - x0) * (q[1] - y0) / (y1 - y0) + x0:
                hit = not hit
        return hit

    # The rest: fine at the front, wide apart under the hair.
    rows = np.r_[np.arange(-100, -52, 5.0), np.arange(-52, 53, 2.6), np.arange(56, 88, 7.0)]
    front_cols = np.arange(-78, 78.1, 2.6)
    cols = np.r_[np.arange(-180, -80, 10.0), front_cols, np.arange(88, 180.1, 10.0)]
    cols[-1] = 180
    seam = []
    for w in rows:
        for u in cols:
            if any(inside((u, w), f, 1.10) for f in fences):
                continue
            jig = 0 if abs(u) == 180 or w in (rows[0], rows[-1]) else 0.35
            points.append((u + jig * math.sin(u * 3 + w), w + jig * math.cos(u + w * 5)))
    out = delaunay_2d_cdt([Vector(p) for p in points], edges, [], 0, 1e-5)
    flat = np.array([tuple(v) for v in out[0]])
    tris = np.array(out[2])
    came = {}
    for i, froms in enumerate(out[3]):
        for f in froms:
            came[f] = i
    eye_loops = {s: [came[i] for i in loop] for s, loop in eye_loops.items()}
    slit = [came[i] for i in slit]
    # Open the eyes.
    middle = flat[tris].mean(axis=1)
    keep = np.ones(len(tris), bool)
    for loop in eye_loops.values():
        fence = flat[loop]
        near = np.abs(middle - fence.mean(axis=0)).max(axis=1) < 22
        for i in np.nonzero(near)[0]:
            keep[i] = not inside(middle[i], fence)
    tris = tris[keep]
    # Part the lips: everything under the slit gets points of its own.
    middle = flat[tris].mean(axis=1)
    line_u, line_w = flat[slit][:, 0], flat[slit][:, 1]
    twin = {v: len(flat) + i for i, v in enumerate(slit[1:-1])}
    low_tri = middle[:, 1] < np.interp(middle[:, 0], line_u, line_w)
    for i in np.nonzero(low_tri)[0]:
        tris[i] = [twin.get(v, v) for v in tris[i]]
    flat = np.concatenate([flat, flat[slit[1:-1]]])
    lower = np.zeros(len(flat), bool)
    lower[list(twin.values())] = True

    pos = surface(flat[:, 0], flat[:, 1])
    # Weld the back seam.
    uv_of = uv(flat)
    faces = [list(map(int, f)) for f in tris]
    P, U, L = [*pos], [*uv_of], [*lower]
    kind = ["skin"] * len(P)
    flat_of = [*flat]

    def extra(p, colour, low, what, at=None):
        P.append(np.asarray(p, dtype=float))
        U.append(SWATCH[colour] if at is None else at)
        L.append(low)
        kind.append(what)
        flat_of.append((np.nan, np.nan))
        return len(P) - 1

    # The lids' thickness, and lashes on the upper ones.
    lash_base = {}
    for side, loop in eye_loops.items():
        centre = np.array([side * EYE[0], EYE[1], EYE[2]])
        rim = []
        for v in loop:
            way = pos[v] - centre
            rim.append(extra(centre + way / np.linalg.norm(way) * (BALL - 0.6), "rim", False, ("rim", v, side)))
        n = len(loop)
        for i in range(n):
            j = (i + 1) % n
            quad = [loop[i], rim[i], rim[j], loop[j]]
            faces.append(quad if side > 0 else quad[::-1])
        low_ring, top_ring = [], []
        for i in range(0, N + 1):
            v = loop[i]
            way = (pos[v] - centre) / np.linalg.norm(pos[v] - centre)
            s = s_top[i]
            long = (0.7 + 2.3 * smooth(-0.9, 0.95, s)) * LASHES
            tip = pos[v] + way * long * 0.75 + np.array([side * 0.9 * long * smooth(-0.2, 1, s), 0, 0.62 * long])
            low_ring.append(extra(pos[v] - way * 0.5 + np.array([0, 0, -0.5]), "lash", False, ("lash", v, side)))
            mid = extra(pos[v] + way * 0.5 + np.array([0, 0, 1.0]), "lash", False, ("lash", v, side))
            top_ring.append((mid, extra(tip, "lash", False, ("lash", v, side))))
        for i in range(N):
            a, b = low_ring[i], low_ring[i + 1]
            (c, e), (d, g) = top_ring[i], top_ring[i + 1]
            for quad in ([a, b, g, e], [e, g, d, c]):
                faces.append(quad if side > 0 else quad[::-1])

    # Inside the lips, then the dark of the mouth.
    backs, linings = [], []
    for low in (False, True):
        line = [twin.get(v, v) if low else v for v in slit]
        sign = -1 if low else 1
        last = line
        linings.append([line])
        for depth, rise, colour in ((3.5, 1.0, "lip"), (5.5, 5, "lip"), (8, 17, "gum"), (34, 19, "dark"), (48, 1, "dark")):
            ring = []
            for v, x in zip(line, mx):
                edge = 1 - 0.75 * (abs(x) / MOUTH_HALF) ** 4
                ring.append(extra(pos[v] + np.array([-x * 0.012 * min(depth, 16), -depth, sign * rise * edge]), colour, low, "deep" if depth > 7 else "mouth"))
            for i in range(M):
                quad = [last[i], last[i + 1], ring[i + 1], ring[i]]
                faces.append(quad if not low else quad[::-1])
            last = ring
            linings[-1].append(ring)
        backs.append(last)
    for i in range(M):
        faces.append([backs[0][i], backs[0][i + 1], backs[1][i + 1], backs[1][i]])
    # The insides of her cheeks, so an open mouth has no gap at its corners.
    for i in (0, M):
        for (u0, u1), (l0, l1) in zip(zip(linings[0], linings[0][1:]), zip(linings[1], linings[1][1:])):
            wall = [u0[i], u1[i], l1[i], l0[i]]
            wall = wall if u0[i] != l0[i] else wall[:3]
            faces.append(wall if i else wall[::-1])
    # Teeth and a tongue.
    for low in (False, True):
        rows_ = []
        z0, z1 = (-63.5, -74) if low else (-62.0, -45)
        for z, back, tall in ((z0, 5.5, 0.12), (z0, 0, 0.2), (z1, -1, 0.9)):
            row = []
            for a in np.linspace(-1.45, 1.45, 19):
                r = 24.5 if not low else 22.5
                row.append(extra(((r - back) * math.sin(a), 41 + (26 - (3 if low else 0) - back) * math.cos(a), z),
                                 "tooth", low, "tooth", (SWATCH["tooth"][0] + a / 1.45 * 0.056, 0.025 * tall)))
            rows_.append(row)
        for a, b in zip(rows_, rows_[1:]):
            for i in range(18):
                quad = [a[i], a[i + 1], b[i + 1], b[i]]
                faces.append(quad if not low else quad[::-1])
    rings = []
    for i, f in enumerate(np.linspace(28, 64, 7)):
        r = math.sqrt(max(0.02, 1 - ((f - 44) / 21) ** 2))
        rings.append([extra((15 * r * math.cos(a), f, -66 + 5.5 * r * math.sin(a) - 1.2 * r * math.exp(-(math.cos(a) * 4) ** 2)
                             * (math.sin(a) > 0)), "tongue", True, "tongue")
                      for a in np.linspace(0, math.tau, 12, endpoint=False)])
    for a, b in zip(rings, rings[1:]):
        for i in range(12):
            j = (i + 1) % 12
            faces.append([a[i], b[i], b[j], a[j]])
    faces.append(rings[-1])

    P, U, L = np.array(P), np.array(U), np.array(L)
    skin = np.array([k == "skin" for k in kind])
    flat_all = np.array(flat_of)
    obj = mesh("Face", world(pose(P, flat_all, skin, L, kind, REST)), faces)
    layer = obj.data.uv_layers.new(name="UVMap")
    loops = np.empty(len(obj.data.loops), dtype=np.int32)
    obj.data.loops.foreach_get("vertex_index", loops)
    layer.data.foreach_set("uv", U[loops].astype(np.float32).ravel())
    obj.data.materials.append(painted("Nell skin", picture("nell_face", paint()), 0.62))

    # --- the shapes her face makes
    obj.shape_key_add(name="Basis")
    for name, want in SHAPES.items():
        key = obj.shape_key_add(name=name)
        moved = pose(P, flat_all, skin, L, kind, want)
        key.data.foreach_set("co", world(moved).astype(np.float32).ravel())
    return obj, eyes()


# How she looks when she isn't doing anything: calm and kind. The warmth is in her
# eyes and brows; her mouth is easy, and only just turns up.
REST = dict(low=0.24, cheek=0.25, brow=0.8, inner=1.2, outer=-0.8, sly=0.14, ease=0.60)
# The shapes her face makes, by the names the game knows them.
SHAPES = {
    "Fcl_EYE_Close": dict(REST, shut=1.0),
    "Fcl_ALL_Joy": dict(shut=0.92, happy=1.0, smile=1.0, jaw=0.42, brow=2.5, cheek=1.0, sly=0.4),
    "Fcl_ALL_Fun": dict(shut=0.16, low=0.55, smile=0.90, brow=1.2, cheek=0.9, sly=1.0),
    "Fcl_ALL_Sorrow": dict(shut=0.30, smile=-0.85, inner=7.0, outer=-3.5, pout=0.4),
    "Fcl_ALL_Angry": dict(shut=0.2, low=0.35, smile=-0.75, inner=-6.5, outer=2.0, knit=1.0, press=1.0),
    "Fcl_ALL_Surprised": dict(shut=-0.05, wide=1.0, brow=7.5, jaw=0.5, round=0.7, smile=-0.45),
    "Fcl_MTH_A": dict(REST, jaw=1.0),
}


def pose(P, flat, skin, low, kind, want):
    """Where every point goes for a look: the lids slide on the eyeballs, and
    the rest is pushed about as flesh is."""
    get = lambda k: want.get(k, 0.0)
    out = P.copy()
    # Lids first: the same skin, looked up lower down.
    if get("shut") or get("wide") or get("low"):
        slid = np.zeros(len(P))
        for side in (1, -1):
            x = (side * P[:, 0] - EYE[0]) / HALF
            z = P[:, 2] - EYE[2]
            s = np.clip(x, -1, 1)
            beyond = np.maximum(np.abs(x) - 1, 0) * HALF
            up, down = lid_edge(s, True), lid_edge(s, False)
            arch = 3.4 * get("happy") * (1 - s ** 2)
            up_to = lid_edge(s, True, max(get("shut"), 0), get("wide")) + arch
            down_to = lid_edge(s, False, max(get("shut"), 0), 0, get("low")) + arch
            is_up = z > (up + down) / 2
            fade_up = 1 - smooth(0, 12.5, z - up)
            fade_down = 1 - smooth(0, 11, down - z)
            dz = np.where(is_up, (up_to - up) * fade_up, (down_to - down) * fade_down)
            dz = dz * (1 - smooth(0, 7, beyond)) * (side * P[:, 0] > 4) * (P[:, 1] > 20)
            slid += dz * skin
        go = np.nonzero(np.abs(slid) > 1e-3)[0]
        aimed = P[go].copy()
        aimed[:, 2] += slid[go]
        for side in (1, -1):
            mine = side * aimed[:, 0] > 0
            x, z = side * aimed[mine, 0] - EYE[0], aimed[mine, 2] - EYE[2]
            # Only skin that lies on the lid slides over it: her cheek stands
            # further out, and would fold.
            off = np.linalg.norm(P[go][mine] - np.array([side * EYE[0], EYE[1], EYE[2]]), axis=1) - LID
            on = (np.hypot(x, z) < LID - 3) & (np.abs(off) < 0.8)
            fixed = aimed[mine]
            fixed[on] = on_lid(x[on], z[on], side)
            aimed[mine] = fixed
        out[go] = surface(*aim(aimed))
        for i, k in enumerate(kind):
            if isinstance(k, tuple):
                what, v, side = k
                centre = np.array([side * EYE[0], EYE[1], EYE[2]])
                if what == "rim":
                    way = out[v] - centre
                    out[i] = centre + way / np.linalg.norm(way) * (BALL - 0.6)
                else:
                    # Lashes swing down with the lid they stand on.
                    drop = P[v, 2] - out[v, 2]
                    lean = np.radians(np.clip(drop * 5.0, -20, 75))
                    d = P[i] - P[v]
                    c, s_ = math.cos(lean), math.sin(lean)
                    out[i] = out[v] + np.array([d[0], d[1] * c + d[2] * s_, d[2] * c - d[1] * s_])
    p = P
    x, f, z = p[:, 0], p[:, 1], p[:, 2]
    ax = np.abs(x)
    side = np.sign(x)
    d = np.zeros_like(P)
    face = smooth(-5, 45, f)
    bump = lambda cx, cz, r, rz=None: np.exp(-((ax - cx) / r) ** 2 - ((z - cz) / (rz or r)) ** 2) * face
    # Brows.
    high = smooth(7, 24, z) * (1 - smooth(45, 75, z)) * face
    d[:, 2] += get("brow") * high
    d[:, 2] += get("inner") * bump(13, 27, 14, 13) + get("outer") * bump(46, 25, 15, 13)
    d[:, 0] -= side * 3.0 * get("knit") * bump(13, 26, 12, 13) * smooth(1, 8, ax)
    d[:, 1] += 1.2 * get("knit") * bump(9, 24, 9)
    # The corners of the mouth, and the cheeks they push up.
    smile = get("smile")
    corner = bump(MOUTH_HALF, MOUTH_Z + 4, 15, 14)
    d[:, 2] += corner * (7.5 * smile if smile > 0 else 6.0 * smile)
    d[:, 0] += side * corner * 5.0 * max(smile, 0)
    d[:, 1] -= corner * 3.0 * max(smile, 0)
    plump = bump(40, -24, 17, 14)
    d[:, 2] += plump * 5.0 * get("cheek")
    d[:, 1] += plump * 4.0 * get("cheek")
    d[:, 0] += side * plump * 2.0 * get("cheek")
    # A mouth turned down unbends its resting curve, and bends the other way.
    # At "ease" it only lets go of part of that curve, and draws in a little.
    down = max(-smile, 0) + 0.57 * get("ease")
    d[:, 0] -= side * corner * 3.0 * get("ease")
    if down:
        bend = 7.0 * np.minimum(ax / MOUTH_HALF, 1.3) ** 2.2
        d[:, 2] -= 1.75 * down * bend * np.exp(-((z - MOUTH_Z - 2) / 17) ** 4) * smooth(MOUTH_HALF + 24, MOUTH_HALF + 2, ax) * face
    # Mischief: her left brow and the left corner of her mouth know something.
    sly = get("sly")
    if sly:
        hers = smooth(-4, 14, x)
        d[:, 2] += sly * hers * (5.0 * bump(34, 29, 20, 13) + 4.2 * bump(MOUTH_HALF - 1, MOUTH_Z + 5, 15, 14))
        d[:, 0] += sly * hers * 2.4 * corner
        d[:, 2] -= sly * (1 - hers) * (0.8 * bump(24, 26, 20, 12) + 1.4 * corner)
        d[:, 1] += sly * hers * 1.6 * bump(41, -30, 16, 13)
    lips = np.exp(-(ax / 26) ** 4) * np.exp(-((z - MOUTH_Z) / 14) ** 2) * face
    d[:, 1] += lips * 2.5 * get("pout")
    d[:, 2] += lips * np.where(low, 1.0, 0) * 1.5 * get("pout")
    d[:, 1] -= lips * 1.5 * get("press")
    squash = bump(0, MOUTH_Z, 34, 20)
    d[:, 0] -= x * squash * 0.36 * get("round")
    d[:, 1] += squash * 4.0 * get("round")
    # The jaw swings on its hinge, by the ears.
    jaw = get("jaw")
    if jaw:
        line = mouth_z(np.clip(x, -MOUTH_HALF, MOUTH_HALF))
        gap = np.maximum(ax - MOUTH_HALF, 0)
        near = smooth(MOUTH_HALF, MOUTH_HALF - 11, ax)
        width = 2 + 17 * (1 - near) + 1.3 * gap
        drop = smooth(-width, width, line - z)
        inner = np.array([k in ("mouth", "deep", "tooth", "tongue") for k in kind])
        # The lips part in the middle and stay together at the corners.
        parted = np.where(inner, low, low | (line - z > 0.3)).astype(float)
        drop = parted * near + np.where(inner, 0.5, drop) * (1 - near)
        teeth = np.array([k in ("deep", "tooth", "tongue") for k in kind])
        drop[teeth] = low[teeth]
        drop *= smooth(-25, 35, f) * smooth(-138, -92, z)
        a = math.radians(11.5) * jaw * drop
        hf, hz = f + 5, z + 22
        d[:, 1] += hf * np.cos(a) + hz * np.sin(a) - hf
        d[:, 2] += hz * np.cos(a) - hf * np.sin(a) - hz
        d[:, 2] += 2.2 * jaw * np.exp(-(ax / 18) ** 2) * np.exp(-((z - MOUTH_Z - 4) / 7) ** 2) * face * ~low
        d[:, 0] -= side * corner * 3.0 * jaw * (1 - max(smile, 0))
    return out + d


# ---------------------------------------------------------------- paint
LASHES = 1.0  # how long the upper lashes are; otter Nell wears hers shorter
SWATCH = {k: ((i + 0.5) / 8, 0.0125) for i, k in enumerate(
    ("rim", "lash", "lip", "gum", "dark", "tooth", "tongue", "skin"))}
SWATCHES = ("7a3b2c", "1c1312", "7e3428", "6e2a24", "1d0b0a", "d8c19b", "a8504a", "9c5732")
KNEE_U, SHARE = 72.0, 0.40


def uv(flat):
    """The face gets most of the picture; the back of the head, little."""
    u, w = flat[:, 0], flat[:, 1]
    a = np.abs(u)
    across = np.where(a < KNEE_U, a / KNEE_U * SHARE, SHARE + (a - KNEE_U) / (180 - KNEE_U) * (0.5 - SHARE - 0.002))
    up = np.interp(w, [-100, -54, 42, 90], [0.03, 0.14, 0.93, 0.998])
    return np.stack([0.5 + np.sign(u) * across, up], axis=-1)


def flat_at(n):
    c = (np.arange(n) + 0.5) / n
    a = np.abs(c - 0.5)
    u = np.where(a < SHARE, a / SHARE * KNEE_U, KNEE_U + (a - SHARE) / (0.5 - SHARE - 0.002) * (180 - KNEE_U))
    w = np.interp(c, [0.03, 0.14, 0.93, 0.998], [-100, -54, 42, 90])
    return np.meshgrid(np.sign(c - 0.5) * u, w)


def stroke(p, points, width, soft=1.0):
    if len(points) == 3:
        # Through three points, a curve and not a corner.
        a, b, c = (np.array(v, dtype=float) for v in points)
        points = [a * (1 - t) * (1 - 2 * t) + b * 4 * t * (1 - t) + c * t * (2 * t - 1) for t in np.linspace(0, 1, 8)]
    d = chain(p, points, [0] * len(points))
    return 1 - smooth(width * (1 - 0.5 * soft), width * (1 + soft), d)


SKIN, WARM, DEEP = rgb("a4633a"), rgb("bd7a4a"), rgb("693820")


# How strongly her age and the planes of her face are painted in. A gentler face (../nell_soft) turns these down.
PAINT = dict(
    hollows=0.55, underneath=0.30, about_mouth=0.34, sides=0.52, cheekbones=0.46, beside_nose=0.38, under_lip=0.26,
    bridge=0.34, sockets=0.50,
    brow_thick=5.6, brow_edge=(1.0, -0.6), brow_colour="35231d", brow_strength=0.88, brow_hairs=0.12, brow_light="6b5a55",
    # Lines a life leaves, each through three points: how wide, how strong.
    lines=[([(28, 74, -27), (36.5, 66, -38), (41, 57, -54)], 1.5, 0.44), ([(30, 74, -29), (38, 66, -40), (42, 57, -52)], 4.0, 0.28),
        ([(58, 53, 1.5), (63, 48, 4), (68, 41, 8)], 0.9, 0.42), ([(58, 53, -2.5), (64, 47, -3), (69, 40, -2.5)], 0.9, 0.42),
        ([(57, 54, -6), (62, 48, -9.5), (66, 43, -12)], 0.8, 0.30),
        ([(23, 73, -10), (35, 73, -15), (48, 66, -12)], 1.3, 0.32), ([(26, 73, -14), (36, 72, -19), (46, 67, -17)], 1.0, 0.10),
        ([(0, 74, 46), (18, 71, 48.5), (36, 62, 45)], 1.0, 0.42), ([(0, 73, 56), (15, 70, 57.8), (30, 63, 55)], 0.9, 0.32),
        ([(5.5, 76, 20), (5, 76, 24), (6.0, 75, 29)], 0.9, 0.10), ([(48, 50, -62), (50.5, 46, -70), (47.5, 45, -79)], 1.6, 0.10),
        ([(0, 78, -71), (7, 77, -70.6), (13, 76, -69.5)], 1.5, 0.12)])


def skin_tone(p, ao):
    """Skin anywhere on her, in world metres."""
    c = mix(np.broadcast_to(SKIN, p.shape), WARM, 0.55 * smooth(0.4, 0.75, fbm(p, 14)))
    # Skin is never one colour: redder where the blood is near, olive where it isn't.
    c = mix(c, rgb("ab5535"), 0.42 * smooth(0.48, 0.74, fbm(p, 24, 3)))
    c = mix(c, rgb("94683c"), 0.42 * smooth(0.48, 0.74, fbm(p, 20, 8)))
    c = mix(c, DEEP, PAINT["hollows"] * (1 - ao))
    return c


def paint():
    n = WIDE // 2
    u, w = flat_at(n)
    k = 8
    near = surface(u[k // 2::k, k // 2::k], w[k // 2::k, k // 2::k])
    far = np.linalg.norm(near - ray(w[k // 2::k, k // 2::k])[0], axis=-1)
    p = surface(u, w, np.repeat(np.repeat(far, k, 0), k, 1), 9).astype(np.float32)
    grow = lambda a: np.repeat(np.repeat(a, 2, 0), 2, 1)
    # Look the points up on a coarse grid and spread them smoothly.
    big = np.empty((WIDE, WIDE, 3), dtype=np.float32)
    at = np.clip((np.arange(WIDE) + 0.5) / 2 - 0.5, 0, n - 1.001)
    i = at.astype(int)
    fr = (at - i).astype(np.float32)
    row = p[i] * (1 - fr)[:, None, None] + p[i + 1] * fr[:, None, None]
    big[:] = row[:, i] * (1 - fr)[None, :, None] + row[:, i + 1] * fr[None, :, None]
    e = 2.0
    grad = np.stack([skull(p + vec(e, 0, 0)) - skull(p - vec(e, 0, 0)), skull(p + vec(0, e, 0)) - skull(p - vec(0, e, 0)),
                     skull(p + vec(0, 0, e)) - skull(p - vec(0, 0, e))], axis=-1)
    norm = grad / np.maximum(np.linalg.norm(grad, axis=-1, keepdims=True), 1e-6)
    ao = 0
    for h, share in ((4, 0.4), (10, 0.35), (22, 0.25)):
        ao = ao + share * np.clip(skull(p + norm * h) / h, 0, 1)
    ao, up, out_wards = grow(ao), grow(norm[..., 2]), grow(np.abs(norm[..., 0]))
    p = big
    q = p.copy()
    q[..., 0] = np.abs(q[..., 0])
    x, f, z = q[..., 0], q[..., 1], q[..., 2]
    face = smooth(10, 40, f)
    c = skin_tone(world(p), ao)
    c = mix(c, WARM, 0.35 * smooth(0.1, 0.8, up) * face)
    c = mix(c, DEEP, PAINT["underneath"] * smooth(-0.15, -0.8, up))
    # The planes of her face, painted in: golden on the brow, olive about the mouth
    # and jaw, shade down the sides and under the cheekbones, light where it's round.
    spot = lambda cx, cz, wide, high: np.exp(-((x - cx) / wide) ** 2 - ((z - cz) / high) ** 2) * face
    c = mix(c, rgb("c4884f"), 0.42 * spot(0, 44, 34, 17))
    c = mix(c, rgb("8b5f38"), PAINT["about_mouth"] * spot(0, -66, 46, 20))
    c = mix(c, DEEP, PAINT["sides"] * smooth(0.62, 0.98, out_wards) * smooth(-30, 20, f))
    c = mix(c, rgb("7a3d26"), PAINT["cheekbones"] * np.exp(-((z + 47 - 0.35 * (x - 52)) / 9) ** 2 - ((x - 58) / 15) ** 2) * face)
    c = mix(c, rgb("7a3d26"), PAINT["beside_nose"] * spot(14.5, -15, 5, 14))
    c = mix(c, rgb("733a26"), PAINT["under_lip"] * spot(0, -73, 20, 3.6))
    c = mix(c, rgb("d29560"), 0.20 * spot(0, -84, 20, 9))
    c = mix(c, rgb("d29560"), PAINT["bridge"] * spot(0, 6, 4.5, 20))
    # Rosy cheeks and nose.
    rose = rgb("b4472f")
    c = mix(c, rose, 0.64 * np.exp(-((x - 43) / 17) ** 2 - ((z + 27) / 13) ** 2) * face)
    c = mix(c, rose, 0.36 * np.exp(-(x / 14) ** 2 - ((z + 23) / 9) ** 2) * smooth(80, 90, f))
    c = mix(c, rgb("d18a5a"), 0.5 * np.exp(-((x - 0) / 5) ** 2 - ((z + 16) / 7) ** 2) * smooth(80, 92, f))
    c = mix(c, rgb("d08a5c"), 0.30 * np.exp(-((x - 40) / 13) ** 2 - ((z + 13) / 5) ** 2) * face)
    # Sockets and lids.
    c = mix(c, rgb("7c3e28"), PAINT["sockets"] * np.exp(-((x - 36) / 19) ** 2 - ((z - 11.5) / 5.5) ** 2) * face)
    c = mix(c, DEEP, 0.55 * stroke(q, [(20, 70, 6), (28, 71, 13.4), (38, 71, 14.8), (49, 65, 12), (57, 56, 6)], 0.9) * face)
    c = mix(c, DEEP, 0.30 * stroke(q, [(23, 72, -10), (34, 73, -13), (47, 67, -11)], 1.0, 1.2) * face)
    # Painted, not airbrushed: broad soft dabs, laid before anything is drawn on
    # them so no dark of a lash or brow is carried off across her cheek.
    row, column = np.mgrid[0:WIDE, 0:WIDE]
    at = np.stack([column, 0 * row, row], axis=-1) / WIDE
    whole, laid = c, 0.44 * c
    for seed, share, size in ((1, 0.32, 1.0), (2, 0.24, 0.55)):
        middle, load = dabs(at, 0.050 * size, 0.030 * size, seed)
        mr, mc = (np.clip((middle[..., k] * WIDE).astype(int), 0, WIDE - 1) for k in (2, 0))
        laid = laid + share * whole[mr, mc] * (0.95 + 0.10 * load)[..., None]
    c = laid
    # The dark line along the lids.
    s = np.clip((x - EYE[0]) / HALF, -1, 1)
    out_ = np.hypot(np.maximum(np.abs(x - EYE[0]) - HALF, 0), 0)
    top_d = np.hypot(z - lid_edge(s, True), out_)
    low_d = np.hypot(z - lid_edge(s, False), out_)
    c = mix(c, rgb("1c1110"), 0.95 * (1 - smooth(0.6, 1.4, top_d)) * face)
    c = mix(c, rgb("4a2118"), 0.65 * (1 - smooth(0.3, 1.2, low_d)) * face)
    # Brows, hair by hair.
    along = np.clip((x - 13) / 42, 0, 1)
    arch = 25.2 + 8.0 * np.sin(np.minimum(along / 0.66, 1) * math.pi / 2) ** 1.25 - 7.5 * np.maximum(along - 0.62, 0) ** 1.5 / 0.234
    thick = PAINT["brow_thick"] * (1 - 0.72 * along ** 1.7) * (0.55 + 0.45 * smooth(0.0, 0.20, along))
    hairs = 0.5 + 0.5 * np.sin((x * 0.9 + (z - arch) * (0.7 + 1.6 * along)) * 2.2 + 3 * noise(q, 0.25))
    rag = noise(q * vec(1, 1, 0.4), 0.9) * 1.6
    brow = smooth(*PAINT["brow_edge"], np.abs(z - arch) - thick + rag * 0.8) * smooth(10.5, 14, x) * smooth(56, 51, x) * smooth(5, 15, f)
    c = mix(c, rgb(PAINT["brow_colour"]), brow * (PAINT["brow_strength"] + PAINT["brow_hairs"] * hairs))
    c = mix(c, rgb(PAINT["brow_light"]), brow * 0.10 * smooth(0.80, 1.0, hairs))
    # Lips.
    line = mouth_z(x)
    half = MOUTH_HALF + 1.0
    end = np.sqrt(np.clip(1 - (x / half) ** 2, 0, 1))
    top_lip = 6.6 * end ** 0.9 * (1 - 0.24 * np.exp(-(x / 5) ** 2))
    low_lip = 8.8 * end ** 1.1
    lip = np.where(z > line, smooth(top_lip + 0.8, top_lip - 0.8, z - line), smooth(low_lip + 1.0, low_lip - 1.2, line - z))
    lip = lip * (x < half) * face
    c = mix(c, rgb("8f4030"), 0.86 * lip)
    c = mix(c, rgb("c0705a"), 0.55 * lip * np.exp(-((z - line + 5.2) / 2.2) ** 2) * smooth(24, 4, x))
    c = mix(c, rgb("3a1510"), 0.85 * np.exp(-((z - line) / 0.9) ** 2) * smooth(half + 3.5, half - 2, x) * face)
    # Lines a life leaves: smiles, crow's feet, a furrow or two.
    line_dark = rgb("6b321e")
    # Laid as seen from in front, however far forward the skin is there: a soft
    # dark stroke, and light caught on the fold beside it.
    seen = q * vec(1, 0.04, 1)
    for path, width, strength in PAINT["lines"]:
        path = [(a, b * 0.04, h) for a, b, h in path]
        c = mix(c, line_dark, strength * stroke(seen, path, width, 1.0) * face)
        c = mix(c, rgb("cc8558"), 0.40 * strength * stroke(seen + vec(0.8, 0, 2.2), path, width, 1.0) * face)
    c = mix(c, rgb("3a1610"), 0.85 * smooth(1.25, 0.6, np.linalg.norm((q - vec(7.6, 84, -33)) / vec(4.4, 8, 3.0), axis=-1)))
    # Freckles.
    rng = np.random.default_rng(4)
    here = np.nonzero((z > -48) & (z < 14) & (f > 25))
    hx, hz, hc = p[..., 0][here], z[here], c[here]
    hf = face[here]
    for _ in range(95):
        fx, fz = rng.normal(0, 30), rng.normal(-17, 8)
        if 12 < abs(fx) < 27 and fz > -10:
            continue
        r = rng.uniform(0.35, 0.85)
        hc = mix(hc, rgb("733820"), rng.uniform(0.2, 0.45) * smooth(r * 1.5, r * 0.6, np.hypot(hx - fx, hz - fz)) * hf)
    c[here] = hc
    # Her scalp, the grey of the hair over it, so no skin shows between the curls.
    c = mix(c, rgb("6a6062"), smooth(84, 90, z))
    swatch = int(WIDE * 0.025)
    for k, code in enumerate(SWATCHES):
        c[:swatch, k * WIDE // 8:(k + 1) * WIDE // 8] = rgb(code)
    c[:swatch, 5 * WIDE // 8:6 * WIDE // 8] = teeth(swatch, WIDE // 8)
    return c


def teeth(high, wide):
    """Her teeth, laid out flat: old ivory, each a little different, warmer at
    the gum and darker towards the back of her mouth."""
    a, v = np.meshgrid(((np.arange(wide) + 0.5) / wide - 0.5) / 0.448, (np.arange(high) + 0.5) / high)
    across = np.abs(a) ** 0.92 * 6.2
    tooth = np.floor(across)
    between = np.minimum(across - tooth, tooth + 1 - across)
    between = np.where((tooth == 0) & (across < 0.5), across, between)
    own = hash3(tooth, np.sign(a), 0 * a)
    c = mix(np.broadcast_to(rgb("dcc7a3"), (high, wide, 3)), rgb("cdb386"), own)
    c = mix(c, rgb("a87f58"), 0.75 * smooth(0.45, 0.95, v))
    c = mix(c, rgb("8a6446"), 0.55 * smooth(0.10, 0.0, between))
    return mix(c, rgb("4a2a1e"), 0.88 * smooth(0.28, 0.92, np.abs(a)))


def eyes():
    """Two eyeballs, each to hang on a bone of its own."""
    n = 512
    g = (np.arange(n) + 0.5) / n * 2 - 1
    x, y = np.meshgrid(g, g)
    r = np.hypot(x, y) * 90
    a = np.arctan2(y, x)
    c = np.broadcast_to(rgb("f3e9dc"), (n, n, 3)).copy()
    c = mix(c, rgb("d9b8a4"), smooth(30, 62, r))
    c = mix(c, rgb("a98f86"), 0.55 * smooth(0.10, 0.36, y))
    iris = 28.5
    spokes = 0.5 + 0.5 * np.sin(a * 34 + 3 * np.sin(a * 7))
    brown = mix(np.broadcast_to(rgb("74401f"), c.shape), rgb("c98440"), smooth(0.1, -0.22, y) * 0.9)
    brown = mix(brown, rgb("4c2411"), 0.45 * spokes * smooth(8, 20, r))
    brown = mix(brown, rgb("2a130b"), smooth(iris - 5, iris - 0.5, r))
    c = mix(c, brown, smooth(iris + 0.8, iris - 0.8, r))
    c = mix(c, rgb("100807"), smooth(14.2, 12.4, r))
    gleam = np.hypot(x + 0.085, y - 0.125)
    c = mix(c, rgb("fffaf0"), smooth(0.078, 0.060, gleam))
    c = mix(c, rgb("e8c9a0"), 0.7 * smooth(0.034, 0.02, np.hypot(x - 0.10, y + 0.11)))
    skin = painted("Nell eyes", picture("nell_eyes", c), 0.25)
    made = {}
    for side, name in ((1, "LeftEye"), (-1, "RightEye")):
        verts, uvs, faces = [(0, 1, 0)], [(0.5, 0.5)], []
        rings, spans = 14, 28
        for i in range(1, rings + 1):
            t = i / rings * math.radians(100)
            for j in range(spans):
                b = j / spans * math.tau
                verts.append((math.sin(t) * math.cos(b), math.cos(t), math.sin(t) * math.sin(b)))
                reach = min(math.degrees(t) / 90, 0.99) / 2
                uvs.append((0.5 + reach * math.cos(b), 0.5 + reach * math.sin(b)))
        for j in range(spans):
            k = (j + 1) % spans
            faces.append((0, 1 + j, 1 + k))
            for i in range(rings - 1):
                a0, b0 = 1 + i * spans, 1 + (i + 1) * spans
                faces.append((a0 + j, b0 + j, b0 + k, a0 + k))
        v = np.array(verts) * BALL
        # Set to look a touch inward, as eyes do.
        turn = math.radians(-2.5 * side)
        v = np.stack([v[:, 0] * math.cos(turn) + v[:, 1] * math.sin(turn), v[:, 1] * math.cos(turn) - v[:, 0] * math.sin(turn),
                      v[:, 2]], axis=-1)
        v += np.array([side * EYE[0], EYE[1], EYE[2]])
        obj = mesh(name, world(v), faces)
        layer = obj.data.uv_layers.new(name="UVMap")
        for loop in obj.data.loops:
            layer.data[loop.index].uv = uvs[loop.vertex_index]
        obj.data.materials.append(skin)
        made[name] = obj
    return made
