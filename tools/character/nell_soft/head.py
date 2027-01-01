"""Nell's gentler face (#1185): the same head as ../nell/head.py, with expressions that
move the way real faces do, a softer brush, and a mouth that is whole inside.

What real smiles do, and hers now does too:
- The lip corners draw out, up and back. The best liked smiles raise them 13 to 17 degrees
  (Helwig and others, "Dynamic properties of successful smiles", PLOS ONE 2017).
- The cheeks bunch up against the fold beside the mouth, and push the lower lids up.
- Open, the top lip goes almost straight: the bottom lip makes the bowl, and teeth fill it.
- Teeth stay where they are. The lips are drawn off them.

Import this in place of ../nell/head.py. Worked in the same millimetres."""
import importlib.util
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(1, os.path.join(HERE, "..", "nell"))
from shapes import smooth

_spec = importlib.util.spec_from_file_location("human_head", os.path.join(HERE, "..", "nell", "head.py"))
human = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(human)
MOUTH_HALF, MOUTH_Z, mouth_z = human.MOUTH_HALF, human.MOUTH_Z, human.mouth_z

# How far the lip corners stand above the middle, at rest and in the widest smile, and how
# far out from the middle a smile draws them.
REST_CURL, SMILE_CURL, WIDEN = 4.2, 11.0, 8.5
# The fold from beside her nose to beside her mouth, as seen from in front.
FOLD = [(23, -23), (34, -36), (40, -56)]

# Besides the words ../nell/head.py knows: "flat" takes the curl out of the lips, and
# "cover" brings the top lip down over the teeth.
human.REST = REST = dict(low=0.22, cheek=0.15, brow=0.6, inner=4.6, outer=-1.2, sly=0.08, ease=0.60)
human.SHAPES = {
    "Fcl_EYE_Close": dict(REST, shut=1.0),
    "Fcl_ALL_Joy": dict(shut=0.90, low=0.3, happy=2.3, smile=0.95, jaw=0.50, brow=0.5, inner=4.2, outer=-1.8, cheek=1.15, sly=0.10),
    "Fcl_ALL_Fun": dict(shut=0.14, low=0.55, happy=0.35, smile=0.60, brow=0.3, inner=4.2, outer=-1.8, cheek=0.85, sly=0.30),
    "Fcl_ALL_Sorrow": dict(shut=0.26, smile=-0.68, inner=9.0, outer=-3.5, knit=0.6, pout=0.5),
    "Fcl_ALL_Angry": dict(shut=0.2, low=0.35, smile=-0.45, inner=-4.0, outer=0.8, knit=1.0, press=1.0),
    "Fcl_ALL_Surprised": dict(shut=-0.05, wide=1.0, brow=6.5, inner=3.0, jaw=0.95, round=0.95, ease=1.0, flat=0.9, cover=0.4),
    "Fcl_MTH_A": dict(REST, jaw=0.80, round=0.18),
    "Fcl_MTH_O": dict(REST, jaw=0.55, round=1.45, flat=0.9, pout=1.0, cover=1.0),
    "Fcl_MTH_E": dict(REST, jaw=0.34, smile=0.30, ease=0.0, cheek=0.3),
}
human.PAINT.update(
    hollows=0.28, underneath=0.12, about_mouth=0.16, sides=0.10, cheekbones=0.12, beside_nose=0.12, under_lip=0.12,
    bridge=0.14, sockets=0.30,
    brow_thick=5.0, brow_edge=(1.7, -1.4), brow_colour="5a4a42", brow_strength=0.80, brow_hairs=0.0, brow_light="9a8a80",
    lines=[([(29, 74, -28), (37.5, 66, -39), (42, 57, -54)], 3.4, 0.17), ([(57, 53, 0), (62, 48, 1), (67, 41, 3)], 1.6, 0.30),
           ([(23, 73, -10), (35, 73, -15), (48, 66, -12)], 2.0, 0.32), ([(0, 74, 47), (18, 71, 48.5), (34, 63, 46)], 1.6, 0.20)])


def names(kind):
    return np.array([k if isinstance(k, str) else k[0] for k in kind])


def whole_mouth(P, low, what):
    """The teeth run on past the corners of a closed mouth, and the roof and floor of
    the mouth stand clear of them there."""
    P = P.copy()
    a = np.linspace(-1.45, 1.45, 19)
    for below in (False, True):
        rows = np.nonzero((what == "tooth") & (low == below))[0].reshape(3, 19)
        x = (25.0 if below else 35.0) * np.sin(a) / math.sin(1.45)
        u = np.abs(x) / 35
        for row, back in zip(rows, (5.5, 0, -1)):
            P[row, 0] = x * (1 - back * 0.012)
            P[row, 1] = 81 - 13.0 * u ** 2 - 9 * u ** 5 - (13.0 if below else 10.0) - back
            P[row, 2] += 0 if below else 4.5 * u ** 2
        across = -np.cos(np.linspace(0, math.pi, 27))
        for name, rises in (("mouth", (1.0, 5)), ("deep", (17, 19, 1))):
            rings = np.nonzero((what == name) & (low == below))[0].reshape(len(rises), 27)
            for ring, rise in zip(rings, rises):
                P[ring, 2] += (-1 if below else 1) * rise * 0.5 * np.abs(across) ** 4
    return P


