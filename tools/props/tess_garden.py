"""Tess's kitchen garden (#1154): the field past the mill bridge, worked by hand for years.

    blender -b --factory-startup -P tools/props/tess_garden.py -- assets/placeholder/crops/tess [NAME ...]

`field` is the two rows of runners and tomatoes, their beds, the path between and the wattle round
them, in metres about the field's own middle. The frames stand where the old ones did: six to a
row, their feet inside the boxes in runner_field.tscn. Blender's -Y is Godot's +Z.

Timber, rope, willow and stone are painted by painted_prop.gd. Everything that grows, and the
cloth, is one mesh each laid from leaves.webp (tess_leaves.py), whose second UV says how far a
corner blows about and to what beat (shaders/kitchen_garden.gdshader).
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
import kit  # noqa: E402
from mathutils import Matrix, Vector, noise  # noqa: E402

OUT = sys.argv[sys.argv.index("--") + 1]
BEAN, TOMATO, LETTUCE, RUBY, BASIL, CHARD, DAISY, POPPY, CLOTH, ONE, PLAIN = range(11)
UP = Vector((0, 0, 1))
FRAMES = (-2.7, -1.6, -.5, .55, 1.62, 2.7)
RIDGE = 1.80
# Godot's z of each row's middle, and the edges of its bed: the path side, then the far side.
BEANS, BEANS_BED = 1.59, (.52, 2.10)
FRUIT, FRUIT_BED = -1.63, (-.72, -2.16)
ENDS = (-3.22, 3.16)


def at(x, z, y=0.0):
    """A place by Godot's axes."""
    return Vector((x, -z, y))


