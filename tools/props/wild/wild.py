"""Rigs the island's painted animals (#1238). Places are (forward, left, up), with the
animal one unit tall, and are shrunk to metres at the end, as in bay_creatures/sculpt.py."""
import math, os, sys
import bpy
import numpy as np
from mathutils import Matrix, Vector
ROOT = os.environ.get("SALT_ROOT") or os.path.abspath(os.path.join(os.path.dirname(__file__), "../../.."))
sys.path.insert(0, os.path.join(ROOT, "tools/props/bay_creatures"))
from sculpt import Creature, hexed, linear, world


def soft(x, a, b):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


class Painted(Creature):
    def start(self, source, gape=None):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=source)
        self.skin = next(o for o in bpy.context.scene.objects if o.type == "MESH")
        me = self.skin.data
        me.transform(Matrix.Scale(self.scale, 4) @ Matrix.Rotation(-math.pi / 2, 4, "Z") @ self.skin.matrix_world)
        self.skin.matrix_world = Matrix.Identity(4)
        self.skin.name = self.name + "Skin"
        for o in list(bpy.context.scene.objects):
            if o != self.skin: bpy.data.objects.remove(o)
        self.jaw = np.zeros(len(me.vertices), bool)
        if gape: self._open_beak(gape)
        co = np.empty(len(me.vertices) * 3); me.vertices.foreach_get("co", co)
        co = co.reshape(-1, 3) / self.scale
        self.at = np.stack([-co[:, 1], co[:, 0], co[:, 2]], 1)
        self.rig = self._rig()
        self._hang(self.skin, self.rig)

    def _open_beak(self, gape):
        """Cuts a beak that was made shut along its gape, so the lower half can drop.
        gape: (forward, up) of the corner, (forward, up) of the tip, half width, lowest jaw point."""
        import bmesh
        (f0, u0), (f1, u1), wide, low = gape
        me = self.skin.data; k = self.scale
        bm = bmesh.new(); bm.from_mesh(me)
        across = Vector((0, (u1 - u0), (f1 - f0))).normalized()      # Blender: forward is -Y
        at = world((f0, 0, u0)) * k
        beak = [q for q in bm.faces if all(-v.co.y / k > f0 - .012 and abs(v.co.x) / k < wide and low < v.co.z / k < u1 + .07 for v in q.verts)]
        geom = list({x for q in beak for x in (*q.verts, *q.edges, q)})
        cut = bmesh.ops.bisect_plane(bm, geom=geom, plane_co=at, plane_no=across, dist=1e-6)
        edges = [e for e in cut["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
        bmesh.ops.split_edges(bm, edges=edges)
        tag = bm.verts.layers.int.new("jaw")
        for q in bm.faces:
            m = q.calc_center_median()
            if (m - at).dot(across) < 0 and -m.y / k > f0 - .004 and abs(m.x) / k < wide and m.z / k > low:
                for v in q.verts: v[tag] = 1
        bm.to_mesh(me); bm.free()
        self.jaw = np.array([d.value > 0 for d in me.attributes["jaw"].data])
        me.attributes.remove(me.attributes["jaw"])

    def weigh(self, shares):
        """shares: bone -> weight per point, laid on in order; what's left is the first bone's."""
        left = np.ones(len(self.at)); rest = list(shares)[0]; got = {}
        for name, w in list(shares.items())[1:]:
            got[name] = left * np.clip(w, 0, 1); left = left - got[name]
        got[rest] = left
        for name, w in got.items():
            g = self.skin.vertex_groups.new(name=name)
            for i in np.nonzero(w > .01)[0]: g.add([int(i)], float(w[i]), "REPLACE")

    def sheet(self, name, bones, points, faces, colours, rough=.85):
        """A loose painted part. bones: {bone: weight per point}."""
        me = bpy.data.meshes.new(name)
        me.from_pydata([world(p) * self.scale for p in points], [], faces)
        me.shade_smooth()
        layer = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        layer.data.foreach_set("color", np.c_[linear(np.array(colours)), np.ones(len(points))].ravel())
        ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob)
        for b, w in bones.items():
            g = ob.vertex_groups.new(name=b)
            for i, v in enumerate(w):
                if v > .01: g.add([i], float(v), "REPLACE")
        key = "Feather" if rough > .5 else "Lid"
        if key not in bpy.data.materials: self._coat(ob, key)
        else: me.materials.append(bpy.data.materials[key])
        bpy.data.materials[key].use_backface_culling = False
        self._hang(ob, self.rig)
        return ob

    def finish(self):
        self._animate(self.rig)


class Plume:
    """Overlapping feathers gathered into one mesh."""
    def __init__(self, seed=3):
        self.p, self.f, self.c, self.w, self.rng = [], [], [], [], np.random.default_rng(seed)

    def feather(self, root, angle, long, wide, colours, weight, lift=0.0, droop=.06, bars=0, steps=8):
        """angle: 0 straight out to the side, 90 straight back. weight: share of the outer bone."""
        base, edge, pale = (hexed(c) for c in colours)
        a = math.radians(angle); along = np.array([-math.sin(a), math.cos(a), 0]); across = np.array([math.cos(a), math.sin(a), 0])
        start = len(self.p); tint = self.rng.normal(0, .05)
        # Rings crowd towards the end, so a feather finishes round and not in a spike.
        rings = [i / (steps - 3) * .78 for i in range(steps - 2)] + [.9, .965, 1.0]
        for i, t in enumerate(rings):
            w = wide * (.42 + .58 * math.sin(math.pi * min(1, t * 1.25) * .5)) * (1 if t < .78 else max(.16, math.sqrt(max(0, 1 - ((t - .78) / .22) ** 2))))
            mid = np.array(root, float) + along * long * t + across * .05 * long * t * t
            mid[2] += lift - droop * long * t * t
            for side in (-1, 0, 1):
                self.p.append(mid + across * side * w * .5 + np.array([0, 0, .10 * w * (1 - abs(side))]))
                rgb = base * (1 - .75 * soft(t, .5, 1)) + edge * .75 * soft(t, .5, 1)
                if side: rgb = rgb * .8 + edge * .2
                if bars: rgb = rgb * (1 - .45 * (math.sin(t * bars * math.tau) > .35)) + pale * .45 * (math.sin(t * bars * math.tau) > .35)
                self.c.append(np.clip(rgb * (1 + tint), 0, 1)); self.w.append(weight)
        for i in range(steps):
            for k in (0, 1):
                q = start + i * 3 + k
                self.f.append((q, q + 1, q + 4, q + 3))

    def flip(self):
        o = Plume(); o.p = [np.array([1, -1, 1]) * p for p in self.p]; o.f = [tuple(reversed(q)) for q in self.f]
        o.c, o.w = self.c, self.w
        return o
