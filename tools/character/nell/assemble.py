"""Puts Nell together: one skeleton, her body and face on it, and each piece of
clothing as a model of its own on the same skeleton.

    blender -b --factory-startup -P assemble.py -- PARTS_FOLDER OUT_FOLDER"""
import json
import math
import os
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

from body import ANKLE, ELBOW, FINGERS, HIP, KNEE, SHOULDER, WRIST
from cloth import join
from head import EYE, local, world
from shapes import only, points_of, smooth

PARTS, OUT = sys.argv[sys.argv.index("--") + 1:][:2]
JOINTS = ("Proximal", "Intermediate", "Distal")
THUMB = ("Metacarpal", "Proximal", "Distal")


def skeleton():
    """The bones, named as the game's other people's are. The trunk and limbs come
    before the fingers: the game can only hide a body under clothes by its first thirty."""
    bones = [("Hips", None, (0, 0, 0.900), (0, 0, 0.985)), ("Spine02", "Hips", (0, 0, 0.985), (0, 0, 1.085)),
             ("Spine01", "Spine02", (0, 0, 1.085), (0, 0, 1.185)), ("Spine", "Spine01", (0, 0, 1.185), (0, 0, 1.270)),
             ("neck", "Spine", (0, 0.010, 1.275), (0, 0.006, 1.335)), ("Head", "neck", (0, 0.006, 1.335), (0, 0.006, 1.520))]
    for side, s in (("Left", 1), ("Right", -1)):
        m = lambda p: (p[0] * s, p[1], p[2])
        toe = (0.214, -0.088, 0.036)
        bones += [(side + "Shoulder", "Spine", m((0.045, 0.0, 1.232)), m(SHOULDER)), (side + "Arm", side + "Shoulder", m(SHOULDER), m(ELBOW)),
                  (side + "ForeArm", side + "Arm", m(ELBOW), m(WRIST)), (side + "Hand", side + "ForeArm", m(WRIST), m((0.700, 0, 1.183))),
                  (side + "UpLeg", "Hips", m(HIP), m(KNEE)), (side + "Leg", side + "UpLeg", m(KNEE), m(ANKLE)),
                  (side + "Foot", side + "Leg", m(ANKLE), m(toe)), (side + "ToeBase", side + "Foot", m(toe), m((0.224, -0.150, 0.034)))]
    for side, s in (("Left", 1), ("Right", -1)):
        m = lambda p: (p[0] * s, p[1], p[2])
        for finger, at in FINGERS.items():
            before = side + "Hand"
            for k, part in enumerate(THUMB if finger == "Thumb" else JOINTS):
                name = side + finger + part
                bones.append((name, before, m(at[k]), m(at[k + 1])))
                before = name
        eye = world(np.array([EYE[0] * s, EYE[1], EYE[2]]))
        bones.append((side + "Eye", "Head", tuple(eye), tuple(eye + np.array([0, -0.03, 0]))))
    data = bpy.data.armatures.new("Armature")
    rig = bpy.data.objects.new("Armature", data)
    bpy.context.scene.collection.objects.link(rig)
    only(rig)
    bpy.ops.object.mode_set(mode="EDIT")
    for name, parent, head, tail in bones:
        bone = data.edit_bones.new(name)
        bone.head, bone.tail = head, tail
        if parent:
            bone.parent = data.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    return rig, [b[0] for b in bones]


