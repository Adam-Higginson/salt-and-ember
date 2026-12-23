"""Tom's landing net (#873): an ash pole, a bent hoop and a knotted bag.

    blender -b --python tools/props/net.py -- OUT_FOLDER

Writes net.glb: the back hand's grip at the origin, the pole along Godot's -Z, the hoop's
middle 1.25 m out and the bag hanging below it.
"""

import math
import os
import sys

import bpy
from mathutils import Vector

TAU = math.tau
HOOP = 1.25  # how far out the middle of the hoop is, in metres
ROUND = 0.25  # the hoop's radius
DEEP = 0.36  # how far the bag hangs


def look(name, colour, rough=0.75):
    made = bpy.data.materials.new(name)
    made.use_nodes = True
    skin = made.node_tree.nodes["Principled BSDF"]
    skin.inputs["Base Color"].default_value = (*colour, 1)
    skin.inputs["Roughness"].default_value = rough
    return made


def tube(name, material, points, radii, sides=8, closed=False):
    """A round bar through the points."""
    verts, faces = [], []
    many = len(points)
    for i, point in enumerate(points):
        before = points[(i - 1) % many] if closed else points[max(i - 1, 0)]
        after = points[(i + 1) % many] if closed else points[min(i + 1, many - 1)]
        way = (after - before).normalized()
        side = way.cross(Vector((0, 0, 1)) if abs(way.z) < 0.9 else Vector((1, 0, 0))).normalized()
        up = side.cross(way)
        radius = radii[i] if isinstance(radii, list) else radii
        for s in range(sides):
            turn = TAU * s / sides
            verts.append(point + (side * math.cos(turn) + up * math.sin(turn)) * radius)
    for i in range(many if closed else many - 1):
        a, b = i * sides, ((i + 1) % many) * sides
        for s in range(sides):
            n = (s + 1) % sides
            faces.append((a + s, a + n, b + n, b + s))
    if not closed:
        faces.append(tuple(reversed(range(sides))))
        faces.append(tuple(range((many - 1) * sides, many * sides)))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.materials.append(material)
    for face in mesh.polygons:
        face.use_smooth = True
    part = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(part)
    return part


def bag_point(turn, down):
    """A place on the bag: `down` 0 at the hoop, 1 at the bottom, trailing back a little."""
    wide = ROUND * math.cos(down * math.pi / 2) ** 0.55
    return Vector((math.cos(turn) * wide, HOOP + math.sin(turn) * wide - 0.05 * down,
                   -DEEP * math.sin(down * math.pi / 2)))


def main():
    out = os.path.abspath(sys.argv[sys.argv.index("--") + 1])
    os.makedirs(out, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    ash = look("Ash", (0.62, 0.36, 0.15))
    bound = look("Binding", (0.60, 0.10, 0.05))
    bent = look("Hoop", (0.40, 0.20, 0.08))
    twine = look("Twine", (0.80, 0.66, 0.40), 0.9)
    # Blender's +Y comes out as Godot's -Z.
    parts = [tube("Pole", ash, [Vector((0, y, 0.004 * math.sin(y * 5)))
                                for y in (-0.22, -0.2, 0, 0.3, 0.6, 0.98, 1.0)],
                  [0.012, 0.019, 0.017, 0.016, 0.015, 0.014, 0.012])]
    for y in (-0.10, 0.42, 0.95):
        parts.append(tube("Bind%d" % (y * 100), bound,
                          [Vector((0, y, 0)), Vector((0, y + 0.07, 0))], 0.0205))
    parts.append(tube("Hoop", bent, [Vector((math.cos(TAU * i / 32) * ROUND,
                                             HOOP + math.sin(TAU * i / 32) * ROUND, 0))
                                     for i in range(32)], 0.012, closed=True))
    # The knots run in diamonds, one way round and the other.
    for i in range(16):
        for way in (-1, 1):
            parts.append(tube("Twine", twine,
                              [bag_point(TAU * (i + way * s * 0.35) / 16, s / 9)
                               for s in range(10)], 0.0038, sides=4))
    bpy.ops.object.select_all(action="DESELECT")
    for part in parts:
        part.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    parts[0].name = "Net"
    bpy.ops.export_scene.gltf(filepath=os.path.join(out, "net.glb"), use_selection=True,
                              export_format="GLB", export_yup=True)


main()
