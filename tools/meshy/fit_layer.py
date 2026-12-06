"""Fits a Meshy clothing piece onto a rigged Meshy character as a layer (#168).

A piece (a shirt, trousers, boots) is made in Meshy on its own, so it comes
out about a metre across, centred on nothing, with no bones. This puts it on
the character's body:

1. scales it to its slot's band of the body (the shirt from the belt to the
   collar, trousers from the belt to inside the boots, boots from the floor
   to mid-calf) and centres it there; each boot goes onto its own foot;
2. pushes any part that sinks into the body back outside it, by a hair,
   and smooths the cloth where that crumpled it (#278);
3. copies the body's skin weights onto it, so each bit follows the body
   part under it, and blends them so it doesn't tear where body parts meet;
4. drops its lining (the inner skin of a garment made as a thick shell),
   unless --keep-lining comes after SLOT; the stylised shader draws the
   cloth's back faces as its inside instead (#278);
5. binds it to the character's armature and saves the piece and the
   armature (not the body) as a glTF.

A piece whose sleeves stick out further than the character's arms (Meshy
draws the arms in a steep A-pose; clothes on their own come out with arms
wider) is bound with the arms raised to meet the sleeves: that pose becomes
the piece's own rest pose. Godot keeps a rest pose per skinned mesh, so it
still follows the same skeleton's animations.

Run with Blender 4.4 from Git Bash:

    "C:/Program Files/Blender Foundation/Blender 4.4/blender.exe" -b \\
        -P tools/meshy/fit_layer.py -- BODY.glb PIECE.glb OUT.glb SLOT

SLOT is top, shirt, legs, feet, coat or boots (see SLOTS). A coat is a top that
reaches the thighs and sits outside the trousers; boots are feet that reach
below the knee, slimmed to the leg. Heights are in metres for a 1.6 m
character, measured off the outfit's concept picture; they scale with the
body's height.
"""

import math
import sys

import bpy
from mathutils import Vector

# Each slot: the band of the body it covers (bottom and top, metres on a
# 1.6 m body), how far in from the middle counts as the trunk (to measure
# the body without the arms), and how far to raise the arms (degrees).
SLOTS = {
    # "hem" straightens a ragged bottom edge: every point within that many
    # metres of the bottom is brought up level with it.
    "top": {"band": (0.91, 1.34), "trunk": 0.16, "raise": 0.0, "hem": 0.035},
    # A loose shirt worn tucked in (the kids' linen shirt, #278): it reaches
    # down past the belt, into the trousers, and up to a stand collar.
    "shirt": {"band": (0.8, 1.38), "trunk": 0.16, "raise": 0.0, "hem": 0.035},
    "legs": {"band": (0.33, 0.97), "trunk": 0.3, "raise": 0.0},
    "feet": {"band": (0.0, 0.385), "trunk": 0.3, "raise": 0.0},
    # "raise" below zero lowers the arms. "trim_top" cuts that share off the
    # top of the piece first (a coat's peg). "gap" holds it further off the
    # body than GAP, to clear the clothes under it.
    "coat": {"band": (0.72, 1.41), "trunk": 0.16, "raise": 0.0, "gap": 0.03},
    # A coat made hanging from a peg, sleeves straight down: the peg is cut
    # off and the arms lowered into the sleeves. It fits poorly (the sleeves
    # are fused to the coat's body); make coats on the body, as "coat".
    "hung_coat": {"band": (0.7, 1.4), "trunk": 0.16, "raise": -38.0, "trim_top": 0.1, "gap": 0.03},
    # "slim" narrows each boot about its own middle after it's sized by
    # height, so a chunky pair hugs a thin leg.
    "boots": {"band": (0.0, 0.41), "trunk": 0.3, "raise": 0.0, "pair": True, "slim": 0.74},
}
## The gap left between body and cloth, in metres: wider than the body's
## outline (at most 8 mm), or the outline shows through the cloth.
GAP = 0.012
BODY_HEIGHT = 1.6
## How far a face must point back towards its bone (the cosine) to count as
## lining. Faces side-on to it, like a hem's edge, stay.
LINING_FACING = 0.3
## Pass this after SLOT to keep a piece's lining.
KEEP_LINING = "--keep-lining"
## Smoothing where the push crumpled the cloth: how many rounds of smoothing
## and pushing out again, and how many points round the pushed ones are
## smoothed too.
RELAX_ROUNDS = 3
RELAX_REACH = 2
## How many times the skin weights are blended with their neighbours' (a
## slot's "blend" overrides it).
WEIGHT_BLEND = 4

