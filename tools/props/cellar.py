"""The cellar under Nell's kitchen and the stairs down to it, modelled from the concept painting (#834).

    blender -b --factory-startup -P tools/props/cellar.py -- assets/placeholder/night

Written in the cellar's own space, the one scripts/night/night_cellar.gd uses:
X across, Y up, Z back towards the stairs, in metres. `g` turns that into
Blender's. The two things you carry upstairs are files of their own.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bmesh  # noqa: E402
import bpy  # noqa: E402
import kit  # noqa: E402
from mathutils import Matrix, Vector, noise  # noqa: E402

OUT = sys.argv[sys.argv.index("--") + 1]
HALF, NEAR, FAR, ROOF = 2.4, -.1, -7.2, 2.35
# The stairs run along the outside of the near wall, from the landing behind the
# kitchen's cupboard doors down to a doorway in the wall. They stand between these
# two depths; the doorway is between these two places across.
SHAFT = (.3, 1.6)
DOORWAY = (-1.8, -.8, 2.0)
KITCHEN, RISE, RUN = 2.6, .2, .25
TREADS = 12
# The archway in the right-hand wall: middle, half width, springing height.
ARCH_Z, ARCH_HALF, ARCH_SPRING = -3.35, .62, 1.15
GAPS = (-5.75, -6.2)
R = kit.rng(834)


def g(x, y, z):
    return Vector((x, -z, y))


def stone(name, centre, size, mat, seed, soft=.55, cuts=3, rough=.05):
    """A field stone: a box worn round, then knocked about."""
    b = bmesh.new()
    bmesh.ops.create_cube(b, size=2)
    bmesh.ops.subdivide_edges(b, edges=b.edges, cuts=cuts, use_grid_fill=True)
    shift = Vector((seed * 3.1, seed * 5.7, seed * 1.3))
    for v in b.verts:
        ball = v.co.normalized() * 1.12
        p = v.co.lerp(ball, soft)
        p *= 1 + .16 * noise.noise(p * 1.3 + shift)
        v.co = Vector((p.x * size[0], p.y * size[1], p.z * size[2])) * .5
        v.co += noise.noise_vector(v.co * 7 + shift) * rough * min(size)
    me = bpy.data.meshes.new(name)
    b.to_mesh(me)
    b.free()
    me.materials.append(mat)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    ob.location = centre
    kit.tidy(ob)
    return ob


STONES = ["7a6558", "6a5a56", "5f5458", "80695a", "6f6062", "574c50"]
MOSS = kit.hexed("4d5a24")


def tint(ob, colour, seed, damp=.55, mottle=.3):
    base = Vector(kit.hexed(colour))

    def shade(p, n):
        height = p.z
        c = base * (.78 + .3 * max(0, n.z)) * (1 - .35 * max(0, -n.z))
        low = max(0, 1 - height / damp)
        green = max(0, noise.noise(p * 3.7 + Vector((seed, 0, 0))) + .25) * low * 1.5
        c = c.lerp(Vector(MOSS), min(.85, green * (.5 + max(0, n.z))))
        return tuple(c * (1 - .3 * low))
    return kit.paint(ob, mottle, 11, shade, seed)


def in_arch(z, y, grow=0.0):
    dz = abs(z - ARCH_Z)
    if dz > ARCH_HALF + grow:
        return False
    if y < ARCH_SPRING:
        return True
    return (dz / (ARCH_HALF + grow)) ** 2 + ((y - ARCH_SPRING) / (.72 + grow)) ** 2 < 1


def wall(mat, side):
    """One long wall. [side] is -1 for the left, 1 for the right."""
    obs, y, row = [], -.06, 0
    while y < ROOF - .06:
        tall = min(R.uniform(.24, .44) * (1.12 if y < .6 else .9), ROOF - .02 - y)
        z = NEAR + R.uniform(0, .1)
        while z > FAR - .2:
            wide = R.uniform(.3, .74)
            mid, up = z - wide / 2, y + tall / 2
            z -= wide
            if side > 0 and in_arch(mid, up, .2):
                continue
            deep = R.uniform(.26, .4)
            s = stone("Stone", g(side * (HALF + .12 - R.uniform(0, .05)), up, mid),
                    (deep, wide * 1.04, tall * 1.06), mat, len(obs) + row * 40 + side * 7)
            obs.append(tint(s, R.choice(STONES), len(obs)))
        y += tall
        row += 1
    return obs


def far_wall(mat):
    obs, y = [], -.05
    while y < ROOF - .06:
        tall = min(R.uniform(.28, .44), ROOF - .02 - y)
        x = -HALF - R.uniform(0, .3)
        while x < HALF + .1:
            wide = R.uniform(.34, .75)
            s = stone("Stone", g(x + wide / 2, y + tall / 2, FAR + .02), (wide * 1.04, .3, tall * 1.05),
                    mat, len(obs) + 300, cuts=3)
            obs.append(tint(s, R.choice(STONES), len(obs)))
            x += wide
        y += tall
    return obs


def plaster(mat, side):
    """Old lime plaster, still holding in places above the damp."""
    step = .05
    n, m = int((NEAR - FAR) / step), int(1.75 / step)
    verts, faces = [], []

    def hold(i, j):
        z, y = NEAR - i * step, .85 + j * step
        if side > 0 and in_arch(z, y, .32):
            return -.2
        q = Vector((z * .75, y * .9, side * 9))
        return noise.noise(q) + .35 * noise.noise(q * 3.3) + .2 * noise.noise(q * 8) \
                + (y - 1.55) * .55 - .04

    def vert(i, j, much):
        z, y = NEAR - i * step, .85 + j * step
        lift = .06 * min(1, max(0, much) * 6) + .022 * noise.noise(Vector((z * 2.2, y * 2.2, side)))
        verts.append(g(side * (HALF - .03 - lift), y, z))
        return len(verts) - 1
    for i in range(n):
        for j in range(m):
            # Cut each little square where the plaster gives out, so its edge
            # runs like a crack and not like stairs.
            ring = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
            f = [hold(*c) for c in ring]
            face = []
            for k in range(4):
                a, b, fa, fb = ring[k], ring[(k + 1) % 4], f[k], f[(k + 1) % 4]
                if fa > 0:
                    face.append(vert(*a, fa))
                if (fa > 0) != (fb > 0):
                    t = fa / (fa - fb)
                    face.append(vert(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, 0))
            if len(face) > 2:
                faces.append(tuple(face))
    ob = kit.thing("Plaster", verts, faces, mat)
    # Normals can't be guessed for an open sheet: face the room.
    for p in ob.data.polygons:
        if p.normal.x * side > 0:
            p.flip()
    ob.data.update()
    stain = Vector(kit.hexed("8d6f5c"))
    clean = Vector(kit.hexed("b89a83"))

    def shade(p, _n):
        k = noise.noise(Vector((p.y * 1.3, p.z * .7, side * 4))) + .5 * noise.noise(p * 5)
        return tuple(clean.lerp(stain, min(1, max(0, .5 + k * .8))))
    return kit.paint(ob, .14, 14, shade)


def arch(mat, black):
    obs = []
    x = HALF - .02
    for end in (-1, 1):
        y = 0
        while y < ARCH_SPRING - .02:
            tall = min(R.uniform(.24, .34), ARCH_SPRING - y + .05)
            s = stone("Jamb", g(x + .1, y + tall / 2, ARCH_Z + end * (ARCH_HALF + .13)),
                    (.52, .32, tall * 1.03), mat, len(obs) + 600, .4)
            obs.append(tint(s, R.choice(STONES), len(obs)))
            y += tall
    for i in range(9):
        a = math.pi * (i + .5) / 9
        c = g(x + .1, ARCH_SPRING + math.sin(a) * .85, ARCH_Z + math.cos(a) * (ARCH_HALF + .13))
        s = stone("Voussoir", (0, 0, 0), (.52, .27, .3), mat, i + 700, .35)
        s.data.transform(Matrix.Rotation(-(a - math.pi / 2), 4, "X"))
        s.location = c
        obs.append(tint(s, R.choice(STONES), i))
    for y, d in ((.05, 0), (.10, .3)):
        s = stone("Sill", g(HALF + .25 + d, y - .04, ARCH_Z), (.45, 1.25, .2), mat, 720 + int(d * 9), .25)
        obs.append(tint(s, STONES[1], 3))
    # Nobody has ever seen the back of it.
    hole = kit.block("Dark", (1.4, 1.7, 2.4), black, g(HALF + 1.15, 1.0, ARCH_Z), 0)
    obs.append(kit.paint(hole, 0))
    return obs


def floor(mat):
    obs, z, k = [], NEAR + .1, 0
    drain = .22
    while z > FAR - .1:
        deep = R.uniform(.46, .74)
        for left, right in ((-HALF - .1, drain - .06), (drain + .06, HALF + .1)):
            x = left
            while x < right - .05:
                wide = min(R.uniform(.55, 1.15), right - x)
                if right - x - wide < .3:
                    wide = right - x
                quad = [(x, z), (x + wide, z), (x + wide, z - deep), (x, z - deep)]
                b = bmesh.new()
                ring = []
                jig = [(R.uniform(-.05, .05), R.uniform(-.06, .06)) for _ in quad]
                for i in range(28):
                    t = i / 28 * 4
                    a, f = int(t), t - int(t)
                    p, q = quad[a], quad[(a + 1) % 4]
                    j, h = jig[a], jig[(a + 1) % 4]
                    px = p[0] + (q[0] - p[0]) * f + j[0] * (1 - f) + h[0] * f
                    pz = p[1] + (q[1] - p[1]) * f + j[1] * (1 - f) + h[1] * f
                    cx, cz = x + wide / 2, z - deep / 2
                    round_off = 1 - .10 * (2 * abs(f - .5)) ** 6
                    shrink = round_off * .965 + .02 * noise.noise(Vector((px * 4, pz * 4, k)))
                    ring.append((cx + (px - cx) * shrink, cz + (pz - cz) * shrink))
                tip = (R.uniform(-.012, .012), R.uniform(-.012, .012), R.uniform(-.006, .012))
                cx, cz = x + wide / 2, z - deep / 2

                def top(px, pz, drop, pull):
                    qx, qz = cx + (px - cx) * pull, cz + (pz - cz) * pull
                    h = tip[2] + tip[0] * (qx - cx) + tip[1] * (qz - cz) - drop
                    h += .010 * noise.noise(Vector((qx * 3.5, qz * 3.5, 1)))
                    return g(qx, h, qz)
                loops = [[b.verts.new(top(px, pz, d, s)) for px, pz in ring]
                        for d, s in ((.09, 1.0), (.018, 1.0), (.004, .975), (0, .93), (.001, .62), (.002, .3))]
                for lo, hi in zip(loops, loops[1:]):
                    for i in range(28):
                        b.faces.new((lo[i], lo[(i + 1) % 28], hi[(i + 1) % 28], hi[i]))
                b.faces.new(loops[-1])
                me = bpy.data.meshes.new("Flag")
                b.to_mesh(me)
                b.free()
                me.materials.append(mat)
                ob = bpy.data.objects.new("Flag", me)
                bpy.context.scene.collection.objects.link(ob)
                kit.tidy(ob)
                hue = Vector(kit.hexed(R.choice(["5c4d4c", "675550", "54494c", "6d5a50"])))

                def shade(p, _n, hue=hue, px=cx, pz=cz, w=wide, d=deep):
                    edge = max(abs(p.x - px) / w, abs(-p.y - pz) / d) * 2
                    c = hue * (1 - .45 * max(0, edge - .7) / .3)
                    side = max(0, abs(p.x) - 1.75) / .65
                    m = max(0, noise.noise(p * 4) + .1) * side * 1.6 + max(0, edge - .93) * 3 * side
                    return tuple(c.lerp(Vector(MOSS) * .7, min(.8, m)))
                obs.append(kit.paint(ob, .28, 9, shade, k))
                x += wide
                k += 1
        z -= deep
    bed = kit.block("Bed", (5.2, 7.6, .1), mat, g(0, -.115, (NEAR + FAR) / 2), 0)
    obs.append(kit.paint(bed, .2, 5, lambda _p, _n: .32))
    grate = [kit.block("Bar", (.012, .2, .018), mat, g(drain - .05 + .02 * i, -.004, -5.0), .003)
            for i in range(6)]
    obs += [kit.paint(o, .1, 5, lambda _p, _n: tuple(kit.hexed("1d1c20"))) for o in grate]
    return obs


def grained(ob, colour, along, seed=0, wear=.0):
    base = Vector(kit.hexed(colour))

    def shade(p, n):
        q = p.copy()
        q[along] *= .12
        line = noise.noise(q * 34 + Vector((seed * 3, 0, seed)))
        broad = noise.noise(q * 9 + Vector((0, seed, 0)))
        return tuple(base * (1 + .38 * line + .3 * broad) * (.72 + .28 * abs(n.z)) + Vector((wear,) * 3))
    return kit.paint(ob, .08, 20, shade, seed)


def beam(name, size, at, mat, colour, along, seed, rough=.018, bevel=.025):
    b = bmesh.new()
    bmesh.ops.create_cube(b, size=1)
    # Slice only along its length, so a long timber bends and a cut end stays flat.
    long_edges = [e for e in b.edges if abs((e.verts[0].co - e.verts[1].co)[along]) > .5]
    bmesh.ops.subdivide_edges(b, edges=long_edges, cuts=max(2, int(size[along] / .11)))
    for v in b.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    edges = [e for e in b.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > .8]
    bmesh.ops.bevel(b, geom=edges, offset=bevel, segments=2, affect="EDGES")
    for v in b.verts:
        q = v.co * 2.6 + Vector((seed * 5.1, seed, 0))
        v.co += noise.noise_vector(q) * rough + noise.noise_vector(q * 4) * rough * .3
    me = bpy.data.meshes.new(name)
    b.to_mesh(me)
    b.free()
    me.materials.append(mat)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    ob.location = at
    kit.tidy(ob)
    return grained(ob, colour, along, seed)


def roof(mat):
    obs = []
    for i, z in enumerate((-.15, -1.35, -2.6, -3.9, -5.15, -6.85)):
        obs.append(beam("Joist", (5.0, .2, .22), g(0, ROOF - .09, z), mat, "4b2a1b", 0, i + 1, .03))
    for i, x in enumerate((-2.25, 2.25)):
        obs.append(beam("Plate", (.2, 7.4, .2), g(x, ROOF - .13, -3.6), mat, "432619", 1, i + 9, .025))
    # Boards run across, and two of them have shrunk apart.
    z, i = .05, 0
    edges = sorted(GAPS, reverse=True)
    while z > FAR - .05:
        wide = R.uniform(.2, .3)
        stop = next((e for e in edges if e < z - .02), FAR - .3)
        if z - wide < stop + .12:
            wide = z - (stop + .012)
        obs.append(beam("Board", (5.1, wide - .003, .045), g(0, ROOF + .035, z - wide / 2), mat,
                R.choice(["3c241a", "432a1e", "361f17"]), 0, i + 20, .004, .004))
        z -= wide
        if abs(z - (stop + .012)) < .001:
            z = stop - .012
        i += 1
    return obs


def steps(mat):
    """Planks with nothing behind them, on two strings."""
    obs = []
    near, far = SHAFT
    middle, wide = (near + far) / 2, far - near
    foot = DOORWAY[1]
    for i in range(TREADS):
        x, y = foot + RUN * (i + .5), RISE * (i + 1)
        obs.append(beam("Tread", (RUN + .045, wide - .16, .05), g(x - .012, y - .025, middle), mat,
                R.choice(["6d452b", "654026", "744b30"]), 1, i + 60, .009, .012))
    run, rise = RUN * (TREADS + 1), RISE * (TREADS + 1)
    slope = math.atan2(rise, run)
    for k, z in enumerate((near + .1, far - .1)):
        rail = beam("String", (math.hypot(run, rise), .055, .27), (0, 0, 0), mat, "50301f", 0, 90 + k, .008, .012)
        rail.rotation_euler = (0, -slope, 0)
        rail.location = g(foot + run / 2 - .02, rise / 2 - .08, z)
        obs.append(rail)
    # Something to hold, worn smooth, on the outside wall.
    hold = kit.sweep("Handrail", [g(foot - .35 + (run + .2) * t / 12, .62 + (rise + .05) * t / 12 + .012 * math.sin(t * 2.1), far - .1)
            for t in range(13)], [.021] * 13, mat, 12, 1.15)
    obs.append(grained(hold, "7a5034", 0, 97))
    for t in (.12, .5, .88):
        obs.append(beam("Bracket", (.05, .12, .05), g(foot - .35 + (run + .2) * t, .57 + (rise + .05) * t, far - .05),
                mat, "472b1c", 1, int(t * 9) + 110, .003, .006))
    # The landing, level with the kitchen.
    edge = foot + RUN * TREADS
    obs.append(beam("LandingEdge", (.12, wide - .02, .2), g(edge + .06, KITCHEN - .115, middle), mat, "4b2a1b", 1, 120, .008))
    # The doorway at the bottom, and a low roof over the last of the stairs.
    for x in DOORWAY[:2]:
        obs.append(beam("Jamb", (.13, .42, DOORWAY[2] + .05), g(x, DOORWAY[2] / 2, .14), mat, "4b2a1b", 2, int(x * 5) + 130, .02))
    obs.append(beam("Lintel", (1.5, .44, .2), g(sum(DOORWAY[:2]) / 2, DOORWAY[2] + .08, .14), mat, "432619", 0, 140, .025))
    for i in range(6):
        x = DOORWAY[0] - .06 + .2 * i
        obs.append(beam("Board", (.196, wide + .1, .045), g(x, ROOF + .02, middle), mat, "3c241a", 1, 150 + i, .004, .004))
    return obs


def near_wall(mat):
    """The wall the stairs come through."""
    obs, y = [], -.05
    while y < ROOF - .06:
        tall = min(R.uniform(.26, .42), ROOF - .02 - y)
        for left, right in ((-HALF - .1, DOORWAY[0]), (DOORWAY[1], HALF + .1)) if y < DOORWAY[2] + .05 \
                else ((-HALF - .1, HALF + .1),):
            x = left
            while x < right - .02:
                wide = min(R.uniform(.32, .66), right - x)
                if right - x - wide < .16:
                    wide = right - x
                s = stone("Stone", g(x + wide / 2, y + tall / 2, .14), (wide * 1.04, .4, tall * 1.06),
                        mat, len(obs) + 900, cuts=3)
                obs.append(tint(s, R.choice(STONES), len(obs)))
                x += wide
        y += tall
    for left, right, low, high in ((-HALF - .3, DOORWAY[0] - .02, -.1, ROOF - .02), (DOORWAY[1] + .02, HALF + .3, -.1, ROOF - .02),
            (DOORWAY[0] - .1, DOORWAY[1] + .1, DOORWAY[2] + .05, ROOF - .02)):
        obs.append(mortar((right - left, .12, high - low), g((left + right) / 2, (low + high) / 2, .14), mat))
    return obs


def mortar(size, at, mat):
    return kit.paint(kit.block("Mortar", size, mat, at, 0), .2, 4, lambda _p, _n: tuple(kit.hexed("2b2224")))


def shaft(mat, flag):
    """The three outside walls of the stairs, up to the kitchen's boards, and what
    is underfoot at the bottom."""
    obs = []
    near, far = SHAFT
    left, right = DOORWAY[0] - .05, 3.9
    y = -.05
    while y < KITCHEN - .1:
        tall = min(R.uniform(.26, .42), KITCHEN - .02 - y)
        x = left - R.uniform(0, .3)
        while x < right:
            wide = R.uniform(.32, .7)
            s = stone("Stone", g(x + wide / 2, y + tall / 2, far + .14), (wide * 1.04, .34, tall * 1.06),
                    mat, len(obs) + 1200, cuts=3)
            obs.append(tint(s, R.choice(STONES), len(obs)))
            x += wide
        # Beyond the cellar's own near wall there is only this to look at.
        x = HALF + .1
        low = min(tall, ROOF - .02 - y)
        while x < right and low > .05:
            wide = R.uniform(.32, .6)
            s = stone("Stone", g(x + wide / 2, y + low / 2, near - .16), (wide * 1.04, .4, low * 1.06),
                    mat, len(obs) + 1400, cuts=3)
            obs.append(tint(s, R.choice(STONES), len(obs)))
            x += wide
        for x in (left - .14, right + .12):
            z = near - .1
            while z < far:
                wide = R.uniform(.35, .6)
                s = stone("Stone", g(x, y + tall / 2, z + wide / 2), (.36, wide * 1.04, tall * 1.06),
                        mat, len(obs) + 1600, cuts=3)
                obs.append(tint(s, R.choice(STONES), len(obs)))
                z += wide
        y += tall
    high = KITCHEN - .06
    obs.append(mortar((right - left + .4, .08, high), g((left + right) / 2, high / 2, far + .2), mat))
    obs.append(mortar((right - HALF, .08, ROOF), g((right + HALF) / 2 + .1, ROOF / 2, near - .2), mat))
    for x in (left - .2, right + .2):
        obs.append(mortar((.08, far - near + .3, high), g(x, high / 2, (far + near) / 2), mat))
    obs.append(kit.paint(kit.block("Bed", (right - left + .3, far - near + .5, .1), flag,
            g((left + right) / 2, -.09, (far + near) / 2 - .05), 0), .2, 5, lambda _p, _n: .32))
    x = left - .05
    while x < 1.4:
        wide = R.uniform(.42, .62)
        for z, deep in ((.16, .55), (.72, .58), (1.32, .6)):
            s = stone("Flag", g(x + wide / 2, -.045, z), (wide * .97, deep * .97, .1), flag, len(obs) + 1800, .16, 4, .02)
            obs.append(tint(s, R.choice(["5c4d4c", "675550", "54494c"]), len(obs)))
        x += wide
    return obs


def barrel(at, mat, iron, size=1.0, seed=0):
    sides, verts, faces = 60, [], []
    outline = [(0, .03), (.215, .03), (.232, 0)] + [
            (.235 + .055 * math.sin(math.pi * t / 10), .8 * t / 10) for t in range(1, 10)] \
            + [(.232, .8), (.214, .8), (.210, .765), (0, .765)]
    for r, z in outline:
        for i in range(sides):
            a = math.tau * i / sides
            groove = .985 if i % 5 == 0 else 1
            verts.append((r * groove * math.cos(a), r * groove * math.sin(a), z))
    for j in range(len(outline) - 1):
        for i in range(sides):
            n = (i + 1) % sides
            faces.append((j * sides + i, j * sides + n, (j + 1) * sides + n, (j + 1) * sides + i))
    cask = kit.thing("Barrel", verts, faces, mat)
    base = Vector(kit.hexed("6d3f26"))

    def shade(p, _n):
        a = math.atan2(p.y, p.x) % math.tau
        stave = int(a / math.tau * 12)
        k = .8 + .35 * noise.noise(Vector((stave * 7.7, seed, 0)))
        k *= 1 + .3 * noise.noise(Vector((a * 14, p.z * 1.2, seed)))
        seam = min(a / math.tau * 12 % 1, 1 - a / math.tau * 12 % 1)
        return tuple(base * k * (.45 if seam < .06 else 1))
    obs = [kit.paint(cask, .1, 12, shade)]
    for z in (.1, .27, .53, .7):
        r = .238 + .055 * math.sin(math.pi * z / .8)
        hoop = kit.lathe("Hoop", [(r, z - .022), (r + .007, z - .02), (r + .007, z + .02), (r, z + .022)],
                iron, 40)
        obs.append(kit.paint(hoop, .35, 14))
    for ob in obs:
        ob.matrix_world = Matrix.Translation(at) @ Matrix.Rotation(seed, 4, "Z") @ Matrix.Scale(size, 4)
    return obs


def sack(at, cloth, rope, size=1.0, seed=0):
    out = [(0, 0), (.2, .0), (.245, .05), (.255, .14), (.225, .27), (.15, .37), (.075, .42), (.045, .445),
            (.07, .475), (.105, .505), (.085, .51), (0, .47)]
    fine = []
    for (a, b), (c, d) in zip(out, out[1:]):
        fine += [(a + (c - a) * t / 4, b + (d - b) * t / 4) for t in range(4)]
    body = kit.lathe("Sack", fine + [out[-1]], cloth, 40, .22, seed)
    for v in body.data.vertices:
        a = math.atan2(v.co.y, v.co.x)
        fold = max(0, v.co.z - .22) / .25
        k = 1 + .10 * fold * math.sin(a * 11 + seed) + .05 * math.sin(a * 4 + seed)
        v.co.x *= k
        v.co.y *= k
    base = Vector(kit.hexed("8f6b45"))

    def shade(p, n):
        weave = math.sin(p.z * 420) * math.sin(math.atan2(p.y, p.x) * 130)
        return tuple(base * (.8 + .06 * weave + .25 * max(0, n.z)) * (1 - .4 * max(0, .08 - p.z) / .08))
    obs = [kit.paint(body, .22, 13, shade, seed)]
    tie = [(.05 * math.cos(a * math.tau / 20), .05 * math.sin(a * math.tau / 20), .442 + .001 * a)
            for a in range(41)]
    obs.append(kit.paint(kit.sweep("Tie", tie, .009, rope, 7), .2, 60))
    for ob in obs:
        ob.matrix_world = Matrix.Translation(at) @ Matrix.Rotation(seed, 4, "Z") @ Matrix.Scale(size, 4)
    return obs


def crate(at, mat, turn, seed):
    obs = []
    for sx in (-.25, .25):
        for sy in (-.17, .17):
            obs.append(beam("Post", (.045, .045, .36), (sx * .93, sy * .9, .18), mat, "5d3b25", 2, seed, .003, .004))
    for i, z in enumerate((.05, .15, .25, .34)):
        for sy in (-.18, .18):
            obs.append(beam("Slat", (.55, .018, .07), (0, sy, z), mat, "7a5033", 0, seed + i * 3 + int(sy * 9), .004, .004))
        for sx in (-.27, .27):
            obs.append(beam("Slat", (.018, .36, .07), (sx, 0, z), mat, "6e472c", 1, seed + i * 5 + int(sx * 9), .004, .004))
    obs.append(beam("Base", (.52, .34, .02), (0, 0, .02), mat, "4a2e1d", 0, seed, .002, .003))
    for ob in obs:
        ob.matrix_world = Matrix.Translation(at) @ Matrix.Rotation(turn, 4, "Z") @ ob.matrix_basis
    return obs


def ham(at, drop, cloth, rope, seed):
    """Wrapped and roped. It hangs with its middle where a chest would be."""
    out = [(0, -.46), (.05, -.455), (.12, -.42), (.168, -.33), (.182, -.2), (.165, -.04), (.13, .12),
            (.09, .26), (.058, .35), (.045, .385), (.062, .42), (.07, .45), (.04, .46), (0, .44)]
    fine = []
    for (a, b), (c, d) in zip(out, out[1:]):
        fine += [(a + (c - a) * t / 4, b + (d - b) * t / 4) for t in range(4)]
    body = kit.lathe("Ham", fine + [out[-1]], cloth, 36, .3, seed)
    for v in body.data.vertices:
        a = math.atan2(v.co.y, v.co.x)
        up = max(0, v.co.z) / .4
        k = 1 + .09 * up * math.sin(a * 9 + seed)
        v.co.x = v.co.x * k + .02 * math.sin(v.co.z * 4 + seed)
        v.co.y *= k
    base = Vector(kit.hexed("b0967a"))
    dirty = Vector(kit.hexed("7a5b46"))

    def shade(p, n):
        k = noise.noise(p * 4 + Vector((seed, 0, 0))) + .4 * noise.noise(Vector((p.x * 9, p.y * 9, p.z * 2)))
        return tuple(base.lerp(dirty, min(1, max(0, .4 + k))) * (.7 + .2 * n.z))
    obs = [kit.paint(body, .12, 18, shade, seed)]
    wind = []
    for i in range(90):
        t = i / 89
        z = .3 - .68 * t
        r = .07 + .125 * math.sin(math.pi * min(1, .1 + t * .82)) ** .8
        wind.append((r * math.cos(t * math.tau * 3 + seed), r * math.sin(t * math.tau * 3 + seed), z))
    cord = kit.sweep("Cord", wind, .008, rope, 7)
    obs.append(kit.paint(cord, .2, 60))
    neck = [(.055 * math.cos(a * math.tau / 18), .055 * math.sin(a * math.tau / 18), .385 + .0012 * a) for a in range(46)]
    obs.append(kit.paint(kit.sweep("Neck", neck, .008, rope, 7), .2, 60))
    obs.append(kit.paint(kit.sweep("Hang", [(0, 0, .42), (.004, 0, .42 + drop * .5), (0, 0, .42 + drop)], .011, rope, 8), .2, 60))
    for ob in obs:
        ob.matrix_world = Matrix.Translation(at)
    return obs


JAM = ["6b1f1c", "8a4a1c", "5a2418", "7d6a2a", "46301e", "5e2a34"]


def jar(at, glass, cloth, rope, seed, tall):
    r = .052 + .012 * (seed % 3) / 2
    h = tall
    body = kit.lathe("Jar", [(0, 0), (r * .9, 0), (r, .012), (r, h * .74), (r * .82, h * .86), (r * .8, h), (0, h)],
            glass, 20)
    c = Vector(kit.hexed(JAM[seed % len(JAM)]))
    obs = [kit.paint(body, .2, 25, lambda p, _n: tuple(c * (.75 + .6 * p.z / h) if p.z < h * .72 else c * .35))]
    lid = kit.lathe("Lid", [(0, h + .008), (r * .84, h + .006), (r * .92, h - .012), (r * 1.04, h - .034), (r * .99, h - .036)],
            cloth, 24, .25, seed)
    tone = ["a58c6c", "8f4a3a", "9a8a78"][seed % 3]
    obs.append(kit.paint(lid, .15, 30, lambda _p, _n: tuple(kit.hexed(tone))))
    loop = [(r * .95 * math.cos(a * math.tau / 16), r * .95 * math.sin(a * math.tau / 16), h - .014) for a in range(17)]
    obs.append(kit.paint(kit.sweep("Tie", loop, .004, rope, 6), .2, 60))
    for ob in obs:
        ob.matrix_world = Matrix.Translation(at)
    return obs


def crock(at, glaze, seed, tall):
    r = .085 + .01 * (seed % 2)
    pot = kit.lathe("Crock", [(0, 0), (r * .8, 0), (r, tall * .2), (r * 1.05, tall * .55), (r * .85, tall * .85),
            (r * .9, tall * .92), (r * .97, tall), (r * .6, tall * 1.04), (.02, tall * 1.06), (.022, tall * 1.14), (0, tall * 1.15)],
            glaze, 26)
    lower = Vector(kit.hexed(["7c6552", "5d6468", "84705a"][seed % 3]))
    obs = [kit.paint(pot, .18, 18, lambda p, _n: tuple(lower * (.62 if p.z > tall * .6 else 1)))]
    pot.matrix_world = Matrix.Translation(at)
    return obs


def pantry(m):
    obs = []
    top = {}
    for n, y in enumerate((.48, 1.0, 1.52)):
        plank = beam("Shelf", (3.5, .46, .055), (0, 0, 0), m["wood"], "5b3822", 0, n + 120, .006, .01)
        sag = .05 + .015 * n
        for v in plank.data.vertices:
            v.co.z -= sag * (1 - (v.co.x / 1.75) ** 2)
        plank.location = g(.2, y, -6.78)
        obs.append(plank)
        top[n] = (y + .028, sag)
    for x in (-1.55, 1.95):
        obs.append(beam("Upright", (.1, .5, 2.15), g(x, 1.05, -6.78), m["wood"], "482a1b", 2, int(x * 10) + 140, .01, .014))

    def rest(n, x):
        y, sag = top[n]
        return y - sag * (1 - ((x - .2) / 1.75) ** 2)
    k = 0
    # The middle shelf keeps a space round the tin, under the light.
    for n in (0, 1, 2):
        x = -1.38
        while x < 1.8:
            k += 1
            if n == 1 and abs(x - .35) < .22:
                x = .6
                continue
            z = -6.76 + R.uniform(-.05, .06)
            if R.random() < (.45 if n == 0 else .2):
                obs += crock(g(x, rest(n, x), z), m["glaze"], k, R.uniform(.17, .27))
                x += .23
            else:
                obs += jar(g(x, rest(n, x), z), m["glass"], m["cloth"], m["rope"], k, R.uniform(.13, .2))
                x += R.uniform(.14, .2)
            if R.random() < .16:
                x += .16
    return obs


def slab(m):
    """The cold shelf where the milk is kept."""
    obs = [tint(stone("Slab", g(-1.98, .6, -2.9), (.86, 1.35, .17), m["stone"], 40, .2, 6, .03), "8a7670", 41, .01)]
    for z in (-2.45, -3.35):
        obs.append(tint(stone("Leg", g(-2.0, .26, z), (.6, .3, .58), m["stone"], int(z * 9), .3), "6f6062", 5))
    churn = kit.lathe("Churn", [(0, 0), (.13, 0), (.142, .012), (.142, .05), (.135, .06), (.135, .27), (.128, .3),
            (.095, .36), (.09, .38), (.09, .41), (.118, .425), (.12, .445), (.112, .46), (.05, .472), (.03, .5), (0, .502)],
            m["tin"], 34)
    kit.paint(churn, .22, 14, lambda p, _n: .75 + .5 * noise.noise(Vector((math.atan2(p.y, p.x) * 3, p.z * 5, 1))))
    churn.location = g(-2.05, .68, -3.2)
    bail = [(.0 + .15 * math.cos(math.pi * t / 14), .02, .36 - .11 * math.sin(math.pi * t / 14)) for t in range(15)]
    handle = kit.sweep("Bail", bail, .007, m["tin"], 8)
    kit.paint(handle, .2, 20)
    handle.location = churn.location + Vector((0, -.13, 0))
    return obs + [churn, handle]


def strings(m):
    obs = []
    # Onions on a plait.
    for n in range(17):
        a, h = n * 2.4, 1.92 - .048 * n
        bulb = kit.lathe("Onion", [(0, -.045), (.03, -.04), (.052, -.012), (.05, .015), (.03, .038), (.01, .058), (.005, .085), (0, .086)],
                m["glaze"], 16)
        kit.paint(bulb, .2, 20, lambda p, _n: tuple(Vector(kit.hexed("a5622f"))
                * (.8 + .5 * noise.noise(Vector((math.atan2(p.y, p.x) * 6, 0, n))))))
        bulb.matrix_world = Matrix.Translation(g(-2.12 + .055 * math.cos(a), h, -1.95 + .06 * math.sin(a))) \
                @ Matrix.Rotation(.5, 4, "Y")
        obs.append(bulb)
    obs.append(kit.paint(kit.sweep("Plait", [g(-2.12, 2.24, -1.95), g(-2.12, 1.9, -1.95), g(-2.1, 1.05, -1.95)], .012, m["rope"], 8), .3, 40))
    for z, tone in ((-1.35, "4a5a2c"), (-4.45, "4a4058"), (-4.75, "50602f")):
        for n in range(26):
            a, lean = n * 2.4, .045 + .075 * R.random()
            foot = g(-2.08 + lean * math.cos(a), 1.32 + R.uniform(0, .2), z + lean * 1.3 * math.sin(a))
            stem = kit.sweep("Stem", kit.curve([g(-2.1, 1.98, z), g(-2.1 + lean * .4 * math.cos(a), 1.75, z + lean * .5 * math.sin(a)), foot], 3),
                    [.003] * 4 + [.013, .012, .004], m["cloth"], 5, .5)
            obs.append(kit.paint(stem, .3, 20, lambda _p, _n: tuple(kit.hexed(tone))))
        obs.append(kit.paint(kit.sweep("Twine", [g(-2.1, 2.24, z), g(-2.1, 1.97, z)], .008, m["rope"], 6), .2, 40))
    return obs


def ladder(m):
    obs = []
    for z in (-1.42, -1.82):
        obs.append(beam("Rail", (.05, .04, 2.1), (0, -z, 1.02), m["wood"], "6a4127", 2, int(-z * 9), .007, .008))
    for n in range(6):
        obs.append(beam("Rung", (.035, .44, .035), (0, 1.62, .25 + .31 * n), m["wood"], "7d5334", 1, n + 160, .004, .008))
    for ob in obs:
        ob.matrix_world = Matrix.Translation((1.98, 0, .02)) @ Matrix.Rotation(.17, 4, "Y") @ ob.matrix_basis
    return obs


def coil(at, rope, seed):
    path = [(at.x + (.17 + .035 * math.sin(i * .21 + seed)) * math.cos(i / 24 * math.tau),
            at.y + (.15 + .035 * math.cos(i * .17)) * math.sin(i / 24 * math.tau), at.z + .018 + .021 * i / 24 + .004 * math.sin(i))
            for i in range(24 * 4)]
    ob = kit.sweep("Coil", path, .017, rope, 8)
    return [kit.paint(ob, .25, 50)]


def room():
    kit.clear()
    m = {
        "stone": kit.coat("Stone", kit.hexed("6a5a56"), .92),
        "flag": kit.coat("Flag", kit.hexed("5c4d4c"), .42),
        "plaster": kit.coat("Plaster", kit.hexed("a08570"), .97),
        "wood": kit.coat("Wood", kit.hexed("5a3622"), .86),
        "cloth": kit.coat("Cloth", kit.hexed("a08a70"), .97),
        "rope": kit.coat("Rope", kit.hexed("8a6a42"), .95),
        "iron": kit.coat("Iron", kit.hexed("2c2b30"), .55, .4),
        "tin": kit.coat("Tin", kit.hexed("8d8a86"), .45, .5),
        "glass": kit.coat("Glass", kit.hexed("6b1f1c"), .18),
        "glaze": kit.coat("Glaze", kit.hexed("7c6552"), .35),
        "dark": kit.coat("Dark", (0, 0, 0), 1.0),
    }
    for side, name in ((-1, "WallLeft"), (1, "WallRight")):
        back = kit.block("Mortar", (.1, 7.7, 2.6), m["stone"], g(side * (HALF + .2), 1.2, -3.65), 0, cuts=0)
        kit.paint(back, .2, 4, lambda _p, _n: tuple(kit.hexed("2b2224")))
        extra = arch(m["stone"], m["dark"]) if side > 0 else []
        if side > 0:
            # Leave the archway out of the mortar behind the stones.
            bpy.data.objects.remove(back)
            back = None
            for size, at in (((.1, 2.75, 2.6), g(HALF + .2, 1.2, -1.175)), ((.1, 3.4, 2.6), g(HALF + .2, 1.2, -5.65)),
                    ((.1, 1.6, .7), g(HALF + .2, 2.35, ARCH_Z))):
                extra.append(kit.paint(kit.block("Mortar", size, m["stone"], at, 0), .2, 4,
                        lambda _p, _n: tuple(kit.hexed("2b2224"))))
        kit.joined(name, wall(m["stone"], side) + [plaster(m["plaster"], side)] + extra + ([back] if back else []))
    kit.joined("WallFar", far_wall(m["stone"]) + [kit.paint(kit.block("Mortar", (5.2, .1, 3.0), m["stone"],
            g(0, 1.4, FAR - .1), 0), .2, 4, lambda _p, _n: tuple(kit.hexed("2b2224")))])
    kit.joined("NearWall", near_wall(m["stone"]))
    kit.joined("Shaft", shaft(m["stone"], m["flag"]))
    kit.joined("Floor", floor(m["flag"]))
    kit.joined("Roof", roof(m["wood"]))
    kit.joined("Steps", steps(m["wood"]))
    kit.joined("Pantry", pantry(m))
    kit.joined("Slab", slab(m))
    kit.joined("Hanging", strings(m))
    # Each on its own hook, so a draught can turn it.
    for n, (x, y, z, drop, seed) in enumerate(((-1.45, 1.52, -1.3, .3, 1), (1.3, 1.45, -2.55, .37, 2.3),
            (-1.25, 1.47, -4.0, .35, 4.1), (1.5, 1.5, -5.05, .32, 5.2), (-1.05, 1.42, -5.2, .4, 6.6))):
        one = kit.joined("Ham%d" % (n + 1), ham(g(x, y, z), drop, m["cloth"], m["rope"], seed))
        hook = g(x, y + .42 + drop, z)
        one.data.transform(Matrix.Translation(-hook))
        one.location = hook
    low = barrel(g(-2.02, 0, -4.35), m["wood"], m["iron"], 1.12, 1) + barrel(g(-2.05, 0, -5.05), m["wood"], m["iron"], .95, 2)
    low += barrel(g(1.98, 0, -4.6), m["wood"], m["iron"], 1.1, 3) + barrel(g(2.05, 0, -5.3), m["wood"], m["iron"], 1.0, 4)
    low += barrel(g(1.98, 0, -2.2), m["wood"], m["iron"], 1.05, 5)
    low += sack(g(1.62, 0, -1.95), m["cloth"], m["rope"], 1.05, 1) + sack(g(-1.62, 0, -4.75), m["cloth"], m["rope"], .95, 2)
    low += sack(g(-1.98, 0, -5.75), m["cloth"], m["rope"], 1.0, 4) + sack(g(1.95, 0, -.55), m["cloth"], m["rope"], 1.0, 5)
    low += crate(g(1.98, 0, -1.1), m["wood"], .15, 11) + crate(g(1.95, .37, -1.12), m["wood"], -.1, 12)
    low += crate(g(-1.95, 0, -2.0), m["wood"], .1, 13) + crate(g(-1.55, 0, -5.5), m["wood"], .5, 14)
    low += ladder(m) + coil(g(-1.55, 0, -3.75), m["rope"], 1) + coil(g(-1.95, .37, -2.0), m["rope"], 2)
    kit.joined("Clutter", low)
    total = sum(len(o.data.polygons) for o in bpy.data.objects)
    print("CELLAR faces", total)
    kit.save(os.path.join(OUT, "cellar.glb"))


def tin():
    """Nell's chocolate tin: round, red, and rubbed where hands go."""
    kit.clear()
    red = kit.coat("Red", kit.hexed("8d2a22"), .4, .25)
    gold = kit.coat("Gold", kit.hexed("c9973f"), .38, .6)
    parts = [kit.lathe("Side", [(0, 0), (.088, 0), (.092, .004), (.092, .088), (.09, .09)], red, 48),
            kit.lathe("Lid", [(.0935, .072), (.096, .074), (.096, .104), (.091, .111), (.06, .114), (0, .115)], red, 48)]
    for p in parts:
        kit.paint(p, .16, 24, lambda q, _n: .8 + .5 * max(0, noise.noise(q * 22)))
    for z in (.012, .066, .1):
        parts.append(kit.paint(kit.lathe("Line", [(.0925 + (z > .07) * .004, z - .003), (.0945 + (z > .07) * .004, z),
                (.0925 + (z > .07) * .004, z + .003)], gold, 48), .15, 40))
    # A little sun pressed into the lid.
    parts.append(kit.paint(kit.lathe("Sun", [(0, .119), (.016, .118), (.019, .114)], gold, 24), .1, 40))
    for i in range(12):
        a = math.tau * i / 12
        ray = kit.sweep("Ray", [(.025 * math.cos(a), .025 * math.sin(a), .1155), (.05 * math.cos(a), .05 * math.sin(a), .1145)],
                [.0035, .0012], gold, 6, .6)
        parts.append(kit.paint(ray, .1, 40))
    kit.joined("ChocolateTin", parts)
    kit.save(os.path.join(OUT, "chocolate_tin.glb"))


