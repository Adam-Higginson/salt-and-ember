"""Write the cinematic's shot cameras and marks into home_waters.tscn.

Re-runnable: a node that is already there is replaced, so re-aiming a shot is
one edit to the table below and one run.

A .tscn Transform3D is written ROW by row, so the flat list is
    X.x, Y.x, Z.x,  X.y, Y.y, Z.y,  X.z, Y.z, Z.z,  origin
and basis.z (a camera's backwards axis) is numbers 3, 6 and 9.
"""
import math
import re
import sys

SCENE = "scenes/prototype/intro/home_waters.tscn"


def unit(v):
    n = math.sqrt(sum(c * c for c in v))
    return tuple(c / n for c in v)


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def basis_looking(pos, target, up=(0.0, 1.0, 0.0)):
    """Godot's look_at: the node's -Z points at the target."""
    z = unit(tuple(p - t for p, t in zip(pos, target)))      # backwards
    x = unit(cross(up, z))
    y = cross(z, x)
    return x, y, z


def transform_text(pos, target):
    x, y, z = basis_looking(pos, target)
    nums = [x[0], y[0], z[0], x[1], y[1], z[1], x[2], y[2], z[2], pos[0], pos[1], pos[2]]
    return "Transform3D(%s)" % ", ".join(f"{n:.6g}" for n in nums)


def attributes_block(node, dof):
    """A CameraAttributesPractical with far depth of field, or ''."""
    if dof is None:
        return ""
    far, transition, amount = dof
    return (
        '[sub_resource type="CameraAttributesPractical" id="Attr_%s"]\n'
        "dof_blur_far_enabled = true\n"
        "dof_blur_far_distance = %s\n"
        "dof_blur_far_transition = %s\n"
        "dof_blur_amount = %s\n\n" % (node, far, transition, amount)
    )


def camera_block(node, uid, pos, target, fov, note, dof=None):
    text = (
        f'[node name="{node}" type="Camera3D" parent="Shots" unique_id={uid} groups=["shots"]]\n'
        f'editor_description = "{note}"\n'
        f"transform = {transform_text(pos, target)}\n"
        f"fov = {float(fov)}\n"
        "far = 1200.0\n"
    )
    if dof is not None:
        text += f'attributes = SubResource("Attr_{node}")\n'
    return text


def mark_block(node, uid, pos, facing, note):
    """facing is a point the mark's -Z should point at."""
    return (
        f'[node name="{node}" type="Marker3D" parent="CinematicMarks" unique_id={uid} groups=["marks"]]\n'
        f'editor_description = "{note}"\n'
        f"transform = {transform_text(pos, facing)}\n"
    )


# Where the twins sit, and the way they look: down the sun's own line.
SUN = (-0.373, 0.0, -0.928)
SEAT = (37.6, 1.6, 15.6)
SEAT_TWIN = (38.81, 1.6, 15.12)
PATH_START = (34.5, 2.33, 20.5)


def along(p, d, t):
    return tuple(a + b * t for a, b in zip(p, d))


