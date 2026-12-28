"""The woodland bay's own oaks (#1154), made in Blender: the giant one at its edge, whose two trunks
fork from one root, the leaning pair at the head of the stair, and the row behind the bridge.

Each is traced from the bay's painting. A mark (px, py, ahead, wide) is a
place in the 1536 by 1024 painting, how many metres in front of the painter it stands, and how many
pixels wide the wood is there: so from the painter's spot the tree has the painting's own outline.
What the painting's edge cuts off is ours.

    "C:/Program Files/Blender Foundation/Blender 4.4/blender.exe" -b --python tools/props/bay_oak.py

Writes oak.glb, leaning_oaks.glb and bridge_oaks.glb in assets/placeholder/bay, in metres, standing at ROOT with heights above the sea. Wood
is coloured red for how open to the light a place is and green for its moss. Leaves is a small
triangle for each spray, at its place and facing the way it grows: BayPlanting draws them.
"""
import math, os, random
import bpy
from mathutils import Vector, noise

OUT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../assets/placeholder/bay"))
EYE, LONG, MID, SKYLINE = 4.2, 1330.0, 768.0, 430.0
ROOT = Vector((-13.4, 27.2, 0.0))
SPRAYS = 3400

# The leaning trunk and its long bough, the bough's lower arm, the upright trunk and its fork, and
# the leg that props the leaning one.
WOOD = [
    [(128, 545, 27.0, 190), (132, 450, 27.0, 160), (138, 350, 27.0, 138), (165, 250, 26.9, 124),
     (222, 160, 26.6, 108), (300, 82, 26.3, 90), (395, 42, 26.0, 74), (490, 5, 25.8, 58),
     (610, -55, 25.4, 46), (740, -110, 24.8, 34), (880, -140, 24.0, 18)],
    [(425, 32, 26.0, 46), (500, 55, 26.1, 38), (570, 64, 26.3, 33), (640, 42, 26.5, 27),
     (700, 2, 26.8, 20), (790, -45, 27.2, 10)],
    [(628, 46, 26.5, 20), (700, 56, 26.4, 14), (775, 42, 26.3, 7)],
    [(62, 545, 28.6, 180), (64, 420, 28.6, 150), (72, 300, 28.6, 128), (92, 180, 28.7, 108),
     (98, 90, 28.8, 98), (94, 40, 28.9, 88)],
    [(88, 75, 28.9, 62), (35, 15, 29.2, 48), (-30, -70, 29.8, 40), (-110, -190, 30.8, 26),
     (-190, -270, 32.0, 12)],
    [(104, 70, 28.8, 64), (150, 0, 28.8, 48), (190, -100, 29.0, 38), (215, -220, 29.6, 26),
     (250, -310, 30.4, 12)],
    [(160, 545, 28.0, 100), (168, 430, 28.0, 78), (178, 330, 27.8, 56), (196, 255, 27.4, 46), (228, 185, 26.9, 40)],
]
# Boughs nobody at the painter's spot can see: right, ahead, height, metres thick.
BEYOND = [
    [(-15.6, 28.9, 12.4, 0.9), (-15.0, 31.6, 14.2, 0.7), (-13.6, 34.6, 15.2, 0.5), (-12.4, 37.0, 15.8, 0.2)],
    [(-16.0, 29.0, 12.8, 0.9), (-17.0, 26.4, 14.6, 0.7), (-17.0, 23.8, 15.8, 0.45), (-16.6, 21.8, 16.4, 0.2)],
    [(-8.4, 26.1, 12.0, 0.8), (-7.0, 24.0, 13.8, 0.6), (-6.4, 21.8, 14.8, 0.4), (-6.0, 20.4, 15.2, 0.15)],
    [(-9.6, 26.3, 11.4, 0.8), (-8.0, 28.8, 13.6, 0.6), (-6.4, 31.2, 14.8, 0.4), (-5.2, 33.0, 15.4, 0.15)],
    [(-15.8, 28.9, 12.0, 0.8), (-18.6, 29.2, 13.6, 0.6), (-21.2, 28.6, 14.6, 0.4), (-23.0, 28.0, 15.0, 0.15)],
]
# Roots: right, ahead, height, metres thick. The ground is about 2.6 high on the path's side.
ROOTS = [
    [(-12.9, 26.9, 5.4, 1.1), (-12.2, 26.4, 3.8, 1.0), (-11.8, 25.7, 2.9, 0.8), (-11.6, 24.7, 2.4, 0.5), (-11.6, 23.8, 1.8, 0.2)],
    [(-13.2, 26.8, 5.0, 1.2), (-13.6, 25.6, 3.6, 1.0), (-14.0, 24.4, 3.0, 0.7), (-14.4, 23.2, 2.8, 0.45), (-14.6, 22.2, 2.3, 0.2)],
    [(-12.9, 27.2, 5.0, 1.1), (-12.0, 27.6, 3.5, 0.9), (-11.6, 28.3, 2.7, 0.6), (-11.5, 29.3, 2.3, 0.35), (-11.6, 30.0, 1.9, 0.15)],
    [(-15.2, 28.2, 5.2, 1.2), (-16.3, 27.2, 3.9, 1.0), (-17.3, 26.0, 3.4, 0.7), (-18.0, 25.0, 3.4, 0.45), (-18.6, 24.2, 2.9, 0.2)],
    [(-15.6, 28.7, 5.8, 1.1), (-17.0, 29.5, 4.7, 0.9), (-18.2, 30.6, 5.4, 0.6), (-19.0, 31.6, 5.7, 0.2)],
    [(-14.8, 28.9, 5.8, 1.0), (-13.9, 30.2, 4.5, 0.8), (-13.4, 31.6, 5.0, 0.5), (-13.1, 32.8, 5.1, 0.2)],
]
# Leaves the painting shows: px, py, ahead, metres across.
SHOWN = [
    (22, 12, 27.6, 1.5), (52, 40, 27.2, .8), (175, 62, 28.4, 1.2), (232, 12, 27.4, 1.6), (330, 8, 26.6, 1.3),
    (345, 72, 27.4, .7), (395, 10, 26.6, 1.3), (430, 92, 25.7, 1.2), (468, 72, 25.6, 1.4), (520, 88, 26.4, 1.1),
    (560, 34, 27.4, 1.6), (580, 98, 26.0, 1.1), (612, 78, 26.6, 1.1), (668, 78, 26.0, 1.3), (700, 38, 27.0, 1.3),
    (735, 8, 26.4, 1.5), (762, 74, 26.2, 1.1), (798, 86, 26.0, 1.1), (815, 24, 26.6, 1.6), (858, 62, 26.2, 1.1),
    (850, 10, 26.4, 1.2), (640, 4, 27.4, 1.6), (480, 8, 27.6, 1.5)]
