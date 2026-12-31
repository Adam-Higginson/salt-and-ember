"""The reef kit: corals, weed, shells, rocks and old stonework for the island's sea, by script.

    "C:/Program Files/Blender Foundation/Blender 4.4/blender.exe" -b --python tools/reef/model_reef.py \
        -- assets/placeholder/reef [PIECE ...] [--sheet FILE.png] [--no-export]

Writes <piece>.glb for each piece named (all of them with no names): one mesh, one material, metres,
+Y up once exported, the base at y = 0 and a skirt going under the sand. --sheet also renders the
pieces from three quarters into a labelled contact sheet (needs Pillow in the `py` on this machine).

Everything is built with Z up. The paint is all in the vertex colours ("Col", exported as COLOR_0,
linear light). Its ALPHA is how much a corner sways in the water: 0 rigid, 1 a free tip.
"""
import json
import math
import os
import random
import struct
import subprocess
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector, noise
from mathutils.bvhtree import BVHTree

TAU = math.tau
UP = Vector((0, 0, 1))


# --- colour and noise ---------------------------------------------------------------------------

def hx(code):
    """A palette colour as the eye sees it (sRGB, 0 to 1)."""
    return Vector(tuple(int(code[i:i + 2], 16) / 255 for i in (0, 2, 4)))


def mix(a, b, t):
    t = max(0.0, min(1.0, t))
    return a + (b - a) * t


def smooth(e0, e1, x):
    t = max(0.0, min(1.0, (x - e0) / (e1 - e0)))
    return t * t * (3 - 2 * t)


def clamp(x, a=0.0, b=1.0):
    return max(a, min(b, x))


def nz(p, scale=1.0, seed=0.0):
    return noise.noise(Vector(p) * scale + Vector((seed * 7.13, seed * 3.71, seed * 1.93)))


def ramp(stops, t):
    """[(where, colour)] read at [t]."""
    if t <= stops[0][0]:
        return stops[0][1]
    for (a, ca), (b, cb) in zip(stops, stops[1:]):
        if t <= b:
            return mix(ca, cb, (t - a) / (b - a))
    return stops[-1][1]


MOSS = hx("5d6b3c")
DEEP_MOSS = hx("39503f")
PLUM = hx("6e3f5c")
RUST = hx("a5522f")
OCHRE = hx("c28a3c")
ROSE = hx("b9706c")
CREAM = hx("e6d3aa")
TEAL = hx("1f6a69")


# --- a mesh being built -------------------------------------------------------------------------

class M:
    def __init__(self):
        self.v, self.f, self.c, self.a = [], [], [], []

    def vert(self, p, col, sway=0.0):
        self.v.append(Vector(p))
        self.c.append(Vector(col))
        self.a.append(clamp(sway))
        return len(self.v) - 1

    def add(self, other):
        n = len(self.v)
        self.v += other.v
        self.c += other.c
        self.a += other.a
        self.f += [tuple(n + i for i in f) for f in other.f]
        return self

    def move(self, matrix):
        self.v = [matrix @ p for p in self.v]
        return self

    def copy(self):
        o = M()
        o.v, o.f, o.c, o.a = [p.copy() for p in self.v], list(self.f), list(self.c), list(self.a)
        return o

    def lowest(self):
        return min(p.z for p in self.v)


def at(pos, turn=(0, 0, 0), size=1.0):
    m = Matrix.Translation(pos)
    for axis, a in zip("ZYX", (turn[2], turn[1], turn[0])):
        m = m @ Matrix.Rotation(a, 4, axis)
    s = size if isinstance(size, (tuple, list)) else (size, size, size)
    return m @ Matrix.Diagonal((*s, 1))


def curve(points, steps=6):
    """A smooth line through the points (Catmull-Rom)."""
    p = [Vector(q) for q in points]
    p = [p[0] * 2 - p[1]] + p + [p[-1] * 2 - p[-2]]
    out = []
    for i in range(1, len(p) - 2):
        for s in range(steps):
            t = s / steps
            out.append(0.5 * (2 * p[i] + (p[i + 1] - p[i - 1]) * t
                              + (2 * p[i - 1] - 5 * p[i] + 4 * p[i + 1] - p[i + 2]) * t * t
                              + (3 * p[i] - p[i - 1] - 3 * p[i + 1] + p[i + 2]) * t ** 3))
    out.append(p[-2])
    return out


def resample(line, n):
    """[n] + 1 points evenly along a polyline."""
    lengths = [0.0]
    for a, b in zip(line, line[1:]):
        lengths.append(lengths[-1] + (b - a).length)
    total = lengths[-1]
    out, j = [], 0
    for i in range(n + 1):
        want = total * i / n
        while j < len(line) - 2 and lengths[j + 1] < want:
            j += 1
        span = max(lengths[j + 1] - lengths[j], 1e-9)
        out.append(line[j].lerp(line[j + 1], clamp((want - lengths[j]) / span)))
    return out


def tube(m, pts, radius, sides, col, sway=None, tip="round", start=True, flat=1.0,
         side_hint=None, lump=None):
    """A tube along [pts]. radius(t), col(t, angle, point) and sway(t) run from 0 at the root."""
    n = len(pts) - 1
    sway = sway or (lambda t: 0.0)
    side = None
    rings = []
    for i, p in enumerate(pts):
        t = i / n
        way = (pts[min(i + 1, n)] - pts[max(i - 1, 0)]).normalized()
        if side is None:
            side = Vector(side_hint) if side_hint else way.orthogonal()
        side = (side - way * side.dot(way)).normalized()
        over = way.cross(side)
        ring = []
        for k in range(sides):
            a = TAU * k / sides
            r = radius(t) * (lump(t, a) if lump else 1.0)
            q = p + side * math.cos(a) * r + over * math.sin(a) * r * flat
            ring.append(m.vert(q, col(t, a, q), sway(t)))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for k in range(sides):
            j = (k + 1) % sides
            m.f.append((a[k], a[j], b[j], b[k]))
    way = (pts[n] - pts[n - 1]).normalized()
    if tip == "round":
        r = radius(1.0)
        last = rings[-1]
        ring = []
        for k in range(sides):
            q = pts[n] + (m.v[last[k]] - pts[n]) * 0.66 + way * r * 0.66
            ring.append(m.vert(q, col(1.0, TAU * k / sides, q), sway(1.0)))
        for k in range(sides):
            j = (k + 1) % sides
            m.f.append((last[k], last[j], ring[j], ring[k]))
        q = pts[n] + way * r * 1.0
        apex = m.vert(q, col(1.0, 0, q), sway(1.0))
        for k in range(sides):
            m.f.append((ring[k], ring[(k + 1) % sides], apex))
    elif tip == "point":
        q = pts[n] + way * radius(1.0)
        apex = m.vert(q, col(1.0, 0, q), sway(1.0))
        for k in range(sides):
            m.f.append((rings[-1][k], rings[-1][(k + 1) % sides], apex))
    elif tip == "flat":
        m.f.append(tuple(rings[-1]))
    if start:
        m.f.append(tuple(rings[0])[::-1])
    return m


def revolve(m, profile, sides, col, sway=None, shape=None, cap_top=True, cap_bottom=True,
            centre=(0, 0, 0)):
    """Turns [(radius, z)] about the upright. shape(angle, i) scales the radius and lifts z:
    it answers (k, dz). col(i, angle, point)."""
    sway = sway or (lambda i: 0.0)
    c = Vector(centre)
    rings = []
    for i, (r, z) in enumerate(profile):
        ring = []
        for k in range(sides):
            a = TAU * k / sides
            s, dz = shape(a, i) if shape else (1.0, 0.0)
            q = c + Vector((math.cos(a) * r * s, math.sin(a) * r * s, z + dz))
            ring.append(m.vert(q, col(i, a, q), sway(i)))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for k in range(sides):
            j = (k + 1) % sides
            m.f.append((a[k], a[j], b[j], b[k]))
    for on, ring, i, flip in ((cap_bottom, rings[0], 0, True), (cap_top, rings[-1], len(profile) - 1, False)):
        if not on:
            continue
        mid = sum((m.v[v] for v in ring), Vector()) / sides
        hub = m.vert(mid, col(i, 0, mid), sway(i))
        for k in range(sides):
            tri = (ring[k], ring[(k + 1) % sides], hub)
            m.f.append(tri[::-1] if flip else tri)
    return m


def sheet(m, nu, nv, where, col, sway=None, thick=0.0):
    """A surface where(u, v) -> point. With [thick] it is a closed solid (two faces and a rim);
    thick(u, v) may be a function."""
    sway = sway or (lambda u, v: 0.0)
    pts = [[Vector(where(i / nu, j / nv)) for j in range(nv + 1)] for i in range(nu + 1)]
    if not thick:
        ids = [[m.vert(pts[i][j], col(i / nu, j / nv, 0), sway(i / nu, j / nv))
                for j in range(nv + 1)] for i in range(nu + 1)]
        for i in range(nu):
            for j in range(nv):
                m.f.append((ids[i][j], ids[i + 1][j], ids[i + 1][j + 1], ids[i][j + 1]))
        return m
    layers = []
    for side in (1, -1):
        ids = []
        for i in range(nu + 1):
            row = []
            for j in range(nv + 1):
                du = pts[min(i + 1, nu)][j] - pts[max(i - 1, 0)][j]
                dv = pts[i][min(j + 1, nv)] - pts[i][max(j - 1, 0)]
                n = du.cross(dv).normalized()
                t = thick(i / nu, j / nv) if callable(thick) else thick
                row.append(m.vert(pts[i][j] + n * side * t * 0.5, col(i / nu, j / nv, side),
                                  sway(i / nu, j / nv)))
            ids.append(row)
        layers.append(ids)
    front, back = layers
    for i in range(nu):
        for j in range(nv):
            m.f.append((front[i][j], front[i + 1][j], front[i + 1][j + 1], front[i][j + 1]))
            m.f.append((back[i][j], back[i][j + 1], back[i + 1][j + 1], back[i + 1][j]))
    for i in range(nu):
        m.f.append((front[i][0], back[i][0], back[i + 1][0], front[i + 1][0]))
        m.f.append((front[i][nv], front[i + 1][nv], back[i + 1][nv], back[i][nv]))
    for j in range(nv):
        m.f.append((front[0][j], front[0][j + 1], back[0][j + 1], back[0][j]))
        m.f.append((front[nu][j], back[nu][j], back[nu][j + 1], front[nu][j + 1]))
    return m


def ico(sub, radius=1.0):
    b = bmesh.new()
    bmesh.ops.create_icosphere(b, subdivisions=sub, radius=radius)
    b.verts.ensure_lookup_table()
    v = [x.co.copy() for x in b.verts]
    f = [tuple(x.index for x in face.verts) for face in b.faces]
    b.free()
    return v, f


def blob(m, centre, radii, sub=3, col=CREAM, sway=0.0, warp=0.0, seed=0, turn=(0, 0, 0)):
    v, f = ico(sub)
    mat = at(centre, turn, radii)
    n = len(m.v)
    for p in v:
        k = 1 + warp * nz(p, 1.7, seed) if warp else 1
        q = mat @ (p * k)
        m.vert(q, col(q) if callable(col) else col, sway(q) if callable(sway) else sway)
    m.f += [tuple(n + i for i in face) for face in f]
    return m


def skirt(m, radius, col, depth=0.3, top=0.04, sides=9):
    """What goes under the sand, so uneven ground never shows a gap."""
    revolve(m, [(radius * 0.45, -depth), (radius * 0.85, -depth * 0.4), (radius, top)], sides,
            lambda i, a, q: col, cap_top=True, cap_bottom=True)


def as_object(m, name="piece"):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(p) for p in m.v], [], m.f)
    me.update()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def modified(m, mods):
    """Runs [(kind, settings)] over a shape and gives back bare (verts, faces)."""
    ob = as_object(m, "working")
    for kind, values in mods:
        mod = ob.modifiers.new(kind, kind)
        for k, v in values.items():
            setattr(mod, k, v)
    deps = bpy.context.evaluated_depsgraph_get()
    done = bpy.data.meshes.new_from_object(ob.evaluated_get(deps))
    verts = [v.co.copy() for v in done.vertices]
    faces = [tuple(p.vertices) for p in done.polygons]
    old = ob.data
    bpy.data.objects.remove(ob)
    bpy.data.meshes.remove(old)
    bpy.data.meshes.remove(done)
    return verts, faces


def tri_count(faces):
    return sum(len(f) - 2 for f in faces)


def fused(m, voxel, tris, col, sway=None, carve=None, soften=0, after=0, bore=None):
    """Melts overlapping shapes into one skin, lets [carve] work it, then thins it to [tris].
    col(point, normal), sway(point)."""
    verts, faces = modified(m, [("REMESH", {"mode": "VOXEL", "voxel_size": voxel})])
    s = M()
    s.v, s.f = verts, faces
    if soften:
        s.v, s.f = modified(s, [("SMOOTH", {"factor": 0.5, "iterations": soften})])
    if carve:
        ob = as_object(s)
        normals = [n.vector.copy() for n in ob.data.vertex_normals]
        bpy.data.objects.remove(ob)
        s.v = carve(s.v, normals)
        if after:
            s.v, s.f = modified(s, [("SMOOTH", {"factor": 0.6, "iterations": after})])
    if bore:
        cutter = as_object(bore, "cutter")
        s.v, s.f = modified(s, [("BOOLEAN", {"operation": "DIFFERENCE", "object": cutter, "solver": "EXACT"})])
        bpy.data.objects.remove(cutter)
    have = tri_count(s.f)
    if have > tris:
        s.v, s.f = modified(s, [("DECIMATE", {"ratio": tris / have})])
    ob = as_object(s)
    normals = [n.vector.copy() for n in ob.data.vertex_normals]
    bpy.data.objects.remove(ob)
    s.c = [col(p, n) for p, n in zip(s.v, normals)]
    s.a = [sway(p) if sway else 0.0 for p in s.v]
    return s


# --- the last coat ------------------------------------------------------------------------------

def occlusion(ob, reach, rays=22):
    """How hemmed in each corner is, 0 to 1."""
    me = ob.data
    tree = BVHTree.FromPolygons([v.co for v in me.vertices], [tuple(p.vertices) for p in me.polygons])
    ways = []
    for i in range(rays):
        up = (i + 0.5) / rays
        a, r = i * 2.39996, math.sqrt(1 - up * up)
        ways.append((math.cos(a) * r, math.sin(a) * r, up))
    out = []
    for v, vn in zip(me.vertices, me.vertex_normals):
        n = vn.vector
        side = n.orthogonal().normalized()
        other = n.cross(side)
        start = v.co + n * reach * 0.04
        shut, whole = 0.0, 0.0
        for x, y, z in ways:
            d = side * x + other * y + n * z
            hit = tree.ray_cast(start, d, reach)
            whole += z
            if hit[0] is not None:
                shut += z * (1 - hit[3] / reach) ** 0.5
        out.append(shut / whole)
    return out


def finish(name, m, budget, H=None, sharp=45, ao=0.55, reach=0.25, base_shade=1.0, lift=1.0,
           double=False, mottle=0.09, grain=1.6):
    """One object, painted: gradient up it, big soft patches, dark corners."""
    ob = as_object(m, name)
    me = ob.data
    layer = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    for i, c in enumerate(m.c):
        layer.data[i].color = (c.x, c.y, c.z, m.a[i])
    b = bmesh.new()
    b.from_mesh(me)
    bmesh.ops.recalc_face_normals(b, faces=b.faces)
    for f in b.faces:
        f.smooth = True
    b.to_mesh(me)
    b.free()
    me.update()
    if tri_count([p.vertices for p in me.polygons]) > budget:
        mod = ob.modifiers.new("thin", "DECIMATE")
        mod.ratio = (budget - 2) / tri_count([p.vertices for p in me.polygons])
        deps = bpy.context.evaluated_depsgraph_get()
        done = bpy.data.meshes.new_from_object(ob.evaluated_get(deps))
        ob.modifiers.clear()
        ob.data = me = done
        me.name = name
    me.set_sharp_from_angle(angle=math.radians(sharp))
    layer = me.color_attributes["Col"]
    top = H or max(v.co.z for v in me.vertices)
    shut = occlusion(ob, reach)
    normals = [n.vector.copy() for n in me.vertex_normals]
    for v, n, s in zip(me.vertices, normals, shut):
        p = v.co
        r, g, bl, a = layer.data[v.index].color
        c = Vector((r, g, bl))
        h = clamp(p.z / top)
        # Cool, mossy and dim low down; light and warm towards the top.
        low = 1 - smooth(-0.05, 0.42, h + 0.12 * nz(p, grain * 1.7, 3))
        c = mix(c, Vector((c.x * 0.62, c.y * 0.72, c.z * 0.78)), low * 0.8 * base_shade)
        c = mix(c, DEEP_MOSS, max(0, nz(p, grain * 2.6, 9) + 0.1) * low * 0.9 * base_shade)
        high = smooth(0.55, 1.0, h)
        c = mix(c, Vector((c.x * 1.14, c.y * 1.09, c.z * 0.98)), high * lift)
        face_up = smooth(0.35, 1.0, n.z) * lift
        c = mix(c, Vector((c.x * 1.13, c.y * 1.11, c.z * 1.03)), face_up * 0.75)
        c = mix(c, Vector((c.x * 0.8, c.y * 0.83, c.z * 0.95)), smooth(0.15, 1.0, -n.z) * 0.7)
        # Big soft strokes: warmer here, cooler there.
        k = nz(p, grain, 1)
        w = nz(p, grain * 0.8, 5)
        c = Vector((c.x * (1 + mottle * (1.6 * k + 0.5 * w)), c.y * (1 + mottle * 1.6 * k),
                    c.z * (1 + mottle * (1.6 * k - 0.6 * w))))
        d = ao * smooth(0.06, 0.85, s)
        c = Vector((c.x * (1 - d * 0.9), c.y * (1 - d), c.z * (1 - d * 0.72)))
        layer.data[v.index].color = (clamp(c.x), clamp(c.y), clamp(c.z), a)
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.use_backface_culling = not double
    face = mat.node_tree.nodes["Principled BSDF"]
    face.inputs["Roughness"].default_value = 0.85
    face.inputs["Metallic"].default_value = 0.0
    face.inputs["Base Color"].default_value = (1, 1, 1, 1)
    me.materials.clear()
    me.materials.append(mat)
    me.color_attributes.active_color = layer
    me.color_attributes.render_color_index = me.color_attributes.find("Col")
    return ob


