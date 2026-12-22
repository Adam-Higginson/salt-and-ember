"""Pictures of whatever is in the scene, for judging by eye."""
import math

import bpy
from mathutils import Vector


def studio():
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE_NEXT"
    scene.eevee.taa_render_samples = 24
    scene.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("Studio")
    scene.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.62, 0.62, 0.68, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.75
    for turn, power, colour in (((52, 0, -38), 2.6, (1, 0.94, 0.85)), ((60, 0, 130), 1.2, (0.8, 0.88, 1))):
        sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
        sun.data.energy, sun.data.color, sun.data.angle = power, colour, 0.15
        sun.rotation_euler = [math.radians(t) for t in turn]
        scene.collection.objects.link(sun)
    camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    camera.data.lens = 85
    scene.collection.objects.link(camera)
    scene.camera = camera


def shoot(path, at, tall, turn=0, lift=0, size=(640, 720)):
    scene = bpy.context.scene
    camera = scene.camera
    a, b = math.radians(turn), math.radians(lift)
    far = tall / (2 * math.tan(camera.data.angle_y / 2)) if size[0] >= size[1] else \
        tall * size[0] / size[1] / (2 * math.tan(math.atan(18 * size[0] / size[1] / 85)))
    way = Vector((math.sin(a) * math.cos(b), -math.cos(a) * math.cos(b), math.sin(b)))
    camera.location = Vector(at) + way * tall * 85 / 36
    camera.rotation_euler = (-way).to_track_quat("-Z", "Y").to_euler()
    scene.render.resolution_x, scene.render.resolution_y = size
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
