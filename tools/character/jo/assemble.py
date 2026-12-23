"""Puts Jo together: one skeleton, her body and face on it, and each piece of
clothing as a model of its own on the same skeleton.

    blender -b --factory-startup -P assemble.py -- PARTS_FOLDER OUT_FOLDER

The way of it is Nell's (tools/character/nell/assemble.py). It is written out again
here because that script runs as soon as it is imported, and every height in it is hers."""
import json
import os
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import borrow
borrow.paths()
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

from body import ANKLE, ELBOW, FINGERS, HIP, KNEE, SHOULDER, TOE, TOE_END, WRIST
from cloth import join
from head import EYE, local, world
from shapes import only, points_of, smooth

PARTS, OUT = sys.argv[sys.argv.index("--") + 1:][:2]
JOINTS = ("Proximal", "Intermediate", "Distal")
THUMB = ("Metacarpal", "Proximal", "Distal")
CLOTHES = (("apron", "top"), ("trousers", "legs"), ("shoes", "feet"))
BACK = (0.965, 1.050, 1.155, 1.262, 1.358)


def skeleton():
    """The bones, named and ordered as Nell's are: trunk and limbs before the fingers,
    as the game can only hide a body under clothes by its first thirty."""
    bones = [("Hips", None, (0, 0, BACK[0]), (0, 0, BACK[1])), ("Spine02", "Hips", (0, 0, BACK[1]), (0, 0, BACK[2])),
             ("Spine01", "Spine02", (0, 0, BACK[2]), (0, 0, BACK[3])), ("Spine", "Spine01", (0, 0, BACK[3]), (0, 0, BACK[4])),
             ("neck", "Spine", (0, 0.012, 1.363), (0, 0.007, 1.428)), ("Head", "neck", (0, 0.007, 1.428), (0, 0.007, 1.615))]
    for side, s in (("Left", 1), ("Right", -1)):
        m = lambda p: (p[0] * s, p[1], p[2])
        bones += [(side + "Shoulder", "Spine", m((0.040, 0.0, 1.318)), m(SHOULDER)), (side + "Arm", side + "Shoulder", m(SHOULDER), m(ELBOW)),
                  (side + "ForeArm", side + "Arm", m(ELBOW), m(WRIST)), (side + "Hand", side + "ForeArm", m(WRIST), m((WRIST[0] + 0.088, 0, WRIST[2] - 0.001))),
                  (side + "UpLeg", "Hips", m(HIP), m(KNEE)), (side + "Leg", side + "UpLeg", m(KNEE), m(ANKLE)),
                  (side + "Foot", side + "Leg", m(ANKLE), m(TOE)), (side + "ToeBase", side + "Foot", m(TOE), m(TOE_END))]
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
    steps = [("Hips", None), ("Spine02", BACK[1]), ("Spine01", BACK[2] + 0.004), ("Spine", BACK[3])]
    share = [ones] + [smooth(at - 0.045, at + 0.045, z) for _, at in steps[1:]]
    trunk = {}
    for i, (name, _) in enumerate(steps):
        trunk[name] = share[i] * (1 - share[i + 1]) if i + 1 < len(steps) else share[i]
    # The neck and head.
    q = local(p)
    slim = smooth(0.108, 0.076, np.hypot(ax, np.minimum(y, 0) * 0.8)) if kind != "face" else ones
    neck = smooth(1.335, 1.380, z) * slim
    head = smooth(-112, -70, q[:, 2] + 1.0 * np.maximum(q[:, 1] - 22, 0)) * (kind in ("face", "body"))
    if kind not in ("face", "body"):
        neck = neck * 0.45
    if kind == "face":
        neck = np.maximum(neck, head)
    # Arms.
    arm = np.zeros(len(p))
    if kind in ("body", "top"):
        start, end = (0.080, 0.205) if kind == "top" else (0.086, 0.183)
        under = np.where(ax < 0.28, smooth(1.140, 1.220, z), smooth(1.085, 1.125, z))
        arm = smooth(start, end, ax) * under
        clav = smooth(0.03, 0.11, ax) * smooth(1.225, 1.305, z) * (1 - arm) * 0.6 * (1 - neck)
        fore = smooth(ELBOW[0] - 0.048, ELBOW[0] + 0.048, ax)
        hand = smooth(WRIST[0] - 0.028, WRIST[0] + 0.022, ax) if kind == "body" else 0 * ax
        sides("Arm", arm * (1 - fore))
        sides("ForeArm", arm * fore * (1 - hand))
        if kind == "body":
            fingers(p, arm * hand, give, left)
        sides("Shoulder", clav)
    else:
        clav = 0
    # Legs, and an apron that swings with them.
    leg = np.zeros(len(p))
    if kind in ("body", "legs", "feet"):
        leg = smooth(0.970, 0.840, z)
        half = smooth(-0.022, 0.022, x)
        shin = smooth(KNEE[2] + 0.06, KNEE[2] - 0.06, z)
        foot = smooth(0.175, 0.105, z) if kind != "legs" else 0 * z
        toe = smooth(-0.070, -0.108, y) * smooth(0.13, 0.09, z)
        sides("UpLeg", leg * (1 - shin), half)
        sides("Leg", leg * shin * (1 - foot), half)
        sides("Foot", leg * shin * foot * (1 - toe), half)
        sides("ToeBase", leg * shin * foot * toe, half)
    elif kind == "top":
        leg = 0.96 * smooth(0.990, 0.810, z) * (ax < 0.35)
        half = smooth(-0.090, 0.090, x)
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
    for i in np.nonzero(p[:, 2] < 1.395)[0]:
        out = Vector((p[i, 0], p[i, 1] - 0.016, 0))
        if out.length < 0.026 or local(p[i])[1] > 45:
            continue
        way = out.normalized()
        hit = tree.ray_cast(Vector((0, 0.016, p[i, 2])) + way * 0.2, -way, 0.2)
        if hit[0] is None:
            continue
        push[i] = (np.array(hit[0] + way * 0.0016) - p[i]) * float(smooth(1.392, 1.375, p[i, 2]))
    for key in face.data.shape_keys.key_blocks:
        co = np.empty(p.size, dtype=np.float32)
        key.data.foreach_get("co", co)
        key.data.foreach_set("co", (co.reshape(-1, 3) + push).astype(np.float32).ravel())
    face.data.vertices.foreach_set("co", (p + push).astype(np.float32).ravel())


