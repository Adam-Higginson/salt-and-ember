"""Soft clay in numbers: signed distances (metres or millimetres, the caller's
choice) that melt into one another, and the meshes and pictures made of them."""
import math

import bpy
import numpy as np


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def vec(*v):
    return np.array(v, dtype=np.float32)


def ellipsoid(p, c, r):
    r = vec(*r)
    q = p - vec(*c)
    k0 = np.linalg.norm(q / r, axis=-1)
    k1 = np.linalg.norm(q / (r * r), axis=-1)
    return k0 * (k0 - 1.0) / np.maximum(k1, 1e-9)


def limb(p, a, b, ra, rb):
    """A round limb from a to b, ra thick at a and rb at b."""
    a, b = vec(*a), vec(*b)
    ab = b - a
    t = np.clip(((p - a) @ ab) / float(ab @ ab), 0, 1)
    return np.linalg.norm(p - a - t[..., None] * ab, axis=-1) - (ra + (rb - ra) * t)


def chain(p, points, radii, k=0.0):
    d = None
    for i in range(len(points) - 1):
        e = limb(p, points[i], points[i + 1], radii[i], radii[i + 1])
        d = e if d is None else join(d, e, k)
    return d


def box(p, c, half, r):
    q = np.abs(p - vec(*c)) - (vec(*half) - r)
    return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(axis=-1), 0) - r


def join(a, b, k):
    if k <= 0:
        return np.minimum(a, b)
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * h * k / 6.0


def carve(a, b, k):
    return -join(-a, b, k)


def hash3(i, j, k):
    n = np.sin(i * 127.1 + j * 311.7 + k * 74.7) * 43758.5453
    return n - np.floor(n)


def noise(p, scale=1.0, seed=0.0):
    """Soft value noise, 0 to 1."""
    q = p.astype(np.float64) * scale + seed * 17.13
    i = np.floor(q)
    f = q - i
    f = f * f * (3 - 2 * f)
    x, y, z = i[..., 0], i[..., 1], i[..., 2]
    out = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (f[..., 0] if dx else 1 - f[..., 0]) * (f[..., 1] if dy else 1 - f[..., 1]) \
                    * (f[..., 2] if dz else 1 - f[..., 2])
                out = out + w * hash3(x + dx, y + dy, z + dz)
    return out


def fbm(p, scale, seed=0.0):
    return 0.55 * noise(p, scale, seed) + 0.3 * noise(p, scale * 2.1, seed + 3) + 0.15 * noise(p, scale * 4.3, seed + 7)


def mix(a, b, t):
    return a + (b - a) * np.asarray(t)[..., None]


def dabs(p, long, wide, seed=0):
    """Brush dabs: for each point the middle of the dab it lies under, and how
    loaded the brush was there, 0 to 1. Dabs run long up and down, on a slant."""
    a = 0.45 if seed % 2 else -0.30
    turn = np.array([[math.cos(a), 0, math.sin(a)], [0, 1, 0], [-math.sin(a), 0, math.cos(a)]])
    size = np.array([wide, wide, long])
    q = (p.astype(np.float64) @ turn.T) / size + seed * 7.31
    # Ragged edges, so no two dabs are the same shape.
    wander = np.stack([noise(q, 1.3, seed + k) - 0.5 for k in (1, 2, 3)], axis=-1)
    cell = np.floor(q + 1.5 * wander)
    middle = (cell + 0.5 - 0.5 * wander - seed * 7.31) * size
    return middle @ turn, hash3(cell[..., 0], cell[..., 1], cell[..., 2])


def rgb(code):
    return np.array([int(code[i:i + 2], 16) / 255 for i in (0, 2, 4)])


def solid(field, low, high, size, name):
    """Meshes field(points) <= 0 inside a box, in voxels of the given size."""
    import openvdb
    n = [int(math.ceil((h - l) / size)) + 1 for l, h in zip(low, high)]
    # Only the blocks a surface could pass through are worked out finely.
    block = 8
    centres = [np.minimum(np.arange(0, m, block) + (block - 1) / 2, m - 1) * size + l for m, l in zip(n, low)]
    rough = np.stack(np.meshgrid(*centres, indexing="ij"), axis=-1).astype(np.float32)
    guess = np.concatenate([field(rough[i:i + 16]) for i in range(0, len(rough), 16)])
    grid = np.repeat(np.repeat(np.repeat(guess, block, 0), block, 1), block, 2)[:n[0], :n[1], :n[2]].astype(np.float32)
    near = np.argwhere(np.abs(guess) < block * size * 0.87 * 1.35 + 0.004)
    own = np.stack(np.meshgrid(*[np.arange(block)] * 3, indexing="ij"), axis=-1).reshape(-1, 3)
    for i in range(0, len(near), 1500):
        cells = near[i:i + 1500, None, :] * block + own
        d = field((cells * size + np.array(low)).astype(np.float32))
        inside = (cells < np.array(n)).all(axis=-1)
        c = cells[inside]
        grid[c[:, 0], c[:, 1], c[:, 2]] = d[inside]
    band = 3 * size
    np.clip(grid, -band, band, out=grid)
    vol = openvdb.FloatGrid(band)
    vol.copyFromArray(grid)
    points, quads = vol.convertToQuads(0.0)
    points = points * size + np.array(low)
    return mesh(name, points, quads)


def mesh(name, points, faces):
    data = bpy.data.meshes.new(name)
    data.from_pydata(np.asarray(points, dtype=float).tolist(), [], [list(map(int, f)) for f in faces])
    data.validate()
    data.update()
    obj = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(obj)
    data.shade_smooth()
    return obj


def points_of(obj):
    out = np.empty(len(obj.data.vertices) * 3, dtype=np.float32)
    obj.data.vertices.foreach_get("co", out)
    return out.reshape(-1, 3)


def picture(name, pixels):
    """An image from rows of colours, 0 to 1 as stored, the first row at the bottom."""
    h, w = pixels.shape[:2]
    image = bpy.data.images.new(name, w, h)
    full = np.ones((h, w, 4), dtype=np.float32)
    full[..., :3] = np.clip(pixels, 0, 1)
    image.pixels.foreach_set(full.ravel())
    image.pack()
    return image


def painted(name, image, roughness=0.7):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    nodes = material.node_tree.nodes
    texture = nodes.new("ShaderNodeTexImage")
    texture.image = image
    bsdf = nodes["Principled BSDF"]
    bsdf.inputs["Roughness"].default_value = roughness
    material.node_tree.links.new(texture.outputs["Color"], bsdf.inputs["Base Color"])
    return material


def only(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
