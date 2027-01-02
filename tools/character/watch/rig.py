"""Rigs one of the Watch: a full humanoid skeleton with jointed fingers, eyes that turn, lids that shut,
a mouth that opens and the seven looks ShapeFace plays, all on the Tripo model's own skin.

    blender -b --factory-startup -P tools/character/watch/rig.py -- NAME SOURCE.blend OUT_FOLDER

SOURCE comes from prepare.py; the places come from people.py. Writes OUT_FOLDER/NAME.glb and an
editable NAME.blend beside it."""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bmesh
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

from export import export
from face import Face
from people import PEOPLE
from rig_tools import above_jaw, only, place, points_of, smooth

WHO, SOURCE, OUT = sys.argv[sys.argv.index("--") + 1:][:3]
S = PEOPLE[WHO]
JOINTS = ("Proximal", "Intermediate", "Distal")
THUMB = ("Metacarpal", "Proximal", "Distal")
TRUNK = ("Hips", "Spine02", "Spine01", "Spine", "neck", "Head")


# ---------------------------------------------------------------- where the bones go
def deep(tree, x, z, near=None):
    """The middle of the flesh at (x, z), looking from the front. With [near], the stretch nearest it."""
    hits = []
    y = -1.0
    while len(hits) < 12:
        hit = tree.ray_cast(Vector((x, y, z)), Vector((0, 1, 0)), 3)
        if hit[0] is None:
            break
        hits.append(hit[0].y)
        y = hit[0].y + 1e-4
    pairs = [(a + b) / 2 for a, b in zip(hits[::2], hits[1::2])]
    assert pairs, "nothing at %.3f, %.3f" % (x, z)
    return min(pairs, key=lambda v: abs(v - near)) if near is not None else pairs[0]


def landmarks(obj):
    """Both arms' joints in the pose the model came in. The hands aren't mirror images, so each side is its own."""
    tree = BVHTree.FromObject(obj, bpy.context.evaluated_depsgraph_get())
    p = points_of(obj)
    at = {}
    for side, s in (("Left", 1), ("Right", -1)):
        own = S.get(side.lower(), {})
        wrist = own.get("wrist", S["wrist"])
        elbow = np.array(own.get("elbow", S["elbow"]), float)
        elbow[0] *= s
        w = np.array([wrist[0] * s, 0, wrist[2]])
        w[1] = deep(tree, w[0], w[2])
        fingers = {}
        for finger, line in own.get("fingers", S["fingers"]).items():
            rows = []
            for k, (x, z) in enumerate(line):
                if k == 3:
                    # Just inside the tip, which a ray can slip past.
                    x, z = np.array(line[2]) + (np.array(line[3]) - np.array(line[2])) * 0.7
                y = deep(tree, x * s, z)
                rows.append(np.array([x * s, y, z]))
            rows[3] = rows[2] + (rows[3] - rows[2]) / 0.7
            fingers[finger] = rows
        at[side] = dict(elbow=elbow, wrist=w, fingers=fingers)
    return at


def turn(points, origin, axis, angle):
    axis = axis / np.linalg.norm(axis)
    v = points - origin
    c, s = np.cos(angle)[:, None], np.sin(angle)[:, None]
    return origin + v * c + np.cross(axis, v) * s + axis * (v @ axis)[:, None] * (1 - c)


def face_palms_in(obj, at):
    """The model holds its palms to the front. Every other body here rests with them to its sides, as an arm
    hangs, and a clip's turn of the forearm starts from there, so the skin is turned along the forearm now,
    smoothly, where a linear skin would pinch."""
    p = points_of(obj)
    for side, s in (("Left", 1), ("Right", -1)):
        a = at[side]
        axis = a["wrist"] - a["elbow"]
        long = np.linalg.norm(axis)
        axis /= long
        f = a["fingers"]
        across = f["Index"][0] - f["Little"][0]
        along = (f["Middle"][0] + f["Ring"][0]) / 2 - a["wrist"]
        palm = np.cross(along, across) * s
        # Palm wanted: what becomes straight down when the arm is lifted out to the side.
        want = np.cross([0, 1, 0], axis) * s
        flat = lambda v: v - axis * (v @ axis)
        palm, want = flat(palm), flat(want)
        palm, want = palm / np.linalg.norm(palm), want / np.linalg.norm(want)
        angle = math.atan2(np.cross(palm, want) @ axis, palm @ want)
        print("TURN", side, "%.0f degrees" % math.degrees(angle))
        t = ((p - a["elbow"]) @ axis) / long
        off = np.linalg.norm(p - a["elbow"] - axis * (t * long)[:, None], axis=1)
        mine = (p[:, 0] * s > abs(a["elbow"][0]) - 0.06) & (off < 0.20)
        share = smooth(S.get("turn_from", 0.18), 0.98, t) * mine
        p = np.where((share > 0)[:, None], turn(p, a["elbow"], axis, angle * share), p)
        for rows in f.values():
            for k in range(4):
                rows[k] = turn(rows[k][None], a["elbow"], axis, np.array([angle]))[0]
    place(obj, p)