# ---------------------------------------------------------------- weights
def weigh(p, kind):
    """How much each bone pulls each point: bone name to a share per point."""
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    ax = np.abs(x)
    left = x > 0
    w = {}

    def give(name, amount):
        w[name] = w.get(name, 0) + amount

    def sides(name, amount, share=None):
        share = left.astype(float) if share is None else share
        give("Left" + name, amount * share)
        give("Right" + name, amount * (1 - share))
    if kind == "hair":
        return {"Head": np.ones(len(p))}
    ones = np.ones(len(p))
    # Up the back, one bone handing over to the next.
    steps = [("Hips", None), ("Spine02", 0.985), ("Spine01", 1.090), ("Spine", 1.185)]
    share = [ones] + [smooth(at - 0.045, at + 0.045, z) for _, at in steps[1:]]
    trunk = {}
    for i, (name, _) in enumerate(steps):
        trunk[name] = share[i] * (1 - share[i + 1]) if i + 1 < len(steps) else share[i]
    # The neck and head.
    q = local(p)
    slim = smooth(0.120, 0.085, np.hypot(ax, np.minimum(y, 0) * 0.8)) if kind != "face" else ones
    neck = smooth(1.248, 1.292, z) * slim
    head = smooth(-112, -70, q[:, 2] + 1.0 * np.maximum(q[:, 1] - 22, 0)) * (kind in ("face", "body"))
    if kind not in ("face", "body"):
        neck = neck * 0.45
    if kind == "face":
        neck = np.maximum(neck, head)
    # Arms.
    arm = np.zeros(len(p))
    if kind in ("body", "top"):
        start, end = (0.085, 0.215) if kind == "top" else (0.095, 0.195)
        under = np.where(ax < 0.30, smooth(1.055, 1.135, z), smooth(1.0, 1.04, z))
        arm = smooth(start, end, ax) * under
        clav = smooth(0.03, 0.12, ax) * smooth(1.14, 1.22, z) * (1 - arm) * 0.6 * (1 - neck)
        fore = smooth(ELBOW[0] - 0.048, ELBOW[0] + 0.048, ax)
        hand = smooth(WRIST[0] - 0.028, WRIST[0] + 0.022, ax) if kind == "body" else 0 * ax
        sides("Arm", arm * (1 - fore))
        sides("ForeArm", arm * fore * (1 - hand))
        palm = arm * hand
        if kind == "body":
            fingers(p, palm, give, left)
        sides("Shoulder", clav)
    else:
        clav = 0
    # Legs, and a skirt that swings with them.
    leg = np.zeros(len(p))
    if kind in ("body", "legs", "feet"):
        leg = smooth(0.905, 0.775, z)
        half = smooth(-0.022, 0.022, x)
        shin = smooth(KNEE[2] + 0.06, KNEE[2] - 0.06, z)
        foot = smooth(0.185, 0.115, z) if kind != "legs" else 0 * z
        toe = smooth(-0.070, -0.108, y) * smooth(0.13, 0.09, z)
        sides("UpLeg", leg * (1 - shin), half)
        sides("Leg", leg * shin * (1 - foot), half)
        sides("Foot", leg * shin * foot * (1 - toe), half)
        sides("ToeBase", leg * shin * foot * toe, half)
    elif kind == "top":
        leg = 0.94 * smooth(0.93, 0.74, z) * (ax < 0.35)
        half = smooth(-0.085, 0.085, x)
        sides("UpLeg", leg, half)
    rest = np.clip(1 - arm - clav, 0, 1) * (1 - leg)
    for name, amount in trunk.items():
        give(name, amount * rest * (1 - neck))
    give("neck", rest * neck * (1 - head))
    give("Head", rest * neck * head)
    return w


