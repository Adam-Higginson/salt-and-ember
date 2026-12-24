"""The captain in his chair, posed here in Blender on the heron's own skeleton (no bought clips).

    blender -b --factory-startup --python tools/anim/heron_clips.py -- OUT_FOLDER [CLIP ...] [--look PICTURES]

    Sit_Asleep  slumped and cold, head sunk in his collar (loops)
    Sit_Surface the head comes up a crack out of his sleep (once)
    Sit_Murmur  half awake, head just up (loops)
    Sit_Stir    from there one wing holds something out (once)
    Sit_Offer   and goes on holding it out, not quite steadily (loops)
    Sit_Wake    starts, shades his eyes, looks down at the light, then at whoever is there (once)
    Sit_Awake   sitting up and looking at you (loops)

Sit_Surface runs from Sit_Asleep to Sit_Murmur and Sit_Stir from there to Sit_Offer; Sit_Wake runs
from Sit_Asleep to Sit_Awake. The files hold the skeleton and the movement only, never his body, which is bought art: assets/placeholder/
is public. They only fit a chair whose seat, arms and place are those of CHAIR.
Shares its posing with grave_clips.py and climb_clips.py. --look photographs him in his own body.
"""

import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import grave_clips as G  # noqa: E402
import climb_clips as C  # noqa: E402

HERON = "assets/third_party/meshy/heron/rig/rigged.glb"
CHAIR = ("assets/third_party/tripo/hearth_chair/hearth_chair.fbx", 0.99, 0.0)  # file, scale, how far back
CM = 100.0  # his skeleton is measured in centimetres
SPECK = "char1"


