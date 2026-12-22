"""Gives an islander whose hands came as mittens a pair of jointed hands (#834).

    blender -b --factory-startup -P tools/character/hands.py -- IN.glb OUT.glb \\
        [--throat=ACROSS,UP] [--grip PICTURE]

Vale's fingers are one flat piece, split only at the tips, so bones alone would
bend them like a paddle. This takes each hand off inside the cuff and models a
new one in its place: a palm, four fingers that stand apart and a thumb, with the
fifteen bones tools/meshy/add_fingers.py gives a hand that has fingers to find, by
the same names and turning the same way. Nothing above the cuff is touched. The
skin takes its colour from the old hand's own place in the painted texture.

--throat backs a small hole in the front of the neck, given in metres; Vale's is at
-0.004,1.544. --grip draws both hands closed on a bar, to see how they fold.
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector, noise
from mathutils.bvhtree import BVHTree

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "props"))
import kit  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:]
SRC, DST = ARGS[0], ARGS[1]
# In metres from the wrist bone: along the hand, across it towards the thumb, and
# up out of its back. Each finger is knuckle, length and thickness.
CUT = 0.036
FINGERS = {
    "Index": ((.129, .0315, .002), .086, .0100, .055),
    "Middle": ((.134, .0100, .004), .095, .0102, .012),
    "Ring": ((.129, -.0115, .003), .088, .0099, -.035),
    "Little": ((.119, -.0320, -.001), .069, .0088, -.085),
}
THUMB = [(.052, .020, -.006), (.090, .045, -.012), (.121, .064, -.015), (.148, .078, -.016)]
SHARES = (.45, .30, .25)
JOINTS = ("Proximal", "Intermediate", "Distal")

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
for ob in list(bpy.data.objects):
    if ob.name.startswith("Icosphere"):
        bpy.data.objects.remove(ob)
arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
body = max((o for o in bpy.data.objects if o.type == "MESH" and "LeftHand" in o.vertex_groups),
        key=lambda o: len(o.data.vertices))


def smooth(a, b, t):
    x = max(0.0, min(1.0, (t - a) / (b - a)))
    return x * x * (3 - 2 * x)


def frame_of(side):
    """The hand's own axes, in the world: along, to the thumb, out of its back."""
    bone = arm.data.bones[side + "Hand"]
    wrist = arm.matrix_world @ bone.head_local
    along = (arm.matrix_world @ bone.tail_local - wrist).normalized()
    thumb = Vector((0, -1, 0))
    thumb = (thumb - along * thumb.dot(along)).normalized()
    back = thumb.cross(along) if side == "Right" else along.cross(thumb)
    if back.z < 0:
        back = -back
    return Matrix((along, thumb, back)).transposed().to_4x4(), wrist


def chains():
    found = {}
    for name, (root, length, _thick, fan) in FINGERS.items():
        way = Vector((math.cos(fan), math.sin(fan), -.05)).normalized()
        at = Vector(root)
        # The knuckle bends a little inside the palm, not at the web.
        line = [at - way * .004]
        for share in SHARES:
            line.append(line[-1] + way * (length + .004) * share)
        found[name] = line
    found["Thumb"] = [Vector(p) for p in THUMB]
    return found