# --- corals -------------------------------------------------------------------------------------

def coral_brain():
    import numpy as np
    verts, faces = ico(6)
    n = len(verts)
    edges = set()
    for f in faces:
        for a, b in zip(f, f[1:] + f[:1]):
            edges.add((min(a, b), max(a, b)))
    e = np.array(sorted(edges))
    i0, i1 = e[:, 0], e[:, 1]
    deg = np.bincount(np.concatenate([i0, i1]), minlength=n).astype(float)

    def lap(x):
        s = np.bincount(i0, x[i1], n) + np.bincount(i1, x[i0], n)
        return s / deg - x

    # Two chemicals chasing each other (Gray-Scott) wander into a brain coral's ridges.
    luck = np.random.default_rng(4)
    u, v = np.ones(n), np.zeros(n)
    for s in luck.choice(n, 160, replace=False):
        u[s], v[s] = 0.5, 0.5
    near = np.zeros(n)
    near[v > 0] = 1
    for _ in range(2):
        near = np.maximum(near, (lap(near) + near > 0).astype(float))
    u[near > 0], v[near > 0] = 0.5, 0.35
    for _ in range(9000):
        uvv = u * v * v
        u += 0.82 * lap(u) - uvv + 0.037 * (1 - u)
        v += 0.41 * lap(v) + uvv - (0.037 + 0.060) * v
    ridge = np.clip((v - 0.06) / 0.2, 0, 1)
    for _ in range(14):
        ridge += 0.6 * lap(ridge)
    ridge = np.clip((ridge - ridge.mean()) * 1.35 + 0.5, 0, 1)
    ridge = ridge * ridge * (3 - 2 * ridge)

    m = M()
    R = 0.6
    groove = hx("6b3a34")
    body = hx("c28d42")
    crest = hx("ecd08e")
    for p, k in zip(verts, ridge):
        k = float(k)
        d = p.normalized()
        lumps = 1 + 0.13 * nz(d, 1.5, 2) + 0.05 * nz(d, 3.3, 8)
        r = R * lumps * (0.9 + 0.135 * k)
        z = d.z * r * 0.86
        flare = 1.0
        if z < 0:
            flare = 1.0 + 0.04 * smooth(0, -0.12, z)
            z *= 0.55
        q = Vector((d.x * r * flare, d.y * r * flare, z + 0.04))
        col = ramp([(0.0, groove), (0.45, body), (1.0, crest)], k)
        col = mix(col, ROSE, smooth(0.0, 0.5, nz(d, 1.6, 6)) * 0.45)
        m.vert(q, col)
    m.f = faces
    have = tri_count(faces)
    m2 = M()
    ob = as_object(m)
    lay = ob.data.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    for i, c in enumerate(m.c):
        lay.data[i].color = (*c, 0)
    ob.data.color_attributes.active_color = lay
    mod = ob.modifiers.new("thin", "DECIMATE")
    mod.ratio = 2500 / have
    deps = bpy.context.evaluated_depsgraph_get()
    done = bpy.data.meshes.new_from_object(ob.evaluated_get(deps))
    bpy.data.objects.remove(ob)
    cols = done.color_attributes["Col"].data
    for v_, c in zip(done.vertices, cols):
        m2.vert(v_.co, Vector(c.color[:3]))
    m2.f = [tuple(p.vertices) for p in done.polygons]
    # A skirt under the dome, and two knobs budding at its side.
    skirt(m2, 0.4, hx("7a5a3c"), 0.3, -0.12, 10)
    return finish("coral_brain", m2, 2500, sharp=60, ao=0.45, reach=0.09, base_shade=0.8, mottle=0.06)


def coral_table(name="coral_table"):
    m = M()
    luck = random.Random(11)
    stem_col = hx("8a5a45")
    spine = curve([(0.05, 0, -0.3), (0.0, 0.02, 0.0), (-0.08, 0.02, 0.25), (0.02, 0, 0.52), (0.05, 0, 0.74)], 4)
    tube(m, spine, lambda t: 0.27 - 0.15 * math.sin(t * math.pi * 0.85) + 0.02, 10,
         lambda t, a, p: mix(stem_col, hx("b07a50"), t), tip="flat",
         lump=lambda t, a: 1 + 0.18 * nz((math.cos(a) * 2, math.sin(a) * 2, t * 3), 1, 4))

    def plate(centre, R, tilt, seed, sides, hue):
        P = M()
        mid = hx("b3673c")
        rim = hx("f0d6a0")
        inner = hue
        under = hx("7b4152")
        # (part of the radius, height, colour) from under the middle, round the thick lip, to the top.
        prof = [(0.16, -0.17, under * 0.8), (0.45, -0.085, under), (0.76, -0.052, under * 1.1),
                (0.945, -0.05, mid), (1.0, -0.008, rim * 0.95), (0.985, 0.045, CREAM),
                (0.925, 0.062, rim), (0.855, 0.03, inner), (0.66, 0.022, mix(inner, mid, 0.5)),
                (0.45, 0.038, inner), (0.24, 0.03, mix(inner, mid, 0.6)), (0.09, 0.05, mid)]

        def edge(a):
            d = Vector((math.cos(a), math.sin(a), 0))
            return 1 + 0.16 * nz(d, 1.6, seed) + 0.075 * nz(d, 4.2, seed + 3)

        def shape(a, i):
            f, z, _ = prof[i]
            k = 1 + (edge(a) - 1) * smooth(0.1, 0.9, f)
            wave = 0.085 * nz((math.cos(a) * 1.4, math.sin(a) * 1.4, seed), 1.3, 2) * f * f
            rib = 0.022 * math.sin(a * 17 + seed + 3 * nz((math.cos(a), math.sin(a), 0), 2, seed))
            rib *= smooth(0.15, 0.6, f) * (1 - smooth(0.8, 0.95, f))
            return k, wave + rib * (1.6 if i < 3 else 0.7)

        def col(i, a, q):
            c = prof[min(i, len(prof) - 1)][2]
            if i in (7, 8, 9, 10):
                c = mix(c, hx("8f4a44"), max(0, math.sin(a * 17 + seed)) * 0.25)
                c = mix(c, rim, smooth(0.2, 0.6, nz(q, 5, seed)) * 0.55)
            return c

        revolve(P, [(f * R, z * (0.75 + R * 0.35)) for f, z, _ in prof], sides, col, shape=shape)
        # Little nubs budding over the top, thickest near the middle.
        for _ in range(int(R * 9)):
            a, f = luck.uniform(0, TAU), math.sqrt(luck.uniform(0.0, 0.2))
            q = Vector((math.cos(a) * f * R, math.sin(a) * f * R, 0.02 * (0.75 + R * 0.35)))
            tube(P, [q, q + Vector((math.cos(a) * 0.015, math.sin(a) * 0.015, 0.028))],
                 lambda t: 0.04 - 0.012 * t, 5, lambda t, a_, p: mix(inner, CREAM, t),
                 start=False)
        P.move(at(centre, tilt))
        m.add(P)

    if name == "coral_shelf":
        # Brackets up a leaning post, like a fungus on a tree: none of them level, none the same size.
        rim_was, inner_way = hx("9a7f68"), (0.5, 0.42, 0.52, 0.34, 0.26)
        for i, R in enumerate(inner_way):
            a, up = 2.2 * i + 0.4, 0.22 + 0.2 * i
            out = R * 0.72
            plate((math.cos(a) * out, math.sin(a) * out, up), R,
                  (math.radians(-13 * math.sin(a)), math.radians(13 * math.cos(a)), a), 20 + 5 * i, 22,
                  mix(hx("76506e"), hx("a8796a"), i / 4))
        for i, c in enumerate(m.c):
            # Duller lips than the tables have, so the two don't read as one coral.
            m.c[i] = mix(c, rim_was, 0.9) if c.x > 0.85 and c.y > 0.75 else c
        return finish(name, m, 2300, sharp=55, ao=0.6, reach=0.3, base_shade=0.55, mottle=0.12)
    plate((0.07, 0.0, 0.8), 0.9, (math.radians(5), math.radians(-7), 0.4), 1, 40, hx("c57d36"))
    tube(m, curve([(-0.02, 0, 0.25), (-0.34, -0.1, 0.34), (-0.56, -0.2, 0.44)], 4),
         lambda t: 0.12 - 0.03 * t, 8, lambda t, a, p: mix(stem_col, hx("b07a50"), t), tip="flat")
    plate((-0.56, -0.22, 0.47), 0.48, (math.radians(-6), math.radians(-11), 1.9), 7, 30, hx("c4745a"))
    tube(m, curve([(0.03, 0, 0.6), (0.24, 0.1, 0.85), (0.34, 0.14, 1.05)], 4),
         lambda t: 0.09 - 0.025 * t, 8, lambda t, a, p: mix(stem_col, hx("b07a50"), t), tip="flat")
    plate((0.34, 0.15, 1.09), 0.43, (math.radians(9), math.radians(8), 3.1), 13, 28, hx("d99a4a"))
    return finish("coral_table", m, 2500, sharp=55, ao=0.55, reach=0.3, base_shade=0.6, mottle=0.08)


def coral_shelf():
    return coral_table("coral_shelf")


def coral_antler():
    m = M()
    luck = random.Random(23)

    def branch(base, way, length, r, level):
        way = way.normalized()
        bend = way.orthogonal().normalized() * luck.uniform(-0.12, 0.12) * length
        mid = base + way * length * 0.5 + bend
        up = (way + UP * 0.75).normalized()
        end = mid + up * length * 0.52
        line = curve([base, mid, end], 4)
        tube(m, line, lambda t: r * (1 - 0.22 * t), 8, lambda t, a, p: CREAM, start=True)
        if level > 0:
            n = 2
            for k in range(n):
                i = luck.randint(3, len(line) - 2) if k else len(line) - 2
                out = way.orthogonal().normalized()
                out.rotate(Matrix.Rotation(luck.uniform(0, TAU), 3, way))
                d = (up * 0.8 + out * luck.uniform(0.6, 1.0) + UP * 0.25)
                branch(line[i], d, length * luck.uniform(0.62, 0.8), r * 0.76, level - 1)
        elif luck.random() < 0.8:
            i = luck.randint(3, 5)
            out = way.orthogonal().normalized()
            out.rotate(Matrix.Rotation(luck.uniform(0, TAU), 3, way))
            tube(m, [line[i], line[i] + (out + UP * 0.7).normalized() * length * 0.34],
                 lambda t: r * (0.85 - 0.15 * t), 7, lambda t, a, p: CREAM)

    for k, (a, tilt, ln) in enumerate(((0.3, 0.75, 0.43), (2.5, 0.85, 0.4), (4.4, 0.7, 0.44), (1.4, 0.15, 0.5),
                                       (5.5, 1.0, 0.32))):
        d = Vector((math.cos(a) * tilt, math.sin(a) * tilt, 1.0))
        branch(Vector((math.cos(a) * 0.1, math.sin(a) * 0.1, 0.02)), d, ln, 0.085, 2 if k < 4 else 1)
    blob(m, (0, 0, 0.0), (0.27, 0.27, 0.13), 3, warp=0.25, seed=2)
    skirt(m, 0.2, CREAM, 0.3, 0.0, 10)
    top = max(p.z for p in m.v)
    # The tips pale, found by being far from the foot.
    def col(p, n):
        far = math.hypot(math.hypot(p.x, p.y), max(p.z, 0))
        t = clamp(far / (top * 1.05))
        c = ramp([(0.0, hx("6b4350")), (0.3, hx("a9503a")), (0.62, hx("cf8a45")), (0.86, hx("eecb8c")),
                  (1.0, hx("f8ecc8"))], t + 0.06 * nz(p, 6, 2))
        return mix(c, hx("8a4a5a"), smooth(0.25, 0.6, nz(p, 3.5, 4)) * (1 - t) * 0.8)

    def carve(verts, normals):
        # Small polyp bumps.
        return [p + n * 0.008 * max(0, nz(p, 24, 3)) for p, n in zip(verts, normals)]

    s = fused(m, 0.022, 2900, col, carve=carve)
    return finish("coral_antler", s, 3000, sharp=65, ao=0.45, reach=0.18, base_shade=0.6, mottle=0.06)


def coral_fan():
    """A flat sea fan: ribs grown towards a scatter of points, then laced across."""
    m = M()
    luck = random.Random(7)
    base = Vector((0, 0, 0.16))

    def outline(x, z):
        # A broad lopsided heart of a fan.
        dx, dz = x - 0.04, z - 0.16
        a = math.atan2(dx, max(dz, 1e-4))
        r = math.hypot(dx, dz)
        limit = 1.24 * (1 - 0.2 * (a / 1.5) ** 2) * (1 + 0.07 * math.sin(a * 6 + 1.0))
        return dz > 0.02 + abs(dx) * 0.1 and abs(a) < 1.28 and r < limit

    # Main ribs by hand (they carry the silhouette), twigs off them, then finer ones.
    nodes = []   # (point, parent)
    chains = []

    def chain(start, target, segs, wob):
        p0 = nodes[start][0]
        side = Vector((-(target.z - p0.z), 0, target.x - p0.x)).normalized()
        sign = luck.choice((-1, 1))
        ids = [start]
        for i in range(1, segs + 1):
            t = i / segs
            p = p0.lerp(target, t) + side * sign * math.sin(t * math.pi) * wob
            p += Vector((luck.uniform(-0.018, 0.018), 0, luck.uniform(-0.018, 0.018)))
            nodes.append((p, ids[-1]))
            ids.append(len(nodes) - 1)
        chains.append(ids)
        return ids

    nodes.append((base, None))
    trunk = chain(0, Vector((0.02, 0, 0.36)), 2, 0.02)
    hub = trunk[-1]
    ends = [(-0.98, 0.62, 0.11), (-0.72, 1.1, 0.07), (-0.24, 1.36, 0.06), (0.3, 1.33, -0.06),
            (0.79, 1.04, -0.07), (0.99, 0.56, -0.1)]
    mains = [chain(hub if 0 < i < 5 else trunk[1], Vector((x, 0, z)), 9, w)
             for i, (x, z, w) in enumerate(ends)]
    seconds = []
    for ids in mains:
        for j, at_ in enumerate((2, 4, 6, 7)):
            p = nodes[ids[at_]][0]
            d = (p - nodes[ids[at_ - 1]][0]).normalized()
            turn = (0.62 if j % 2 else -0.62) * luck.uniform(0.85, 1.2)
            d = Matrix.Rotation(turn, 3, "Y") @ d
            reach = 0.44
            while reach > 0.14 and not outline((p + d * reach).x, (p + d * reach).z):
                reach -= 0.04
            if reach > 0.14:
                seconds.append(chain(ids[at_], p + d * reach, 4, 0.03))
    children = [0] * len(nodes)
    weight = [1] * len(nodes)
    for i in range(len(nodes) - 1, 0, -1):
        weight[nodes[i][1]] += weight[i]
    heaviest = max(weight)

    def depth(p):
        return 0.07 * math.sin(p.x * 2.2) * (p.z / 1.4) + 0.05 * (p.z / 1.4) ** 2

    def col_at(p):
        d = clamp((p - base).length / 1.2)
        c = ramp([(0.0, hx("351a38")), (0.35, hx("6e2848")), (0.68, hx("bd4c55")), (1.0, hx("f2ab7c"))], d)
        return c

    def sway_at(p):
        return clamp((p - base).length / 1.25) ** 1.6

    def radius_of(i):
        return 0.02 + 0.08 * (weight[i] / heaviest) ** 0.5

    for ids in chains:
        pts = [nodes[i][0] + Vector((0, depth(nodes[i][0]), 0)) for i in ids]
        rs = [radius_of(i) for i in ids]
        rs[0] = min(rs[0], rs[1] * 1.25)

        def r(t, rs=rs):
            x = t * (len(rs) - 1)
            i = min(int(x), len(rs) - 2)
            return rs[i] + (rs[i + 1] - rs[i]) * (x - i)

        cols = [col_at(p) for p in pts]
        sw = [sway_at(p) for p in pts]
        tube(m, pts, r, 4, lambda t, a, p: col_at(p),
             lambda t, sw=sw: sw[min(int(round(t * (len(sw) - 1))), len(sw) - 1)],
             tip="point", start=False, flat=0.8, side_hint=(0, 1, 0))
    # The blade between the ribs: one webbed leaf, notched deeply between its lobes and ragged
    # at the rim, darker than the ribs that hold it. Fine veins are painted along it.
    along = [math.atan2(x - 0.02, z - 0.30) for x, z, _ in ends]
    NU, NV = 64, 9

    def rim(a):
        near = min(range(len(along)), key=lambda i: abs(along[i] - a))
        x, z, _ = ends[near]
        long_ = math.hypot(x - 0.02, z - 0.30)
        off = abs(a - along[near])
        lobe = 1 - 0.42 * smooth(0.10, 0.27, off)
        frill = 1 + 0.06 * math.sin(a * 23 + 1) + 0.05 * math.sin(a * 41) + 0.05 * nz((a * 3, 0, 0), 2, 4)
        return max(0.12, (long_ - 0.02) * lobe * frill)

    lo, hi = along[0] - 0.14, along[-1] + 0.14
    # A face, a back and a rim between them, so that edge on it is still something.
    faces = []
    for side in (-1, 1):
        grid = []
        for j in range(NV + 1):
            v = j / NV
            line = []
            for i in range(NU + 1):
                a = lo + (hi - lo) * i / NU
                r = 0.03 + (rim(a) - 0.03) * v ** 0.85
                p = Vector((0.02 + math.sin(a) * r, 0, 0.30 + math.cos(a) * r))
                wave = 0.028 * math.sin(a * 13 + v * 3) * v ** 1.5
                vein = 0.5 + 0.5 * math.cos(a * 58 + 6 * nz(p, 3, 2))
                c = col_at(p) * (0.55 + 0.2 * vein + 0.25 * v ** 3)
                # The growing edge is pale.
                c = mix(c, hx("ffd2a6"), smooth(0.72, 1.0, v) * 0.7)
                thick = 0.046 - 0.028 * v
                line.append(m.vert(p + Vector((0, depth(p) + wave + side * thick * 0.5, 0)), c, sway_at(p)))
            grid.append(line)
        faces.append(grid)
        for j in range(NV):
            for i in range(NU):
                m.f.append((grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]))
    front, back = faces
    edge = [(0, i) for i in range(NU)] + [(j, NU) for j in range(NV)] \
        + [(NV, i) for i in range(NU, 0, -1)] + [(j, 0) for j in range(NV, 0, -1)]
    for k, (j0, i0) in enumerate(edge):
        j1, i1 = edge[(k + 1) % len(edge)]
        m.f.append((front[j0][i0], front[j1][i1], back[j1][i1], back[j0][i0]))
    blob(m, (0, 0, 0.07), (0.2, 0.14, 0.13), 2, col=hx("5a3a42"), warp=0.3, seed=5)
    skirt(m, 0.11, hx("5a3a42"), 0.3, 0.07)
    return finish("coral_fan", m, 6500, H=1.4, sharp=70, ao=0.2, reach=0.08, base_shade=0.45,
                  lift=0.9, mottle=0.06)