args = sys.argv[sys.argv.index("--") + 1:]
body_path, piece_path, out_path, slot = args[0], args[1], args[2], args[3]
settings = SLOTS[slot]

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=body_path)
armature = next(ob for ob in bpy.context.scene.objects if ob.type == "ARMATURE")
body = max((ob for ob in bpy.context.scene.objects if ob.type == "MESH"),
           key=lambda ob: len(ob.vertex_groups))
extras = [ob for ob in bpy.context.scene.objects if ob.type == "MESH" and ob != body]


def world_points(ob):
    return [ob.matrix_world @ v.co for v in ob.data.vertices]


def select_only(ob):
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob


def bone_head(name):
    return armature.matrix_world @ armature.pose.bones[name].head


# Raise (or lower) the arms to meet the sleeves, checking each way turns the
# arm the way that's wanted.
lowering = settings["raise"] < 0.0
if settings["raise"] != 0.0:
    select_only(armature)
    bpy.ops.object.mode_set(mode="POSE")
    for side in ("Left", "Right"):
        bone = armature.pose.bones[side + "Arm"]
        bone.rotation_mode = "XYZ"
        # Try turning about each of the bone's cross axes, both ways, and
        # keep whichever lifts the elbow highest: that's raising it sideways.
        best = None
        for axis in (0, 2):
            for sign in (1.0, -1.0):
                bone.rotation_euler = (0.0, 0.0, 0.0)
                bone.rotation_euler[axis] = sign * math.radians(abs(settings["raise"]))
                bpy.context.view_layer.update()
                lift = bone_head(side + "ForeArm").z
                if lowering:
                    lift = -lift
                if best is None or lift > best[0]:
                    best = (lift, axis, sign)
        bone.rotation_euler = (0.0, 0.0, 0.0)
        bone.rotation_euler[best[1]] = best[2] * math.radians(abs(settings["raise"]))
        bpy.context.view_layer.update()
    bpy.ops.object.mode_set(mode="OBJECT")

# The body as it now stands, as a plain mesh in world space.
depsgraph = bpy.context.evaluated_depsgraph_get()
posed_mesh = bpy.data.meshes.new_from_object(body.evaluated_get(depsgraph))
posed = bpy.data.objects.new("PosedBody", posed_mesh)
bpy.context.scene.collection.objects.link(posed)
posed.matrix_world = body.matrix_world.copy()
select_only(posed)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
for group in body.vertex_groups:
    if group.name not in posed.vertex_groups:
        posed.vertex_groups.new(name=group.name)

body_top = max(p.z for p in world_points(posed))
# A body with other proportions (a child's big head) gives the height its
# trunk and legs would have on the body the bands were measured on.
if "--body-height" in sys.argv:
    body_top = float(sys.argv[sys.argv.index("--body-height") + 1])
scale_to_body = body_top / BODY_HEIGHT
low, high = (h * scale_to_body for h in settings["band"])

# Merged where Meshy split its points along seams, so smoothing the cloth
# (relax_pushed) can't open the seams up.
bpy.ops.import_scene.gltf(filepath=piece_path, merge_vertices=True)
piece = next(ob for ob in bpy.context.selected_objects if ob.type == "MESH")
piece.name = "Outfit_" + slot
piece.parent = None
select_only(piece)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
if settings.get("trim_top", 0.0) > 0.0:
    import bmesh
    heights = [v.co.z for v in piece.data.vertices]
    cut = max(heights) - (max(heights) - min(heights)) * settings["trim_top"]
    trimmed = bmesh.new()
    trimmed.from_mesh(piece.data)
    bmesh.ops.delete(trimmed, geom=[v for v in trimmed.verts if v.co.z > cut], context="VERTS")
    trimmed.to_mesh(piece.data)
    trimmed.free()


def bounds(points):
    lo = Vector((min(p.x for p in points), min(p.y for p in points), min(p.z for p in points)))
    hi = Vector((max(p.x for p in points), max(p.y for p in points), max(p.z for p in points)))
    return lo, hi


