"""Builds the handle on Nell's front door (#1060): a forged plate with a brass ring,
and takes the small handle the door was generated with out of its mesh. Run with:

    "C:/Program Files/Blender Foundation/Blender 4.4/blender.exe" -b \
        --python tools/props/door_handle.py -- assets/placeholder/home_props \
        assets/third_party/tripo/nells_door

The plate and the ring are ours and committed. The flattened door is written
beside the generated one, which is left as it was.

Both are built round the point the ring's middle is at, +Z up and -Y into the
room, so the door scene puts them at one place. The ring's size is what Nell's
hand is solved against (tools/anim/story_clips.py): change both together.
"""
import math
import os
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit

OUT, DOOR = sys.argv[sys.argv.index("--") + 1:]
IRON, BRASS, BRIGHT = kit.hexed("4a3f4e"), kit.hexed("d9953c"), kit.hexed("ffe39a")
ACROSS, THICK, HANG = 0.055, 0.0125, 0.055
# The plate's outline, right half, from the top point down: (across, up) from the
# ring's middle. It hangs lower and wider than it needs to for the ring, to sit
# over where the generated handle was.
OUTLINE = [(0.0, .205), (.026, .172), (.050, .160), (.082, .128), (.096, .092), (.078, .052),
        (.070, -.030), (.088, -.092), (.102, -.135), (.094, -.175), (.058, -.190),
        (.030, -.196), (0.0, -.228)]
# Where the plate's middle is, from the ring's: a little towards the door's edge
# (the door scene turns it round to face the room).
ASIDE = -0.012


def plate():
    ring = [(x + ASIDE, z) for x, z in OUTLINE]
    ring += [(-x + ASIDE, z) for x, z in reversed(OUTLINE[1:-1])]
    n = len(ring)
    mid = Vector((ASIDE, 0, -.01))
    verts, faces = [], []
    # Back edge, front edge, then a smaller raised face, so the edge is bevelled.
    for y, grow in ((0.004, 1.0), (-.006, .97), (-.012, .86)):
        verts += [(mid.x + (x - mid.x) * grow, y, mid.z + (z - mid.z) * grow) for x, z in ring]
    for row in range(2):
        for i in range(n):
            k = (i + 1) % n
            faces.append((row * n + i, row * n + k, (row + 1) * n + k, (row + 1) * n + i))
    faces.append(tuple(range(2 * n, 3 * n)))
    faces.append(tuple(range(n))[::-1])
    face = kit.thing("Plate", verts, faces, kit.coat("Iron", IRON, .5, .35), False)
    kit.paint(face, .22, 30, lambda p, n: 1.5 if abs(n.y) < .9 else 1.0)
    bits = [face]
    for x, z in ((0.0, .132), (.062, .090), (-.062, .090), (.068, -.140), (-.068, -.140),
            (0.0, -.168)):
        stud = kit.lathe("Stud", [(.0, -.002), (.015, .0), (.013, .007), (.007, .012), (.0, .013)],
                kit.coat("Brass", BRASS, .4, .5), 12)
        kit.move(stud, (x + ASIDE, -.011, z), (math.pi / 2, 0, 0))
        kit.paint(stud, .15, 40, lambda p, n: 1.25 if n.z > .3 else .9)
        bits.append(stud)
    # The boss the ring hangs from, and the loop that holds it.
    brass = kit.coat("Brass", BRASS, .35, .55)
    boss = kit.lathe("Boss", [(.034, .0), (.032, .010), (.022, .018), (.0, .021)], brass, 20)
    kit.move(boss, (0, -.010, HANG + .006), (math.pi / 2, 0, 0))
    kit.paint(boss, .15, 30, lambda p, n: 1.2 if n.z > .3 else .9)
    staple = [(0, -.012 - math.sin(a) * .030, HANG + math.cos(a) * .020)
            for a in (math.pi * i / 10 for i in range(11))]
    loop = kit.sweep("Loop", staple, .009, brass)
    kit.paint(loop, .15, 30)
    bits += [boss, loop]
    return kit.joined("DoorPlate", bits)


def ring():
    way = [(math.sin(a) * ACROSS, 0, math.cos(a) * ACROSS)
            for a in (math.tau * i / 40 for i in range(41))]
    # Heavier at the bottom, where it's taken hold of.
    radii = [THICK * (1.0 + .28 * max(0, -math.cos(math.tau * i / 40))) for i in range(41)]
    ob = kit.sweep("DoorRing", way, radii, kit.coat("Brass", BRASS, .35, .55),
            sides=14, caps=False)

    def worn(p, n):
        low = max(0, -p.z / ACROSS - .4) * 1.6
        if low <= .05:
            return 1.0
        return tuple(a + (b - a) * min(1, low) for a, b in zip((1, 1, 1),
                (BRIGHT[0] / BRASS[0], BRIGHT[1] / BRASS[1], BRIGHT[2] / BRASS[2])))
    kit.paint(ob, .14, 30, worn)
    return ob


def flatten():
    """The generated door with its own small handle pressed flat into the planks."""
    kit.clear()
    bpy.ops.import_scene.gltf(filepath=os.path.abspath(os.path.join(DOOR, "nells_door.glb")))
    mesh = next(o for o in bpy.context.scene.objects if o.type == "MESH")
    world = mesh.matrix_world
    back = world.inverted()
    for side in (-1, 1):
        # The plank face, taken from the clear wood just above the handle.
        above = sorted((world @ v.co).y * side for v in mesh.data.vertices
                if .17 < (world @ v.co).x < .31 and .60 < (world @ v.co).z < .70)
        above = [y for y in above if y > 0]
        face = above[int(len(above) * .9)]
        for v in mesh.data.vertices:
            p = world @ v.co
            if .16 < p.x < .322 and .34 < p.z < .57 and p.y * side > face:
                p.y = face * side
                v.co = back @ p
        print("FACE", side, round(face, 4))
    path = os.path.abspath(os.path.join(DOOR, "nells_door_flat.glb"))
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True)


for name, build in (("door_handle_plate", plate), ("door_handle_ring", ring)):
    kit.clear()
    build()
    kit.save(os.path.abspath(os.path.join(OUT, name + ".glb")))
flatten()
