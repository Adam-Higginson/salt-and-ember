"""Makes one twin's bench clips with the hands on their own trousers, from start to finish (#1068).

    py tools/anim/lap_build.py twin_boy OUT_FOLDER

Dumps the twin's skin as the game plays their clips now, solves where the hands go, writes the
clips in Blender, brings them into a folder of their own under reports/ to see how the game takes
them, takes out what was lost on the way and writes them again. The finished X_Lap.glb files are
in OUT_FOLDER/glb. It changes no art and no cast file: add and approve them with
tools/character/clip.py (--kind as printed at the end). About fifteen minutes.
"""

import os
import shutil
import subprocess
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "character"))
import clip as C_  # noqa: E402

C = C_.C
BLENDER = os.environ.get("BLENDER", "C:/Program Files/Blender Foundation/Blender 4.4/blender.exe")
# Each clip, and the skeleton its file is on.
CLIPS = {"Bench_Sit_Thigh": "ual", "Bench_Breath_Thigh": "meshy_fingers",
         "Arrive_Sit_Thigh": "meshy_fingers", "Bench_Nudge_Thigh": "ual", "Bench_Nudged_Thigh": "ual",
         "Bench_Rest_Left_Thigh": "ual", "Bench_Rest_Right_Thigh": "ual", "Sitting_Exit": "meshy_fingers"}


def lap_name(clip):
    return (clip[:-len("_Thigh")] if clip.endswith("_Thigh") else clip) + "_Lap"


def run(*command):
    subprocess.run(list(command), check=True, cwd=C.ROOT)


def dump(cast, folder, clips):
    run(C.GODOT, "--headless", "--path", ".", "res://tools/anim/skin_dump.tscn", "--", cast, folder,
        ",".join(clips))


def fit(name, solved, out):
    run(BLENDER, "-b", "--factory-startup", "--python", "tools/anim/lap_fit.py", "--",
        C.at("%s/%s/clips/approved" % (C.STORE, name)), solved, out)


def try_out(name, glbs, folder):
    """The written clips as the game takes them in: a cast file that lists them, and their dump."""
    trial = "reports/lap_%d" % os.getpid()
    # The game treats a clip from a clips/approved folder as a finished one, thumbs and all.
    held = trial + "/clips/approved"
    os.makedirs(C.at(held))
    try:
        for clip in CLIPS:
            shutil.copyfile(os.path.join(glbs, lap_name(clip) + ".glb"),
                            C.at("%s/%s.glb" % (held, lap_name(clip))))
        run(C.GODOT, "--headless", "--path", ".", "--import")
        for clip, kind in CLIPS.items():
            run(sys.executable, "tools/meshy/retarget_import.py", kind, "--moves-only",
                "%s/%s.glb" % (held, lap_name(clip)))
        run(C.GODOT, "--headless", "--path", ".", "--import")
        text = C_.read_text(C.at("%s/%s.tres" % (C.CAST, name)))
        for clip in CLIPS:
            text = C_.with_clip(text, lap_name(clip), C_.res("%s/%s.glb" % (held, lap_name(clip))), None)
        C_.write_text(C.at(trial + "/cast.tres"), text)
        dump("res://%s/cast.tres" % trial, folder, [lap_name(clip) for clip in CLIPS])
    finally:
        shutil.rmtree(C.at(trial), ignore_errors=True)


def main():
    name, out = sys.argv[1], os.path.abspath(sys.argv[2])
    solved, glbs = os.path.join(out, "solved.npz"), os.path.join(out, "glb")
    os.makedirs(glbs, exist_ok=True)
    dump("res://%s/%s.tres" % (C.CAST, name), os.path.join(out, "dump"), CLIPS)
    run(sys.executable, "-u", "tools/anim/lap_solve.py", os.path.join(out, "dump"), solved)
    fit(name, solved, glbs)
    try_out(name, glbs, os.path.join(out, "trial"))
    run(sys.executable, "-u", "tools/anim/lap_solve.py", "--correct", os.path.join(out, "trial"), solved)
    fit(name, solved, glbs)
    print("Now, for each: py tools/character/clip.py add %s CLIP %s/CLIP.glb --kind=KIND" % (name, glbs))
    for clip, kind in CLIPS.items():
        print("  %-24s %s" % (lap_name(clip), kind))


if __name__ == "__main__":
    main()