def model(name):
    spots = []
    lines = chains()
    for finger, (_root, _length, thick, _fan) in FINGERS.items():
        a, tip = lines[finger][0], lines[finger][3]
        n = 34
        for i in range(n + 1):
            t = i / n
            # Fuller at the joints, drawn in between them.
            swell = max(math.exp(-((t - j) / .07) ** 2) for j in (0.0, .45, .75))
            spots.append((a.lerp(tip, t), thick * (.95 - .12 * t + .09 * swell)))
        # Back to the wrist: the bones under the back of the hand.
        for i in range(30):
            t = i / 29
            foot = Vector((.030, a.y * .55, 0.0))
            spots.append((foot.lerp(a, t) - Vector((0, 0, .002)), .0150 - .0040 * t))
    for a, b in zip(THUMB[:-1], THUMB[1:]):
        for i in range(14):
            t = i / 13
            u = (THUMB.index(a) + t) / 3
            spots.append((Vector(a).lerp(Vector(b), t), .0150 - .0052 * u))
    # The heel of the hand, the ball of the thumb, the web between thumb and finger:
    # each a run of small steps, so no single one shows as a lump.
    for a, b, r0, r1 in (((.045, -.016, -.004), (.112, -.026, -.005), .0165, .0125),
            ((.045, .012, -.005), (.092, .036, -.010), .0165, .0150),
            ((.092, .036, -.010), (.120, .036, -.002), .0130, .0095),
            ((.045, -.002, -.003), (.122, -.001, -.001), .0155, .0125),
            ((.060, .010, -.004), (.122, .020, -.001), .0150, .0115)):
        for i in range(22):
            t = i / 21
            spots.append((Vector(a).lerp(Vector(b), t), r0 + (r1 - r0) * t))
    for i in range(12):
        t = i / 11
        for v in (-.013, 0, .013):
            spots.append((Vector((-.006 + .048 * t, v, .001)), .0195 - .003 * t))
    return kit.balls(name, spots, kit.coat("Skin", (.8, .8, .8)), voxel=.0017, smooth=12,
            keep=.14), lines


def share(p, lines):
    """Who moves a point: {part: weight}, the hand's own share being the rest."""
    best = None
    for name, line in lines.items():
        for i in range(3):
            a, b = line[i], line[i + 1]
            ab = b - a
            t = max(0.0, min(1.0, (p - a).dot(ab) / ab.length_squared))
            gap = (p - a.lerp(b, t)).length
            if best is None or gap < best[0] - 1e-6:
                best = (gap, name)
    name = best[1]
    line = lines[name]
    way = (line[3] - line[0]).normalized()
    u = (p - line[0]).dot(way)
    first = (line[1] - line[0]).dot(way)
    second = (line[2] - line[0]).dot(way)
    if name == "Thumb":
        mine = smooth(-.012, .020, u) * (1 - smooth(.016, .028, best[0]))
    else:
        mine = smooth(-.010, .010, u)
    b = smooth(first - .006, first + .006, u)
    c = smooth(second - .005, second + .005, u)
    parts = ("Metacarpal", "Proximal", "Distal") if name == "Thumb" else JOINTS
    return {name + parts[0]: mine * (1 - b), name + parts[1]: mine * (b - c),
            name + parts[2]: mine * c}


def picture():
    return next(n.image for m in body.data.materials for n in m.node_tree.nodes
            if n.type == "TEX_IMAGE" and n.image)


def old_colour(side, axes, wrist):
    """A calm patch of the old hand's back in the texture, as a UV."""
    uv = body.data.uv_layers.active.data
    image = picture()
    wide, tall = image.size
    pixels = image.pixels[:]
    inverse = axes.to_3x3().inverted()
    best = None
    for poly in body.data.polygons:
        at = inverse @ (body.matrix_world @ poly.center - wrist)
        if not (.05 < at.x < .13 and abs(at.y) < .03 and at.z > 0):
            continue
        middle = sum((uv[i].uv for i in poly.loop_indices), Vector((0, 0))) / poly.loop_total
        near = []
        for dx in range(-3, 4):
            for dy in range(-3, 4):
                x = int(middle.x * wide + dx) % wide
                y = int(middle.y * tall + dy) % tall
                k = (y * wide + x) * 4
                near.append(sum(pixels[k:k + 3]) / 3)
        spread = max(near) - min(near)
        score = spread - .6 * sum(near) / len(near)
        if best is None or score < best[0]:
            best = (score, middle.copy(), sum(near) / len(near), spread)
    print(side, "skin colour from", best)
    return best[1]


