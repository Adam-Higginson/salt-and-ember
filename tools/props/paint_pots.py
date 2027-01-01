"""Repaints a generated pot's picture to match its approved painting (#1209).

Used by break_up.py ("paint=<design>:<painting.png>"), inside Blender. The generator smooths
away the brushwork, so each texel is painted again from where it sits on the pot: round
and up gives the glaze line and the fish, and a field of slanted cells gives the facets
of the brush. Within, it is dark.
"""

import bpy
import numpy as np

SIDE = 1024
OCHRE = (216, 114, 30)
OCHRE_DARK = (130, 58, 18)
CREAM = (240, 212, 164)
BRICK = (165, 60, 28)
TERRACOTTA = (204, 98, 44)
GLAZE = (52, 92, 120)
WAVE = (242, 212, 168)
WITHIN = (74, 32, 18)


def rgb(colour):
    return np.array(colour, dtype=np.float32) / 255.0


def read(path):
    image = bpy.data.images.load(path, check_existing=True)
    w, h = image.size
    return np.array(image.pixels[:], dtype=np.float32).reshape(h, w, image.channels)[:, :, :3]


def places(whole):
    """Where each texel sits on the pot, and which way it faces: (place, facing, covered)."""
    mesh = whole.data
    mesh.calc_loop_triangles()
    uv = mesh.uv_layers.active.data
    place = np.zeros((SIDE, SIDE, 3), np.float32)
    facing = np.zeros((SIDE, SIDE, 3), np.float32)
    covered = np.zeros((SIDE, SIDE), bool)
    for tri in mesh.loop_triangles:
        t = np.array([uv[i].uv for i in tri.loops], np.float64) * SIDE - 0.5
        p = np.array([mesh.vertices[i].co for i in tri.vertices])
        n = np.array([mesh.vertices[i].normal for i in tri.vertices])
        low = np.maximum(np.floor(t.min(0)).astype(int) - 1, 0)
        high = np.minimum(np.ceil(t.max(0)).astype(int) + 2, SIDE)
        if (high <= low).any():
            continue
        xs, ys = np.meshgrid(np.arange(low[0], high[0]), np.arange(low[1], high[1]))
        a, b, c = t
        area = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(area) < 1e-9:
            continue
        u = ((b[1] - c[1]) * (xs - c[0]) + (c[0] - b[0]) * (ys - c[1])) / area
        v = ((c[1] - a[1]) * (xs - c[0]) + (a[0] - c[0]) * (ys - c[1])) / area
        w = 1 - u - v
        inside = (u > -0.02) & (v > -0.02) & (w > -0.02)
        where = (ys[inside], xs[inside])
        mix = np.stack([u[inside], v[inside], w[inside]], 1)
        place[where] = mix @ p
        facing[where] = mix @ n
        covered[where] = True
    return place, facing, covered


def spread(picture, covered, steps=10):
    """Bleeds the paint past the edges of each patch, so no seam shows."""
    picture, covered = picture.copy(), covered.copy()
    for _ in range(steps):
        for axis, by in ((0, 1), (0, -1), (1, 1), (1, -1)):
            near = np.roll(covered, by, axis) & ~covered
            picture[near] = np.roll(picture, by, axis)[near]
            covered |= near
    return picture


def facets(place, height, seed, count=150):
    """The flat dabs of a loaded brush: a value for each, and a fine bristle over it."""
    rng = np.random.default_rng(seed)
    flat = place.reshape(-1, 3) / height
    # Slanted and long, as the painting's are.
    lean = np.array([[1.0, 0.0, 0.45], [0.0, 1.0, 0.45], [-0.3, -0.3, 1.5]])
    spots = rng.uniform(-0.7, 1.1, (count * 6, 3))
    worth = rng.uniform(-1, 1, len(spots))
    value = np.empty(len(flat), np.float32)
    for i in range(0, len(flat), 20000):
        part = flat[i:i + 20000]
        far = ((part[:, None, :] @ lean - spots[None] @ lean) ** 2).sum(2)
        value[i:i + 20000] = worth[far.argmin(1)]
    bristle = np.sin(flat @ np.array([61.0, 47.0, 23.0]) + 3 * np.sin(flat @ np.array([9.0, -7.0, 11.0])))
    return (value + 0.16 * bristle).reshape(place.shape[:2])


