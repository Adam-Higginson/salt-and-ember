"""Run Blender in background from the project root with -P tools/art/tideglass.py."""
from math import cos, sin, tau, sqrt
from pathlib import Path
import bpy

bpy.ops.wm.read_factory_settings(use_empty=True)
segments = 64
scale = 0.21


def material(name, colour, metal=0):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*colour, 1)
    mat.metallic = metal
    mat.roughness = 0.29
    return mat


def surface(name, vertices, faces, mat):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([tuple(v * scale for v in p) for p in vertices], [], faces)
    mesh.materials.append(mat)
    for polygon in mesh.polygons:
        polygon.use_smooth = True
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def lathe(name, profile, mat, depth):
    verts, faces = [], []
    for row, (height, radius) in enumerate(profile):
        for i in range(segments):
            angle = tau * i / segments
            verts.append((radius*cos(angle), radius*depth*sin(angle), height))
            if row:
                a = (row-1)*segments+i
                b = (row-1)*segments+(i+1)%segments
                faces.append((a, b, b+segments, a+segments))
    faces.append(tuple(reversed(range(segments))))
    faces.append(tuple(range(len(verts)-segments, len(verts))))
    return surface(name, verts, faces, mat)


lens = lathe("Glass", [(-1,.018),(-.965,.08),(-.70,.32),(-.45,.52),
    (-.20,.674),(.02,.74),(.24,.742),(.46,.695),(.67,.59),(.84,.42),
    (.96,.23),(1,.04)], material("Lagoon", (.03,.68,.43)), .44)
sub = lens.modifiers.new("Tumbled", 'SUBSURF')
sub.levels = sub.render_levels = 2
lathe("Brass", [(-.15,.675),(-.15,.71),(-.14,.729),(-.12,.737),
    (.04,.773),(.20,.783),(.218,.774),(.224,.753),(.224,.72)],
    material("Honey", (.91,.49,.082), .72), .465)

# Tapered wave in dark patina on each face. Each pair describes the two
# edges of the curling line, traced from the left tail to the crest.
ribbon = [((-.42,-.035),(-.42,-.036)),((-.29,-.02),(-.29,-.06)),
    ((-.19,.044),(-.16,-.019)),((-.10,.129),(-.055,.041)),
    ((.02,.164),(.012,.092)),((.114,.13),(.078,.085)),
    ((.137,.072),(.093,.057)),((.102,.021),(.077,.046)),
    ((.044,.035),(.044,.036))]
tail = [((-.11,.021),(-.11,.02)),((-.035,-.002),(-.055,-.047)),
    ((.041,-.032),(.018,-.084)),((.135,-.038),(.133,-.086)),
    ((.26,.007),(.26,-.032)),((.39,.07),(.39,.069))]
patina = material("Verdigris", (.064,.024,.008))
patina.use_backface_culling = False
for side in (-1, 1):
    verts, faces = [], []
    for strip in (ribbon, tail):
        for i, pair in enumerate(strip):
            j = len(verts)
            for x,z in pair:
                r = .781 + .14*(z-.04) - .34*(z-.04)**2
                verts.append((side*x, -side*.465*sqrt(r*r-x*x), z))
            if i:
                faces.append((j-2,j-1,j+1,j))
    surface("Wave", verts, faces, patina)

bpy.ops.export_scene.gltf(filepath=str(Path.cwd()/"assets/placeholder/tideglass.glb"),
    export_apply=True, export_format="GLB")