def coral_tubes():
    m = M()
    luck = random.Random(3)
    #        x      y     height  radius lean
    pipes = [(0.02, 0.08, 1.2, 0.135, 0.05), (-0.24, -0.02, 0.9, 0.12, 0.3), (0.26, -0.06, 0.78, 0.125, 0.34),
             (-0.06, -0.2, 0.55, 0.115, 0.36), (0.14, 0.27, 0.62, 0.095, 0.4), (-0.3, 0.2, 0.5, 0.085, 0.5),
             (0.34, 0.2, 0.36, 0.08, 0.6), (-0.4, -0.2, 0.3, 0.075, 0.7), (0.22, -0.3, 0.27, 0.075, 0.7)]
    hues = [hx("8e5a86"), hx("7a4a7c"), hx("a0627e"), hx("c08a48")]
    for k, (x, y, h, r, lean) in enumerate(pipes):
        hue = hues[(0, 1, 2, 0, 1, 2, 3, 1, 3)[k]]
        out = Vector((x, y, 0)).normalized() if (x, y) != (0, 0) else Vector((1, 0, 0))
        foot = Vector((x * 0.55, y * 0.55, -0.02))
        mid = foot + out * lean * h * 0.3 + UP * h * 0.5
        top = mid + (UP + out * lean * 0.25).normalized() * h * 0.52
        line = resample(curve([foot, mid, top], 8), 7)
        sides = 12 if r > 0.1 else 9
        n = len(line) - 1

        def rad(t, r=r, k=k):
            return r * (0.72 + 0.22 * t + 0.09 * math.sin(t * 9 + k * 2) + 0.12 * smooth(0.82, 1.0, t))

        def col(t, a, p, hue=hue, h=h):
            c = mix(hue * 0.62, hue, smooth(0.0, 0.6, t))
            c = mix(c, mix(hue, CREAM, 0.55), smooth(0.75, 1.0, t))
            return mix(c, OCHRE, smooth(0.2, 0.55, nz(p, 6, 4)) * 0.4)

        lump = lambda t, a, k=k: 1 + 0.1 * nz((math.cos(a) * 1.8, math.sin(a) * 1.8, t * 4), 1, k) \
            + 0.035 * math.cos(a * 6 + t * 3)
        tube(m, line, rad, sides, col, tip="none", start=True, side_hint=(1, 0, 0), lump=lump)
        # The mouth: a rolled lip and the dark inside.
        way = (line[n] - line[n - 1]).normalized()
        outer = list(range(len(m.v) - sides, len(m.v)))
        side = Vector((1, 0, 0))
        side = (side - way * side.dot(way)).normalized()
        over = way.cross(side)
        prev = outer
        for rr, lift, c in ((1.0, 0.035, mix(hue, CREAM, 0.8)), (0.78, 0.04, mix(hue, CREAM, 0.6)),
                            (0.6, 0.0, hue * 0.55), (0.5, -0.12, hx("331a34")), (0.34, -0.3, hx("1c1024"))):
            ring = []
            for i in range(sides):
                a = TAU * i / sides
                q = line[n] + (side * math.cos(a) + over * math.sin(a)) * rad(1.0) * rr * lump(1.0, a) \
                    + way * lift
                ring.append(m.vert(q, c))
            for i in range(sides):
                j = (i + 1) % sides
                m.f.append((prev[i], prev[j], ring[j], ring[i]))
            prev = ring
        m.f.append(tuple(prev))
    blob(m, (0, 0.0, 0.0), (0.42, 0.37, 0.15), 3, col=hx("6a455c"), warp=0.35, seed=9)
    skirt(m, 0.3, hx("5a3f4c"), 0.3, -0.02)
    return finish("coral_tubes", m, 2500, H=1.2, sharp=55, ao=0.5, reach=0.14, base_shade=0.55, mottle=0.08)


def coral_ruffle():
    m = M()
    luck = random.Random(19)
    # (turn, distance out, width in radians, height, flare, wave)
    petals = []
    for ring, (count, rad, tall, flare, span) in enumerate(((3, 0.04, 0.6, 0.1, 2.5), (4, 0.11, 0.53, 0.2, 1.95),
                                                            (5, 0.18, 0.38, 0.27, 1.6))):
        for k in range(count):
            petals.append((ring, TAU * k / count + ring * 0.71 + luck.uniform(-0.2, 0.2), rad,
                           span * luck.uniform(0.9, 1.08), tall * luck.uniform(0.86, 1.14), flare, luck.uniform(0, 6)))
    for ring, turn, rad, span, tall, flare, ph in petals:
        inner = ring / 2
        face = mix(hx("a8404f"), hx("cc6a52"), inner)
        lip = mix(hx("f0cf9c"), hx("eab183"), luck.random())

        def where(u, v, turn=turn, rad=rad, span=span, tall=tall, flare=flare, ph=ph):
            s = u * 2 - 1
            a = turn + s * span / 2
            round_ = max(0.0, 1 - abs(s) ** 2.6) ** 0.5
            h = tall * (0.34 + 0.66 * round_)
            out = rad + 0.04 + flare * v ** 1.7 + 0.06 * v * (1 - s * s)
            frill = math.sin(u * 13 + ph) * 0.045 * v ** 2
            out += frill
            z = 0.04 + h * (v ** 0.85) - 0.08 * flare * v ** 3 + math.sin(u * 17 + ph * 2) * 0.022 * v ** 3
            return (math.cos(a) * out, math.sin(a) * out, z)

        def col(u, v, side, face=face, lip=lip):
            c = ramp([(0.0, hx("4f2a45")), (0.35, face * 0.85), (0.7, face), (0.88, mix(face, lip, 0.25)),
                      (1.0, lip)], v)
            if side < 0:
                c = mix(c, hx("7a3560"), 0.3 * (1 - v))
            vein = max(0.0, math.cos(u * 26 + v * 2)) ** 3
            return mix(c, lip, vein * smooth(0.25, 0.7, v) * 0.28)

        sheet(m, 22, 6, where, col, thick=lambda u, v: 0.042 - 0.026 * v)
    blob(m, (0, 0, 0.03), (0.22, 0.22, 0.1), 2, col=hx("4f2a45"), warp=0.3, seed=1)
    skirt(m, 0.2, hx("4a3040"), 0.3, 0.02)
    m.move(Matrix.Diagonal((0.85, 0.85, 1.05, 1)))
    return finish("coral_ruffle", m, 5200, H=0.75, sharp=60, ao=0.5, reach=0.16,
                  base_shade=0.35, mottle=0.07)


def anemone():
    m = M()
    luck = random.Random(5)
    foot = hx("7a2f40")
    skin = hx("b8564a")
    prof = [(0.13, -0.3), (0.165, -0.06), (0.175, 0.01), (0.135, 0.06), (0.118, 0.13), (0.128, 0.2),
            (0.152, 0.245), (0.15, 0.27), (0.11, 0.272), (0.05, 0.262)]
    cols = [foot, foot, foot, skin, skin, mix(skin, ROSE, 0.6), hx("e8a080"), hx("d8705a"), hx("8a3448"),
            hx("5c2038")]
    revolve(m, prof, 18, lambda i, a, q: mix(cols[i], CREAM, max(0, math.cos(a * 9)) * 0.22 if 2 < i < 7 else 0),
            shape=lambda a, i: (1 + 0.05 * math.sin(a * 9) * (2 < i < 7), 0.0))
    for ring, (count, rad, ln, lean, th) in enumerate(((18, 0.135, 0.17, 1.15, 0.019), (14, 0.1, 0.18, 0.65, 0.019),
                                                       (8, 0.05, 0.15, 0.22, 0.017))):
        for k in range(count):
            a = TAU * k / count + ring * 0.4 + luck.uniform(-0.12, 0.12)
            out = Vector((math.cos(a), math.sin(a), 0))
            p0 = out * rad + UP * 0.255
            d = (out * lean + UP).normalized()
            L = ln * luck.uniform(0.82, 1.2)
            mid = p0 + d * L * 0.55
            curl = Vector((-out.y, out.x, 0)) * luck.uniform(-0.05, 0.05)
            end = mid + (d * 0.6 + UP * luck.uniform(-0.55, 0.8) + out * 0.55).normalized() * L * 0.55 + curl * 1.6
            line = resample(curve([p0, mid, end], 5), 4)
            tube(m, line, lambda t, th=th: th * (1.15 - 0.45 * t), 5,
                 lambda t, a_, p: ramp([(0, hx("a8485a")), (0.45, hx("e58c78")), (0.8, hx("f4c0a0")),
                                        (1, hx("fdecc8"))], t),
                 lambda t: t ** 1.2, start=False)
    return finish("anemone", m, 2500, H=0.45, sharp=70, ao=0.45, reach=0.08, base_shade=0.35, mottle=0.05)


# --- weed ---------------------------------------------------------------------------------------

def blade(m, base, way, side, length, width, col, sway, nu=8, nv=2, droop=0.3, ruffle=0.0, phase=0.0,
          cup=0.0, wavy=0.0):
    """A thin leaf from [base] heading [way], broad across [side], drooping and frilled."""
    way = Vector(way).normalized()
    side = Vector(side)
    side = (side - way * side.dot(way)).normalized()
    normal = way.cross(side).normalized()
    if normal.z < 0:
        normal = -normal

    def where(u, v):
        s = v * 2 - 1
        w = width * (math.sin(math.pi * min(1.0, 0.1 + u * 0.9)) ** 0.75) * (1 - 0.3 * u)
        w *= 1 + wavy * math.sin(u * 15 + phase + (2.0 if s > 0 else 0))
        p = Vector(base) + way * length * u - UP * droop * length * u * u
        p += side * s * w * 0.5
        p += normal * (ruffle * math.sin(u * 17 + phase + (1.7 if s > 0 else 0)) * abs(s) ** 1.5 * (0.3 + u * 0.7)
                       + cup * s * s * w)
        return p

    sheet(m, nu, nv, where, lambda u, v, sd: col(u, v), lambda u, v: sway(u))


def kelp_tall():
    """Three stalks from one holdfast, long wavy straps trailing from them into a small canopy."""
    m = M()
    luck = random.Random(31)
    olive, amber = hx("5c6128"), hx("c2902f")
    current = Vector((0.85, -0.35, 0))
    #        height, foot, lean of the top, blades (the tallest carries most)
    stalks = [(6.4, (0.02, 0.03), (0.55, -0.1), 46), (5.2, (-0.1, -0.05), (-0.85, 0.25), 36),
              (3.8, (0.08, -0.1), (0.35, -0.85), 26)]
    for si, (height, foot, lean, count) in enumerate(stalks):
        f = Vector((foot[0], foot[1], 0))
        l = Vector((lean[0], lean[1], 0))
        pts = [f * 0.4 - UP * 0.3, f + UP * 0.15]
        for k, h in enumerate((0.25, 0.45, 0.65, 0.84, 1.0)):
            wig = Vector((luck.uniform(-0.2, 0.2), luck.uniform(-0.2, 0.2), 0))
            pts.append(f + l * h ** 1.4 + wig + UP * height * h)
        line = resample(curve(pts, 8), 16)
        tube(m, line, lambda t: 0.042 * (1 - 0.6 * t) + 0.008, 4,
             lambda t, a, p: mix(hx("45441f"), hx("9a782c"), t), lambda t, hh=height: (t * hh / 6.4) ** 1.3,
             tip="point", start=True)
        for k in range(count):
            # Crowding towards the top.
            top_one = k >= count * 0.7                  # the last third make the canopy
            t = 0.84 + 0.16 * luck.random() if top_one else 0.1 + 0.76 * ((k + 0.5) / (count * 0.7)) ** 0.75
            x = t * 16
            i = min(int(x), 15)
            p = line[i].lerp(line[i + 1], x - i)
            turn = k * 2.39996 + si * 1.7 + luck.uniform(-0.4, 0.4)
            out = Vector((math.cos(turn), math.sin(turn), 0))
            high = smooth(0.6, 1.0, t)
            out = (out + current * (0.25 + 0.55 * high)).normalized()
            L = luck.uniform(0.85, 1.2)
            way = out + UP * (luck.uniform(0.25, 1.1) * (1 - high) + luck.uniform(-0.05, 0.4) * high)
            across = Vector((-out.y, out.x, 0)) + UP * luck.uniform(-0.5, 0.5)
            hue = mix(olive, amber, luck.random() * 0.5 + 0.45 * t)
            tall = p.z / 6.4
            blade(m, p, way, across, L, luck.uniform(0.2, 0.3),
                  lambda u, v, hue=hue, t=t: mix(mix(hue * 0.75, mix(hue, hx("e6c562"), t), u), hx("e9cd72"),
                                                 0.4 * (v == 0.5) * (1 - u)),
                  lambda u, tall=tall: clamp(tall ** 1.3 + u * 0.45 * (1 - tall * 0.3)),
                  nu=7, nv=1, droop=luck.uniform(0.5, 0.95), ruffle=0.06, phase=k * 1.9, wavy=0.3)
            if k % 7 == 1:
                v, faces = ico(1)
                d = way.normalized()
                mat = Matrix.Translation(p + d * 0.08) @ d.to_track_quat("Z", "Y").to_matrix().to_4x4() \
                    @ Matrix.Diagonal((0.05, 0.05, 0.085, 1))
                n = len(m.v)
                for q in v:
                    m.vert(mat @ q, mix(hx("a5852c"), hx("eccb6a"), (q.z + 1) / 2), clamp(tall ** 1.3))
                m.f += [tuple(n + j for j in face) for face in faces]
    for k in range(7):
        a = k * TAU / 7 + 0.4
        tube(m, [Vector((0, 0, 0.2)), Vector((math.cos(a) * 0.16, math.sin(a) * 0.16, 0.05)),
                 Vector((math.cos(a) * 0.34, math.sin(a) * 0.34, -0.1))], lambda t: 0.045 - 0.025 * t, 3,
             lambda t, a_, p: hx("4d4228"), tip="point", start=False)
    return finish("kelp_tall", m, 2200, H=6.4, sharp=70, ao=0.25, reach=0.25, base_shade=0.6, double=True,
                  mottle=0.09, grain=1.1)


def kelp_low():
    m = M()
    luck = random.Random(13)
    for k in range(12):
        a = k * 2.39996
        out = Vector((math.cos(a), math.sin(a), 0))
        lean = 0.2 + 0.064 * k
        way = UP + out * lean
        L = 1.35 - 0.045 * k + luck.uniform(-0.08, 0.08)
        hue = mix(hx("59662e"), hx("8a5a2c"), luck.random())
        tip = mix(hx("c7a03e"), hx("b9663a"), luck.random())
        blade(m, out * 0.05 + UP * -0.02, way, Vector((-out.y, out.x, 0)), L, 0.33 + luck.uniform(-0.03, 0.06),
              lambda u, v, hue=hue, tip=tip: mix(ramp([(0, hue * 0.6), (0.5, hue), (1, tip)], u), hx("e4c468"),
                                                 0.5 * (v == 0.5) * u + 0.12 * (v != 0.5)),
              lambda u: u ** 1.4, nu=12, nv=2, droop=0.14 + 0.024 * k, ruffle=0.05, phase=k * 2.0, cup=0.06)
    skirt(m, 0.1, hx("4a3c28"), 0.3, 0.03, 7)
    return finish("kelp_low", m, 600, H=1.2, sharp=75, ao=0.3, reach=0.15, base_shade=0.5, double=True)


def eelgrass():
    m = M()
    luck = random.Random(41)
    for k in range(12):
        a = k * 2.39996
        r = 0.02 + 0.11 * math.sqrt((k + 0.5) / 12)
        base = Vector((math.cos(a) * r, math.sin(a) * r, -0.04))
        out = Vector((math.cos(a), math.sin(a), 0))
        bend = Vector((0.55, 0.2, 0)) * 0.5 + out * 0.45
        L = luck.uniform(0.45, 0.78)
        hue = mix(hx("3f6e46"), hx("5f8a3a"), luck.random())
        tip = mix(hx("a9c05a"), hx("d2b65c"), luck.random())
        side = Vector((-out.y, out.x, 0))

        def where(u, v, base=base, bend=bend, L=L, side=side):
            w = 0.033 * (1 - u ** 3 * 0.92)
            p = base + UP * L * (u - 0.22 * u * u) + bend * L * u * u * 0.75
            return p + side * (v - 0.5) * w

        sheet(m, 6, 1, where, lambda u, v, sd, hue=hue, tip=tip: ramp([(0, hue * 0.55), (0.55, hue), (1, tip)], u),
              lambda u, v: u ** 1.3)
    for k in range(3):
        a = k * TAU / 3
        base = Vector((math.cos(a) * 0.05, math.sin(a) * 0.05, -0.02))
        m.vert(base + Vector((0.03, 0, 0)), hx("34502e"))
        m.vert(base + Vector((-0.03, 0, 0)), hx("34502e"))
        m.vert(Vector((0, 0, -0.3)), hx("2c3a26"))
        n = len(m.v)
        m.f.append((n - 3, n - 2, n - 1))
    return finish("eelgrass", m, 150, H=0.7, sharp=80, ao=0.2, reach=0.1, base_shade=0.45, double=True)


