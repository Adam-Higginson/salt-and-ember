import bpy,sys
blend,clips=sys.argv[sys.argv.index("--")+1],sys.argv[sys.argv.index("--")+2:]
bpy.ops.wm.open_mainfile(filepath=blend)
rig=next(o for o in bpy.data.objects if o.type=="ARMATURE"); sc=bpy.context.scene
for t in rig.animation_data.nla_tracks: t.mute=True
for name in clips:
    act=next(s.action for t in rig.animation_data.nla_tracks for s in t.strips if t.name==name or s.action.name==name)
    rig.animation_data.action=act
    if hasattr(act,"slots") and act.slots: rig.animation_data.action_slot=act.slots[0]
    low=[]
    for f in range(int(act.frame_range[0]),int(act.frame_range[1])+1,3):
        sc.frame_set(f); dg=bpy.context.evaluated_depsgraph_get()
        low.append(min((o.evaluated_get(dg).matrix_world@v.co).z for o in bpy.data.objects if o.type=="MESH" for v in o.evaluated_get(dg).data.vertices))
    print("LOW mm",name,[round(v*1000,1) for v in low])