def take_off(side, axes, wrist):
    """Removes the old hand from inside the cuff outwards, and none of the cuff."""
    inverse = axes.to_3x3().inverted()
    group = body.vertex_groups[side + "Hand"].index
    b = bmesh.new()
    b.from_mesh(body.data)
    held = b.verts.layers.deform.verify()
    gone = []
    for v in b.verts:
        at = inverse @ (body.matrix_world @ v.co - wrist)
        # The cuff stands out round the wrist, and is left alone.
        inside = Vector((at.y, at.z)).length < .037
        if CUT < at.x < .4 and v[held].get(group, 0) > .3 and (at.x > .044 or inside):
            gone.append(v)
    print(side, "old hand:", len(gone), "vertices off")
    bmesh.ops.delete(b, geom=gone, context="VERTS")
    b.to_mesh(body.data)
    b.free()


def bones(side, axes, wrist, lines):
    into = arm.matrix_world.inverted()
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    edit = arm.data.edit_bones
    turn = into.to_3x3() @ axes.to_3x3()
    for name, line in lines.items():
        parts = ("Metacarpal", "Proximal", "Distal") if name == "Thumb" else JOINTS
        parent = side + "Hand"
        for i, part in enumerate(parts):
            bone = edit.new(side + name + part)
            bone.head = into @ (wrist + axes.to_3x3() @ line[i])
            bone.tail = into @ (wrist + axes.to_3x3() @ line[i + 1])
            bone.parent = edit[parent]
            # Its Z to the palm, so a positive turn about its X closes the hand. The
            # thumb comes across the palm to meet the fingers.
            palm = Vector((0, 0, -1)) if name != "Thumb" else Vector((0, -1.0, -.8))
            bone.align_roll((turn @ palm).normalized())
            parent = bone.name
    bpy.ops.object.mode_set(mode="OBJECT")


def put_on(side, axes, wrist, calm):
    hand, lines = model(side + "NewHand")
    bones(side, axes, wrist, lines)
    me = hand.data
    weights = []
    for v in me.vertices:
        w = share(v.co, lines)
        fore = 1 - smooth(-.004, .026, v.co.x)
        rest = 1 - sum(w.values())
        weights.append({**{side + k: x for k, x in w.items() if x > 1e-3},
                side + "Hand": rest * (1 - fore), side + "ForeArm": rest * fore})
    if axes.to_3x3().determinant() < 0:
        me.flip_normals()
    me.transform(body.matrix_world.inverted() @ Matrix.Translation(wrist) @ axes)
    me.materials.clear()
    me.materials.append(body.data.materials[0])
    # A model can carry two maps, and which one is drawn is up to its material.
    layers = [me.uv_layers.new(name=old.name) for old in body.data.uv_layers]
    for i, loop in enumerate(me.loops):
        co = me.vertices[loop.vertex_index].co
        at = calm + Vector((noise.noise(co * 30), noise.noise(co * 30 + Vector((5, 1, 2))))) * .0009
        for layer in layers:
            layer.data[i].uv = at
    while me.color_attributes:
        me.color_attributes.remove(me.color_attributes[0])
    for i, w in enumerate(weights):
        for bone, x in w.items():
            if x > 1e-3:
                group = hand.vertex_groups.get(bone) or hand.vertex_groups.new(name=bone)
                group.add([i], x, "REPLACE")
    for p in me.polygons:
        p.use_smooth = True
    print(side, "new hand:", len(me.vertices), "vertices", len(me.polygons), "faces")
    return hand