def skeleton(at):
    bones = []
    line = [(0, *S["trunk"][n]) for n in TRUNK + ("crown",)]
    for k, name in enumerate(TRUNK):
        bones.append((name, TRUNK[k - 1] if k else None, line[k], line[k + 1]))
    for side, s in (("Left", 1), ("Right", -1)):
        m = lambda q: (q[0] * s, q[1], q[2])
        a = at[side]
        palm = a["wrist"] + (np.mean([a["fingers"][n][0] for n in ("Index", "Middle", "Ring", "Little")], axis=0) - a["wrist"]) * 0.9
        bones += [(side + "Shoulder", "Spine", m(S["shoulder"][0]), m(S["shoulder"][1])),
                  (side + "Arm", side + "Shoulder", m(S["shoulder"][1]), tuple(a["elbow"])),
                  (side + "ForeArm", side + "Arm", tuple(a["elbow"]), tuple(a["wrist"])),
                  (side + "Hand", side + "ForeArm", tuple(a["wrist"]), tuple(palm)),
                  (side + "UpLeg", "Hips", m(S["hip"]), m(S["knee"])), (side + "Leg", side + "UpLeg", m(S["knee"]), m(S["ankle"])),
                  (side + "Foot", side + "Leg", m(S["ankle"]), m(S["ball"])), (side + "ToeBase", side + "Foot", m(S["ball"]), m(S["toe"]))]
    for side in ("Left", "Right"):
        for finger, rows in at[side]["fingers"].items():
            before = side + "Hand"
            for k, part in enumerate(THUMB if finger == "Thumb" else JOINTS):
                bones.append((side + finger + part, before, tuple(rows[k]), tuple(rows[k + 1])))
                before = side + finger + part
        eye = FACE.centre[side]
        bones.append((side + "Eye", "Head", tuple(eye), tuple(eye + np.array([0, -0.03, 0]))))
    if S.get("coat"):
        # A long coat's skirt, the part that goes with the thighs and the part that goes with the shins: still, but
        # for lying down, when the clip lays it on the legs (watch_bunk.py). Last, so the trunk stays first.
        for side, s in (("Left", 1), ("Right", -1)):
            for name, on in (("Skirt", "UpLeg"), ("SkirtLow", "Leg")):
                bones.append((side + name, side + on, (S["hip"][0] * s, -0.100, 0.860), (S["hip"][0] * s, -0.200, 0.300)))
    data = bpy.data.armatures.new("Armature")
    rig = bpy.data.objects.new("Armature", data)
    bpy.context.scene.collection.objects.link(rig)
    only(rig)
    bpy.ops.object.mode_set(mode="EDIT")
    for name, parent, head, tail in bones:
        b = data.edit_bones.new(name)
        b.head, b.tail = head, tail
        if parent:
            b.parent = data.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    return rig, [b[0] for b in bones]


# ---------------------------------------------------------------- fewer triangles
def thin(obj, at):
    """Takes each part down to its budget: body, back of the head, hands and face."""
    def fists(p):
        mine = np.zeros(len(p), bool)
        for a in at.values():
            mine |= ((p - a["wrist"]) @ (a["wrist"] - a["elbow"]) > 0) & (np.linalg.norm(p - a["wrist"], axis=1) < 0.26)
        return mine

    def skull(p):
        return above_jaw(S, p) > -0.02
    budget = S["tris"]
    for name, where in (("body", lambda p: ~fists(p) & ~skull(p)), ("hands", fists), ("back", lambda p: skull(p) & ~FACE.near(p)),
                        ("face", lambda p: skull(p) & FACE.near(p))):
        mask = where(points_of(obj))
        f = np.empty(len(obj.data.polygons) * 3, np.int32)
        obj.data.polygons.foreach_get("vertices", f)
        inside = mask[f.reshape(-1, 3)].all(axis=1)
        count = int(inside.sum())
        if count > budget[name]:
            only(obj)
            bpy.ops.object.mode_set(mode="EDIT")
            bpy.ops.mesh.select_mode(type="FACE")
            bpy.ops.mesh.select_all(action="DESELECT")
            bpy.ops.object.mode_set(mode="OBJECT")
            obj.data.polygons.foreach_set("select", inside)
            bpy.ops.object.mode_set(mode="EDIT")
            bpy.ops.mesh.decimate(ratio=budget[name] / count)
            bpy.ops.mesh.quads_convert_to_tris()
            bpy.ops.object.mode_set(mode="OBJECT")
        print("THIN", name, count, "of", budget[name], "now", len(obj.data.polygons))


