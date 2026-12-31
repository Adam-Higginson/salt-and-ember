"""Run Blender in background from the project root with -P tools/art/tideglass.py."""
from math import cos, sin, tau, sqrt
from pathlib import Path
import bpy
import numpy as np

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
sub.levels = sub.render_levels = 1

# A single closed curling wave. The outline is a series of cubic strokes,
# traced back along the inside of the curl to the other end of the breaker.
def wave_outline():
    start = (-.445, -.043)
    points = []
    for a, b, end in [
        ((-.26, -.08), (-.19, .167), (.012, .167)),
        ((.185, .167), (.175, -.019), (.052, .042)),
        ((.122, .049), (.074, .135), (-.013, .082)),
        ((-.045, .060), (-.06, .047), (-.075, .031)),
        ((.102, -.113), (.232, .031), (.433, .081)),
        ((.26, .018), (.097, -.204), (-.14, -.017)),
        ((-.26, -.101), (-.36, -.092), (-.445, -.043)),
    ]:
        for t in np.arange(12) / 12:
            u = 1-t
            points.append(tuple(u**3*x + 3*u*u*t*y + 3*u*t*t*z + t**3*w
                                for x, y, z, w in zip(start, a, b, end)))
        start = end
    return points


def cut_depth(x, z):
    # Signed distance to the cutting edge, with a sloping lip on each side.
    outline = wave_outline()
    inside = np.zeros_like(x, dtype=bool)
    distance = np.ones_like(x)
    for (a, b), (c, d) in zip(outline, outline[1:] + outline[:1]):
        dx, dz = c-a, d-b
        t = np.clip(((x-a)*dx + (z-b)*dz)/(dx*dx + dz*dz), 0, 1)
        distance = np.minimum(distance, (x-a-t*dx)**2 + (z-b-t*dz)**2)
        if dz:
            inside ^= ((b > z) != (d > z)) & (x < a + (z-b)*dx/dz)
    signed = np.sqrt(distance) * np.where(inside, -1, 1)
    # A pair of tiny punches flanks the maker's mark.
    punch = np.hypot(abs(x)-.51, z-.04) - .024
    return np.clip(.28 - np.minimum(signed, punch)/.024, 0, 1)


def smith_band():
    # Put the dense samples on the two dies, keeping the return at each side light.
    half = np.r_[np.linspace(-1, -.8, 9, endpoint=False), np.linspace(-.8, .8, 180,
                 endpoint=False), np.linspace(.8, 1, 10)]
    theta = np.arcsin(half[:-1])
    angles = np.r_[theta, theta + tau/2]
    heights = np.r_[-.164, -.161, -.15, -.132, np.linspace(-.12, .20, 47), .212, .23, .241, .244]
    angle, z = np.meshgrid(angles, heights)
    radius = .78 + .114*(z-.04) - .48*(z-.04)**2
    flank = abs(z-.04)
    # Rounded, burnished rims with a chased line just inside each one.
    radius += np.interp(flank, [.15,.16,.172,.19,.201,.204], [0,-.008,.012,.013,0,-.018])
    radius += .003 * np.sin(angle*23 + z*21) * np.sin(angle*15 - z*34)
    radius -= .055 * cut_depth(radius*np.sin(angle)*np.sign(np.cos(angle)), z)
    x = radius*np.sin(angle)
    y = -.5*radius*np.cos(angle)
    verts = list(zip(x.ravel(), y.ravel(), z.ravel()))
    for height, r in [(.244, .68), (-.164, .65)]:
        verts.extend((r*sin(a), -.5*r*cos(a), height) for a in angles)
    n = len(angles)
    faces = []
    for j in range(0, len(verts), n):
        for i in range(n):
            a, b = j+i, j+(i+1)%n
            faces.append((a, b, (b+n)%len(verts), (a+n)%len(verts)))
    band = surface("Brass", verts, faces, material("Honey", (.76,.37,.064), .72))
    # Retain the actual grooves and simplify broad areas of the curved metal.
    simplify = band.modifiers.new("Planish", 'DECIMATE')
    simplify.ratio = .23
    simplify.use_collapse_triangulate = True


smith_band()
bpy.ops.export_scene.gltf(filepath=str(Path.cwd()/"assets/placeholder/tideglass.glb"),
    export_apply=True, export_format="GLB")