# The crown above the frame: right, ahead, height, metres across.
CROWN = [
    (-23, 28, 15.6, 4.6), (-20.4, 29.6, 17.0, 5), (-17, 31.6, 18.6, 5.4), (-13.4, 30.4, 19.4, 5.6),
    (-12.4, 36.6, 16.4, 4.8), (-13.8, 33.6, 17.8, 5), (-16.6, 22.2, 17.0, 4.8), (-16.4, 25.4, 18.0, 5.2),
    (-6.2, 21.0, 15.6, 4.4), (-8.0, 24.0, 16.0, 4.8), (-5.4, 32.6, 15.8, 4.6), (-8.4, 29.4, 16.4, 5),
    (-1.0, 25.4, 14.8, 4.0), (-4.4, 25.6, 15.2, 4.6), (1.6, 24.0, 14.4, 3.4), (0.4, 27.6, 14.2, 3.4),
    (-11.0, 26.6, 17.8, 5.2), (-19.8, 26.0, 16.4, 4.6)]


def seen(px, py, ahead, wide):
    """A mark in the painting, as right, ahead, height and half how thick, in metres."""
    far = ahead / LONG
    return ((px - MID) * far, ahead, EYE - (py - SKYLINE) * far, wide * far * 0.5)


def curve(points, steps):
    """A smooth line through marks of any size (Catmull-Rom)."""
    size = range(len(points[0]))
    p = [[2 * points[0][k] - points[1][k] for k in size], *points,
         [2 * points[-1][k] - points[-2][k] for k in size]]
    out = []
    for i in range(1, len(p) - 2):
        for s in range(steps):
            t = s / steps
            out.append([0.5 * (2 * p[i][k] + (p[i + 1][k] - p[i - 1][k]) * t
                        + (2 * p[i - 1][k] - 5 * p[i][k] + 4 * p[i + 1][k] - p[i + 2][k]) * t * t
                        + (3 * p[i][k] - p[i - 1][k] - 3 * p[i + 1][k] + p[i + 2][k]) * t ** 3) for k in size])
    return out + [list(points[-1])]


