"""The chain launcher (#873): a brass and wood pistol that fires a hook on a chain.

    blender -b --python tools/props/launcher.py -- OUT_FOLDER [--picture PICTURE.png]

Writes launcher.glb (its grip at the origin) and launcher_hook.glb (its bite at the origin),
both pointing along Godot's -Z.
With --picture it also photographs the two together, for a concept to approve.
"""

import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

TAU = math.tau
LOOKS = {}


def look(name, colour, metal=0.0, rough=0.5, second=None, scale=14.0, glow=0.0, stretch=(1, 1, 1)):
    """A painted-looking material: two colours broken up softly, darker in the hollows."""
    if name in LOOKS:
        return LOOKS[name]
    made = bpy.data.materials.new(name)
    made.use_nodes = True
    nodes, links = made.node_tree.nodes, made.node_tree.links
    skin = nodes["Principled BSDF"]
    skin.inputs["Base Color"].default_value = (*colour, 1)
    skin.inputs["Metallic"].default_value = metal
    skin.inputs["Roughness"].default_value = rough
    if glow:
        skin.inputs["Emission Color"].default_value = (*colour, 1)
        skin.inputs["Emission Strength"].default_value = glow
    if PICTURE and second:
        place = nodes.new("ShaderNodeTexCoord")
        size = nodes.new("ShaderNodeMapping")
        size.inputs["Scale"].default_value = stretch
        noise = nodes.new("ShaderNodeTexNoise")
        noise.inputs["Scale"].default_value = scale
        noise.inputs["Detail"].default_value = 5
        ramp = nodes.new("ShaderNodeValToRGB")
        ramp.color_ramp.elements[0].position = 0.36
        ramp.color_ramp.elements[1].position = 0.64
        ramp.color_ramp.elements[0].color = (*second, 1)
        ramp.color_ramp.elements[1].color = (*colour, 1)
        hollow = nodes.new("ShaderNodeAmbientOcclusion")
        hollow.inputs["Distance"].default_value = 0.03
        links.new(place.outputs["Object"], size.inputs["Vector"])
        links.new(size.outputs["Vector"], noise.inputs["Vector"])
        links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
        links.new(ramp.outputs["Color"], hollow.inputs["Color"])
        links.new(hollow.outputs["Color"], skin.inputs["Base Color"])
    LOOKS[name] = made
    return made


def brass():
    return look("Brass", (0.86, 0.45, 0.10), 0.85 if PICTURE else 0.2, 0.33, (0.42, 0.19, 0.05))


def copper():
    return look("Copper", (0.72, 0.22, 0.09), 0.85 if PICTURE else 0.2, 0.36, (0.35, 0.10, 0.05))


def wood():
    return look("Wood", (0.50, 0.21, 0.07), 0.0, 0.55, (0.24, 0.08, 0.025), 9, 0, (6, 1, 6))


def leather():
    return look("Leather", (0.27, 0.055, 0.035), 0.0, 0.75, (0.13, 0.025, 0.02), 30)


def iron():
    return look("Iron", (0.14, 0.16, 0.20), 0.8 if PICTURE else 0.3, 0.42, (0.05, 0.06, 0.09))


def ember():
    return look("Ember", (1.0, 0.16, 0.015), 0.0, 0.3, None, 1, 0.75)


def finish(name, made, material, smooth=True, bevel=0.0):
    thing = bpy.context.object
    thing.name = name
    thing.data.materials.append(material)
    if bevel:
        edge = thing.modifiers.new("Edge", "BEVEL")
        edge.width = bevel
        edge.segments = 2
    if smooth:
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(42))
    made.append(thing)
    return thing


# In these, x is across, y runs back from the muzzle (so -y is where it points), z is up.
def round_bar(made, name, material, y0, y1, r0, r1=None, x=0.0, z=0.0, sides=20, bevel=0.0):
    r1 = r0 if r1 is None else r1
    bpy.ops.mesh.primitive_cone_add(vertices=sides, radius1=r0, radius2=r1, depth=abs(y1 - y0),
                                    location=(x, (y0 + y1) / 2, z),
                                    rotation=(-math.pi / 2 if y1 > y0 else math.pi / 2, 0, 0))
    return finish(name, made, material, True, bevel)


