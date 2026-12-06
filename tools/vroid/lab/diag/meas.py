import bpy
for o in bpy.data.objects:
    if o.type!="MESH": continue
    P=[o.matrix_world@v.co for v in o.data.vertices]
    print("OBJ",o.name,len(P),[ (round(min(p[i] for p in P),3),round(max(p[i] for p in P),3)) for i in range(3)], [m.name for m in o.data.materials])
f=bpy.data.objects["Face"]
P=[f.matrix_world@v.co for v in f.data.vertices]
ear=[p for p in P if abs(p.x)>max(abs(q.x) for q in P)-0.01]
print("EAR", [(round(min(p[i] for p in ear),3),round(max(p[i] for p in ear),3)) for i in range(3)])
sl={i for i,m in enumerate(f.data.materials) if "EyeIris" in m.name}
ir=[f.matrix_world@f.data.vertices[v].co for p in f.data.polygons if p.material_index in sl for v in p.vertices]
print("IRIS z", sum(p.z for p in ir)/len(ir), "y", min(p.y for p in ir))