# ---------------------------------------------------------------- weights
def along(p, a, b):
    ab = np.asarray(b) - np.asarray(a)
    return ((p - a) @ ab) / (ab @ ab)


def legs_in(p):
    """Which points are each leg's and not the long coat's round it."""
    c = S["coat"]
    hip, knee, ankle = (np.array(S[k], float) for k in ("hip", "knee", "ankle"))
    for s in (1, -1):
        near = np.minimum(away(p, hip * (s, 1, 1), knee * (s, 1, 1)), away(p, knee * (s, 1, 1), ankle * (s, 1, 1)))
        yield ((near < c["leg"]) & (p[:, 2] < c["free"]) | (p[:, 2] < c["foot"])) & (p[:, 0] * s > 0)


def stand_in(obj):
    """A plain closed copy of the body, ten times the size: bone heat can't settle on the real one."""
    copy = obj.copy()
    copy.data = obj.data.copy()
    copy.name = "Proxy"
    bpy.context.scene.collection.objects.link(copy)
    only(copy)
    mod = copy.modifiers.new("Remesh", "REMESH")
    mod.mode = "VOXEL"
    mod.voxel_size = S.get("voxel", 0.009)
    bpy.ops.object.modifier_apply(modifier=mod.name)
    if "coat" in S:
        # Without the coat's skirt, which bone heat can't see through to the legs.
        q = points_of(copy)
        lost = (q[:, 2] < S["coat"]["free"] + 0.02) & ~np.any([m for m in legs_in(q)], axis=0)
        bm = bmesh.new()
        bm.from_mesh(copy.data)
        bm.verts.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[bm.verts[i] for i in np.nonzero(lost)[0]], context="VERTS")
        seen, parts = set(), []
        for v in bm.verts:
            if v in seen:
                continue
            part, todo = [], [v]
            seen.add(v)
            while todo:
                u = todo.pop()
                part.append(u)
                for e in u.link_edges:
                    o = e.other_vert(u)
                    if o not in seen:
                        seen.add(o)
                        todo.append(o)
            parts.append(part)
        for part in parts:
            if len(part) < 400:
                bmesh.ops.delete(bm, geom=part, context="VERTS")
        bm.to_mesh(copy.data)
        bm.free()
        print("PROXY parts", [len(x) for x in parts if len(x) >= 400])
    place(copy, points_of(copy) * 10)
    print("PROXY", len(copy.data.vertices))
    return copy


def heat(proxy, rig, order, p):
    """Blender's bone heat, worked out on the plain copy and read off it at each point."""
    big = rig.copy()
    big.data = rig.data.copy()
    bpy.context.scene.collection.objects.link(big)
    only(big)
    bpy.ops.object.mode_set(mode="EDIT")
    for b in big.data.edit_bones:
        b.head, b.tail = b.head * 10, b.tail * 10
    for b in list(big.data.edit_bones):
        if b.name.endswith("Eye") or any(f in b.name for f in ("Index", "Middle", "Ring", "Little", "Thumb")):
            big.data.edit_bones.remove(b)
    bpy.ops.object.mode_set(mode="OBJECT")
    bpy.ops.object.select_all(action="DESELECT")
    proxy.select_set(True)
    big.select_set(True)
    bpy.context.view_layer.objects.active = big
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    col = {n: k for k, n in enumerate(order)}
    w = np.zeros((len(proxy.data.vertices), len(order)))
    names = {g.index: g.name for g in proxy.vertex_groups}
    for v in proxy.data.vertices:
        for g in v.groups:
            w[v.index, col[names[g.group]]] = g.weight
    print("HEAT left", int((w.sum(1) < 1e-4).sum()), "of the copy's points without a bone")
    w = spread(proxy, w, w.sum(1) < 1e-4)
    q = points_of(proxy) / 10
    from mathutils.kdtree import KDTree
    tree = KDTree(len(q))
    for i, v in enumerate(q):
        tree.insert(v, i)
    tree.balance()
    out = np.zeros((len(p), len(order)))
    for i, v in enumerate(p):
        for _, k, d in tree.find_n(v, 4):
            out[i] += w[k] / (d + 1e-4)
    for o in (proxy, big):
        bpy.data.objects.remove(o)
    return out / out.sum(1, keepdims=True)