# The leaning pair: the stouter one and its fork, then the one that leans out over the path.
PAIR_ROOT = Vector((-12.2, 44.0, 0.0))
PAIR_WOOD = [
    [(372, 345, 44.0, 72), (378, 285, 44.0, 62), (386, 255, 44.0, 54), (398, 215, 44.0, 46), (404, 180, 44.0, 42), (401, 150, 44.0, 36),
     (393, 118, 44.1, 27), (388, 80, 44.4, 20), (380, 20, 45.0, 13), (366, -40, 45.8, 5)],
    [(404, 172, 44.0, 32), (428, 145, 43.8, 27), (450, 118, 43.5, 21), (466, 70, 43.1, 15), (486, 15, 42.6, 9),
     (500, -30, 42.2, 4)],
    [(442, 130, 43.6, 14), (462, 124, 43.4, 10), (484, 112, 43.2, 5)],
    [(402, 160, 44.0, 20), (410, 125, 44.3, 17), (414, 80, 44.9, 13), (424, 20, 45.6, 7)],
    [(414, 340, 43.8, 40), (418, 285, 43.8, 35), (424, 255, 43.8, 30), (434, 218, 43.7, 25), (454, 184, 43.6, 23), (486, 166, 43.4, 21),
     (508, 146, 43.2, 17), (524, 118, 43.0, 13), (536, 70, 42.7, 9), (552, 20, 42.4, 4)],
    [(490, 163, 43.4, 13), (515, 153, 43.3, 11), (545, 149, 43.2, 7), (578, 147, 43.0, 3)],
]
PAIR_BEYOND = [
    [(-12.0, 44.2, 13.4, 0.6), (-12.8, 46.0, 15.4, 0.45), (-13.6, 47.8, 17.0, 0.15)],
    [(-12.2, 44.2, 13.8, 0.6), (-14.4, 44.2, 15.8, 0.4), (-16.0, 43.8, 17.0, 0.15)],
]
PAIR_ROOTS = [
    [(-12.4, 43.8, 9.9, 0.8), (-11.9, 43.3, 8.5, 0.65), (-11.5, 42.9, 7.7, 0.45), (-11.0, 42.8, 7.4, 0.3), (-10.5, 42.8, 7.1, 0.12)],
    [(-13.0, 43.7, 9.9, 0.8), (-13.4, 43.1, 8.8, 0.6), (-13.7, 42.5, 8.2, 0.4), (-13.9, 42.0, 7.6, 0.15)],
    [(-13.2, 44.1, 10.1, 0.7), (-14.2, 44.3, 9.4, 0.5), (-15.0, 44.4, 9.6, 0.3), (-15.7, 44.4, 9.4, 0.12)],
    [(-11.3, 43.7, 9.3, 0.6), (-10.6, 43.6, 8.0, 0.45), (-9.9, 43.7, 7.7, 0.3), (-9.3, 43.8, 7.3, 0.12)],
    [(-12.2, 44.4, 10.2, 0.8), (-11.8, 45.3, 9.2, 0.5), (-11.6, 46.2, 9.2, 0.2)],
]
PAIR_SHOWN = [
    (352, 92, 44.6, 2.0), (372, 60, 44.6, 2.4), (412, 72, 44.4, 2.2), (438, 66, 43.8, 2.0), (478, 92, 43.2, 1.8),
    (505, 72, 43.0, 2.2), (545, 92, 42.8, 2.2), (578, 118, 42.8, 1.9), (600, 138, 42.9, 1.5), (556, 134, 43.3, 1.4)]
PAIR_CROWN = [
    (-13.4, 45.4, 18.6, 5.0), (-11.2, 44.4, 19.6, 5.4), (-15.6, 44.0, 18.0, 4.4), (-9.0, 43.0, 18.6, 5.0),
    (-6.8, 42.2, 17.4, 4.2), (-13.4, 48.0, 17.8, 4.4), (-10.8, 41.8, 18.0, 4.2), (-9.4, 45.6, 18.0, 4.4),
    (-12.4, 42.6, 17.2, 3.8)]