def grip_picture(path):
    """Both hands shut on a bar."""
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.show_cavity = True
    scene.display.shading.color_type = "TEXTURE"
    scene.render.resolution_x = 560
    scene.render.resolution_y = 520
    eye = bpy.data.objects.new("Eye", bpy.data.cameras.new("Eye"))
    scene.collection.objects.link(eye)
    scene.camera = eye
    eye.data.type = "ORTHO"
    eye.data.ortho_scale = .30
    eye.data.clip_start = .01
    for closed in (False, True):
        for side in ("Left", "Right"):
            axes, wrist = frame_of(side)
            for bone in arm.pose.bones:
                if not bone.name.startswith(side) or not closed:
                    continue
                for end, near in (("Proximal", 62), ("Intermediate", 78), ("Distal", 48)):
                    if bone.name.endswith(end) and "Thumb" not in bone.name:
                        bone.rotation_mode = "XYZ"
                        bone.rotation_euler.x = math.radians(near)
                for end, near in (("ThumbMetacarpal", 18), ("ThumbProximal", 20), ("ThumbDistal", 24)):
                    if bone.name.endswith(end):
                        bone.rotation_mode = "XYZ"
                        bone.rotation_euler.x = math.radians(near)
            bpy.context.view_layer.update()
            middle = wrist + axes.to_3x3() @ Vector((.11, .01, -.01))
            for name, way in (("back", (0, 0, 1)), ("palm", (0, 0, -1)), ("thumb", (.2, 1, -.25))):
                out = (axes.to_3x3() @ Vector(way)).normalized()
                eye.location = middle + out
                eye.rotation_euler = (-out).to_track_quat("-Z", "X" if name != "thumb" else "Z").to_euler()
                scene.render.filepath = "%s_%s_%s_%s.png" % (path, side, "shut" if closed else "open", name)
                bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(eye)
    for bone in arm.pose.bones:
        bone.rotation_mode = "QUATERNION"
        bone.rotation_quaternion = (1, 0, 0, 0)


def patch_the_throat(across, up):
    """Backs the hole at the front of Vale's neck with a scrap of the skin round it."""
    me = body.data
    points = [body.matrix_world @ v.co for v in me.vertices]
    tree = BVHTree.FromPolygons(points, [p.vertices for p in me.polygons])
    b = bmesh.new()
    b.from_mesh(me)
    b.verts.ensure_lookup_table()
    held = b.verts.layers.deform.active
    uvs = [b.loops.layers.uv[old.name] for old in me.uv_layers]
    corners, skin = [], None
    for x, z in ((-.011, -.012), (.011, -.012), (.011, .011), (-.011, .011)):
        at, _, index, _ = tree.ray_cast(Vector((across + x, -1, up + z)), Vector((0, 1, 0)))
        near = min(me.polygons[index].vertices, key=lambda i: (points[i] - at).length)
        v = b.verts.new(body.matrix_world.inverted() @ (at + Vector((0, .0012, 0))))
        for group in me.vertices[near].groups:
            v[held][group.group] = group.weight
        corners.append(v)
        if skin is None or z > 0:
            loop = me.polygons[index].loop_indices[0]
            skin = [me.uv_layers[uv.name].data[loop].uv.copy() for uv in uvs]
    face = b.faces.new(corners)
    face.smooth = True
    for loop in face.loops:
        for uv, at in zip(uvs, skin):
            loop[uv].uv = at
    b.to_mesh(me)
    b.free()


calms = {}
for word in ARGS:
    if word.startswith("--throat="):
        patch_the_throat(*(float(x) for x in word.split("=")[1].split(",")))
for side in ("Left", "Right"):
    calms[side] = old_colour(side, *frame_of(side))
hands = []
for side in ("Left", "Right"):
    axes, wrist = frame_of(side)
    take_off(side, axes, wrist)
    hands.append(put_on(side, axes, wrist, calms[side]))
bpy.ops.object.select_all(action="DESELECT")
for hand in hands:
    hand.select_set(True)
body.select_set(True)
bpy.context.view_layer.objects.active = body
bpy.ops.object.join()
for name in ("LeftHandMiddle4", "RightHandMiddle4"):
    print(name, "kept" if name in arm.data.bones else "absent")
if "--grip" in ARGS:
    grip_picture(ARGS[ARGS.index("--grip") + 1])
bpy.ops.export_scene.gltf(filepath=DST, export_format="GLB", use_selection=False,
        export_animations=True, export_skins=True, export_morph=True, export_yup=True,
        export_apply=False, export_tangents=True)
print("wrote", DST)
