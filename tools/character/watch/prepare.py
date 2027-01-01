"""Turns a Tripo Studio FBX to face -Y, stands it on the floor at its real height, welds it
and saves it as a .blend to take landmarks from.

    blender -b --factory-startup -P tools/character/watch/prepare.py -- IN.fbx OUT.blend HEIGHT TEXTURE.jpg"""
import sys

import bpy
import numpy as np
from mathutils import Matrix

SRC, OUT, HEIGHT, TEXTURE = sys.argv[sys.argv.index("--") + 1:][:4]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=SRC)
meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
for o in meshes:
    o.data.transform(Matrix.Rotation(-np.pi / 2, 4, "Z") @ o.matrix_world)
    o.parent = None
    o.matrix_world = Matrix()
bpy.ops.object.select_all(action="DESELECT")
for o in meshes:
    o.select_set(True)
bpy.context.view_layer.objects.active = meshes[0]
if len(meshes) > 1:
    bpy.ops.object.join()
body = bpy.context.view_layer.objects.active
body.name = "Source"
for o in list(bpy.data.objects):
    if o != body:
        bpy.data.objects.remove(o)
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.mesh.remove_doubles(threshold=1e-6)
bpy.ops.object.mode_set(mode="OBJECT")
p = np.empty(len(body.data.vertices) * 3, np.float32)
body.data.vertices.foreach_get("co", p)
p = p.reshape(-1, 3)
p[:, 2] -= p[:, 2].min()
p *= float(HEIGHT) / p[:, 2].max()
feet = p[p[:, 2] < 0.1]
p[:, 0] -= (feet[:, 0].min() + feet[:, 0].max()) / 2
body.data.vertices.foreach_set("co", p.ravel())
body.data.update()
mat = bpy.data.materials.new("Body")
mat.use_nodes = True
tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
tex.image = bpy.data.images.load(TEXTURE)
mat.node_tree.links.new(tex.outputs[0], mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
body.data.materials.clear()
body.data.materials.append(mat)
# How many separate pieces is it?
n = len(body.data.vertices)
edge = np.empty(len(body.data.edges) * 2, np.int32)
body.data.edges.foreach_get("vertices", edge)
edge = edge.reshape(-1, 2)
root = np.arange(n)
while True:
    a, b = root[edge[:, 0]], root[edge[:, 1]]
    low = np.minimum(a, b)
    new = root.copy()
    np.minimum.at(new, edge[:, 0], low)
    np.minimum.at(new, edge[:, 1], low)
    new = new[new]
    if (new == root).all():
        break
    root = new
ids, count = np.unique(root, return_counts=True)
print("VERTS", n, "FACES", len(body.data.polygons), "PIECES", len(ids), sorted(count)[-12:])
for i in ids[np.argsort(-count)][:12]:
    q = p[root == i]
    print("  piece", len(q), q.min(0).round(3), q.max(0).round(3))
print("BOX", p.min(0).round(3), p.max(0).round(3))
bpy.ops.wm.save_as_mainfile(filepath=OUT, compress=False)