def ribbon_weed():
    """A thick clump of broad ribbons, each standing up and curling over at its tip."""
    m = M()
    luck = random.Random(1154)
    for k in range(17):
        a = k * 2.39996
        r = 0.03 + 0.27 * math.sqrt((k + 0.5) / 17)
        base = Vector((math.cos(a) * r, math.sin(a) * r * 0.7, -0.05))
        out = Vector((math.cos(a), math.sin(a), 0))
        lean = Vector((0.42, 0.12, 0)) * luck.uniform(0.4, 1.0) + out * (0.1 + r * 0.7)
        L = luck.uniform(0.62, 1.0) * (1.05 - r)
        hue = mix(hx("2f6a34"), hx("5a8c2e"), luck.random())
        tip = mix(hx("7fae3c"), hx("b0c24e"), luck.random())
        turn = a + luck.uniform(-0.7, 0.7)
        side = Vector((-math.sin(turn), math.cos(turn), 0))
        phase = luck.uniform(0, TAU)

        def where(u, v, base=base, lean=lean, L=L, side=side, phase=phase):
            w = 0.105 * (0.6 + 0.4 * smooth(0, 0.3, u)) * (1 - smooth(0.55, 1.0, u) * 0.93)
            p = base + UP * L * (u - 0.3 * u ** 3) + lean * L * u * u * 0.9
            return p + side * ((v - 0.5) * w + 0.03 * math.sin(u * 5 + phase) * u)

        sheet(m, 7, 2, where, lambda u, v, sd, hue=hue, tip=tip: ramp([(0, hue * 0.5), (0.5, hue), (1, tip)], u)
              * (1.0 if abs(v - 0.5) > 0.2 else 0.8), lambda u, v: u ** 1.3)
    return finish("ribbon_weed", m, 500, H=1.0, sharp=80, ao=0.2, reach=0.1, base_shade=0.45, double=True)


# --- little things ------------------------------------------------------------------------------

def barnacles():
    m = M()
    luck = random.Random(17)
    # A crust of stone for them to sit on.
    crust = lambda q: mix(hx("6e5a50"), hx("8a6a5e"), nz(q, 9, 2) + 0.4)
    blob(m, (0, 0, -0.012), (0.27, 0.23, 0.055), 2, col=crust, warp=0.35, seed=3)
    placed = []
    tries = 0
    while len(placed) < 15 and tries < 2000:
        tries += 1
        x, y = luck.uniform(-0.21, 0.21), luck.uniform(-0.18, 0.18)
        r = luck.uniform(0.03, 0.068) * (1.15 - math.hypot(x, y) * 1.4)
        if r < 0.022 or (x / 0.23) ** 2 + (y / 0.2) ** 2 > 1:
            continue
        if any(math.hypot(x - a, y - b) < (r + c) * 0.86 for a, b, c in placed):
            continue
        placed.append((x, y, r))
    for x, y, r in placed:
        z = 0.012 + 0.026 * (1 - (x / 0.27) ** 2 - (y / 0.23) ** 2)
        h = r * luck.uniform(1.0, 1.5)
        hue = mix(CREAM, mix(ROSE, hx("cfc0b0"), luck.random()), luck.random() * 0.7)
        B = M()
        prof = [(r, -0.02), (r * 0.82, h * 0.6), (r * 0.56, h), (r * 0.36, h * 0.86), (r * 0.2, h * 0.55)]
        cols = [hue * 0.7, hue, mix(hue, Vector((1, 1, 1)), 0.45), hx("7a4a5a"), hx("3a2434")]
        revolve(B, prof, 7, lambda i, a, q: cols[i] * (1.0 if int(a / TAU * 7 + 0.5) % 2 else 0.84),
                shape=lambda a, i: (1 + 0.12 * math.cos(a * 3.5 + x * 40) * (i < 3),
                                    0.14 * r * math.cos(a * 3 + y * 50) * (i == 2)), cap_bottom=False)
        B.move(at((x, y, z), (-y * 1.6 + luck.uniform(-0.15, 0.15), x * 1.6 + luck.uniform(-0.15, 0.15), 0)))
        m.add(B)
    skirt(m, 0.17, hx("5a4a44"), 0.3, -0.02, 8)
    return finish("barnacles", m, 800, H=0.14, sharp=40, ao=0.55, reach=0.05, base_shade=0.2, mottle=0.06,
                  grain=7)


def starfish():
    m = M()
    N, rings = 30, [0.0, 0.36, 0.68, 0.9, 1.0]
    R = 0.19
    hue = hx("cc6230")

    def reach(a):
        k = (math.cos(5 * a) + 1) / 2
        arm = int(((a + TAU / 10) % TAU) / (TAU / 5))
        return (0.36 + 0.64 * k ** 1.25) * (1, 0.93, 1.05, 0.9, 1.0)[arm]

    def bend(a, f):
        return a + 0.22 * f * f * math.sin(int(((a + TAU / 10) % TAU) / (TAU / 5)) * 2.3 + 0.7)

    for side in (1, -1):
        ids = []
        hub = None
        for j, f in enumerate(rings):
            if j == 0:
                q = Vector((0, 0, 0.066 if side > 0 else -0.004))
                hub = m.vert(q, mix(hue, CREAM, 0.25) if side > 0 else hx("e0b07a"))
                continue
            row = []
            for k in range(N):
                a = TAU * k / N
                r = R * reach(a) * f
                arm_mid = max(0.0, math.cos(5 * a)) ** 3
                thick = 0.07 * (1 - 0.45 * f ** 2) * (0.62 + 0.38 * max(0, math.cos(5 * a)))
                if j == len(rings) - 1:
                    z = 0.012
                else:
                    z = 0.012 + (thick if side > 0 else -0.016)
                q = Vector((math.cos(bend(a, f)) * r, math.sin(bend(a, f)) * r, z))
                c = mix(hue, hx("a43c34"), smooth(0.2, 0.9, f) * 0.5)
                c = mix(c, hx("f2c27a"), arm_mid * (0.9 if j % 2 == 0 else 0.15))
                c = mix(c, hx("f6dca0"), smooth(0.93, 1.0, f) * 0.6)
                if side < 0:
                    c = hx("e0b07a")
                row.append(m.vert(q, c))
            ids.append(row)
        for k in range(N):
            j = (k + 1) % N
            tri = (hub, ids[0][k], ids[0][j])
            m.f.append(tri if side > 0 else tri[::-1])
            for a, b in zip(ids, ids[1:]):
                quad = (a[k], b[k], b[j], a[j])
                m.f.append(quad if side > 0 else quad[::-1])
    for arm in range(5):
        for f, side in ((0.34, 0.012), (0.5, -0.012), (0.68, 0.006)):
            a = TAU * arm / 5
            r = R * reach(a) * f
            q = Vector((math.cos(bend(a, f)) * r - math.sin(a) * side, math.sin(bend(a, f)) * r + math.cos(a) * side,
                        0.012 + 0.07 * (1 - 0.45 * f * f) - 0.006))
            tube(m, [q, q + UP * 0.006], lambda t: 0.0062, 4, lambda t, a_, p: hx("e8a860"), start=False,
                 tip="point")
    skirt(m, 0.05, hx("9a5a38"), 0.3, 0.0, 6)
    return finish("starfish", m, 600, H=0.08, sharp=75, ao=0.25, reach=0.03, base_shade=0.1, mottle=0.06,
                  grain=14)


def urchin():
    m = M()
    luck = random.Random(29)
    centre = Vector((0, 0, 0.075))
    blob(m, centre, (0.078, 0.078, 0.062), 2, col=hx("3c2145"))
    n = 46
    for i in range(n):
        z = 1 - (i + 0.5) / n * 1.45
        r = math.sqrt(max(0, 1 - z * z))
        a = i * 2.39996
        d = Vector((math.cos(a) * r, math.sin(a) * r, z)).normalized()
        p0 = centre + Vector((d.x * 0.06, d.y * 0.06, d.z * 0.048))
        L = 0.072 * luck.uniform(0.75, 1.2) * (1.1 if z > 0 else 0.85)
        way = (d + Vector((0, 0, 0.18))).normalized()
        hue = mix(hx("542a62"), hx("7c3050"), luck.random())
        tube(m, [p0, p0 + way * L], lambda t: 0.0115 - 0.005 * t, 4,
             lambda t, a_, p, hue=hue: mix(hue * 0.6, mix(hue, hx("d8808a"), 0.7), t ** 4),
             tip="point", start=False)
    skirt(m, 0.05, hx("352038"), 0.3, 0.05, 6)
    return finish("urchin", m, 700, H=0.2, sharp=55, ao=0.55, reach=0.05, base_shade=0.15, mottle=0.04,
                  grain=12, lift=0.35)


def valve(m, R, open_, nu, nv, flutes, depth, col_out, col_in, thick, wave, lip_col, ridge=0.012):
    """One half of a shell: a fan from the hinge (at the origin) towards +Y, cupped upwards."""
    V = M()

    def where(u, v):
        s = u * 2 - 1
        a = s * 1.22
        f = 0.06 + 0.94 * v
        scallop = abs(math.sin(u * math.pi * flutes))
        reach = R * f * (1 - 0.13 * s * s) * (1 + wave * 0.45 * (scallop - 0.6) * v ** 3)
        x = math.sin(a) * reach * 1.08 + s * R * 0.17 * (1 - v) ** 2
        y = math.cos(a) * reach * 0.95 + (R * 0.04)
        dome = depth * R * math.sin(math.pi * min(1, f * 0.82)) ** 1.0 * (1 - 0.45 * s * s)
        z = -dome + ridge * R / 0.12 * (scallop ** 0.6 - 0.5) * f ** 0.8
        z += wave * R * 0.14 * math.sin(u * math.pi * flutes * 2 - math.pi / 2) * v ** 4
        return (x, y, z)

    def col(u, v, side):
        scallop = abs(math.sin(u * math.pi * flutes)) ** 0.6
        if side > 0:
            c = col_in(u, v)
        else:
            c = col_out(u, v) * (0.82 + 0.3 * scallop)
        return mix(c, lip_col, smooth(0.86, 1.0, v))

    # The grid's "up" (du x dv) is the cup's inside.
    sheet(V, nu, nv, where, col, thick=thick)
    V.move(Matrix.Rotation(open_, 4, "X"))
    m.add(V)


def scallop():
    m = M()
    out = lambda u, v: mix(mix(hx("a4503c"), hx("d88a5a"), v), hx("f0d0a0"), 0.6 * (math.sin(v * 17) > 0.55))
    inner = lambda u, v: mix(hx("d8907c"), hx("f6e4cc"), v)
    low = M()
    valve(low, 0.11, 0.0, 14, 3, 7, 0.22, out, inner, 0.007, 0.12, hx("f6dcb8"), ridge=0.007)
    low.move(at((0, -0.055, 0.028), (math.radians(8), 0, 0)))
    m.add(low)
    top = M()
    valve(top, 0.11, 0.0, 14, 3, 7, 0.2, out, inner, 0.007, 0.12, hx("f6dcb8"), ridge=0.007)
    # The lid: the same shell turned over about its own middle line and swung up on the hinge.
    top.move(Matrix.Diagonal((1, 1, -1, 1)))
    top.move(at((0, -0.055, 0.03), (math.radians(40), 0, 0)))
    m.add(top)
    for s in (-1, 1):
        blob(m, (s * 0.016, -0.054, 0.028), (0.022, 0.01, 0.009), 1, col=hx("b8604a"))
    m.move(Matrix.Rotation(math.pi, 4, "Z"))
    skirt(m, 0.035, hx("8a5a44"), 0.3, 0.008, 6)
    return finish("scallop", m, 500, H=0.14, sharp=65, ao=0.4, reach=0.035, base_shade=0.1, mottle=0.05,
                  grain=18)


def whelk():
    m = M()
    turns, sides, seg = 4.0, 11, 10
    n = int(turns * seg)
    grow = 0.69
    rings = []
    for i in range(n + 1):
        u = i / n
        th = u * turns * TAU
        k = math.exp(math.log(grow) * (turns - u * turns))
        R = 0.05 * k
        r = 0.047 * k
        axis_z = -0.19 * k
        c = Vector((math.cos(th) * R * 0.75, math.sin(th) * R * 0.75, -axis_z * -1.0))
        radial = Vector((math.cos(th), math.sin(th), 0))
        ring = []
        for j in range(sides):
            a = TAU * j / sides
            bump = 1 + 0.24 * max(0, math.cos(th * 5)) * max(0, math.cos(a - 0.7)) ** 3
            cord = 1 + 0.035 * math.cos(a * 9)
            flare = 1 + 0.16 * smooth(0.93, 1.0, u)
            p = c + radial * math.cos(a) * r * bump * cord * flare + UP * math.sin(a) * r * 1.3 * cord * flare
            band = 0.5 + 0.5 * math.sin(a * 4 + 1.0)
            col = mix(hx("c98d56"), hx("f0ddb4"), band)
            col = mix(col, hx("9a4a34"), 0.75 * (math.sin(a * 3 - 0.4) > 0.6))
            col = mix(col, hx("6a3448"), 0.7 * max(0, math.sin(a)) ** 6)
            col = mix(col, hx("e9c9a0"), 0.6 * max(0, math.cos(th * 5)) ** 2)
            col = mix(col, hx("7a4058"), (1 - u) * 0.5)
            ring.append(m.vert(p, col))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for j in range(sides):
            k2 = (j + 1) % sides
            m.f.append((a[j], a[k2], b[k2], b[j]))
    m.f.append(tuple(rings[0])[::-1])
    # The mouth, rolled in and rosy.
    prev = rings[-1]
    mid = sum((m.v[v] for v in prev), Vector()) / sides
    th = turns * TAU
    inward = Vector((math.sin(th), -math.cos(th), 0))
    for k, deep, col in ((1.04, -0.001, hx("f6dcc0")), (0.8, 0.004, hx("e89a86")), (0.55, 0.03, hx("b8585c")),
                         (0.25, 0.05, hx("6a2c40"))):
        ring = [m.vert(mid + (m.v[v] - mid) * k + inward * deep, col) for v in rings[-1]]
        for j in range(sides):
            k2 = (j + 1) % sides
            m.f.append((prev[j], prev[k2], ring[k2], ring[j]))
        prev = ring
    m.f.append(tuple(prev))
    # Lay it on its side, spire up and back.
    m.move(Matrix.Rotation(math.radians(110), 4, "Y"))
    m.move(Matrix.Rotation(math.radians(200), 4, "Z"))
    low = m.lowest()
    cx = sum(p.x for p in m.v) / len(m.v)
    cy = sum(p.y for p in m.v) / len(m.v)
    xs = [p.x for p in m.v]
    scale = 0.21 / max(max(xs) - min(xs), 1e-3)
    m.move(Matrix.Scale(scale, 4) @ Matrix.Translation((-cx, -cy, -low - 0.028)))
    skirt(m, 0.035, hx("9a7050"), 0.3, 0.012, 6)
    return finish("whelk", m, 700, H=0.14, sharp=60, ao=0.45, reach=0.03, base_shade=0.1, mottle=0.04,
                  grain=18)


def sea_pearl_shell():
    m = M()
    out = lambda u, v: mix(ramp([(0, hx("4c3350")), (0.55, hx("86506a")), (1, hx("c88a78"))], v),
                           hx("e2c49c"), 0.45 * max(0, math.sin(v * 19 + math.sin(u * 9))) ** 2)
    inner = lambda u, v: ramp([(0, hx("a4607a")), (0.35, hx("d9908c")), (0.7, hx("f3d4bc")), (1, hx("fbefd6"))],
                              v + 0.06 * math.sin(u * 23))
    lip = hx("2f7a74")
    R = 0.72
    low = M()
    valve(low, R, 0.0, 36, 9, 6, 0.36, out, inner, 0.07, 1.0, lip, ridge=0.02)
    low.move(at((0, -0.36, 0.27), (math.radians(6), 0, 0)))
    m.add(low)
    top = M()
    valve(top, R, 0.0, 36, 9, 6, 0.3, out, lambda u, v: mix(inner(u, v), CREAM, 0.45), 0.065, 1.0, lip, ridge=0.02)
    top.move(Matrix.Diagonal((1, 1, -1, 1)))
    top.move(at((0, -0.36, 0.29), (math.radians(60), 0, 0)))
    m.add(top)
    # The pearl, and the soft mantle it rests on.
    blob(m, (0.02, -0.06, 0.2), (0.14, 0.14, 0.14), 3,
         col=lambda q: mix(hx("c9b8d8"), hx("fff6e8"), smooth(0.1, 0.34, q.z + q.x * 0.3)))
    blob(m, (0.02, -0.08, 0.07), (0.3, 0.24, 0.07), 2, col=hx("8a3f62"), warp=0.3, seed=2)
    blob(m, (0, -0.36, 0.23), (0.26, 0.11, 0.1), 2, col=hx("7a4a62"), warp=0.2, seed=4)
    m.move(Matrix.Rotation(math.pi, 4, "Z"))
    skirt(m, 0.3, hx("4c3a48"), 0.3, 0.07)
    return finish("sea_pearl_shell", m, 3000, H=0.95, sharp=55, ao=0.5, reach=0.22, base_shade=0.45, mottle=0.06)


# --- rock ---------------------------------------------------------------------------------------

