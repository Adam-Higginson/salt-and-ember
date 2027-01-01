"""Photographs a model from all sides, for judging it before and after rigging.

    blender -b --factory-startup -P tools/character/watch/look.py -- MODEL OUT.png [x,y,z,radius,turn,pitch ...]

MODEL is a .blend, .fbx or .glb. Without views it draws the front, a three-quarter, the side and the
back of the whole thing. A view is a middle point in metres, half the height seen, and the camera's
turn and pitch in degrees (0 is the front, which is -Y; 90 is the model's left). GRID=0.02 in the
environment rules lines that far apart, counted from the middle point, to read places off."""
import math
import os
import sys

import bpy
from mathutils import Vector

ARGS = sys.argv[sys.argv.index("--") + 1:]
VIEWS = []
COLOUR = "TEXTURE"


def load(path):
    if path.endswith(".blend"):
        bpy.ops.wm.open_mainfile(filepath=path)
        return
    bpy.ops.wm.read_factory_settings(use_empty=True)
    if path.endswith(".fbx"):
        bpy.ops.import_scene.fbx(filepath=path)
    else:
        bpy.ops.import_scene.gltf(filepath=path)


def views_of(meshes):
    low = Vector((1e9,) * 3)
    high = -low
    for o in meshes:
        for c in o.bound_box:
            w = o.matrix_world @ Vector(c)
            low = Vector(map(min, low, w))
            high = Vector(map(max, high, w))
    mid = (low + high) / 2
    r = max(high - low) * 0.53
    return [(*mid, r, turn, 0) for turn in (0, 40, 90, 180)]


def shoot(out, views, size=700, flat=True):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    shade = scene.display.shading
    shade.light = "STUDIO"
    shade.color_type = COLOUR
    shade.show_cavity = True
    scene.display.render_aa = "8"
    scene.view_settings.view_transform = "Standard"
    scene.render.resolution_x = scene.render.resolution_y = size
    scene.render.film_transparent = False
    world = bpy.data.worlds.new("w")
    scene.world = world
    world.color = (0.55, 0.55, 0.55)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    cam.data.type = "ORTHO"
    cam.data.clip_end = 100
    shots = []
    for k, (x, y, z, r, turn, pitch) in enumerate(views):
        t, p = math.radians(turn), math.radians(pitch)
        away = Vector((math.sin(t) * math.cos(p), -math.cos(t) * math.cos(p), math.sin(p)))
        cam.location = Vector((x, y, z)) + away * 8
        cam.rotation_euler = (-away).to_track_quat("-Z", "Y").to_euler()
        cam.data.ortho_scale = r * 2
        path = f"{out}.{k}.png"
        scene.render.filepath = path
        bpy.ops.render.render(write_still=True)
        shots.append(path)
    join(shots, out, size)


def join(shots, out, size):
    import numpy as np
    across = min(4, len(shots))
    down = math.ceil(len(shots) / across)
    sheet = np.ones((down * size, across * size, 4), dtype=np.float32)
    for k, path in enumerate(shots):
        img = bpy.data.images.load(path)
        px = np.empty(size * size * 4, dtype=np.float32)
        img.pixels.foreach_get(px)
        px = px.reshape(size, size, 4)
        gap = float(os.environ.get("GRID", 0)) * size / (2 * VIEWS[k][3])
        if gap > 4:
            for n in range(-int(size / 2 / gap), int(size / 2 / gap) + 1):
                at = min(size - 1, int(size / 2 + n * gap))
                tint = (1, 0, 0, 1) if n == 0 else (1, 1, 0, 1) if n % 5 == 0 else (0, 0, 0, 1)
                px[at, :] = px[at, :] * 0.5 + np.array(tint) * 0.5
                px[:, at] = px[:, at] * 0.5 + np.array(tint) * 0.5
        row = down - 1 - k // across
        col = k % across
        sheet[row * size:(row + 1) * size, col * size:(col + 1) * size] = px
        os.remove(path)
    img = bpy.data.images.new("sheet", across * size, down * size)
    img.pixels.foreach_set(sheet.ravel())
    img.filepath_raw = out
    img.file_format = "PNG"
    img.save()


if __name__ == "__main__":
    load(ARGS[0])
    meshes = [o for o in bpy.data.objects if o.type == "MESH" and not o.hide_render]
    for o in meshes:
        print("MESH", o.name, len(o.data.vertices), len(o.data.polygons), tuple(round(d, 3) for d in o.dimensions))
    views = [tuple(float(n) for n in a.split(",")) for a in ARGS[2:]] or views_of(meshes)
    VIEWS.extend(views)
    shoot(ARGS[1], views)