def fingers(p, palm, give, left):
    q = p.copy()
    q[:, 0] = np.abs(q[:, 0])
    best, which, along = np.full(len(p), 9.0), np.zeros(len(p), int), np.zeros(len(p))
    names = list(FINGERS)
    for k, name in enumerate(names):
        at = np.array(FINGERS[name])
        run = np.r_[0, np.cumsum(np.linalg.norm(np.diff(at, axis=0), axis=1))]
        for i in range(3):
            ab = at[i + 1] - at[i]
            t = np.clip((q - at[i]) @ ab / (ab @ ab), 0 if i else -0.6, 1 if i < 2 else 1.6)
            d = np.linalg.norm(q - at[i] - t[:, None] * ab, axis=1)
            hit = d < best
            best = np.where(hit, d, best)
            which = np.where(hit, k, which)
            along = np.where(hit, run[i] + t * np.linalg.norm(ab), along)
    left_over = palm.copy()
    for k, name in enumerate(names):
        at = np.array(FINGERS[name])
        run = np.r_[0, np.cumsum(np.linalg.norm(np.diff(at, axis=0), axis=1))]
        mine = (which == k) * palm
        soft = 0.007 if name != "Thumb" else 0.010
        s = [smooth(run[i] - soft, run[i] + soft, along) for i in range(3)]
        parts = THUMB if name == "Thumb" else JOINTS
        for i in range(3):
            amount = mine * s[i] * (1 - (s[i + 1] if i < 2 else 0))
            give("Left" + name + parts[i], amount * left)
            give("Right" + name + parts[i], amount * ~left)
            left_over = left_over - amount
    give("LeftHand", np.clip(left_over, 0, 1) * left)
    give("RightHand", np.clip(left_over, 0, 1) * ~left)


def hang(obj, rig, order, kind):
    p = points_of(obj).astype(np.float64)
    if kind == "eyes":
        shares = {"LeftEye": (p[:, 0] > 0).astype(float), "RightEye": (p[:, 0] < 0).astype(float)}
    else:
        shares = weigh(p, kind)
    table = np.zeros((len(p), len(order)))
    for name, amount in shares.items():
        table[:, order.index(name)] = amount
    # The four strongest pulls, adding up to one.
    weakest = np.sort(table, axis=1)[:, -4][:, None]
    table = np.where(table >= np.maximum(weakest, 0.004), table, 0)
    total = table.sum(axis=1, keepdims=True)
    assert (total > 0.05).all(), "%s has points no bone holds" % obj.name
    table /= total
    obj.vertex_groups.clear()
    for i, name in enumerate(order):
        group = obj.vertex_groups.new(name=name)
        for v in np.nonzero(table[:, i])[0]:
            group.add([int(v)], float(table[v, i]), "REPLACE")
    obj.parent = rig
    obj.modifiers.new("Armature", "ARMATURE").object = rig


def close_neck(face, body):
    """Lays the foot of the head's neck onto the body's skin."""
    tree = BVHTree.FromObject(body, bpy.context.evaluated_depsgraph_get())
    p = points_of(face).astype(np.float64)
    push = np.zeros_like(p)
    for i in np.nonzero(p[:, 2] < 1.300)[0]:
        out = Vector((p[i, 0], p[i, 1] - 0.012, 0))
        if out.length < 0.030 or local(p[i])[1] > 45:
            continue
        way = out.normalized()
        hit = tree.ray_cast(Vector((0, 0.012, p[i, 2])) + way * 0.2, -way, 0.2)
        if hit[0] is None:
            continue
        t = float(smooth(1.297, 1.280, p[i, 2]))
        push[i] = (np.array(hit[0] + way * 0.0016) - p[i]) * t
    keys = face.data.shape_keys.key_blocks
    for key in keys:
        co = np.empty(p.size, dtype=np.float32)
        key.data.foreach_get("co", co)
        key.data.foreach_set("co", (co.reshape(-1, 3) + push).astype(np.float32).ravel())
    face.data.vertices.foreach_set("co", (p + push).astype(np.float32).ravel())