def region(points, z_low, z_high, x_test):
    return [p for p in points if z_low <= p.z <= z_high and x_test(p.x)]


def fit(ob, target_points, height):
    """Scales [ob] evenly to [height], deepens it to the body's depth if it's
    thinner, and centres it on [target_points] with its bottom at [low]."""
    lo, hi = bounds(world_points(ob))
    size = hi - lo
    factor = height / size.z
    t_lo, t_hi = bounds(target_points)
    depth = max(1.0, (t_hi.y - t_lo.y) * 1.08 / (size.y * factor))
    for v in ob.data.vertices:
        p = ob.matrix_world @ v.co
        centred = p - Vector(((lo.x + hi.x) / 2.0, (lo.y + hi.y) / 2.0, lo.z))
        v.co = Vector((centred.x * factor, centred.y * factor * depth, centred.z * factor))
    ob.matrix_world.identity()
    centre = (t_lo + t_hi) / 2.0
    ob.location = Vector((centre.x, centre.y, low))
    select_only(ob)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)


def widen_to_body(ob, target_points, z_mid):
    """Scales [ob] across (x and y, about its middle) so its cross-section
    halfway up its band is at least a little wider and deeper than the
    body's there: the cloth then sits outside the body from the start."""
    near = 0.04
    cloth = [p for p in world_points(ob) if abs(p.z - z_mid) < near]
    flesh = [p for p in target_points if abs(p.z - z_mid) < near]
    if not cloth or not flesh:
        return
    c_lo, c_hi = bounds(cloth)
    f_lo, f_hi = bounds(flesh)
    grow_x = max(1.0, (f_hi.x - f_lo.x) * 1.05 / (c_hi.x - c_lo.x))
    grow_y = max(1.0, (f_hi.y - f_lo.y) * 1.08 / (c_hi.y - c_lo.y))
    middle = (c_lo + c_hi) / 2.0
    for v in ob.data.vertices:
        p = v.co
        v.co = Vector((middle.x + (p.x - middle.x) * grow_x, middle.y + (p.y - middle.y) * grow_y, p.z))


def faces_as_fitted(ob):
    """Each face's middle and facing (from which way its corners wind), as
    the piece is now: before it's pushed out of the body, which crumples
    the lining and turns some of its faces outwards."""
    return [(ob.matrix_world @ f.center, (ob.matrix_world.to_3x3() @ f.normal).normalized())
            for f in ob.data.polygons]


def drop_lining(ob, fitted):
    """Deletes the lining of a garment made as a thick shell: the faces that
    face in, towards the body (#278). Pushed out of the body by the fit, the
    lining crumples through the cloth and shows its pale paint in patches;
    without it, the cloth's own back faces are seen from inside, and the
    stylised shader draws them as a dark, shaded version of the cloth (its
    "cloth" setting). [fitted] is each face's middle and facing from before
    the push (faces_as_fitted).

    A face is lining if it faces back towards the line of the bone it
    follows most (by its corners' weights), and also, if it's outside the
    body, towards the nearest bit of body (an outside face has the lining
    between it and the body), or if it's sunk into the body, towards the
    nearest bone's line. Each test alone is fooled somewhere: at the crotch
    a thigh's inside follows the other thigh, and under the arms the side of
    the chest faces the arm. "Faces" is by more than LINING_FACING, as a
    cosine."""
    import bmesh
    from mathutils.bvhtree import BVHTree
    from mathutils.geometry import intersect_point_line
    flesh = BVHTree.FromObject(posed, bpy.context.evaluated_depsgraph_get())
    names = {group.index: group.name for group in ob.vertex_groups}
    lines = {}
    for bone in armature.pose.bones:
        if bone.name in body.vertex_groups:
            lines[bone.name] = (armature.matrix_world @ bone.head, armature.matrix_world @ bone.tail)

    def out_from(centre, line):
        on_line, along = intersect_point_line(centre, line[0], line[1])
        if along < 0.0:
            on_line = line[0]
        elif along > 1.0:
            on_line = line[1]
        return centre - on_line

    def faces_in(centre, facing, line):
        out = out_from(centre, line)
        return out.length > 1e-6 and facing.dot(out.normalized()) < -LINING_FACING

    inside = set()
    for face in ob.data.polygons:
        centre, facing = fitted[face.index]
        weights = {}
        for index in face.vertices:
            for group in ob.data.vertices[index].groups:
                weights[group.group] = weights.get(group.group, 0.0) + group.weight
        followed = names.get(max(weights, key=weights.get)) if weights else None
        if followed not in lines or not faces_in(centre, facing, lines[followed]):
            continue
        nearest, skin_facing, _, _ = flesh.find_nearest(centre)
        if nearest is None:
            continue
        to_body = nearest - centre
        if to_body.dot(skin_facing) < 0.0:
            # Outside the body: it must face the body too.
            lining = to_body.length > 1e-6 and facing.dot(to_body.normalized()) > LINING_FACING
        else:
            # Sunk in: it must face the nearest bone's line too.
            closest = min(lines.values(), key=lambda line: out_from(centre, line).length)
            lining = faces_in(centre, facing, closest)
        if lining:
            inside.add(face.index)
    mesh = bmesh.new()
    mesh.from_mesh(ob.data)
    mesh.faces.ensure_lookup_table()
    bmesh.ops.delete(mesh, geom=[mesh.faces[i] for i in inside], context="FACES")
    loose = [v for v in mesh.verts if not v.link_faces]
    bmesh.ops.delete(mesh, geom=loose, context="VERTS")
    mesh.to_mesh(ob.data)
    mesh.free()
    print("dropped lining faces:", len(inside), "of", len(fitted))


