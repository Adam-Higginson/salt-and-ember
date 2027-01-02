"""What the inn's fire needs for cooking (#1239): a long-handled iron pan and the trivet it stands on, an
ember hen's egg, the nest it is found in, the egg as it goes into the pan and as it is done, and two
dishes to carry away. Painted from one strip of colours, lighter towards the top of each.

blender -b --factory-startup --python hearth_food.py -- <folder>
The pan's handle runs along +X; its bowl is over the origin."""
import math, os, sys
import bpy
import numpy as np
from mathutils import Vector, noise

OUT = sys.argv[sys.argv.index("--") + 1]; TAU = math.tau; rng = np.random.default_rng(12)
PAINT = {"iron": ((.07, .065, .08), (.17, .16, .19)), "rim": ((.16, .15, .17), (.32, .29, .31)), "grip": ((.38, .22, .12), (.62, .39, .21)),
         "shell": ((.62, .25, .14), (.95, .60, .38)), "speck": ((.45, .13, .08), (.55, .18, .10)), "straw": ((.62, .43, .18), (.93, .76, .42)), "wicker": ((.40, .25, .13), (.66, .46, .26)),
         "raw": ((.93, .86, .70), (.99, .95, .84)), "white": ((.93, .88, .78), (1., .98, .93)), "crisp": ((.72, .42, .16), (.90, .64, .32)), "yolk": ((.96, .36, .05), (1., .66, .14)),
         "wood": ((.42, .27, .15), (.70, .50, .31)), "mug": ((.20, .36, .42), (.42, .62, .66)), "lip": ((.80, .72, .58), (.93, .88, .76)), "milk": ((.96, .88, .70), (1., .96, .84)), "honey": ((.85, .50, .08), (.98, .73, .22)), "herb": ((.22, .40, .16), (.45, .62, .28))}
NAMES = list(PAINT); N = len(NAMES)


def picture():
    wide, tall = N * 16, 64; im = np.ones((tall, wide, 4), np.float32); v = np.linspace(0, 1, tall)[:, None, None]
    for i, name in enumerate(NAMES):
        lo, hi = (np.array(c) for c in PAINT[name]); im[:, i * 16:i * 16 + 16, :3] = lo + (hi - lo) * v
    im[..., :3] *= (1 + .05 * np.sin(np.arange(tall) * .9)[:, None] * np.sin(np.arange(wide) * 1.3)[None])[..., None]
    b = bpy.data.images.new("hearth", wide, tall); b.pixels.foreach_set(np.clip(im, 0, 1).ravel()); b.pack(); return b


class Thing:
    def __init__(self): self.P, self.F, self.C = [], [], []

    def add(self, points, faces, paint, shade=None):
        """shade: a number from 0 to 1 for each point. By height, unless told."""
        a = len(self.P); z = [p[2] for p in points]; lo, hi = min(z), max(z)
        for i, p in enumerate(points):
            s = shade[i] if shade is not None else (p[2] - lo) / max(hi - lo, 1e-6)
            s += .16 * noise.noise(Vector(p) * 28); self.P.append(tuple(p)); self.C.append((paint, min(.97, max(.03, s))))
        self.F += [tuple(a + k for k in f) for f in faces]

    def turned(self, profile, paint, at=(0, 0, 0), n=28, wave=None):
        """profile: (radius, height) from the bottom outside round to the inside."""
        pts, faces = [], []
        for r, z in profile:
            for j in range(n):
                t = TAU * j / n; k = 1 + (wave(t, r) if wave else 0); pts.append((at[0] + r * k * math.cos(t), at[1] + r * k * math.sin(t), at[2] + z))
        for i in range(len(profile) - 1):
            for j in range(n): a, b = i * n + j, i * n + (j + 1) % n; faces.append((a, b, b + n, a + n))
        self.add(pts, faces, paint)

    def rod(self, path, r, paint, n=8, flat=1.):
        pts, faces, path = [], [], [Vector(p) for p in path]; rs = r if hasattr(r, "__len__") else [r] * len(path)
        for i, p in enumerate(path):
            d = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized(); s = d.cross(Vector((0, 0, 1)) if abs(d.z) < .9 else Vector((1, 0, 0))).normalized(); u = s.cross(d)
            for j in range(n): t = TAU * j / n; pts.append(tuple(p + s * math.cos(t) * rs[i] + u * math.sin(t) * rs[i] * flat))
        for i in range(len(path) - 1):
            for j in range(n): a, b = i * n + j, i * n + (j + 1) % n; faces.append((a, b, b + n, a + n))
        for base, flip in ((0, True), ((len(path) - 1) * n, False)): c = [base + j for j in range(n)]; faces.append(tuple(reversed(c)) if flip else tuple(c))
        self.add(pts, faces, paint)

    def save(self, name):
        me = bpy.data.meshes.new(name); me.from_pydata(self.P, [], self.F); uv = me.uv_layers.new()
        for l in me.loops: paint, s = self.C[l.vertex_index]; uv.data[l.index].uv = ((NAMES.index(paint) + .5) / N, s)
        me.materials.append(bpy.data.materials["HearthFood"]); me.shade_smooth(); ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob)
        bpy.ops.object.select_all(action="DESELECT"); ob.select_set(True); bpy.context.view_layer.objects.active = ob
        bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode="OBJECT")
        bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), use_selection=True, export_format="GLB")
        size = [round(max(p[k] for p in self.P) - min(p[k] for p in self.P), 3) for k in range(3)]; print("FOOD", name, len(self.F), size); ob.hide_render = True; return ob


