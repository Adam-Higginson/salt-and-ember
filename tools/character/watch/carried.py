"""Finishes the two things the Watch carry that came from Tripo Studio: Commander Sarr's cap and Wilf's satchel.

    blender -b --factory-startup -P tools/character/watch/carried.py

Brings each to its real size and a sensible number of faces, with its front facing +Z in the game. The cap
is brought down to the coats' navy and given the Watch's badge: a gold lighthouse under an arch. Writes
model.glb and an editable src/model.blend in each one's private folder."""
import math
import os

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

HOME = os.path.join(os.getcwd(), "assets", "third_party", "tripo")
GOLD = (0.62, 0.36, 0.09, 1)


def bring(name, faces):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    folder = os.path.join(HOME, "watch_" + name)
    bpy.ops.import_scene.fbx(filepath=os.path.join(folder, "src", name + ".fbx"))
    obj = next(o for o in bpy.context.scene.objects if o.type == "MESH")
    # Tripo's front is +X; Blender's -Y is the game's +Z.
    obj.data.transform(Matrix.Rotation(-math.pi / 2, 4, "Z") @ obj.matrix_world)
    obj.parent, obj.matrix_world = None, Matrix()
    for other in list(bpy.data.objects):
        if other != obj:
            bpy.data.objects.remove(other)
    obj.name = obj.data.name = name.capitalize()
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.remove_doubles(threshold=1e-5)
    bpy.ops.object.mode_set(mode="OBJECT")
    thin = obj.modifiers.new("Thin", "DECIMATE")
    thin.ratio = faces / len(obj.data.polygons)
    bpy.ops.object.modifier_apply(modifier=thin.name)
    bpy.ops.object.shade_smooth()
    image = bpy.data.images.load(os.path.join(folder, "src", name + "_basecolor.jpg"))
    image.scale(1024, 1024)
    paint = bpy.data.materials.new(name.capitalize())
    paint.use_nodes = True
    shade = paint.node_tree.nodes["Principled BSDF"]
    shade.inputs["Roughness"].default_value = 0.85
    picture = paint.node_tree.nodes.new("ShaderNodeTexImage")
    picture.image = image
    paint.node_tree.links.new(picture.outputs[0], shade.inputs["Base Color"])
    obj.data.materials.clear()
    obj.data.materials.append(paint)
    return obj, image, folder


def size(obj, scale):
    obj.data.transform(Matrix.Diagonal((*scale, 1)))
    spots = np.array([v.co for v in obj.data.vertices])
    low, high = spots.min(0), spots.max(0)
    obj.data.transform(Matrix.Translation((-(low[0] + high[0]) / 2, -(low[1] + high[1]) / 2, -low[2])))
    print(obj.name, "is", (high - low).round(3), "with", len(obj.data.polygons), "faces")


def save(obj, folder):
    for image in bpy.data.images:
        if image.size[0]:
            image.pack()
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(folder, "src", "model.blend"), compress=True)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(folder, "model.glb"), use_selection=True,
            export_image_format="JPEG", export_jpeg_quality=90)


def navy(image):
    """Takes the bright blue of the cloth down to the coats' navy and leaves the gold and the peak alone."""
    pixels = np.empty(len(image.pixels), np.float32)
    image.pixels.foreach_get(pixels)
    pixels = pixels.reshape(-1, 4)
    red, green, blue = pixels[:, 0], pixels[:, 1], pixels[:, 2]
    cloth = np.clip((blue - np.maximum(red, green) - 0.06) / 0.12, 0, 1)[:, None]
    light = pixels[:, :3].mean(1, keepdims=True)
    dark = light * np.array([[0.50, 0.68, 1.12]])
    pixels[:, :3] = pixels[:, :3] * (1 - cloth) + dark * cloth
    image.pixels.foreach_set(pixels.ravel())
    image.update()


def badge():
    """The lighthouse under its arch, 1 unit tall, facing -Y and standing proud of y = 0."""
    made = bmesh.new()

    def slab(outline, thick):
        front = [made.verts.new((x, -thick, z)) for x, z in outline]
        back = [made.verts.new((x, 0, z)) for x, z in outline]
        made.faces.new(front)
        for i in range(len(outline)):
            j = (i + 1) % len(outline)
            made.faces.new((front[j], front[i], back[i], back[j]))

    # The tower, its gallery, its lamp room and its roof.
    slab([(-0.15, 0.10), (0.15, 0.10), (0.085, 0.55), (-0.085, 0.55)], 0.10)
    slab([(-0.14, 0.55), (0.14, 0.55), (0.14, 0.60), (-0.14, 0.60)], 0.13)
    slab([(-0.07, 0.60), (0.07, 0.60), (0.07, 0.71), (-0.07, 0.71)], 0.09)
    slab([(-0.11, 0.71), (0.11, 0.71), (0.0, 0.82)], 0.11)
    slab([(-0.42, 0.0), (0.42, 0.0), (0.42, 0.08), (-0.42, 0.08)], 0.12)
    # The arch, in short straight pieces.
    bend = [(-0.38, 0.08), (-0.38, 0.55)] + [
        (-0.38 * math.cos(a), 0.55 + 0.40 * math.sin(a)) for a in np.linspace(0, math.pi, 13)[1:]] + [(0.38, 0.08)]
    inner = [(x * 0.80, 0.55 + (z - 0.55) * 0.80 if z > 0.55 else z) for x, z in bend]
    for i in range(len(bend) - 1):
        slab([bend[i], inner[i], inner[i + 1], bend[i + 1]], 0.10)
    bmesh.ops.recalc_face_normals(made, faces=made.faces)
    return made


def pin(obj, tall, height):
    """Lays the badge on the cap's front, [height] up it, leaning as the cloth does."""
    bpy.context.view_layer.update()
    spots = []
    for z in (height - tall * 0.42, height + tall * 0.42):
        hit, at, _normal, _face = obj.ray_cast(Vector((0, -1, z)), Vector((0, 1, 0)))
        assert hit, "no cap at %.3f" % z
        spots.append(at)
    up = (spots[1] - spots[0]).normalized()
    out = Vector((1, 0, 0)).cross(up).normalized()
    if out.y > 0:
        out = -out
    middle = (spots[0] + spots[1]) / 2 + out * 0.0005
    place = Matrix.Translation(middle - up * tall / 2) @ Matrix((
        (1, -out.x, up.x), (0, -out.y, up.y), (0, -out.z, up.z))).to_4x4() @ Matrix.Scale(tall, 4)
    made = badge()
    made.transform(place)
    mesh = bpy.data.meshes.new("Badge")
    made.to_mesh(mesh)
    gold = bpy.data.materials.new("Gold")
    gold.use_nodes = True
    shade = gold.node_tree.nodes["Principled BSDF"]
    shade.inputs["Base Color"].default_value = GOLD
    shade.inputs["Roughness"].default_value = 0.45
    shade.inputs["Metallic"].default_value = 0.25
    mesh.materials.append(gold)
    pinned = bpy.data.objects.new("Badge", mesh)
    bpy.context.scene.collection.objects.link(pinned)
    bpy.ops.object.select_all(action="DESELECT")
    pinned.select_set(True)
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.join()


def main():
    cap, image, folder = bring("cap", 6000)
    navy(image)
    size(cap, (0.29, 0.29, 0.29))
    pin(cap, 0.040, 0.096)
    save(cap, folder)
    satchel, _image, folder = bring("satchel", 5000)
    # It came as deep as it is wide; on a belt it lies flatter.
    size(satchel, (0.235, 0.15, 0.215))
    save(satchel, folder)


main()
