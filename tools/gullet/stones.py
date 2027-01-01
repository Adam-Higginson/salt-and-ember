"""Cut stone for the Gullet's cistern and for the temple on its back (#1180). Used by
build_cistern.py and build_creature.py, inside Blender. Vertex colour: red is each stone's own
shade, green is how sheltered it is, blue is how near the edge of its stone.
"""
import math
import random

import bmesh
import bpy
from mathutils import Matrix, Vector, noise


class Stones:
    def __init__(self, seed=1180):
        self.rng = random.Random(seed)
        self.bm = bmesh.new()
        # Which vertices belong to each stone, as (first, past the last).
        self.each = []
        self.colour = self.bm.loops.layers.color.new("Col")

    def block(self, shape, top, bottom, shade=None, bevel=0.07, rough=0.025, tilt=0.012, under=False):
        """A stone with the outline [shape] (x, y, anticlockwise), its edges knocked off.
        With [under] it is finished below as well, for one that is over your head."""
        shade = self.rng.uniform(0.25, 0.8) if shade is None else shade
        first = len(self.bm.verts)
        middle = Vector((sum(p[0] for p in shape) / len(shape), sum(p[1] for p in shape) / len(shape)))
        lean = Vector((self.rng.gauss(0, tilt), self.rng.gauss(0, tilt)))
        rings = []
        for inset, z, blue in ((0.0, bottom, 0.0), (0.0, top - bevel, 0.0), (bevel * 0.45, top - bevel * 0.3, 0.35), (bevel * 1.3, top, 1.0)):
            ring = []
            for p in shape:
                q = Vector(p)
                way = middle - q
                q = q + way.normalized() * min(inset, way.length * 0.4)
                h = z + (lean.dot(q - middle) if z > bottom else 0)
                chip = noise.noise(Vector((q.x * 1.7, q.y * 1.7, z * 2 + shade * 9))) * rough
                ring.append((self.bm.verts.new((q.x, q.y, h + (chip if z > bottom else 0))), blue))
            rings.append(ring)
        n = len(shape)
        if under:
            low = []
            for (v, _), p in zip(rings[0], shape):
                q = Vector(p)
                way = middle - q
                v.co.z = bottom + bevel
                q = q + way.normalized() * min(bevel * 1.3, way.length * 0.4)
                low.append((self.bm.verts.new((q.x, q.y, bottom)), 1.0))
            centre = (self.bm.verts.new((middle.x, middle.y, bottom)), 1.0)
            for i in range(n):
                self._face([low[(i + 1) % n], low[i], centre], shade)
            rings.insert(0, low)
        for a, b in zip(rings, rings[1:]):
            for i in range(n):
                j = (i + 1) % n
                self._face([a[i], a[j], b[j], b[i]], shade)
        centre = (self.bm.verts.new((middle.x, middle.y, top + noise.noise(Vector((middle.x, middle.y, 3))) * rough)), 1.0)
        for i in range(n):
            self._face([rings[-1][i], rings[-1][(i + 1) % n], centre], shade)
        self.each.append((first, len(self.bm.verts)))

    def _face(self, corners, shade):
        f = self.bm.faces.new([c[0] for c in corners])
        f.smooth = True
        for loop, c in zip(f.loops, corners):
            loop[self.colour] = (shade, 1.0 if c[0].co.z > -0.3 else 0.5, c[1], 1)

    def boulder(self, at, size, squash=0.55):
        made = bmesh.ops.create_icosphere(self.bm, subdivisions=3, radius=1.0)["verts"]
        seed, shade = self.rng.uniform(0, 99), self.rng.uniform(0.2, 0.7)
        turn = Matrix.Rotation(self.rng.uniform(0, math.tau), 3, "Z")
        for v in made:
            p = v.co.normalized()
            r = 1 + 0.34 * noise.noise(p * 1.1 + Vector((seed, 0, 0))) + 0.13 * noise.noise(p * 3.1 + Vector((0, seed, 0)))
            p = Vector([math.copysign(abs(c) ** 0.8, c) for c in p]) * r
            v.co = Vector(at) + turn @ Vector((p.x * size, p.y * size * 0.75, p.z * size * squash))
        for f in {f for v in made for f in v.link_faces}:
            f.smooth = True
            for loop in f.loops:
                loop[self.colour] = (shade, 0.8, 0.8, 1)

    def finish(self, name, material):
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        mesh = bpy.data.meshes.new(name)
        self.bm.to_mesh(mesh)
        self.bm.free()
        mesh.uv_layers.new(name="UVMap")
        mesh.materials.append(material)
        o = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(o)
        bpy.context.view_layer.objects.active = o
        o.select_set(True)
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(38))
        o.select_set(False)
        print(name, len(mesh.polygons), [round(v, 1) for v in o.dimensions])
        return o


def sector(r0, r1, a0, a1, gap=0.035, at=(0, 0)):
    """Part of a ring, as an outline."""
    steps = max(2, round((a1 - a0) * r1 / 0.55))
    out = []
    for i in range(steps + 1):
        a = a0 + gap / r1 + (a1 - a0 - 2 * gap / r1) * i / steps
        out.append((at[0] + math.cos(a) * (r1 - gap), at[1] + math.sin(a) * (r1 - gap)))
    if r0 < 0.1:
        return out + [at]
    for i in range(steps, -1, -1):
        a = a0 + gap / r0 + (a1 - a0 - 2 * gap / r0) * i / steps
        out.append((at[0] + math.cos(a) * (r0 + gap), at[1] + math.sin(a) * (r0 + gap)))
    return out
