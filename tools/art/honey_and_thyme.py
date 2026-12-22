"""Makes our own small props for the bees quest (#792), with no textures:

    "C:/Program Files/Blender Foundation/Blender 4.4/blender.exe" -b --factory-startup \
        -P tools/art/honey_and_thyme.py -- assets/placeholder/households

- honey_jar_green.glb, honey_jar_yellow.glb: a squat jar of honey with a painted lid.
- flat_stone.glb: the slab Gran sat on, worn smooth along its front.
- thyme_mat.glb: a low cushion of wild thyme in flower, a step across.
- cut_thyme.glb: an old thyme root with its woody stems cut low, new leaf at the foot.
- thyme_bunch.glb: a tied bunch in flower, to hold up when you find it. It lies along X, as
  a held-up item does before it is stood on end.
"""
import math
import os
import random
import sys

import bpy
from mathutils import Matrix, Vector

OUT = os.path.abspath(sys.argv[sys.argv.index("--") + 1])


def paint(name, colour, rough=0.7, alpha=1.0, glow=0.0):
    made = bpy.data.materials.new(name)
    made.use_nodes = True
    skin = made.node_tree.nodes["Principled BSDF"]
    rgb = [int(colour[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    line = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in rgb] + [1.0]
    skin.inputs["Base Color"].default_value = line
    skin.inputs["Roughness"].default_value = rough
    skin.inputs["Alpha"].default_value = alpha
    if glow:
        skin.inputs["Emission Color"].default_value = line
        skin.inputs["Emission Strength"].default_value = glow
    if alpha < 1.0:
        made.blend_method = "BLEND"
    return made


def lathe(name, outline, material, sides=28):
    verts, faces = [], []
    for radius, height in outline:
        for i in range(sides):
            turn = math.tau * i / sides
            verts.append((radius * math.cos(turn), radius * math.sin(turn), height))
    for ring in range(len(outline) - 1):
        for i in range(sides):
            a, b = ring * sides + i, ring * sides + (i + 1) % sides
            faces.append((a, b, b + sides, a + sides))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.materials.append(material)
    for face in mesh.polygons:
        face.use_smooth = True
    thing = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(thing)
    return thing


def save(name):
    bpy.ops.object.select_all(action="SELECT")
    bpy.context.view_layer.objects.active = bpy.context.scene.objects[0]
    bpy.ops.object.join()
    bpy.context.object.name = name
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB",
            use_selection=True, export_yup=True, export_vertex_color="ACTIVE")


def fresh():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def jar(name, lid, honey):
    fresh()
    lathe("Honey", [(0, .006), (.043, .006), (.049, .014), (.049, .078), (.046, .084), (0, .084)],
            paint("honey", honey, 0.25, glow=0.3))
    lathe("Glass", [(0, 0), (.047, 0), (.053, .008), (.053, .082), (.047, .096), (.041, .101),
            (.041, .108)], paint("glass", "ffd890", 0.05, 0.1))
    lathe("Lid", [(.0, .1), (.047, .1), (.049, .103), (.049, .121), (.045, .126), (0, .127)],
            paint("lid", lid, 0.6))
    # A strip of brown paper round the jar, where Nell would write the year.
    lathe("Paper", [(.0538, .028), (.0538, .062)], paint("paper", "dcc79b", 0.95))
    save(name)


def thyme():
    fresh()
    dice = random.Random(792)
    bark, cut, leaf = paint("bark", "7a5a40", 0.95), paint("cut", "e0c493", 0.9), \
        paint("leaf", "71864a", 0.9)
    for i in range(17):
        turn, out = dice.uniform(0, math.tau), dice.uniform(0.02, 0.13)
        lean = dice.uniform(0.15, 0.6)
        tall, thick = dice.uniform(0.07, 0.14), dice.uniform(0.006, 0.011)
        stem = lathe("Stem", [(thick * 1.3, -.03), (thick, tall * .5), (thick * .9, tall)], bark, 7)
        top = lathe("Cut", [(thick * .9, tall), (0, tall + .001)], cut, 7)
        place = Matrix.Translation(Vector((math.cos(turn) * out, math.sin(turn) * out, 0))) \
            @ Matrix.Rotation(lean, 4, Vector((-math.sin(turn), math.cos(turn), 0)))
        stem.data.transform(place)
        top.data.transform(place)
    # New leaf at the foot: it was cut by someone who meant it to grow back.
    for i in range(120):
        turn, out = dice.uniform(0, math.tau), dice.uniform(0.05, 0.2)
        size = dice.uniform(0.012, 0.024)
        mesh = bpy.data.meshes.new("Leaf")
        mesh.from_pydata([(0, 0, 0), (size * .45, size * .5, .004), (0, size * 1.3, 0.006),
                (-size * .45, size * .5, .004)], [], [(0, 1, 2, 3), (3, 2, 1, 0)])
        mesh.materials.append(leaf)
        mesh.transform(Matrix.Translation(Vector((math.cos(turn) * out, math.sin(turn) * out,
                dice.uniform(0.0, 0.05)))) @ Matrix.Rotation(dice.uniform(0, math.tau), 4, "Z")
                @ Matrix.Rotation(dice.uniform(0.2, 1.1), 4, "X"))
        bpy.context.scene.collection.objects.link(bpy.data.objects.new("Leaf", mesh))
    save("cut_thyme")


def stone():
    fresh()
    dice = random.Random(41)
    bpy.ops.mesh.primitive_grid_add(x_subdivisions=44, y_subdivisions=28, size=2)
    slab = bpy.context.object
    solid = slab.modifiers.new("Thick", "SOLIDIFY")
    solid.thickness = 1.0
    bpy.ops.object.modifier_apply(modifier="Thick")
    waves = [(dice.uniform(1, 5), dice.uniform(1, 5), dice.uniform(0, 6)) for _ in range(7)]
    for vert in slab.data.vertices:
        x, y, z = vert.co
        top = z > -0.5
        # A rough oblong with its corners knocked off.
        turn = math.atan2(y, x)
        edge = max(abs(x), abs(y))
        round_off = 1.0 - 0.16 * edge ** 4 * abs(math.sin(2 * turn)) ** 3
        ragged = 1.0 + 0.05 * edge * sum(math.sin(a * turn + c) for a, _, c in waves[:4]) / 2
        lump = sum(math.sin(a * x + b * y + c) for a, b, c in waves) / 7
        height = 0.27 + 0.02 * lump - 0.05 * edge ** 6 if top else -0.12
        # Worn into a shallow seat towards the sea.
        if top:
            height -= 0.035 * math.exp(-((x + 0.1) ** 2) / 0.25 - ((y + 0.75) ** 2) / 0.2)
        wide = 1.0 if top else 1.07
        vert.co = (x * 0.76 * round_off * ragged * wide, y * 0.47 * round_off * ragged * wide, height)
    # Painted by the corner, so the lichen and the worn seat have soft edges.
    skin = paint("stone", "ffffff", 0.95)
    slab.data.materials.append(skin)
    shade = slab.data.color_attributes.new("Shade", "FLOAT_COLOR", "POINT")
    colours = {key: Vector([((int(code[i:i + 2], 16) / 255 + 0.055) / 1.055) ** 2.4 for i in (0, 2, 4)])
            for key, code in {"stone": "85837f", "foot": "5b5a5c", "lichen": "a09f6c",
            "worn": "b3ada1"}.items()}
    for vert, spot in zip(slab.data.vertices, shade.data):
        x, y, z = vert.co
        blotch = math.sin(x * 9 + 1 + 2 * math.sin(y * 7)) * math.cos(y * 11 + math.sin(x * 13))
        tone = colours["foot"].lerp(colours["stone"], min(1.0, max(0.0, (z + 0.02) / 0.22)))
        if z > 0.1:
            tone = tone.lerp(colours["lichen"], 0.8 * min(1.0, max(0.0, (blotch - 0.45) / 0.3)))
            seat = math.exp(-((x + 0.08) ** 2) / 0.07 - ((y + 0.34) ** 2) / 0.03)
            tone = tone.lerp(colours["worn"], min(1.0, seat * 1.2))
        spot.color = (*(tone * dice.uniform(0.94, 1.05)), 1.0)
    for face in slab.data.polygons:
        face.use_smooth = True
    slab.data.set_sharp_from_angle(angle=math.radians(50))
    save("flat_stone")


stone()
def cushion():
    fresh()
    dice = random.Random(7)
    leaves = [paint("leaf%d" % i, c, 0.95) for i, c in enumerate(("56703c", "6d8a48", "87a05a"))]
    petals = [paint("petal%d" % i, c, 0.9) for i, c in enumerate(("c983c4", "dea2d6", "b06bb4"))]
    verts, faces, skins = [], [], []

    def dome(x, y):
        out = math.hypot(x / 0.56, y / 0.44)
        bumps = 0.022 * math.sin(x * 17 + 1) * math.cos(y * 19)
        return max(0.0, 0.085 * (1 - out ** 2.0)) + bumps * max(0.0, 1 - out)

    def leaf(at, size, turn, tip, skin, wide=0.5):
        base = len(verts)
        ahead = Vector((math.cos(turn) * math.cos(tip), math.sin(turn) * math.cos(tip), math.sin(tip)))
        side = Vector((-math.sin(turn), math.cos(turn), 0)) * size * wide * 0.5
        verts.extend([at, at + ahead * size * 0.5 + side, at + ahead * size,
                at + ahead * size * 0.5 - side])
        faces.append((base, base + 1, base + 2, base + 3))
        skins.append(skin)

    # The cushion itself, so no ground shows through.
    rings, sides = 5, 18
    base = len(verts)
    for r in range(rings + 1):
        for i in range(sides):
            turn = math.tau * i / sides
            ragged = 1 + 0.12 * math.sin(turn * 3 + 1) + 0.07 * math.sin(turn * 7)
            x, y = (0.54 * r / rings * ragged * math.cos(turn),
                    0.42 * r / rings * ragged * math.sin(turn))
            verts.append(Vector((x, y, dome(x, y) - (0.05 if r == rings else 0.012))))
    for r in range(rings):
        for i in range(sides):
            a, b = base + r * sides + i, base + r * sides + (i + 1) % sides
            faces.append((a, a + sides, b + sides, b))
            skins.append(0)
    for i in range(520):
        turn, out = dice.uniform(0, math.tau), math.sqrt(dice.random()) * 1.04
        x, y = 0.54 * out * math.cos(turn), 0.42 * out * math.sin(turn)
        leaf(Vector((x, y, dome(x, y) - 0.012)), dice.uniform(0.035, 0.06),
                dice.uniform(0, math.tau), dice.uniform(0.25, 1.1), dice.choice((0, 1, 1, 2)))
    # Flower heads: a little knot of petals each, thickest on the crown.
    for i in range(96):
        turn, out = dice.uniform(0, math.tau), dice.random() ** 0.65 * 0.95
        x, y = 0.54 * out * math.cos(turn), 0.42 * out * math.sin(turn)
        head = Vector((x, y, dome(x, y) + dice.uniform(0.022, 0.05)))
        spin = dice.uniform(0, 1)
        for n in range(9):
            tip = 0.15 if n < 5 else 0.9
            leaf(head, dice.uniform(0.026, 0.036), spin + math.tau * n / (5 if n < 5 else 4), tip,
                    3 + dice.choice((0, 0, 1, 1, 2)), 0.85)
    mesh = bpy.data.meshes.new("Cushion")
    mesh.from_pydata([tuple(v) for v in verts], [], faces)
    for skin in leaves + petals:
        skin.use_backface_culling = False
        mesh.materials.append(skin)
    for face, skin in zip(mesh.polygons, skins):
        face.material_index = skin
    # Lit like one soft mound rather than a thousand flat leaves.
    mesh.normals_split_custom_set_from_vertices(
            [(Vector((v.x * 1.3, v.y * 1.3, 0.55))).normalized() for v in verts])
    bpy.context.scene.collection.objects.link(bpy.data.objects.new("Cushion", mesh))
    save("thyme_mat")



def bunch():
    fresh()
    dice = random.Random(12)
    bark, twine = paint("bark", "8a6a48", 0.95), paint("twine", "e2cb94", 0.9)
    greens = [paint("leaf%d" % i, c, 0.9) for i, c in enumerate(("6f8f49", "86a659", "a0bb6c"))]
    petals = [paint("petal%d" % i, c, 0.85) for i, c in enumerate(("d38fce", "e8b2e0", "bb70bf"))]

    def leaf(at, along, size, wide, skin):
        side = along.cross(Vector((dice.uniform(-1, 1), dice.uniform(-1, 1), dice.uniform(-1, 1))))
        side = side.normalized() * size * wide * 0.5
        mesh = bpy.data.meshes.new("Leaf")
        mesh.from_pydata([tuple(at), tuple(at + along * size * .5 + side), tuple(at + along * size),
                tuple(at + along * size * .5 - side)], [], [(0, 1, 2, 3)])
        skin.use_backface_culling = False
        mesh.materials.append(skin)
        bpy.context.scene.collection.objects.link(bpy.data.objects.new("Leaf", mesh))

    # Stems pinched together at the twine, fanning out to the flowers.
    for i in range(13):
        turn = math.tau * i / 13 + dice.uniform(-.2, .2)
        fan = 0.0 if i == 0 else dice.uniform(0.035, 0.125)
        tall = dice.uniform(0.27, 0.36)
        spread = Vector((math.cos(turn), math.sin(turn), 0))

        def on(share):
            bow = abs(share - 0.26) ** 1.25 * 1.45
            return spread * (0.008 + fan * bow) + Vector((0, 0, tall * share))

        last = on(0)
        for n in range(1, 9):
            here = on(n / 8)
            way = here - last
            piece = lathe("Stem", [(.0036, 0), (.003, way.length * 1.05)], bark, 5)
            piece.data.transform(Matrix.Translation(last)
                    @ way.to_track_quat("Z", "Y").to_matrix().to_4x4())
            last = here
        for n in range(26):
            share = dice.uniform(0.38, 0.92)
            out = Vector((dice.uniform(-1, 1), dice.uniform(-1, 1), dice.uniform(0.1, 0.9))).normalized()
            leaf(on(share), out, dice.uniform(0.022, 0.036), 0.55, dice.choice(greens))
        for n in range(24):
            out = Vector((dice.uniform(-1, 1), dice.uniform(-1, 1), dice.uniform(-0.1, 1))).normalized()
            leaf(on(dice.uniform(0.9, 1.05)), out, dice.uniform(0.02, 0.032), 0.8, dice.choice(petals))
    for n in range(3):
        band = lathe("Twine", [(.0175, 0), (.021, .004), (.0175, .008)], twine, 14)
        band.data.transform(Matrix.Translation(Vector((0, 0, 0.084 + n * .0075))))
    for thing in bpy.context.scene.objects:
        thing.data.transform(Matrix.Rotation(math.radians(90), 4, "Y"))
    save("thyme_bunch")


cushion()
jar("honey_jar_green", "4f8a63", "a8480a")
jar("honey_jar_yellow", "d9a93a", "e08c10")
thyme()
bunch()
