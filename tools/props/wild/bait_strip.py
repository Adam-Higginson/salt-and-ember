"""A pinch of bait: two strips cut from a herring's belly, pink, with a narrow silver edge of skin,
and a ragged scrap between them, stuck together at the end you hold them by.

blender -b --factory-startup --python bait_strip.py -- <folder>
They lie along Y, the held end at +Y, which is -Z in Godot."""
import math, os, sys
import bmesh, bpy
import numpy as np
OUT = sys.argv[sys.argv.index("--") + 1]; SIDES, ROWS = 14, 30
SKIN, BACK, FLESH, FAT = (np.array(c) for c in ((.80, .86, .88), (.25, .40, .50), (.86, .42, .36), (.97, .78, .70)))


def strip(lean, wide, long, lift, wave):
    P, F, C = [], [], []
    for i in range(ROWS + 1):
        t = i / ROWS; w = wide * (.30 + .70 * math.sin(math.pi * min(1, .12 + t * .62)) ** .8) * (1 if t < .88 else math.sqrt(max(0, 1 - ((t - .88) / .125) ** 2)))
        mid = np.array([lean * t * t + .004 * math.sin(t * 5 + wave), .08 - long * t, lift + .010 * math.sin(t * 6 + wave) * t])
        for j in range(SIDES):
            a = math.tau * j / SIDES; x, z = math.cos(a), math.sin(a); roll = .3 + 2.1 * t + .4 * math.sin(t * 4 + wave)
            at = np.array([x * w, 0, z * .0078 * (1 - .35 * t)]); P.append(mid + [at[0] * math.cos(roll) - at[2] * math.sin(roll), 0, at[0] * math.sin(roll) + at[2] * math.cos(roll)])
            grain = .5 + .5 * math.sin(t * 46 + 3 * abs(x)); C.append(FLESH + (FAT - FLESH) * grain * .55 if x > -.72 else SKIN + (BACK - SKIN) * np.clip(z * .6 + .2, 0, 1))
    for i in range(ROWS):
        for j in range(SIDES): k = (j + 1) % SIDES; F.append((i * SIDES + j, i * SIDES + k, (i + 1) * SIDES + k, (i + 1) * SIDES + j))
    return P, F + [tuple(range(SIDES))[::-1], tuple(range(ROWS * SIDES, (ROWS + 1) * SIDES))], C


bpy.ops.wm.read_factory_settings(use_empty=True); P, F, C = [], [], []
for p, f, c in (strip(.020, .017, .160, .006, .4), strip(-.018, .014, .135, .013, 2.6), strip(.004, .010, .085, .019, 4.4)): F += [tuple(len(P) + v for v in q) for q in f]; P += p; C += c
me = bpy.data.meshes.new("BaitStrip"); me.from_pydata([tuple(p) for p in P], [], F)
b = bmesh.new(); b.from_mesh(me); bmesh.ops.recalc_face_normals(b, faces=b.faces); b.to_mesh(me); b.free(); me.shade_smooth()
me.color_attributes.new("Col", "FLOAT_COLOR", "POINT").data.foreach_set("color", np.hstack([np.clip(C, 0, 1), np.ones((len(C), 1))]).ravel().astype(np.float32)); me.color_attributes.active_color = me.color_attributes[0]
# The prop shader paints by where each point is, which it reads from these. Without them it is black.
at = np.array([me.vertices[l.vertex_index].co for l in me.loops])
me.uv_layers.new(name="Place").data.foreach_set("uv", at[:, :2].ravel())
me.uv_layers.new(name="Height").data.foreach_set("uv", np.stack([at[:, 2], np.zeros(len(at))], 1).ravel())
me.materials.append(bpy.data.materials.new("Fish")); ob = bpy.data.objects.new("BaitStrip", me); bpy.context.collection.objects.link(ob); ob.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "bait_strip.glb"), use_selection=True, export_format="GLB", export_vertex_color="ACTIVE", export_all_vertex_colors=True)
print("BAIT", len(me.polygons), np.ptp(np.array(P), 0).round(3))
