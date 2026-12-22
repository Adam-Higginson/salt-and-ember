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
        # Drawn tight: the cord bites a little into whatever is under it.
        r = next(a + (c - a) * (z - b) / (d - b) for (a, b), (c, d) in zip(out, out[1:]) if b <= z <= d) * 1.03 + .002
        up = max(0, z) / .4
        turn = t * math.tau * 3 + seed
        r *= 1 + .09 * up * math.sin(turn * 9 + seed)
        wind.append((r * math.cos(turn) + .02 * math.sin(z * 4 + seed), r * math.sin(turn), z))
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
    lid = kit.lathe("Lid", [(0, h + .014), (r * .5, h + .015), (r * .86, h + .011), (r * .95, h - .008), (r * 1.09, h - .034), (r * 1.05, h - .036)],
            cloth, 24, .1, seed)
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


# The painted bookcases along the far wall, which scripts/night/night_cellar.gd
# puts there: their middles, and how high each of their boards is.
CASES = (-.93, .2, 1.33)
BOARDS = (.194, .646, 1.099, 1.529)


def pantry(m):
    """What stands on the shelves."""
    obs, k = [], 0
    for middle in CASES:
        for n, y in enumerate(BOARDS):
            x = -.38 + R.uniform(0, .05)
            while x < .4:
                k += 1
                # A space round the tin, under the light.
                if n == 2 and middle == .2 and abs(x - .1) < .2:
                    x += .1
                    continue
                at = g(middle + x, y, -6.77 + R.uniform(-.04, .06))
                if R.random() < (.55 if n == 0 else .2):
                    # Fat ones stand further back, clear of the lip.
                    at.y = 6.81 + R.uniform(-.02, .02)
                    obs += crock(at, m["glaze"], k, R.uniform(.19, .28))
                    x += .24
                else:
                    obs += jar(at, m["glass"], m["cloth"], m["rope"], k, R.uniform(.14, .22))
                    x += R.uniform(.145, .2)
                if R.random() < .2:
                    x += .14
    # What the tin stands on, to clear the board's lip.
    obs.append(beam("Riser", (.27, .2, .085), g(.3, BOARDS[2] + .042, -6.76), m["wood"], "6a4329", 0, 71, .003, .008))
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


def ladder(m):
    obs = []
    for z in (-1.42, -1.82):
        obs.append(beam("Rail", (.05, .04, 2.1), (0, -z, 1.02), m["wood"], "6a4127", 2, int(-z * 9), .007, .008))
    for n in range(6):
        obs.append(beam("Rung", (.035, .44, .035), (0, 1.62, .25 + .31 * n), m["wood"], "7d5334", 1, n + 160, .004, .008))
    for ob in obs:
        ob.matrix_world = Matrix.Translation((1.98, 0, .02)) @ Matrix.Rotation(.17, 4, "Y") @ ob.matrix_basis
    return obs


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
    # Each on its own hook, so a draught can turn it.
    for n, (x, y, z, drop, seed) in enumerate(((-1.45, 1.52, -1.3, .3, 1), (1.3, 1.45, -2.55, .37, 2.3),
            (-1.25, 1.47, -4.0, .35, 4.1), (1.5, 1.5, -5.05, .32, 5.2), (-1.05, 1.42, -5.2, .4, 6.6))):
        one = kit.joined("Ham%d" % (n + 1), ham(g(x, y, z), drop, m["cloth"], m["rope"], seed))
        hook = g(x, y + .42 + drop, z)
        one.data.transform(Matrix.Translation(-hook))
        one.location = hook
    # Barrels, crates and rope we already have, painted: night_cellar.gd brings them.
    low = sack(g(1.62, 0, -1.95), m["cloth"], m["rope"], 1.05, 1) + sack(g(-1.62, 0, -4.75), m["cloth"], m["rope"], .95, 2)
    low += sack(g(-1.98, 0, -5.8), m["cloth"], m["rope"], 1.0, 4) + sack(g(1.95, 0, -.55), m["cloth"], m["rope"], 1.0, 5)
    low += ladder(m)
    kit.joined("Clutter", low)
    total = sum(len(o.data.polygons) for o in bpy.data.objects)
    print("CELLAR faces", total)
    kit.shade_corners(.45)
    kit.save(os.path.join(OUT, "cellar.glb"))


