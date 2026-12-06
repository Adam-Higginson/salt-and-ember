"""Finds the eyes on a face plate and previews a face's expressions (#409).

Works on what tools/anim/face/build_face.py made (plate.png). Everything is
measured in plate pixels: x to the right, y DOWN, the plate PLATE pixels square.

    python tools/anim/face/face_paint.py find  ASSET_DIR SPEC_DIR
    python tools/anim/face/face_paint.py sheet ASSET_DIR SPEC_DIR OUT.png [--poses a,b] [--zoom]
    python tools/anim/face/face_paint.py film  ASSET_DIR SPEC_DIR OUT.gif
    python tools/anim/face/face_paint.py export ASSET_DIR SPEC_DIR OUT.tres

    ASSET_DIR = assets/third_party/meshy/<name>_face/
    SPEC_DIR  = tools/anim/face/specs/<name>/

find   looks for the two eyes and writes, into ASSET_DIR: eyes.png (the eye
       whites with the irises painted out; alpha = the eye's opening) and
       iris.png (the irises alone, carried on up under the lash) and
       work/landmarks.png (what it found, to check by eye); and into SPEC_DIR:
       landmarks.json (each eye's box, its upper and lower edge, its lash).
sheet  paints the poses in SPEC_DIR/poses.json with the expressions in
       SPEC_DIR/expressions.json, side by side.
film   the same for SPEC_DIR/performance.json: a GIF.
export writes the game's FaceSpec resource (scripts/art/face_spec.gd) from
       the landmarks and expressions, e.g. data/characters/faces/<name>.tres.

paint() here is the same sum the game's shader does (the face block of
shaders/stylised_character.gdshader): keep the two in step.
"""
import json
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

PLATE = 1024
CURVE_SAMPLES = 64
# How far the iris travels at full gaze, across and down, in eye heights.
GAZE_REACH = (0.22, 0.12)
# How far past the eye's corners the lids reach, as a share of its width.
LID_REACH = 0.3
# How much thinner the lash is with the eye shut, and how much darker the lid
# is at the lash than at its top.
LASH_THINS = 0.4
LID_SHADE = 0.08
# The skin that stretches down as the lid starts this far above the lash,
# in eye heights.
LID_ROOF = 0.35
# Stretched lid paint this much darker than the lid's colour starts turning
# to it, and is all of it this much darker still.
LID_STREAK = (0.05, 0.12)


# ------------------------------------------------------------------ helpers
def load(path):
    return np.asarray(Image.open(path).convert("RGBA"), dtype=np.float32) / 255.0


def save(path, array):
    Image.fromarray((np.clip(array, 0.0, 1.0) * 255.0 + 0.5).astype(np.uint8)).save(path)


def sample(image, x, y):
    """Bilinear, clamped: image[y, x] at fractional pixel centres."""
    h, w = image.shape[:2]
    x = np.clip(x, 0.0, w - 1.001)
    y = np.clip(y, 0.0, h - 1.001)
    x0, y0 = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = (x - x0)[..., None], (y - y0)[..., None]
    return (image[y0, x0] * (1 - fx) * (1 - fy) + image[y0, x0 + 1] * fx * (1 - fy)
            + image[y0 + 1, x0] * (1 - fx) * fy + image[y0 + 1, x0 + 1] * fx * fy)


def grow(seed, allowed):
    """Everything in allowed that can be reached from seed."""
    reached = seed & allowed
    while True:
        wider = reached.copy()
        wider[1:] |= reached[:-1]
        wider[:-1] |= reached[1:]
        wider[:, 1:] |= reached[:, :-1]
        wider[:, :-1] |= reached[:, 1:]
        wider &= allowed
        if (wider == reached).all():
            return reached
        reached = wider


def dilate(mask, n=1):
    for _ in range(n):
        wider = mask.copy()
        wider[1:] |= mask[:-1]
        wider[:-1] |= mask[1:]
        wider[:, 1:] |= mask[:, :-1]
        wider[:, :-1] |= mask[:, 1:]
        mask = wider
    return mask


def erode(mask, n=1):
    return ~dilate(~mask, n)