def ring(made, name, material, at, around, thick, axis="y", sides=24):
    turn = {"y": (math.pi / 2, 0, 0), "x": (0, math.pi / 2, 0), "z": (0, 0, 0)}[axis]
    bpy.ops.mesh.primitive_torus_add(major_radius=around, minor_radius=thick, major_segments=sides,
                                     minor_segments=8, location=at, rotation=turn)
    return finish(name, made, material)


def disc(made, name, material, at, radius, width, sides=24, bevel=0.002):
    """A wheel facing sideways."""
    bpy.ops.mesh.primitive_cylinder_add(vertices=sides, radius=radius, depth=width, location=at,
                                        rotation=(0, math.pi / 2, 0))
    return finish(name, made, material, True, bevel)


def ball(made, name, material, at, radius, squash=(1, 1, 1)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=8, radius=radius, location=at)
    bpy.context.object.scale = squash
    return finish(name, made, material)


def sweep(made, name, material, points, sides=10):
    """A tube through (x, y, z, radius) points, smoothly."""
    curve = bpy.data.curves.new(name, "CURVE")
    curve.dimensions = "3D"
    curve.bevel_depth = 1.0
    curve.bevel_resolution = max(1, sides // 4)
    curve.resolution_u = 6
    curve.use_fill_caps = True
    line = curve.splines.new("BEZIER")
    line.bezier_points.add(len(points) - 1)
    for point, (x, y, z, r) in zip(line.bezier_points, points):
        point.co = (x, y, z)
        point.radius = r
        point.handle_left_type = point.handle_right_type = "AUTO"
    thing = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(thing)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = thing
    thing.select_set(True)
    bpy.ops.object.convert(target="MESH")
    return finish(name, made, material)


def link(made, name, at, length, width, wire, turn):
    """One link of chain lying along y."""
    bpy.ops.mesh.primitive_torus_add(major_radius=width / 2, minor_radius=wire, major_segments=14,
                                     minor_segments=6)
    thing = finish(name, made, iron())
    for corner in thing.data.vertices:
        corner.co.y += math.copysign((length - width) / 2, corner.co.y)
    thing.matrix_world = Matrix.Translation(at) @ Matrix.Rotation(turn, 4, "Y")
    return thing


def launcher():
    """The gun, its grip's middle at the origin and its bore 0.075 above."""
    made = []
    bore = 0.075
    # A fat pistol grip, raked back, bound in leather, with a brass butt.
    sweep(made, "Grip", wood(), [(0, -0.012, 0.055, 0.024), (0, 0.004, 0.0, 0.021),
                                 (0, 0.030, -0.055, 0.025)], 14)
    for i in range(6):
        t = i / 5
        ring(made, "Binding", leather(), (0, -0.004 + 0.022 * t, 0.026 - 0.058 * t), 0.0215, 0.0062,
             "z", 16).rotation_euler.x = 0.38
    ball(made, "Butt", brass(), (0, 0.034, -0.066), 0.030, (1, 1, 0.7))
    # The stock and the barrel it cradles.
    sweep(made, "Stock", wood(), [(0, 0.085, bore + 0.012, 0.020), (0, 0.045, bore - 0.008, 0.034),
                                  (0, -0.03, bore - 0.016, 0.034), (0, -0.115, bore - 0.014, 0.025)], 16)
    round_bar(made, "Barrel", brass(), 0.02, -0.165, 0.027, 0.025, z=bore + 0.006)
    round_bar(made, "Muzzle", brass(), -0.160, -0.205, 0.028, 0.044, z=bore + 0.006, bevel=0.002)
    ring(made, "Lip", copper(), (0, -0.205, bore + 0.006), 0.041, 0.0075)
    ring(made, "Ember", ember(), (0, -0.164, bore + 0.006), 0.0285, 0.0062)
    round_bar(made, "Bore", iron(), -0.200, -0.2055, 0.034, z=bore + 0.006)
    for y in (-0.062, -0.122):
        ring(made, "Band", copper(), (0, y, bore + 0.004), 0.029, 0.0055)
    # The drum the chain runs out of, fat and low on the near side, with its crank.
    middle = (0.0, -0.002, bore + 0.052)
    disc(made, "Drum", iron(), middle, 0.046, 0.052)
    for x in (-0.031, 0.031):
        disc(made, "Cheek", brass(), (x, middle[1], middle[2]), 0.060, 0.010, 28)
        ring(made, "Rim", copper(), (x, middle[1], middle[2]), 0.058, 0.006, "x", 28)
        ball(made, "Hub", ember() if x < 0 else brass(), (x * 1.25, middle[1], middle[2]), 0.017,
             (0.6, 1, 1))
        for i in range(6):
            turn = TAU * i / 6
            ball(made, "Rivet", copper(), (x * 1.19, middle[1] + 0.040 * math.cos(turn),
                                           middle[2] + 0.040 * math.sin(turn)), 0.0062)
    for i in range(12):
        turn = TAU * i / 12
        coil = link(made, "Wound", (0, middle[1] + 0.052 * math.cos(turn),
                                    middle[2] + 0.052 * math.sin(turn)), 0.034, 0.021, 0.0042, 0)
        coil.matrix_world = Matrix.Translation(coil.location) @ Matrix.Rotation(
            turn + math.pi / 2, 4, "X") @ Matrix.Rotation(math.pi / 2 * (i % 2), 4, "Y")
    sweep(made, "Crank", copper(), [(0.036, middle[1], middle[2], 0.006), (0.052, middle[1] + 0.005,
          middle[2], 0.006), (0.055, middle[1] + 0.05, middle[2] + 0.008, 0.006)], 8)
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.010, depth=0.034, location=(
        0.074, middle[1] + 0.05, middle[2] + 0.008), rotation=(0, math.pi / 2, 0))
    finish("Handle", made, wood(), True, 0.003)
    # Steam: a little boiler under the barrel, its pipe, and a gauge at the back.
    round_bar(made, "Boiler", copper(), -0.045, -0.135, 0.0185, z=bore - 0.043, bevel=0.004)
    for y in (-0.045, -0.135):
        ball(made, "Cap", brass(), (0, y, bore - 0.043), 0.0185, (1, 0.6, 1))
    sweep(made, "Pipe", copper(), [(-0.012, -0.125, bore - 0.038, 0.0055), (-0.040, -0.135, bore - 0.016,
          0.0055), (-0.036, -0.15, bore + 0.018, 0.0055), (-0.014, -0.152, bore + 0.030, 0.0055)], 8)
    round_bar(made, "Gauge", brass(), 0.085, 0.066, 0.021, z=bore + 0.040, bevel=0.002)
    round_bar(made, "Dial", look("Dial", (0.93, 0.80, 0.55), 0, 0.4), 0.0868, 0.080, 0.0165, z=bore + 0.040)
    sweep(made, "Needle", ember(), [(-0.002, 0.088, bore + 0.036, 0.0018), (0.008, 0.088, bore + 0.050,
          0.0012)], 4)
    # The trigger and its guard.
    sweep(made, "Guard", brass(), [(0, -0.030, bore - 0.038, 0.0052), (0, -0.062, bore - 0.072, 0.0052),
          (0, -0.040, bore - 0.098, 0.0052), (0, -0.004, bore - 0.092, 0.0052)], 8)
    sweep(made, "Trigger", iron(), [(0, -0.034, bore - 0.040, 0.005), (0, -0.038, bore - 0.062, 0.0045),
                                    (0, -0.046, bore - 0.076, 0.0035)], 8)
    return made