def ragged(round_, seed):
    rng = np.random.default_rng(seed)
    line = np.zeros_like(round_)
    for waves, size in ((3, 0.010), (7, 0.008), (17, 0.007), (41, 0.006), (83, 0.004)):
        line += size * np.sin(round_ * waves + rng.uniform(0, 6.28))
    return line


def fish(painting, round_, up):
    """The painted fish, lifted from the painting, wrapped on the front and the back."""
    h, w = painting.shape[:2]
    # Its box in the painting, as shares of the picture (up from the bottom).
    left, right, low, high = 0.315, 0.722, 0.485, 0.70
    wide, middle, tall = 1.42, 0.735, 0.30
    mask = np.zeros(round_.shape, bool)
    for turn in (-np.pi / 2, np.pi / 2):
        away = np.angle(np.exp(1j * (round_ - turn)))
        x = away / wide + 0.5
        y = (up - middle) / tall + 0.5
        on = (x >= 0) & (x <= 1) & (y >= 0) & (y <= 1)
        px = ((left + x * (right - left)) * (w - 1)).clip(0, w - 1).astype(int)
        py = ((low + y * (high - low)) * (h - 1)).clip(0, h - 1).astype(int)
        seen = painting[py, px]
        # Red paint, not cream: little green in it beside the red.
        mask |= on & (seen[:, :, 1] < 0.56 * seen[:, :, 0])
    return mask


def paint(whole, size, design, painting_path):
    shader = next(n for m in whole.data.materials for n in m.node_tree.nodes
                  if n.type == "BSDF_PRINCIPLED")
    tree = shader.id_data
    was = next(n.image for n in tree.nodes
               if n.type == "TEX_IMAGE" and "basecolor" in n.image.name.lower())
    old = np.array(was.pixels[:], np.float32).reshape(was.size[1], was.size[0], -1)[:, :, :3]
    place, facing, covered = places(whole)
    up = place[:, :, 2] / size.z
    round_ = np.arctan2(place[:, :, 1], place[:, :, 0])
    out = np.hypot(place[:, :, 0], place[:, :, 1])
    inward = (facing[:, :, 0] * place[:, :, 0] + facing[:, :, 1] * place[:, :, 1]) < 0
    floor = (facing[:, :, 2] > 0.5) & (out < size.x * 0.34) & (up < 0.5)
    dab = facets(place, size.z, 11)
    value = 1.0 + 0.10 * dab
    picture = np.zeros((SIDE, SIDE, 3), np.float32)
    if design == "cream_fish":
        line = 0.53 + ragged(round_, 4)
        low = up < line
        picture[:] = rgb(CREAM)
        picture[low | fish(read(painting_path), round_, up)] = rgb(BRICK)
        value = np.where(low, value, 1.0 + 0.055 * dab)
    elif design == "ochre_rope":
        picture[:] = rgb(OCHRE)
        # The rope's grooves, from the shading the generator did get right.
        light = old.mean(2)
        groove = np.clip((0.49 - light) / 0.07, 0, 1) * ((up > 0.66) & (up < 0.90))
        picture += (rgb(OCHRE_DARK) - picture) * groove[:, :, None]
    else:
        blue = old[:, :, 2] > old[:, :, 0]
        pale = old[:, :, 1] > 0.62
        picture[:] = rgb(TERRACOTTA)
        picture[blue] = rgb(GLAZE)
        picture[pale] = rgb(WAVE)
    picture *= value[:, :, None]
    # Under the lip and at the foot it's a little darker, as it is in the paintings.
    picture *= (1.0 - 0.16 * np.exp(-((up - 0.03) / 0.05) ** 2))[:, :, None]
    dark = np.where(floor, 1.0, np.clip((0.975 - up) / 0.05, 0, 1) * inward)
    within = rgb(WITHIN) * (1.0 + 0.12 * dab)[:, :, None]
    picture += (within - picture) * dark[:, :, None]
    picture = spread(np.clip(picture, 0, 1), covered)
    new = bpy.data.images.new(design + "_painted", SIDE, SIDE)
    new.pixels = np.dstack([picture, np.ones((SIDE, SIDE), np.float32)]).ravel().tolist()
    new.pack()
    node = tree.nodes.new("ShaderNodeTexImage")
    node.image = new
    for name, worth in (("Roughness", 0.85), ("Metallic", 0.0)):
        for link in list(shader.inputs[name].links):
            tree.links.remove(link)
        shader.inputs[name].default_value = worth
    tree.links.new(node.outputs["Color"], shader.inputs["Base Color"])
    print("PAINTED", design, f"{covered.mean():.2f} of the picture")