CAMERAS = [
    # name, uid, position, look_at, fov, note
    # Director pass, 12 December: longer lenses throughout. A 40-55 degree
    # vertical field of view is wider than any lens a film would use and is
    # what made these read as game cameras. Everything here is 18-45, which
    # compresses the distance, so the sun, the islands and the chain are big
    # behind whoever is in front of them.
    #
    # Art-direction pass, 12 December: the two of them sit, two metres back
    # from the cliff edge, so every camera that holds them moved with them
    # (+2.0 on x, +0.4 on z) and dropped, because a seated head is half a
    # metre lower than a standing one.
    ("ChainLow", 1700000001, (-2.0, 10.0, -20.0), (-20.0, 0.0, -114.0), 38,
     "Shot 2: the colossal chain, low over the water, running away to the beacon.\n     "
     "A long lens, so the links pile up on each other towards the sun."),
    ("IslandReveal", 1700000002, (76.0, 12.0, -70.0), (-4.0, 42.0, 54.0), 33,
     "Shot 3: the island reveal, where the title lands. Low over the water from\n     the east, so the island stands up out of the sea rather than sitting in it\n     like a model, with the great chain sweeping down across the frame and the\n     whole upper half left open for the title. The clip island_reveal_rise\n     pushes in along this camera's own line."),
    ("VillageEvening", 1700000004, (35.6, 9.9, 28.8), (29.2, 10.2, 33.8), 38,
     "Shot 4: village life. Looks up the path past three islanders at three\n     different distances - one close on the left, the gardener at the beds in\n     the middle, one far by Cottage2 - with the bunting, flowers and lit\n     windows behind them. The clip 'village_drift' moves this one, so the\n     Inspector shows where it settles."),
    ("HomeAndBoy", 1700000005, (28.5, 7.0, 10.5), (38.0, 3.2, 18.5), 34,
     "Shot 5: home. From out over the water, looking back at the whole cliff top\n     with you small on it: your cottage, its bunting and washing, the lamp\n     posts, the jetty and the island rising behind. The sun is behind this\n     camera, so everything in it is lit rather than silhouetted, and it is the\n     one shot in the second half that does not look out to sea - which is what\n     stops shots 5 to 12 being one camera position. The clip 'cottage_push'\n     eases in towards the cliff.", (8.0, 6.0, 0.06)),
    ("TwinSeatWide", 1700000006, (37.07, 2.91, 20.34), (17.3, 2.2, -28.8), 30,
     "Shot 6: close behind you on the grass, looking out along your own line of\n     sight. There is a lamp post about two metres in front of where you sit:\n     this stands far enough back, and aims along the way you are facing rather\n     than at open sea, to put the post and its hanging lantern at the top right\n     of the frame instead of through the middle of it."),
    ("FaceClose", 1700000007, (34.93, 2.7, 16.89), (35.95, 2.42, 17.56), 26,
     "Shot 7: close on your face, side on, the sun across it and the sea behind.\n     "
     "A 26 degree lens: far enough back that the face is not distorted, with "
     "the sea behind thrown out of focus. It looks slightly down, which puts "
     "the head against the water rather than against the hanging lanterns.", (3.0, 2.5, 0.14)),
    ("TwinArrives", 1700000008, (37.4, 3.2, 21.35), (35.25, 2.47, 17.84), 36,
     "Shot 8: from behind and above, the sun dead ahead over the water. Your\n     twin walks in past the lens from the right and stops at your left, so both\n     of you and the whole sunset are in frame. This framing is #438's."),
    ("TogetherTwoShot", 1700000009, (32.74, 2.96, 16.48), (35.6, 2.32, 17.7), 32,
     "Shot 9: the two of you three-quarters on with the sun on your faces, the\n     sea behind. The land rises to y=3.5 further west and drops to 0.9 just\n     here, so this camera stands over the slope down to the water.",
     (5.5, 4.0, 0.1)),
    ("BellClose", 1700000010, (9.0, 30.4, 42.2), (5.2, 31.2, 44.9), 26,
     "Shot 10: the evening bell against the sky, from a little below and along."),
    ("BeaconFar", 1700000011, (34.6, 3.0, 15.8), (-10.0, 2.0, -120.0), 18,
     "Shot 11: the beacon, far out, waiting. The longest lens in the film, so the "
     "beacon and the islands behind it are as big as they can be."),
    ("TimeToGo", 1700000012, (38.9, 2.9, 20.05), (35.95, 2.42, 17.56), 36,
     "Shot 12: your twin calls you on, the island edge under you both."),
]

RETIRED = ["cine_seat", "cine_seat_twin", "CottageDetails"]