def hook():
    """Three blunt claws on a shaft, the bite at the origin and the shaft running back."""
    made = []
    sweep(made, "Shaft", iron(), [(0, 0.005, 0, 0.015), (0, 0.05, 0, 0.012), (0, 0.10, 0, 0.012)], 12)
    ball(made, "Nose", iron(), (0, 0.0, 0), 0.019, (1, 1.35, 1))
    ring(made, "Collar", brass(), (0, 0.028, 0), 0.0165, 0.0075)
    ring(made, "Collar", copper(), (0, 0.082, 0), 0.0145, 0.0055)
    ring(made, "Eye", iron(), (0, 0.112, 0), 0.015, 0.0055, "x", 16)
    for i in range(3):
        turn = TAU * i / 3 + math.pi / 2
        c, s = math.cos(turn), math.sin(turn)
        sweep(made, "Claw", iron(), [(c * r, y, s * r, w) for r, y, w in (
            (0.008, 0.012, 0.0115), (0.048, 0.000, 0.0115), (0.078, 0.034, 0.0095),
            (0.080, 0.070, 0.0055))], 10)
    return made


def joined(made, name):
    bpy.ops.object.select_all(action="DESELECT")
    for thing in made:
        thing.select_set(True)
    bpy.context.view_layer.objects.active = made[0]
    bpy.ops.object.convert(target="MESH")
    bpy.ops.object.join()
    whole = bpy.context.object
    whole.name = name
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return whole


