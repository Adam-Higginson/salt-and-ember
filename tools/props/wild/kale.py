"""Sea kale: thick blue-green leaves with a crimped purple edge. A clump growing out of the
ground, what is left of it once it is cut, and a bunch to carry.

blender -b --factory-startup --python kale.py -- <folder>"""
import math, sys, os
import bpy
import numpy as np
OUT = sys.argv[sys.argv.index("--") + 1]; TAU = math.tau; rng = np.random.default_rng(7)


def picture():
    """Across from the rib to the edge, and up from the stalk to the tip."""
    n = 64; x, y = np.meshgrid(np.linspace(0, 1, n), np.linspace(0, 1, n)); mix = lambda a, b, k: a + (b - a) * np.clip(k, 0, 1)[..., None]
    c = mix(np.array([.52, .66, .55]), np.array([.30, .50, .44]), x * 1.6); c = mix(c, np.array([.62, .74, .60]), (y - .55) * .7)
    c = mix(c, np.array([.47, .27, .46]), (x - .80) * 6); c = mix(c, np.array([.88, .86, .72]), (.13 - x) * 14); c = mix(c, np.array([.72, .50, .60]), (.16 - y) * 7)
    c *= (1 + .05 * np.sin(y * 34 + x * 9))[..., None]
    im = bpy.data.images.new("kale", n, n); im.pixels.foreach_set(np.dstack([np.clip(c, 0, 1), np.ones((n, n))]).ravel().astype(np.float32)); im.pack(); return im


def leaves(name, wanted):
    """wanted: (base, heading, rise, long, wide, droop) for each leaf."""
    P, F, U = [], [], []
    for base, turn, rise, long, wide, droop in wanted:
        out = np.array([math.cos(turn), math.sin(turn), 0]); side = np.array([-out[1], out[0], 0]); up = np.array([0, 0, 1.]); first = len(P); at = np.array(base, float); ph = rng.random() * TAU; rows, cols = 11, 9
        for i in range(rows):
            t = i / (rows - 1); a = rise - droop * t * t; step = out * math.cos(a) + up * math.sin(a); lift = -out * math.sin(a) + up * math.cos(a)
            if i: at = at + step * long / (rows - 1)
            w = wide * (.09 if t < .16 else .09 + .91 * math.sin(math.pi * min(1, (t - .16) / .84) ** .72) ** .7)
            for j in range(cols):
                k = j / (cols - 1) * 2 - 1; crimp = abs(k) ** 2.5 * wide * .22 * math.sin(t * 27 + ph + k * 2) * (t > .2)
                P.append(at + side * k * w + lift * (abs(k) ** 1.5 * w * .42 + crimp)); U.append((abs(k) * .98 + .01, t * .98 + .01))
        for i in range(rows - 1):
            for j in range(cols - 1): q = first + i * cols + j; F.append((q, q + 1, q + cols + 1, q + cols))
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(p) for p in P], [], F); uv = me.uv_layers.new()
    for l in me.loops: uv.data[l.index].uv = U[l.vertex_index]
    me.shade_smooth(); me.materials.append(bpy.data.materials["Kale"]); ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob); return ob


bpy.ops.wm.read_factory_settings(use_empty=True)
m = bpy.data.materials.new("Kale"); m.use_nodes = True; face = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"); tex = m.node_tree.nodes.new("ShaderNodeTexImage"); tex.image = picture()
m.node_tree.links.new(tex.outputs["Color"], face.inputs["Base Color"]); face.inputs["Roughness"].default_value = .8; m.use_backface_culling = False
G = 2.39996
ring = lambda n, r0, rise0, rise1, l0, l1, w: [((.02 * math.cos(i * G), .02 * math.sin(i * G), 0), i * G, rise0 + (rise1 - rise0) * i / n, l0 + (l1 - l0) * i / n, w * (1.1 - .5 * i / n), .95 - .5 * i / n) for i in range(n)]
THINGS = {"kale_clump": ring(17, .02, .55, 1.45, .42, .24, .115), "kale_cut": ring(5, .02, .35, .8, .22, .12, .06),
          "kale_bunch": [((.012 * math.cos(i * G), .012 * math.sin(i * G), 0), i * G, 1.15 + .3 * i / 8, .30 - .06 * i / 8, .062, .75) for i in range(8)]}
for name, want in THINGS.items():
    ob = leaves(name, want); bpy.ops.object.select_all(action="DESELECT"); ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), use_selection=True, export_format="GLB"); print("KALE", name, len(ob.data.polygons))