def fill_holes(mask):
    border = np.zeros_like(mask)
    border[0], border[-1], border[:, 0], border[:, -1] = True, True, True, True
    return ~grow(border, ~mask)


def blur(values, n=1):
    for _ in range(n):
        padded = np.pad(values, ((1, 1), (1, 1)) + ((0, 0),) * (values.ndim - 2), mode="edge")
        values = (padded[1:-1, 1:-1] * 4 + padded[:-2, 1:-1] + padded[2:, 1:-1]
                  + padded[1:-1, :-2] + padded[1:-1, 2:]) / 8.0
    return values


def median_line(values, n=5):
    """Each value replaced by the middle one of its 2n+1 neighbours."""
    out = values.copy()
    for i in range(len(values)):
        near = values[max(i - n, 0):i + n + 1]
        near = near[~np.isnan(near)]
        if len(near):
            out[i] = np.median(near)
    return out


def smooth_line(values, n=2):
    for _ in range(n):
        padded = np.pad(values, 1, mode="edge")
        values = (padded[:-2] + 2 * padded[1:-1] + padded[2:]) / 4.0
    return values


# --------------------------------------------------------------- find eyes
def find(asset_dir, spec_dir):
    plate = load(os.path.join(asset_dir, "plate.png"))
    rgb, covered = plate[..., :3], plate[..., 3] > 0.5
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    value = rgb.max(axis=2)
    saturation = (value - rgb.min(axis=2)) / np.maximum(value, 1e-3)
    # The iris's colour, and its pupil and shaded top: dark and cold, where
    # the lash beside it is dark and warm.
    blue = covered & (((b > r + 0.08) & (b > g * 0.85)) | ((value < 0.42) & (b >= r - 0.015)))
    pale = covered & (saturation < 0.38) & (value > 0.5)

    eyes_out = np.zeros((PLATE, PLATE, 4), dtype=np.float32)
    eyes_out[..., :3] = rgb
    iris_out = np.zeros((PLATE, PLATE, 4), dtype=np.float32)
    landmarks = {"plate": PLATE, "eyes": {}}
    marks = Image.fromarray((rgb * 255).astype(np.uint8))
    draw = ImageDraw.Draw(marks)
    middles = []
    # "left" and "right" are the picture's, as you look at the plate.
    for side, columns in (("left", slice(0, PLATE // 2)), ("right", slice(PLATE // 2, PLATE))):
        half = np.zeros_like(blue)
        half[:, columns] = blue[:, columns]
        ys, xs = np.nonzero(half)
        if len(xs) < 50:
            raise SystemExit("no %s eye found: no blue there" % side)
        # Roughly: the blue blob round the middle of the blue, and the white
        # reached from it.
        cx, cy = int(np.median(xs)), int(np.median(ys))
        seed = np.zeros_like(blue)
        seed[cy - 3:cy + 4, cx - 3:cx + 4] = True
        rough = fill_holes(grow(seed | half & dilate(seed, 6), dilate(half, 2)))
        white = grow(dilate(rough, 2), pale | dilate(rough, 2))
        opening = fill_holes(white | rough)
        opening = dilate(erode(opening, 2), 2) | rough
        # The iris: all of the opening that isn't warm white (its glints are
        # cold white, its top is dark under the lash), in one piece.
        warm_white = pale & (r >= b) & (value > 0.62)
        iris = grow(seed, opening & ~warm_white)
        iris = fill_holes(dilate(erode(iris, 2), 2) | erode(rough, 1)) & opening
        # In one solid piece, without the lash's tails: thin bits cut off,
        # then every row and column filled between its ends.
        iris = dilate(erode(iris, 4), 4) & iris
        for y in np.nonzero(iris.any(axis=1))[0]:
            row = np.nonzero(iris[y])[0]
            iris[y, row.min():row.max() + 1] = True
        for x in np.nonzero(iris.any(axis=0))[0]:
            column = np.nonzero(iris[:, x])[0]
            iris[column.min():column.max() + 1, x] = True
        iris &= opening
        ys, xs = np.nonzero(opening)
        x0, x1 = int(xs.min()), int(xs.max()) + 1
        y0, y1 = int(ys.min()), int(ys.max()) + 1
        top = np.full(x1 - x0, np.nan)
        bottom = np.full(x1 - x0, np.nan)
        for i, x in enumerate(range(x0, x1)):
            column = np.nonzero(opening[:, x])[0]
            if len(column):
                top[i], bottom[i] = column.min(), column.max() + 1
        top, bottom = smooth_line(top, 5), smooth_line(bottom, 8)
        at = np.linspace(0, len(top) - 1, CURVE_SAMPLES)
        top_s = np.interp(at, np.arange(len(top)), top)
        bottom_s = np.interp(at, np.arange(len(bottom)), bottom)
        # The lash: where its dark starts and stops above the opening, column
        # by column (nothing at the corners, where there is none).
        dark = covered & (value < 0.55)
        low, high = top.copy(), top.copy()
        for i, x in enumerate(range(x0, x1)):
            if np.isnan(top[i]):
                continue
            y = int(round(top[i]))
            start = next((y - n for n in range(0, 14) if dark[y - n, x]), None)
            if start is None:
                continue
            end = start
            while end > 0 and dark[end - 1, x] and start - end < 70:
                end -= 1
            low[i], high[i] = start + 1, end
        # One column's jump would tear the lid: take each column's usual
        # neighbour first, then smooth.
        low, high = smooth_line(median_line(low, 7), 6), smooth_line(median_line(high, 7), 6)
        low_s = np.interp(at, np.arange(len(low)), low)
        high_s = np.interp(at, np.arange(len(high)), high)
        lash = int(np.nanmax(low - high))
        height = float(np.nanmax(bottom - top))
        landmarks["eyes"][side] = {
            "box": [x0, y0, x1, y1],
            "top": [round(float(v), 2) for v in top_s],
            "bottom": [round(float(v), 2) for v in bottom_s],
            "lash_low": [round(float(v), 2) for v in low_s],
            "lash_high": [round(float(v), 2) for v in high_s],
            "height": round(height, 1),
            "iris_middle": [int(np.nonzero(iris)[1].mean()), int(np.nonzero(iris)[0].mean())],
        }
        middles.append((x0 + x1) / 2)
        # The lid's colour: the skin just above the lash, at its usual shade.
        band = np.zeros_like(covered)
        for i, x in enumerate(range(x0, x1)):
            if not np.isnan(top[i]):
                y = int(high[i]) - 3
                band[max(y - 12, 0):y, x] = True
        band &= covered & (value > 0.6) & (saturation > 0.4)
        landmarks["eyes"][side]["lid_colour"] = [round(float(v), 4) for v in np.median(rgb[band], axis=0)]

        # The white with the iris painted out, in the white's own usual colour
        # (not what borders the iris: that is shaded by the lash and the rim).
        clean = rgb.copy()
        hole = dilate(iris, 3) & opening
        bright = opening & ~hole & (value > 0.75)
        usual_white = np.median(rgb[bright], axis=0) if bright.sum() > 20 else np.array([0.95, 0.86, 0.78])
        clean[hole] = usual_white
        soft = clean * opening[..., None]
        weight = opening.astype(np.float32)
        for _ in range(3):
            soft = blur(soft, 1) * opening[..., None]
            weight = blur(weight, 1) * opening
        soft = soft / np.maximum(weight, 1e-3)[..., None]
        rim = dilate(hole, 4) & opening
        clean[rim] = soft[rim]
        eyes_out[..., :3][opening] = clean[opening]
        eyes_out[..., 3] = np.maximum(eyes_out[..., 3], blur(opening.astype(np.float32), 1))

        # The iris alone, carried on upwards so that looking down doesn't show
        # where the lash cut it off.
        sprite = np.zeros((PLATE, PLATE, 4), dtype=np.float32)
        sprite[..., :3][iris] = rgb[iris]
        sprite[..., 3][iris] = 1.0
        body = iris & (saturation > 0.35) & (value < 0.75)
        usual = rgb[body].mean(axis=0) if body.any() else rgb[iris].mean(axis=0)
        # Made whole: the lash cut the iris's top off, so the rest of its
        # round is drawn in, in the iris's own colour in the lash's shadow.
        # Looking down or aside then shows a round iris, not a cut one.
        iy, ix = np.nonzero(iris)
        mid_x, half_w = (ix.min() + ix.max()) / 2.0, (ix.max() - ix.min()) / 2.0
        half_h = max(half_w * 1.15, (iy.max() - iy.min()) / 2.0 * 1.22)
        mid_y = iy.max() - half_h
        gy, gx = np.mgrid[0:PLATE, 0:PLATE]
        whole = ((gx - mid_x) / half_w) ** 2 + ((gy - mid_y) / half_h) ** 2 <= 1.0
        added = whole & ~iris & (gy < iy.min() + half_h * 0.5)
        sprite[..., :3][added] = usual * 0.62
        sprite[..., 3][added] = 1.0
        mixed = blur(sprite[..., :3], 2)
        seam = dilate(added, 3) & (sprite[..., 3] > 0)
        sprite[..., :3][seam] = mixed[seam]
        alpha = blur(sprite[..., 3], 1)
        shown = sprite[..., 3] > 0
        iris_out[..., :3][shown] = sprite[..., :3][shown]
        iris_out[..., 3] = np.maximum(iris_out[..., 3], alpha)

        for i in range(CURVE_SAMPLES - 1):
            xa = x0 + at[i]
            xb = x0 + at[i + 1]
            draw.line([(xa, top_s[i]), (xb, top_s[i + 1])], fill=(255, 0, 0), width=1)
            draw.line([(xa, bottom_s[i]), (xb, bottom_s[i + 1])], fill=(0, 255, 0), width=1)
        draw.rectangle([x0, y0, x1, y1], outline=(255, 255, 0))
        ys, xs = np.nonzero(iris & ~erode(iris, 1))
        for x, y in zip(xs, ys):
            marks.putpixel((int(x), int(y)), (255, 0, 255))

    # Colour spreads a little past each iris's edge, so its soft rim isn't dark.
    spread = iris_out[..., :3].copy()
    known = iris_out[..., 3] > 0.99
    for _ in range(3):
        total = np.zeros_like(spread)
        count = np.zeros(known.shape, dtype=np.float32)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            total += np.roll(spread * known[..., None], (dy, dx), axis=(0, 1))
            count += np.roll(known.astype(np.float32), (dy, dx), axis=(0, 1))
        fresh = ~known & (count > 0)
        spread[fresh] = (total / np.maximum(count, 1)[..., None])[fresh]
        known |= fresh
    iris_out[..., :3] = spread

    landmarks["middle_x"] = round(sum(middles) / 2, 1)
    os.makedirs(spec_dir, exist_ok=True)
    save(os.path.join(asset_dir, "eyes.png"), eyes_out)
    save(os.path.join(asset_dir, "iris.png"), iris_out)
    with open(os.path.join(spec_dir, "landmarks.json"), "w") as handle:
        json.dump(landmarks, handle, indent=1)
    box_l, box_r = landmarks["eyes"]["left"]["box"], landmarks["eyes"]["right"]["box"]
    crop = (max(box_l[0] - 60, 0), max(min(box_l[1], box_r[1]) - 90, 0),
            min(box_r[2] + 60, PLATE), min(max(box_l[3], box_r[3]) + 60, PLATE))
    marks.crop(crop).resize(((crop[2] - crop[0]) * 2, (crop[3] - crop[1]) * 2), Image.NEAREST).save(
        os.path.join(asset_dir, "work", "landmarks.png"))
    print("eyes:", {k: (v["box"], "height", v["height"]) for k, v in landmarks["eyes"].items()})


# ------------------------------------------------------------------- paint
class Face:
    def __init__(self, asset_dir, spec_dir):
        self.plate = load(os.path.join(asset_dir, "plate.png"))
        self.eyes = load(os.path.join(asset_dir, "eyes.png"))
        self.iris = load(os.path.join(asset_dir, "iris.png"))
        with open(os.path.join(spec_dir, "landmarks.json")) as handle:
            self.marks = json.load(handle)
        path = os.path.join(spec_dir, "expressions.json")
        self.expressions = json.load(open(path)) if os.path.exists(path) else {}
        self.middle = self.marks["middle_x"]

    def points(self, name):
        """An expression's pushes, with the mirrored ones written out."""
        out = []
        for point in self.expressions[name].get("points", []):
            out.append(point)
            if point.get("mirror", True):
                twin = dict(point)
                twin["at"] = [2 * self.middle - point["at"][0], point["at"][1]]
                twin["move"] = [-point["move"][0], point["move"][1]]
                out.append(twin)
        return out

    def push(self, name, x, y):
        """How far an expression moves the paint at each (x, y), in pixels."""
        dx, dy = np.zeros_like(x), np.zeros_like(x)
        for point in self.points(name):
            fall = np.exp(-(((x - point["at"][0]) / point["radius"][0]) ** 2
                            + ((y - point["at"][1]) / point["radius"][1]) ** 2))
            dx += point["move"][0] * fall
            dy += point["move"][1] * fall
        return dx, dy

    def paint(self, pose):
        """The plate as it's painted in a pose: {expression: weight, 'blink':
        0..1, 'gaze': [x, y] in -1..1 (x to the picture's right, y down)}."""
        ys, xs = np.mgrid[0:PLATE, 0:PLATE].astype(np.float32)
        qx, qy = xs.copy(), ys.copy()
        lid = float(pose.get("blink", 0.0))
        squint = 0.0
        for name, weight in pose.items():
            if name in self.expressions and weight != 0.0:
                dx, dy = self.push(name, xs, ys)
                qx -= weight * dx
                qy -= weight * dy
                lid += weight * self.expressions[name].get("lid", 0.0)
                squint += weight * self.expressions[name].get("squint", 0.0)
        lid = min(max(lid, 0.0), 1.0)
        squint = min(max(squint, 0.0), 1.0)
        colour = sample(self.plate, qx, qy)[..., :3]
        gaze = pose.get("gaze", [0.0, 0.0])
        for eye in self.marks["eyes"].values():
            x0, _y0, x1, _y1 = eye["box"]
            s = (qx - x0) / max(x1 - x0 - 1, 1) * (CURVE_SAMPLES - 1)
            # The lids reach a little past the eye's corners, easing off, so
            # the lash's tails come down with it and no edge shows.
            past = np.maximum(np.maximum(-s, s - (CURVE_SAMPLES - 1)), 0.0) / (CURVE_SAMPLES * LID_REACH)
            ease = np.clip(1.0 - past, 0.0, 1.0) ** 2
            inside = ease > 0.0
            at = np.arange(CURVE_SAMPLES)
            top = np.interp(s, at, np.array(eye["top"]))
            bottom = np.interp(s, at, np.array(eye["bottom"]))
            low = np.interp(s, at, np.array(eye["lash_low"]))
            high = np.interp(s, at, np.array(eye["lash_high"]))
            height = eye["height"]
            # The open eye: the white, and the iris where it's looking.
            reach_x, reach_y = height * GAZE_REACH[0], height * GAZE_REACH[1]
            iris = sample(self.iris, qx - gaze[0] * reach_x, qy - gaze[1] * reach_y)
            white = sample(self.eyes, qx, qy)
            eye_colour = white[..., :3] * (1 - iris[..., 3:]) + iris[..., :3] * iris[..., 3:]
            opening = white[..., 3] * (past <= 0.0)
            colour = colour * (1 - opening[..., None]) + eye_colour * opening[..., None]
            # The upper lid: the lash carried down (thinner as it shuts), and
            # the skin above it stretched down after it, as a lid is. Nothing
            # is painted in: it is all the face's own paint, moved.
            drop = lid * (bottom - low + 1.5) * ease
            lash = np.maximum(low - high, 0.0)
            thick = lash * (1.0 - LASH_THINS * np.clip(drop / height, 0.0, 1.0))
            roof = high - LID_ROOF * height
            edge = low + drop
            under = inside & (drop > 0.01) & (qy > roof) & (qy <= edge)
            in_lash = qy > edge - thick
            from_lash = low - (edge - qy) * lash / np.maximum(thick, 1e-3)
            from_skin = roof + (qy - roof) * (high - roof) / np.maximum(edge - thick - roof, 1e-3)
            lid_colour = sample(self.plate, qx, np.where(in_lash, from_lash, from_skin))[..., :3]
            # Dark paint caught in the stretch (the lash's tails, a crease)
            # would smear into streaks: the lid's own colour there instead.
            own = np.array(eye["lid_colour"], dtype=np.float32)
            streak = np.clip((own.max() - lid_colour.max(axis=2) - LID_STREAK[0]) / LID_STREAK[1], 0.0, 1.0)
            streak = np.where(in_lash, 0.0, streak)[..., None]
            lid_colour = lid_colour * (1 - streak) + own * streak
            shut = np.clip(drop / height, 0.0, 1.0)
            shade = 1.0 - LID_SHADE * shut * np.clip((qy - roof) / np.maximum(edge - roof, 1e-3), 0.0, 1.0)
            lid_colour = lid_colour * np.where(in_lash, 1.0, shade)[..., None]
            colour = np.where(under[..., None], lid_colour, colour)
            # The lower lid: the skin under the eye pushed up over its foot.
            rise = squint * (bottom - top) * 0.45 * ease
            cheek = height * 0.5
            lid_foot = bottom + cheek
            lower = inside & (rise > 0.01) & (qy < lid_foot) & (qy >= bottom - rise) & ~under
            from_y = lid_foot - (lid_foot - qy) * cheek / (cheek + rise)
            lower_colour = sample(self.plate, qx, from_y)[..., :3]
            colour = np.where(lower[..., None], lower_colour, colour)
        return colour


def crop_box(face, zoom):
    box_l, box_r = face.marks["eyes"]["left"]["box"], face.marks["eyes"]["right"]["box"]
    if zoom:
        return (box_l[0] - 50, min(box_l[1], box_r[1]) - 110, box_r[2] + 50, max(box_l[3], box_r[3]) + 40)
    width = box_r[2] - box_l[0]
    return (int(box_l[0] - width * 0.25), int(min(box_l[1], box_r[1]) - width * 0.35),
            int(box_r[2] + width * 0.25), int(max(box_l[3], box_r[3]) + width * 0.6))


def sheet(asset_dir, spec_dir, out, wanted=None, zoom=False):
    face = Face(asset_dir, spec_dir)
    poses = json.load(open(os.path.join(spec_dir, "poses.json")))
    names = wanted or list(poses)
    box = crop_box(face, zoom)
    tiles = []
    for name in names:
        tile = Image.fromarray((np.clip(face.paint(poses[name]), 0, 1) * 255).astype(np.uint8)).crop(box)
        ImageDraw.Draw(tile).text((6, 4), name, fill=(255, 255, 255), stroke_width=2, stroke_fill=(0, 0, 0))
        tiles.append(tile)
    across = min(len(tiles), 4)
    down = math.ceil(len(tiles) / across)
    w, h = tiles[0].size
    page = Image.new("RGB", (across * w, down * h), (40, 40, 40))
    for i, tile in enumerate(tiles):
        page.paste(tile, ((i % across) * w, (i // across) * h))
    page.save(out)
    print("wrote", out, page.size)


def pose_at(track, when):
    """A performance's pose at a time: its keys blended, eased in and out."""
    keys = track["keys"]
    before = [k for k in keys if k["t"] <= when]
    after = [k for k in keys if k["t"] > when]
    if not before:
        return dict(keys[0]["pose"])
    if not after:
        return dict(before[-1]["pose"])
    a, b = before[-1], after[0]
    f = (when - a["t"]) / (b["t"] - a["t"])
    f = f * f * (3 - 2 * f)
    pose = {}
    for name in set(a["pose"]) | set(b["pose"]):
        va, vb = a["pose"].get(name, 0.0), b["pose"].get(name, 0.0)
        if name == "gaze":
            va, vb = a["pose"].get(name, [0, 0]), b["pose"].get(name, [0, 0])
            pose[name] = [va[0] + (vb[0] - va[0]) * f, va[1] + (vb[1] - va[1]) * f]
        else:
            pose[name] = va + (vb - va) * f
    return pose


def film(asset_dir, spec_dir, out, fps=20):
    face = Face(asset_dir, spec_dir)
    track = json.load(open(os.path.join(spec_dir, "performance.json")))
    box = crop_box(face, False)
    frames = []
    length = track["keys"][-1]["t"]
    for i in range(int(length * fps) + 1):
        colour = face.paint(pose_at(track, i / fps))
        frames.append(Image.fromarray((np.clip(colour, 0, 1) * 255).astype(np.uint8)).crop(box))
    frames[0].save(out, save_all=True, append_images=frames[1:], duration=int(1000 / fps), loop=0)
    print("wrote", out, len(frames), "frames")


def export(asset_dir, spec_dir, out):
    face = Face(asset_dir, spec_dir)

    def numbers(values):
        return ", ".join("%.6g" % v for v in values)

    def res(name):
        return "res://" + os.path.join(asset_dir, name).replace("\\", "/")

    lines = ['[gd_resource type="Resource" script_class="FaceSpec" format=3]', "",
             '[ext_resource type="Script" path="res://scripts/art/face_spec.gd" id="1"]', "",
             "[resource]", 'script = ExtResource("1")',
             'model = "%s"' % res("model.glb"), 'plate = "%s"' % res("plate.png"),
             'eyes = "%s"' % res("eyes.png"), 'iris = "%s"' % res("iris.png")]
    for side in ("left", "right"):
        eye = face.marks["eyes"][side]
        lines.append("%s_span = Vector2(%s)" % (side, numbers([eye["box"][0] / PLATE, (eye["box"][2] - 1) / PLATE])))
        lines.append("%s_height = %.6g" % (side, eye["height"] / PLATE))
        lines.append("%s_lid = Color(%s, 1)" % (side, numbers(eye["lid_colour"])))
        edges = []
        for i in range(CURVE_SAMPLES):
            edges += [eye[key][i] / PLATE for key in ("top", "bottom", "lash_low", "lash_high")]
        lines.append("%s_edges = PackedFloat32Array(%s)" % (side, numbers(edges)))
    names = list(face.expressions)
    pushes = []
    for index, name in enumerate(names):
        for point in face.points(name):
            pushes += [index, point["at"][0] / PLATE, point["at"][1] / PLATE,
                       point["radius"][0] / PLATE, point["radius"][1] / PLATE,
                       point["move"][0] / PLATE, point["move"][1] / PLATE]
    if len(pushes) // 7 > 32:
        raise SystemExit("too many pushes: %d (the shader takes 32)" % (len(pushes) // 7))
    lines.append("expressions = PackedStringArray(%s)" % ", ".join('"%s"' % n for n in names))
    lines.append("lids = PackedFloat32Array(%s)" % numbers(face.expressions[n].get("lid", 0.0) for n in names))
    lines.append("squints = PackedFloat32Array(%s)" % numbers(face.expressions[n].get("squint", 0.0) for n in names))
    lines.append("pushes = PackedFloat32Array(%s)" % numbers(pushes))
    os.makedirs(os.path.dirname(out), exist_ok=True)
    with open(out, "w", newline=chr(10)) as handle:
        handle.write(chr(10).join(lines) + chr(10))
    print("wrote", out, len(pushes) // 7, "pushes")


if __name__ == "__main__":
    command, args = sys.argv[1], sys.argv[2:]
    if command == "find":
        find(args[0], args[1])
    elif command == "sheet":
        wanted = args[args.index("--poses") + 1].split(",") if "--poses" in args else None
        sheet(args[0], args[1], args[2], wanted, "--zoom" in args)
    elif command == "film":
        film(args[0], args[1], args[2])
    elif command == "export":
        export(args[0], args[1], args[2])
    else:
        raise SystemExit(__doc__)