# ---------------------------------------------------------------- a clip of her own
def hello(rig):
    """She looks up, plants a hand on her hip and waves, fingers and all."""
    fps, seconds = 30, 4.6
    scene = bpy.context.scene
    scene.render.fps = fps
    scene.frame_start, scene.frame_end = 0, int(fps * seconds)
    rig.animation_data_create()
    rig.animation_data.action = bpy.data.actions.new("Nell_Hello")
    pose = rig.pose.bones
    rest = {b.name: b.bone.matrix_local.copy() for b in pose}

    def solve(side, target, elbow_way, world_of):
        """Two bones to a point, the elbow leaning elbow_way."""
        s = "Left" if side > 0 else "Right"
        base = world_of[s + "Shoulder"] @ rest[s + "Shoulder"].inverted() @ rest[s + "Arm"].translation
        a = (rest[s + "ForeArm"].translation - rest[s + "Arm"].translation).length
        b = (rest[s + "Hand"].translation - rest[s + "ForeArm"].translation).length
        d = target - base
        far = min(d.length, (a + b) * 0.995)
        way = d.normalized()
        bend = (elbow_way - way * elbow_way.dot(way)).normalized()
        c = (a * a + far * far - b * b) / (2 * a * far)
        elbow = base + way * a * c + bend * a * math.sqrt(max(0, 1 - c * c))
        return base, elbow, base + way * far

    def aimed(name, at, to, roll_to=None):
        """The bone laid from at towards to, its up side turned roll_to."""
        old = rest[name]
        y0 = (old.to_3x3() @ Vector((0, 1, 0))).normalized()
        y1 = (to - at).normalized()
        up0 = Vector((0, 0, 1))
        up0 = (up0 - y0 * up0.dot(y0)).normalized()
        frame0 = Matrix((y0, up0, y0.cross(up0))).transposed()
        up1 = roll_to if roll_to is not None else y0.rotation_difference(y1) @ up0
        up1 = (up1 - y1 * up1.dot(y1)).normalized()
        frame1 = Matrix((y1, up1, y1.cross(up1))).transposed()
        turn = frame1 @ frame0.transposed()
        return Matrix.Translation(at) @ (turn @ old.to_3x3()).to_4x4()

    ease = lambda a, b, t: float(smooth(a, b, t))
    for frame in range(scene.frame_end + 1):
        t = frame / fps
        up = ease(0.35, 1.05, t) * (1 - ease(3.45, 4.35, t))
        wave = math.sin((t - 0.95) * math.tau * 1.9) * ease(0.9, 1.2, t) * (1 - ease(3.1, 3.5, t))
        breath = math.sin(t / seconds * math.tau)
        W = {}

        def turn(name, parent, rx=0, ry=0, rz=0, shift=(0, 0, 0)):
            """Turned in degrees about her own side-to-side, front-to-back and upright lines."""
            base = W[parent] @ rest[parent].inverted() @ rest[name] if parent else rest[name].copy()
            spin = Matrix.Rotation(math.radians(rz), 4, "Z") @ Matrix.Rotation(math.radians(ry), 4, "Y") @ Matrix.Rotation(math.radians(rx), 4, "X")
            at = base.translation + Vector(shift)
            W[name] = Matrix.Translation(at) @ (spin.to_3x3() @ base.to_3x3()).to_4x4()
        turn("Hips", None, ry=-1.5 - 2.0 * up, shift=(0.012 + 0.016 * up, 0, -0.010 + 0.002 * breath))
        turn("Spine02", "Hips", ry=2.5 * up, rx=0.6 * breath)
        turn("Spine01", "Spine02", ry=2.5 * up, rx=0.6 * breath, rz=2 * up)
        turn("Spine", "Spine01", ry=2.0 * up, rx=0.5 * breath - 1.5 * up)
        turn("neck", "Spine", ry=-3 * up, rx=-1.5 * up)
        turn("Head", "neck", ry=-6 * up + 1.2 * wave, rx=-3 * up, rz=-3 * up)
        turn("LeftShoulder", "Spine", ry=6)
        turn("RightShoulder", "Spine", ry=8 * up - 5)
        for eye in ("LeftEye", "RightEye"):
            turn(eye, "Head")
        # Her left hand on her hip.
        hip = Vector((0.262, -0.045, 0.952))
        base, elbow, wrist = solve(1, hip, Vector((0.8, 0.75, -0.1)), W)
        W["LeftArm"] = aimed("LeftArm", base, elbow)
        W["LeftForeArm"] = aimed("LeftForeArm", elbow, wrist, Vector((0.6, 0.3, 0.7)))
        W["LeftHand"] = aimed("LeftHand", wrist, wrist + Vector((-0.10, -0.75, -0.42)), Vector((0.95, -0.12, 0.25)))
        # Her right hand down at her side, up to wave, and down again.
        low, high = Vector((-0.335, -0.070, 0.790)), Vector((-0.395 - 0.040 * wave, -0.195, 1.360))
        mid = Vector((-0.42, -0.24, 1.05))
        at = low * (1 - up) ** 2 + mid * 2 * up * (1 - up) + high * up ** 2
        base, elbow, wrist = solve(-1, at, Vector((-0.55, 0.35 - 0.2 * up, -0.75)), W)
        W["RightArm"] = aimed("RightArm", base, elbow)
        W["RightForeArm"] = aimed("RightForeArm", elbow, wrist, Vector((-0.9, 0.35, 0.0)).lerp(Vector((0, 1, 0.1)), up))
        point = Vector((-0.02, -0.12, -1)).lerp(Vector((-0.30 * wave - 0.03, -0.12, 1)), up)
        if point.length < 0.3:
            point = Vector((-0.4, -0.9, point.z))
        W["RightHand"] = aimed("RightHand", wrist, wrist + point, Vector((-1, 0.1, 0)).lerp(Vector((0, 1, 0.12)), up))
        for side, s in (("Left", 1), ("Right", -1)):
            for n, (finger, at_) in enumerate(FINGERS.items()):
                before = side + "Hand"
                for k, part in enumerate(THUMB if finger == "Thumb" else JOINTS):
                    name = side + finger + part
                    flutter = 9 * math.sin((t - 0.95) * math.tau * 1.9 - n * 0.7) * up
                    curl = (24 if side == "Left" else 20 * (1 - up) + 5 * up + flutter) * (0.6 if finger == "Thumb" else 1)
                    m = W[before] @ rest[before].inverted() @ rest[name]
                    # Fingers close about the line across the palm; the thumb across it.
                    axis = Vector((0, 1, 0)) if finger != "Thumb" else Vector((0.35 * s, 0.5, -0.75 * s)).normalized()
                    hold = W[side + "Hand"].to_3x3() @ rest[side + "Hand"].to_3x3().inverted()
                    spin = Matrix.Rotation(math.radians(curl) * s, 3, hold @ axis)
                    W[name] = Matrix.Translation(m.translation) @ (spin @ m.to_3x3()).to_4x4()
                    before = name
        # Her feet stay where they stand.
        for side, s in (("Left", 1), ("Right", -1)):
            hipat = W["Hips"] @ rest["Hips"].inverted() @ rest[side + "UpLeg"].translation
            ankle = rest[side + "Foot"].translation
            a = (rest[side + "Leg"].translation - rest[side + "UpLeg"].translation).length
            b = (ankle - rest[side + "Leg"].translation).length
            d = ankle - hipat
            far, way = min(d.length, (a + b) * 0.999), d.normalized()
            c = (a * a + far * far - b * b) / (2 * a * far)
            fwd = Vector((0.12 * s, -1, 0))
            bend = (fwd - way * fwd.dot(way)).normalized()
            knee = hipat + way * a * c + bend * a * math.sqrt(max(0, 1 - c * c))
            W[side + "UpLeg"] = aimed(side + "UpLeg", hipat, knee)
            W[side + "Leg"] = aimed(side + "Leg", knee, ankle)
            W[side + "Foot"] = rest[side + "Foot"].copy()
            W[side + "ToeBase"] = rest[side + "ToeBase"].copy()
        for bone in pose:
            parent = bone.parent
            local_ = rest[bone.name] if parent is None else rest[parent.name].inverted() @ rest[bone.name]
            mine = W[bone.name] if parent is None else W[parent.name].inverted() @ W[bone.name]
            bone.rotation_mode = "QUATERNION"
            bone.matrix_basis = local_.inverted() @ mine
            bone.keyframe_insert("rotation_quaternion", frame=frame)
            if parent is None:
                bone.keyframe_insert("location", frame=frame)


