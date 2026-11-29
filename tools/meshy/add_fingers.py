"""Adds finger and thumb bones to a Meshy 24-bone rig (#290, Blender 4.4).

Meshy's auto-rig stops at the hand, so a kid can't close a hand round an oar,
a knife or a ladder rung. This gives each hand 15 bones, named as Godot's
humanoid profile names them (LeftIndexProximal ... LeftLittleDistal and
LeftThumbMetacarpal/Proximal/Distal), so the import's bone map is the identity
for them (tools/meshy/retarget_import.py) and the packs' own finger tracks
(Universal Animation Library) land on them.

    blender -b -P tools/meshy/add_fingers.py -- IN.glb OUT.glb [--twist]

    IN  = assets/third_party/meshy/<name>/rig/rigged_character.glb
    OUT = assets/third_party/meshy/<name>/rig/rigged_character_fingers.glb

The 24 original bones, the mesh, its UVs and its texture come through
unchanged: check with tools/meshy/compare_glb.py IN OUT.

How it works:
- Fingers are found from the mesh itself. The hand's vertices are swept from
  the fingertips back towards the wrist, and each branch that stays separate
  for over 1.5 cm is a digit (so nails and knuckles are ignored). The thumb is
  the digit whose web is nearest the wrist; the fingers are ordered outwards
  from it. A model without five digits per hand (a heron, a crab) stops with an
  error instead of guessing.
- Bones sit along each digit's line (knuckle a quarter of a finger back into
  the palm from the web; joints 45/30/25% along). Each is rolled so that a
  turn about its own X closes the hand.
- Weights are geometric, not Blender's bone heat (which tore the middle
  finger on this mesh): each digit's vertices go to its three bones by how far
  along the digit they are, blended over 3 mm at each joint; the palm by the
  knuckles shares into the nearest finger's first bone and the ball of the
  thumb into the thumb's metacarpal. Only the hand bone's own weight is shared
  out. Vertices on the same spot (glTF splits them at UV seams) get the same
  weights, so no cracks open.
- --twist also adds LowerArmTwist/UpperArmTwist bones beside the arm bones.
  Off by default: Godot's humanoid has no twist bones, so they would need a
  CopyTransformModifier3D to follow, and the slim kid arms don't pinch.

After running it, look at the result (move a bone head in Blender if a
knuckle sits wrong), then run retarget_import.py on the new file.
"""
import bpy, bmesh, sys, os, math
from mathutils import Vector, Matrix
from mathutils.kdtree import KDTree

argv = sys.argv[sys.argv.index("--") + 1:]
SRC, DST = argv[0], argv[1]
TWIST = "--twist" in argv

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)  # default bone heuristic: round trip safe
arm = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
mesh = [o for o in bpy.data.objects if o.type == "MESH" and o.parent == arm][0]
AW = arm.matrix_world
AWI = AW.inverted()
ORIGINAL = [b.name for b in arm.data.bones]

FINGER_NAMES = ["Index", "Middle", "Ring", "Little"]