def pictured(name, picture, rough):
    return kit.picture(name, os.path.join(os.path.abspath(OUT), "paint", picture + ".webp"), rough)


def tin():
    """Nell's chocolate tin: round, red, and rubbed where hands go. The top half of
    its picture goes round it and the bottom left is its lid."""
    kit.clear()
    paint = pictured("ChocolateTin", "tin", .62)
    side = kit.lathe("Side", [(.080, .003), (.087, 0), (.0915, .003), (.0925, .010), (.0918, .04), (.0922, .074)], paint, 48, .012, 3)
    kit.wrap(side, lambda p, c: (kit.around(p, c), .505 + .46 * p.z / .074))
    skirt = kit.lathe("Skirt", [(.0935, .070), (.0958, .0715), (.0962, .078), (.0958, .100), (.0948, .1055), (.092, .1085)], paint, 48, .012, 3)
    kit.wrap(skirt, lambda p, c: (kit.around(p, c), .93 + .065 * (p.z - .070) / .0385))
    # Pressed up in the middle, with a dent where it was dropped.
    top = kit.lathe("Top", [(r, z) for r, z in ((.092, .1085), (.089, .1078), (.084, .1072), (.078, .1085), (.06, .1105),
            (.045, .1115), (.03, .1122), (.015, .1126), (0, .1127))], paint, 48, .012, 3)
    for v in top.data.vertices:
        v.co.z -= .004 * math.exp(-((v.co.x - .05) ** 2 + (v.co.y + .035) ** 2) / .0004)
    kit.wrap(top, lambda p, _c: (.25 + p.x / .092 * .242, .25 + p.y / .092 * .242))
    base = kit.lathe("Base", [(.080, .003), (0, .003)], paint, 48)
    kit.wrap(base, lambda p, _c: (.75 + p.x, .25 + p.y))
    # Pierced for shaking: one hole in the middle and two rings round it.
    dark, holes = kit.coat("Hole", (.012, .006, .004), 1.0), []
    for ring, count in ((0, 1), (.017, 6), (.034, 12)):
        for n in range(count):
            turn = n * math.tau / count + ring * 9
            hole = kit.lathe("Hole", [(.0034, 0), (0, .0002)], dark, 12)
            for v in hole.data.vertices:
                v.co += Vector((ring * math.cos(turn), ring * math.sin(turn), .1131 - .0009 * ring / .034))
            holes.append(hole)
    parts = [kit.paint(o, .12, 24, lambda _p, _n: 1.0) for o in (side, skirt, top, base)] + holes
    kit.joined("ChocolateTin", parts)
    kit.shade_corners(.03, .5)
    kit.save(os.path.join(OUT, "chocolate_tin.glb"))


def milk(uncovered=False):
    """Milk in thick old glass, with a cloth tied over it until it is wanted."""
    kit.clear()
    white, cap = pictured("Milk", "mug", .4), pictured("Cap", "linen", .95)
    jug = kit.lathe("Milk", [(0, .004), (.034, .003), (.0395, .009), (.0412, .03), (.0408, .08), (.0412, .132), (.038, .152), (.031, .172),
            (.0235, .190), (.0195, .206), (.0185, .222), (.0195, .236)]
            + ([(.0200, .2395), (.0182, .2405), (.0160, .238), (.0155, .222), (.0165, .206), (0, .205)] if uncovered else []),
            white, 32, .03, 2)
    # The plain glaze between the brown and the fishes, for its strokes.
    kit.wrap(jug, lambda p, c: (kit.around(p, c), .70 + .17 * p.z / .236))
    lid = kit.lathe("Cap", [(0, .263), (.012, .2635), (.021, .261), (.0255, .253), (.0245, .240), (.0225, .234), (.0275, .222), (.031, .212), (.0285, .2125),
            (.0215, .231)], cap, 36, .1, 4)
    for v in lid.data.vertices:
        if v.co.z < .229:
            k = 1 + .10 * math.sin(math.atan2(v.co.y, v.co.x) * 9)
            v.co.x *= k
            v.co.y *= k
    kit.wrap(lid, lambda p, _c: (.5 + p.x * 8, .5 + p.y * 8 + p.z * 5))
    loop = kit.sweep("Tie", [(.0238 * math.cos(a * math.tau / 20), .0238 * math.sin(a * math.tau / 20), .2335 + .0004 * a) for a in range(29)], .0019, cap, 7)
    kit.wrap(loop, lambda p, _c: (p.x * 9, p.y * 9))
    pale, glass = Vector((1.0, 1.0, 1.0)), Vector((.62, .78, .82))
    parts = [kit.paint(jug, .06, 20, lambda p, _n: tuple(pale if p.z < .158 else glass)), kit.paint(lid, .15, 40),
            kit.paint(loop, .1, 40, lambda _p, _n: .45)]
    if uncovered:
        for ob in parts[1:]:
            bpy.data.objects.remove(ob)
        parts = parts[:1]
    kit.joined("MilkBottle", parts)
    kit.shade_corners(.02, .5)
    kit.save(os.path.join(OUT, "milk_open.glb" if uncovered else "milk_bottle.glb"))