# The row behind the bridge, left to right.
ROW_ROOT = Vector((-6.0, 50.0, 0.0))
ROW_WOOD = [
    [(366, 255, 49, 30), (362, 210, 49, 25), (350, 175, 49, 20), (341, 145, 49, 15), (339, 110, 49.2, 9), (334, 60, 49.6, 4)],
    [(355, 188, 49, 14), (359, 157, 49, 10), (361, 122, 49, 7), (368, 70, 48.8, 3)],
    [(498, 298, 48, 26), (505, 267, 48, 19), (515, 237, 48, 17), (527, 210, 48, 15), (542, 187, 47.8, 11),
     (552, 165, 47.6, 7), (560, 115, 47.2, 3)],
    [(521, 220, 48, 10), (523, 190, 48.2, 8), (521, 165, 48.4, 6), (516, 115, 48.8, 3)],
    [(538, 300, 50, 30), (552, 265, 50, 21), (567, 232, 50, 18), (576, 207, 50, 16), (581, 185, 50, 12),
     (579, 165, 50.2, 8), (574, 110, 50.8, 3)],
    [(570, 226, 50, 10), (561, 200, 49.8, 8), (555, 180, 49.6, 5), (546, 140, 49.2, 3)],
    [(670, 300, 50, 38), (660, 267, 50, 27), (647, 232, 50, 22), (639, 207, 50, 17), (631, 185, 50, 13),
     (628, 160, 50, 9), (622, 105, 50.2, 4)],
    [(652, 240, 50, 15), (655, 205, 50, 12), (653, 178, 50.2, 9), (659, 145, 50.5, 6), (668, 100, 51, 3)],
    [(634, 197, 50, 6), (622, 194, 49.7, 4), (608, 184, 49.4, 2)],
    [(698, 300, 50.5, 24), (696, 265, 50.5, 16), (694, 232, 50.5, 14), (689, 205, 50.5, 10), (685, 175, 50.6, 7), (682, 110, 51, 3)],
    [(768, 304, 50.5, 36), (759, 272, 50.5, 24), (751, 240, 50.5, 18), (744, 215, 50.5, 15), (736, 192, 50.5, 11),
     (732, 160, 50.6, 7), (727, 105, 51, 3)],
    [(749, 235, 50.5, 11), (751, 208, 50.4, 9), (756, 182, 50.2, 6), (766, 130, 49.8, 3)],
    [(744, 226, 50.5, 5), (734, 220, 50.2, 4), (719, 205, 49.9, 2)],
    [(779, 285, 53, 12), (777, 245, 53, 8), (775, 195, 53, 6), (774, 130, 53, 3)],
]
ROW_SHOWN = [(px, py, 48.4 + px % 3, 2.8) for py in (92, 128) for px in range(326, 800, 34) if not 380 < px < 480]
ROW_SHOWN += [(536, 160, 48, 1.6), (612, 158, 49, 1.8), (640, 150, 49, 1.8), (700, 160, 50, 1.9), (676, 176, 50, 1.3),
              (744, 156, 50, 1.8), (786, 172, 51, 1.7), (510, 182, 48, 1.4), (590, 162, 50, 1.4)]
ROW_CROWN = [(r, d + z % 2, z, 5.2) for r, d in ((-15.4, 49), (-8.6, 48), (-6.8, 50.4), (-4.6, 49.6), (-2.6, 51), (0.0, 50.4))
             for z in (17.6, 20.2)]
# Each tree: its file, its marks, how many sprays, the ground's height, and half how thick in metres
# wood has to be to spread at the foot.
TREES = [
    ("oak", ROOT, WOOD, BEYOND + ROOTS, SHOWN, CROWN, SPRAYS, 2.4, 1.0),
    ("leaning_oaks", PAIR_ROOT, PAIR_WOOD, PAIR_BEYOND + PAIR_ROOTS, PAIR_SHOWN, PAIR_CROWN, 1500, 8.4, 0.55),
    ("bridge_oaks", ROW_ROOT, ROW_WOOD, [], ROW_SHOWN, ROW_CROWN, 2400, 9.8, 0.4),
]

V, F, UV, COL = [], [], [], []


