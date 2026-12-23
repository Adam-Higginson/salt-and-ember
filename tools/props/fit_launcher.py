"""Makes the generated chain launcher ready for the game (#873).

    blender -b --python tools/props/fit_launcher.py -- SOURCE.fbx OUT_FOLDER

Cuts the hook off at the muzzle, so it can fly, slims the handle and its trigger guard to a
child's hand, and gives back the crank and the gauge's dial, which the picture it was made
from didn't show. Writes launcher.glb (its grip at the origin) and launcher_hook.glb (its
bite at the origin), both pointing along Godot's -Z, like the greybox ones
tools/props/launcher.py makes.
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

# All in the source's own space, where the whole thing is 1 long and points along +y.
SIZE = 0.41
GRIP = Vector((0, -0.330, 0.218))
BITE = Vector((0, 0.465, 0.411))
CUT = 0.222
GUARD = 0.58  # and how deep to leave the trigger guard, so three fingers fit under it
HANDLE = 0.60  # how thick to leave the handle, as a share of how it came
DRUM = Vector((0, -0.282, 0.521))
GAUGE = Vector((0, -0.5, 0.496))


def flat(name, colour):
    made = bpy.data.materials.new(name)
    made.use_nodes = True
    skin = made.node_tree.nodes["Principled BSDF"]
    skin.inputs["Base Color"].default_value = (*colour, 1)
    skin.inputs["Roughness"].default_value = 0.7
    return made


def keep(source, name, front):
    """The half of the model in front of the cut, or behind it, closed over."""
    half = source.copy()
    half.data = source.data.copy()
    half.name = name
    bpy.context.collection.objects.link(half)
    mesh = bmesh.new()
    mesh.from_mesh(half.data)
    whole = mesh.verts[:] + mesh.edges[:] + mesh.faces[:]
    done = bmesh.ops.bisect_plane(mesh, geom=whole, plane_co=(0, CUT, 0), plane_no=(0, 1, 0),
                                  clear_inner=front, clear_outer=not front)
    rim = [edge for edge in done["geom_cut"] if isinstance(edge, bmesh.types.BMEdge)]
    bmesh.ops.holes_fill(mesh, edges=rim, sides=0)
    mesh.to_mesh(half.data)
    mesh.free()
    return half


def bar(name, material, a, b, radius, sides=12):
    way = b - a
    bpy.ops.mesh.primitive_cylinder_add(vertices=sides, radius=radius, depth=way.length,
                                        location=(a + b) / 2,
                                        rotation=way.to_track_quat("Z", "Y").to_euler())
    thing = bpy.context.object
    thing.name = name
    thing.data.materials.append(material)
    edge = thing.modifiers.new("Edge", "BEVEL")
    edge.width, edge.segments = radius * 0.3, 2
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(45))
    return thing


def fittings():
    copper, wood = flat("Copper", (0.45, 0.13, 0.06)), flat("Wood", (0.36, 0.15, 0.06))
    cream, ember = flat("Dial", (0.86, 0.72, 0.46)), flat("Ember", (0.95, 0.18, 0.02))
    out, end = Vector((0.128, 0, 0)), Vector((0.128, -0.105, 0.02))
    ahead = Vector((0.085, 0, 0))
    back = Vector((0, -0.008, 0))
    return [
        bar("Axle", copper, DRUM + Vector((0.09, 0, 0)), DRUM + out + Vector((0.012, 0, 0)), 0.020),
        bar("Arm", copper, DRUM + out, DRUM + end, 0.014),
        bar("Handle", wood, DRUM + end - Vector((0.008, 0, 0)), DRUM + end + ahead, 0.026),
        bar("Dial", cream, GAUGE + Vector((0, 0.01, 0)), GAUGE + back, 0.042, 24),
        bar("Needle", ember, GAUGE + back * 1.4 + Vector((0.012, 0, -0.012)),
            GAUGE + back * 1.4 + Vector((-0.020, 0, 0.024)), 0.005, 6),
    ]


def slim(gun):
    """The handle, made to fit a child's hand: as thick as it came, no finger went round it."""
    for vertex in gun.data.vertices:
        at = (vertex.co - GRIP) * SIZE
        # The handle leans, its foot behind its head, and the trigger stays as it is.
        middle = 0.003 + at.z * 0.30
        if at.z > 0.022:
            continue
        if at.y - middle > 0.0315:
            vertex.co.z = GRIP.z + (0.022 + (at.z - 0.022) * GUARD) / SIZE
            continue
        top = min(1.0, max(0.0, (at.z - 0.008) / 0.014))
        foot = min(1.0, max(0.0, (-0.058 - at.z) / 0.014))
        thin = HANDLE + (1.0 - HANDLE) * max(top, foot * 0.55)
        vertex.co.x = GRIP.x + at.x * thin / SIZE
        vertex.co.y = GRIP.y + (middle + (at.y - middle) * thin) / SIZE


def save(things, middle, path):
    bpy.ops.object.select_all(action="DESELECT")
    for thing in things:
        thing.select_set(True)
    bpy.context.view_layer.objects.active = things[0]
    bpy.ops.object.convert(target="MESH")
    bpy.ops.object.join()
    whole = bpy.context.object
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    whole.data.transform(Matrix.Scale(SIZE, 4) @ Matrix.Translation(-middle))
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_format="GLB",
                              export_yup=True)
    print(os.path.basename(path), "faces", len(whole.data.polygons),
          [tuple(round(n, 3) for n in corner) for corner in (whole.bound_box[0], whole.bound_box[6])])


source_path, out = sys.argv[sys.argv.index("--") + 1:]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=source_path)
source = next(thing for thing in bpy.data.objects if thing.type == "MESH")
source.data.transform(source.matrix_world)
source.parent = None
source.matrix_world = Matrix.Identity(4)
gun, hook = keep(source, "Launcher", False), keep(source, "Hook", True)
bpy.data.objects.remove(source)
slim(gun)
save([gun] + fittings(), GRIP, os.path.join(out, "launcher.glb"))
save([hook], BITE, os.path.join(out, "launcher_hook.glb"))
