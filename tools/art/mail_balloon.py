"""Build the home waters mail balloon. Blender 4.4 -b -t 2 -P this_file -- output.glb"""
import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

bpy.ops.wm.read_factory_settings(use_empty=True)
out = Path(sys.argv[-1])
out.parent.mkdir(parents=True, exist_ok=True)
vertices, faces, colours = [], [], []
tau = math.tau
scarlet, linen, blue, gold = "c3422b", "ffdf9b", "175667", "faaa38"
rope, cane = "48263a", "be652a"


def point(r, angle, z):
    return Vector((r * math.cos(angle), r * math.sin(angle), z))


def quad(a, b, c, d, colour):
    i = len(vertices)
    vertices.extend((a, b, c, d))
    faces.append((i, i + 1, i + 2, i + 3))
    colours.append(colour)


def tube(a, b, radius, colour):
    axis = (b - a).normalized()
    side = axis.orthogonal().normalized() * radius
    up = axis.cross(side)
    offsets = [side * math.cos(i * tau / 6) + up * math.sin(i * tau / 6) for i in range(7)]
    for c, d in zip(offsets, offsets[1:]):
        quad(a + c, a + d, b + d, b + c, colour)


# Stitched gores with a pointed cream border below the equator.
profile = [(-9.6, 1.54), (-9, 1.62), (-8.8, 1.68), (-8, 2.04), (-6, 3.65),
           (-4, 5.35), (-3.72, 5.56), (-2.3, 6.55), (-2, 6.73), (0, 7.57),
           (2, 7.86), (3.95, 7.57), (5.85, 6.70), (7.18, 5.57), (7.48, 5.21),
           (8.52, 3.59), (9, 2.1), (9.18, 1.15), (9.22, 0.001)]


def gore(i, j):
    z, r = profile[j]
    puff = math.sin(math.pi * (i % 6) / 6)
    if j == 7:
        z += puff * 1.2
        r += puff * 0.55
    return point(r * (1 + puff * 0.041), tau * i / 96, z)


for i in range(96):
    panel = [scarlet, linen, scarlet, blue][i // 6 % 4]
    for j in range(len(profile) - 1):
        colour = {0: blue, 1: gold, 2: blue, 3: blue, 4: blue, 5: gold,
                  6: linen, 7: scarlet, 13: gold, 14: blue, 15: blue,
                  16: gold, 17: scarlet}.get(j, panel)
        quad(gore(i, j), gore(i + 1, j), gore(i + 1, j + 1), gore(i, j + 1), colour)
    if i % 6 == 0:
        for j in range(3, 16):
            tube(gore(i, j), gore(i, j + 1), 0.034, rope)
        tube(gore(i, 3), point(1.26, tau * i / 96, -13.42), 0.061, rope)

for i in range(16):
    a, b = tau * i / 16, tau * (i + 1) / 16
    for bottom, top, radius, colour in [(-15.1, -13.44, 1.26, cane),
                                        (-15.22, -14.94, 1.3, rope),
                                        (-13.67, -13.29, 1.39, rope),
                                        (-11.53, -11.16, 1.07, gold),
                                        (-11.16, -10.88, 1.04, rope)]:
        quad(point(radius, a, bottom), point(radius, b, bottom),
             point(radius, b, top), point(radius, a, top), colour)
    quad(point(1.28, b, -15.15), point(1.28, a, -15.15),
         point(0.001, a, -15.15), point(0.001, b, -15.15), rope)
    if i % 2 == 0:
        tube(point(1.26, a, -15.1), point(1.28, a, -13.38), 0.09, gold)
    if i % 4 == 0:
        tube(point(1.26, a, -13.4), point(1, a, -11.05), 0.09, rope)

mesh = bpy.data.meshes.new("Gores and wicker")
mesh.from_pydata(vertices, [], faces)
mesh.update()
col = mesh.color_attributes.new(name="Cloth", type="BYTE_COLOR", domain="CORNER")
for face, hex_rgb in zip(mesh.polygons, colours):
    rgb = tuple(n / 255.0 for n in bytes.fromhex(hex_rgb))
    for loop in face.loop_indices:
        col.data[loop].color_srgb = (*rgb, 1)
obj = bpy.data.objects.new("MailBalloon", mesh)
bpy.context.collection.objects.link(obj)
bpy.ops.export_scene.gltf(filepath=str(out), export_materials='NONE', export_vertex_color='ACTIVE',
                          export_active_vertex_color_when_no_material=True)