def hand_digits(side):
    """Finds the thumb and fingers of one hand: returns the wrist, the palm's
    normal and, per digit, its axis points (base on the web, tip) and verts."""
    hb = arm.data.bones[side + "Hand"]
    fb = arm.data.bones[side + "ForeArm"]
    wrist = AW @ hb.head_local
    elbow = AW @ fb.head_local
    axis = (wrist - elbow).normalized()
    me = mesh.data
    gi = mesh.vertex_groups[side + "Hand"].index
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.transform(mesh.matrix_world)
    keep = set()
    for v in me.vertices:
        if any(g.group == gi and g.weight > 0.05 for g in v.groups):
            keep.add(v.index)
    bm.verts.ensure_lookup_table()
    for v in list(bm.verts):
        if v.index not in keep:
            bm.verts.remove(v)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-4)
    bm.verts.ensure_lookup_table()
    # the hand's own axis: wrist to the furthest point
    proj = {v: (v.co - wrist).dot(axis) for v in bm.verts}
    order = sorted(bm.verts, key=lambda v: -proj[v])
    parent = {}

    def find(x):
        while parent[x] != x:
            parent[x] = parent[parent[x]]
            x = parent[x]
        return x
    birth = {}
    label = {}      # the branch root a vertex was born into
    merged_into = {}  # short-lived branches folded into a longer one
    deaths = []  # (root, birth, death)
    for v in order:
        parent[v] = v
        birth[v] = proj[v]
        roots = {find(e.other_vert(v)) for e in v.link_edges if e.other_vert(v) in parent}
        roots.discard(v)
        if not roots:
            label[v] = v
            continue
        roots = sorted(roots, key=lambda r: -birth[r])
        keep_root = roots[0]
        label[v] = keep_root
        for r in roots[1:]:
            if birth[r] - proj[v] > 0.015:
                deaths.append((r, birth[r], proj[v]))
            else:
                merged_into[r] = keep_root
            parent[r] = keep_root
        parent[v] = keep_root

    def branch(x):
        while x in merged_into:
            x = merged_into[x]
        return x
    root = find(order[0])
    digits = [(root, birth[root], None)] + deaths
    print(side, "digit branches (birth, death):", [(round(b, 3), d if d is None else round(d, 3)) for _, b, d in digits])
    others = [d for _, _, d in deaths]
    out = []
    for r, b, d in digits:
        web_proj = None
        if d is None:
            # The longest digit never dies. Only its part above every other
            # finger's web is surely its own; its web is put level with its
            # neighbours' (the median).
            d = sorted(others)[len(others) // 2] if others else b - 0.05
            web_proj = d
            clean = max(others) if others else d
            pts = [v.co.copy() for v in bm.verts if branch(label[v]) is r and proj[v] > clean]
        else:
            pts = [v.co.copy() for v in bm.verts if branch(label[v]) is r and proj[v] > d]
        out.append({"tip_proj": b, "base_proj": d, "pts": pts, "web_proj": web_proj,
                    "wrist": wrist, "axis": axis})
        print("   digit tip %.3f base %.3f verts %d" % (b, d, len(pts)))
    bm.free()
    return wrist, axis, out


def finger_axis(pts, axis):
    """The digit's line: from the middle of its lowest third to the middle of
    its top third (along the hand), so stray palm points at the base don't
    tilt it the way a best-fit line would."""
    proj = sorted(pts, key=lambda p: p.dot(axis))
    n = max(3, len(proj) // 3)
    lo = sum(proj[:n], Vector()) / n
    hi = sum(proj[-n:], Vector()) / n
    c = sum(pts, Vector()) / len(pts)
    return c, (hi - lo).normalized()


def pca_axis(pts):
    c = sum(pts, Vector()) / len(pts)
    m = Matrix(((0, 0, 0), (0, 0, 0), (0, 0, 0)))
    for p in pts:
        d = p - c
        for i in range(3):
            for j in range(3):
                m[i][j] += d[i] * d[j]
    # power iteration
    v = Vector((1, 0.3, 0.2))
    for _ in range(50):
        v = (m @ v).normalized()
    return c, v


def layout(side):
    wrist, axis, digits = hand_digits(side)
    if len(digits) < 5:
        raise SystemExit("%s hand: found %d digits, want 5" % (side, len(digits)))
    digits = sorted(digits, key=lambda d: -(d["tip_proj"] - d["base_proj"]))[:5]
    # The thumb: the digit whose base is nearest the wrist.
    digits.sort(key=lambda d: d["base_proj"])
    thumb, fingers = digits[0], digits[1:]
    # Fingers ordered from the thumb's side.
    tc = sum(thumb["pts"], Vector()) / len(thumb["pts"])
    for f in fingers:
        f["c"] = sum(f["pts"], Vector()) / len(f["pts"])
    lateral = None
    fingers.sort(key=lambda f: ((f["c"] - tc) - axis * (f["c"] - tc).dot(axis)).length)
    # palm normal: from the hand's spread (index to little) and the axis, signed
    # so it points the way the thumb sits (the palm side) in front of the line.
    spread = (fingers[-1]["c"] - fingers[0]["c"])
    spread -= axis * spread.dot(axis)
    spread.normalize()
    normal = axis.cross(spread).normalized()
    knuckle_c = sum((f["c"] for f in fingers), Vector()) / 4
    if (tc - knuckle_c).dot(normal) < 0:
        normal = -normal
    # The palm faces where the thumb's tip points across: the thumb is on the
    # palm side, so 'normal' points out of the palm.
    bones = []
    chains = {}
    digit_pts = {}
    hand = side + "Hand"
    for name, f in zip(FINGER_NAMES, fingers):
        pts = f["pts"]
        c, d = finger_axis(pts, axis)
        if d.dot(axis) < 0:
            d = -d
        ts = [(p - c).dot(d) for p in pts]
        tip = c + d * max(ts)
        web = c + d * min(ts)
        if f.get("web_proj") is not None:
            # slide back along the finger's own line to its neighbours' web level
            k = (f["web_proj"] - (c - wrist).dot(axis)) / d.dot(axis)
            web = c + d * k
        vis = (tip - web).length
        knuckle = web - d * vis * 0.28
        total = (tip - knuckle).length
        j1 = knuckle + d * total * 0.45
        j2 = j1 + d * total * 0.30
        # sit the joints a little toward the back of the hand: knuckles bend
        # nearer the back than the palm.
        lift = -normal * 0.0015
        chain = [knuckle + lift, j1 + lift, j2 + lift, tip + lift]
        chains[name] = chain
        digit_pts[name] = pts
        prev = hand
        for i, part in enumerate(("Proximal", "Intermediate", "Distal")):
            bn = side + name + part
            bones.append((bn, prev, chain[i], chain[i + 1]))
            prev = bn
    # Thumb: metacarpal from the base of the palm (a third of the way from the
    # wrist to the thumb's web) to the web, then proximal and distal to the tip.
    pts = thumb["pts"]
    c, d = pca_axis(pts)
    if d.dot(axis) < 0:
        d = -d
    ts = [(p - c).dot(d) for p in pts]
    tip = c + d * max(ts)
    web = c + d * min(ts)
    vis = (tip - web).length
    mcp = web + d * vis * 0.1
    cmc = wrist.lerp(mcp, 0.35) + normal * 0.004
    ip = mcp + (tip - mcp) * 0.55
    chain = [cmc, mcp, ip, tip]
    chains["Thumb"] = chain
    digit_pts["Thumb"] = pts
    prev = hand
    for i, part in enumerate(("Metacarpal", "Proximal", "Distal")):
        bn = side + "Thumb" + part
        bones.append((bn, prev, chain[i], chain[i + 1]))
        prev = bn
    toward_little = spread
    return {"bones": bones, "normal": normal, "wrist": wrist, "axis": axis, "spread": spread,
            "chains": chains, "digit_pts": digit_pts}


# ---------------------------------------------------------------- bones
layouts = {s: layout(s) for s in ("Left", "Right")}
bpy.context.view_layer.objects.active = arm
bpy.ops.object.mode_set(mode="EDIT")
eb = arm.data.edit_bones
rest_before = {b.name: (b.head.copy(), b.tail.copy(), b.roll) for b in eb}
for side, L in layouts.items():
    n_local = (AWI.to_3x3() @ L["normal"]).normalized()
    # the thumb closes across the palm, towards the little finger
    t_local = (AWI.to_3x3() @ (L["normal"] + L["spread"] * 1.2)).normalized()
    for name, parent, h, t in L["bones"]:
        b = eb.new(name)
        b.head = AWI @ h
        b.tail = AWI @ t
        b.parent = eb[parent]
        b.use_connect = False
        # local Z towards the palm's side: closing = a positive turn about X
        b.align_roll(t_local if "Thumb" in name else n_local)
    # twist bones: parallel children of the arm bones, not in the chain
    for seg, twist, lo, hi in ((("ForeArm", "LowerArmTwist", 0.5, 1.0),
                                ("Arm", "UpperArmTwist", 0.0, 0.5)) if TWIST else ()):
        src = eb[side + seg]
        child = eb[side + ("Hand" if seg == "ForeArm" else "ForeArm")]
        a, z = src.head.copy(), child.head.copy()
        b = eb.new(side + twist)
        b.head = a.lerp(z, lo)
        b.tail = a.lerp(z, hi)
        b.roll = 0
        b.align_roll(src.z_axis)
        b.parent = src
        b.use_connect = False
bpy.ops.object.mode_set(mode="OBJECT")

# ---------------------------------------------------------------- weights
me = mesh.data
NEW = [b.name for b in arm.data.bones if b.name not in ORIGINAL]
for n in NEW:
    mesh.vertex_groups.new(name=n)


def seg_param(p, a, b):
    ab = b - a
    t = (p - a).dot(ab) / ab.length_squared
    return t, (p - a.lerp(b, max(0.0, min(1.0, t)))).length


def chain_weights(p, chain, bones, blend=0.003):
    """Shares a point on a digit between its three bones, by how far along
    the digit it is, blended over a few mm at each joint."""
    d = (chain[3] - chain[0]).normalized()
    u = (p - chain[0]).dot(d)
    u1 = (chain[1] - chain[0]).dot(d)
    u2 = (chain[2] - chain[0]).dot(d)
    a = smooth(u1 - blend, u1 + blend, u)   # into bone 1
    b = smooth(u2 - blend, u2 + blend, u)   # into bone 2
    return {bones[0]: 1 - a, bones[1]: a - b, bones[2]: b}


def hand_weights(side):
    """Geometric weights: each vertex on a digit (found by the sweep) goes to
    that digit's bones by how far along it is; the palm by the knuckles
    shares into the nearest finger's first bone; the ball of the thumb into
    the thumb's metacarpal. The hand bone keeps the rest. Coincident
    vertices (glTF splits them at UV seams) get the same weights."""
    L = layouts[side]
    hand = side + "Hand"
    normal, spread = L["normal"], L["spread"]
    gi = mesh.vertex_groups[hand].index
    region = [v.index for v in me.vertices if any(g.group == gi and g.weight > 0 for g in v.groups)]
    kd_pts = []
    for name, pts in L["digit_pts"].items():
        for p in pts:
            kd_pts.append((p, name))
    kd = KDTree(len(kd_pts))
    for i, (p, _) in enumerate(kd_pts):
        kd.insert(p, i)
    kd.balance()
    names = lambda dn: [side + dn + part for part in
                        (("Metacarpal", "Proximal", "Distal") if dn == "Thumb" else ("Proximal", "Intermediate", "Distal"))]
    counts = {}
    for i in region:
        p = mesh.matrix_world @ me.vertices[i].co
        wh = mesh.vertex_groups[hand].weight(i)
        _, j, dist = kd.find(p)
        digit = kd_pts[j][1] if dist < 3e-4 else None
        ws = {}
        if digit is not None:
            ws = chain_weights(p, L["chains"][digit], names(digit))
            counts[digit] = counts.get(digit, 0) + 1
        else:
            # palm: near the knuckles, a share to the nearest finger
            raw = {}
            for f in FINGER_NAMES:
                ch = L["chains"][f]
                d = (ch[3] - ch[0]).normalized()
                u = (p - ch[0]).dot(d)
                r = abs((p - ch[0]).dot(spread))
                w = smooth(-0.012, 0.004, u) * (1 - smooth(0.005, 0.011, r))
                if w > 0:
                    raw[f] = (w, chain_weights(p, ch, names(f)))
            tot = sum(w for w, _ in raw.values())
            for f, (w, cw) in raw.items():
                w = w / max(1.0, tot)
                for b, x in cw.items():
                    ws[b] = ws.get(b, 0) + w * x
            # the ball of the thumb
            ch = L["chains"]["Thumb"]
            t, dist = seg_param(p, ch[0], ch[1])
            w = (1 - smooth(0.008, 0.018, dist)) * smooth(-0.1, 0.5, t)
            w = min(w, 1 - sum(ws.values()))
            if w > 0:
                for b, x in chain_weights(p, ch, names("Thumb")).items():
                    ws[b] = ws.get(b, 0) + w * x
            counts["palm"] = counts.get("palm", 0) + 1
        moved = sum(ws.values())
        mesh.vertex_groups[hand].add([i], wh * max(0.0, 1 - moved), "REPLACE")
        for b, x in ws.items():
            if wh * x > 1e-4:
                mesh.vertex_groups[b].add([i], wh * x, "REPLACE")
    print(side, "hand region verts", len(region), counts)


def twist_weights(side):
    for seg, twist, child, f in (("ForeArm", "LowerArmTwist", "Hand", lambda t: smooth(0.35, 0.85, t)),
                                 ("Arm", "UpperArmTwist", "ForeArm", lambda t: 1 - smooth(0.15, 0.6, t))):
        a = AW @ arm.data.bones[side + seg].head_local
        z = AW @ arm.data.bones[side + child].head_local
        L = (z - a)
        src = mesh.vertex_groups[side + seg]
        dst = mesh.vertex_groups[side + twist]
        for v in me.vertices:
            try:
                w = src.weight(v.index)
            except RuntimeError:
                continue
            t = ((mesh.matrix_world @ v.co) - a).dot(L) / L.length_squared
            share = w * max(0.0, min(1.0, f(t)))
            if share > 1e-4:
                dst.add([v.index], share, "REPLACE")
                src.add([v.index], w - share, "REPLACE")


def smooth(a, b, t):
    x = max(0.0, min(1.0, (t - a) / (b - a)))
    return x * x * (3 - 2 * x)


for s in ("Left", "Right"):
    hand_weights(s)
    if TWIST:
        twist_weights(s)

# the mesh stays parented as it was (hand_weights' parent_set touched only h)
assert mesh.parent == arm

# ---------------------------------------------------------------- checks
bpy.context.view_layer.objects.active = arm
bpy.ops.object.mode_set(mode="EDIT")
moved = [n for n, (h, t, r) in rest_before.items()
         if (arm.data.edit_bones[n].head - h).length > 1e-6 or (arm.data.edit_bones[n].tail - t).length > 1e-6
         or abs(arm.data.edit_bones[n].roll - r) > 1e-6]
bpy.ops.object.mode_set(mode="OBJECT")
print("original bones moved:", moved)
print("bones now", len(arm.data.bones), "new:", NEW)

bpy.ops.export_scene.gltf(filepath=DST, export_format="GLB", use_selection=False,
                          export_animations=True, export_skins=True, export_morph=True,
                          export_yup=True, export_apply=False, export_tangents=True)
print("wrote", DST)