def save(whole, out, name):
    bpy.ops.object.select_all(action="DESELECT")
    whole.select_set(True)
    # -Y here is Godot's +Z. Half a turn makes it point along -Z.
    whole.matrix_world = Matrix.Rotation(math.pi, 4, "Z")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(out, name + ".glb"), use_selection=True,
                              export_format="GLB", export_yup=True)
    print(name, "faces", len(whole.data.polygons))


def lamp(kind, at, power, size, colour):
    light = bpy.data.lights.new("Lamp", "AREA")
    light.energy, light.size, light.color = power, size, colour
    thing = bpy.data.objects.new("Lamp", light)
    thing.location = at
    thing.rotation_euler = (Vector((0, -0.06, 0.06)) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.collection.objects.link(thing)


def photograph(path, claw):
    claw.location = (0, -0.305, 0.081)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 96
    scene.cycles.use_denoising = True
    scene.render.resolution_x = scene.render.resolution_y = 1400
    scene.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("World")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.72, 0.74, 0.76, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.75
    scene.world = world
    lamp("AREA", (-0.7, -0.6, 0.9), 9, 0.8, (1, 0.94, 0.85))
    lamp("AREA", (-0.9, 0.6, 0.2), 4, 0.9, (0.85, 0.92, 1))
    lamp("AREA", (0.5, 0.4, 0.8), 5, 0.6, (1, 0.9, 0.8))
    camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    camera.data.lens = 80
    scene.collection.objects.link(camera)
    scene.camera = camera
    middle = Vector((0, -0.115, 0.055))
    for name, at in (("", (-0.95, -0.38, 0.36)), ("_back", (0.85, 0.62, 0.36))):
        camera.location = middle + Vector(at)
        camera.rotation_euler = (middle - camera.location).to_track_quat("-Z", "Y").to_euler()
        root, end = os.path.splitext(path)
        scene.render.filepath = os.path.abspath(root + name + end)
        bpy.ops.render.render(write_still=True)


WORDS = sys.argv[sys.argv.index("--") + 1:]
PICTURE = WORDS[WORDS.index("--picture") + 1] if "--picture" in WORDS else ""
bpy.ops.wm.read_factory_settings(use_empty=True)
gun, claw = joined(launcher(), "Launcher"), joined(hook(), "Hook")
if PICTURE:
    photograph(PICTURE, claw)
else:
    os.makedirs(WORDS[0], exist_ok=True)
    save(gun, WORDS[0], "launcher")
    save(claw, WORDS[0], "launcher_hook")