def egg(t, at, lean=0., turn=0., big=.032):
    rows, n, pts, faces, shade = 14, 20, [], [], []
    for i in range(rows + 1):
        a = math.pi * i / rows; z = -math.cos(a); r = math.sin(a) * (1 - .14 * z)
        for j in range(n):
            b = TAU * j / n; p = Vector((r * math.cos(b) * .78, r * math.sin(b) * .78, z * 1.02)); p.rotate(__import__("mathutils").Euler((lean, 0, turn))); pts.append(tuple(Vector(at) + p * big)); shade.append(.5 + .5 * z)
    for i in range(rows):
        for j in range(n): a, b = i * n + j, i * n + (j + 1) % n; faces.append((a, b, b + n, a + n))
    t.add(pts, faces, "shell", shade)


def fried(t, z, done, big=1.):
    """The white spreads unevenly; the yolk stands up in it."""
    edge = lambda a, r: .16 * math.sin(a * 3 + 1) + .09 * math.sin(a * 5 + 2)
    t.turned([(.072 * big, 0), (.076 * big, .004), (.068 * big, .008)], "crisp" if done else "raw", (0, 0, z), 32, edge)
    t.turned([(.069 * big, .0078), (.05 * big, .010), (.034 * big, .012), (.001, .013)], "white" if done else "raw", (0, 0, z), 32, edge)
    t.turned([(.031 * big, .010)] + [(.031 * big * math.cos(a), .012 + .021 * big * math.sin(a)) for a in np.linspace(0, math.pi / 2 - .02, 7)], "yolk", (.006, -.004, z), 24)


bpy.ops.wm.read_factory_settings(use_empty=True)
m = bpy.data.materials.new("HearthFood"); m.use_nodes = True; face = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"); tex = m.node_tree.nodes.new("ShaderNodeTexImage"); tex.image = picture()
m.node_tree.links.new(tex.outputs["Color"], face.inputs["Base Color"]); face.inputs["Roughness"].default_value = .82; m.use_backface_culling = False

pan = Thing()
pan.turned([(.001, 0), (.088, 0), (.104, .006), (.118, .030), (.128, .060)], "iron"); pan.turned([(.128, .060), (.134, .064), (.133, .069), (.124, .068)], "rim"); pan.turned([(.124, .068), (.112, .030), (.098, .010), (.001, .008)], "iron")
bar = [(.122 + .30 * k, 0, .050 + .055 * k ** .8) for k in np.linspace(0, 1, 9)]; pan.rod(bar, [.013, .012, .0105, .0095, .009, .009, .009, .009, .009], "iron", 8, .6)
pan.rod([(.40, 0, .101), (.42, 0, .105), (.46, 0, .110), (.50, 0, .114), (.535, 0, .117), (.548, 0, .118)], [.010, .0135, .0145, .0140, .0150, .009], "grip", 12)
pan.save("hearth_pan")

triv = Thing()   # Its back hooks over the grate's top bar at the origin; the ring is in front, along +X.
triv.rod([(.13 + .105 * math.cos(a), .105 * math.sin(a), .10) for a in np.linspace(0, TAU, 25)], .0075, "iron")
for s in (-1, 1):
    triv.rod([(.13 - .095, s * .05, .10), (.0, s * .05, .10), (-.016, s * .05, .092), (-.02, s * .05, .06)], .0075, "iron")
    triv.rod([(.13 + .05, s * .09, .10), (.085, s * .07, .0), (.012, s * .055, -.12)], .007, "iron")