MARKS = [
    # name, uid, position, facing (a direction, not a point)
    ("cine_lookout", 1700001001, (35.95, 1.61, 17.56), SUN,
     "Where you sit through the second half, looking at the sunset. Back from\n     the lip of the cliff, because a seated pose puts the legs out in front\n     and at the edge itself they hang over the drop and read as floating."),
    ("cine_lookout_twin", 1700001002, (35.25, 1.63, 17.84), (-0.186, 0, -0.983),
     "Where your twin sits down beside you, on your left, facing the same way."),
    ("cine_path", 1700001003, (37.5, 1.61, 20.55), (-0.5, 0.0, -0.87),
     "Where your twin waits out of sight before they come along to you."),
    ("cine_stand", 1700001004, (35.9, 1.61, 18.45), (0.09, 0.0, -1.0),
     "Where your twin stops when they reach you: just along the grass from\n     where you are sitting. Keep it clear of cine_lookout - a walk that runs into someone stops there."),
    # Out to sea on the line the bench faces, at a seated head's height: what
    # somebody sitting there is actually looking at. @watch aims heads at it.
    ("cine_horizon", 1700001008, (-17.9, 2.5, -9.4), (0.891, 0, 0.452),
     "A point far out to sea, level with a seated child's eyes, for @watch."),
    ("cine_gardener", 1700001005, (29.5, 10.31, 33.5), (-0.94, 0.0, 0.34),
     "Where the gardener stands for the village shot, at the end of the\n     vegetable beds, turned towards them. Without this they are wherever their\n     routine has taken them and the village shot can have nobody in it."),
    ("cine_villager_near", 1700001006, (32.0, 8.7, 32.0), (-0.6, 0.0, 0.8),
     "The islander nearest the lens in the village shot, on the path below the\n     beds, turned up the hill. The near figure is what gives that shot its\n     depth: the painting has one close, one middle and one far."),
    ("cine_villager_far", 1700001007, (27.0, 9.87, 35.5), (0.8, 0.0, -0.6),
     "The islander furthest up the village shot, at the top of the beds by\n     Cottage2, turned back down the path."),
]


def main():
    text = open(SCENE, encoding="utf-8").read()

    # A tidy parent for the marks, once.
    if 'name="CinematicMarks"' not in text:
        holder = (
            '[node name="CinematicMarks" type="Node3D" parent="." unique_id=1700000100]\n'
            'editor_description = "Marks the opening cinematic uses (see '
            'data/dialogue/opening_cinematic.dlg). Marks are Marker3Ds in group '
            '\'marks\'; their -Z, the blue arrow, is the way they face."\n'
        )
    else:
        holder = ""

    blocks = [camera_block(*c) for c in CAMERAS] + [mark_block(*m) for m in MARKS]

    # Names this script used to write and no longer does. They have to be
    # stripped by name as well, or a copy left by another branch stays behind
    # with the unique_id a live node now uses.
    retired = ['[node name="%s" ' % n for n in RETIRED]

    # Depth-of-field attributes live with the other sub-resources, above the
    # nodes that use them. Old ones are taken out the same way.
    text = re.sub(r'(?m)^\[sub_resource type="CameraAttributesPractical" id="Attr_[^"]+"\]\n'
                  r'(?:(?!\[sub_resource|\[node ).*\n)*', "", text)
    attrs = "".join(attributes_block(c[0], c[6] if len(c) > 6 else None) for c in CAMERAS)
    if attrs:
        first_node = re.search(r"(?m)^\[node ", text)
        text = text[:first_node.start()] + attrs + text[first_node.start():]

    # Take out every copy already there, so this can be run again. The old
    # pattern tripped over the "]" inside groups=["shots"]; ".*\]" to the end
    # of the header line is what matches a node line with groups on it.
    gone = 0
    for block in blocks + retired:
        name = re.match(r'\[node name="([^"]+)"', block).group(1)
        pattern = re.compile(
            r'(?m)^\[node name="%s" type="[^"]+" parent="[^"]*".*\]\n'
            r'(?:(?!\[node |\[connection|\[editable).*\n)*'
            % re.escape(name))
        text, n = pattern.subn("", text)
        gone += n

    cut = re.search(r"(?m)^\[editable |^\[connection ", text)
    at = cut.start() if cut else len(text)
    addition = holder + "\n".join(blocks)
    if not addition.endswith("\n"):
        addition += "\n"
    text = text[:at] + addition + "\n" + text[at:]

    open(SCENE, "w", encoding="utf-8", newline="\n").write(text)
    print(f"wrote {len(CAMERAS)} cameras and {len(MARKS)} marks "
          f"({gone} old copies taken out first)")


if __name__ == "__main__":
    sys.exit(main())
