"""Moulds Nell's moving face onto the head Tripo made of her (#1185).

Tripo's head is one solid surface: a lovely likeness, with eyes and lips that can't open.
Ours has lids, a mouth and every expression. Both were made from the same painting, so ours
is lined up with Tripo's, pressed onto its surface, and painted with its colours. Tripo's
hair and ears are kept as a piece of their own, and one hoop hangs where it made two.

    blender -b --factory-startup -P mould.py -- SOURCE_FOLDER OUT_FOLDER [PICTURE_SIZE]

SOURCE_FOLDER is assets/third_party/tripo/nell_grandma_head/source. Writes head.blend and
hair.blend, for together.py. Worked in millimetres from the middle of her eye line: x to her
left, f forward, z up."""
import colorsys
import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils.bvhtree import BVHTree

EYE_LINE = 1400.0
EYE = np.array([33.0, 47.0, 0.0])
HAIR_TRIANGLES = 42000
# Her face a little less red than the painting, to go with her hands and neck.
TONE = np.array([0.905, 1.0, 1.035])
# Looks whose folds are smoothed, or they cut in beside her mouth.
SOFTENED = ("Fcl_ALL_Sorrow", "Fcl_ALL_Angry", "Fcl_ALL_Surprised", "Fcl_MTH")


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def world(p):
    return np.stack([p[..., 0], -p[..., 1], p[..., 2] + EYE_LINE], axis=-1) / 1000


def coords(data, n):
    """Blender's points (or a shape key's), in our millimetres."""
    a = np.empty(n * 3, np.float32)
    data.foreach_get("co", a)
    a = a.reshape(-1, 3) * 1000.0
    return np.stack([a[:, 0], -a[:, 1], a[:, 2] - EYE_LINE], axis=1)


def put(data, p):
    data.foreach_set("co", world(p).astype(np.float32).ravel())


def pixels(image):
    w, h = image.size
    a = np.empty(w * h * 4, np.float32)
    image.pixels.foreach_get(a)
    return a.reshape(h, w, 4)[..., :3].copy()


def repaint(image, colour):
    full = np.ones((*colour.shape[:2], 4), np.float32)
    full[..., :3] = np.clip(colour, 0, 1)
    image.pixels.foreach_set(full.ravel())
    image.update()
    image.pack()


def look_up(picture, uv):
    h, w = picture.shape[:2]
    x = np.clip(uv[..., 0] * w - 0.5, 0, w - 1.01)
    y = np.clip(uv[..., 1] * h - 0.5, 0, h - 1.01)
    i, j = x.astype(int), y.astype(int)
    a, b = (x - i)[..., None], (y - j)[..., None]
    return (picture[j, i] * (1 - a) + picture[j, i + 1] * a) * (1 - b) \
        + (picture[j + 1, i] * (1 - a) + picture[j + 1, i + 1] * a) * b


def blur(a, r):
    for axis in (0, 1):
        n = a.shape[axis]
        total = np.cumsum(np.concatenate([np.zeros_like(np.take(a, [0], axis)), a], axis), axis)
        low, high = np.maximum(np.arange(n) - r, 0), np.minimum(np.arange(n) + r + 1, n)
        a = (np.take(total, high, axis) - np.take(total, low, axis)) / (2 * r + 1)
    return a