# ---------------------------------------------------------------- out to the game
def export(rig, objs, name, order, moves=False):
    bpy.ops.object.select_all(action="DESELECT")
    for o in [rig] + objs:
        o.select_set(True)
    path = os.path.join(OUT, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_animations=moves, export_animation_mode="ACTIVE_ACTIONS",
                              export_vertex_color="NONE", export_image_format="AUTO", export_yup=True, export_morph=True, export_morph_normal=True,
                              export_influence_nb=4, export_def_bones=False)
    trunk_first(path, order)
    print("OUT", name, "%.1f MB" % (os.path.getsize(path) / 1e6))


def trunk_first(path, order):
    """Lists the skin's bones in our order: fingers last."""
    raw = bytearray(open(path, "rb").read())
    size = struct.unpack_from("<I", raw, 12)[0]
    doc = json.loads(raw[20:20 + size])
    start = 20 + size + 8
    for clip in doc.get("animations", []):
        clip["name"] = "Nell_Hello"
    for number, skin in enumerate(doc.get("skins", [])):
        names = [doc["nodes"][j]["name"] for j in skin["joints"]]
        new = sorted(range(len(names)), key=lambda i: order.index(names[i]))
        where = np.argsort(new)
        skin["joints"] = [skin["joints"][i] for i in new]

        def view(k):
            a = doc["accessors"][k]
            v = doc["bufferViews"][a["bufferView"]]
            return a, start + v.get("byteOffset", 0) + a.get("byteOffset", 0)
        a, at = view(skin["inverseBindMatrices"])
        m = np.frombuffer(bytes(raw[at:at + a["count"] * 64]), dtype=np.float32).reshape(-1, 16)
        raw[at:at + a["count"] * 64] = m[new].tobytes()
        for node in doc["nodes"]:
            if node.get("skin") != number or "mesh" not in node:
                continue
            for part in doc["meshes"][node["mesh"]]["primitives"]:
                a, at = view(part["attributes"]["JOINTS_0"])
                kind = {5121: np.uint8, 5123: np.uint16}[a["componentType"]]
                long = a["count"] * 4 * kind().itemsize
                old = np.frombuffer(bytes(raw[at:at + long]), dtype=kind)
                raw[at:at + long] = where[old].astype(kind).tobytes()
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    rest = bytes(raw[20 + size:])
    with open(path, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 20 + len(text) + len(rest)) + struct.pack("<I4s", len(text), b"JSON") + text + rest)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    os.makedirs(OUT, exist_ok=True)
    rig, order = skeleton()
    got = {}
    for part in ("head", "hair", "body", "cardigan", "kitchen", "raincoat", "trousers", "boots"):
        with bpy.data.libraries.load(os.path.join(PARTS, part + ".blend")) as (there, here):
            here.objects = there.objects
        meshes = [o for o in here.objects if o and o.type == "MESH"]
        for o in meshes:
            bpy.context.scene.collection.objects.link(o)
        got[part] = meshes
    face = next(o for o in got["head"] if o.data.shape_keys)
    eyes = join([o for o in got["head"] if not o.data.shape_keys], "Eyes")
    body = got["body"][0]
    bpy.context.view_layer.update()
    close_neck(face, body)
    for obj, kind in ((face, "face"), (eyes, "eyes"), (got["hair"][0], "hair"), (body, "body"), (got["cardigan"][0], "top"),
                      (got["kitchen"][0], "top"), (got["raincoat"][0], "top"), (got["trousers"][0], "legs"), (got["boots"][0], "feet")):
        hang(obj, rig, order, kind)
    export(rig, [face, eyes, got["hair"][0], body], "nell", order)
    for part in ("cardigan", "kitchen", "raincoat", "trousers", "boots"):
        export(rig, got[part], part, order)
    hello(rig)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(PARTS, "nell.blend"), compress=False)
    export(rig, [got["boots"][0]], "hello", order, moves=True)


if __name__ == "__main__":
    main()
