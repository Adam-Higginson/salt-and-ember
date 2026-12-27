"""Otter Nell's own body, under whatever she wears: human Nell's arms and hands to
the millimetre, so every grip and reach still fits, in short fur, with dark claws
and soft pads."""
import math

import bpy
import numpy as np

import body as B
import head as H
from shapes import ellipsoid, fbm, join, limb, mix, noise, only, rgb, smooth, vec

HAND, ARM = B.hand, B.arm


def ends(name):
    joints = B.FINGERS[name]
    tip, before = np.array(joints[3]), np.array(joints[2])
    way = (tip - before) / np.linalg.norm(tip - before)
    return tip, way, B.ROUND[name][3]


def claws(q):
    """A short blunt claw on each finger, curving down past the tip."""
    each = None
    for name in B.FINGERS:
        tip, way, r = ends(name)
        up = np.array([0, 0, 1.0])
        a = tip + way * r * 0.15 + up * r * 0.42
        b = tip + way * r * 1.70 + up * r * 0.10
        c = limb(q, tuple(a), tuple(b), r * 0.50, r * 0.20)
        each = c if each is None else np.minimum(each, c)
    return each


def arm(p):
    """An otter's forearm is stout, and hardly narrows before the wrist."""
    x = np.abs(p[..., 0])
    return ARM(p) - 0.0075 * smooth(0.36, 0.45, x) * smooth(0.640, 0.585, x)


def hand(p):
    q = B.mirrored(p)
    # Plumper than a person's: there is fur on them.
    x = q[..., 0]
    stout = 0.0060 * smooth(0.650, 0.590, x) + 0.0010 * smooth(0.64, 0.68, x)
    d = join(HAND(p) - stout, claws(q), 0.0008)
    # Pads: the heel of the hand, and one under each joint.
    d = join(d, ellipsoid(q, (0.690, 0.002, 1.1735), (0.016, 0.030, 0.0080)), 0.004)
    return d


def pads(p, n):
    """1 on the bare soles of her hands."""
    q = B.mirrored(p)
    under = smooth(0.15, -0.55, n[..., 2]) * smooth(0.630, 0.650, q[..., 0])
    spot = smooth(1.15, 0.80, np.linalg.norm((q - vec(0.690, 0.002, 1.1735)) / vec(0.021, 0.034, 0.03), axis=-1))
    spot = np.maximum(spot, smooth(1.15, 0.80, np.linalg.norm((q - vec(0.652, -0.024, 1.170)) / vec(0.022, 0.015, 0.03), axis=-1)))
    for name, joints in B.FINGERS.items():
        for k, big in ((3, 1.0), (2, 0.62)):
            at = np.array(joints[k])
            spot = np.maximum(spot, smooth(1.2, 0.8, np.linalg.norm((q - at.astype(np.float32)) / (B.ROUND[name][k] * vec(1.25 * big, 1.0, 2.2)), axis=-1)))
    return under * spot


def claw_at(p):
    q = B.mirrored(p)
    return smooth(0.0007, -0.0001, claws(q)) * (q[..., 0] > 0.69)


def fur(p, n):
    q = B.mirrored(p)
    x, z = q[..., 0], p[..., 2]
    # The same browns, the same brush and the same faded look as her head.
    c = np.broadcast_to(rgb("7c5544"), p.shape).copy()
    c = mix(c, rgb("936048"), 0.65 * smooth(0.40, 0.72, fbm(p, 24)))
    c = mix(c, rgb("5a3628"), 0.40 * smooth(0.5, 0.8, fbm(p, 36, 5)))
    c = mix(c, rgb("b08d70"), 0.55 * smooth(-0.1, -0.9, n[..., 2]) * smooth(0.2, 0.3, x))
    # Darker gloves, and silver over the backs of them.
    c = mix(c, rgb("5f4034"), 0.45 * smooth(0.640, 0.750, x))
    stroke = strokes(p)
    frost = smooth(-0.6, 0.6, stroke)
    c = mix(c, rgb("c2b5aa"), (0.10 + 0.34 * frost) * smooth(0.60, 0.67, x) * smooth(0.76, 0.70, x) * smooth(0.1, 0.8, n[..., 2]))
    c = c * (1 + 0.16 * stroke[..., None])
    c = mix(c, (c @ np.array([0.30, 0.59, 0.11]))[..., None] * np.array([1.03, 1.0, 0.97]), 0.38)
    # Her throat and chest wear the coat her head does, so nothing shows where they meet.
    c = mix(c, H.coat(H.local(p).astype(np.float32)), chest(p))
    for name, joints in B.FINGERS.items():
        for k in (1, 2):
            away = np.abs(q[..., 0] - joints[k][0]) / B.ROUND[name][k]
            near = smooth(1.6, 1.1, np.linalg.norm(q - vec(*joints[k]), axis=-1) / B.ROUND[name][k])
            c = mix(c, rgb("4a3227"), 0.07 * np.exp(-(away / 0.18) ** 2) * near)
    c = mix(c, rgb("4b322c"), 0.92 * pads(p, n))
    c = mix(c, mix(np.broadcast_to(rgb("3a2a25"), p.shape), rgb("6d574c"), smooth(0.2, 0.9, n[..., 2])), claw_at(p))
    return np.clip(c, 0, 1)


def chest(p):
    return smooth(0.150, 0.110, np.abs(p[..., 0])) * smooth(1.02, 1.08, p[..., 2])


