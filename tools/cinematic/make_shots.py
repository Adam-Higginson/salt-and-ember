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
    """The blue arrow (-Z) faces along the supplied direction."""
    return (
        f'[node name="{node}" type="Marker3D" parent="CinematicMarks" unique_id={uid} groups=["marks"]]\n'
        f'editor_description = "{note}"\n'
        f"transform = {transform_text(pos, along(pos, facing, 1))}\n"
    )


# Where the twins sit, and the way they look: down the sun's own line.
SUN = (-0.373, 0.0, -0.928)
# Centre of the two performances. The plank is offset twelve centimetres
# along its length to leave a gap at the foot of the steps.
SEAT_CENTRE = (35.6, 1.6, 17.7)
ACROSS = (0.928, 0, -0.373)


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
     "Shot 3: Look back along the chain. Keep the upper sky open for the name."),
    ("VillageEvening", 1700000004, (30.0, 12.75, 39.25), (27.2, 11.06, 33.7), 40,
     "Shot 4: Look over the fisherman to the gardener and bell-ringer. Let the chain lead out to sea."),
    ("HomeAndBoy", 1700000005, (31.0, 3.4, 14.73), (38.8, 2.6, 19.1), 34,
     "Shot 5: Ease past the lamp towards the waiting child and the green door.", (15.0, 9.0, 0.018)),
    ("TwinSeatWide", 1700000006, (37.88, 2.99, 20.09), (22.81, -0.52, -29.05), 32,
     "Shot 6: The sunset over the shoulder. Keep clear sky between the head and the lamp."),
    ("FaceClose", 1700000007, (35.39, 2.58, 16.31), (36.02, 2.46, 17.39), 25,
     "Shot 7: Hold the eyes against the cottage. The first glance leads the turn.", (3.0, 2.5, 0.14)),
    ("TwinArrives", 1700000008, (33.25, 3.57, 20.70), (36.54, 2.33, 16.65), 39,
     "Shot 8: Look over the bench towards the curve of the cottage path."),
    ("TogetherTwoShot", 1700000009, (33.94, 2.62, 15.74), (35.59, 2.49, 17.60), 33,
     "Shot 9: The twins exchange a look with the cottage garden behind them.",
     (5.5, 4.0, 0.1)),
    ("BellClose", 1700000010, (1.5923, 30.71, 43.25278), (4.0, 31.76, 46.0), 28,
     "Shot 10: Keep the swinging rim clear of the cross braces and the smaller bell."),
    ("BeaconFar", 1700000011, (34.6, 3.0, 15.8), (-10.0, 2.0, -120.0), 18,
     "Shot 11: the beacon, far out, waiting. The longest lens in the film, so the "
     "beacon and the islands behind it are as big as they can be."),
    ("TimeToGo", 1700000012, (31.49, 3.10, 16.48), (36, 2.36, 17.18), 40,
     "Shot 12: look back towards home, ready for the player camera to take over."),
]

RETIRED = ["cine_seat", "cine_seat_twin", "CottageDetails", "cine_bench_end"]

MARKS = [
    # name, uid, position, facing (a direction, not a point)
    ("cine_lookout", 1700001001, along(along(SEAT_CENTRE, ACROSS, .52), SUN, .35), SUN,
     "Where you sit through the second half, looking at the sunset. Back from\n     the lip of the cliff, because a seated pose puts the legs out in front\n     and at the edge itself they hang over the drop and read as floating."),
    ("cine_lookout_twin", 1700001002, along(along(SEAT_CENTRE, ACROSS, -.52), SUN, .35), SUN,
     "Where your twin sits down beside you, on your left, facing the same way."),
    ("cine_call", 1700001013, (36.79, 2.59, 15.39), SUN,
     "A small turn towards the sound before the twin comes into view."),
    ("cine_path", 1700001003, (40.36662, 1.60, 17.14229), (-.933116, 0, -.359576),
     "Start on the cottage path facing the lamp. Stay below the stairs."),
    ("cine_stand", 1700001004, (34.50981, 1.60, 16.59676), (0.096, 0, 0.748),
     "Come across the open ground in front of the seated player."),
    ("cine_bench_front", 1700001010, (34.60578, 1.60, 17.34507), (0.38, 0, 0.22),
     "Curve into the seat without turning through the end support."),
    ("cine_step_out", 1700001011, (34.623, 1.6, 16.476), ACROSS,
     "Step forward onto the open path before heading for the house."),
    ("cine_lamp_side", 1700001012, (36.629, 1.6, 15.702), (0.6, 0, 0.8),
     "Past the bench and clear of both the lamp post and your twin."),
    # Out to sea on the line the bench faces, at a seated head's height: what
    # somebody sitting there is actually looking at. @watch aims heads at it.
    ("cine_horizon", 1700001008, (5.76, 2.70, -56.54), (0.891, 0, 0.452),
     "A point far out to sea, level with a seated child's eyes, for @watch."),
    ("cine_gardener", 1700001005, (26.55, 9.83, 35.45), (-0.93, 0, -0.36),
     "Where the gardener stands for the village shot, at the end of the\n     vegetable beds, turned towards them. Without this they are wherever their\n     routine has taken them and the village shot can have nobody in it."),
    ("cine_villager_near", 1700001006, (28.9, 10.60, 35.9), (-0.72, 0, -0.69),
     "The islander nearest the lens in the village shot, on the path below the\n     beds, turned up the hill. The near figure is what gives that shot its\n     depth: the painting has one close, one middle and one far."),
    ("cine_villager_far", 1700001007, (26.43, 9.81, 33.25), (0.71, 0, 0.7),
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
