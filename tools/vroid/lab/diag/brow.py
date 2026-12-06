import bpy, sys
out = sys.argv[sys.argv.index("--")+1]
f=bpy.data.objects["Face"]
for i,m in enumerate(f.data.materials):
    if "FaceBrow" in m.name:
        img=next(n.image for n in m.node_tree.nodes if n.type=="TEX_IMAGE" and n.image)
        print("BROW", m.name, img.name, img.size[:], m.blend_method, [ (n.type) for n in m.node_tree.nodes])
        uv=f.data.uv_layers.active.data
        us=[uv[l].uv for p in f.data.polygons if p.material_index==i for l in p.loop_indices]
        print("BROW uv", min(u.x for u in us),max(u.x for u in us),min(u.y for u in us),max(u.y for u in us), "polys", sum(1 for p in f.data.polygons if p.material_index==i))
        img.filepath_raw=out+"/brow_tex.png"; img.file_format="PNG"; img.save()