def strokes(p):
    """Locks lying down the arm, or down the chest."""
    q = B.mirrored(p)
    x = q[..., 0]
    out = 0
    for wide, long, share, seed in ((0.0036, 0.017, 0.38, 1), (0.0018, 0.011, 0.37, 2), (0.0010, 0.007, 0.25, 3)):
        arm = noise(np.stack([x / long, p[..., 1] / wide, p[..., 2] / wide], -1), 1.0, seed)
        out = out + share * arm
    out, t = (out - 0.5) * 2, chest(p)
    return out * (1 - t) + H.strokes(H.local(p).astype(np.float32)) * t if np.any(t) else out


def flow(p, n):
    t = smooth(0.13, 0.17, np.abs(p[..., 0]))[..., None]
    v = np.sign(p[..., :1]) * np.array([1.0, 0, 0]) * t + np.array([0, 0, -1.0]) * (1 - t)
    v = v - n * (v * n).sum(-1, keepdims=True)
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-6)


def linen(p):
    x, z = np.abs(p[..., 0]), p[..., 2]
    neckline = 1.135 + 0.55 * np.maximum(x - 0.04, 0)
    return smooth(neckline + 0.002, neckline - 0.002, z) * (x < 0.3)


def covered(p):
    """1 on the front of her chest beside the open neck, where every outfit covers her."""
    x, z = np.abs(p[..., 0]), p[..., 2]
    return smooth(0.066, 0.088, x) * smooth(0.215, 0.180, x) * smooth(1.06, 1.11, z) * smooth(1.292, 1.262, z) * smooth(0.02, -0.02, p[..., 1])


def shaded(shift):
    """Her body under her clothes, dark as the inside of a fold where no outfit shows it,
    so what a deep crease uncovers is only shadow."""
    def paint(p, n):
        x, z = np.abs(p[..., 0]), p[..., 2]
        hidden = smooth(0.082, 0.096, x) * smooth(0.235, 0.215, x) * smooth(0.96, 1.00, z) * smooth(1.272, 1.255, z)
        return mix(shift(p, n), rgb("4a1d15"), hidden)
    return paint


def grow(obj, name, size):
    """Bakes where each bit of the picture lies on her, and combs the fur there."""
    only(obj)
    glow = bpy.data.materials.new("Where")
    glow.use_nodes = True
    nodes, links = glow.node_tree.nodes, glow.node_tree.links
    about = nodes.new("ShaderNodeNewGeometry")
    out = nodes.new("ShaderNodeEmission")
    links.new(out.outputs[0], nodes["Material Output"].inputs["Surface"])
    node = nodes.new("ShaderNodeTexImage")
    own = obj.data.materials[0]
    obj.data.materials[0] = glow
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 1
    got = []
    for what in ("Position", "Normal"):
        image = bpy.data.images.new(what, size, size, float_buffer=True)
        image.colorspace_settings.name = "Non-Color"
        node.image = image
        nodes.active = node
        links.new(about.outputs[what], out.inputs["Color"])
        bpy.ops.object.bake(type="EMIT", margin=6)
        a = np.empty(size * size * 4, dtype=np.float32)
        image.pixels.foreach_get(a)
        got.append(a.reshape(size, size, 4)[..., :3].astype(np.float64))
        bpy.data.images.remove(image)
    obj.data.materials[0] = own
    p, n = got
    bare = np.maximum(pads(p, n), claw_at(p))
    x = np.abs(p[..., 0])
    long = 0.80 - 0.30 * smooth(0.600, 0.665, x) - 0.10 * smooth(0.700, 0.750, x)
    long = long + (H.CHEST - long) * chest(p)
    # Short round the claws, or they are lost in it.
    long = long * (0.30 + 0.70 * np.where(x > 0.69, smooth(0.001, 0.011, claws(B.mirrored(p))), 1))
    # Nothing grows on the rim that goes up inside her neck, or it would stand out through it.
    long = long * smooth(1.275, 1.267, p[..., 2])
    long = long * (1 - bare) * (1 - linen(p)) * (1 - covered(p)) * (np.linalg.norm(p, axis=-1) > 0.1)
    # Thin where the palm begins, so the edge of a pad isn't ragged.
    long = long * (1 - 0.7 * smooth(0.0, -0.6, n[..., 2]) * smooth(0.62, 0.65, x))
    H.maps(name, p, n, np.ones(p.shape[:2]), lambda _: long, strokes_all, lambda q, s, l: 0.00025 * s, flow, whole=True, bare_of=0.45 * bare)


def strokes_all(p):
    return np.concatenate([strokes(p[r:r + 256]) for r in range(0, len(p), 256)])


def build():
    # Her clothes' insides expect the shift; fur takes the place of skin.
    B.hand, B.arm = hand, arm
    B.skin = fur
    B.shift = shaded(B.shift)
    made = B.build()
    made.data.materials[0].name = "Fur body"
    # Leaning or reaching creases her clothes at the armpit, and her chest came out through them.
    for v in made.data.vertices:
        v.co.y += 0.024 * float(covered(np.array(v.co)))
    grow(made, "otter_body", 1024 if H.WIDE < 2048 else 2048)
    # How far out along the arm each point is, so the fur knows where a sleeve ends.
    layer = made.data.uv_layers.new(name="Along")
    for lp in made.data.loops:
        layer.data[lp.index].uv = (0.0, 1.0 - abs(made.data.vertices[lp.vertex_index].co.x))
    return made
