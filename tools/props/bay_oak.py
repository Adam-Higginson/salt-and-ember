"""The giant oak at the edge of the woodland bay (#1154): our own model, made in Blender.

Two trunks fork from one root, traced from the bay's painting. A mark (px, py, ahead, wide) is a
place in the 1536 by 1024 painting, how many metres in front of the painter it stands, and how many
pixels wide the wood is there: so from the painter's spot the tree has the painting's own outline.
What the painting's edge cuts off is ours.

    "C:/Program Files/Blender Foundation/Blender 4.4/blender.exe" -b --python tools/props/bay_oak.py

Writes assets/placeholder/bay/oak.glb, in metres, standing at ROOT with heights above the sea. Wood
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


V, F, UV, COL = [], [], [], []


def tube(marks, sides, seed):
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
            if marks[0][3] > 1.0:
                foot = math.exp(-max(0.0, p.z - 2.4) / 1.3)
                place += out * thick * foot * (0.12 + 0.5 * max(0.0, math.cos(turn * 5 + seed)) ** 2)
            low = max(0.0, 1.0 - (place.z - 2.6) / 2.2)
            V.append(place - ROOT); UV.append((k / sides * strips, along * 0.42))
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


bpy.ops.wm.read_factory_settings(use_empty=True)
for n, marks in enumerate(WOOD):
    tube([seen(*m) for m in marks], 28 if marks[0][3] > 100 else 14, n * 7.0)
for n, marks in enumerate(BEYOND + ROOTS):
    tube([(*m[:3], m[3] * 0.5) for m in marks], 12, 80 + n * 7.0)
rnd = random.Random(1154)
clumps = []
for px, py, ahead, across in SHOWN:
    m = seen(px, py, ahead, 0)
    clumps.append((Vector(m[:3]), across * 0.5, 1.15))
clumps += [(Vector(c[:3]), c[3] * 0.5, 1.0) for c in CROWN]
# Big clumps carry more, and those the painting shows are the fullest.
share = [size * size * full for _at, size, full in clumps]
sprays, corners = [], []
for (at, size, _full), part in zip(clumps, share):
    for _ in range(max(6, round(SPRAYS * part / sum(share)))):
        way = Vector((rnd.gauss(0, 1), rnd.gauss(0, 1), rnd.gauss(0.15, 1))).normalized()
        spot = at + Vector((way.x, way.y, way.z * 0.62)) * size * rnd.uniform(0.62, 1.05) - ROOT
        a = way.orthogonal().normalized() * 0.02
        b = way.cross(a)
        n = len(corners)
        corners += [spot + a, spot - a * 0.5 + b * 0.87, spot - a * 0.5 - b * 0.87]
        sprays.append((n, n + 1, n + 2))
thing("Wood", V, F, UV, COL)
thing("Leaves", corners, sprays)
os.makedirs(OUT, exist_ok=True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "oak.glb"), export_format="GLB", export_yup=True,
                          export_apply=True, export_vertex_color="ACTIVE", export_materials="EXPORT")
print("OAK wood faces", len(F), "sprays", len(sprays))
