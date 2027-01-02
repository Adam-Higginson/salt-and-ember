"""The big goat's udder and one teat (#1239), for the milking. The teat is its own model because the hands
draw each one down by itself. Painted at its points, darker up where the wool is.

blender -b --factory-startup --python udder.py -- <folder>
The udder hangs from the origin. The teat's top is at the origin and it hangs straight down."""
import math, os, sys
import bpy
import numpy as np

OUT = sys.argv[sys.argv.index("--") + 1]; TAU = math.tau
WOOL, SKIN, WARM = np.array((.66, .46, .32)), np.array((.80, .48, .40)), np.array((.68, .33, .28))


def turned(name, rings, paint, n=24):
    """rings: (radius along, radius across, middle across, height), from the top down."""
    pts, col, faces = [], [], []
    for i, (a, b, mid, z) in enumerate(rings):
        k = i / (len(rings) - 1)
        for j in range(n):
            t = TAU * j / n; pts.append((mid + b * math.cos(t), a * math.sin(t), z)); col.append(paint(k, t))
    for i in range(len(rings) - 1):
        for j in range(n): p, q = i * n + j, i * n + (j + 1) % n; faces.append((p, p + n, q + n, q))
    faces.append(tuple(range(n))[::-1]); faces.append(tuple((len(rings) - 1) * n + j for j in range(n)))
    me = bpy.data.meshes.new(name); me.from_pydata(pts, [], faces); layer = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    me.color_attributes.active_color = layer
    for i, c in enumerate(col): layer.data[i].color = (*c, 1)
    mat = bpy.data.materials.new(name); mat.use_nodes = True; nodes = mat.node_tree; get = nodes.nodes.new("ShaderNodeVertexColor"); get.layer_name = "Col"; shade = nodes.nodes["Principled BSDF"]
    nodes.links.new(get.outputs[0], shade.inputs["Base Color"]); shade.inputs["Roughness"].default_value = .8
    me.materials.append(mat); me.shade_smooth(); ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob)
    bpy.ops.object.select_all(action="DESELECT"); ob.select_set(True); bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode="OBJECT")
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), use_selection=True, export_format="GLB", export_vertex_color="ACTIVE"); print("UDDER", name, len(faces))


bag = [(.055 + .050 * math.sin(math.pi * min(1, .25 + .75 * k)) ** .8 if k < 1 else .012, .050 + .050 * math.sin(math.pi * min(1, .25 + .75 * k)) ** .8 if k < 1 else .012, 0, -.13 * (1 - (1 - k) ** 1.3)) for k in np.linspace(0, 1, 12)]
turned("udder", bag, lambda k, t: WOOL + (SKIN - WOOL) * min(1, k * 2.2) + (WARM - SKIN) * max(0, k - .6))
teat = [(r, r, 0, z) for r, z in ((.022, .012), (.019, -.004), (.016, -.020), (.0150, -.040), (.0145, -.056), (.012, -.064), (.006, -.068))]
turned("teat", teat, lambda k, t: SKIN + (WARM - SKIN) * k, 14)
