"""blender -b --factory-startup -P tools/anim/leaf_grip.py
Original curled seed toes in CopperLeaf mesh space. Attach at identity.
"""
from pathlib import Path

import bpy

OUT = Path(__file__).resolve().parents[2] / "assets/placeholder/anims/first_voyage/leaf_grip.glb"
bpy.ops.wm.read_factory_settings(use_empty=True)


def paint(name, color):
    material = bpy.data.materials.new(name)
    material.diffuse_color = (*color, 1)
    material.roughness = .81
    return material


umber = paint("Roast chestnut", (.185, .042, .012))
gold = paint("Toasted tips", (.345, .096, .021))


def curl(name, base, keys, color):
    curve = bpy.data.curves.new(name, 'CURVE')
    curve.dimensions = '3D'
    curve.resolution_u = 4
    curve.bevel_depth = .01
    curve.bevel_resolution = 3
    curve.use_fill_caps = True
    spline = curve.splines.new('BEZIER')
    spline.bezier_points.add(len(keys)-1)
    for point, (outward, inward, radius) in zip(spline.bezier_points, keys):
        x, y, z = base
        point.co = (x, -z - inward, y + outward)
        point.radius = radius
        point.handle_left_type = point.handle_right_type = 'AUTO'
    obj = bpy.data.objects.new(name, curve)
    bpy.context.scene.collection.objects.link(obj)
    curve.materials.append(color)
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


# Sampled local rim positions along CopperLeaf. The right edge slopes sharply.
for hand, rim in enumerate([
    [(-.0828, .03003, -.12082), (-.0621, .02888, -.12350), (-.0414, .02722, -.12254)],
    [(.0414, .02152, -.09276), (.0621, .02014, -.08188), (.0828, .01798, -.07075)],
]):
    curl(f"Palm{hand}", rim[1], [(-.107, .021, .9), (-.075, .015, 1.85),
                                 (-.036, .01, 2.32), (-.014, .006, 1.3)], umber)
    for i, base in enumerate(rim):
        reach = [.021, .027, .019][i]
        curl(f"Toe{hand}_{i}", base, [
            (-.043, .013, .35), (-.028, .006, 1.1), (-.012, -.008, 1.22),
            (.004, -.012, 1.16), (.016, -.005, 1.08), (.021, reach*.65, .95),
            (.019, reach, .66), (.017, reach+.003, .12)], gold)

bpy.ops.object.convert(target='MESH')
bpy.ops.object.join()
bpy.ops.object.shade_smooth()
mesh = bpy.context.object
mesh.name = "LeafGrip"
mesh.data.calc_loop_triangles()
print("Triangles:", len(mesh.data.loop_triangles))
bpy.ops.export_scene.gltf(filepath=str(OUT), export_format='GLB', export_animations=False)