def fold_from(ax, z):
    """How far a point is from the fold beside her mouth, positive on the cheek's side,
    and how far down the fold that is, 0 to 1."""
    a, b, c = (np.array(v, float) for v in FOLD)
    k = np.linspace(0, 1, 40)[:, None]
    path = a * (1 - k) * (1 - 2 * k) + b * 4 * k * (1 - k) + c * k * (2 * k - 1)
    far = np.linalg.norm(np.stack([ax, z], -1)[:, None] - path[None], axis=-1)
    near = far.argmin(1)
    way, off = np.gradient(path, axis=0)[near], np.stack([ax, z], -1) - path[near]
    return np.where(way[:, 0] * off[:, 1] > way[:, 1] * off[:, 0], 1, -1) * far.min(1), k[near, 0]


_pose = human.pose
_seen = {}


def pose(P, flat, skin, low, kind, want):
    """Where every point goes for a look. Lids, brows, pouting and frowning are ../nell's;
    smiles, cheeks and the jaw are done here."""
    get = lambda k: want.get(k, 0.0)
    what = names(kind)
    _seen.update(what=what, low=low)
    P = whole_mouth(P, low, what)
    x, f, z = P[:, 0], P[:, 1], P[:, 2]
    ax, side = np.abs(x), np.sign(x)
    face = smooth(-5, 45, f)
    only = what == "skin"
    bump = lambda cx, cz, r, rz=None: np.exp(-((ax - cx) / r) ** 2 - ((z - cz) / (rz or r)) ** 2) * face
    corner = bump(MOUTH_HALF, MOUTH_Z + 4, 15, 14)
    smile, jaw = get("smile"), get("jaw")
    sunny = max(smile, 0)
    d = np.zeros_like(P)

    # A smile is one soft curve: the middle stays nearly flat, and the turn upward
    # comes on toward the corners as they draw apart.
    t = ax / MOUTH_HALF
    was = mouth_z(ax) - MOUTH_Z
    band = np.exp(-((z - MOUTH_Z - was * 0.5) / 17) ** 4) * face * (1 - smooth(1.0, 1.75, t))
    if smile < 0:
        # Without the small point in the middle of her lips, which any pull makes a V of.
        d[:, 2] += 1.2 * np.exp(-(x / 6.0) ** 2) * band
    else:
        most = REST_CURL if get("ease") else REST_CURL + (SMILE_CURL - REST_CURL) * sunny
        d[:, 2] += (most * (1 - get("flat")) * np.minimum(t, 1.25) ** 2.5 - was) * band
        # Both lips thin as they stretch.
        up = z - mouth_z(ax)
        d[:, 2] -= 0.16 * sunny * np.clip(up, -9, 7) * np.exp(-(ax / 30) ** 4) * face * only * np.exp(-(up / 11) ** 4)
        spread = np.where(t < 1, t, 1 - smooth(1.0, 2.0, t)) * np.exp(-((z - MOUTH_Z - 3) / 19) ** 2) * face
        d[:, 0] += side * WIDEN * sunny * spread
        # The corners tuck back into the cheek.
        d[:, 1] -= 4.5 * sunny * bump(MOUTH_HALF + 1, MOUTH_Z + 6, 9, 9)
    d[:, 0] -= side * corner * 2.0 * get("ease")

    # The cheek bunches up and forward, and stops short at the fold.
    cheek = get("cheek")
    if cheek:
        beyond, along = fold_from(ax, z)
        apple, edge = bump(43, -25, 19, 17), smooth(-1.0, 7.0, beyond)
        d[:, 2] += 5.5 * cheek * apple * (0.35 + 0.65 * edge) * only
        d[:, 1] += 5.0 * cheek * apple * edge * only
        d[:, 0] += side * 2.5 * cheek * apple * edge * only
        ends = smooth(-0.05, 0.2, along) * (1 - 0.5 * smooth(0.8, 1.0, along))
        d[:, 1] -= 2.0 * cheek * np.exp(-((beyond + 0.5) / 2.6) ** 2) * ends * face * only
        # The muscle round the eye rolls the lower lid's skin into a soft ridge.
        d[:, 1] += 1.3 * cheek * bump(37, -11.5, 14, 4) * only
        d[:, 2] += 1.5 * cheek * bump(37, -13, 16, 6) * only
        # The wings of her nose draw apart.
        d[:, 0] += side * 1.6 * cheek * bump(16, -27, 7, 8) * only

    # Mischief: her left brow and the left corner of her mouth know something.
    sly = get("sly")
    if sly:
        hers = smooth(-4, 14, x)
        d[:, 2] += sly * hers * (5.0 * bump(34, 29, 20, 13) + 1.7 * bump(MOUTH_HALF + 2, MOUTH_Z + 6, 13, 14))
        d[:, 0] += sly * hers * 1.0 * corner
        d[:, 2] -= sly * (1 - hers) * (0.8 * bump(24, 26, 20, 12) + 0.5 * corner)
        d[:, 1] += sly * hers * 1.6 * bump(41, -30, 16, 13)

    # The jaw swings on its hinge, by the ears, and the lips part in a lens.
    tooth, tongue = what == "tooth", what == "tongue"
    if jaw:
        line = mouth_z(np.clip(x, -MOUTH_HALF, MOUTH_HALF))
        near = np.clip(1 - t ** 2, 0, 1) ** (0.75 - 0.2 * sunny - 0.28 * get("round"))
        width = 2 + 17 * (1 - near) + 1.3 * np.maximum(ax - MOUTH_HALF, 0)
        inner = np.isin(what, ("mouth", "deep", "tooth", "tongue"))
        parted = np.where(inner, low, low | (line - z > 0.3)).astype(float)
        drop = parted * near + np.where(inner, 0.5, smooth(-width, width, line - z)) * (1 - near)
        held = np.isin(what, ("deep", "tooth", "tongue"))
        drop[held] = low[held]
        drop *= smooth(-25, 35, f) * smooth(-138, -92, z)
        a = math.radians(11.5) * jaw * drop
        hf, hz = f + 5, z + 22
        d[:, 1] += hf * np.cos(a) + hz * np.sin(a) - hf
        d[:, 2] += hz * np.cos(a) - hf * np.sin(a) - hz
        # Smiling, the top lip is drawn up almost straight off the teeth.
        lift = 1.0 * jaw + 3.5 * sunny * min(jaw * 2, 1)
        d[:, 2] += lift * np.exp(-(ax / 23) ** 4) * np.exp(-((z - MOUTH_Z - 4) / 9) ** 2) * face * ~low
        d[:, 0] -= side * corner * 3.0 * jaw * (1 - sunny)
    # Her lower teeth and tongue lie low behind the lip.
    opened = min(jaw * 2.5, 1)
    d[tooth & low] -= np.array([0, 5.0, 6.0]) * opened
    d[tongue] -= np.array([0, 7.0, 4.5]) * opened
    if tongue.any():
        d[tongue, 2] -= 0.45 * (z[tongue] - z[tongue].mean())
        d[tongue, 0] += 0.25 * x[tongue]
    # Lips drawn in to an "oh" bring no teeth through their corners.
    d[tooth, 0] -= (0.16 * get("round") * x)[tooth]
    d[tooth, 1] -= (5.0 * get("round") * (ax / 35) ** 2)[tooth]
    d[:, 2] -= 3.2 * get("cover") * np.exp(-(ax / 24) ** 4) * np.exp(-((z - MOUTH_Z - 3) / 8) ** 2) * face * ~low * np.isin(what, ("skin", "mouth"))

    theirs = {k: v for k, v in want.items() if k not in ("ease", "cheek", "sly", "jaw", "flat", "cover")}
    return _pose(P, flat, skin, low, kind, dict(theirs, smile=min(smile, 0))) + d