def weigh(obj, rig, order, at, proxy):
    """Blender's bone heat for the cloth and limbs, then hands, head and hem by hand."""
    p = points_of(obj)
    col = {n: k for k, n in enumerate(order)}
    cloth = [b for b in rig.data.bones if "Skirt" in b.name]
    for b in cloth:
        b.use_deform = False
    w = heat(proxy, rig, order, p)
    for b in cloth:
        b.use_deform = True
    # The head is one stiff piece above the jaw line; only the neck bends beneath it.
    up = above_jaw(S, p)
    radius = np.hypot(p[:, 0], p[:, 1] - S["trunk"]["neck"][0])
    slim = smooth(S["neck_radius"][1], S["neck_radius"][0], radius)
    head = np.where(p[:, 2] > S["trunk"]["neck"][1] - 0.03, smooth(-0.014, 0.010, up), 0)
    head = np.maximum(head, (up > 0.004) * 1.0)
    low = S["trunk"]["neck"][1]
    neck = smooth(low - 0.02, low + 0.035, p[:, 2]) * (0.35 + 0.65 * slim) * (radius < 0.16)
    chest = np.clip(1 - head - neck * (1 - head), 0, 1)
    zone = (p[:, 2] > low - 0.02) & (radius < 0.17)
    limb = w[:, [col[s + "Shoulder"] for s in ("Left", "Right")] + [col[s + "Arm"] for s in ("Left", "Right")]].sum(1)
    for i in np.nonzero(zone | (head > 0))[0]:
        rest = w[i].copy()
        rest[col["neck"]] = rest[col["Head"]] = 0
        rest = rest / rest.sum() if rest.sum() > 1e-4 else np.eye(len(order))[col["Spine"]]
        w[i] = rest * chest[i]
        w[i, col["Head"]] += head[i]
        w[i, col["neck"]] += neck[i] * (1 - head[i])
    armpits(p, w, col, at)
    for side, s in (("Left", 1), ("Right", -1)):
        hands(p, w, col, side, s, at[side])
    hem(p, w, col)
    coat(p, w, col)
    for side in ("Left", "Right"):
        w[:, col[side + "Eye"]] = 0
    w = polish(obj, w, S.get("polish", 2), (head > 0.5))
    return w


def spread(obj, w, empty):
    e = np.empty(len(obj.data.edges) * 2, np.int32)
    obj.data.edges.foreach_get("vertices", e)
    e = e.reshape(-1, 2)
    while empty.any():
        add = np.zeros_like(w)
        np.add.at(add, e[:, 0], w[e[:, 1]])
        np.add.at(add, e[:, 1], w[e[:, 0]])
        got = empty & (add.sum(1) > 1e-4)
        if not got.any():
            w[empty, 0] = 1
            break
        w[got] = add[got] / add[got].sum(1, keepdims=True)
        empty &= ~got
    return w


def polish(obj, w, times, keep):
    """Evens the weights with their neighbours, so cloth folds and doesn't crease."""
    e = np.empty(len(obj.data.edges) * 2, np.int32)
    obj.data.edges.foreach_get("vertices", e)
    e = e.reshape(-1, 2)
    n = np.zeros(len(w))
    np.add.at(n, e[:, 0], 1)
    np.add.at(n, e[:, 1], 1)
    for _ in range(times):
        add = np.zeros_like(w)
        np.add.at(add, e[:, 0], w[e[:, 1]])
        np.add.at(add, e[:, 1], w[e[:, 0]])
        new = 0.5 * w + 0.5 * add / np.maximum(n, 1)[:, None]
        w = np.where(keep[:, None], w, new)
    return w / w.sum(1, keepdims=True)


def away(p, a, b):
    """How far each point is from the line between two joints."""
    t = np.clip(along(p, a, b), 0, 1)
    return np.linalg.norm(p - a - t[:, None] * (np.asarray(b) - a), axis=1)


