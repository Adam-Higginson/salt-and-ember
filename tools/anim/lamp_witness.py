"""Clem braces and peers into the stranded lamp, then flinches when it comes free.

Blender -b --factory-startup --python tools/anim/lamp_witness.py -- boy girl
Input reports/lift/witness_{boy,girl}/poses.json (sample_poses.tscn Cal:0).
Both hands bear on the little stone shelf for the entire take. One heel
grounds the squat while the far shin folds underneath. The shoulders pull
away from the splash a few frames before the chin follows the brass.
"""
import json
import bpy
from pathlib import Path
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import opening_clips as film


def reaction(body):
    def keys(*pairs):
        return [(f / 30, v) for f, v in pairs]
    # Fingertip skin and sole thickness vary between the two approved meshes.
    girl = body.is_girl
    motion = dict(
        x=keys((0, .006), (27, -.001), (59, .011), (81, -.009), (97, .015), (119, .002), (149, -.007), (181, -.003), (210, .004)),
        y=keys((0, .358), (36, .351), (62, .359), (83, .346), (99, .365), (118, .355), (152, .362), (187, .354), (210, .359)),
        z=keys((0, .093), (30, .107), (51, .100), (84, .123), (97, .091), (118, .103), (141, .095), (173, .115), (210, .109)),
        bend=keys((0, 51), (28, 54), (54, 52), (87, 58), (101, 48), (122, 51), (151, 50), (180, 54), (210, 52)),
        tip=31,
        twist=keys((0, -2), (33, -5), (58, -1), (91, -4), (104, 1), (141, -3), (177, -5), (210, -4)),
        lean=keys((0, -3), (49, -1), (85, -5), (101, 1), (144, -2), (177, -4), (210, -2)),
        nod=keys((0, 31), (19, 36), (46, 33), (69, 35), (88, 40), (101, 22), (112, 27), (127, 23), (158, 12), (175, 16), (189, 15), (208, 18)),
        look=keys((0, -7), (24, -3), (46, -5), (71, -3), (89, -1), (103, -6), (131, -1), (165, -5), (182, -3), (203, -6), (210, -5)),
        tilt=keys((0, 3), (38, 6), (67, 3), (94, 7), (106, -3), (131, 1), (160, -2), (188, 4), (210, 3)),
        swell=keys((0, 0), (33, 1.5), (70, -.5), (94, .1), (102, 1.8), (130, 0), (165, 1.2), (210, -.3)),
    )
    return {
        "length": 7, "from": [("Cal", None, 1.0)], "say": motion,
        "LeftHand": dict(held=1, wrist=(.157, .266 if girl else .262, .381),
                         palm=(0, -1, 0), fingers=(.14, -.052, 1), elbow=(1, .18, -.75), grip=.01),
        "RightHand": dict(held=1, wrist=(-.164, .266 if girl else .257, .389),
                         palm=(0, -1, 0), fingers=(-.16, -.045, 1), elbow=(-1, .1, -.7), grip=.013),
        "LeftFoot": [(0, .241, .121, .045, 108, 0)],
        "RightFoot": [(0, -.133, .168, -.29, -10, 72)],
    }


def save_study(name, spec, scene, length, folder):
    # Save the dressed rig privately before make() strips it to bones alone.
    local = Path("reports/lift", name, "blender").resolve()
    local.mkdir(parents=True, exist_ok=True)
    (local / ".gdignore").touch()
    for frame, beat in [(84, "Lean in"), (101, "Flinch"), (158, "Look up")]:
        scene.timeline_markers.new(beat, frame=frame)
    scene.frame_set(84)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(local / "Witness.blend"), compress=True)


def main():
    film.draw = save_study
    for sex in sys.argv[sys.argv.index("--") + 1:]:
        source = f"reports/lift/witness_{sex}"
        folder = "assets/placeholder/anims/lift"
        os.makedirs(folder, exist_ok=True)
        model = os.path.abspath(f"assets/third_party/characters/twin_{sex}/approved/model.glb")
        name = "witness_" + sex
        with open(source + "/poses.json", encoding="utf8") as f:
            body = film.Body(json.load(f))
        body.is_girl = sex == "girl"
        film.CLIPS[name] = reaction
        film.make(name, body, model, os.path.abspath(folder), True)


if __name__ == "__main__":
    main()