# ---------------------------------------------------------------- Tripo's head
class Tripo:
    """Its points lined up with ours, and what each triangle is: skin, hair or gold."""

    def __init__(self, path, ours):
        bpy.ops.import_scene.gltf(filepath=path)
        self.obj = next(o for o in bpy.context.selected_objects if o.type == "MESH")
        mesh = self.obj.data
        n = len(mesh.polygons)
        faces = np.empty(n * 3, np.int32)
        mesh.loops.foreach_get("vertex_index", faces)
        self.faces = faces.reshape(-1, 3)
        uv = np.empty(n * 6, np.float32)
        mesh.uv_layers[0].data.foreach_get("uv", uv)
        self.uv = uv.reshape(-1, 3, 2)
        self.image = next(node.image for node in mesh.materials[0].node_tree.nodes if node.type == "TEX_IMAGE")
        self.paint = pixels(self.image)
        turn = np.array(self.obj.matrix_world)
        raw = np.array([v.co[:] for v in mesh.vertices]) @ turn[:3, :3].T + turn[:3, 3]
        self.points = self.line_up(raw, ours)
        self.tree = BVHTree.FromPolygons(self.points.tolist(), self.faces.tolist())
        self.middle = self.points[self.faces].mean(axis=1)
        _, same = np.unique(self.points.round(3), axis=0, return_inverse=True)
        self.welded = same.reshape(-1)[self.faces]
        self.sort_out()

    def line_up(self, raw, ours):
        """Starts from the painting's scale, then settles by the nearest points of the face."""
        scale = 393.5
        p = np.stack([raw[:, 1] * scale + 1.5, raw[:, 0] * scale, 200.5 + (raw[:, 2] - 0.5) * scale], axis=1)
        nose = (np.abs(p[:, 0]) < 8) & (p[:, 2] > -60) & (p[:, 2] < 0)
        p[:, 1] += ours[np.abs(ours[:, 0]) < 8, 1].max() - p[nose, 1].max()
        pick = ours[(np.abs(ours[:, 0]) < 62) & (ours[:, 2] > -92) & (ours[:, 2] < 36) & (ours[:, 1] > 42)]
        for _ in range(25):
            tree = BVHTree.FromPolygons(p.tolist(), self.faces.tolist())
            near = np.array([tree.find_nearest(q.tolist())[0][:] for q in pick])
            apart = np.linalg.norm(near - pick, axis=1)
            good = apart < np.percentile(apart, 80)
            a, b = near[good], pick[good]
            ca, cb = a.mean(axis=0), b.mean(axis=0)
            u, s, vt = np.linalg.svd((a - ca).T @ (b - cb))
            turn = vt.T @ np.diag([1, 1, np.sign(np.linalg.det(vt.T @ u.T))]) @ u.T
            p = s.sum() / ((a - ca) ** 2).sum() * (p - ca) @ turn.T + cb
        print("PART lined up: half of her face within %.2f mm" % np.median(apart))
        return p

    def pieces(self, mask):
        """Splits some triangles into joined-up pieces: a name for each triangle, and the names, biggest first."""
        up = np.arange(self.welded.max() + 1)
        f = self.welded[mask]
        while True:
            new = up.copy()
            np.minimum.at(new, f.ravel(), np.repeat(up[f].min(axis=1), 3))
            new = new[new]
            if (new == up).all():
                break
            up = new
        label = np.full(len(self.faces), -1)
        label[mask] = up[f[:, 0]]
        names, count = np.unique(label[mask], return_counts=True)
        order = np.argsort(-count)
        return label, names[order], count[order]

    def sort_out(self):
        colour = look_up(self.paint, self.uv.mean(axis=1))
        light, dark = colour.max(axis=1), colour.min(axis=1)
        strong = (light - dark) / (light + 1e-6)
        self.hue = np.array([colorsys.rgb_to_hsv(*c)[0] for c in colour]) * 360
        x, f, z = np.abs(self.middle[:, 0]), self.middle[:, 1], self.middle[:, 2]
        # Hair is grey; in the shade of her nape it's browner. Her brows and eyes are grey pieces too, and are left.
        nape = (f < -45) & (z > -82)
        label, names, count = self.pieces(((strong < 0.50) | (nape & ((strong < 0.64) | (light < 0.36)))) & (z > -98))
        self.hair = label == names[0]
        for name, n in zip(names[1:12], count[1:12]):
            mine = label == name
            at = self.middle[mine].mean(axis=0)
            eye = abs(at[0]) < 66 and abs(at[2]) < 22
            if n > 60 and (at[1] < 40 or abs(at[0]) > 66) and not eye:
                self.hair |= mine
        self.hair &= ~((x < 66) & (z > -24) & (z < 12) & (f > 28))
        self.gold = (x > 58) & (z < -36) & (z > -88) & (self.hue > 27) & (self.hue < 60) & (strong > 0.5) & (light > 0.45)
        self.hoops = {s: np.median(self.middle[self.gold & (np.sign(self.middle[:, 0]) == s) & (z < -45)], axis=0)
                      for s in (1, -1)}