def armpits(p, w, col, at):
    """A lifted arm takes its sleeve and not the side of the waistcoat."""
    reach = S.get("sleeve", (0.155, 0.095))
    for side, s in (("Left", 1), ("Right", -1)):
        top = np.array(S["shoulder"][1]) * (s, 1, 1)
        keep = smooth(*reach, away(p, top, at[side]["elbow"]))
        arm = w[:, col[side + "Arm"]]
        lost = arm * (1 - keep)
        w[:, col[side + "Arm"]] = arm * keep
        z = p[:, 2]
        high = smooth(S["trunk"]["Spine"][1] - 0.05, S["trunk"]["Spine"][1] + 0.05, z)
        w[:, col["Spine"]] += lost * high
        w[:, col["Spine01"]] += lost * (1 - high)


def hands(p, w, col, side, s, a):
    """Each finger's skin to its own bones, by how far along the finger it lies."""
    wrist = a["wrist"]
    axis = wrist - a["elbow"]
    axis /= np.linalg.norm(axis)
    past = (p - wrist) @ axis
    near = (np.linalg.norm(p - wrist, axis=1) < 0.26) & (p[:, 0] * s > 0.2)
    bones = [(a["elbow"], wrist)] + [(rows[i], rows[i + 1]) for rows in a["fingers"].values() for i in range(3)]
    bones += [(wrist, rows[0]) for rows in a["fingers"].values()]
    # Trouser legs hang close by, and aren't the hand's.
    near &= np.min([away(p, *b) for b in bones], axis=0) < 0.06
    hand = smooth(-0.022, 0.022, past) * near
    go = np.nonzero(hand > 0)[0]
    q = p[go]
    names = list(a["fingers"])
    best = np.full((len(go), 5), 9.0)
    far = np.zeros((len(go), 5))
    runs = []
    for k, name in enumerate(names):
        rows = np.array(a["fingers"][name])
        step = np.linalg.norm(np.diff(rows, axis=0), axis=1)
        run = np.r_[0, np.cumsum(step)]
        runs.append(run)
        for i in range(3):
            ab = rows[i + 1] - rows[i]
            t = (q - rows[i]) @ ab / (ab @ ab)
            held = np.clip(t, 0, 1)
            d = np.linalg.norm(q - rows[i] - held[:, None] * ab, axis=1)
            hit = d < best[:, k]
            best[:, k] = np.where(hit, d, best[:, k])
            beyond = np.where(t < 0, t if i == 0 else 0, held) if i == 0 else held
            far[:, k] = np.where(hit, run[i] + beyond * step[i], far[:, k])
    # Neighbouring fingers share nothing past the web; the palm blends.
    order = np.argsort(best, axis=1)
    first, second = order[:, 0], order[:, 1]
    gap = best[np.arange(len(go)), second] - best[np.arange(len(go)), first]
    new = np.zeros((len(go), w.shape[1]))
    for k, name in enumerate(names):
        thumb = name == "Thumb"
        run = runs[k]
        share = (first == k) * (0.5 + 0.5 * smooth(0, 0.006, gap)) + (second == k) * (0.5 - 0.5 * smooth(0, 0.006, gap))
        past_web = smooth(run[1] * 0.45, run[1] * 0.75, far[:, k])
        share = np.where((first == k), np.maximum(share, past_web), share * (1 - smooth(run[1] * 0.45, run[1] * 0.75, far[np.arange(len(go)), first])))
        soft = 0.006
        root = smooth(-0.014, 0.014, far[:, k]) if not thumb else smooth(-0.006, 0.034, far[:, k]) * smooth(0.040, 0.022, best[:, k])
        s1 = smooth(run[1] - soft, run[1] + soft, far[:, k])
        s2 = smooth(run[2] - soft, run[2] + soft, far[:, k])
        parts = THUMB if thumb else JOINTS
        new[:, col[side + name + parts[0]]] += share * root * (1 - s1)
        new[:, col[side + name + parts[1]]] += share * s1 * (1 - s2)
        new[:, col[side + name + parts[2]]] += share * s1 * s2
    total = new.sum(1, keepdims=True)
    new = np.where(total > 1, new / np.maximum(total, 1e-6), new)
    new[:, col[side + "Hand"]] += 1 - new.sum(1)
    arm = np.zeros(w.shape[1])
    arm[col[side + "ForeArm"]] = 1
    h = hand[go][:, None]
    w[go] = arm * (1 - h) + new * h
    # Nothing of a finger's above the wrist.
    loose = near & (hand <= 0)
    fingers = [c for n, c in col.items() if n.startswith(side) and any(n.startswith(side + f) for f in names + ["Hand"])]
    back = w[np.ix_(loose, fingers)].sum(1)
    w[np.ix_(loose, fingers)] = 0
    w[loose, col[side + "ForeArm"]] += back


