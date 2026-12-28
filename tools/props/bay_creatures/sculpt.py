"""Sculpts small animals from soft shapes that melt into one another, for the woodland bay (#1154).

A creature is a list of balls and limbs, each belonging to a bone. The shapes are blended into
one skin, and the same distances that blend them say which bone moves each point and what colour
it is, so a creature is described once. Places are given as (forward, left, up), in the pixels of
the painted model sheet, and shrunk to metres at the end.
"""
import math

import bpy
import numpy as np
import openvdb
from mathutils import Matrix, Vector


def hexed(code):
    return np.array([int(code[i:i + 2], 16) / 255 for i in (0, 2, 4)])


def linear(rgb):
    rgb = np.clip(rgb, 0, 1)
    return np.where(rgb <= .04045, rgb / 12.92, ((rgb + .055) / 1.055) ** 2.4)


def world(at):
    """(forward, left, up) as Blender sees it: facing -Y, so Godot sees it facing +Z."""
    return Vector((at[1], -at[0], at[2]))


class Creature:
    def __init__(self, name, scale, voxel=2.2, seed=1):
        self.name, self.scale, self.voxel = name, scale, voxel
        self.parts, self.bones, self.wings, self.clips = [], [], [], []
        self.rng = np.random.default_rng(seed)
        self.stroke = (1.0, 1.0, 1.0)

    def bone(self, name, head, tail, parent=None):
        self.bones.append((name, head, tail, parent))
        if name.endswith(".L"):
            flip = lambda p: (p[0], -p[1], p[2])
            other = parent[:-2] + ".R" if parent and parent.endswith(".L") else parent
            self.bones.append((name[:-2] + ".R", flip(head), flip(tail), other))

    def _add(self, part):
        part["i"] = len(self.parts)
        self.parts.append(part)
        if part["bone"].endswith(".L") or part.pop("both", False):
            twin = dict(part)
            if twin["bone"].endswith(".L"):
                twin["bone"] = twin["bone"][:-2] + ".R"
            twin["flip"] = True
            twin["i"] = len(self.parts)
            self.parts.append(twin)

    def ball(self, bone, at, radii, colour, pitch=0.0, k=14, skin="fur", both=False):
        self._add(dict(kind="ball", bone=bone, a=np.array(at, float), r=np.array(radii, float),
                       colour=hexed(colour), pitch=math.radians(pitch), k=k, skin=skin, both=both, flip=False))

    def limb(self, bone, a, b, ra, rb, colour, k=8, skin="fur", wide=1.0, both=False):
        self._add(dict(kind="limb", bone=bone, a=np.array(a, float), b=np.array(b, float), ra=ra, rb=rb,
                       colour=hexed(colour), k=k, skin=skin, wide=wide, both=both, flip=False))

    def wing(self, bone, outline, picture, both=True):
        """A flat painted wing: [outline] is ((forward, left, up), (u, v)) corner by corner in rows."""
        self.wings.append((bone, outline, picture))
        if both and bone.endswith(".L"):
            rows = [[((p[0], -p[1], p[2]), uv) for p, uv in row] for row in outline]
            self.wings.append((bone[:-2] + ".R", rows, picture))

    def clip(self, name, seconds, pose):
        self.clips.append((name, seconds, pose))

    # How far each point is outside a part.
    def _far(self, part, p):
        if part["flip"]:
            p = p * np.array([1, -1, 1])
        if part["kind"] == "ball":
            q = p - part["a"]
            c, s = math.cos(part["pitch"]), math.sin(part["pitch"])
            q = np.stack([q[..., 0] * c + q[..., 2] * s, q[..., 1], q[..., 2] * c - q[..., 0] * s], -1)
            k0 = np.linalg.norm(q / part["r"], axis=-1)
            k1 = np.linalg.norm(q / part["r"] ** 2, axis=-1)
            return k0 * (k0 - 1) / np.maximum(k1, 1e-6)
        squash = np.array([1, 1 / part["wide"], 1])
        a, b, q = part["a"] * squash, part["b"] * squash, p * squash
        t = np.clip(((q - a) @ (b - a)) / max((b - a) @ (b - a), 1e-9), 0, 1)
        return np.linalg.norm(q - (a + t[..., None] * (b - a)), axis=-1) - (part["ra"] + (part["rb"] - part["ra"]) * t)

    def _skin(self, skin):
        parts = [p for p in self.parts if p["skin"] == skin]
        ends = []
        for p in parts:
            m = np.array([1, -1 if p["flip"] else 1, 1])
            reach = p["r"].max() if p["kind"] == "ball" else max(p["ra"], p["rb"]) * max(1, p["wide"])
            for q in ([p["a"]] if p["kind"] == "ball" else [p["a"], p["b"]]):
                ends += [q * m - reach - 8, q * m + reach + 8]
        low, high = np.min(ends, 0), np.max(ends, 0)
        size = self.voxel * (.5 if skin == "eye" else 1)
        n = np.ceil((high - low) / size).astype(int)
        grid = np.stack(np.meshgrid(*[low[i] + np.arange(n[i]) * size for i in range(3)], indexing="ij"), -1)
        field = None
        for p in parts:
            d = self._far(p, grid)
            if field is None:
                field = d
                continue
            h = np.clip(.5 + .5 * (field - d) / p["k"], 0, 1)
            field = field * (1 - h) + d * h - p["k"] * h * (1 - h)
        band = openvdb.FloatGrid(1e3)
        band.copyFromArray(field.astype(np.float32))
        points, tris, quads = band.convertToPolygons(isovalue=0.0, adaptivity=0.0)
        points = points * size + low
        faces = [tuple(int(i) for i in f) for f in quads] + [tuple(int(i) for i in f) for f in tris]
        return points, faces, parts

    def _paint(self, points, normals, parts, near, colouring):
        """Each part's own colour, then the creature's markings, then dabs of a broad brush."""
        blend = 1 / (np.maximum(near, 0) + 1.5) ** 4
        blend /= blend.sum(1, keepdims=True)
        rgb = blend @ np.array([p["colour"] for p in parts])
        if colouring:
            rgb = colouring(points, normals, rgb)
        dabs = max(40, len(points) // 26)
        at = points[self.rng.choice(len(points), min(dabs, len(points)), replace=False)]
        stretch = np.array(self.stroke)
        own = np.empty(len(points), int)
        for i in range(0, len(points), 2000):
            gap = ((points[i:i + 2000, None] - at[None]) * stretch)
            own[i:i + 2000] = (gap ** 2).sum(-1).argmin(1)
        value = self.rng.normal(0, .085, len(at))[own][:, None]
        warm = self.rng.normal(0, .02, len(at))[own][:, None]
        rgb = rgb * (1 + value) + warm * np.array([1, .2, -.8])
        # Light from above and a darker underside, as a painter would lay it in.
        return rgb * (1 + .10 * normals[:, 2:3])

    def build(self, colouring=None):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        rig = self._rig()
        for skin in dict.fromkeys(p["skin"] for p in self.parts):
            points, faces, parts = self._skin(skin)
            me = bpy.data.meshes.new(skin)
            me.from_pydata([world(p) * self.scale for p in points], [], faces)
            ob = bpy.data.objects.new(skin, me)
            bpy.context.collection.objects.link(ob)
            bpy.context.view_layer.objects.active = ob
            smooth = ob.modifiers.new("smooth", "SMOOTH")
            smooth.iterations, smooth.factor = (4, .5) if skin == "fur" else (2, .5)
            bpy.ops.object.modifier_apply(modifier="smooth")
            slim = ob.modifiers.new("slim", "DECIMATE")
            slim.ratio = min(1, (9000 if skin == "fur" else 2600) / max(1, len(me.polygons) * 2))
            bpy.ops.object.modifier_apply(modifier="slim")
            me = ob.data
            me.shade_smooth()
            flat = np.empty(len(me.vertices) * 3)
            me.vertices.foreach_get("co", flat)
            co = flat.reshape(-1, 3) / self.scale
            points = np.stack([-co[:, 1], co[:, 0], co[:, 2]], -1)
            me.vertices.foreach_get("normal", flat)
            out = flat.reshape(-1, 3)
            normals = np.stack([-out[:, 1], out[:, 0], out[:, 2]], -1)
            near = np.stack([self._far(p, points) for p in parts], 1)
            rgb = self._paint(points, normals, parts, near, colouring if skin == "fur" else None)
            layer = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
            layer.data.foreach_set("color", np.c_[linear(rgb), np.ones(len(rgb))].ravel())
            self._weigh(ob, parts, near)
            self._coat(ob, skin)
            self._hang(ob, rig)
        for bone, rows, picture in self.wings:
            self._sail(bone, rows, picture, rig)
        self._animate(rig)
        return rig

    def _weigh(self, ob, parts, near):
        hold = 1 / (np.maximum(near, 0) + 2.0) ** 3
        names = list(dict.fromkeys(p["bone"] for p in parts))
        total = np.zeros((len(hold), len(names)))
        for i, p in enumerate(parts):
            total[:, names.index(p["bone"])] += hold[:, i]
        total[total < np.sort(total, 1)[:, [-min(4, len(names))]]] = 0
        total /= total.sum(1, keepdims=True)
        for j, name in enumerate(names):
            group = ob.vertex_groups.new(name=name)
            for i in np.nonzero(total[:, j] > .01)[0]:
                group.add([int(i)], float(total[i, j]), "REPLACE")

    def _coat(self, ob, skin):
        m = bpy.data.materials.new(skin.capitalize())
        m.use_nodes = True
        tree = m.node_tree
        face = tree.nodes["Principled BSDF"]
        face.inputs["Roughness"].default_value = .12 if skin == "eye" else .85
        paint = tree.nodes.new("ShaderNodeVertexColor")
        paint.layer_name = "Col"
        tree.links.new(paint.outputs["Color"], face.inputs["Base Color"])
        ob.data.materials.append(m)

    def _sail(self, bone, rows, picture, rig):
        wide = len(rows[0])
        verts = [world(p) * self.scale for row in rows for p, _ in row]
        faces = [(r * wide + c, r * wide + c + 1, (r + 1) * wide + c + 1, (r + 1) * wide + c)
                 for r in range(len(rows) - 1) for c in range(wide - 1)]
        me = bpy.data.meshes.new("Wing " + bone)
        me.from_pydata(verts, [], faces)
        spread = [uv for row in rows for _, uv in row]
        layer = me.uv_layers.new(name="UVMap")
        for loop in me.loops:
            layer.data[loop.index].uv = spread[loop.vertex_index]
        ob = bpy.data.objects.new("Wing " + bone, me)
        bpy.context.collection.objects.link(ob)
        ob.vertex_groups.new(name=bone).add(range(len(verts)), 1.0, "REPLACE")
        m = bpy.data.materials.get("Wing") or bpy.data.materials.new("Wing")
        if not m.use_nodes:
            m.use_nodes = True
            tree = m.node_tree
            face = tree.nodes["Principled BSDF"]
            image = tree.nodes.new("ShaderNodeTexImage")
            image.image = bpy.data.images.load(picture, check_existing=True)
            image.image.pack()
            image.extension = "EXTEND"
            face.inputs["Roughness"].default_value = .7
            tree.links.new(image.outputs["Color"], face.inputs["Base Color"])
            tree.links.new(image.outputs["Alpha"], face.inputs["Alpha"])
        me.materials.append(m)
        self._hang(ob, rig)

    def _hang(self, ob, rig):
        ob.parent = rig
        ob.modifiers.new("Armature", "ARMATURE").object = rig

    def _rig(self):
        data = bpy.data.armatures.new(self.name)
        rig = bpy.data.objects.new(self.name, data)
        bpy.context.collection.objects.link(rig)
        bpy.context.view_layer.objects.active = rig
        bpy.ops.object.mode_set(mode="EDIT")
        for name, head, tail, parent in self.bones:
            bone = data.edit_bones.new(name)
            bone.head, bone.tail = world(head) * self.scale, world(tail) * self.scale
            if parent:
                bone.parent = data.edit_bones[parent]
        bpy.ops.object.mode_set(mode="OBJECT")
        return rig

    def _animate(self, rig):
        """Turns are given round the creature's own axes: p nose up (a leg swings forward),
        y to its left, r over to its left, m a move and z a size."""
        scene = bpy.context.scene
        scene.render.fps = 30
        rig.animation_data_create()
        for bone in rig.pose.bones:
            bone.rotation_mode = "QUATERNION"
        for name, seconds, pose in self.clips:
            action = bpy.data.actions.new(name)
            rig.animation_data.action = action
            frames = round(seconds * 30)
            last = {}
            for frame in range(frames + 1):
                asked = pose(frame / frames)
                for bone in rig.pose.bones:
                    want = asked.get(bone.name, {})
                    turn = (Matrix.Rotation(math.radians(want.get("y", 0)), 3, "Z")
                            @ Matrix.Rotation(-math.radians(want.get("p", 0)), 3, "X")
                            @ Matrix.Rotation(math.radians(want.get("r", 0)), 3, "Y"))
                    rest = bone.bone.matrix_local.to_3x3()
                    quat = (rest.inverted() @ turn @ rest).to_quaternion()
                    if bone.name in last and last[bone.name].dot(quat) < 0:
                        quat.negate()
                    last[bone.name] = quat
                    bone.rotation_quaternion = quat
                    bone.location = rest.inverted() @ (world(want.get("m", (0, 0, 0))) * self.scale)
                    size = want.get("z", 1.0)
                    bone.scale = (size,) * 3 if isinstance(size, (int, float)) else size
                    for path in ("rotation_quaternion", "location", "scale"):
                        bone.keyframe_insert(path, frame=frame, group=bone.name)
            action.use_fake_user = True
            track = rig.animation_data.nla_tracks.new()
            track.name = name
            track.strips.new(name, 0, action)
            track.mute = True
        rig.animation_data.action = None
        for bone in rig.pose.bones:
            bone.matrix_basis.identity()

    def save(self, blend, glb):
        bpy.ops.wm.save_as_mainfile(filepath=blend, compress=True)
        bpy.ops.export_scene.gltf(filepath=glb, export_format="GLB", export_animation_mode="NLA_TRACKS",
                                  export_vertex_color="ACTIVE", export_all_vertex_colors=False,
                                  export_optimize_animation_size=True, export_yup=True)