def chisel(planes_count, size, seed, strata=0.09, bed=0.55, pits=0.06, keep_low=None, depth=0.35):
    """Works a melted shape into stone: broad flat faces knocked off it, beds that step in and
    out, and the sea's hollows."""

    def carve(verts, normals):
        luck = random.Random(seed)
        verts = [v.copy() for v in verts]
        # Water-worn swells first, so the cuts run across them.
        for i, (p, n) in enumerate(zip(verts, normals)):
            verts[i] = p + n * (size * 0.13 * nz(p, 1.0 / size / 0.9, seed) + size * 0.03 * nz(p, 2.3 / size, seed + 4))
        planes = []
        order = list(range(len(verts)))
        luck.shuffle(order)
        for i in order:
            if len(planes) >= planes_count:
                break
            p = verts[i]
            if any((p - c).length < size * 0.6 for c, _, _ in planes):
                continue
            n = normals[i] + Vector((luck.uniform(-.3, .3), luck.uniform(-.3, .3), luck.uniform(-.2, .35)))
            n.normalize()
            planes.append((p - n * size * depth * luck.uniform(0.15, 0.45), n, size * luck.uniform(0.85, 1.25)))
        for i, p in enumerate(verts):
            for c, n, reach in planes:
                d = (p - c).dot(n)
                if d > 0:
                    near = 1 - smooth(reach * 0.7, reach, (p - c).length)
                    p = p - n * min(d, size * 0.3) * 0.93 * near
            verts[i] = p
        if strata:
            for i, (p, n) in enumerate(zip(verts, normals)):
                q = p.z + 0.16 * p.x + 0.09 * p.y + 0.3 * bed * nz(p, 0.45 / bed, seed + 2)
                k = (q / bed) % 1.0
                thick = 0.6 + 0.7 * abs(nz((math.floor(q / bed) * 0.37, 0.5, 0.5), 3, seed))
                # A proud bed that rolls over at the top and is undercut below.
                step = smooth(0.0, 0.18, k) * (1 - smooth(0.75, 1.0, k)) - 0.6
                flat = Vector((n.x, n.y, 0))
                verts[i] = p + flat * step * strata * thick * 2 * smooth(-0.2, 0.9, p.z)
        if pits:
            for i, (p, n) in enumerate(zip(verts, normals)):
                h = max(0.0, nz(p, 2.6 / size, seed + 9) - 0.25)
                verts[i] = p - n * h * pits * 3
        return verts

    return carve


def rock_colour(seed, top, moss_from=0.55, grain=1.0, sand=0.9):
    """The island's warm grey-brown beds, moss on top, rust and plum crusts below."""
    beds = [hx("8d8072"), hx("ae9d84"), hx("75666a"), hx("bcab8e"), hx("9a816a"), hx("84787a")]

    def col(p, n):
        q = p.z + 0.16 * p.x + 0.09 * p.y + 0.3 * nz(p, 0.45 / grain, seed + 2)
        i = math.floor(q / (0.85 * grain))
        k = q / (0.85 * grain) - i
        c = beds[(i * 5 + seed) % len(beds)]
        c = mix(c, beds[((i + 1) * 5 + seed) % len(beds)], smooth(0.75, 1.0, k))
        c = mix(c, c * 0.68, smooth(0.3, 0.0, k))
        c = mix(c, c * 1.12, smooth(0.45, 0.7, k) * (1 - smooth(0.75, 1.0, k)))
        h = p.z / top
        low = 1 - smooth(0.12, 0.62, h + 0.22 * nz(p, 1.1 / grain, seed + 5))
        rust = smooth(0.08, 0.34, nz(p, 0.95 / grain, seed + 11))
        c = mix(c, mix(RUST, OCHRE, smooth(-0.1, 0.4, nz(p, 1.2 / grain, seed))), rust * (0.3 + 0.6 * low))
        plum = smooth(0.06, 0.3, nz(p, 0.8 / grain, seed + 23))
        c = mix(c, mix(PLUM, ROSE, smooth(0.0, 0.5, nz(p, 1.5 / grain, seed + 1))), plum * low * 0.95)
        dots = smooth(0.34, 0.5, nz(p, 2.3 / grain, seed + 31))
        c = mix(c, CREAM, dots * (1 - low) * smooth(0.1, 0.5, 1 - abs(n.z)) * 0.55)
        green = smooth(0.2, 0.72, n.z + 0.35 * nz(p, 1.3 / grain, seed + 7))
        green *= smooth(moss_from - 0.15, moss_from + 0.15, h + 0.2 * nz(p, 0.9 / grain, seed + 8))
        g = mix(MOSS, hx("8a9048"), smooth(-0.1, 0.4, nz(p, 2.0 / grain, seed + 13)))
        g = mix(g, DEEP_MOSS, smooth(0.1, 0.45, nz(p, 1.4 / grain, seed + 17)))
        c = mix(c, g, green)
        c = mix(c, hx("8f8670"), (1 - smooth(-0.05, sand * 0.4, p.z)) * 0.35)
        return c

    return col


def rock(name, shapes, voxel, tris, size, seed, top, planes, strata, bed, grain=1.0,
         pits=0.04, moss_from=0.55, reach=None, depth=0.35, after=1, bore=None):
    s = fused(shapes, voxel, tris, rock_colour(seed, top, moss_from, grain),
              carve=chisel(planes, size, seed, strata, bed, pits, depth=depth), after=after, bore=bore)
    for p in s.v:
        if p.z < -0.3:
            p.z = -0.3 + (p.z + 0.3) * 0.03
    return finish(name, s, tris, H=top, sharp=33, ao=0.5, reach=reach or size * 0.8, base_shade=0.35,
                  lift=0.8, mottle=0.07, grain=1.3 / grain)


def lumps(m, items, warp=0.18):
    for k, item in enumerate(items):
        centre, radii = item[0], item[1]
        turn = item[2] if len(item) > 2 else (0, 0, 0)
        blob(m, centre, radii, 4, warp=warp, seed=k + 1, turn=turn)


def limb(m, pts, radii, sides=20, flat=1.0):
    line = resample(curve(pts, 8), 20)

    def r(t):
        x = t * (len(radii) - 1)
        i = min(int(x), len(radii) - 2)
        return radii[i] + (radii[i + 1] - radii[i]) * (x - i)

    tube(m, line, r, sides, lambda t, a, p: CREAM, tip="round", start=True, flat=flat, side_hint=(0, 1, 0))


def rock_arch():
    m = M()
    # The stout left leg, split low down round a window the sea has worn through it.
    limb(m, [(-4.3, 0.1, -0.8), (-4.3, 0.0, 0.4), (-4.35, 0.0, 0.9)], [1.4, 1.35, 1.25], flat=1.2)
    limb(m, [(-4.75, 0.05, 0.6), (-5.2, 0.0, 1.8), (-4.8, 0.0, 2.9), (-3.8, 0.0, 3.7)], [0.75, 0.56, 0.66, 0.9],
         flat=1.55)
    limb(m, [(-3.25, 0.05, 0.6), (-2.75, 0.0, 1.8), (-2.9, 0.0, 2.9), (-3.4, 0.0, 3.7)], [0.7, 0.46, 0.5, 0.8],
         flat=1.55)
    # The span: climbing to a high shoulder, then a long dive to the slim, leaning right leg.
    limb(m, [(-3.9, 0.0, 3.4), (-2.8, -0.15, 4.9), (-1.2, 0.1, 5.6), (0.9, 0.2, 5.1), (2.8, 0.0, 4.2),
             (3.8, -0.1, 3.0)], [1.2, 1.2, 0.85, 0.58, 0.7, 0.8], flat=1.7)
    limb(m, [(3.55, -0.1, 3.5), (4.05, -0.05, 2.2), (3.65, 0.05, 1.0), (3.9, 0.1, -0.8)], [0.9, 0.68, 0.85, 1.35],
         flat=1.45)
    lumps(m, [
        ((-2.1, 0.1, 5.6), (1.5, 1.45, 0.72), (0, -0.12, 0)),    # the high crown
        ((-3.6, -0.2, 4.8), (1.05, 1.35, 1.0), (0, -0.7, 0)),
        ((-4.9, 0.4, 0.2), (0.95, 1.3, 1.1)),                     # foot boulders
        ((-3.55, -0.95, 0.1), (0.85, 0.8, 0.7)),
        ((4.35, -0.45, 0.2), (1.0, 1.05, 0.95)),
        ((3.3, -0.35, -0.05), (0.8, 0.8, 0.6)),
        ((3.0, 1.0, -0.1), (0.75, 0.75, 0.55)),
        ((4.1, -0.2, 3.3), (1.05, 1.2, 0.36), (0, 0.16, 0)),      # a ledge on the right
        ((-2.75, 0.2, 3.85), (0.8, 1.25, 0.34), (0, -0.28, 0)),   # and one under the span
    ], warp=0.14)
    # The window through the thick leg: an egg bored right through, a little aslant.
    window = M()
    v, f = ico(3)
    mat = at((-4.02, 0.0, 1.95), (0, math.radians(-12), math.radians(10)), (0.72, 5.0, 1.2))
    for p in v:
        window.vert(mat @ p, CREAM)
    window.f = f
    return rock("rock_arch", m, 0.1, 9000, 1.5, 3, 6.3, 130, 0.085, 1.05, pits=0.015, moss_from=0.68,
                reach=1.4, depth=0.34, grain=1.1, bore=window, after=1)


def rock_shelf():
    m = M()
    limb(m, [(-1.4, 0.2, -0.7), (-1.5, 0.15, 0.5), (-1.25, 0.1, 1.4), (-0.7, 0.0, 2.2)], [1.25, 0.82, 0.72, 1.05],
         flat=1.25)
    lumps(m, [
        ((-0.2, 0.0, 2.55), (2.2, 1.7, 0.55), (0, 0.04, 0.1)),
        ((1.4, -0.15, 2.72), (1.75, 1.35, 0.4), (0, -0.07, -0.2)),
        ((-1.5, 0.25, 2.75), (1.35, 1.4, 0.5), (0, -0.14, 0)),
        ((-0.6, 0.1, 3.05), (1.2, 1.0, 0.35), (0, 0, 0.5)),
        ((-2.2, -0.4, 0.05), (0.85, 0.75, 0.6)),
        ((-0.6, 0.8, -0.1), (0.7, 0.65, 0.5)),
    ], warp=0.2)
    return rock("rock_shelf", m, 0.07, 4000, 0.9, 5, 3.4, 60, 0.075, 0.34, grain=0.75, moss_from=0.72, reach=0.9)


def rock_spire():
    m = M()
    limb(m, [(0, 0, -0.7), (0.05, 0, 0.8), (0.4, 0.1, 2.6), (0.55, 0.0, 4.3), (1.15, -0.05, 5.8), (1.3, 0.0, 6.7)],
         [1.65, 1.15, 0.95, 0.72, 0.68, 0.34])
    limb(m, [(-0.9, 0.3, -0.5), (-0.85, 0.35, 1.4), (-0.6, 0.3, 2.8), (-0.55, 0.3, 3.5)], [0.95, 0.65, 0.45, 0.2])
    lumps(m, [
        ((0.85, -0.15, 3.5), (0.75, 0.7, 0.32), (0, 0.2, 0)),
        ((0.55, 0.0, 5.15), (1.0, 0.85, 0.42), (0, -0.15, 0)),
        ((1.0, -0.5, 0.1), (0.95, 0.85, 0.7)),
        ((-0.3, -1.0, -0.05), (0.75, 0.7, 0.55)),
        ((0.1, 0.3, 1.9), (1.0, 0.95, 0.4), (0.1, 0, 0)),
    ], warp=0.2)
    return rock("rock_spire", m, 0.075, 3500, 0.95, 8, 6.9, 75, 0.07, 0.8, grain=1.05, moss_from=0.62, reach=0.9)


def rock_lump(name, seed, parts, top, planes, size):
    m = M()
    lumps(m, parts, warp=0.22)
    return rock(name, m, 0.055, 1500, size, seed, top, planes, 0.05, 0.36, grain=0.6, moss_from=0.6, reach=0.6,
                depth=0.3)


def rock_lump_a():
    return rock_lump("rock_lump_a", 12, [((0, 0, 0.55), (1.3, 1.05, 0.95), (0.1, 0.18, 0.3)),
                                         ((0.85, 0.4, 0.25), (0.75, 0.7, 0.55)),
                                         ((-0.75, -0.35, 0.15), (0.7, 0.65, 0.5))], 1.6, 22, 0.8)


def rock_lump_b():
    return rock_lump("rock_lump_b", 21, [((-0.2, 0, 0.75), (0.85, 0.8, 1.25), (0, 0.28, 0.2)),
                                         ((0.55, 0.1, 0.35), (0.85, 0.75, 0.75), (0, -0.2, 0)),
                                         ((0.2, -0.55, 0.05), (0.55, 0.5, 0.42))], 2.0, 22, 0.75)


def rock_lump_c():
    return rock_lump("rock_lump_c", 34, [((0, 0, 0.3), (1.55, 1.15, 0.6), (0, -0.06, -0.2)),
                                         ((-0.35, 0.1, 0.75), (1.05, 0.9, 0.42), (0.05, 0.14, 0.3)),
                                         ((1.15, -0.45, 0.1), (0.55, 0.55, 0.4))], 1.2, 22, 0.75)


# --- old stonework ------------------------------------------------------------------------------

def stone(m, size, where, turn=(0, 0, 0), seed=0, col=None, bevel=0.035, rough=0.02, cuts=0):
    """A hewn block: bevelled, knocked a little out of true."""
    b = bmesh.new()
    bmesh.ops.create_cube(b, size=1)
    bmesh.ops.scale(b, vec=size, verts=b.verts)
    if cuts:
        bmesh.ops.subdivide_edges(b, edges=b.edges, cuts=cuts, use_grid_fill=True)
    if bevel:
        sharp = [e for e in b.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > 0.5]
        bmesh.ops.bevel(b, geom=sharp, offset=min(bevel, min(size) * 0.3), segments=1, affect="EDGES")
    luck = random.Random(seed * 13 + 1)
    half = [s / 2 for s in size]
    tone = col or mix(mix(hx("9a8c7a"), hx("b4a48a"), luck.random()), hx("82737a"), luck.random() * 0.5)
    mat = at(where, turn)
    b.verts.ensure_lookup_table()
    b.verts.index_update()
    n = len(m.v)
    for v in b.verts:
        q = v.co + Vector(noise.noise_vector(v.co * 2.3 + Vector((seed * 5.1, seed * 2.2, 0)))) * rough * 2
        p = mat @ q
        c = mix(tone, hx("c2b294"), 0.45 * smooth(0.6, 1.0, q.z / max(half[2], 1e-3)))
        c = mix(c, RUST, smooth(0.22, 0.5, nz(p, 2.0, 41)) * 0.45)
        m.vert(p, c)
    m.f += [tuple(n + v.index for v in f.verts) for f in b.faces]
    b.free()


def mossed(amount=1.0, seed=0):
    """Moss on what faces up, rose and plum crusts low down, over hewn stone."""

    def paint(ob):
        me = ob.data
        layer = me.color_attributes["Col"]
        for v, vn in zip(me.vertices, me.vertex_normals):
            p, n = v.co, vn.vector
            r, g, b, a = layer.data[v.index].color
            c = Vector((r, g, b))
            green = smooth(0.35, 0.8, n.z) * smooth(-0.12, 0.3, nz(p, 2.2, seed + 3)) * amount
            c = mix(c, mix(MOSS, hx("8a9048"), nz(p, 5, seed) + 0.4), green)
            low = 1 - smooth(0.05, 0.7, p.z)
            c = mix(c, PLUM, smooth(0.1, 0.4, nz(p, 2.6, seed + 8)) * low * 0.8 * amount)
            c = mix(c, ROSE, smooth(0.3, 0.55, nz(p, 4.0, seed + 12)) * low * 0.7 * amount)
            layer.data[v.index].color = (c.x, c.y, c.z, a)

    return paint


def slab(m, size, where, turn=(0, 0, 0), seed=0, col=None, along=6, bevel=0.035, chip=0.05, bite=None,
         dish=0.0):
    """One big dressed stone, long in X: chipped along its edges, maybe a corner gone, maybe worn
    hollow where feet went. col(local, normal) paints it."""
    b = bmesh.new()
    half = Vector(size) / 2
    xs = [-half.x + size[0] * i / along for i in range(along + 1)]
    # A rounded rectangle in Y and Z, swept along X.
    r = bevel
    section = [(-half.y + r, -half.z), (half.y - r, -half.z), (half.y, -half.z + r), (half.y, half.z - r),
               (half.y - r, half.z), (-half.y + r, half.z), (-half.y, half.z - r), (-half.y, -half.z + r)]
    rings = []
    for i, x in enumerate(xs):
        end = i in (0, along)
        ring = []
        for k, (y, z) in enumerate(section):
            p = Vector((x, y, z))
            if z > 0 and y < 0:           # the nosing takes the knocks
                c = max(0.0, nz((x * 2.3, k * 0.4, seed), 1.6, 5) - 0.05)
                p += Vector((0, c * chip * 2.2, -c * chip * 1.8))
            if end:
                p.x *= 1 - (r * 0.8) / half.x * (abs(z) > half.z * 0.7)
                p.x += nz((y * 3, z * 3, seed + i), 1.0, 2) * chip
            if z > 0:
                p.z -= dish * max(0.0, 1 - (x / (half.x * 0.7)) ** 2)
            if bite:
                p = bite(p)
            ring.append(b.verts.new(p))
        rings.append(ring)
    for a_, b_ in zip(rings, rings[1:]):
        for k in range(8):
            j = (k + 1) % 8
            b.faces.new((a_[k], a_[j], b_[j], b_[k]))
    b.faces.new(rings[0][::-1])
    b.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(b, faces=b.faces)
    b.normal_update()
    b.verts.index_update()
    mat = at(where, turn)
    n = len(m.v)
    for v in b.verts:
        m.vert(mat @ v.co, col(v.co, v.normal))
    m.f += [tuple(n + v.index for v in f.verts) for f in b.faces]
    b.free()


