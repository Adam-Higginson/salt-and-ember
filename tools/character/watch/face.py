"""Gives a Tripo head a face that moves: real eyeballs behind cut lids, a mouth behind cut lips, and the
looks ShapeFace plays. The sculpted skin is kept, so the likeness is."""
import math

import bmesh
import bpy
import numpy as np
from mathutils import Vector

from rig_tools import above_jaw, only, place, points_of, smooth

SIDES = (("Left", 1), ("Right", -1))


class Face:
    def __init__(self, spec):
        self.s = spec
        self.centre = {}
        self.R = spec["ball_radius"]
        self.parts = {}

    def near(self, p):
        """The front of the face, where skin moves."""
        e = self.s["eyes"]["Left"]
        return (p[:, 1] < self.s.get("front", -0.02)) & (np.abs(p[:, 2] - e["z"]) < 0.075) & (np.abs(p[:, 0]) < 0.085)

    # ------------------------------------------------------------ outlines
    def lid(self, side, x, top):
        """An eyelid's edge over the whole eye: height at x. Beyond the corners it runs on level."""
        e = self.s["eyes"][side]
        s = 1 if side == "Left" else -1
        u = (x - e["x"]) * s / e["half"]
        v = np.clip(u, -1, 1)
        base = e["z"] - e["drop"] * (v + 1) / 2
        # Fuller towards the nose above, and towards the ear below.
        lean = 0.16 * v * (1 if top else -1)
        arch = (1 - np.abs(v) ** 2.2) ** 0.8 * (1 - lean)
        return base + (e["up"] if top else -e["down"]) * arch

    def lips(self, x):
        m = self.s["mouth"]
        u = np.abs(x - m.get("x", 0)) / m["half"]
        return m["z"] + m["corner"] * np.minimum(u, 1.5) ** 2

    # ------------------------------------------------------------ cutting
    def cut(self, obj, stage):
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        bmesh.ops.triangulate(bm, faces=bm.faces[:])
        for side, s in SIDES:
            e = self.s["eyes"][side]
            around = lambda v: v.co.y < -0.02 and ((v.co.x - e["x"]) / (e["half"] + 0.007)) ** 2 + ((v.co.z - e["z"]) / 0.019) ** 2 < 1
            self.refine(bm, around, 0.0016)
            f = lambda v: min(float(self.lid(side, v.co.x, True)) - v.co.z, v.co.z - float(self.lid(side, v.co.x, False)),
                              (e["half"] - abs(v.co.x - e["x"])))
            self.slice(bm, around, f)
            inside = [g for g in bm.faces if all(around(v) for v in g.verts) and f_centre(g, self, side, e) > 0]
            bmesh.ops.delete(bm, geom=inside, context="FACES")
            self.mend_paint(obj, bm, around)
        m = self.s["mouth"]
        mx = m.get("x", 0)
        lips = lambda v: v.co.y < m.get("front", -0.055) and abs(v.co.x - mx) < m["half"] + 0.006 and abs(v.co.z - float(self.lips(v.co.x))) < 0.010
        self.refine(bm, lips, 0.0022)
        g = lambda v: v.co.z - float(self.lips(v.co.x))
        self.slice(bm, lips, g)
        bm.verts.ensure_lookup_table()
        line = [e for e in bm.edges if all(lips(v) and abs(g(v)) < 2e-5 and abs(v.co.x - mx) <= m["half"] for v in e.verts)
                and len({f_side(f, g) for f in e.link_faces}) == 2]
        print("LIPS", len(line), "edges")
        bmesh.ops.split_edges(bm, edges=line)
        bm.verts.ensure_lookup_table()
        bm.to_mesh(obj.data)
        bm.free()
        stage("cut")
        print("MENDED", obj.data.validate(verbose=False))
        self.line_sockets(obj)

    def mend_paint(self, obj, bm, around):
        """Paints out what is left of the picture's own eye on the lids, or a shut eye shows slivers of white."""
        img = next(n.image for n in obj.data.materials[0].node_tree.nodes if n.type == "TEX_IMAGE" and n.image)
        w, h = img.size
        px = np.empty(w * h * 4, np.float32)
        img.pixels.foreach_get(px)
        px = px.reshape(h, w, 4)
        uv = bm.loops.layers.uv.active
        seen = np.zeros((h, w), bool)
        for f in bm.faces:
            if not all(around(v) for v in f.verts):
                continue
            t = np.array([loop[uv].uv[:] for loop in f.loops]) * (w, h) - 0.5
            lo, hi = np.floor(t.min(0)).astype(int) - 1, np.ceil(t.max(0)).astype(int) + 2
            if (hi - lo).max() > 200:
                continue
            xs, ys = np.meshgrid(np.arange(lo[0], hi[0]), np.arange(lo[1], hi[1]))
            a, b, c = t
            area = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
            if abs(area) < 1e-9:
                continue
            u = ((xs - a[0]) * (c[1] - a[1]) - (ys - a[1]) * (c[0] - a[0])) / area
            v = ((b[0] - a[0]) * (ys - a[1]) - (b[1] - a[1]) * (xs - a[0])) / area
            inside = (u > -0.3) & (v > -0.3) & (u + v < 1.3)
            seen[np.clip(ys[inside], 0, h - 1), np.clip(xs[inside], 0, w - 1)] = True
        rows, cols = np.nonzero(seen)
        rgb = px[rows, cols, :3]
        top, low = rgb.max(1), rgb.min(1)
        pale = smooth(0.52, 0.34, (top - low) / np.maximum(top, 1e-4)) * smooth(0.22, 0.42, top)
        # The whites' blue shade too, which no skin has.
        pale = np.maximum(pale, smooth(0.56, 0.72, rgb[:, 2] / np.maximum(rgb[:, 0], 1e-4)) * smooth(0.22, 0.32, top))
        skin = np.median(rgb[pale < 0.05], axis=0) * 0.82
        px[rows, cols, :3] = rgb + (skin - rgb) * pale[:, None]
        print("PAINT", int((pale > 0.5).sum()), "of", len(rows), "texels, skin", np.round(skin, 2))
        img.pixels.foreach_set(px.ravel())
        img.update()
        img.pack()

    def refine(self, bm, where, longest):
        for _ in range(4):
            edges = [e for e in bm.edges if e.calc_length() > longest and any(where(v) for v in e.verts)]
            if not edges:
                break
            bmesh.ops.subdivide_edges(bm, edges=edges, cuts=1, use_grid_fill=False, smooth=0)
            bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])

    def slice(self, bm, where, f):
        """Puts a clean line of edges along f = 0."""
        snap = 0.00022
        for v in bm.verts:
            if where(v) and 0 < abs(f(v)) < snap:
                self.settle(v, f)
        cross = [e for e in bm.edges if all(where(v) for v in e.verts) and f(e.verts[0]) * f(e.verts[1]) < 0
                 and min(abs(f(v)) for v in e.verts) > 1e-6]
        made = bmesh.ops.subdivide_edges(bm, edges=cross, cuts=1, smooth=0)["geom_inner"]
        for v in made:
            if isinstance(v, bmesh.types.BMVert):
                self.settle(v, f)
        bmesh.ops.triangulate(bm, faces=[g for g in bm.faces if len(g.verts) > 3])

    @staticmethod
    def settle(v, f):
        """Slides a point onto f = 0 in the plane of the picture, by Newton's way."""
        h = 1e-5
        for _ in range(8):
            now = f(v)
            if abs(now) < 1e-7:
                break
            x, z = v.co.x, v.co.z
            v.co.x = x + h
            dx = (f(v) - now) / h
            v.co.x = x
            v.co.z = z + h
            dz = (f(v) - now) / h
            v.co.z = z
            g = dx * dx + dz * dz
            if g < 1e-6:
                break
            step = now / g
            step = max(-0.001, min(0.001, step * 1.0))
            v.co.x -= dx * step
            v.co.z -= dz * step

    # ------------------------------------------------------------ insides
    def line_sockets(self, obj):
        """Lays the lids on the eyeballs and turns their edges in, and hangs a dark mouth behind the lips."""
        m = self.s["mouth"]
        mx = m.get("x", 0)
        p = points_of(obj)
        loops = {}
        for side, s in SIDES:
            e = self.s["eyes"][side]
            loops[side] = loop = self.chain(obj, lambda v: abs(v.x - e["x"]) < e["half"] + 0.004 and abs(v.z - e["z"]) < 0.02 and v.y < -0.02)
            q = p[loop]
            cz = e["z"] + (e["up"] - e["down"]) / 2
            ring = np.hypot(q[:, 0] - e["x"], q[:, 2] - cz)
            depth = q[:, 1] + np.sqrt(np.maximum(self.R ** 2 - ring ** 2, 0))
            cy = float(np.quantile(depth, 0.6)) + self.s.get("eye_back", 0.0010)
            self.centre[side] = c = np.array([e["x"], cy, cz])
            print("EYE", side, len(loop), "round the lids, centre", c.round(4), "depths", depth.min().round(4), depth.max().round(4))
            # The sculpted lid edge isn't round like a ball, so the skin just beside it is laid on.
            out = np.hypot((p[:, 0] - e["x"]) / (e["half"] + 0.007), (p[:, 2] - cz) / ((e["up"] + e["down"]) / 2 + 0.007))
            by = p[:, 1] < -0.02
            x, z = p[:, 0] - c[0], p[:, 2] - c[2]
            r2 = x * x + z * z
            lid = self.R + 0.0009
            want = cy - np.sqrt(np.maximum(lid ** 2 - r2, 0))
            hug = by * smooth(0.96, 0.66, r2 / lid ** 2) * smooth(1.0, 0.66, out)
            p[:, 1] += (want - p[:, 1]) * hug
        place(obj, p)
        obj.data.materials.append(mouth_paint())
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        uv = bm.loops.layers.uv.active
        base = list(bm.verts)
        self.host = {}
        n = len(base)
        self.skin = n

        def point(co, host, kind):
            v = bm.verts.new(co)
            self.host[n + len(self.host)] = (host, kind)
            return v

        def look(v):
            return next(l[uv].uv.copy() for l in v.link_loops)

        def face(vs, uvs, material):
            f = bm.faces.new(vs)
            f.material_index = material
            f.smooth = True
            for l, at in zip(f.loops, uvs):
                l[uv].uv = at
        for side, s in SIDES:
            c = self.centre[side]
            skin = [base[i] for i in loops[side]]
            rim = []
            for v in skin:
                way = np.array(v.co) - c
                rim.append(point(Vector(c + way / np.linalg.norm(way) * (self.R - 0.0008)), v.index, "rim" + side))
            dark = [look(v) for v in skin]
            turn = self.runs_with(skin[0], skin[1])
            k = len(skin)
            for i in range(k):
                j = (i + 1) % k
                quad, at = [skin[j], skin[i], rim[i], rim[j]], [dark[j], dark[i], dark[i], dark[j]]
                face(quad if turn else quad[::-1], at if turn else at[::-1], 0)
        # The mouth: two chains along the lips, upper and lower, sharing their corners.
        chain = self.chain(obj, lambda v: abs(v.x - mx) < m["half"] + 0.004 and abs(v.z - float(self.lips(v.x))) < 0.002 and v.y < -0.04)
        side_of = {}
        for i in chain:
            v = base[i]
            mid = sum((f.calc_center_median() for f in v.link_faces), Vector()) / len(v.link_faces)
            side_of[i] = mid.z > float(self.lips(mid.x))
        ends = sorted(chain, key=lambda i: base[i].co.x)
        ends = ends[0], ends[-1]
        k = chain.index(ends[0])
        ring = chain[k:] + chain[:k]
        k = ring.index(ends[1])
        one, two = ring[:k + 1], [ring[0]] + ring[k:][::-1]
        top = one if np.mean([side_of[i] for i in one[1:-1]]) > 0.5 else two
        low = two if top is one else one
        print("MOUTH", len(top), "above", len(low), "below")
        self.low = set(low[1:-1])
        cell = {"lip": (0.125, 0.5), "gum": (0.375, 0.5), "dark": (0.625, 0.5), "tooth": (0.875, 0.5), "tongue": (0.375, 0.1)}
        for line, sign, kind in ((top, 1, "upper"), (low, -1, "lower")):
            last = [base[i] for i in line]
            at = [look(v) for v in last]
            for depth, rise, colour in ((0.0025, 0.0008, None), (0.0055, 0.0045, "lip"), (0.010, 0.013, "gum"), (0.030, 0.016, "dark"), (0.042, 0.002, "dark")):
                new = []
                for i, v in zip(line, [base[i] for i in line]):
                    u = (v.co.x - mx) / m["half"]
                    edge = max(0.0, 1 - abs(u) ** 4)
                    new.append(point(v.co + Vector((-(v.co.x - mx) * 6 * min(depth, 0.02), depth, sign * rise * edge)), i, kind))
                there = [Vector(cell[colour])] * len(new) if colour else at
                for a in range(len(new) - 1):
                    quad = [last[a], last[a + 1], new[a + 1], new[a]]
                    uvs = [at[a], at[a + 1], there[a + 1], there[a]] if not colour else [there[a]] * 4
                    face(quad if sign > 0 else quad[::-1], uvs if sign > 0 else uvs[::-1], 1 if colour else 0)
                last = new
        front = float(np.mean([base[i].co.y for i in top[len(top) // 3:2 * len(top) // 3]]))
        middle = float(self.lips(mx))
        wide = m["half"] * 0.80
        # The back of the throat, so nothing shows through.
        back = [point(Vector((mx + x * m["half"] * 1.05, front + 0.0415, middle + z)), -1, "still")
                for x, z in ((-1, 0.020), (1, 0.020), (0.55, -0.024), (-0.55, -0.024))]
        face(back, [Vector(cell["dark"])] * 4, 1)
        teeth = set()
        for low_row in (False, True):
            rows = []
            z0, z1 = (middle - 0.0035, middle - 0.012) if low_row else (middle + 0.0005, middle + 0.010)
            for z, back in ((z0, 0.0035), (z0, 0), (z1, 0.0005)):
                row = []
                for a in np.linspace(-1.25, 1.25, 17):
                    r = wide - (0.0015 if low_row else 0)
                    co = Vector((mx + r * math.sin(a), front + 0.0075 + r * 0.9 * (1 - math.cos(a)) + back, z))
                    row.append(point(co, -1, "jaw" if low_row else "still"))
                rows.append(row)
                teeth.update(row)
            for a, b in zip(rows, rows[1:]):
                for i in range(16):
                    quad = [a[i], a[i + 1], b[i + 1], b[i]]
                    face(quad if not low_row else quad[::-1], [Vector(cell["tooth"])] * 4, 1)
        rings = []
        for f in np.linspace(0, 1, 7):
            r = math.sqrt(max(0.03, 1 - (1 - f * 1.25) ** 2)) if f < 0.8 else 1
            rings.append([point(Vector((mx + wide * 0.62 * r * math.cos(a), front + 0.011 + f * 0.028, middle - 0.0115 + 0.0042 * r * math.sin(a))), -1, "jaw")
                          for a in np.linspace(0, math.tau, 12, endpoint=False)])
        for a, b in zip(rings, rings[1:]):
            for i in range(12):
                j = (i + 1) % 12
                face([a[i], a[j], b[j], b[i]], [Vector(cell["tongue"])] * 4, 1)
        face(rings[0][::-1], [Vector(cell["tongue"])] * 12, 1)
        # Only the side a surface faces is drawn, so each is turned to where it is seen from.
        cave = Vector((mx, front + 0.014, middle))
        tongue = {v for ring_ in rings for v in ring_}
        for f in bm.faces:
            if f.material_index != 1:
                continue
            f.normal_update()
            at = f.calc_center_median()
            if all(v in tongue for v in f.verts):
                seen = at - Vector((mx, at.y, middle - 0.0115))
                if seen.length < 0.001:
                    seen = Vector((0, -1, 0))
            elif all(v in teeth for v in f.verts):
                seen = Vector((0, -1, 0))
            else:
                seen = cave - at
            if f.normal.dot(seen) < 0:
                f.normal_flip()
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])
        bm.to_mesh(obj.data)
        bm.free()
        obj.data.update()

    @staticmethod
    def runs_with(a, b):
        """Whether the skin's own face beside edge a-b runs from a to b."""
        for f in a.link_faces:
            vs = list(f.verts)
            if b in vs:
                return vs[(vs.index(a) + 1) % len(vs)] is b
        return True

    @staticmethod
    def chain(obj, where):
        """The longest loop of bare edges in a place, in order."""
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        step = {}
        for g in bm.edges:
            if g.is_boundary and all(where(v.co) for v in g.verts):
                a, b = g.verts
                step.setdefault(a.index, []).append(b.index)
                step.setdefault(b.index, []).append(a.index)
        bm.free()
        loops = []
        left = set(step)
        while left:
            loop = [min(left)]
            left.discard(loop[0])
            while True:
                go = [n for n in step[loop[-1]] if n in left]
                if not go:
                    break
                loop.append(go[0])
                left.discard(go[0])
            loops.append(loop)
        return max(loops, key=len)

    # ------------------------------------------------------------ looks
    LOOKS = {
        "Fcl_EYE_Close": dict(shut=1.0),
        "Fcl_ALL_Joy": dict(shut=1.0, happy=1.0, smile=1.0, jaw=0.45, brow=0.0030, cheek=1.0),
        "Fcl_ALL_Fun": dict(shut=0.14, low=0.45, smile=0.85, brow=0.0012, cheek=0.8),
        "Fcl_ALL_Sorrow": dict(shut=0.28, smile=-0.8, inner=0.0068, outer=-0.0042),
        "Fcl_ALL_Angry": dict(shut=0.16, low=0.25, smile=-0.6, inner=-0.0066, outer=0.0022, knit=0.0032),
        "Fcl_ALL_Surprised": dict(wide=1.0, brow=0.0056, jaw=0.42, smile=-0.25),
        "Fcl_MTH_A": dict(jaw=1.0),
    }

    def pose(self, P, want):
        """Where every point goes for a look."""
        g = lambda k: want.get(k, 0.0) * self.s.get("strength", {}).get(k, 1.0)
        n = self.skin
        p = P[:n]
        x, y, z = p.T
        d = np.zeros_like(p)
        e = {side: self.s["eyes"][side] for side, _ in SIDES}
        mid = (e["Left"]["x"] + e["Right"]["x"]) / 2
        ax = np.abs(x - mid)
        sx = np.sign(x - mid)
        front = smooth(self.s.get("front", -0.02) + 0.02, self.s.get("front", -0.02) - 0.03, y)
        bump = lambda cx, cz, r, rz: np.exp(-((ax - cx) / r) ** 2 - ((z - cz) / rz) ** 2) * front
        b = self.s["brow"]
        under = smooth(b["cap"][0], b["cap"][0] - 0.008, z + b["cap"][1] * ax ** 2)
        high = np.exp(-((z - b["z"]) / b["tall"]) ** 2) * front * smooth(0.082, 0.062, ax) * under
        high = np.where(z > b["z"], np.maximum(high, under * front * smooth(0.082, 0.062, ax) * 0.6), high)
        d[:, 2] += high * (g("brow") + g("inner") * np.exp(-((ax - b["x"][0]) / 0.016) ** 2) + g("outer") * np.exp(-((ax - b["x"][1]) / 0.018) ** 2))
        d[:, 0] -= sx * g("knit") * high * np.exp(-((ax - b["x"][0]) / 0.016) ** 2)
        cx, cz = self.s["cheek"]
        d[:, 2] += 0.0030 * g("cheek") * bump(cx, cz, 0.022, 0.014)
        d[:, 1] -= 0.0028 * g("cheek") * bump(cx, cz, 0.022, 0.014)
        # The mouth's corners, and a moustache's ends with them.
        m = self.s["mouth"]
        mx = m.get("x", 0)
        px = np.abs(x - mx)
        corner = np.exp(-((px - m["half"]) / 0.015) ** 2 - ((z - m["z"] - m["corner"]) / 0.013) ** 2) * front
        smile = g("smile")
        d[:, 2] += corner * 0.0052 * smile
        d[:, 0] += np.sign(x - mx) * corner * 0.0030 * smile
        if "moustache" in self.s:
            ends = np.exp(-((px - self.s["moustache"][0]) / 0.018) ** 2 - ((z - self.s["moustache"][1]) / 0.013) ** 2) * front
            d[:, 2] += ends * 0.0030 * smile
        # The jaw swings on its hinge, and the beard with it.
        jaw = self.jaw(p)
        turn = lambda q, a: self.swing(q, a)
        d += turn(p, np.radians(m["open"]) * g("jaw") * jaw) - p
        out = P.copy()
        out[:n] = p + d
        # Lids last, on the eyeballs.
        for side, s in SIDES:
            self.lids(p, out, side, s, g)
        for i, (host, kind) in self.host.items():
            if kind.startswith("rim"):
                c = self.centre[kind[3:]]
                way = out[host] - c
                out[i] = c + way / np.linalg.norm(way) * (self.R - 0.0008)
            elif host >= 0:
                out[i] = P[i] + out[host] - P[host]
            elif kind == "jaw":
                out[i] = turn(P[i][None], np.array([np.radians(m["open"]) * g("jaw")]))[0]
        return out

    def swing(self, q, angle):
        y0, z0 = self.s["mouth"]["hinge"]
        y, z = q[:, 1] - y0, q[:, 2] - z0
        c, s = np.cos(angle), np.sin(angle)
        return np.stack([q[:, 0], y0 + y * c - z * s, z0 + y * s + z * c], 1)

    def jaw(self, p):
        """How much of the jaw's swing each point takes: all below the lips, easing off round the corners."""
        m = self.s["mouth"]
        px = np.abs(p[:, 0] - m.get("x", 0))
        line = self.lips(p[:, 0])
        band = np.maximum(px - m["half"], 0) * 0.7 + 0.024
        rise = np.maximum(px - m["half"], 0) * 0.5
        soft = smooth(line + rise, line - band, p[:, 2])
        hard = np.zeros(len(p))
        hard[p[:, 2] < line - 2e-5] = 1
        hard[list(self.low)] = 1
        # An open mouth is round: the lip itself drops least beside the corners, and the chin takes it all.
        round_ = np.sqrt(np.maximum(1 - np.minimum(px / m["half"], 1) ** 2.4, 0))
        hard = hard * (round_ + (1 - round_) * smooth(0, 0.024, line - p[:, 2]))
        j = np.where(px < m["half"], hard, soft)
        j *= smooth(-m["skirt"] * 0.5, 0.006, above_jaw(self.s, p))
        return j * smooth(m["hinge"][0], m["hinge"][0] - 0.045, p[:, 1])

    def lids(self, p, out, side, s, g):
        if not (g("shut") or g("wide") or g("low")):
            return
        e, c = self.s["eyes"][side], self.centre[side]
        x, y, z = p.T
        up, down = self.lid(side, x, True), self.lid(side, x, False)
        open_ = up - down
        meet = down + open_ * (0.16 + 0.30 * g("happy"))
        room = self.s["lid_room"]
        is_up = z > (up + down) / 2
        high = g("shut") * (meet - up) + g("wide") * 0.0024 * np.clip(open_ / (e["up"] + e["down"]), 0, 1)
        low = g("shut") * (meet - down) + g("low") * 0.30 * open_
        dz = np.where(is_up, high * (1 - smooth(0, room[0], z - up)), low * (1 - smooth(0, room[1], down - z)))
        beyond = np.maximum(np.abs(x - e["x"]) - e["half"], 0)
        dz = dz * (1 - smooth(0, 0.004, beyond)) * (y < -0.02) * (np.hypot(x - e["x"], z - e["z"]) < 0.04)
        go = np.nonzero(np.abs(dz) > 1e-7)[0]
        q = out[go]
        q[:, 2] += dz[go]
        rx, rz = q[:, 0] - c[0], q[:, 2] - c[2]
        lid = self.R + 0.0009
        r2 = rx * rx + rz * rz
        on = r2 < lid ** 2 * 0.96
        q[on, 1] = np.minimum(q[on, 1], c[1] - np.sqrt(lid ** 2 - r2[on]))
        out[go] = q

    def shapes(self, obj):
        """Keys every look, and gives the part that moves a mesh of its own, so the body carries none of it."""
        P = points_of(obj)
        looks = {name: self.pose(P, want) for name, want in self.LOOKS.items()}
        moved = np.max([np.abs(q - P).max(1) for q in looks.values()], axis=0) > 2e-5
        moved[self.skin:] = True
        f = np.empty(len(obj.data.polygons) * 3, np.int32)
        obj.data.polygons.foreach_get("vertices", f)
        f = f.reshape(-1, 3)
        mine = moved[f].any(axis=1)
        for name, q in looks.items():
            print("LOOK", name, "most %.1f mm" % (np.linalg.norm(q - P, axis=1).max() * 1000))
        normals = np.empty(len(P) * 3, np.float32)
        obj.data.vertices.foreach_get("normal", normals)
        normals = normals.reshape(-1, 3)
        mark = obj.data.attributes.new("was", "INT", "POINT")
        mark.data.foreach_set("value", np.arange(len(P), dtype=np.int32))
        head = obj.copy()
        head.data = obj.data.copy()
        head.name = head.data.name = "Face"
        bpy.context.scene.collection.objects.link(head)
        for o, keep in ((obj, ~mine), (head, mine)):
            bm = bmesh.new()
            bm.from_mesh(o.data)
            bm.faces.ensure_lookup_table()
            bmesh.ops.delete(bm, geom=[bm.faces[i] for i in np.nonzero(~keep)[0]], context="FACES")
            bm.to_mesh(o.data)
            bm.free()
            was = np.empty(len(o.data.vertices), np.int32)
            o.data.attributes["was"].data.foreach_get("value", was)
            o.data.normals_split_custom_set_from_vertices(normals[was].tolist())
            o.data.attributes.remove(o.data.attributes["was"])
            if o is head:
                o.shape_key_add(name="Basis")
                for name, q in looks.items():
                    o.shape_key_add(name=name).data.foreach_set("co", q[was].astype(np.float32).ravel())
        obj.data.materials.pop(index=1)
        return head

    # ------------------------------------------------------------ eyes
    def eyeballs(self):
        bm = bmesh.new()
        uv = bm.loops.layers.uv.new("UVMap")
        for side, s in SIDES:
            c = self.centre[side]
            rings = [bm.verts.new(Vector(c + np.array([0, -self.R, 0])))]
            steps = np.radians([6, 12, 17, 22, 27, 33, 42, 54, 68, 84, 100])
            grid = []
            for a in steps:
                grid.append([bm.verts.new(Vector(c + self.R * np.array([math.sin(a) * math.cos(t), -math.cos(a), math.sin(a) * math.sin(t)])))
                             for t in np.linspace(0, math.tau, 28, endpoint=False)])

            def at(v):
                w = (np.array(v.co) - c) / self.R
                a = math.acos(max(-1, min(1, -w[1])))
                r = math.hypot(w[0], w[2]) or 1
                return Vector((0.5 + w[0] / r * a / 3.6, 0.5 + w[2] / r * a / 3.6))
            tri = []
            for i in range(28):
                j = (i + 1) % 28
                tri.append([rings[0], grid[0][i], grid[0][j]])
                for a, b in zip(grid, grid[1:]):
                    tri.append([a[i], b[i], b[j], a[j]])
            for vs in tri:
                f = bm.faces.new(vs)
                f.smooth = True
                for l in f.loops:
                    l[uv].uv = at(l.vert)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])
        mesh = bpy.data.meshes.new("Eyes")
        bm.to_mesh(mesh)
        bm.free()
        obj = bpy.data.objects.new("Eyes", mesh)
        bpy.context.scene.collection.objects.link(obj)
        mesh.materials.append(painted("Eyes", self.iris()))
        return obj

    def iris(self):
        n = 512
        v, u = np.mgrid[0:n, 0:n]
        a = np.hypot(u - n / 2 + 0.5, v - n / 2 + 0.5) / n * 3.6
        t = np.arctan2(v - n / 2, u - n / 2)
        edge = math.asin(self.s["iris"] / self.R)
        white = np.array([0.90, 0.86, 0.79])
        rgb = np.tile(white, (n, n, 1)) * (1 - 0.22 * smooth(0.35, 1.0, a))[..., None]
        colour = np.array(self.s["iris_colour"])
        rng = np.random.default_rng(7)
        streak = np.interp((t + math.pi) / math.tau * 90 % 90, np.arange(91), np.r_[r := rng.random(90), r[:1]])
        inside = a / edge
        shade = 0.72 + 0.55 * smooth(0.95, 0.4, inside) * (0.65 + 0.5 * streak)
        # Lit from above: the lower half of an iris glows.
        shade = shade * (1 + 0.28 * np.sin(-t) * smooth(0.3, 0.8, inside) * -1 * -1)
        ring = colour * shade[..., None]
        ring = ring * (1 - 0.62 * smooth(0.78, 1.0, inside))[..., None]
        on = smooth(1.06, 0.97, inside)[..., None]
        rgb = rgb * (1 - on) + ring * on
        pupil = smooth(0.50, 0.42, inside)[..., None]
        rgb = rgb * (1 - pupil) + np.array([0.035, 0.03, 0.035]) * pupil
        for du, dv, r, power in ((-0.36, 0.42, 0.20, 1.0), (0.34, -0.36, 0.10, 0.45)):
            glint = smooth(r, r * 0.6, np.hypot(a * np.cos(t) / edge - du, a * np.sin(t) / edge - dv))[..., None] * power
            rgb = rgb * (1 - glint) + glint
        return picture("watch_eye", np.clip(rgb, 0, 1))


def picture(name, rgb):
    h, w = rgb.shape[:2]
    img = bpy.data.images.new(name, w, h)
    px = np.ones((h, w, 4), np.float32)
    px[..., :3] = rgb
    img.pixels.foreach_set(px.ravel())
    img.pack()
    return img


def painted(name, img):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image = img
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    mat.node_tree.links.new(tex.outputs[0], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.7
    return mat


def mouth_paint():
    rgb = np.zeros((32, 128, 3))
    for k, colour in enumerate(((0.44, 0.20, 0.16), (0.30, 0.10, 0.10), (0.085, 0.03, 0.035), (0.86, 0.81, 0.70))):
        rgb[:, k * 32:(k + 1) * 32] = colour
    rgb[:8, 32:64] = (0.62, 0.27, 0.25)
    return painted("Mouth", picture("watch_mouth", rgb))


def f_centre(g, face, side, e):
    c = g.calc_center_median()
    return min(float(face.lid(side, c.x, True)) - c.z, c.z - float(face.lid(side, c.x, False)), e["half"] - abs(c.x - e["x"]))


def f_side(f, g):
    c = f.calc_center_median()

    class V:
        co = c
    return g(V) > 0
