"""A heap of nets with a hollow in the middle that something has been sleeping in: gathered net in loose
rounds, a cork rope dropped over them.

blender -b --factory-startup --python net_heap.py -- <folder>"""
import math, sys, os
import bmesh, bpy
import numpy as np
OUT = sys.argv[sys.argv.index("--") + 1]; TAU = math.tau; rng = np.random.default_rng(11)


def tube(path, thick, paint, sides=10):
    """A closed or open run of rope. paint(t, a) gives the colour t along it and a round it."""
    P, F, C = [], [], []; n = len(path); shut = np.linalg.norm(path[0] - path[-1]) < 1e-6
    for i in range(n):
        ahead = path[1] - path[0] if i == 0 else path[i] - path[i - 1]; ahead = ahead / (np.linalg.norm(ahead) + 1e-9)
        side = np.cross(ahead, [0, 0, 1.]); side /= np.linalg.norm(side) + 1e-9; up = np.cross(side, ahead); t = i / (n - 1)
        for j in range(sides):
            a = j / sides * TAU; bump = 1 + .10 * math.sin(a * 2 + i * .55)
            P.append(path[i] + (side * math.cos(a) + up * math.sin(a) * .8) * thick(t) * bump); C.append(paint(i, a, up[2] * math.sin(a)))
    for i in range(n - 1):
        for j in range(sides): k = (j + 1) % sides; F.append((i * sides + j, i * sides + k, (i + 1) * sides + k, (i + 1) * sides + j))
    if not shut: F += [tuple(range(sides))[::-1], tuple(range((n - 1) * sides, n * sides))]
    return P, F, C


def add(name, made_of, parts):
    P, F, C = [], [], []
    for p, f, c in parts: F += [tuple(len(P) + v for v in q) for q in f]; P += p; C += c
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(p) for p in P], [], F); b = bmesh.new(); b.from_mesh(me); bmesh.ops.recalc_face_normals(b, faces=b.faces); b.to_mesh(me); b.free(); me.shade_smooth()
    layer = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT"); layer.data.foreach_set("color", np.hstack([np.clip(C, 0, 1), np.ones((len(C), 1))]).ravel().astype(np.float32)); me.color_attributes.active_color = layer
    # The prop shader paints by where each point is, which it reads from these. Without them it is black.
    at = np.array([me.vertices[l.vertex_index].co for l in me.loops])
    me.uv_layers.new(name="Place").data.foreach_set("uv", at[:, :2].ravel())
    me.uv_layers.new(name="Height").data.foreach_set("uv", np.stack([at[:, 2], np.zeros(len(at))], 1).ravel())
    m = bpy.data.materials.get(made_of) or bpy.data.materials.new(made_of); me.materials.append(m); ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob); return ob


def round_of(r, z, wob, seed, n=90):
    g = np.random.default_rng(seed); ph = g.random(4) * TAU; out = []
    for i in range(n + 1):
        a = i / n * TAU; k = r * (1 + wob * math.sin(2 * a + ph[0]) + wob * .6 * math.sin(3 * a + ph[1])); out.append(np.array([math.cos(a) * k * 1.12, math.sin(a) * k, z + .018 * math.sin(2 * a + ph[2]) + .010 * math.sin(5 * a + ph[3])]))
    out[-1] = out[0]; return out


def net(tint):
    """Gathered mesh: dark between, pale where the twine lies on top, darker underneath."""
    def paint(i, a, up):
        twine = max(abs(math.sin(a * 2.5 + i * .42)), abs(math.sin(a * 2.5 - i * .42))) ** 5
        return np.array(tint) * (.55 + .45 * twine) * (.62 + .38 * (up * .5 + .5) * 1.3)
    return paint


bpy.ops.wm.read_factory_settings(use_empty=True)
OLIVE, BROWN, TEAL = (.50, .44, .27), (.52, .37, .24), (.27, .44, .42)
things = [add("Nets", "Cloth", [tube(round_of(r, z, w, s), lambda t, k=k: k * (1 + .18 * math.sin(t * 31 + k * 90)), net(c)) for r, z, w, s, k, c in
    ((.33, .050, .05, 1, .066, BROWN), (.245, .045, .06, 2, .060, OLIVE), (.15, .030, .08, 3, .055, OLIVE), (.06, .022, .05, 4, .050, BROWN), (.30, .125, .07, 5, .052, OLIVE), (.345, .035, .09, 6, .040, TEAL))])]
twist = lambda i, a, up: np.array((.74, .60, .38)) * (.72 + .28 * abs(math.sin(a + i * .9))) * (.75 + .25 * up)
line = [np.array([math.cos(a) * (.345 + .03 * math.sin(a * 3)), math.sin(a) * (.305 + .03 * math.cos(a * 2)), .168 + .022 * math.sin(a * 2 + 1)]) for a in np.linspace(.4, 5.1, 120)]
line += [line[-1] + np.array([.02 * i, -.018 * i, -.0135 * i]) for i in range(1, 12)]
things.append(add("CorkRope", "Rope", [tube(line, lambda t: .011, twist, 8)]))
corks = []
for i in range(8, 118, 18):
    way = line[i + 1] - line[i]; way /= np.linalg.norm(way); tint = np.array((.72, .42, .26)) * (.9 + .2 * rng.random())
    corks.append(tube([line[i] + way * d for d in (-.036, -.032, 0, .032, .036)], lambda t: .034 if .1 < t < .9 else .027, lambda i, a, up, c=tint: c * (.8 + .2 * up), 12))
things.append(add("Corks", "Wood", corks))
bpy.ops.object.select_all(action="DESELECT")
for ob in things: ob.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "net_heap.glb"), use_selection=True, export_format="GLB", export_vertex_color="ACTIVE", export_all_vertex_colors=True)
print("NETS", sum(len(ob.data.polygons) for ob in things))