def stair_flight():
    """Six broad temple steps, climbing towards +Y (so they go down into the sea towards the front)."""
    m = M()
    luck = random.Random(6)
    rise, going, wide = 0.28, 0.5, 2.8

    def stone_paint(tone, height):
        def col(p, n):
            c = mix(hx("8f8274"), hx("a89a85"), tone)
            if n.z > 0.5:
                c = mix(hx("c6b795"), hx("d8c9a4"), tone)     # pale treads
            elif n.y < -0.5:
                c = c * 0.72                                  # risers in their own shade
            if p.z > height / 2 - 0.06 and p.y < -0.18:
                c = mix(c, hx("eadcb4"), 0.7)                 # the worn lip catches the light
            return mix(c, RUST, smooth(0.25, 0.55, nz((p.x, p.y, p.z + tone), 2.0, 41)) * 0.35)
        return col

    for i in range(6):
        top = rise * (i + 1)
        y = -1.5 + going * i + going / 2
        deep, tall = going + 0.07, top + 0.3
        split = (None, 0.45, None, -0.35, 0.15, None)[i]
        spans = [(-wide / 2, wide / 2)] if split is None else [(-wide / 2, split), (split, wide / 2)]
        for k, (a, b_) in enumerate(spans):
            w, cx = b_ - a - 0.02, (a + b_) / 2
            bite = None
            if i == 1 and b_ == wide / 2:
                def bite(p, w=w, tall=tall):
                    # The front corner has broken away.
                    over = (p.x - (w / 2 - 0.85)) + (-p.y - 0.0) * 1.3 + (p.z - tall / 2) * 0.5
                    if over > 0.12 and p.z > tall / 2 - 0.34:
                        return p - Vector((1, -1.3, 0.5)) * ((over - 0.12) / 2.94)
                    return p
            sink = 0.03 if (i == 3 and k == 0) else 0.0
            slab(m, (w, deep, tall), (cx, y, top - tall / 2 - sink), (0, sink * 0.6, 0), 7 * i + k,
                 stone_paint(luck.random(), tall), along=max(3, int(w * 3.2)), chip=0.055, bite=bite,
                 dish=0.022)
    # Low kerbs both sides: sloped copings, and a squat post at the foot.
    slope = math.atan2(rise, going)
    for side in (-1, 1):
        for k in range(3):
            y = -1.0 + k * 1.0 + 0.04
            z = rise * ((y + 1.5) / going + 0.5) + 0.06
            slab(m, (1.13, 0.27, 0.3), (side * (wide / 2 + 0.14), y, z - 0.04), (0, -slope, math.pi / 2),
                 90 + k + side, stone_paint(0.1 + 0.2 * k, 0.3), along=3, bevel=0.05, chip=0.03)
            # What the coping sits on.
            slab(m, (0.99, 0.25, z + 0.1), (side * (wide / 2 + 0.14), y, (z - 0.5) / 2), (0, 0, math.pi / 2),
                 60 + k + side, lambda p, n: hx("7d7068"), along=1, bevel=0.03, chip=0.02)
        slab(m, (0.36, 0.36, 0.72 if side < 0 else 0.5), (side * (wide / 2 + 0.15), -1.66, 0.04),
             (0, 0.05 * side, 0.08), 40 + side, stone_paint(0.6, 0.7), along=2, bevel=0.07, chip=0.04)
    for k, (p, size) in enumerate((((1.85, -0.95, 0.07), (0.45, 0.32, 0.2)), ((1.95, -0.35, 0.02), (0.24, 0.22, 0.16)))):
        slab(m, size, p, (luck.uniform(-.3, .3), luck.uniform(-.3, .3), luck.uniform(0, 3)), 50 + k,
             stone_paint(0.4, size[2]), along=2, bevel=0.05, chip=0.06)
    ob = finish("stair_flight", m, 1500, H=1.7, sharp=42, ao=0.55, reach=0.25, base_shade=0.55, lift=0.6)
    mossed(0.6, 2)(ob)
    return ob


def pillar_broken():
    m = M()
    sides = 24
    pale, dark = hx("b7a98c"), hx("6c5d58")
    # (radius, height, tone, carved): carved rows take the band's relief.
    rows = [(0.42, -0.3, 0.4, 0), (0.45, 0.02, 0.5, 0), (0.45, 0.2, 0.9, 0), (0.37, 0.27, 0.7, 0),
            (0.315, 0.34, 0.6, 0), (0.305, 0.9, 0.55, 0), (0.3, 1.28, 0.55, 0),
            # the iron ring's groove
            (0.3, 1.34, 0.7, 0), (0.245, 1.38, 0.05, 0), (0.245, 1.45, 0.05, 0), (0.3, 1.49, 0.7, 0),
            (0.296, 1.66, 0.55, 0),
            # the band
            (0.335, 1.71, 0.9, 0), (0.33, 1.75, 0.55, 1), (0.33, 1.84, 0.55, 2), (0.33, 1.93, 0.55, 3),
            (0.33, 2.11, 0.55, 5), (0.335, 2.16, 0.9, 0), (0.29, 2.2, 0.55, 0),
            (0.282, 2.62, 0.6, 0), (0.275, 2.82, 0.65, 0)]
    lanterns = [1.5 * math.pi, 0.5 * math.pi]

    def relief(a, k):
        return 0.0

    def col(i, a, q):
        r, z, tone, k = rows[min(i, len(rows) - 1)]
        c = mix(dark, pale, tone)
        if k:
            c = hx("675a64")
        c = mix(c, hx("8a7488"), smooth(0.1, 0.5, nz(q, 2.4, 3)) * 0.35)
        return c

    def shape(a, i):
        r, z, tone, k = rows[i]
        s = 1 + (relief(a, k) / r if k else 0.0) + 0.028 * nz((math.cos(a) * 2, math.sin(a) * 2, z * 1.6), 1, 5)
        chip = max(0.0, nz((math.cos(a) * 3.2, math.sin(a) * 3.2, z * 3.0), 1, 14) - 0.3) * (0.0 if k else 0.3)
        dz = 0.0
        if i == len(rows) - 1:
            dz = 0.2 * math.cos(a - 0.7) + 0.09 * nz((math.cos(a) * 2.5, math.sin(a) * 2.5, 0), 1, 8)
        return s - chip, dz

    revolve(m, [row[:2] for row in rows], sides, col, shape=shape, cap_top=False, cap_bottom=True)
    # The snapped top: a ragged slope of fresh stone.
    ring = list(range(len(m.v) - sides - 1, len(m.v) - 1))
    prev = ring
    for f, lift in ((0.66, 0.07), (0.33, 0.02)):
        new = []
        for i in range(sides):
            p = m.v[ring[i]]
            q = Vector((p.x * f, p.y * f, 2.86 + (p.z - 2.82) * f + lift * nz((p.x * 9, p.y * 9, f), 1, 2) * 3))
            new.append(m.vert(q, mix(hx("c9b896"), hx("97807a"), nz(q, 7, 1) + 0.4)))
        for i in range(sides):
            j = (i + 1) % sides
            m.f.append((prev[i], prev[j], new[j], new[i]))
        prev = new
    top = m.vert((0.02, 0.0, 2.9), hx("c9b896"))
    for i in range(sides):
        m.f.append((prev[i], prev[(i + 1) % sides], top))
    def round_(a, z, r=0.345):
        return Vector((math.cos(a) * r, math.sin(a) * r, z))

    carved = lambda t, a, p: hx("e6d6ac")
    for la in lanterns:
        # A lantern: ring, cap, glass with its light, foot.
        for size, z, c in (((0.17, 0.05, 0.05), 2.04, "e6d6ac"), ((0.11, 0.06, 0.17), 1.92, "f0ac42"),
                           ((0.15, 0.05, 0.045), 1.81, "e6d6ac"), ((0.05, 0.05, 0.05), 2.095, "e6d6ac")):
            stone(m, size, round_(la, z, 0.335), (0, 0, la + math.pi / 2), 3, col=hx(c), bevel=0.012, rough=0.0)
        for side in (-1, 1):
            stone(m, (0.022, 0.05, 0.18), round_(la + side * 0.19, 1.92, 0.34), (0, 0, la + math.pi / 2), 3,
                  col=hx("e6d6ac"), bevel=0.0, rough=0.0)
        # The sea running round between them: two waves.
        for z in (1.855, 2.0):
            pts = [round_(la + 0.42 + (math.pi - 0.84) * i / 16, z + 0.042 * math.sin(i / 16 * math.pi * 5))
                   for i in range(17)]
            tube(m, pts, lambda t: 0.022, 4, carved, tip="point")
    # The iron ring, rusted into its groove, and the loop a boat tied up to.
    iron = lambda t, a, p: mix(hx("3a3438"), RUST, smooth(-0.1, 0.4, nz(p, 7, 2)))
    pts = [round_(TAU * i / 24, 1.415, 0.278) for i in range(25)]
    tube(m, pts, lambda t: 0.033, 5, iron, tip="none", start=False, side_hint=(0, 0, 1))
    pts = [Vector((math.sin(TAU * i / 14) * 0.11, -0.335 - 0.03 * (1 - math.cos(TAU * i / 14)), 1.29 + 0.12 * math.cos(TAU * i / 14)))
           for i in range(15)]
    tube(m, pts, lambda t: 0.022, 5, iron, tip="none", start=False, side_hint=(0, 1, 0))
    stone(m, (0.34, 0.28, 0.26), (0.62, -0.25, 0.05), (0.3, -0.5, 0.7), 4, bevel=0.05, rough=0.03, cuts=1)
    stone(m, (0.2, 0.2, 0.16), (0.45, 0.42, 0.02), (-0.4, 0.2, 1.7), 5, bevel=0.04, rough=0.025)
    ob = finish("pillar_broken", m, 1800, H=3.0, sharp=36, ao=0.55, reach=0.12, base_shade=0.6, mottle=0.08)
    mossed(0.6, 5)(ob)
    return ob


def stone_lantern():
    m = M()
    base, pale = hx("8f8274"), hx("bcae92")
    lum = lambda s, seed: (lambda a, i: (1 + s * nz((math.cos(a) * 2, math.sin(a) * 2, i), 1, seed), 0.0))

    def turned(profile, sides, tones, spin=0.0, seed=1):
        P = M()
        revolve(P, profile, sides,
                lambda i, a, q: mix(mix(base, pale, tones[i]), hx("8a7280"), smooth(0.15, 0.5, nz(q, 4, seed)) * 0.4),
                shape=lum(0.035, seed))
        P.move(Matrix.Rotation(spin, 4, "Z"))
        m.add(P)

    turned([(0.3, -0.3), (0.31, 0.04), (0.29, 0.1), (0.2, 0.14)], 8, [0.1, 0.4, 0.9, 0.6], math.pi / 8, 1)
    turned([(0.19, 0.12), (0.125, 0.2), (0.105, 0.38), (0.105, 0.56), (0.14, 0.62)], 10, [0.5, 0.45, 0.4, 0.45, 0.7], 0, 2)
    turned([(0.14, 0.6), (0.25, 0.66), (0.265, 0.71), (0.21, 0.735)], 8, [0.2, 0.55, 1.0, 0.8], math.pi / 8, 3)
    # The empty light box: four posts, a sill and a lintel, open right through.
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        stone(m, (0.085, 0.085, 0.23), (math.cos(a) * 0.19, math.sin(a) * 0.19, 0.845), (0, 0, a), 20 + k,
              bevel=0.018, rough=0.006)
    turned([(0.2, 0.725), (0.18, 0.755), (0.05, 0.765)], 8, [0.0, 0.05, 0.0], math.pi / 8, 9)
    turned([(0.22, 0.945), (0.235, 0.985)], 8, [0.6, 0.6], math.pi / 8, 10)
    # The roof: a wide curled cap.
    roof = [(0.22, 0.975), (0.39, 0.99), (0.405, 1.035), (0.27, 1.075), (0.14, 1.14), (0.075, 1.175)]
    P = M()
    revolve(P, roof, 16,
            lambda i, a, q: mix(hx("75685f"), hx("b5a88c"), (0.0, 0.3, 0.95, 0.55, 0.7, 0.8)[i]),
            shape=lambda a, i: (1 + (0.07 * math.cos(a * 4) if i in (1, 2, 3) else 0),
                                (0.04 * max(0, math.cos(a * 4)) ** 4 if i in (1, 2) else 0)))
    m.add(P)
    turned([(0.075, 1.17), (0.055, 1.19), (0.085, 1.235), (0.07, 1.27), (0.02, 1.31)], 8, [0.3, 0.3, 0.8, 0.9, 1.0], 0, 12)
    ob = finish("stone_lantern", m, 1900, H=1.3, sharp=42, ao=0.6, reach=0.16, base_shade=0.5)
    mossed(1.0, 9)(ob)
    return ob


def wall_block():
    m = M()
    luck = random.Random(15)
    seed = 100
    heights = [(0.34, -0.14), (0.34, 0.2), (0.32, 0.53), (0.29, 0.83)]
    for row, (h, z) in enumerate(heights):
        x = -2.0 + (0.22 if row % 2 else 0.0)
        end = (2.0, 1.75, 0.95, -0.1)[row]
        while x < end - 0.2:
            w = luck.uniform(0.48, 0.82)
            w = min(w, end - x + 0.1)
            seed += 1
            sag = -0.1 * smooth(0.0, 2.0, x) * row / 2
            stone(m, (w - 0.03, luck.uniform(0.56, 0.66), h - 0.02), (x + w / 2, luck.uniform(-.035, .035),
                  z + sag), (luck.uniform(-.03, .03), luck.uniform(-.025, .025) + 0.07 * smooth(0.0, 1.6, x) * (row > 0),
                  luck.uniform(-.06, .06)), seed, bevel=0.06, rough=0.02, cuts=0)
            x += w
    # Capstones still on the standing end, and the tumble at the other.
    stone(m, (0.85, 0.74, 0.17), (-1.55, 0, 1.06), (0.02, -0.03, 0.05), 3, col=hx("b8aa90"), bevel=0.06, rough=0.02,
          cuts=0)
    for k, (p, s, t) in enumerate((((1.55, -0.55, 0.12), (0.62, 0.42, 0.3), (0.4, -0.25, 0.5)),
                                   ((2.0, 0.2, 0.08), (0.55, 0.5, 0.3), (-0.2, 0.5, -0.7)),
                                   ((0.75, -0.6, 0.03), (0.45, 0.36, 0.26), (0.15, 0.1, 1.1)),
                                   ((1.1, 0.55, 0.05), (0.5, 0.4, 0.24), (-0.3, -0.2, 0.2)),
                                   ((0.45, 0.05, 0.96), (0.6, 0.55, 0.22), (0.05, 0.33, 0.15)))):
        stone(m, s, p, t, 200 + k, bevel=0.07, rough=0.03)
    ob = finish("wall_block", m, 1500, H=1.2, sharp=40, ao=0.6, reach=0.2, base_shade=0.6)
    mossed(1.0, 4)(ob)
    return ob


def net_float():
    m = M()
    R, centre = 0.15, Vector((0, 0, 0.14))
    v, f = ico(3)
    sun = Vector((-0.45, -0.6, 0.65)).normalized()
    for p in v:
        d = p.normalized()
        c = mix(hx("0f4a4a"), hx("2f9a86"), smooth(-0.7, 0.8, d.dot(sun)))
        c = mix(c, hx("7fd6b8"), smooth(0.35, 0.75, -d.dot(sun)) * 0.7)   # light through the glass
        c = mix(c, hx("e8fff0"), smooth(0.86, 0.97, d.dot(sun)))
        m.vert(centre + d * R, c)
    m.f += f
    rope, lit = hx("8a6a42"), hx("c7a66c")
    col = lambda t, a, p: mix(rope, lit, smooth(0.0, 0.28, p.z))
    cords = 6
    for k in range(cords):
        for sign in (1, -1):
            pts = []
            for i in range(7):
                t = i / 6
                lat = -1.15 + 2.45 * t
                lon = TAU * k / cords + sign * t * TAU / cords * 2
                pts.append(centre + Vector((math.cos(lat) * math.cos(lon), math.cos(lat) * math.sin(lon),
                                            math.sin(lat))) * (R + 0.006))
            tube(m, pts, lambda t: 0.0075, 3, col, tip="none", start=False)
    knot = centre + UP * (R + 0.008)
    blob(m, knot, (0.035, 0.035, 0.026), 1, col=lit)
    tube(m, resample(curve([knot, knot + Vector((0.07, -0.02, 0.01)), Vector((0.2, -0.05, 0.12)),
                            Vector((0.25, -0.08, 0.012)), Vector((0.33, -0.02, 0.008))], 6), 14),
         lambda t: 0.01, 4, col, tip="point")
    skirt(m, 0.045, hx("6a5236"), 0.3, 0.0, 6)
    return finish("net_float", m, 900, H=0.3, sharp=50, ao=0.3, reach=0.02, base_shade=0.1, lift=0.3,
                  mottle=0.03, grain=10)