human.pose = pose


def build():
    face, eyes = human.build()
    what, low = _seen["what"], _seen["low"]
    assert len(what) == len(face.data.vertices), "the points were built in another order"
    # The lining faces into her mouth, all round: the game doesn't draw backs.
    lining = np.isin(what, ("mouth", "deep"))
    middle = human.world(np.array([0, 45.0, MOUTH_Z]))
    # Her tongue is a closed shape, and faces out from its own middle.
    tongue = what == "tongue"
    heart = np.mean([v.co for v in face.data.vertices if tongue[v.index]], axis=0)
    turned = 0
    for polygon in face.data.polygons:
        if lining[list(polygon.vertices)].any():
            way = middle - np.array(polygon.center)
        elif tongue[polygon.vertices[0]]:
            way = np.array(polygon.center) - heart
        else:
            continue
        if np.array(polygon.normal) @ way < 0:
            polygon.flip()
            turned += 1
    print("PART the lining of her mouth:", turned, "faces turned round")
    # It goes dark straight behind the lips, so no light catches in the corners.
    layer = face.data.uv_layers[0].data
    dark = np.zeros(len(what), dtype=bool)
    across = np.abs(np.cos(np.linspace(0, math.pi, 27)))
    for below in (False, True):
        lips = np.nonzero((what == "mouth") & (low == below))[0].reshape(2, 27)
        dark[lips[1]] = True
        dark[lips[0][across > 0.80]] = True
        dark[np.nonzero((what == "deep") & (low == below))[0][:27]] = True
    for polygon in face.data.polygons:
        inside = lining[list(polygon.vertices)].any()
        for at in polygon.loop_indices:
            point = face.data.loops[at].vertex_index
            if dark[point]:
                layer[at].uv = human.SWATCH["dark"]
            elif tongue[point]:
                # In the shade of her mouth, which no light in the game knows about.
                layer[at].uv = human.SWATCH["gum"]
            elif inside and what[point] == "skin":
                # Where the lip turns in, or every colour between its place in the picture and
                # the lining's would show along the edge.
                layer[at].uv = human.SWATCH["lip"]
    face.data.update()
    return face, eyes