body_points = world_points(posed)
trunk = settings["trunk"]
if slot == "feet" or settings.get("pair", False):
    # A boot per foot: split the pair, fit each to its own foot. Measure the
    # pair first: after splitting, the piece is only one loose part.
    lo, hi = bounds(world_points(piece))
    select_only(piece)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.separate(type="LOOSE")
    bpy.ops.object.mode_set(mode="OBJECT")
    parts = [ob for ob in bpy.context.selected_objects if ob.type == "MESH"]
    sides = {1.0: [], -1.0: []}
    for part in parts:
        p_lo, p_hi = bounds(world_points(part))
        sides[1.0 if (p_lo.x + p_hi.x) / 2.0 > (lo.x + hi.x) / 2.0 else -1.0].append(part)
    boots = []
    for sign, group in sides.items():
        select_only(group[0])
        for part in group[1:]:
            part.select_set(True)
        bpy.ops.object.join()
        boot = bpy.context.view_layer.objects.active
        foot = region(body_points, low, high, lambda x, s=sign: x * s > 0.0)
        b_lo, b_hi = bounds(world_points(boot))
        fit(boot, foot, (high - low) * (b_hi.z - b_lo.z) / (hi.z - lo.z))
        slim = settings.get("slim", 1.0)
        if slim != 1.0:
            s_lo, s_hi = bounds(world_points(boot))
            mid = (s_lo + s_hi) / 2.0
            for v in boot.data.vertices:
                v.co = Vector((mid.x + (v.co.x - mid.x) * slim, mid.y + (v.co.y - mid.y) * slim, v.co.z))
        boots.append(boot)
    select_only(boots[0])
    boots[1].select_set(True)
    bpy.ops.object.join()
    piece = bpy.context.view_layer.objects.active
    piece.name = "Outfit_" + slot
else:
    trunk_points = region(body_points, low, high, lambda x: abs(x) < trunk)
    fit(piece, trunk_points, high - low)
    widen_to_body(piece, trunk_points, (low + high) / 2.0)

# Straighten a ragged hem: Meshy draws a shirt's bottom edge as an uneven
# line, which shows as dark jags against the belt.
if settings.get("hem", 0.0) > 0.0:
    level = low + settings["hem"] * scale_to_body
    for v in piece.data.vertices:
        if v.co.z < level:
            v.co.z = level

# Which way each face faced before the push, to find the lining by.
fitted_faces = faces_as_fitted(piece)

def push_out(ob):
    """Pushes anything of [ob] inside the body back out, by a hair."""
    select_only(ob)
    wrap = ob.modifiers.new("OutsideBody", "SHRINKWRAP")
    wrap.target = posed
    wrap.wrap_method = "NEAREST_SURFACEPOINT"
    wrap.wrap_mode = "OUTSIDE"
    wrap.offset = settings.get("gap", GAP)
    bpy.ops.object.modifier_apply(modifier=wrap.name)