# ---------------------------------------------------------------- our face
class Face:
    """The moving face, and what each of its points is."""

    def __init__(self, source):
        kinds = np.load(os.path.join(source, "kinds.npz"))
        self.what, self.own = kinds["what"], kinds["own"]
        self.obj = bpy.data.objects["Face"]
        mesh = self.obj.data
        self.n = len(mesh.vertices)
        assert self.n == len(self.what), "the points were built in another order"
        self.keys = mesh.shape_keys.key_blocks
        self.base = coords(self.keys[0].data, self.n)
        self.skin = self.what == "skin"
        mesh.calc_loop_triangles()
        corners = np.array([t.loops[:] for t in mesh.loop_triangles])
        vertex = np.empty(len(mesh.loops), np.int32)
        mesh.loops.foreach_get("vertex_index", vertex)
        uv = np.empty(len(vertex) * 2, np.float32)
        mesh.uv_layers[0].data.foreach_get("uv", uv)
        flesh = self.skin[vertex[corners]].all(axis=1)
        self.faces = vertex[corners][flesh]
        self.uv = uv.reshape(-1, 2)[corners[flesh]]
        self.image = next(i for i in bpy.data.images if i.name.startswith("nell_face"))
        f = self.faces
        self.edges = np.unique(np.sort(np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]), axis=1), axis=0)
        self.beside = np.maximum(np.bincount(self.edges.ravel(), minlength=self.n), 1)
        lids = self.base[np.unique(self.own[self.own >= 0])]
        self.from_lid = np.array([np.linalg.norm(lids - p, axis=1).min() for p in self.base])
        ax = np.abs(self.base[:, 0])
        self.lips = np.flatnonzero(self.skin & (ax < 37) & (np.abs(self.base[:, 2] + 56) < 9) & (self.base[:, 1] > 55))
        eyeball = bpy.data.objects["LeftEye"].data
        self.ball = np.linalg.norm(coords(eyeball.vertices, len(eyeball.vertices)) - EYE, axis=1).max()

    def around(self, x):
        """The average of each point's neighbours."""
        total = np.zeros_like(x)
        np.add.at(total, self.edges[:, 0], x[self.edges[:, 1]])
        np.add.at(total, self.edges[:, 1], x[self.edges[:, 0]])
        return total / (self.beside if x.ndim == 1 else self.beside[:, None])

    def normals(self):
        p, f = self.base, self.faces
        way = np.cross(p[f[:, 1]] - p[f[:, 0]], p[f[:, 2]] - p[f[:, 0]])
        out = np.zeros_like(p)
        for k in range(3):
            np.add.at(out, f[:, k], way)
        out /= np.linalg.norm(out, axis=1, keepdims=True) + 1e-9
        return out if out[np.argmax(p[:, 1] * self.skin), 1] > 0 else -out

    def clear(self, p, before):
        """Her skin always lies over the eyeball, or the white of it shows through at the corners."""
        p = p.copy()
        for side in (1, -1):
            centre = EYE * [side, 1, 1]
            i = np.flatnonzero(self.skin & (self.from_lid < 16) & (np.sign(self.base[:, 0]) == side))
            way = p[i] - centre
            far = np.linalg.norm(way, axis=1)
            want = np.minimum(np.linalg.norm(before[i] - centre, axis=1), self.ball + 1.1)
            under = far < want
            p[i[under]] = centre + way[under] * (want / far)[under][:, None]
        return p

    def measure(self, tripo, normals):
        """How far each point of skin is from Tripo's surface, along its own normal. NaN where nobody can say."""
        move = np.full(self.n, np.nan)
        for i in np.flatnonzero(self.skin):
            p, way = self.base[i], normals[i]
            if p[2] < -112:
                move[i] = 0
                continue
            back = p[1] < 18 or p[2] > 44
            best = None
            for s, far in ((1, 34.0 if p[1] < -20 else 10.0), (-1, 40.0 if back else 10.0)):
                hit = tripo.tree.ray_cast((p - way * s * 0.01).tolist(), (way * s).tolist(), far)
                if hit[0] is not None and abs(np.dot(hit[1], way)) > 0.35 and (best is None or hit[3] < abs(best[0])):
                    best = (s * hit[3], hit[2])
            if best is None:
                continue
            far, at = best
            collar = tripo.hue[at] < 9 or tripo.hue[at] > 340
            ear = p[1] < 15 and p[2] > -56 and abs(p[0]) > 50 and far > 3
            if tripo.hair[at]:
                move[i] = min(far - 4.0, 0.0)  # tucked in under it
            elif not (tripo.gold[at] or collar or ear):
                move[i] = far
        return move

    def mould(self, tripo):
        normals = self.normals()
        base, skin = self.base, self.skin
        move = self.measure(tripo, normals)
        known = np.isfinite(move)
        m = np.where(known, move, 0.0)
        for _ in range(300):
            m = np.where(known, m, self.around(m * skin))
        # Smoothest where neighbours disagree, by the lids and under the jaw.
        a, b = self.edges.T
        step = np.zeros(self.n)
        for one in (a, b):
            np.maximum.at(step, one, np.abs(m[a] - m[b]))
        wild = (step > 2.0) * 1.0
        for _ in range(3):
            wild = np.maximum(wild, self.around(wild))
        ease = np.clip(0.35 + wild + 0.6 * smooth(26, 8, self.from_lid) + 0.6 * smooth(-84, -96, base[:, 2]), 0, 0.9)
        for turn in range(14):
            m += (self.around(m * skin) - m) * ease * (1 if turn < 4 else np.clip((ease - 0.35) * 2, 0, 1))
        # It fades out at the neck, which has to meet her body, and at the lids, which have to slide.
        m *= np.where(base[:, 1] < 0, smooth(-122, -78, base[:, 2]), smooth(-116, -96, base[:, 2]))
        m = np.clip(m, -45, 9) * smooth(1.0, 8.0, self.from_lid)
        push = normals * m[:, None] * skin[:, None]
        # Lids' rims, lashes and the lining of the lips go with the skin they belong to.
        for i in np.flatnonzero(~skin):
            if self.own[i] >= 0:
                push[i] = push[self.own[i]]
            elif self.what[i] == "mouth":
                near = np.argsort(np.linalg.norm(base[self.lips] - base[i], axis=1))[:4]
                push[i] = push[self.lips[near]].mean(axis=0)
        push[np.isin(self.what, ("deep", "tooth", "tongue"))] = [0, min(np.median(push[self.lips, 1]), 0), 0]
        line = np.interp(np.abs(base[self.lips, 0]), [0, 38], [-61.5, -52])
        still = ~skin | (self.from_lid < 7)
        still[self.lips[np.abs(base[self.lips, 2] - line) < 1.2]] = True
        for key in self.keys:
            p = coords(key.data, self.n)
            if key.name.startswith(SOFTENED):
                d = p - base
                for _ in range(10):
                    d = np.where(still[:, None], d, 0.5 * d + 0.5 * self.around(d * skin[:, None]))
                p = base + d
            put(key.data, self.clear(p + push, p))
        self.new = self.clear(base + push, base)
        put(self.obj.data.vertices, self.new)
        self.obj.data.update()

    def spread_out(self, size):
        """Where on her face each dot of the picture is, and how far from a lid."""
        where, lid = np.zeros((size, size, 3), np.float32), np.zeros((size, size), np.float32)
        on = np.zeros((size, size), bool)
        for tri, uv in zip(self.faces, self.uv * size):
            (ax, ay), (bx, by), (cx, cy) = uv
            whole = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
            x0, y0 = np.maximum(np.floor(uv.min(axis=0)).astype(int) - 2, 0)
            x1, y1 = np.minimum(np.ceil(uv.max(axis=0)).astype(int) + 2, size)
            if abs(whole) < 1e-6 or (x1 - x0) * (y1 - y0) > size * size / 20:
                continue
            x, y = np.meshgrid(np.arange(x0, x1) + 0.5, np.arange(y0, y1) + 0.5)
            p = ((by - cy) * (x - cx) + (cx - bx) * (y - cy)) / whole
            q = ((cy - ay) * (x - cx) + (ax - cx) * (y - cy)) / whole
            edge = 1.2 / max(1.0, math.sqrt(abs(whole)))
            inside = (p > -edge) & (q > -edge) & (1 - p - q > -edge)
            j, i = np.nonzero(inside)
            share = np.stack([p[inside], q[inside], (1 - p - q)[inside]], axis=1)
            where[j + y0, i + x0] = share @ self.new[tri]
            lid[j + y0, i + x0] = share @ self.from_lid[tri]
            on[j + y0, i + x0] = True
        on[:int(0.03 * size)] = False  # the row of plain colours: lips, teeth and the dark
        return where, lid, on

    def take_paint(self, tripo, size):
        """Tripo's brushwork wherever it has bare skin, ours elsewhere. Returns the change of colour it was given."""
        where, lid, on = self.spread_out(size)
        f, z = where[..., 1], where[..., 2]
        j, i = np.nonzero(on & (f > -30) & (z > -122))
        at, near, good = np.zeros(len(j), int), np.zeros((len(j), 3)), np.zeros(len(j))
        for k, p in enumerate(where[j, i].tolist()):
            hit = tripo.tree.find_nearest(p, 14.0)
            if hit[0] is not None:
                near[k], at[k], good[k] = hit[0], hit[2], hit[3] < 2.5
        good *= ~(tripo.hair | tripo.gold)[at]
        a, b, c = (tripo.points[tripo.faces[at, k]] for k in range(3))
        u, v, w = b - a, c - a, near - a
        uu, uv, vv, wu, wv = ((p * q).sum(axis=1) for p, q in ((u, u), (u, v), (v, v), (w, u), (w, v)))
        whole = uu * vv - uv ** 2 + 1e-12
        s = np.clip((vv * wu - uv * wv) / whole, 0, 1)[:, None]
        t = np.clip((uu * wv - uv * wu) / whole, 0, 1)[:, None]
        theirs, mask = np.zeros((size, size, 3)), np.zeros((size, size))
        theirs[j, i] = look_up(tripo.paint, tripo.uv[at, 0] * (1 - s - t) + tripo.uv[at, 1] * s + tripo.uv[at, 2] * t)
        mask[j, i] = good
        r = max(2, size // 340)
        mask = blur(np.clip(blur(mask, r) * 2 - 1, 0, 1), r)
        mask *= smooth(-118, -104, z) * smooth(-18, 4, f) * smooth(0.8, 2.6, lid) * on
        ours = pixels(self.image)
        k = ours.shape[0] // size
        ours = ours.reshape(size, k, size, k, 3).mean(axis=(1, 3))
        both = (mask > 0.95) & (z > -95) & (z < 10)
        gain = ours[both].mean(axis=0) / theirs[both].mean(axis=0) * TONE
        mine = smooth(-26, -2, f) * smooth(-131, -118, z) * (1 - smooth(66, 78, z)) * on
        ours *= 1 + (TONE - 1) * mine[..., None]
        out = ours * (1 - mask[..., None]) + np.clip(theirs * gain, 0, 1) * mask[..., None]
        repaint(self.image, np.repeat(np.repeat(out, k, axis=0), k, axis=1))
        return gain


# ---------------------------------------------------------------- hair, ears and hoops
def hair_and_ears(tripo, gain):
    x, f, z = np.abs(tripo.middle[:, 0]), tripo.middle[:, 1], tripo.middle[:, 2]
    ring = lambda p: np.hypot((p[:, 1] + 19) / 24, (p[:, 2] + 19) / 34)
    label, names, count = tripo.pieces(~tripo.hair & ~tripo.gold & (x > 56) & (ring(tripo.middle) < 1) & (z > -50))
    ear = np.isin(label, names[count > 400])
    # The patch of skin round each ear dips in under her cheek, so no edge of it shows.
    at = np.unique(tripo.faces[ear])
    p = tripo.points.copy()
    p[at, 0] -= np.sign(p[at, 0]) * 7 * smooth(0.74, 0.98, ring(p[at]))
    light, dark = tripo.paint.max(axis=2), tripo.paint.min(axis=2)
    skin = smooth(0.48, 0.62, (light - dark) / (light + 1e-6)) * (tripo.paint[..., 2] < tripo.paint[..., 1] * 0.8)
    repaint(tripo.image, tripo.paint * (1 + (gain - 1) * skin[..., None]))
    obj, mesh = tripo.obj, tripo.obj.data
    put(mesh.vertices, p)
    obj.parent = None
    obj.matrix_world.identity()
    work = bmesh.new()
    work.from_mesh(mesh)
    work.faces.ensure_lookup_table()
    bmesh.ops.delete(work, geom=[work.faces[i] for i in np.flatnonzero(~(tripo.hair | ear))], context="FACES")
    bmesh.ops.remove_doubles(work, verts=work.verts, dist=1e-6)
    bmesh.ops.delete(work, geom=[v for v in work.verts if not v.link_faces], context="VERTS")
    work.to_mesh(mesh)
    work.free()
    if mesh.attributes.get("custom_normal"):
        mesh.attributes.remove(mesh.attributes["custom_normal"])
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    fewer = obj.modifiers.new("Fewer", "DECIMATE")
    fewer.ratio = min(1, HAIR_TRIANGLES / len(mesh.polygons))
    bpy.ops.object.modifier_apply(modifier="Fewer")
    mesh.shade_smooth()
    obj.name = "Hair"
    mesh.materials[0].name = tripo.image.name = "nell_hair"
    return obj


def hoops(centres):
    points, faces = [], []
    long, round_ = 28, 10
    for side, centre in centres.items():
        start = len(points)
        turn = math.radians(20) * side
        for i in range(long):
            a = i / long * math.tau
            for j in range(round_):
                b = j / round_ * math.tau
                r = 11.5 + 2.3 * math.cos(b)
                x, f = 2.3 * math.sin(b), r * math.cos(a)
                points.append(centre + [x * math.cos(turn) + f * math.sin(turn), f * math.cos(turn) - x * math.sin(turn),
                                        r * math.sin(a) + 3.0])
                k, n = (i + 1) % long, (j + 1) % round_
                faces.append([start + p * round_ + q for p, q in ((i, j), (k, j), (k, n), (i, n))])
    mesh = bpy.data.meshes.new("Hoops")
    mesh.from_pydata(world(np.array(points)).tolist(), [], faces)
    work = bmesh.new()
    work.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(work, faces=work.faces)
    work.to_mesh(mesh)
    work.free()
    mesh.shade_smooth()
    # Painted lit from above, like everything else she wears.
    layer = mesh.uv_layers.new(name="UVMap").data
    for loop in mesh.loops:
        layer[loop.index].uv = (0.5, 0.5 + 0.48 * mesh.vertices[loop.vertex_index].normal.z)
    image = bpy.data.images.new("nell_hoops", 32, 32)
    up = np.linspace(0, 1, 32)[:, None, None]
    low, high = np.array([0x9a, 0x62, 0x20]) / 255, np.array([0xf0, 0xbc, 0x55]) / 255
    repaint(image, np.broadcast_to(low * (1 - up) + high * up, (32, 32, 3)))
    gold = bpy.data.materials.new("Nell hoops")
    gold.use_nodes = True
    texture = gold.node_tree.nodes.new("ShaderNodeTexImage")
    texture.image = image
    bsdf = gold.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Roughness"].default_value = 0.4
    gold.node_tree.links.new(texture.outputs[0], bsdf.inputs["Base Color"])
    mesh.materials.append(gold)
    obj = bpy.data.objects.new("Hoops", mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def main():
    source, out, *size = sys.argv[sys.argv.index("--") + 1:]
    source, out = os.path.abspath(source), os.path.abspath(out)
    os.makedirs(out, exist_ok=True)
    bpy.ops.wm.open_mainfile(filepath=os.path.join(source, "face.blend"))
    face = Face(source)
    tripo = Tripo(os.path.join(source, "tripo.glb"), face.base)
    face.mould(tripo)
    gain = face.take_paint(tripo, int(size[0]) if size else 2048)
    pieces = {hair_and_ears(tripo, gain), hoops(tripo.hoops)}
    bpy.data.libraries.write(os.path.join(out, "hair.blend"), pieces)
    for obj in [o for o in bpy.data.objects if o in pieces or o.type != "MESH"]:
        bpy.data.objects.remove(obj)
    bpy.ops.outliner.orphans_purge(do_recursive=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out, "head.blend"))
    print("PART moulded")


if __name__ == "__main__":
    main()
