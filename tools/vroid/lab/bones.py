import bpy, sys
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=sys.argv[sys.argv.index("--")+1])
arm=[o for o in bpy.data.objects if o.type=="ARMATURE"][0]
print("ARM", arm.name, list(arm.scale))
for b in arm.data.bones:
    if not any(k in b.name for k in ("Hand","Finger","Thumb","Index","Middle","Ring","Pinky","Leg","Foot","Toe","Arm")):
        print("BONE", b.name, b.parent.name if b.parent else None, [round(c,3) for c in (arm.matrix_world @ b.head_local)])
