"""Turns a VRM exported by VRoid Studio into a model the game can import (Blender 4.4).

A .vrm is a glTF file with VRM's extras, so Blender's own glTF importer reads
it: no add-on. The face's blend shapes (Fcl_*), the humanoid rig and the
textures all come through; VRM's own data (its expression groups, spring
bones, toon materials) is left behind, which the game doesn't use.

    blender -b -P tools/vroid/vrm_to_glb.py -- IN.vrm OUT_DIR

Writes into OUT_DIR:
    model.glb       the character: meshes, rig, textures, blend shapes
    model.json      what is in it (meshes, materials, blend shapes, height)
    work/           kept out of Godot's sight (a .gdignore): source.blend, the
                    editable Blender file with the textures packed
"""
import json
import os
import shutil
import sys
import tempfile

import bpy

argv = sys.argv[sys.argv.index("--") + 1:]
SRC, OUT = os.path.abspath(argv[0]), os.path.abspath(argv[1])
os.makedirs(os.path.join(OUT, "work"), exist_ok=True)
open(os.path.join(OUT, "work", ".gdignore"), "w").close()

# Blender's importer goes by the file's ending.
as_glb = os.path.join(tempfile.mkdtemp(), "in.glb")
shutil.copyfile(SRC, as_glb)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=as_glb)

arm = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
# The importer's own helper shapes (a ball it draws bones with) aren't the model.
for obj in list(bpy.data.objects):
    if obj.type == "MESH" and obj.parent != arm and obj.find_armature() != arm:
        bpy.data.objects.remove(obj)

report = {"source": SRC.replace("\\", "/"), "meshes": {}, "bones": len(arm.data.bones)}
report["height"] = round(max((arm.matrix_world @ b.head_local).z for b in arm.data.bones), 4)
for obj in bpy.data.objects:
    if obj.type != "MESH":
        continue
    keys = [k.name for k in obj.data.shape_keys.key_blocks][1:] if obj.data.shape_keys else []
    report["meshes"][obj.name] = {
        "vertices": len(obj.data.vertices),
        "materials": [m.name for m in obj.data.materials],
        "blend_shapes": keys,
    }
with open(os.path.join(OUT, "model.json"), "w") as handle:
    json.dump(report, handle, indent=1)

bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "work", "source.blend"))
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "model.glb"), export_format="GLB", use_selection=False,
                          export_animations=False, export_skins=True, export_morph=True,
                          export_morph_normal=True, export_yup=True, export_apply=False,
                          export_tangents=False)
print("wrote", OUT, json.dumps({k: (v["vertices"], len(v["blend_shapes"])) for k, v in report["meshes"].items()}))
