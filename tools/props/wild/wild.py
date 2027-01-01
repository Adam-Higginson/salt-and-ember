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

    def embers(self, strength=1.0, size=512):
        """Her orange feathers can glow: a picture of only those, lit from within. The game says how much."""
        for m in self.skin.data.materials:
            tree = m.node_tree; face = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")
            if not face.inputs["Base Color"].links: continue
            image = face.inputs["Base Color"].links[0].from_node.image
            small = image.copy(); small.scale(size, size)
            px = np.array(small.pixels[:]).reshape(-1, 4); r, g, b = px[:, 0], px[:, 1], px[:, 2]
            # Orange, and neither her comb (redder) nor her beak (yellower).
            warm = soft(r, .42, .75) * soft(r - g, .22, .36) * soft(g - b, .03, .12)
            px[:, :3] *= warm[:, None]; px[:, 3] = 1
            glow = bpy.data.images.new("Embers", size, size); glow.pixels.foreach_set(px.ravel().astype(np.float32)); glow.pack()
            node = tree.nodes.new("ShaderNodeTexImage"); node.image = glow
            tree.links.new(node.outputs["Color"], face.inputs["Emission Color"]); face.inputs["Emission Strength"].default_value = strength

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


TAU = math.tau
def wave(t, n=1, o=0.): return math.sin(TAU * (t * n + o))
def ease(t, a, b):
    t = min(1, max(0, (t - a) / (b - a))); return t * t * (3 - 2 * t)
def bump(t, a, b): return math.sin(math.pi * min(1, max(0, (t - a) / (b - a)))) ** 2
def hold(t, a, b, c, d): return ease(t, a, b) - ease(t, c, d)


def pieces(skin):
    """Which loose part of a model each point belongs to, biggest first."""
    me = skin.data; n = len(me.vertices)
    co = np.empty(n * 3); me.vertices.foreach_get("co", co)
    _, same = np.unique(np.round(co.reshape(-1, 3), 6), axis=0, return_inverse=True)
    own = same.ravel().copy(); top = np.arange(own.max() + 1)
    def find(a):
        while top[a] != a: top[a] = top[top[a]]; a = top[a]
        return a
    for e in me.edges:
        a, b = (find(own[v]) for v in e.vertices)
        if a != b: top[a] = b
    root = np.array([find(a) for a in own])
    names, count = np.unique(root, return_counts=True)
    rank = {r: i for i, r in enumerate(names[np.argsort(-count)])}
    return np.array([rank[r] for r in root])


def mix(a, b, k):
    """One pose to another, by parts."""
    o = {}
    for n in set(a) | set(b):
        o[n] = {}
        for q in set(a.get(n, {})) | set(b.get(n, {})):
            base = 1.0 if q == "z" else (0, 0, 0) if q == "m" else 0.0
            x, y = (v.get(n, {}).get(q, base) for v in (a, b))
            o[n][q] = tuple(np.broadcast_to(x, 3) * (1. - k) + np.broadcast_to(y, 3) * float(k)) if q in "zm" else x * (1 - k) + y * k
    return o


class Stance:
    """Keeps feet where they are put while the body moves over them. A body that tips or turns
    takes its hips with it, and each leg is turned and stretched to reach its own foot."""
    def __init__(self, creature):
        self.at = {n: (world(h), world(t), up) for n, h, t, up in creature.bones}

    def _local(self, want):
        turn = (Matrix.Rotation(math.radians(want.get("y", 0)), 3, "Z") @ Matrix.Rotation(-math.radians(want.get("p", 0)), 3, "X")
                @ Matrix.Rotation(math.radians(want.get("r", 0)), 3, "Y"))
        return turn, world(want.get("m", (0, 0, 0)))

    def frame(self, pose, bone):
        """(turn, place of a resting point) of a bone in this pose, sizes left out."""
        if bone is None: return Matrix.Identity(3), lambda p: p
        up, place = self.frame(pose, self.at[bone][2])
        turn, move = self._local(pose.get(bone, {})); head = self.at[bone][0]
        return up @ turn, lambda p: place(head + move + turn @ (p - head))

    @staticmethod
    def asked(turn):
        e = turn.to_euler("YXZ")
        return {"y": math.degrees(e.z), "p": -math.degrees(e.x), "r": math.degrees(e.y)}

    def straight(self, pose, leg, foot, move=(0, 0, 0), pitch=0., yaw=0., roll=0.):
        """A leg of one bone down to a foot that hangs from the root. move: the foot's, from rest."""
        hip, _, up = self.at[leg]; ankle = self.at[foot][0]; goal = ankle + world(move)
        turned, place = self.frame(pose, up)
        was, now = ankle - hip, goal - place(hip)
        pose[leg] = {**self.asked(turned.inverted() @ was.rotation_difference(now).to_matrix()), "z": (1, now.length / was.length, 1)}
        pose[foot] = {"m": tuple(move), "p": pitch, "y": yaw, "r": roll}
        return pose

    def jointed(self, pose, upper, lower, foot, move=(0, 0, 0), pitch=0., yaw=0., fold=1):
        """A leg of two bones down to a foot that hangs from the root. fold: 1 if its joint
        points forward, -1 if back."""
        hip, knee, up = self.at[upper]; ankle = self.at[foot][0]; goal = ankle + world(move)
        turned, place = self.frame(pose, up)
        a, b = knee - hip, ankle - knee; now = goal - place(hip)
        far = min(now.length, (a.length + b.length) * .9995); way = now.normalized()
        ahead = world((fold, 0, 0)); ahead = (ahead - way * ahead.dot(way)).normalized()
        k = max(-1, min(1, (a.length ** 2 + far ** 2 - b.length ** 2) / (2 * a.length * far)))
        bent = way * a.length * k + ahead * a.length * math.sqrt(1 - k * k)
        first = a.rotation_difference(bent).to_matrix()
        second = (first @ b).rotation_difference(now - bent).to_matrix() @ first
        pose[upper] = self.asked(turned.inverted() @ first)
        pose[lower] = {**self.asked(first.inverted() @ second), "z": (1, (now - bent).length / b.length, 1)}
        pose[foot] = {"m": tuple(move), "p": pitch, "y": yaw}
        return pose
