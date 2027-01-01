"""Clem braces and peers into the stranded lamp, then flinches when it comes free.

Blender -b --factory-startup --python tools/anim/lamp_witness.py -- boy girl
Input reports/lift/witness_{boy,girl}/poses.json (sample_poses.tscn Cal:0).
Both hands bear on the little stone shelf through frame 342. One heel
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
    # Duplicate the last mark to preserve the original tangent at the cut.
    def extend(channel, *points):
        line = motion[channel]
        line.extend(keys((211, line[-1][1]), *points))

    extend("x", (235,-.012),(265,-.018),(302,.002),(323,.012),(343,.045),(362,.111),(385,.067),(409,.018),(432,-.008),(450,-.014))
    extend("y", (248,.349),(271,.346),(296,.35),(318,.362),(333,.35),(353,.436),(378,.609),(400,.765),(415,.754),(439,.771),(450,.763))
    extend("z", (239,.119),(265,.129),(288,.122),(317,.108),(334,.121),(353,.065),(381,-.029),(411,-.037),(433,-.028),(450,-.041))
    extend("bend", (238,56),(267,58),(301,55),(326,52),(337,58),(359,46),(380,27),(404,2),(418,7),(450,4))
    motion["tip"] = keys((336,31),(363,22),(393,5),(413,8),(450,4))
    extend("twist", (232,-1),(255,4),(283,2),(307,5),(330,-3),(355,7),(381,-3),(407,1),(441,14),(450,12))
    extend("lean", (238,-5),(273,-6),(301,-3),(333,1),(359,7),(383,2),(414,-2),(450,-1))
    extend("nod", (236,13),(260,6),(278,8),(299,0),(311,4),(327,9),(342,24),(365,15),(385,20),(408,25),(426,19),(445,6),(450,7))
    extend("look", (245,-1),(265,3),(279,1),(295,11),(309,8),(329,6),(343,11),(360,-1),(390,5),(413,1),(425,13),(441,30),(450,25))
    extend("tilt", (238,1),(259,-6),(288,-4),(299,1),(326,3),(358,-4),(387,2),(408,3),(441,-3),(450,0))
    extend("swell", (236,1.1),(278,-.3),(307,.8),(340,-1),(356,2),(393,0),(417,2),(450,.6))
    motion.update(out_L=keys((340,0),(370,1),(396,-9),(450,-13)),
                  out_R=keys((340,0),(372,4),(414,-11),(450,-9)),
                  swing_L=keys((349,0),(380,13),(401,-11),(424,3),(450,10)),
                  swing_R=keys((347,0),(371,18),(398,6),(419,-8),(450,-12)),
                  elbow_L=keys((344,0),(377,18),(411,7),(450,4)),
                  elbow_R=keys((344,0),(367,19),(413,8),(450,10)))
    # Step the trailing boot under the rising centre of mass while pushing off.
    def step(start, end, a, b, lift):
        def at(t):
            u = film.ease((t * 30 - start) / (end - start))
            p = film.Vector(a[:3]).lerp(film.Vector(b[:3]), u)
            p.y += lift * 4 * u * (1 - u)
            return p, a[3] * (1 - u) + b[3] * u, a[4] * (1 - u) + b[4] * u
        return at
    return {
        "length": 15, "from": [("Cal", None, 1.0)], "say": motion,
        "LeftHand": dict(held=keys((345,1),(371,0)), wrist=(.157, keys((344,.266 if girl else .262),(363,.46)), .381),
                         palm=(0, -1, 0), fingers=(.14, -.052, 1), elbow=(1, .18, -.75), grip=.01),
        "RightHand": dict(held=keys((342,1),(366,0)), wrist=(-.164, keys((342,.266 if girl else .257),(359,.41)), .389),
                         palm=(0, -1, 0), fingers=(-.16, -.045, 1), elbow=(-1, .1, -.7), grip=.013),
        "LeftFoot": step(385,410,(.241,.121,.045,108,0),(.165,.121,.042,26,0),.045),
        "RightFoot": step(345,371,(-.133,.168,-.29,-10,72),(-.105,.121,-.113,-12,0),.067),
    }


def save_study(name, spec, scene, length, folder):
    # Save the dressed rig privately before make() strips it to bones alone.
    local = Path("reports/lift", name, "blender").resolve()
    local.mkdir(parents=True, exist_ok=True)
    (local / ".gdignore").touch()
    for frame, beat in [(84, "Lean in"), (101, "Flinch"), (158, "Look up"), (265, "Inspect"), (342, "Push off"), (440, "Home")]:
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
