"""Hands drawn with each finger its own colour (#1006), to see what a hand is really doing.

    py tools/anim/hand_picture.py FOLDER CLIP HAND:SECONDS[,HAND:SECONDS...] OUT.png

FOLDER is what `motion.py check NAME CLIP --out=FOLDER` wrote for the character (it has hands.json
and motion.bin in it). A row for each hand asked for: its back, its palm, the thumb's side, from
the fingertips' end, and the palm from the thumb's side. It needs no game and no Blender and takes a
second, so use it while a hand is being worked out; photograph the real one before calling it done.

    thumb yellow, index red, middle green, ring blue, little purple, palm skin

A finger lost in the palm, one that stays straight or a knuckle out of line is plain here and is a
brown lump in a photograph.
"""

import os
import sys

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hand_skin  # noqa: E402

COLOURS = {"": (222, 150, 105), "Thumb": (240, 205, 90), "Index": (240, 110, 85), "Middle": (120, 190, 120),
           "Ring": (110, 150, 220), "Little": (200, 130, 210)}
SIZE, CLOSE = 330, 2000.0


def outwards(hand):
    """1 or -1: which way round the skin's triangles are."""
    corners = hand.flat[hand.triangles]
    faces = np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0])
    return np.sign(np.sum(faces * (corners.mean(axis=1) - hand.flat.mean(axis=0)))) or 1


def draw(hand, skin, view, up):
    """The skin (points, 3) seen from the way `view` points."""
    view = view / np.linalg.norm(view)
    right = np.cross(up, view)
    right /= np.linalg.norm(right)
    up = np.cross(view, right)
    corners = skin[hand.triangles]
    faces = np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0]) * outwards(hand)
    faces /= np.maximum(np.linalg.norm(faces, axis=1, keepdims=True), 1e-12)
    light = view + up * .6 + right * .4
    light /= np.linalg.norm(light)
    middle = (skin.max(axis=0) + skin.min(axis=0)) / 2
    picture = Image.new("RGB", (SIZE, SIZE), (150, 165, 178))
    pen = ImageDraw.Draw(picture)
    for i in np.argsort(corners.mean(axis=1) @ view):
        if faces[i] @ view <= 0:
            continue
        bone = hand.bones[hand.owner[hand.triangles[i][0]]]
        colour = COLOURS[next((f for f in COLOURS if f and f in bone), "")]
        shade = .45 + .55 * max(0, faces[i] @ light)
        pen.polygon([(SIZE / 2 + (p - middle) @ right * CLOSE, SIZE / 2 - (p - middle) @ up * CLOSE) for p in corners[i]],
                    fill=tuple(int(c * shade) for c in colour))
    return picture


def row(hand, turns):
    """The five views of a hand held with these turns (bones, 4)."""
    skin, at = (v[0] for v in hand.bend(turns[None]))
    place = lambda finger: at[hand.index[hand.side + finger + "Proximal"]]
    along = (place("Index") + place("Ring")) / np.linalg.norm(place("Index") + place("Ring"))
    thumb = place("Index") - place("Little")
    thumb = thumb - along * (thumb @ along)
    thumb /= np.linalg.norm(thumb)
    palm = np.cross(along, thumb) * (1 if hand.side == "Left" else -1)
    views = [(-palm, along), (palm, along), (thumb, along), (along, palm), (thumb + palm * .8 - along * .1, along)]
    whole = Image.new("RGB", (SIZE * len(views), SIZE))
    for i, (view, up) in enumerate(views):
        whole.paste(draw(hand, skin, view, up), (i * SIZE, 0))
    return whole


def main(words):
    import motion
    folder, name, asked, out = words
    clip = next((c for c in motion.read(folder)[0] if c.name == name), None)
    if clip is None or not clip.skin:
        sys.exit("no clip %s with hands.json in %s" % (name, folder))
    rows = []
    for each in asked.split(","):
        side, at = each.split(":")
        hand = clip.skin[side.replace("Hand", "")]
        frame = min(int(round(float(at) * clip.fps)), len(clip.turn) - 1)
        made = row(hand, clip.turn[frame][[clip.index[b] for b in hand.bones]])
        ImageDraw.Draw(made).text((8, 8), "%s %.2f s" % (side, frame / clip.fps), fill="black")
        rows.append(made)
    sheet = Image.new("RGB", (rows[0].width, SIZE * len(rows)))
    for i, made in enumerate(rows):
        sheet.paste(made, (0, i * SIZE))
    sheet.save(out)
    print("picture: %s" % out)


if __name__ == "__main__":
    main(sys.argv[1:])