def hem(p, w, col):
    """A waistcoat's or a coat's skirt swings with the thighs but is never torn between them."""
    for top, foot, half in S.get("hems", ()):
        on = (p[:, 2] < top) & (p[:, 2] > foot) & (np.abs(p[:, 0]) < half)
        leg = w[:, col["LeftUpLeg"]] + w[:, col["RightUpLeg"]]
        left = smooth(-0.07, 0.07, p[:, 0])
        w[on, col["LeftUpLeg"]] = (leg * left)[on]
        w[on, col["RightUpLeg"]] = (leg * (1 - left))[on]


def coat(p, w, col):
    """A long coat's skirt goes with both thighs, the more with the nearer, and a little with the shins; the
    legs inside it are weighed on their own, or the cloth beside them would drag them about."""
    c = S.get("coat")
    if not c:
        return
    knee = S["knee"]
    z = p[:, 2]
    low = (z < c["top"]) & (z > c["foot"]) & (np.abs(p[:, 0]) < 0.36)
    legs = np.zeros(len(p), bool)
    for side, near in zip(("Left", "Right"), legs_in(p)):
        on = low & near
        legs |= on
        bend = smooth(knee[2] + 0.055, knee[2] - 0.055, z)[on]
        w[on] = 0
        w[on, col[side + "UpLeg"]] = 1 - bend
        w[on, col[side + "Leg"]] = bend
    skirt = low & ~legs & (z > c["foot"])
    swing = smooth(c["top"], c["free"], z)
    left = smooth(-0.17, 0.17, p[:, 0])
    shin = smooth(knee[2] + 0.18, c["foot"], z) * c["shin"]
    new = np.zeros_like(w)
    new[:, col["Hips"]] = 1 - swing
    for side, share in (("Left", left), ("Right", 1 - left)):
        new[:, col[side + "Skirt"]] = swing * share * (1 - shin)
        new[:, col[side + "SkirtLow"]] = swing * share * shin
    w[skirt] = new[skirt]


def hang(obj, rig, order, w):
    weakest = np.sort(w, axis=1)[:, -4][:, None]
    w = np.where(w >= np.maximum(weakest, 0.004), w, 0)
    w = w / w.sum(1, keepdims=True)
    obj.vertex_groups.clear()
    for k, name in enumerate(order):
        group = obj.vertex_groups.new(name=name)
        for v in np.nonzero(w[:, k])[0]:
            group.add([int(v)], float(w[v, k]), "REPLACE")
    for mod in list(obj.modifiers):
        obj.modifiers.remove(mod)
    obj.parent = rig
    obj.modifiers.new("Armature", "ARMATURE").object = rig


def stage(name):
    """Keeps a copy of a half-done step to look at, when STAGES names a folder."""
    if os.environ.get("STAGES"):
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(os.environ["STAGES"], name + ".blend"), copy=True)


def main():
    global FACE
    bpy.ops.wm.open_mainfile(filepath=SOURCE)
    body = bpy.data.objects["Source"]
    body.name = body.data.name = "Body"
    FACE = Face(S)
    at = landmarks(body)
    face_palms_in(body, at)
    proxy = stand_in(body)
    thin(body, at)
    stage("thin")
    FACE.cut(body, stage)
    rig, order = skeleton(at)
    w = weigh(body, rig, order, at, proxy)
    only(body)
    bpy.ops.object.shade_smooth()
    eyes = FACE.eyeballs()
    table = np.zeros((len(eyes.data.vertices), len(order)))
    for v in eyes.data.vertices:
        table[v.index, order.index("LeftEye" if v.co.x > 0 else "RightEye")] = 1
    hang(body, rig, order, w)
    hang(eyes, rig, order, table)
    head = FACE.shapes(body)
    print("TRIS", {o.name: len(o.data.polygons) for o in (body, head, eyes)})
    os.makedirs(OUT, exist_ok=True)
    export(rig, [body, head, eyes], os.path.join(OUT, S["name"] + ".glb"), order)
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, S["name"] + ".blend"), compress=True)


main()