def mug():
    """A thick potter's mug, thrown a little off true, with fishes dashed round it.
    scripts/night/night_props.gd glazes it."""
    kit.clear()
    glaze = pictured("MugGlaze", "mug", .5)
    outer = kit.lathe("Body", [(.030, .0005), (.038, .001), (.0402, .008), (.0445, .012), (.0466, .03), (.0478, .045), (.0474, .06), (.0486, .08), (.0488, .088),
            (.049, .095), (.047, .0975)], glaze, 48, .03, 1)
    kit.wrap(outer, lambda p, c: (kit.around(p, c), .02 + .97 * p.z / .0975))
    inner = kit.lathe("Inside", [(.047, .0975), (.0445, .0965), (.0425, .092), (.042, .06), (.0405, .03), (.037, .014), (.02, .012), (0, .012)], glaze, 48, .02, 1)
    kit.wrap(inner, lambda p, c: (kit.around(p, c), .985 - .30 * (.0975 - p.z) / .0855))
    base = kit.lathe("Foot", [(0, .003), (.027, .003), (.030, .0005)], glaze, 48)
    kit.wrap(base, lambda p, _c: (.5 + p.x, .07 + p.y))
    ear = kit.curve([(.045, 0, .080), (.066, 0, .087), (.083, 0, .073), (.085, 0, .050), (.072, 0, .030), (.045, 0, .023)], 6)
    ear = kit.sweep("Ear", ear, [.0078, .0074, .007, .0068, .0067, .0067] + [.0066] * 19 + [.0068, .007, .0072, .0075, .008, .0085][:6], glaze, 12, 1.55, .06)
    kit.wrap(ear, lambda p, _c: (.1 + p.x * 3 + p.y * 2, .72 + (p.z - .02) * 1.9))
    parts = [kit.paint(o, .1, 24, lambda _p, _n: 1.0) for o in (outer, inner, base, ear)]
    kit.joined("Mug", parts)
    kit.shade_corners(.05, .6)
    kit.save(os.path.join(OUT, "mug.glb"))


def salt():
    """Nell's salt pot, by whoever made the mugs. It lives on the kitchen table."""
    kit.clear()
    glaze = pictured("SaltGlaze", "mug", .55)
    body = kit.lathe("Pot", [(0, .002), (.044, .002), (.049, .0), (.054, .008), (.066, .030), (.0705, .052), (.069, .074), (.061, .092), (.055, .099), (.057, .104),
            (.052, .106)], glaze, 48, .03, 6)
    kit.wrap(body, lambda p, c: (kit.around(p, c), .02 + .97 * p.z / .106))
    lid = kit.lathe("Lid", [(.050, .101), (.060, .104), (.0615, .108), (.056, .115), (.038, .124), (.018, .129), (.0085, .131), (.0075, .136), (.012, .142),
            (.0135, .148), (.0095, .154), (0, .1555)], glaze, 40, .03, 8)
    # Clay showing at the lid's edge, glaze over the rest.
    kit.wrap(lid, lambda p, c: (kit.around(p, c), min(.985, max(.70, .985 - (p.z - .106) * 11))))
    kit.joined("SaltPot", [kit.paint(o, .1, 24, lambda _p, _n: 1.0) for o in (body, lid)])
    kit.shade_corners(.04, .6)
    kit.save(os.path.join(OUT, "salt_pot.glb"))


room()
tin()
milk()
milk(uncovered=True)
mug()
salt()