class Growth:
    """Leaves, petals, fruit and stalks in one mesh."""

    def __init__(self, seed):
        self.verts, self.faces, self.uvs, self.tones, self.loose, self.ways = [], [], [], [], [], []
        self.luck = random.Random(seed)

    def corner(self, p, uv, tone, flex, beat, way, gloss=0.0):
        self.verts.append(p)
        self.uvs.append(uv)
        self.tones.append((*tone, 1 - gloss))
        self.loose.append((flex, beat))
        self.ways.append(way)
        return len(self.verts) - 1

    def sheet(self, cell, foot, along, face, long, wide, tone=(1, 1, 1), flex=(0, .03), droop=.3, cup=.2, rows=4, curl=0.0):
        """A leaf from its stalk at [foot], growing [along] and looking at [face]."""
        along = along.normalized()
        side = along.cross(face).normalized()
        out = side.cross(along).normalized()
        beat = self.luck.random()
        first = len(self.verts)
        p, way = foot.copy(), along
        for j in range(rows + 1):
            v = j / rows
            bend = droop * v * v
            way = (along * math.cos(bend) - out * math.sin(bend)).normalized()
            if j:
                p = p + way * long / rows
            lift = (out * math.cos(bend) + along * math.sin(bend)).normalized()
            for i in (-1, 0, 1):
                rise = cup * abs(i) * wide * .5 + curl * v * v * long
                q = p + side * i * wide * .5 + lift * rise
                normal = (lift - side * i * cup * .9 + UP * .25).normalized()
                uv = ((cell % 4 + .5 + i * .495) / 4, 1 - (cell // 4 + 1 - v * .985 - .008) / 4)
                light = (.86, 1.0, 1.08)[i + 1] * (.80 + .26 * v)
                self.corner(q, uv, [c * light for c in tone], flex[0] + (flex[1] - flex[0]) * v, beat, normal)
        for j in range(rows):
            for i in range(2):
                a = first + j * 3 + i
                self.faces.append((a, a + 1, a + 4, a + 3))

    def rope(self, path, thick, tone, flex=(0, 0), sides=4, gloss=0.0):
        """A stalk or a pod."""
        beat, first = self.luck.random(), len(self.verts)
        thick = thick if isinstance(thick, (list, tuple)) else [thick] * len(path)
        side = (path[1] - path[0]).orthogonal().normalized()
        for j, p in enumerate(path):
            t = (path[min(j + 1, len(path) - 1)] - path[max(j - 1, 0)]).normalized()
            side = (side - t * side.dot(t)).normalized()
            other = t.cross(side)
            for i in range(sides):
                a = math.tau * i / sides
                out = side * math.cos(a) + other * math.sin(a)
                light = .82 + .22 * max(0, out.z) + .06 * math.sin(j * 1.7)
                self.corner(p + out * thick[j], (.93, .06), [c * light for c in tone],
                            flex[0] + (flex[1] - flex[0]) * j / (len(path) - 1), beat, out, gloss)
        for j in range(len(path) - 1):
            for i in range(sides):
                k = (i + 1) % sides
                self.faces.append((first + j * sides + i, first + j * sides + k, first + (j + 1) * sides + k, first + (j + 1) * sides + i))

    def ball(self, centre, size, tone, ribs=0, squash=.8, flex=.01, gloss=.6, low=(.7, .6, .5), rings=7, sides=15):
        beat, first = self.luck.random(), len(self.verts)
        for j in range(rings + 1):
            b = math.pi * j / rings
            for i in range(sides):
                a = math.tau * i / sides
                r = size * (1 - (.10 * (.5 + .5 * math.cos(a * ribs)) if ribs else 0))
                n = Vector((math.sin(b) * math.cos(a), math.sin(b) * math.sin(a), math.cos(b)))
                dip = .22 * size * math.exp(-(b * 2.4) ** 2)
                crease = 1 - (.22 * (.5 + .5 * math.cos(a * ribs)) if ribs else 0)
                # A big one is still green at its shoulders.
                green = max(0, n.z - .35) / .65 * (.75 if size > .1 else 0)
                hue = [c + (d - c) * green for c, d in zip(tone, (.42, .40, .05))]
                k = [c * crease * (l + (1 - l) * (n.z * .5 + .5)) for c, l in zip(hue, low)]
                self.corner(centre + Vector((n.x * r, n.y * r, n.z * r * squash - dip)), (.93, .06), k, flex, beat, n, gloss)
        for j in range(rings):
            for i in range(sides):
                k = (i + 1) % sides
                self.faces.append((first + j * sides + i, first + (j + 1) * sides + i, first + (j + 1) * sides + k, first + j * sides + k))

    def build(self, name):
        me = bpy.data.meshes.new(name)
        me.from_pydata(self.verts, [], self.faces)
        coat = bpy.data.materials.new(name)
        coat.use_nodes = True
        coat.use_backface_culling = False
        paint = coat.node_tree.nodes.new("ShaderNodeVertexColor")
        paint.layer_name = "Col"
        face = coat.node_tree.nodes["Principled BSDF"]
        coat.node_tree.links.new(paint.outputs["Color"], face.inputs["Base Color"])
        coat.node_tree.links.new(paint.outputs["Alpha"], face.inputs["Alpha"])
        me.materials.append(coat)
        tint = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        for i, c in enumerate(self.tones):
            # Halved, so that a leaf can be lit brighter than its picture.
            tint.data[i].color = (*[min(1, x * .5) for x in c[:3]], c[3])
        me.color_attributes.active_color = tint
        first, second = me.uv_layers.new(name="UVMap"), me.uv_layers.new(name="Loose")
        for loop in me.loops:
            first.data[loop.index].uv = self.uvs[loop.vertex_index]
            second.data[loop.index].uv = self.loose[loop.vertex_index]
        for f in me.polygons:
            f.use_smooth = True
        me.normals_split_custom_set_from_vertices([w.normalized() for w in self.ways])
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        print("GARDEN", name, len(me.polygons), "faces")
        return ob


# What grows ------------------------------------------------------------------------------------

def warm(luck, spread=.16):
    k = 1 + luck.uniform(-spread, spread)
    gold = luck.uniform(-.06, .13)
    return (k * (1 + gold), k, k * (1 - gold * 1.6))


def daisies(g, foot, n, reach, tall=.22, size=.055):
    for i in range(n):
        a, r = i * 2.4 + g.luck.uniform(-.4, .4), reach * math.sqrt((i + .5) / n)
        base = foot + Vector((math.cos(a) * r, math.sin(a) * r, 0))
        lean = Vector((math.cos(a), math.sin(a), 0)) * .35 + Vector((g.luck.uniform(-.2, .2), g.luck.uniform(-.2, .2), 1))
        top = base + lean.normalized() * tall * g.luck.uniform(.65, 1.15)
        g.rope([base, base.lerp(top, .5) + Vector((0, 0, .01)), top], .0035, (.16, .28, .06), (0, .03), 3)
        look = (lean + Vector((g.luck.uniform(-.5, .5), g.luck.uniform(-.5, .5), .2))).normalized()
        flower(g, top, look, size * g.luck.uniform(.8, 1.2), DAISY, .03)
        for k in range(3):
            b = g.luck.uniform(0, math.tau)
            g.sheet(ONE, base, Vector((math.cos(b), math.sin(b), g.luck.uniform(.6, 1.4))), UP, g.luck.uniform(.08, .15), .035, warm(g.luck), (0, .012), .5, .1, 2)


def flower(g, centre, look, size, cell=DAISY, flex=.03, tone=(1, 1, 1)):
    side = look.orthogonal().normalized()
    g.sheet(cell, centre - side * size, side, look, size * 2, size * 2, tone, (flex, flex), 0, .22, 2)


def star(g, centre, look, size, tone, flex, petals=5, heart=None):
    """A small open flower of its own colour."""
    side = look.orthogonal().normalized()
    other = look.cross(side)
    first = g.corner(centre, (.93, .06), heart or [c * .7 for c in tone], flex, .3, look)
    for i in range(petals):
        a = math.tau * i / petals
        tip = side * math.cos(a) + other * math.sin(a)
        for w, r, lift in ((-.42, .72, .16), (0, 1, .22), (.42, .72, .16)):
            q = side * math.cos(a + w) + other * math.sin(a + w)
            g.corner(centre + q * size * r + look * size * lift, (.93, .06), tone, flex, .3, (look + tip * .4).normalized())
        n = first + 1 + i * 3
        g.faces.append((first, n, n + 1, n + 2))


def lettuce(g, foot, size=.19, cell=LETTUCE):
    for ring, (n, tilt, long, wide) in enumerate(((8, .42, 1.12, 1.05), (7, .85, 1.0, .95), (5, 1.18, .82, .75), (4, 1.42, .62, .5))):
        for i in range(n):
            a = math.tau * (i + ring * .37) / n + g.luck.uniform(-.15, .15)
            out = Vector((math.cos(a), math.sin(a), 0))
            t = tilt + g.luck.uniform(-.1, .1)
            along = out * math.cos(t) + UP * math.sin(t)
            face = UP * math.cos(t) - out * math.sin(t)
            shade = .78 + ring * .13
            tone = [c * shade for c in warm(g.luck, .08)]
            g.sheet(cell, foot + out * .012 * (4 - ring) + UP * .015 * ring, along, face, size * long, size * wide, tone, (0, .006), .75, .34, 4, .10)


def leafy(g, foot, cell, n=12, tall=.26, wide=.5, flex=.02):
    for i in range(n):
        a = i * 2.4 + g.luck.uniform(-.3, .3)
        k = 1 - .5 * i / n
        out = Vector((math.cos(a), math.sin(a), 0))
        up = g.luck.uniform(.9, 1.9) * (.5 + k)
        along = (out + UP * up).normalized()
        long = tall * g.luck.uniform(.75, 1.1)
        stem = foot + out * .02
        tip = stem + along * long * .45
        g.rope([stem, tip], .004, (.20, .30, .07) if cell != CHARD else (.42, .04, .06), (0, flex * .4), 3)
        g.sheet(cell, tip, (along + out * .35), UP - out * .2, long * .75, long * wide, warm(g.luck), (flex * .4, flex), .7, .25, 3)


def climb(g, base, top, cell, first=.12, gap=.105, big=.25, small=.13, out=None, flower_tone=None):
    """A vine wound up a cane, its leaves held out to the light on side [out]."""
    luck, path = g.luck, []
    way = top - base
    side = way.orthogonal().normalized()
    other = way.normalized().cross(side)
    turns = luck.uniform(2.2, 3.2)
    for j in range(23):
        t = j / 22
        a = t * turns * math.tau + luck.uniform(0, .3)
        path.append(base + way * t + (side * math.cos(a) + other * math.sin(a)) * .032)
    g.rope(path, [.0085 - .004 * j / 22 for j in range(23)], (.20, .33, .07), (0, .006))
    length, d, i = way.length, first, 0
    while d < length:
        t = d / length
        p = base + way * t
        a = i * 2.4 + luck.uniform(-.5, .5)
        spread = Vector((math.cos(a), math.sin(a) * .7, 0)) + out * luck.uniform(.35, .95)
        spread.z = 0
        spread.normalize()
        size = (big + (small - big) * t ** 1.2) * luck.choice((.55, .72, .9, 1.0, 1.2, 1.32)) * luck.uniform(.9, 1.1)
        hold = p + spread * size * .55 + UP * size * luck.uniform(.10, .35)
        g.rope([p, p.lerp(hold, .5) + UP * .015, hold], .0032, (.24, .36, .09), (.004, .016), 3)
        droop = (spread * luck.uniform(.35, .8) - UP * luck.uniform(.45, 1.0) + Vector((luck.uniform(-.4, .4), luck.uniform(-.2, .2), 0)))
        # Low leaves lie in the shade of the rest.
        k = .70 + .42 * min(1, t * 1.5)
        tone = [c * k for c in warm(luck)]
        g.sheet(cell, hold, droop, (spread + UP * .7), size * 1.1, size * (1.0 if cell == BEAN else 1.15), tone, (.016, .016 + size * .13), .55, .16, 4)
        if flower_tone and luck.random() < .34 and t > .2:
            f = hold.lerp(p, .35) + UP * .02 + spread * .02
            for _ in range(luck.choice((1, 2, 3))):
                star(g, f + Vector((luck.uniform(-.04, .04), luck.uniform(-.04, .04), luck.uniform(-.03, .05))),
                     (spread + UP * .5).normalized(), luck.uniform(.021, .030), flower_tone, .02, 5, (.42, .30, .06))
        d += gap * luck.uniform(.6, 1.6)
        i += 1


def pods(g, p, out, n):
    for i in range(n):
        long = g.luck.uniform(.22, .38)
        q = p + Vector((g.luck.uniform(-.07, .07), 0, 0)) + out * g.luck.uniform(.02, .07)
        bow = out * g.luck.uniform(.01, .05) + Vector((g.luck.uniform(-.02, .02), 0, 0))
        path = [q + bow * math.sin(j / 5 * math.pi) - UP * long * j / 5 for j in range(6)]
        g.rope(path, [.003, .0125, .0150, .0145, .0120, .002], (.50, .66, .10), (.008, .034), 5, .8)


def tomatoes(g, p, out, n, size=.088, ripe=None):
    luck = g.luck
    for i in range(n):
        s = size * luck.uniform(.72, 1.15)
        c = p + out * luck.uniform(.03, .10) + Vector((luck.uniform(-.10, .10), 0, -.09 * i - luck.uniform(.03, .09)))
        tone = ripe or luck.choice(((.78, .055, .022), (.72, .045, .020), (.85, .20, .025), (.80, .11, .02)))
        g.ball(c, s, tone, luck.choice((7, 8, 9)), rings=12 if size > .1 else 7, sides=36 if size > .1 else 15)
        cap = c + UP * s * .62
        for k in range(5):
            a = math.tau * k / 5 + i
            g.sheet(ONE, cap, Vector((math.cos(a), math.sin(a), .30)), UP, s * 1.15, s * .42, (.95, 1, .8), (.01, .01), 1.5, .1, 3)
        g.rope([cap, cap + UP * .035 + out * -.01, p + UP * .02], .0045 + s * .035, (.22, .34, .08), (.01, .006), 3)


def thyme(seed=4):
    """The flowering thyme by the can: a round, loose cushion of wiry stalks, thick with flowers."""
    kit.clear()
    green, bloom = Growth(seed), Growth(seed + 1)
    luck = green.luck
    for i in range(64):
        a = i * 2.39996
        r = math.sqrt((i + .5) / 64)
        out = Vector((math.cos(a), math.sin(a), 0))
        base = out * .17 * r + UP * -.02
        tall = (.56 - .15 * r * r) * luck.uniform(.82, 1.14)
        lean = r * luck.uniform(.50, .82)
        path = [base + (out * math.sin(lean * t) + UP * math.cos(lean * t * .82)) * tall * t for t in (0, .25, .5, .75, 1)]
        green.rope(path, [.005, .004, .0035, .003, .002], (.23, .24, .10), (0, .045), 3)
        for k in range(20):
            t = .06 + .78 * k / 20
            j = min(3, int(t * 4))
            p = path[j].lerp(path[j + 1], t * 4 - j)
            b = k * 2.1 + luck.uniform(-.4, .4)
            way = Vector((math.cos(b), math.sin(b), luck.uniform(.3, 1.1)))
            shade = .55 + .75 * min(1, p.z / .34)
            green.sheet(BASIL, p, way, UP, luck.uniform(.044, .064), .030, [c * shade for c in (1.12, 1.05, .85)], (.045 * t, .045 * t + .006), .3, .1, 1)
        if luck.random() < .80:
            hues = ((.56, .24, .56), (.64, .29, .57), (.74, .36, .58), (.48, .21, .57))
            for whorl in range(6):
                t = 1 - whorl * .070
                p = path[3].lerp(path[4], (t - .75) * 4)
                wide = (.010, .019, .026, .028, .026, .020)[whorl]
                for k in range(6 if whorl else 3):
                    b = math.tau * k / 6 + whorl * .5 + luck.uniform(-.2, .2)
                    side = Vector((math.cos(b), math.sin(b), luck.uniform(.0, .5))).normalized()
                    tone = [min(1, c * luck.uniform(.90, 1.28)) for c in luck.choice(hues)]
                    star(bloom, p + side * wide, (side + UP * .45).normalized(), luck.uniform(.0145, .0205), tone, .045, 4, (.95, .80, .92))
    green.build("Green")
    bloom.build("Bloom")
    write("thyme")


# What was built --------------------------------------------------------------------------------

def timber(luck):
    bark = kit.coat("WoodPale", kit.hexed("c2965c"))
    old = kit.coat("Wood", kit.hexed("a87f52"))
    cane = kit.coat("Wood2", kit.hexed("7f5f3e"))
    twine = kit.coat("Rope2", kit.hexed("8a6b43"))
    cut = kit.coat("WoodPale2", kit.hexed("d9b073"))
    rope = kit.coat("Rope", kit.hexed("bf9862"))
    made = []

    def pole(a, b, thick, coat, seed, knots=2, sides=10):
        """A peeled branch, never quite straight, sawn across at its ends."""
        way = (b - a).normalized()
        s = way.orthogonal().normalized()
        t = way.cross(s)
        n = max(5, int((b - a).length / .16))
        path, radii = [], []
        for j in range(n + 1):
            q = j / n
            bow = math.sin(q * math.pi) * thick * .5
            path.append(a.lerp(b, q) + s * (bow * math.sin(seed) + thick * .22 * noise.noise(Vector((seed, q * 3, 0))))
                        + t * (bow * math.cos(seed * 1.7) + thick * .22 * noise.noise(Vector((seed, q * 3, 9)))))
            radii.append(thick * (1.06 - .20 * q) * (1 + .12 * noise.noise(Vector((seed * 3.1, q * 5, 4)))))
        for _ in range(knots):
            k = luck.randrange(1, n)
            radii[k] *= 1.13
        made.append(kit.paint(kit.sweep("Pole", path, radii, coat, sides, 1.0, .20, seed), .30, 7, None, seed))
        for end, r, w in ((path[0], radii[0], -way), (path[-1], radii[-1], way)):
            made.append(kit.paint(kit.sweep("Sawn", [end, end + w * .004], [r * .97, r * .84], cut, sides, 1, .15, seed), .3, 30))
        return path

    def bind(p, along, thick, turns, seed, tail=True):
        """Rope wound round and round, one turn over the last, with its end left hanging."""
        along = along.normalized()
        s = along.orthogonal().normalized()
        o = along.cross(s)
        path = []
        for j in range(turns * 9 + 1):
            a = math.tau * j / 9
            h = (j / (turns * 9) - .5) * turns * .026
            path.append(p + (s * math.cos(a) + o * math.sin(a)) * (thick + .011 + .004 * math.sin(j * 1.3 + seed)) + along * h)
        made.append(kit.paint(kit.sweep("Lash", path, .0145, rope, 5, 1, .1, seed), .22, 30, None, seed))
        if tail:
            out = (path[-1] - p).normalized()
            made.append(kit.paint(kit.sweep("Tail", kit.curve([path[-1], path[-1] + out * .03 - UP * .04, path[-1] + out * .035 - UP * .13], 4), [.0085] * 9, rope, 5), .2, 30))

    for row, z in enumerate((BEANS, FRUIT)):
        for i, x in enumerate(FRAMES):
            seed = row * 17 + i * 3.7 + 1
            ends = i in (0, 5)
            stout = .076 if ends else .054
            j = luck.uniform(-.05, .05)
            tops = []
            for k, s in enumerate((-1, 1)):
                foot = at(x + j + s * .045, z + s * (.45 if ends else .36), -.06)
                top = at(x - j * .5 - s * .03, z - s * (.12 if ends else .085), RIDGE + (.27 if ends else .19) + luck.uniform(-.03, .05))
                pole(foot, top, stout, bark if (i + k + row) % 3 else old, seed + k)
                tops.append((foot, top))
            cross = at(x, z, RIDGE - .035)
            for s, wide in ((.55, 5), (-.5, 5)) if ends else ((.55, 3), (-.5, 2)):
                bind(cross, Vector((s, .1 * s, 1)), .125 if ends else .100, wide, seed + s, s > 0)
            for k, (foot, top) in enumerate(tops):
                if i in (0, 5) or (i + k) % 2:
                    bind(foot.lerp(top, .56), top - foot, stout * .96, 4, seed + k, False)
        # The ridge is three poles, lapped where they are tied.
        for k, (a, b) in enumerate(((-2.98, -.98), (-1.25, 1.22), (.92, 2.99))):
            up = RIDGE + .055 + (.035 if k == 1 else 0)
            pole(at(a, z + .02 * k, up - .01), at(b, z - .015 * k, up + luck.uniform(-.01, .02)), .052, bark if k != 1 else old, row * 9 + k + 40, 3)
        for x in (-1.1, 1.08):
            bind(at(x, z, RIDGE + .07), Vector((1, 0, 0)), .076, 5, x)
        # Thin canes between, for the vines.
        for x in canes():
            for s in (-1, 1):
                pole(at(x + luck.uniform(-.03, .03), z + s * .33, -.04), at(x + luck.uniform(-.05, .05), z + s * .035, RIDGE + .10), .014, cane, x * 9 + s, 1, 6)
        # Two lines of string, for the shoots to find.
        for s in (-1, 1):
            for up in (.62, 1.18):
                f = 1 - up / 2
                path = [at(x, z + s * .35 * (f + .06), up - .025 * math.sin((x + 3) * math.pi * 1.8) ** 2) for x in [-2.75 + .22 * n for n in range(26)]]
                made.append(kit.paint(kit.sweep("String", path, .0036, twine, 4), .2, 30))
    return made


def canes():
    return [(a + b) / 2 + d for a, b in zip(FRAMES, FRAMES[1:]) for d in (-.19, .19)]


def around(bed):
    """The wattle's line: rounded at the corners, along the path and a little up the far side."""
    near, far = bed
    s = 1 if far > near else -1
    r = .30
    line = []
    for (x, z), a0 in (((ENDS[1] - r, far - s * r), 0), ((ENDS[1] - r, near + s * r), 1), ((ENDS[0] + r, near + s * r), 2), ((ENDS[0] + r, far - s * r), 3)):
        for k in range(5):
            c, d = math.cos(k * math.pi / 8), math.sin(k * math.pi / 8)
            turn = ((d, c), (c, -d), (-d, -c), (-c, d))[a0]
            line.append(Vector((x + turn[0] * r, z + turn[1] * s * r, 0)))
    line.append(line[0].copy())
    return line


def spaced(line, gap):
    total = sum((b - a).length for a, b in zip(line, line[1:]))
    n = max(2, round(total / gap))
    out, i, gone = [], 0, 0.0
    for k in range(n):
        want = total * k / n
        while gone + (line[i + 1] - line[i]).length < want:
            gone += (line[i + 1] - line[i]).length
            i += 1
        seg = line[i + 1] - line[i]
        out.append((line[i] + seg * ((want - gone) / seg.length), seg.normalized()))
    return out


def wattle(luck):
    """Split willow woven in and out of stakes, low enough to lean over."""
    willow = [kit.coat("Wood%d" % n, kit.hexed(c)) for n, c in ((3, "9a6a3a"), (4, "80552f"), (5, "b08449"))]
    pale = kit.coat("WoodPale", kit.hexed("b58a55"))
    cut = kit.coat("WoodPale2", kit.hexed("d9b073"))
    made = []
    for b, bed in enumerate((BEANS_BED, FRUIT_BED)):
        spots = spaced(around(bed), .125)
        spots = spots[:len(spots) // 4 * 4]
        n = len(spots)
        for i in range(0, n, 4):
            p, way = spots[i]
            tall = .255 + luck.uniform(-.02, .06)
            foot, lean = at(p.x, p.y, -.10), Vector((luck.uniform(-.02, .02), luck.uniform(-.02, .02), 0))
            made.append(kit.paint(kit.sweep("Stake", [foot, foot + UP * .15 + lean * .5, foot + UP * (tall + .1) + lean], [.026, .024, .021], pale, 8, 1, .2, i + b), .3, 9, None, i))
            top = foot + UP * (tall + .1) + lean
            made.append(kit.paint(kit.sweep("Sawn", [top, top + UP * .004], [.021, .018], cut, 8), .2, 30))
        for layer in range(8):
            h = .020 + layer * .0265
            start = luck.randrange(0, 12)
            coat = luck.choice(willow)
            i = 0
            while i < n:
                run = min(luck.randrange(17, 30), n - i)
                path, thick = [], []
                for k in range(run + 2):
                    p, way = spots[(start + i + k) % n]
                    side = Vector((-way.y, way.x, 0))
                    weave = math.cos((start + i + k) * math.pi / 4) * (.031 if layer % 2 else -.031)
                    q = p + side * weave
                    path.append(at(q.x, q.y, h + .010 * noise.noise(Vector((q.x * 3, q.y * 3, layer))) + luck.uniform(-.002, .002)))
                    thick.append(.0150 - .004 * k / run)
                made.append(kit.paint(kit.sweep("Rod", path, thick, luck.choice(willow), 6, .8, .12, i + layer), .34, 12, None, layer * 7 + i))
                i += run
    return made


def stones(luck):
    """Flat stones down the path, sunk and worn."""
    slab = kit.coat("Flag", kit.hexed("c79f6c"))
    made = []
    x = 3.52
    for i in range(8):
        wide = luck.uniform(.20, .27) * (1.15 if i < 3 else 1)
        c = at(x, -.10 + luck.uniform(-.10, .10), 0)
        ring = []
        for k in range(18):
            a = math.tau * k / 18
            r = wide * (1 + .09 * abs(math.sin(a * 2.5 + i)) + .22 * noise.noise(Vector((math.cos(a) * 1.2 + i * 4, math.sin(a) * 1.2, i))))
            ring.append(Vector((math.cos(a) * r * .78, math.sin(a) * r * 1.12, 0)))
        verts, faces = [], []
        for h, s in ((-.05, 1.02), (.016, 1.0), (.031, .93), (.036, .78), (.034, .35)):
            verts += [c + Vector((q.x * s, q.y * s, h + (.006 * noise.noise(Vector((q.x * 6, q.y * 6, i))) if h > 0 else 0))) for q in ring]
        for j in range(4):
            for k in range(18):
                m = (k + 1) % 18
                faces.append((j * 18 + k, j * 18 + m, (j + 1) * 18 + m, (j + 1) * 18 + k))
        faces.append(tuple(4 * 18 + k for k in range(18)))
        made.append(kit.paint(kit.thing("Slab", verts, faces, slab), .22, 7, None, i))
        x -= wide * 1.56 + luck.uniform(.38, .50)
    # Stones turned up by the fork, left at the edges.
    for i in range(46):
        side = luck.choice((-1, 1))
        q = at(luck.uniform(-3.4, 3.7), luck.choice((luck.uniform(-.62, .42), luck.uniform(2.2, 2.75), luck.uniform(-2.75, -2.3))), .004)
        s = luck.uniform(.012, .035)
        bit = kit.block("Pebble", (s * 2, s * 1.5, s), slab, q, s * .3, s * .2, 1, i, luck.uniform(0, 3))
        made.append(kit.paint(bit, .3, 20, None, i))
    return made


def soil():
    """Dark, forked earth: heaped in the beds, trodden down the middle, feathered at its rim."""
    nx, ny = 150, 112
    verts, tones = [], []
    beds = (BEANS_BED, FRUIT_BED)
    for j in range(ny + 1):
        for i in range(nx + 1):
            x, z = -3.93 + 7.86 * i / nx, -2.93 + 5.86 * j / ny
            q = Vector((x, z, 0))
            h = .012 * noise.noise(q * 2.1) + .007 * noise.noise(q * 6.3)
            dark = 1.0
            inside = 0.0
            for near, far in beds:
                lo, hi = min(near, far), max(near, far)
                edge = min(z - lo, hi - z, x - ENDS[0], ENDS[1] - x)
                inside = max(inside, min(1, max(0, edge / .16)))
            if inside > 0:
                clod = abs(noise.noise(q * 9.5)) * .034 + abs(noise.noise(q * 21)) * .016
                # Drawn up along the row in ridges.
                h += inside * (.050 + clod + .014 * math.sin(z * 21 + noise.noise(q * 2) * 2))
                dark = 1 - inside * (.40 - clod * 6)
            else:
                trod = max(0, 1 - abs(z + .10) / .55)
                h -= .008 * trod
                dark = 1 + .22 * trod
            rim = min(1, min(3.93 - abs(x), 2.93 - abs(z)) / .14)
            h -= .06 * (1 - max(0, rim)) ** 2
            dark *= 1 + .26 * noise.noise(q * 1.3) + .16 * noise.noise(q * 4.7)
            base = kit.hexed("7d6248")
            verts.append(at(x, z, h))
            tones.append([c * dark * k for c, k in zip(base, (1, 1 - .05 * inside, 1 - .10 * inside))])
    faces = [(j * (nx + 1) + i, (j + 1) * (nx + 1) + i, (j + 1) * (nx + 1) + i + 1, j * (nx + 1) + i + 1) for j in range(ny) for i in range(nx)]
    me = bpy.data.meshes.new("Soil")
    me.from_pydata(verts, [], faces)
    coat = kit.coat("Soil", (1, 1, 1))
    me.materials.append(coat)
    tint = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    for i, c in enumerate(tones):
        tint.data[i].color = (*c, 1)
    me.color_attributes.active_color = tint
    ob = bpy.data.objects.new("Soil", me)
    bpy.context.scene.collection.objects.link(ob)
    kit.tidy(ob)
    if me.polygons[0].normal.z < 0:
        me.flip_normals()
    return ob


def rags(luck):
    """Strips torn from an old apron, tied where the frames cross."""
    g = Growth(31)
    for row, z in enumerate((BEANS, FRUIT)):
        for i, (x, long) in enumerate(((2.74, .72), (1.62, .42), (-.5, .44), (-2.7, .42)) if row == 0 else ((2.74, .84), (.55, .44), (-1.6, .38), (-2.72, .36))):
            s = -1 if row == 0 else 1
            knot = at(x + .05, z + s * .06, RIDGE - .06)
            for tail, (size, fall) in enumerate(((1, 1.05), (.62, 1.9))):
                strip(g, knot, Vector((.28 + .2 * tail, 1.0, -fall)), long * size * .85, .25 * (1 - .25 * tail))
            g.ball(knot, .040, (.50, .085, .09), 5, .8, 0, 0, (.6, .6, .6), 5, 9)
    return g.build("Cloth")


def strip(g, knot, way, long, wide):
    """One tail of a tie, gathered at the knot. It blows further the further it is from there."""
    way = way.normalized()
    side = way.cross(UP).normalized()
    out = side.cross(way)
    first, rows, across, beat = len(g.verts), 16, 8, g.luck.random()
    torn = [g.luck.uniform(.88, 1.10) for _ in range(across + 1)]
    twist = g.luck.choice((-1, 1)) * g.luck.uniform(.8, 1.2)
    for j in range(rows + 1):
        v = j / rows
        turn = twist * v
        edge = side * math.cos(turn) + out * math.sin(turn)
        face = out * math.cos(turn) - side * math.sin(turn)
        gather = .22 + .78 * min(1, v * 2.2) ** .7
        for i in range(across + 1):
            u = i / across - .5
            fold = math.sin(u * 13 + v * 5 + beat * 6) * .038 * (1 - .3 * v)
            p = knot + way * long * v * (1 + (torn[i] - 1) * v) + edge * u * wide * gather + face * (fold + .05 * math.sin(v * 5 + beat * 4) * v) - UP * .30 * long * v * v
            light = (1.0 + 8 * fold) * (.86 + .16 * v)
            uv = ((CLOTH % 4 + .03 + (u + .5) * .94) / 4, 1 - (CLOTH // 4 + .02 + v * .96) / 4)
            g.corner(p, uv, (light, light, light), .30 * long * v ** 1.3, beat, (face + edge * math.cos(u * 13 + v * 5 + beat * 6) * .35).normalized())
    for j in range(rows):
        for i in range(across):
            a = first + j * (across + 1) + i
            g.faces.append((a, a + 1, a + across + 2, a + across + 1))


def field():
    kit.clear()
    luck = random.Random(12)
    soil()
    wood = kit.joined("Timber", timber(luck))
    kit.joined("Wattle", wattle(luck))
    kit.joined("Stones", stones(luck))
    print("GARDEN Timber", len(wood.data.polygons), "Wattle", len(bpy.data.objects["Wattle"].data.polygons))

    beans, fruit = Growth(3), Growth(5)
    posts = sorted([*canes(), -2.62, 2.60])
    for x in posts:
        for s in (-1, 1):
            out = at(0, s)
            foot, top = at(x, BEANS + s * .35, .03), at(x + luck.uniform(-.08, .08), BEANS + s * .04, RIDGE + .04)
            climb(beans, foot, top.lerp(foot, luck.uniform(0, .10)), BEAN, .10, .235, .35, .17, out, (1.7, 1.62, 1.45))
            if luck.random() < .85:
                up = luck.uniform(.55, .85)
                pods(beans, foot.lerp(top, up) + out * .07, out, luck.choice((3, 4, 5)))
    for i, x in enumerate(posts):
        for s in (-1, 1):
            out = at(0, s)
            foot, top = at(x, FRUIT + s * .35, .03), at(x + luck.uniform(-.08, .08), FRUIT + s * .04, RIDGE + .04)
            if i % 3 == 0:
                climb(fruit, foot, top, BEAN, .22, .23, .34, .20, out, (1.75, 1.15, .12))
            else:
                climb(fruit, foot, foot.lerp(top, luck.uniform(.72, .93)), TOMATO, .10, .185, .43, .25, out, (1.6, 1.2, .16))
                for up in (luck.uniform(.18, .32), luck.uniform(.40, .62)):
                    if luck.random() < (.85 if s > 0 else .4):
                        tomatoes(fruit, foot.lerp(top, up) + out * .09, out, luck.choice((1, 1, 2)))
    # The best of them, by the path where you come in.
    tomatoes(fruit, at(2.38, FRUIT + .36, .62), at(0, 1), 1, .125)
    tomatoes(fruit, at(1.92, FRUIT + .30, .98), at(0, 1), 1, .112, (.86, .24, .025))
    # Shoots that have run out of cane feel along the ridge.
    for g, z in ((beans, BEANS), (fruit, FRUIT)):
        for k in range(13):
            x = -2.85 + k * .46
            path = [at(x + .11 * j, z + .07 * math.sin(j * 1.9 + k), RIDGE + .11 + .035 * math.sin(j * 1.3 + k)) for j in range(7)]
            if k % 3 == 0:
                end = path[-1]
                path += [end + Vector((.05 * math.sin(a * .9), .03 * math.cos(a * .9), .020 * a)) for a in range(1, 6)]
            g.rope(path, [.0065 - .0045 * j / len(path) for j in range(len(path))], (.25, .40, .09), (0, .02))
            for j in range(0, 7, 2):
                a = luck.uniform(0, math.tau)
                g.sheet(BEAN, path[j], Vector((math.cos(a), math.sin(a), luck.uniform(-.3, .9))), UP + Vector((.2, 0, 0)), luck.uniform(.10, .17), .13, [c * 1.16 for c in warm(luck)], (.006, .032), .5, .2, 3)

    # The low crops. supper_garden.gd stands what the player can look at in the gaps.
    low = Growth(8)
    kept = {BEANS: (.90, -.92, -2.55), FRUIT: (1.79, -.22, -2.31)}
    for row, z, rows in ((BEANS, .82, (.80, 2.02)), (FRUIT, -.96, (-.93, -2.05))):
        x, k = 2.86, 0
        while x > -3.0:
            if all(abs(x - q) > .60 for q in kept[row]):
                kind = (LETTUCE, RUBY, LETTUCE, BASIL, RUBY, CHARD)[k % 6] if row == BEANS else (BASIL, LETTUCE, RUBY, LETTUCE, CHARD, RUBY)[k % 6]
                p = at(x, rows[0] + low.luck.uniform(-.03, .03), .055)
                if kind in (LETTUCE, RUBY):
                    lettuce(low, p, low.luck.uniform(.19, .25), kind)
                else:
                    leafy(low, p, kind, 13, .30, .55)
                k += 1
            x -= .40
        for n in range(8):
            leafy(low, at(-2.9 + n * .82 + low.luck.uniform(-.1, .1), rows[1], .05), (CHARD, BASIL)[n % 2], 9, .24, .55)
    for x, z, n in ((2.96, 1.05, 9), (2.90, 1.90, 8), (2.45, .66, 6), (.25, .64, 6), (-1.7, .64, 7), (2.9, -2.02, 7), (-.95, -.80, 5), (-2.95, -.95, 7)):
        daisies(low, at(x, z, .05), n, .16, .20, .036)
    beans.build("Beans")
    fruit.build("Fruit")
    low.build("Low")
    rags(luck)
    write("field")


def patch(name, seed):
    """Something for the player to look at in a bed: a metre of one crop, along the row."""
    kit.clear()
    g = Growth(seed)
    luck = g.luck
    for i in range(3):
        p = Vector(((i - 1) * .42, .06 if i % 2 else -.05, 0))
        if name == "lettuces":
            lettuce(g, p, luck.uniform(.19, .22), LETTUCE)
        elif name == "onions":
            for k in range(3):
                q = p + Vector((luck.uniform(-.13, .13), luck.uniform(-.09, .09), .03))
                g.ball(q, .044, (.62, .36, .13), 10, .92, 0, .35, (.7, .55, .4))
                for _ in range(6):
                    a = luck.uniform(0, math.tau)
                    out = Vector((math.cos(a), math.sin(a), 0)) * luck.uniform(.03, .13)
                    tall = luck.uniform(.24, .38)
                    path = [q + UP * .035 + out * t * t + UP * tall * t * (1 - .22 * t * t) for t in (0, .3, .6, .85, 1)]
                    g.rope(path, [.010, .009, .0075, .005, .001], (.25, .42, .16), (0, .04), 5)
        elif name in ("tomatoes", "chillies"):
            top = p + UP * .52
            g.rope([p, p + UP * .26 + Vector((.02, 0, 0)), top], [.010, .008, .005], (.22, .32, .08), (0, .01), 5)
            for k in range(11):
                a, h = k * 2.4, .10 + .040 * k
                out = Vector((math.cos(a), math.sin(a), .55))
                g.sheet(TOMATO if name == "tomatoes" else BASIL, p + UP * h, out, UP, .24 - .010 * k, .20 if name == "tomatoes" else .10, warm(luck), (.004, .03), .7, .15, 3)
            for k in range(2 if name == "tomatoes" else 6):
                a = k * 2.4 + i - 1.2
                out = Vector((math.cos(a), math.sin(a), 0))
                q = p + out * .13 + UP * (.34 - .05 * k if name == "tomatoes" else .24 + .045 * k)
                if name == "tomatoes":
                    tomatoes(g, q, out, 1, .060)
                else:
                    path = [q + out * .012 * math.sin(t * 3) - UP * .095 * t for t in (0, .2, .5, .8, 1)]
                    g.rope(path, [.005, .016, .015, .009, .002], (.82, .05, .02), (.006, .016), 6, .6)
        elif name == "parsley":
            leafy(g, p, TOMATO, 22, .22, .85, .02)
        else:
            for k in range(4):
                q = p + Vector((luck.uniform(-.15, .15), luck.uniform(-.09, .09), 0))
                g.rope([q, q + UP * .07, q + UP * .13], .005, (.36, .50, .14), (0, .01), 4)
                for s in (-1, 1):
                    g.sheet(BEAN, q + UP * .12, Vector((s, luck.uniform(-.3, .3), .5)), UP, .11, .095, [c * 1.2 for c in warm(luck)], (.004, .014), .5, .2, 3)
    g.build("Low")
    write(name)


def clump(name, seed):
    """Wild flowers for the grass round about."""
    kit.clear()
    g = Growth(seed)
    luck = g.luck
    if name == "poppies":
        for i in range(7):
            a, r = i * 2.4, .30 * math.sqrt((i + .4) / 7)
            base = Vector((math.cos(a) * r, math.sin(a) * r, -.05))
            tall = luck.uniform(.42, .66)
            lean = Vector((luck.uniform(-.09, .09), luck.uniform(-.09, .09), 0))
            path = [base, base + lean * .4 + UP * tall * .5, base + lean + UP * tall]
            g.rope(path, [.005, .004, .0035], (.20, .28, .08), (0, .07), 3)
            look = Vector((luck.uniform(-.7, .7), luck.uniform(-.7, .7), 1)).normalized()
            side = look.orthogonal().normalized()
            for k in range(5 if i else 4):
                b = math.tau * k / 5 + i
                out = side * math.cos(b) + look.cross(side) * math.sin(b)
                g.sheet(POPPY, path[2], out + look * .42, look - out * .4, luck.uniform(.056, .072), .082, warm(luck, .08), (.07, .078), .30, .35, 3)
            g.ball(path[2] + look * .018, .012, (.10, .13, .05), 0, 1, .07, 0, (1, 1, 1), 4, 7)
            for k in range(4):
                b = luck.uniform(0, math.tau)
                g.sheet(TOMATO, base + UP * .03, Vector((math.cos(b), math.sin(b), luck.uniform(.6, 1.8))), UP, luck.uniform(.18, .28), .10, warm(luck), (0, .03), .7, .1, 3)
    elif name == "meadow":
        # Long grass gone to seed, green at the foot and gold where the light is.
        for i in range(46):
            a, r = i * 2.4, .30 * math.sqrt((i + .4) / 46)
            base = Vector((math.cos(a) * r, math.sin(a) * r, -.05))
            tall = luck.uniform(.30, .62)
            out = Vector((math.cos(a), math.sin(a), 0)) * luck.uniform(.05, .28) + Vector((luck.uniform(-.1, .1), luck.uniform(-.1, .1), 0))
            pts = [base + out * t * t + UP * tall * (t - .22 * t * t * out.length * 3) for t in (0, .35, .7, 1)]
            side = Vector((-out.y, out.x, 0)).normalized()
            n0, beat, first = (UP + out * .6).normalized(), luck.random(), len(g.verts)
            gold = luck.uniform(0, 1)
            for j, p in enumerate(pts):
                w = (.0085, .0080, .0055, .0008)[j]
                t = j / 3
                tone = (.20 + .34 * t + .12 * gold, .29 + .27 * t, .055 + .05 * t)
                for s in (-1, 1):
                    g.corner(p + side * s * w, (.93, .06), tone, .11 * t * t, beat, n0)
            g.faces += [(first + j * 2, first + j * 2 + 1, first + j * 2 + 3, first + j * 2 + 2) for j in range(3)]
            if i % 5 == 0:
                tip = base + out * 1.15 + UP * tall * 1.22
                g.rope([base, base.lerp(tip, .5) + UP * .03, tip], [.003, .0025, .002], (.42, .40, .13), (0, .11), 3)
                for k in range(9):
                    q = tip - (tip - base).normalized() * .018 * k
                    b = k * 2.4
                    g.sheet(ONE, q, Vector((math.cos(b) * .5, math.sin(b) * .5, 1)), Vector((math.cos(b), math.sin(b), 0)), .034, .012, (2.0, 1.45, .75), (.10, .11), .2, .1, 1)
    elif name == "daisies":
        daisies(g, Vector((0, 0, -.04)), 15, .36, .34, .046)
    else:
        for i in range(12):
            a, r = i * 2.4, .28 * math.sqrt((i + .4) / 12)
            base = Vector((math.cos(a) * r, math.sin(a) * r, -.04))
            tip = base + Vector((math.cos(a) * .08, math.sin(a) * .08, luck.uniform(.24, .42)))
            g.rope([base, base.lerp(tip, .5), tip], .0036, (.20, .30, .07), (0, .05), 3)
            star(g, tip, (UP + Vector((luck.uniform(-.5, .5), luck.uniform(-.5, .5), 0))).normalized(), .034, (1.75, 1.18, .10), .05, 6, (.85, .42, .03))
            for k in range(3):
                b = luck.uniform(0, math.tau)
                g.sheet(ONE, base.lerp(tip, k * .25), Vector((math.cos(b), math.sin(b), 1)), UP, .12, .04, warm(luck), (.0, .02), .6, .1, 2)
    g.build("Low")
    write(name)


def flagstone(n):
    """A big worn stone from the bank, laid flat where feet come down to the garden."""
    kit.clear()
    luck = random.Random(60 + n)
    long, wide, high = ((.98, .56, .34), (1.05, .62, .36), (.74, .62, .34), (.66, .52, .42), (.98, .74, .62))[n]
    slab = kit.coat("Flag", kit.hexed(("ac937f", "9f8a78", "b09884", "a08c7a", "948274")[n]))
    ob = kit.block("Flagstone", (2, 2, 2), slab, Vector((0, 0, 0)), 0, 0, 13, 60 + n, 0)
    faces = []
    for k in range(7):
        a = math.tau * (k + luck.uniform(-.3, .3)) / 7
        faces.append((Vector((math.cos(a), math.sin(a), luck.uniform(.05, .45))).normalized(), luck.uniform(.80, .97)))
    faces.append((Vector((luck.uniform(-.16, .16), luck.uniform(-.16, .16), 1)).normalized(), .80))
    for v in ob.data.vertices:
        p = v.co / (abs(v.co.x) ** 5 + abs(v.co.y) ** 5 + abs(v.co.z) ** 5) ** .2
        for way, reach in faces:
            over = p.dot(way) - reach
            if over > -.06:
                p -= way * (over + .06) ** 2 / .24 if over < .06 else way * over
        p *= 1 + .035 * noise.noise(p * 1.9 + Vector((n * 3.1, 0, 0))) + .010 * noise.noise(p * 7)
        v.co = Vector((p.x * long * .5, p.y * wide * .5, p.z * high * .5))
    for poly in ob.data.polygons:
        poly.use_smooth = True
    kit.paint(ob, .26, 4.5, None, n)
    kit.joined("Stones", [ob])
    write("flagstone%d" % n)


def can():
    """Tess's own can: cream enamel, gone to rust where it stands in the wet."""
    kit.clear()
    enamel, brass = kit.coat("Flag", kit.hexed("ffe09c"), .6), kit.coat("Flag2", kit.hexed("e6c078"), .6)
    rust = Vector(kit.hexed("8a4a22"))

    def worn(p, n):
        """Chipped along the foot, the rim and wherever it has been knocked."""
        low = max(0, 1 - p.z / .055) + max(0, 1 - abs(p.z - .262) / .012) * .7
        spot = noise.noise(p * 27) + .5 * noise.noise(p * 61)
        if spot + low * .8 > .74:
            return tuple(rust * (1.1 + .5 * noise.noise(p * 90)))
        return 1.0 - .10 * max(0, 1 - p.z / .12)

    body = kit.lathe("Body", [(0, .004), (.146, .004), (.154, 0), (.158, .010), (.152, .022), (.150, .04), (.140, .14), (.129, .225), (.133, .230), (.133, .237), (.128, .241),
            (.126, .256), (.131, .261), (.131, .269), (.123, .271), (.118, .262), (.128, .15), (0, .13)], enamel, 44, .012, 3)
    lip = [(math.cos(a) * .124, math.sin(a) * .124, .266) for a in [math.pi * i / 16 for i in range(17)]]
    dome = [(p[0] * .5, .02 + p[1] * .5, .292) for p in lip]
    lid = kit.thing("Lid", lip + dome, [(i, i + 1, i + 18, i + 17) for i in range(16)] + [tuple(range(17, 34))], enamel)
    path = kit.curve([(0, .13, .055), (0, .21, .105), (0, .31, .185), (0, .40, .262)], 8)
    spout = kit.sweep("Spout", path, [.044 - .022 * i / (len(path) - 1) for i in range(len(path))], enamel, 18)
    way = (path[-1] - path[-2]).normalized()
    rose = kit.sweep("Rose", [path[-1] - way * .008, path[-1] + way * .035, path[-1] + way * .048, path[-1] + way * .054], [.021, .054, .060, .046], brass, 24)
    parts = [body, lid, spout, rose]
    hoop = [(0, -math.cos(a) * .135, .235 + math.sin(a) * .165) for a in [math.pi * i / 22 for i in range(23)]]
    for s in (-1, 1):
        parts.append(kit.sweep("Hoop", [(s * .013, y, z) for _x, y, z in hoop], .0085, enamel, 9))
    parts.append(kit.sweep("Back", kit.curve([(0, -.13, .235), (0, -.205, .20), (0, -.215, .12), (0, -.148, .06)], 6), .0095, enamel, 9))
    holes = kit.coat("Iron", kit.hexed("3a2a20"))
    side = way.orthogonal().normalized()
    for ring, n in ((0, 1), (.018, 6), (.035, 11)):
        for k in range(n):
            a = math.tau * k / n
            p = path[-1] + way * .0545 + (side * math.cos(a) + way.cross(side) * math.sin(a)) * ring
            parts.append(kit.sweep("Hole", [p, p + way * .0012], .0042, holes, 6))
    for i, ob in enumerate(parts):
        dark = ob.name.startswith("Hole")
        if not dark and ob.name.split(".")[0] != "Body":
            sub = ob.modifiers.new("s", "SUBSURF")
            sub.levels = 1
            kit.apply(ob)
        kit.paint(ob, .07, 9, None if dark else worn, i)
    kit.joined("WateringCan", parts)
    write("watering_can")


def write(name):
    path = os.path.join(OUT, name + ".glb")
    for ob in bpy.data.objects:
        painted = ob.type == "MESH" and ob.data.materials[0].name.split("0")[0].rstrip("12345") in ("Wood", "WoodPale", "Rope", "Flag", "Tin")
        if painted:
            for dot in ob.data.color_attributes["Col"].data:
                dot.color = (*[12.92 * c if c <= .0031308 else 1.055 * min(c, 1) ** (1 / 2.4) - .055 for c in dot.color[:3]], 1)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_apply=True, export_vertex_color="ACTIVE",
                              export_all_vertex_colors=False, export_tangents=False)
    print("GARDEN wrote", name, os.path.getsize(path) // 1024, "KB")


made = {"field": field, "thyme": thyme, "watering_can": can, "poppies": lambda: clump("poppies", 21), "daisies": lambda: clump("daisies", 22),
        "buttercups": lambda: clump("buttercups", 23), "meadow": lambda: clump("meadow", 24)}
for n in range(5):
    made["flagstone%d" % n] = lambda n=n: flagstone(n)
for crop in ("lettuces", "onions", "tomatoes", "chillies", "parsley", "shoots"):
    made[crop] = lambda crop=crop: patch(crop, 40)
for wanted in sys.argv[sys.argv.index("--") + 2:] or made:
    made[wanted]()
