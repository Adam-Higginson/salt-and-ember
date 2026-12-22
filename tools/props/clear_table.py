"""Nell's table with nothing on it (#834).

The table's model has a chopping board fused into its top. This writes a second
model beside it, nells_table_clear.glb, with the board pressed flat and the planks
painted across where it was. The first model isn't touched.

    blender -b -P tools/props/clear_table.py
"""
import pathlib

import bmesh
import bpy
import numpy as np

HERE = pathlib.Path(__file__).resolve().parents[2] / "assets/third_party/tripo/nells_table"
WIDE = 2048
# The board stands above this share of the table's height.
PROUD = 0.9625
TOP = 0.9565


def view_from_above(half):
    """The top as painted, unlit, seen from straight overhead."""
    scene = bpy.context.scene
    camera = bpy.data.objects.new("Eye", bpy.data.cameras.new("Eye"))
    scene.collection.objects.link(camera)
    camera.data.type = "ORTHO"
    camera.data.ortho_scale = half.x * 2
    camera.location = (0, 0, 3)
    scene.camera = camera
    scene.render.engine = "BLENDER_EEVEE_NEXT"
    scene.view_settings.view_transform = "Standard"
    scene.render.film_transparent = True
    scene.render.resolution_x = WIDE
    scene.render.resolution_y = round(WIDE * half.y / half.x)
    out = str(pathlib.Path(bpy.app.tempdir) / "above.png")
    scene.render.filepath = out
    bpy.ops.render.render(write_still=True)
    picture = bpy.data.images.load(out)
    flat = np.empty(len(picture.pixels), dtype=np.float32)
    picture.pixels.foreach_get(flat)
    bpy.data.objects.remove(camera)
    return flat.reshape(picture.size[1], picture.size[0], 4)


def paint_over(seen, left, right):
    """Carries the planks in from each end, mirrored, to meet in the middle. The
    grain runs lengthwise, so they do."""
    out = seen.copy()
    middle = (left + right) // 2
    soft = 90
    margin = 70  # The table's own worn ends stay at the ends.

    def mirrored(edge, way, columns):
        room = (edge - margin) if way < 0 else (seen.shape[1] - margin - edge)
        far = np.abs(columns - edge)
        far = np.where((far // room) % 2 == 0, far % room, room - 1 - far % room)
        return seen[:, np.clip(edge + way * far, 0, seen.shape[1] - 1)]

    columns = np.arange(left, right)
    share = np.clip((columns - (middle - soft)) / (2 * soft), 0, 1)[None, :, None]
    share = share * share * (3 - 2 * share)
    out[:, left:right] = mirrored(left, -1, columns) * (1 - share) \
        + mirrored(right, 1, columns) * share
    return out


def seal(mesh, near, left, right, half, top):
    """The board's sides are folded flat now, some of them face down. Takes those
    out and slips one clean sheet of the same planks in under the gaps."""
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bm.verts.ensure_lookup_table()
    bm.normal_update()
    folded = [f for f in bm.faces if all(near[v.index] for v in f.verts)
              and (f.normal.z < 0.9 or f.calc_area() < 1e-10)]
    bmesh.ops.delete(bm, geom=folded, context="FACES")
    uv = bm.loops.layers.uv.active
    deep = half[1] * 0.93
    under = top - 0.0004
    sheet = bm.faces.new([bm.verts.new(p) for p in [
        (left, -deep, under), (right, -deep, under), (right, deep, under), (left, deep, under)]])
    sheet.material_index = len(mesh.materials) - 1
    for loop in sheet.loops:
        at = loop.vert.co
        loop[uv].uv = (at.x / half[0] * 0.5 + 0.5, at.y / half[1] * 0.5 + 0.5)
    print("FOLDED", len(folded))
    bm.to_mesh(mesh)
    bm.free()


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=str(HERE / "nells_table.fbx"))
    table = next(o for o in bpy.data.objects if o.type == "MESH")
    bpy.context.view_layer.objects.active = table
    table.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    mesh = table.data
    points = np.empty(len(mesh.vertices) * 3)
    mesh.vertices.foreach_get("co", points)
    points = points.reshape(-1, 3)
    high = points[:, 2].max()
    half = points.max(axis=0)
    # Lit by itself, so that what the camera sees is the paint.
    coat = mesh.materials[0]
    tree = coat.node_tree
    texture = next(n for n in tree.nodes if n.type == "TEX_IMAGE")
    texture.image = bpy.data.images.load(str(HERE / "nells_table_0.png"), check_existing=True)
    end = next(n for n in tree.nodes if n.type == "OUTPUT_MATERIAL")
    was = end.inputs[0].links[0].from_socket
    lamp = tree.nodes.new("ShaderNodeEmission")
    tree.links.new(texture.outputs[0], lamp.inputs[0])
    tree.links.new(lamp.outputs[0], end.inputs[0])

    class Half:
        x, y = half[0], half[1]

    seen = view_from_above(Half)
    tree.links.new(was, end.inputs[0])
    board = points[:, 2] > high * PROUD
    reach = 0.018
    left, right = points[board, 0].min() - reach, points[board, 0].max() + reach
    print("BOARD", points[board].min(axis=0), points[board].max(axis=0))
    column = lambda x: int((x / half[0] * 0.5 + 0.5) * WIDE)
    planks = paint_over(seen, column(left), column(right))
    picture = bpy.data.images.new("ClearPlanks", planks.shape[1], planks.shape[0])
    planks[..., 3] = 1.0
    picture.pixels.foreach_set(planks.astype(np.float32).ravel())
    picture.filepath_raw = str(HERE / "nells_table_clear_top.png")
    picture.file_format = "PNG"
    picture.save()
    picture.pack()

    lower = points.copy()
    lower[board, 2] = high * TOP
    # The step at the board's edge, too.
    near = (points[:, 0] > left) & (points[:, 0] < right) & (points[:, 2] > high * 0.9) \
        & (np.abs(points[:, 1]) < half[1] * 0.93)
    lower[near, 2] = high * TOP
    mesh.vertices.foreach_set("co", lower.ravel())
    new = bpy.data.materials.new("ClearTop")
    new.use_nodes = True
    shine = new.node_tree.nodes["Principled BSDF"]
    shine.inputs["Roughness"].default_value = 0.85
    paint = new.node_tree.nodes.new("ShaderNodeTexImage")
    paint.image = picture
    new.node_tree.links.new(paint.outputs[0], shine.inputs["Base Color"])
    mesh.materials.append(new)
    uv = mesh.uv_layers.active.data
    count = 0
    for face in mesh.polygons:
        corners = [mesh.vertices[v].co for v in face.vertices]
        if all(c.z > high * 0.945 for c in corners):
            face.material_index = len(mesh.materials) - 1
            count += 1
            for loop in face.loop_indices:
                at = mesh.vertices[mesh.loops[loop].vertex_index].co
                uv[loop].uv = (at.x / half[0] * 0.5 + 0.5, at.y / half[1] * 0.5 + 0.5)
    mesh.update()
    print("FACES", count)
    seal(mesh, near, left, right, half, high * TOP)
    # Its old shading still remembers the board.
    bpy.ops.mesh.customdata_custom_splitnormals_clear()
    bpy.ops.export_scene.gltf(filepath=str(HERE / "nells_table_clear.glb"),
                              export_format="GLB", use_selection=True)


main()