def drowned_boat():
    m = M()
    luck = random.Random(44)
    L = 3.6

    def beam(u):
        # u: 0 the stern, 1 the stem.
        return 0.72 * (math.sin(math.pi * (0.2 + 0.8 * u) * 0.985) ** 0.7 if u < 0.999 else 0.03) + 0.015

    def sheer(u):
        return 0.66 + 0.26 * smooth(0.55, 1.0, u) ** 1.5 + 0.07 * smooth(0.4, 0.0, u)

    def keel(u):
        return 0.36 * smooth(0.72, 1.0, u) ** 2 + 0.06 * smooth(0.2, 0.0, u)

    def hull(u, s, side, out=0.0):
        a = s * math.pi / 2
        y = side * (beam(u) + out) * math.sin(a) ** 0.62
        z = keel(u) + (sheer(u) - keel(u)) * (1 - math.cos(a)) ** 0.85
        return Vector((u * L - L / 2, y, z - out * math.cos(a)))

    paint_ = hx("2a6a6c")
    wood = [hx("8a5e40"), hx("9c6c46"), hx("78503a"), hx("a5784e")]
    strakes = 6
    for side in (1, -1):
        for i in range(strakes):
            s0, s1 = i / strakes, (i + 0.93) / strakes
            u0, u1, peel = 0.0, 1.0, 0.0
            if side < 0 and i == 3:
                u1 = 0.36           # a plank gone: the ribs show through
            if side < 0 and i == 4:
                u0 = 0.64
            if side > 0 and i == 4:
                peel = 0.3          # sprung at the stern
            if side < 0 and i == 2:
                peel = -0.001

            def where(u, v, s0=s0, s1=s1, u0=u0, u1=u1, peel=peel, side=side):
                t = u0 + (u1 - u0) * u
                jag = 0.0
                if u1 < 1 and u == 1:
                    jag = 0.05 * math.sin(v * 9)
                if u0 > 0 and u == 0:
                    jag = -0.05 * math.sin(v * 7)
                p = hull(t + jag, s0 + (s1 - s0) * v, side, 0.022 * (1 - v))
                k = max(0.0, 1 - t / 0.45) ** 2 * peel
                return p + Vector((0, side * k * 0.8, -k * 0.35))

            hue = wood[(i * 2 + (side > 0)) % 4]

            def col(u, v, sd, i=i, hue=hue, side=side):
                c = hue * (0.9 + 0.2 * abs(nz((u * 9, i, side), 1, 1)) + 0.1 * math.sin(u * 23 + i))
                if i >= 4:          # what is left of her paint
                    flake = smooth(-0.3, 0.1, nz((u * 7, v * 2 + i * 3, side * 4), 1, 6))
                    c = mix(c, paint_ if i == 4 else hx("d8c8a0"), flake)
                c = mix(c, c * 1.25, 0.8 if v > 0.9 else 0.0)
                return c

            sheet(m, 18, 2, where, col, thick=0.04)
    timber = lambda t, a, p: mix(hx("5a3a2e"), hx("9a6c48"), smooth(0.1, 0.8, p.z) + 0.15 * nz(p, 4, 2))
    # Ribs, standing a touch proud of the gunwale where it is broken.
    for k, u in enumerate((0.1, 0.21, 0.32, 0.43, 0.54, 0.65, 0.76, 0.86)):
        pts = []
        for j in range(-6, 7):
            s = abs(j) / 6
            side = 1 if j >= 0 else -1
            p = hull(u, s, side, -0.035)
            p.z += 0.02 * (j == 0) + (0.12 if (abs(j) == 6 and side < 0 and k in (3, 4)) else 0.0)
            pts.append(p)
        tube(m, pts, lambda t: 0.04, 6, timber, tip="flat", side_hint=(1, 0, 0))
    for side in (1, -1):
        # Gunwale; broken amidships on the open side.
        spans = ((0.0, 1.0),) if side > 0 else ((0.0, 0.38), (0.63, 1.0))
        for a, b in spans:
            pts = [hull(a + (b - a) * i / 14, 1.0, side, 0.015) + UP * 0.012 for i in range(15)]
            tube(m, pts, lambda t: 0.048, 6, lambda t, an, p: hx("c08a52") * (0.9 + 0.2 * nz(p, 6, 3)),
                 tip="flat", flat=0.8, side_hint=(0, 1, 0))
    # Keel and stem.
    pts = [Vector((u * L - L / 2, 0, keel(u) - 0.035)) for u in [i / 16 for i in range(17)]]
    pts += [Vector((L / 2 + 0.05, 0, 0.66)), Vector((L / 2 + 0.06, 0, 1.12))]
    tube(m, pts, lambda t: 0.06, 6, timber, tip="round")
    # Transom.
    sheet(m, 10, 4, lambda u, v: hull(0.004, abs(u * 2 - 1), 1 if u >= 0.5 else -1, -0.01)
          .lerp(Vector((-L / 2, (u * 2 - 1) * beam(0) * math.sin(abs(u * 2 - 1) * 1.57) ** 0.1 * 0.96, sheer(0) - 0.02)), v),
          lambda u, v, sd: mix(hx("7a4c36"), hx("a8784e"), v) * (0.85 if int(v * 4) % 2 else 1.0), thick=0.04)
    # Thwarts: one still seated, one slipped.
    for u, tilt, dz in ((0.3, 0.0, 0.0), (0.66, 0.42, -0.2)):
        w = beam(u) * 0.95
        stone(m, (0.24, w * 2 - 0.02, 0.055), (u * L - L / 2, 0, sheer(u) - 0.2 + dz), (tilt, 0.04, 0.06), int(u * 10),
              col=hx("b08054"), bevel=0.015, rough=0.008)
    # An oar gone overboard inside her.
    tube(m, [Vector((-1.2, 0.25, 0.3)), Vector((0.9, -0.1, 0.45))], lambda t: 0.03, 5, timber, tip="flat")
    stone(m, (0.55, 0.17, 0.035), (1.12, -0.14, 0.47), (0.2, -0.07, -0.16), 8, col=hx("a87a50"), bevel=0.012, rough=0.006)
    # Lay her over and sink her.
    m.move(at((0, 0, 0), (math.radians(37), math.radians(-8), 0)))
    m.move(Matrix.Translation((0, -0.2, -0.46 - m.lowest())))
    ob = finish("drowned_boat", m, 5000, H=1.2, sharp=40, ao=0.62, reach=0.3, base_shade=0.7, mottle=0.1, grain=2.2)
    # Growth: weed and crusts where the sea has had her longest.
    me = ob.data
    layer = me.color_attributes["Col"]
    for v, vn in zip(me.vertices, me.vertex_normals):
        p, n = v.co, vn.vector
        r, g, b, a = layer.data[v.index].color
        c = Vector((r, g, b))
        low = 1 - smooth(0.0, 0.55, p.z)
        c = mix(c, MOSS, smooth(0.0, 0.35, nz(p, 2.4, 3)) * smooth(0.2, 0.9, n.z) * 0.75)
        c = mix(c, mix(PLUM, ROSE, nz(p, 6, 2) + 0.5), smooth(0.15, 0.42, nz(p, 3.0, 12)) * low * 0.85)
        c = mix(c, CREAM, smooth(0.42, 0.55, nz(p, 7.0, 21)) * 0.7)
        layer.data[v.index].color = (c.x, c.y, c.z, a)
    return ob


# --- the sea passage ----------------------------------------------------------------------------

def cave_axis(y):
    """Where the passage's middle is, and how far it is to its wall and roof."""
    end = smooth(4.6, 7.0, abs(y))
    return (1.5 * math.sin(math.tau * y / 14.0), 2.15 + 0.55 * end + 0.12 * max(0, nz((y, 0, 0), 0.6, 3)),
            3.75 + 0.4 * end)


def cave_room(p):
    """Below 1 inside the clear way through."""
    cx, a, h = cave_axis(p.y)
    return abs((p.x - cx) / a) ** 2.6 + abs(max(p.z, 0.0) / h) ** 2.6


def cave_roof():
    m = M()
    ys = [-7.0 + 14.0 * i / 28 for i in range(29)]
    n = 24
    for i, y in enumerate(ys):
        cx, a, h = cave_axis(y)
        end = i in (0, len(ys) - 1)
        wide = 4.85 + 0.9 * nz((y, 1, 0), 0.32, 5) - 0.6 * smooth(5.0, 7.0, abs(y))
        high = 4.85 + 0.3 * nz((y, 2, 0), 0.5, 8) - 0.35 * smooth(5.0, 7.0, abs(y))
        outer, inner = [], []
        for k in range(n + 1):
            t = math.pi * k / n
            c, sn = math.cos(t), math.sin(t)
            # Ragged mouths: each end pushed in and out round the arch.
            jag_o = nz((t * 2.2, y, 0), 1.0, 11) * 0.9 if end else 0.0
            jag_i = nz((t * 2.6, y, 1), 1.0, 13) * 0.8 if end else 0.0
            lumpy = 1 + 0.13 * nz((c * 2.2, y * 0.45, sn * 2.2), 1.0, 21)
            ox = math.copysign(abs(c) ** 0.78, c) * wide * lumpy
            oz = sn ** 0.62 * high * lumpy
            outer.append(m.vert((ox, y + jag_o, oz if k not in (0, n) else -0.45), CREAM))
            ix = cx + math.copysign(abs(c) ** (2 / 2.6), c) * (a + 0.14)
            iz = sn ** (2 / 2.6) * (h + 0.14)
            inner.append(m.vert((ix, y + jag_i, iz if k not in (0, n) else -0.45), CREAM))
        if i:
            po, pi = prev
            for k in range(n):
                m.f.append((po[k], po[k + 1], outer[k + 1], outer[k]))
                m.f.append((pi[k], inner[k], inner[k + 1], pi[k + 1]))
            for k in (0, n):                   # the soles of the walls
                m.f.append((po[k], outer[k], inner[k], pi[k]) if k == 0 else (po[k], pi[k], inner[k], outer[k]))
        if end:
            for k in range(n):
                q = (outer[k], outer[k + 1], inner[k + 1], inner[k])
                m.f.append(q if i == 0 else q[::-1])
        prev = (outer, inner)
    b = bmesh.new()
    me = as_object(m).data
    b.from_mesh(me)
    bmesh.ops.recalc_face_normals(b, faces=b.faces)
    m.f = [tuple(v.index for v in f.verts) for f in b.faces]
    b.free()
    bpy.data.objects.remove(bpy.context.scene.collection.objects["piece"])
    # Boulders and ledges on the back and round the mouths.
    for k, (c, r) in enumerate((
            ((-3.6, -5.2, 1.0), (1.6, 1.5, 1.5)), ((3.9, -6.0, 0.4), (1.4, 1.1, 1.0)),
            ((-4.2, 5.4, 0.5), (1.3, 1.4, 1.1)), ((3.7, 5.6, 1.2), (1.5, 1.4, 1.6)),
            ((-2.4, 0.6, 4.5), (2.0, 2.2, 0.75)), ((2.9, -3.6, 4.0), (1.5, 1.7, 0.8)),
            ((3.0, 4.2, 3.9), (1.5, 1.6, 0.9)), ((-4.6, -0.8, 1.4), (1.0, 2.0, 1.2)),
            ((4.6, 1.2, 1.0), (0.95, 1.9, 1.3)), ((-1.6, -6.1, 4.3), (1.3, 0.9, 0.6)),
            ((1.0, 6.2, 4.35), (1.5, 0.8, 0.6)))):
        blob(m, c, r, 4, warp=0.2, seed=k + 40)
    # Tumbled knuckles of rock round each mouth, so neither is a clean-cut hole.
    luck = random.Random(8)
    for end in (-1, 1):
        cx, a_, h = cave_axis(7.0 * end)
        for k, deg in enumerate((12, 44, 71, 108, 139, 170)):
            t = math.radians(deg + luck.uniform(-9, 9))
            size = luck.uniform(0.45, 0.8) * (0.75 if 55 < deg < 125 else 1.0)
            c = (cx + math.cos(t) * (a_ + 0.55), end * (6.55 + luck.uniform(-0.45, 0.2)),
                 max(0.2, math.sin(t) ** 0.8 * (h + 0.3)))
            blob(m, c, (size, size * 0.85, size * luck.uniform(0.6, 0.85)), 3, warp=0.3, seed=60 + k + end * 7)
    voxel = 0.14
    verts, faces = modified(m, [("REMESH", {"mode": "VOXEL", "voxel_size": voxel})])
    s = M()
    s.v, s.f = verts, faces
    # The boulders must not fill the way through: cut it clear again, then the two skylights.
    cut = M()
    rings = []
    for i in range(61):
        y = -9.0 + 18.0 * i / 60
        cx, a, h = cave_axis(y)
        ring = [cut.vert((cx + math.copysign(abs(math.cos(t)) ** (2 / 2.6), math.cos(t)) * (a + 0.08),
                          y, math.copysign(abs(math.sin(t)) ** (2 / 2.6), math.sin(t))
                          * (h + 0.08 if math.sin(t) > 0 else 1.0)), CREAM)
                for t in [TAU * k / 32 for k in range(32)]]
        if rings:
            for k in range(32):
                cut.f.append((rings[-1][k], rings[-1][(k + 1) % 32], ring[(k + 1) % 32], ring[k]))
        rings.append(ring)
    cut.f.append(tuple(rings[0]))
    cut.f.append(tuple(rings[-1])[::-1])
    holes = [cut]
    for y, rx, ry, seed, skew in ((-7 + 14 / 3, 0.66, 0.66, 3, 0.0), (-7 + 28 / 3, 0.33, 1.32, 9, 0.22)):
        hole = M()
        cx = cave_axis(y)[0]
        rings = []
        for j, z in enumerate((2.4, 3.6, 4.4, 5.2, 7.5)):
            flare = 1.0 + 0.1 * j
            ring = []
            for k in range(20):
                t = TAU * k / 20
                jag = 1 + 0.34 * nz((math.cos(t) * 2.4, math.sin(t) * 2.4, z * 0.5), 1, seed)
                x = math.cos(t) * rx * jag * flare
                yy = math.sin(t) * ry * jag * flare
                if ry > rx:
                    x += 0.2 * nz((yy * 2.0, 0, 0), 1, seed)
                ring.append(hole.vert((cx + x + yy * skew, y + yy, z), CREAM))
            if rings:
                for k in range(20):
                    hole.f.append((rings[-1][k], rings[-1][(k + 1) % 20], ring[(k + 1) % 20], ring[k]))
            rings.append(ring)
        hole.f.append(tuple(rings[0])[::-1])
        hole.f.append(tuple(rings[-1]))
        holes.append(hole)

    def bore(shape, cutter_shape):
        cutter = as_object(cutter_shape, "cutter")
        b_ = bmesh.new()
        b_.from_mesh(cutter.data)
        bmesh.ops.recalc_face_normals(b_, faces=b_.faces)
        b_.to_mesh(cutter.data)
        b_.free()
        shape.v, shape.f = modified(shape, [("BOOLEAN", {"operation": "DIFFERENCE", "object": cutter,
                                                         "solver": "EXACT"})])
        bpy.data.objects.remove(cutter)

    for hole in holes:
        bore(s, hole)
    s.v, s.f = modified(s, [("REMESH", {"mode": "VOXEL", "voxel_size": voxel})])
    ob = as_object(s)
    normals = [x.vector.copy() for x in ob.data.vertex_normals]
    bpy.data.objects.remove(ob)
    work = chisel(230, 1.25, 17, strata=0.085, bed=0.95, pits=0.07, depth=0.36)
    s.v = work(s.v, normals)

    def keep_clear(p):
        room = cave_room(p) if abs(p.y) < 8.5 else 2.0
        if room < 1.0:
            cx = cave_axis(p.y)[0]
            k = max(room, 1e-4) ** (-1 / 2.6)
            p = Vector((cx + (p.x - cx) * k, p.y, p.z * k if p.z > 0 else p.z))
        if p.z > 5.0:
            p.z = 5.0 + (p.z - 5.0) * 0.25
        if abs(p.x) > 5.45:
            p.x = math.copysign(5.45 + (abs(p.x) - 5.45) * 0.1, p.x)
        if abs(p.y) > 7.0:
            p.y = math.copysign(7.0 + (abs(p.y) - 7.0) * 0.25, p.y)
        if p.z < -0.3:
            p.z = -0.3 + (p.z + 0.3) * 0.03
        return p

    s.v = [keep_clear(p) for p in s.v]
    # One soft pass unfolds any slivers the knocking about left.
    s.v, s.f = modified(s, [("SMOOTH", {"factor": 0.6, "iterations": 2})])
    s.v, s.f = modified(s, [("DECIMATE", {"ratio": 11900 / tri_count(s.f)})])
    s.v = [keep_clear(p) for p in s.v]
    ob = as_object(s)
    normals = [x.vector.copy() for x in ob.data.vertex_normals]
    bpy.data.objects.remove(ob)
    outside = rock_colour(17, 5.2, 0.62, 1.15)

    def col(p, nrm):
        c = outside(p, nrm)
        cx, a, h = cave_axis(p.y)
        within = 1 - smooth(1.35, 2.3, cave_room(p))
        towards = Vector((cx - p.x, 0, h * 0.4 - p.z))
        within *= smooth(-0.2, 0.3, nrm.dot(towards.normalized()))
        deep = within * (1 - 0.65 * smooth(5.0, 6.9, abs(p.y)))
        if deep > 0:
            d = Vector((c.x * 0.68, c.y * 0.72, c.z * 0.9))
            d = mix(d, hx("4a5a78"), smooth(-0.2, 0.4, nz(p, 0.8, 61)) * 0.4)
            floor = 1 - smooth(0.7, 2.2, p.z + 0.5 * nz(p, 1.1, 62))
            d = mix(d, hx("9a4c96"), smooth(-0.12, 0.18, nz(p, 0.85, 63)) * floor)
            d = mix(d, hx("e0802e"), smooth(0.04, 0.24, nz(p, 1.1, 64)) * floor)
            d = mix(d, hx("3f7a6c"), smooth(0.3, 0.5, nz(p, 1.6, 65)) * 0.7)
            c = mix(c, d, deep)
        return c

    s.c = [col(p, q) for p, q in zip(s.v, normals)]
    s.a = [0.0] * len(s.v)
    ob = finish("cave_roof", s, 12000, H=5.2, sharp=33, ao=0.22, reach=0.9, base_shade=0.3, lift=0.7,
                mottle=0.07, grain=1.0)
    cave_check(ob)
    return ob


def cave_check(ob):
    """Says how much room the passage has, and that its walls face into it."""
    me = ob.data
    tree = BVHTree.FromPolygons([v.co for v in me.vertices], [tuple(p.vertices) for p in me.polygons])
    narrow, low, wrong, rays = 99.0, 99.0, 0, 0
    for i in range(131):
        y = -6.5 + 13.0 * i / 130
        cx = cave_axis(y)[0]
        across = 0.0
        for way in (Vector((1, 0, 0)), Vector((-1, 0, 0)), Vector((0, 0, 1))):
            hit = tree.ray_cast(Vector((cx, y, 0.6 if way.x else 0.3)), way, 20)
            if hit[0] is None:
                continue
            rays += 1
            if hit[1].dot(way) > 0:
                wrong += 1
                print("CAVE odd face at y %.2f, way %s, %.2f m out, at z %.2f" % (y, tuple(way), hit[3], hit[0].z))
            if way.x:
                across += hit[3]
            else:
                low = min(low, hit[3] + 0.3)
        if across:
            narrow = min(narrow, across)
    bm = bmesh.new()
    bm.from_mesh(me)
    open_edges = sum(1 for e in bm.edges if len(e.link_faces) != 2)
    volume = bm.calc_volume(signed=True)
    bm.free()
    sight = 0
    for i in range(41):
        for j in range(41):
            a = Vector((-2.8 + 5.6 * i / 40, -8.0, 1.6))
            b_ = Vector((-2.8 + 5.6 * j / 40, 8.0, 1.6))
            d = b_ - a
            sight += tree.ray_cast(a, d.normalized(), d.length)[0] is None
    print("CAVE narrowest %.2f wide, lowest %.2f high, walls facing wrong %d of %d, open edges %d, volume %.0f, "
          "clear sight lines at 1.6 m %d of 1681" % (narrow, low, wrong, rays, open_edges, volume, sight), flush=True)


# --- the vent -----------------------------------------------------------------------------------