# ---------------------------------------------------------------- out to the game
def export(rig, objs, name, order):
    bpy.ops.object.select_all(action="DESELECT")
    for o in [rig] + objs:
        o.select_set(True)
    path = os.path.join(OUT, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_animations=False, export_vertex_color="NONE",
                              export_image_format="AUTO", export_yup=True, export_morph=True, export_morph_normal=True, export_influence_nb=4,
                              export_def_bones=False)
    trunk_first(path, order)
    print("OUT", name, "%.1f MB" % (os.path.getsize(path) / 1e6))


def trunk_first(path, order):
    """Lists the skin's bones in our order: fingers last."""
    raw = bytearray(open(path, "rb").read())
    size = struct.unpack_from("<I", raw, 12)[0]
    doc = json.loads(raw[20:20 + size])
    start = 20 + size + 8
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
    for part in ("head", "hair", "body") + tuple(name for name, _ in CLOTHES):
        with bpy.data.libraries.load(os.path.join(PARTS, part + ".blend")) as (there, here):
            here.objects = there.objects
        got[part] = [o for o in here.objects if o and o.type == "MESH"]
        for o in got[part]:
            bpy.context.scene.collection.objects.link(o)
    face = next(o for o in got["head"] if o.data.shape_keys)
    eyes = join([o for o in got["head"] if not o.data.shape_keys], "Eyes")
    body = got["body"][0]
    bpy.context.view_layer.update()
    close_neck(face, body)
    for obj, kind in [(face, "face"), (eyes, "eyes"), (got["hair"][0], "hair"), (body, "body")] + [(got[name][0], kind) for name, kind in CLOTHES]:
        hang(obj, rig, order, kind)
    export(rig, [face, eyes, got["hair"][0], body], "jo", order)
    for name, _ in CLOTHES:
        export(rig, got[name], name, order)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(PARTS, "jo.blend"), compress=False)


main()