def relax_pushed(ob, before):
    """Smooths the cloth where push_out moved it (and a little round), then
    pushes it out again, a few times over (#278). Each point is pushed to
    the nearest bit of body on its own, so where the cloth sank in, the
    points land in a crumpled heap: folded faces that catch the light in
    jags and show their insides. Smoothing spreads them out again; the rest
    of the cloth keeps Meshy's folds."""
    moved = [(v.co - was).length > 0.001 for v, was in zip(ob.data.vertices, before)]
    near = [[] for _ in ob.data.vertices]
    for edge in ob.data.edges:
        a, b = edge.vertices
        near[a].append(b)
        near[b].append(a)
    for _ in range(RELAX_REACH):
        moved = [m or any(moved[n] for n in near[i]) for i, m in enumerate(moved)]
    # By name: applying a modifier can leave a group's reference stale.
    ob.vertex_groups.new(name="Pushed").add([i for i, m in enumerate(moved) if m], 1.0, "REPLACE")
    for _ in range(RELAX_ROUNDS):
        select_only(ob)
        smooth = ob.modifiers.new("Relax", "SMOOTH")
        smooth.factor = 0.6
        smooth.iterations = 6
        smooth.vertex_group = "Pushed"
        bpy.ops.object.modifier_apply(modifier="Relax")
        push_out(ob)
    ob.vertex_groups.remove(ob.vertex_groups["Pushed"])
    print("relaxed points:", sum(1 for m in moved if m))


before_push = [v.co.copy() for v in piece.data.vertices]
push_out(piece)
relax_pushed(piece, before_push)

# Each vertex takes the skin weights of the body nearest it.
transfer = piece.modifiers.new("Weights", "DATA_TRANSFER")
transfer.object = posed
transfer.use_vert_data = True
transfer.data_types_verts = {"VGROUP_WEIGHTS"}
transfer.vert_mapping = "POLYINTERP_NEAREST"
transfer.layers_vgroup_select_src = "ALL"
transfer.layers_vgroup_select_dst = "NAME"
bpy.ops.object.datalayout_transfer(modifier=transfer.name)
bpy.ops.object.modifier_apply(modifier=transfer.name)

# Blend the weights into each other: taken from the nearest bit of body,
# they change sharply where two body parts meet (under the arms, between the
# legs), and the cloth tears there when they move apart (#278).
select_only(piece)
bpy.ops.object.mode_set(mode="WEIGHT_PAINT")
bpy.ops.object.vertex_group_smooth(group_select_mode="ALL", factor=0.5,
                                   repeat=settings.get("blend", WEIGHT_BLEND))
bpy.ops.object.vertex_group_normalize_all(lock_active=False)
bpy.ops.object.mode_set(mode="OBJECT")

if KEEP_LINING not in sys.argv:
    drop_lining(piece, fitted_faces)

# The pose it was fitted in becomes the armature's rest pose for this piece.
if settings["raise"] != 0.0:
    select_only(armature)
    bpy.ops.object.mode_set(mode="POSE")
    bpy.ops.pose.armature_apply(selected=False)
    bpy.ops.object.mode_set(mode="OBJECT")

# Its normals as it now stands. Meshy's own came in as custom normals and
# don't follow the points as they're moved: a face the fit turned would keep
# facing the old way, catching the rim light in pale patches (#278).
select_only(piece)
bpy.ops.mesh.customdata_custom_splitnormals_clear()
bpy.ops.object.shade_smooth()

# Bind it, drop the body, save.
for ob in [body, posed] + extras:
    bpy.data.objects.remove(ob, do_unlink=True)
select_only(piece)
armature.select_set(True)
bpy.context.view_layer.objects.active = armature
bpy.ops.object.parent_set(type="OBJECT", keep_transform=True)
bind = piece.modifiers.new("Armature", "ARMATURE")
bind.object = armature
for action in list(bpy.data.actions):
    bpy.data.actions.remove(action)
bpy.ops.export_scene.gltf(filepath=out_path, export_format="GLB", export_animations=False)
print("fitted", slot, "band", round(low, 3), round(high, 3), "->", out_path)