def vent_rocks():
    m = M()
    luck = random.Random(27)
    #       degrees round from +X, height, girth
    stones = [(90, 2.65, 0.62), (135, 2.0, 0.5), (48, 1.85, 0.55), (180, 2.35, 0.55), (5, 2.1, 0.52),
              (222, 1.5, 0.5), (322, 1.35, 0.5), (270, 0.72, 0.42)]
    for k, (deg, h, g) in enumerate(stones):
        a = math.radians(deg)
        out = Vector((math.cos(a), math.sin(a), 0))
        side = Vector((-out.y, out.x, 0))
        twist = side * luck.uniform(-0.15, 0.15)
        low = h < 1.0
        limb(m, [out * 1.68 - UP * 0.45, out * 1.7 + UP * h * 0.3, out * (1.55 - 0.1 * h / 2.6) + twist + UP * h * 0.68,
                 out * (1.5 - 0.17 * h) + twist * 1.6 + UP * (h - g * 0.3)],
             [g * 1.02, g * 0.85, g * 0.66, g * (0.5 if low else 0.3)], sides=14, flat=1.0)
        blob(m, out * 1.75 + side * 0.35 + UP * 0.05, (g * 0.75, g * 0.75, g * 0.55), 3, warp=0.25, seed=k)
    worked = chisel(60, 0.7, 33, strata=0.018, bed=0.8, pits=0.02, depth=0.4)

    def crack(p):
        line = abs(nz((p.x * 2.1, p.y * 2.1, p.z * 0.35), 1.0, 71))
        return 1 - smooth(0.0, 0.085, line)

    def hold(p):
        r = math.hypot(p.x, p.y)
        if r < 0.92:
            k = 0.92 / max(r, 1e-3)
            p = Vector((p.x * k, p.y * k, p.z))
        elif r > 2.25:
            k = (2.25 + (r - 2.25) * 0.1) / r
            p = Vector((p.x * k, p.y * k, p.z))
        return p

    def carve(verts, normals):
        verts = worked(verts, normals)
        return [hold(p - n * 0.085 * crack(p)) for p, n in zip(verts, normals)]

    base = rock_colour(33, 2.6, 0.72, 0.6)

    def col(p, n):
        c = base(p, n)
        r = max(math.hypot(p.x, p.y), 1e-3)
        inward = smooth(0.1, 0.7, -(n.x * p.x + n.y * p.y) / r)
        heat = inward * (1 - smooth(0.3, 1.5, p.z))
        c = mix(c, hx("4a3038"), inward * 0.45)
        c = mix(c, hx("c8742c"), heat * smooth(-0.15, 0.3, nz(p, 2.2, 72)) * 0.9)
        c = mix(c, hx("e8c65a"), heat * smooth(0.15, 0.4, nz(p, 3.4, 73)) * 0.9)
        return mix(c, hx("2c2028"), smooth(0.25, 0.8, crack(p)) * 0.8)

    s = fused(m, 0.055, 3500, col, carve=carve)
    s.v = [hold(p) for p in s.v]
    for p in s.v:
        if p.z < -0.3:
            p.z = -0.3 + (p.z + 0.3) * 0.03
    return finish("vent_rocks", s, 3500, H=2.6, sharp=33, ao=0.45, reach=0.55, base_shade=0.3, lift=0.8,
                  mottle=0.07, grain=2.0)


# --- the great chain ----------------------------------------------------------------------------

def chain_giant():
    """One link, built standing: long up Z (Y in the game), wide along X, the iron 2 m through."""
    m = M()
    luck = random.Random(91)
    R, straight, bar = 3.25, 2.75, 1.0
    arc, side = math.pi * R, straight * 2
    total = 2 * arc + 2 * side

    def path(d):
        d %= total
        if d < side:                                   # up the right
            return Vector((R, 0, -straight + d)), Vector((1, 0, 0))
        d -= side
        if d < arc:
            a = d / R
            o = Vector((math.cos(a), 0, math.sin(a)))
            return Vector((0, 0, straight)) + o * R, o
        d -= arc
        if d < side:
            return Vector((-R, 0, straight - d)), Vector((-1, 0, 0))
        a = math.pi + (d - side) / R
        o = Vector((math.cos(a), 0, math.sin(a)))
        return Vector((0, 0, -straight)) + o * R, o

    dents = [(luck.uniform(0, total), luck.uniform(0, TAU), luck.uniform(0.28, 0.7), luck.uniform(0.05, 0.12))
             for _ in range(130)]
    seam = side * 0.62
    iron, brown = hx("2e3044"), hx("49373a")
    N, sides = 96, 22

    def surface(d, t):
        c, o = path(d)
        normal = o * math.cos(t) + Vector((0, 1, 0)) * math.sin(t)
        p = c + normal * bar
        depth = 0.035 * nz(p, 1.4, 4)
        pit = 0.0
        for dd, dt, rad, deep in dents:
            u = (d - dd + total / 2) % total - total / 2
            w = ((t - dt + math.pi) % TAU - math.pi) * bar
            q = math.hypot(u, w) / rad
            if q < 1:
                k = (1 - q * q) * deep
                if k > pit:
                    pit = k
        # The forge's weld: a slanting bead with a crease either side.
        u = d - seam - 0.45 * math.sin(t)
        weld = 0.17 * math.exp(-(u / 0.2) ** 2) - 0.11 * (math.exp(-((u - 0.36) / 0.12) ** 2)
                                                          + math.exp(-((u + 0.36) / 0.12) ** 2))
        return p + normal * (depth - pit + weld), normal, pit, u

    # Rings crowd round the weld so it stays crisp.
    stops = sorted([total * i / N for i in range(N)] + [seam + x for x in (-0.55, -0.36, -0.16, 0.0, 0.16, 0.36, 0.55)])
    keep = []
    for d in stops:
        if not keep or d - keep[-1] > 0.11:
            keep.append(d)
    rings = []
    for d in keep:
        ring = []
        for k in range(sides):
            t = TAU * k / sides
            p, n, pit, weld = surface(d, t)
            c = mix(iron, brown, smooth(-0.15, 0.45, nz(p, 0.55, 2)))
            c = mix(c, hx("586484"), smooth(0.05, 0.5, nz(p, 0.9, 6)) * 0.5)      # hammered sheen
            c = mix(c, c * 0.62, smooth(0.0, 0.07, pit))
            c = mix(c, hx("7c7890"), math.exp(-(weld / 0.17) ** 2) * 0.75)
            c = mix(c, hx("17161f"), math.exp(-((abs(weld) - 0.36) / 0.13) ** 2) * 0.7)
            rust = smooth(0.14, 0.55, nz((p.x, p.y, p.z * 0.55), 0.7, 12) + 0.12 * nz(p, 2.0, 13))
            c = mix(c, mix(hx("7c3a28"), hx("b8662c"), smooth(-0.1, 0.45, nz(p, 1.3, 14))), rust * 0.85)
            crust = smooth(0.26, 0.5, nz(p, 0.5, 22) + 0.15 * nz(p, 1.9, 23)) * smooth(-0.3, 0.6, n.z)
            c = mix(c, hx("a89c84"), crust * 0.75)
            # Weed streaking down from whatever faces the floor.
            under = smooth(0.05, 0.65, -n.z)
            streak = smooth(0.02, 0.3, nz((p.x * 2.6, p.y * 2.6, p.z * 0.3), 1.0, 31))
            c = mix(c, mix(hx("3c5a34"), hx("7d8a3a"), smooth(-0.2, 0.4, nz(p, 1.7, 32))), under * streak * 0.95)
            ring.append(m.vert(p, c))
        rings.append(ring)
    for i, a_ in enumerate(rings):
        b_ = rings[(i + 1) % len(rings)]
        for k in range(sides):
            j = (k + 1) % sides
            m.f.append((a_[k], a_[j], b_[j], b_[k]))
    # Barnacles in colonies, for a close look.
    used = tri_count(m.f)
    spots = []
    while used + (len(spots) + 1) * 18 <= 4980:
        d0, t0 = luck.uniform(0, total), luck.uniform(0, TAU)
        for _ in range(luck.randint(5, 11)):
            if used + (len(spots) + 1) * 18 > 4980:
                break
            d, t = d0 + luck.gauss(0, 0.35), t0 + luck.gauss(0, 0.35)
            spots.append((d, t, luck.uniform(0.09, 0.24)))
    for d, t, r in spots:
        p, n, pit, weld = surface(d, t)
        hue = mix(CREAM, hx("b79a8c"), luck.random())
        B = M()
        rows = [(r, -0.1), (r * 0.66, r * 0.85), (r * 0.36, r * 0.55)]
        ids = []
        for ri, (rr, z) in enumerate(rows):
            ids.append([B.vert((math.cos(TAU * k / 5) * rr, math.sin(TAU * k / 5) * rr, z),
                               (hue * 0.65, mix(hue, Vector((1, 1, 1)), 0.25), hx("3a2838"))[ri]) for k in range(5)])
        for a_, b_ in zip(ids, ids[1:]):
            for k in range(5):
                B.f.append((a_[k], a_[(k + 1) % 5], b_[(k + 1) % 5], b_[k]))
        B.f.append(tuple(ids[-1]))
        B.move(Matrix.Translation(p) @ n.to_track_quat("Z", "Y").to_matrix().to_4x4())
        m.add(B)
    return finish("chain_giant", m, 5000, H=7.0, sharp=50, ao=0.45, reach=0.7, base_shade=0.0, lift=0.45,
                  mottle=0.08, grain=0.7)


PIECES = {f.__name__: f for f in (
    coral_brain, coral_table, coral_shelf, coral_antler, coral_fan, coral_tubes, coral_ruffle, anemone, kelp_tall,
    kelp_low, eelgrass, ribbon_weed, barnacles, starfish, urchin, scallop, whelk, rock_arch, rock_shelf, rock_spire,
    rock_lump_a, rock_lump_b, rock_lump_c, stair_flight, pillar_broken, stone_lantern, wall_block,
    net_float, drowned_boat, sea_pearl_shell, cave_roof, vent_rocks, chain_giant)}

# Where the sheet's camera stands: degrees round from the front, and degrees up.
VIEWS = {"rock_arch": (-20, 8), "coral_fan": (-18, 10), "drowned_boat": (-28, 34), "starfish": (-30, 55),
         "barnacles": (-30, 42), "scallop": (-30, 34), "whelk": (12, 34), "sea_pearl_shell": (-26, 24),
         "coral_table": (-30, 22), "coral_ruffle": (-30, 34), "kelp_tall": (-20, 8), "stair_flight": (32, 30),
         "pillar_broken": (-8, 14), "rock_shelf": (-25, 10), "rock_spire": (-20, 10), "coral_brain": (-30, 30),
         "cave_roof": (-32, 24), "vent_rocks": (-20, 30), "chain_giant": (-32, 8), "anemone": (-30, 26), "urchin": (-30, 30), "eelgrass": (-20, 18)}


# --- export and pictures ------------------------------------------------------------------------

def to_light(ob):
    """The paint is mixed as the eye sees it; glTF (and Blender) keep it as linear light."""
    layer = ob.data.color_attributes["Col"]
    for d in layer.data:
        r, g, b, a = d.color
        d.color = (*[c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in (r, g, b)], a)


def export(ob, path):
    for other in bpy.context.scene.objects:
        other.select_set(other == ob)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True,
                              export_apply=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False,
                              export_texcoords=False, export_tangents=False, export_animations=False,
                              export_materials="EXPORT")


def check(path):
    """Reads the GLB back: COLOR_0 must have four channels. Answers (tris, alpha range, bounds)."""
    with open(path, "rb") as f:
        data = f.read()
    size = struct.unpack_from("<I", data, 12)[0]
    doc = json.loads(data[20:20 + size])
    binary = data[20 + size + 8:]
    assert len(doc["meshes"]) == 1 and len(doc["meshes"][0]["primitives"]) == 1, "more than one mesh or material"
    prim = doc["meshes"][0]["primitives"][0]
    acc = doc["accessors"][prim["attributes"]["COLOR_0"]]
    assert acc["type"] == "VEC4", "COLOR_0 is " + acc["type"]
    fmt, width, whole = {5126: ("f", 4, 1.0), 5123: ("H", 2, 65535.0), 5121: ("B", 1, 255.0)}[acc["componentType"]]
    view = doc["bufferViews"][acc["bufferView"]]
    start = view.get("byteOffset", 0) + acc.get("byteOffset", 0)
    stride = view.get("byteStride", width * 4)
    alpha = [struct.unpack_from("<" + fmt, binary, start + i * stride + width * 3)[0] / whole
             for i in range(acc["count"])]
    pos = doc["accessors"][prim["attributes"]["POSITION"]]
    tris = doc["accessors"][prim["indices"]]["count"] // 3
    lo, hi = pos["min"], pos["max"]
    return tris, (min(alpha), max(alpha)), lo, hi


def studio(ob, out, view):
    """Three quarter view on a plain teal ground, warm key, cool fill."""
    scene = bpy.context.scene
    for other in list(scene.objects):
        if other != ob:
            bpy.data.objects.remove(other)
    scene.render.engine = "BLENDER_EEVEE_NEXT"
    scene.render.resolution_x = scene.render.resolution_y = 640
    scene.eevee.taa_render_samples = 24
    scene.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("sea")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (0.055, 0.17, 0.2, 1)
    bg.inputs["Strength"].default_value = 1.0
    mat = ob.data.materials[0]
    node = mat.node_tree.nodes.new("ShaderNodeVertexColor")
    node.layer_name = "Col"
    face = mat.node_tree.nodes["Principled BSDF"]
    mat.node_tree.links.new(node.outputs["Color"], face.inputs["Base Color"])
    face.inputs["Specular IOR Level"].default_value = 0.2
    floor = min(v.co.z for v in ob.data.vertices)
    floor = floor - 0.2 if floor < -1.0 else 0.0
    pts = [v.co for v in ob.data.vertices if v.co.z > floor - 0.02]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), floor))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    mid = (lo + hi) / 2
    span = (hi - lo).length
    bpy.ops.mesh.primitive_plane_add(size=span * 40, location=(0, 0, floor))
    ground = bpy.context.object
    gm = bpy.data.materials.new("sand")
    gm.use_nodes = True
    gf = gm.node_tree.nodes["Principled BSDF"]
    gf.inputs["Base Color"].default_value = (0.075, 0.2, 0.2, 1)
    gf.inputs["Roughness"].default_value = 1.0
    gf.inputs["Specular IOR Level"].default_value = 0.0
    ground.data.materials.append(gm)
    for name, colour, strength, rot, soft in (("key", (1.0, 0.86, 0.66), 3.4, (48, 0, -38), 0.06),
                                              ("fill", (0.45, 0.66, 1.0), 0.9, (60, 0, 80), 0.3),
                                              ("back", (0.65, 0.95, 1.0), 1.4, (-52, 0, 20), 0.1)):
        light = bpy.data.lights.new(name, "SUN")
        light.color, light.energy, light.angle = colour, strength, soft
        lamp = bpy.data.objects.new(name, light)
        lamp.rotation_euler = [math.radians(a) for a in rot]
        scene.collection.objects.link(lamp)
    cam = bpy.data.cameras.new("cam")
    cam.lens = 70
    eye = bpy.data.objects.new("cam", cam)
    scene.collection.objects.link(eye)
    scene.camera = eye
    turn, up = math.radians(view[0]), math.radians(view[1])
    away = Vector((math.sin(turn) * math.cos(up), -math.cos(turn) * math.cos(up), math.sin(up)))
    look = (-away).to_track_quat("-Z", "Y")
    eye.rotation_euler = look.to_euler()
    right = look @ Vector((1, 0, 0))
    upward = look @ Vector((0, 1, 0))
    half = math.tan(cam.angle / 2) * 0.9
    dist = span * 0.5
    for p in pts:
        d = p - mid
        need = max(abs(d.dot(right)), abs(d.dot(upward))) / half + d.dot(away)
        dist = max(dist, need)
    eye.location = mid + away * dist
    cam.clip_end = dist * 40
    scene.render.filepath = out
    bpy.ops.render.render(write_still=True)


COMPOSE = r"""
import sys, json
from PIL import Image, ImageDraw, ImageFont
out, items = sys.argv[1], json.loads(sys.argv[2])
cols = min(len(items), 3 if len(items) <= 9 else 4)
cell = 640 if len(items) <= 6 else 480
rows = (len(items) + cols - 1) // cols
page = Image.new('RGB', (cols * cell, rows * cell), (10, 30, 36))
try:
    font = ImageFont.truetype('arial.ttf', cell // 22)
except OSError:
    font = ImageFont.load_default()
for i, (path, label) in enumerate(items):
    x, y = (i % cols) * cell, (i // cols) * cell
    page.paste(Image.open(path).convert('RGB').resize((cell, cell), Image.LANCZOS), (x, y))
    d = ImageDraw.Draw(page)
    d.text((x + 10, y + 8), label, font=font, fill=(255, 240, 210))
page.save(out)
"""


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    sheet_path, write = None, True
    if "--no-export" in args:
        args.remove("--no-export")
        write = False
    if "--sheet" in args:
        i = args.index("--sheet")
        sheet_path = os.path.abspath(args[i + 1])
        del args[i:i + 2]
    if not args:
        sys.exit("say where the pieces go: -- OUT_DIR [PIECE ...]")
    out = os.path.abspath(args[0])
    names = args[1:] or list(PIECES)
    os.makedirs(out, exist_ok=True)
    pictures = []
    for name in names:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        ob = PIECES[name]()
        to_light(ob)
        tris = tri_count([p.vertices for p in ob.data.polygons])
        zs = [v.co.z for v in ob.data.vertices]
        xs = [v.co.x for v in ob.data.vertices]
        ys = [v.co.y for v in ob.data.vertices]
        label = "%s  %d tris  %.2f x %.2f x %.2f m" % (name, tris, max(xs) - min(xs), max(ys) - min(ys), max(zs))
        if write:
            path = os.path.join(out, name + ".glb")
            export(ob, path)
            got, alpha, lo, hi = check(path)
            print("PIECE %-16s tris %5d  wide %.2f deep %.2f high %.2f low %.2f  alpha %.2f..%.2f"
                  % (name, got, hi[0] - lo[0], hi[2] - lo[2], hi[1], lo[1], alpha[0], alpha[1]), flush=True)
        else:
            print("PIECE " + label, flush=True)
        if sheet_path:
            shot = os.path.splitext(sheet_path)[0] + "_" + name + ".png"
            studio(ob, shot, VIEWS.get(name, (-30, 20)))
            pictures.append((shot, label))
    if sheet_path:
        subprocess.run(["py", "-I", "-c", COMPOSE, sheet_path, json.dumps(pictures)], check=True)
        print("SHEET " + sheet_path)


main()