def milk():
    kit.clear()
    glass = kit.coat("Bottle", kit.hexed("aebfc0"), .08)
    white = kit.coat("Milk", kit.hexed("efe6d3"), .35)
    foil = kit.coat("Cloth", kit.hexed("b8a27d"), .95)
    parts = [kit.paint(kit.lathe("Milk", [(0, .004), (.036, .004), (.0405, .012), (.0405, .135), (.036, .155), (0, .157)], white, 32), .04, 20),
            kit.paint(kit.lathe("Neck", [(.036, .156), (.027, .185), (.019, .205), (.018, .235), (.021, .24), (.021, .25), (0, .25)], glass, 32), .06, 20),
            kit.paint(kit.lathe("Cap", [(0, .262), (.02, .261), (.025, .252), (.028, .232), (.026, .229)], foil, 32, .2), .15, 40)]
    kit.joined("MilkBottle", parts)
    kit.save(os.path.join(OUT, "milk_bottle.glb"))


def mug():
    """A thick potter's mug, thrown a little off true. Its coat is the glaze."""
    kit.clear()
    glaze = kit.coat("Glaze", (.8, .8, .8), .3)
    bare = kit.coat("Clay", kit.hexed("9c7558"), .9)
    body = kit.lathe("Body", [(0, .012), (.037, .012), (.0405, .03), (.042, .06), (.0425, .092), (.0445, .0965), (.047, .0975),
            (.049, .095), (.0488, .088), (.0475, .06), (.0468, .03), (.044, .012), (.040, .008)], glaze, 40, .02, 1)
    kit.paint(body, .1, 24, lambda p, _n: .92 + .12 * math.sin(p.z * 420) * (p.z > .02) - .25 * (p.z > .092))
    foot = kit.paint(kit.lathe("Foot", [(.040, .008), (.038, .001), (.030, 0), (0, .002)], bare, 40), .1, 30)
    ear = kit.curve([(.045, 0, .080), (.066, 0, .086), (.083, 0, .072), (.085, 0, .050), (.072, 0, .030), (.045, 0, .024)], 6)
    ear = kit.paint(kit.sweep("Ear", ear, .0068, glaze, 12, 1.55), .1, 24)
    kit.joined("Mug", [body, foot, ear])
    kit.save(os.path.join(OUT, "mug.glb"))


room()
tin()
milk()
mug()