def load():
    """His rig, with every bone's place read into the table the posing works from."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    # Bones left just as the file has them, or they'd go back out turned.
    bpy.ops.import_scene.gltf(filepath=os.path.abspath(HERON), bone_heuristic="BLENDER")
    rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    rig.animation_data_clear()
    for action in list(bpy.data.actions):
        bpy.data.actions.remove(action)
    heads = {b.name: b.head_local / CM for b in rig.data.bones}
    after = {"Hips": "Spine02", "Spine02": "Spine01", "Spine01": "Spine", "Spine": "neck", "neck": "Head", "Head": "head_end"}
    for side in ("Left", "Right"):
        after.update({side + a: side + b for a, b in (("Shoulder", "Arm"), ("Arm", "ForeArm"), ("ForeArm", "Hand"),
                                                      ("UpLeg", "Leg"), ("Leg", "Foot"), ("Foot", "ToeBase"))})
    G.BONES.clear()
    for bone in rig.data.bones:  # parents come first
        if bone.name in ("head_end", "headfront"):
            continue
        tail = heads[after[bone.name]] if bone.name in after \
            else heads[bone.name] + bone.matrix_local.to_quaternion() @ Vector((0, 0.1, 0))
        G.BONES[bone.name] = (bone.parent.name if bone.parent else None, tuple(heads[bone.name]), tuple(tail))
    G.ORDER[:] = list(G.BONES)
    return rig


# He faces -y and his left is +x. Degrees for the body, metres on the rig for the rest (the game
# draws him 1.21 times as big). `at` is his hips; hands are wrists; `lw` `rw` the way a wing points.
# His beak on his chest, and still enough of his face to know him by.
ASLEEP = dict(tip=-14, bend=36, lean=5, twist=0, nod=20, turn=8, loll=15, at=(0.0, 0.055, 0.575),
              la=(0.03, -0.19, 0.62), ra=(-0.05, -0.215, 0.575), lw=(-0.75, -0.25, -0.45), rw=(0.75, -0.3, -0.5))
AWAKE = dict(tip=-7, bend=9, lean=0, twist=0, nod=-6, turn=0, loll=0, at=(0.0, 0.055, 0.585),
             la=(0.375, -0.13, 0.62), ra=(-0.375, -0.13, 0.62), lw=(0.1, -0.9, -0.38), rw=(-0.1, -0.9, -0.38))

MURMUR = dict(ASLEEP, bend=31, nod=0, turn=1, loll=4, twist=3)
SURFACE = [  # seconds, and what has changed since the last
    (0.0, {}),
    (0.35, dict(bend=38, nod=23, loll=17)),
    (1.05, dict(bend=33, nod=4, loll=3)),
    (1.5, dict(bend=30, nod=-3, turn=-1, loll=5, twist=3)),
    (2.2, MURMUR),
]
STIR = [  # SleepingCaptain.hand_out_after() is when the wing is out
    (0.0, {}),
    (0.22, dict(bend=33, nod=4, ra=(-0.08, -0.225, 0.57))),
    (0.75, dict(bend=30, nod=1, turn=2, twist=8, ra=(-0.17, -0.37, 0.77), rw=(0.05, -0.95, -0.1))),
    (1.2, dict(bend=28, nod=-4, turn=0, twist=12, ra=(-0.10, -0.47, 0.86), rw=(0.1, -1.0, 0.12))),
    (2.2, dict(bend=30, nod=0, ra=(-0.10, -0.465, 0.835), rw=(0.1, -1.0, 0.02))),
]
OFFER = dict(MURMUR, **{k: v for _, change in STIR for k, v in change.items()})
WAKE = [
    (0.0, {}),
    (0.35, dict(bend=38, nod=24)),
    (0.75, dict(tip=-12, bend=20, nod=-2, turn=4, loll=2, la=(0.16, -0.22, 0.68), ra=(-0.2, -0.2, 0.64))),  # a start
    (1.25, dict(tip=-10, bend=20, nod=2, turn=-8, loll=-4, la=(0.10, -0.33, 1.02), lw=(-0.55, -0.45, 0.75),
                ra=(-0.36, -0.14, 0.62), rw=AWAKE["rw"])),  # the light is in his eyes
    (2.1, dict(bend=17, nod=6, turn=-14, loll=-3, la=(0.12, -0.34, 1.0))),
    (2.7, dict(tip=-8, bend=16, nod=24, turn=-34, loll=-8, la=(0.24, -0.27, 0.8), lw=(-0.2, -0.8, 0.1))),  # there it is
    (3.5, dict(nod=26, turn=-36, loll=-11, la=(0.36, -0.15, 0.64), lw=AWAKE["lw"])),
    (4.1, dict(tip=-7, bend=8, nod=-12, turn=-4, loll=2)),  # and who has brought it
    (4.6, dict(bend=10, nod=-7, turn=1, loll=5, la=AWAKE["la"], ra=AWAKE["ra"])),
    (5.2, AWAKE),
]


def between(keys, start, t):
    """The pose at t seconds through a list of keys, each limb coming a little after the last."""
    whole, line = dict(start), []
    for at, change in keys:
        whole = dict(whole, **change)
        line.append((at, whole))
    pose = {}
    for name, first in start.items():
        if isinstance(first, tuple):
            pose[name] = C.along([(at, *p[name]) for at, p in line], t)
        else:
            pose[name] = C.along([(at, p[name]) for at, p in line], t)[0]
    return pose


def alive(pose, breath, shiver, t, deep=1.0):
    """The same pose breathing, and shaking with the cold as much as shiver says."""
    rise = math.sin(breath)
    shake = shiver * math.sin(2 * math.pi * 7.5 * t)
    x, y, z = pose["at"]
    out = dict(pose, bend=pose["bend"] - 2.6 * deep * rise, nod=pose["nod"] + 1.8 * deep * math.sin(breath - 0.5),
               loll=pose["loll"] + 1.1 * shake, twist=pose["twist"] + 0.9 * shake,
               at=(x + 0.0015 * shake, y, z + 0.004 * deep * rise))
    for hand in ("la", "ra"):
        hx, hy, hz = pose[hand]
        out[hand] = (hx + 0.003 * shake, hy, hz + 0.006 * deep * rise)
    return out


def swell(t, start, length):
    return math.sin(math.pi * min(max((t - start) / length, 0), 1)) ** 2


def asleep(t):
    # A shudder takes him once in every breath but one, and dies away.
    return alive(ASLEEP, 2 * math.pi * t / 2.5, swell(t, 1.5, 1.3), t)


def surface(t):
    return alive(between(SURFACE, ASLEEP, t), 2 * math.pi * t / 2.2, 0.35 * swell(t, 0.3, 1.0), t, 0.7)


def murmur(t):
    # Not a loop you can see: his head drifts once for every two breaths.
    pose = dict(MURMUR)
    w = 2 * math.pi * t / 4.4
    pose["nod"] += 2.5 * math.sin(w)
    pose["loll"] += 2.0 * (math.cos(w) - 1)
    return alive(pose, 2 * w, 0.4 * swell(t, 2.4, 1.2), t, 0.7)


def stir(t):
    return alive(between(STIR, MURMUR, t), 2 * math.pi * t / 2.2, 0.3 * swell(t, 0.2, 1.8), t, 0.6)


def offer(t):
    # The wing is heavy: it sinks a little, and he brings it up again.
    pose, w = dict(OFFER), 2 * math.pi * t / 4.4
    x, y, z = pose["ra"]
    pose["ra"] = (x, y, z - 0.02 * swell(t, 0.8, 3.0))
    pose["nod"] += 4.0 * swell(t, 1.0, 2.8)
    pose["loll"] += 1.5 * math.sin(w)
    return alive(pose, 2 * w, 0.35 * swell(t, 1.4, 1.6), t, 0.6)


def wake(t):
    # His lids are SleepingCaptain's, timed to this: he shakes the sleep out of his head.
    pose = between(WAKE, ASLEEP, t)
    pose["turn"] += 3.0 * swell(t, 1.5, 0.7) * math.sin(2 * math.pi * 3.2 * t)
    pose["nod"] += 2.0 * swell(t, 4.0, 0.5)
    return alive(pose, 2 * math.pi * t / 2.6, 0.35 * swell(t, 0.5, 0.8), t, 0.8)


def awake(t):
    pose = dict(AWAKE)
    w = 2 * math.pi * t / 6.0
    pose["turn"] += 4 * math.sin(w)
    pose["loll"] += 3.5 * math.sin(w) + 1.5 * math.sin(2 * w)
    return alive(pose, 2 * w, 0, t, 0.7)


CLIPS = {"Sit_Asleep": (asleep, 5.0), "Sit_Surface": (surface, 2.2),
         "Sit_Murmur": (murmur, 4.4), "Sit_Stir": (stir, 2.2), "Sit_Offer": (offer, 4.4), "Sit_Wake": (wake, 5.2), "Sit_Awake": (awake, 6.0)}
ANKLES = {"lt": Vector((0.15, -0.37, 0.118)), "rt": Vector((-0.17, -0.29, 0.122))}
POLES = {"la": Vector((0.8, 0.7, -0.6)), "ra": Vector((-0.8, 0.7, -0.6)), "lt": Vector((0.45, -1, 1)), "rt": Vector((-0.45, -1, 1))}


def seated(pose):
    """One pose said fully: feet flat on the floor, hands where they were put."""
    hips = Vector(pose["at"]) - Vector(G.BONES["Hips"][1])
    body = {k: pose[k] for k in ("tip", "bend", "lean", "twist", "nod", "turn", "loll")}
    goals = {"la": Vector(pose["la"]), "ra": Vector(pose["ra"]), **ANKLES}
    whole = C.reach(dict(body, hips=tuple(hips)), goals, POLES)
    way, _ = G.solve(whole)
    for hand, aim in (("lh", "lw"), ("rh", "rw")):
        whole[hand] = tuple(way["Spine"].inverted() @ Vector(pose[aim]).normalized())
    for foot, x in (("lo", 0.12), ("ro", -0.16)):
        whole[foot] = tuple(way["Hips"].inverted() @ Vector((x, -0.91, -0.4)).normalized())
    whole["hips"] = tuple(hips * CM)
    return whole


def bare(rig):
    """Takes his body off, and leaves a speck of skin: without one the bones would not
    come through as a skeleton."""
    for thing in [o for o in bpy.data.objects if o != rig]:
        bpy.data.objects.remove(thing)
    for block in (bpy.data.meshes, bpy.data.materials, bpy.data.images):
        for each in list(block):
            block.remove(each)
    mesh = bpy.data.meshes.new(SPECK)
    mesh.from_pydata([(0, 0, 80), (1, 0, 80), (0, 1, 80)], [], [(0, 1, 2)])
    skin = bpy.data.objects.new(SPECK, mesh)
    bpy.context.collection.objects.link(skin)
    skin.parent = rig
    for name in G.BONES:
        skin.vertex_groups.new(name=name)
    skin.vertex_groups["Hips"].add([0, 1, 2], 1.0, "REPLACE")
    skin.modifiers.new("Armature", "ARMATURE").object = rig


def look(name, length, folder):
    """Him in his chair, in his own body, from two sides at six moments."""
    path, scale, back = CHAIR
    if os.path.exists(path):
        before = set(bpy.data.objects)
        bpy.ops.import_scene.fbx(filepath=os.path.abspath(path))
        for thing in set(bpy.data.objects) - before:
            if thing.parent is None:
                thing.matrix_world = Matrix.Translation((0, back, 0)) \
                    @ Matrix.Rotation(-math.pi / 2, 4, "Z") @ Matrix.Scale(scale, 4) @ thing.matrix_world
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.color_type = "TEXTURE"
    scene.display.shading.show_cavity = True
    scene.render.resolution_x = scene.render.resolution_y = 420
    lens = bpy.data.cameras.new("Eye")
    lens.type, lens.ortho_scale = "ORTHO", 1.75
    eye = bpy.data.objects.new("Eye", lens)
    scene.collection.objects.link(eye)
    scene.camera = eye
    for view, way in enumerate((Vector((0.45, -1, 0.3)), Vector((-1, -0.12, 0.1)))):
        eye.location = Vector((0, -0.1, 0.72)) + way.normalized() * 8
        eye.rotation_euler = (-way).to_track_quat("-Z", "Y").to_euler()
        for i in range(6):
            scene.frame_set(round(length * i / 5))
            scene.render.filepath = os.path.join(folder, "%s_%d_%d.png" % (name, view, i))
            bpy.ops.render.render(write_still=True)


def make(name, out, pictures):
    pose_at, seconds = CLIPS[name]
    length = round(seconds * G.FPS)
    rig = load()
    rig.animation_data_create()
    rig.animation_data.action = bpy.data.actions.new(name)
    for frame in range(length + 1):
        G.key(rig, frame, seated(pose_at(frame / G.FPS)))
    scene = bpy.context.scene
    scene.frame_start, scene.frame_end = 0, length
    if pictures:
        look(name, length, pictures)
    bare(rig)
    for bone in rig.pose.bones:
        if "last" in bone:
            del bone["last"]
    scene.render.fps = G.FPS  # last, as every import sets its own
    path = os.path.join(out, "heron_%s.glb" % name.lower())
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_animations=True, export_frame_range=True,
                              export_force_sampling=True, export_animation_mode="ACTIONS", export_yup=True)
    print("CLIP", name, length, "frames", path)


if __name__ == "__main__":
    words = sys.argv[sys.argv.index("--") + 1:]
    shown = None
    if "--look" in words:
        k = words.index("--look")
        shown = os.path.abspath(words[k + 1])
        del words[k:k + 2]
    folder = os.path.abspath(words[0])
    for each in words[1:] or CLIPS:
        make(each, folder, shown)