triv.rod([(.13 - .105, 0, .10), (.13 + .105, 0, .10)], .006, "iron"); triv.save("hearth_trivet")

shell = Thing(); egg(shell, (0, 0, .032)); shell.save("ember_egg")
nest = Thing()
nest.turned([(.001, 0), (.10, 0), (.125, .02), (.138, .05), (.142, .066), (.134, .068), (.118, .04), (.09, .022), (.001, .02)], "wicker", wave=lambda a, r: .018 * math.sin(a * 22 + r * 300))
for i in range(210):
    a, r, tilt = rng.random() * TAU, .03 + .085 * rng.random() ** .6, rng.normal(0, .35); long = .05 + .05 * rng.random(); d = Vector((math.cos(a + math.pi / 2 + tilt), math.sin(a + math.pi / 2 + tilt), rng.normal(.05, .16))); c = Vector((r * math.cos(a), r * math.sin(a), .024 + .36 * r + .012 * rng.random()))
    nest.rod([c - d * long / 2, c + Vector((0, 0, .006)), c + d * long / 2], .0021, "straw", 4)
nest.save("egg_nest")
for name, done in (("egg_raw", False), ("egg_done", True)): t = Thing(); fried(t, 0, done); t.save(name)

mug = Thing(); mug.turned([(.001, 0), (.034, 0), (.040, .008), (.043, .045), (.041, .078)], "mug"); mug.turned([(.041, .078), (.042, .083), (.037, .083)], "lip"); mug.turned([(.037, .083), (.036, .05), (.030, .04)], "mug"); mug.turned([(.0366, .070), (.02, .0705), (.001, .0705)], "milk")
mug.rod([(.041 + .027 * math.sin(a), 0, .043 - .024 * math.cos(a)) for a in np.linspace(0, math.pi, 9)], .0058, "mug", 8)
mug.rod([((.004 + .0075 * a) * math.cos(a * 1.7), (.004 + .0075 * a) * math.sin(a * 1.7), .0712) for a in np.linspace(0, 3.4, 20)], .0022, "honey", 5); mug.save("honeyed_milk")
jar = Thing(); jar.turned([(.001, 0), (.036, 0), (.042, .008), (.043, .09), (.036, .104), (.034, .112), (.037, .118), (.037, .128), (.033, .130), (.031, .116)], "lip"); jar.turned([(.0435, .018), (.0445, .03), (.0445, .07), (.0435, .082)], "honey"); jar.turned([(.032, .112), (.001, .112)], "honey"); jar.save("honey_open")
plate = Thing(); plate.turned([(.001, 0), (.07, 0), (.094, .010), (.098, .016), (.092, .018), (.074, .010), (.001, .009)], "wood"); fried(plate, .010, True, .86)
for i in range(7): a = i * 2.4; c = Vector((.05 * math.cos(a), .05 * math.sin(a), .024)); plate.rod([c, c + Vector((.008 * math.cos(a * 3), .008 * math.sin(a * 3), .001))], .0022, "herb", 5)
plate.save("ember_eggs")

# One picture of the lot, to judge them by.
if "--look" in sys.argv:
    scene = bpy.context.scene; scene.render.engine = "BLENDER_EEVEE_NEXT"; scene.render.resolution_x, scene.render.resolution_y = 1600, 800; x = -.55
    for ob in bpy.data.objects:
        ob.hide_render = False; w = max(v.co.x for v in ob.data.vertices) - min(v.co.x for v in ob.data.vertices); ob.location.x = x - min(v.co.x for v in ob.data.vertices); x += w + .05
    wide = x + .55; cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); scene.collection.objects.link(cam); scene.camera = cam; mid = (x - .6) / 2 ; cam.location = (mid, -1.5, 1.25); cam.rotation_euler = (math.radians(51), 0, 0); cam.data.type = "ORTHO"; cam.data.ortho_scale = wide * 1.02
    sun = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN")); scene.collection.objects.link(sun); sun.data.energy = 3.5; sun.rotation_euler = (.6, .5, 0); scene.world = bpy.data.worlds.new("w"); scene.world.color = (.35, .36, .4); scene.view_settings.view_transform = "Standard"
    scene.render.filepath = os.path.join(os.path.dirname(OUT) if False else os.environ["TEMP"], "hearth_food.png"); bpy.ops.render.render(write_still=True)