def tube(marks, sides, seed, root, ground, stout):
    line = curve(marks, 7)
    spots = [Vector(m[:3]) for m in line]
    side, along, rings = None, 0.0, []
    strips = max(1, round(marks[0][3] * 5))
    for i, p in enumerate(spots):
        way = (spots[min(i + 1, len(spots) - 1)] - spots[max(i - 1, 0)]).normalized()
        along += (p - spots[i - 1]).length if i else 0.0
        # The seam runs up the far side.
        side = Vector((0, 1, 0)) if side is None else side
        side = (side - way * side.dot(way)).normalized()
        over = way.cross(side)
        ring = []
        for k in range(sides + 1):
            turn = math.tau * (k % sides) / sides
            out = side * math.cos(turn) + over * math.sin(turn)
            thick = line[i][3]
            ridge = noise.noise(Vector((out.x * 3.4, out.y * 3.4, along * 0.22 + seed)))
            swell = noise.noise(Vector((out.x * 1.2, out.z * 1.2, along * 0.5 + seed + 40)))
            place = p + out * thick * (1 + 0.13 * ridge + 0.12 * swell)
            # The great trunks spread into ridges as they near the ground.
            if marks[0][3] > stout:
                foot = math.exp(-max(0.0, p.z - ground) / 1.3)
                place += out * thick * foot * (0.12 + 0.5 * max(0.0, math.cos(turn * 5 + seed)) ** 2)
            low = max(0.0, 1.0 - (place.z - ground - 0.2) / 2.2)
            V.append(place - root); UV.append((k / sides * strips, along * 0.42))
            COL.append((min(1.0, 0.72 + 0.28 * out.z + 0.16 * ridge) * (1 - 0.3 * low),
                        min(1.0, max(0.0, out.z) * 0.95 + low * 0.45), 0, 1))
            ring.append(len(V) - 1)
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        F.extend((a[k], a[k + 1], b[k + 1], b[k]) for k in range(sides))


def thing(name, verts, faces, uv=None, col=None):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([tuple(v) for v in verts], [], faces)
    if uv:
        layer = mesh.uv_layers.new(name="UVMap")
        for loop in mesh.loops:
            layer.data[loop.index].uv = uv[loop.vertex_index]
        paint = mesh.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        for i, c in enumerate(col):
            paint.data[i].color = c
        mesh.color_attributes.active_color = paint
    for poly in mesh.polygons:
        poly.use_smooth = uv is not None
    mat = bpy.data.materials.new(name); mat.use_nodes = True
    if uv:
        node = mat.node_tree.nodes.new("ShaderNodeVertexColor"); node.layer_name = "Col"
        mat.node_tree.links.new(node.outputs[0], mat.node_tree.nodes["Principled BSDF"].inputs[0])
    mesh.materials.append(mat)
    bpy.context.collection.objects.link(bpy.data.objects.new(name, mesh))


def grow(name, root, wood, unseen, shown, crown, count, ground, stout):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for made in (V, F, UV, COL):
        made.clear()
    for n, marks in enumerate(wood):
        sides = 28 if marks[0][3] * marks[0][2] / LONG > 1.4 else 14
        tube([seen(*m) for m in marks], sides, n * 7.0, root, ground, stout)
    for n, marks in enumerate(unseen):
        tube([(*m[:3], m[3] * 0.5) for m in marks], 12, 80 + n * 7.0, root, ground, stout)
    rnd = random.Random(1154)
    clumps = [(Vector(seen(px, py, ahead, 0)[:3]), across * 0.5, 1.15) for px, py, ahead, across in shown]
    clumps += [(Vector(c[:3]), c[3] * 0.5, 1.0) for c in crown]
    # Big clumps carry more, and those the painting shows are the fullest.
    share = [size * size * full for _at, size, full in clumps]
    sprays, corners = [], []
    for (at, size, _full), part in zip(clumps, share):
        for _ in range(max(6, round(count * part / sum(share)))):
            way = Vector((rnd.gauss(0, 1), rnd.gauss(0, 1), rnd.gauss(0.15, 1))).normalized()
            spot = at + Vector((way.x, way.y, way.z * 0.62)) * size * rnd.uniform(0.62, 1.05) - root
            a = way.orthogonal().normalized() * 0.02
            b = way.cross(a)
            n = len(corners)
            corners += [spot + a, spot - a * 0.5 + b * 0.87, spot - a * 0.5 - b * 0.87]
            sprays.append((n, n + 1, n + 2))
    thing("Wood", V, F, UV, COL)
    thing("Leaves", corners, sprays)
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB",
                              export_yup=True, export_apply=True, export_vertex_color="ACTIVE",
                              export_materials="EXPORT")
    print("OAK", name, "wood faces", len(F), "sprays", len(sprays))


for tree in TREES:
    grow(*tree)
