"""Builds the twins' reef clips (tools/anim/reef_clips.py), imports them and lists them in a trial cast (#1143).

    py tools/anim/reef_build.py [--who=twin_boy] [CLIP ...]

They go in assets/placeholder/anims/reef/ (our own, bones only, so they are committed) and the approved cast file is
left alone: the reef teaches them to the twins itself (ReefMoves). What they are made from, and a copy of the cast
file with them in it for the checker, stay in assets/third_party/characters/TWIN/clips/reef/:
`py tools/anim/motion.py check assets/third_party/characters/twin_boy/clips/reef/parts.tres Reef_Crawl`.
"""
import glob
import os
import re
import subprocess
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "character"))
import clip as K  # noqa: E402

BLENDER = os.environ.get("BLENDER", "C:/Program Files/Blender Foundation/Blender 4.4/blender.exe")
GODOT = os.environ.get("GODOT", "C:/Godot/godot_console.exe")
STORE = "assets/third_party/characters/%s"
MADE = {"twin_boy": "assets/placeholder/anims/reef/boy", "twin_girl": "assets/placeholder/anims/reef/girl"}


def run(words, want=None):
    done = subprocess.run(words, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=900)
    said = done.stdout + done.stderr
    for line in said.splitlines():
        if re.search(want or r"^CLIP|^SAMPLED|Error|ERROR: ", line) and "MIDEDL" not in line and "Fell" not in line:
            print("  " + line[:200])
    return done.returncode


def bring_in(who, folder, names):
    """Imports each clip with the bone map the pipeline gave this twin's other clips."""
    like = None
    for path in sorted(glob.glob(STORE % who + "/clips/candidates/*/clip.glb.import"), reverse=True):
        text = open(path, encoding="utf-8").read()
        if "LeftLittleDistal" in text.split("bone_map/LeftLittleDistal", 1)[-1][:40]:
            like = text
            break
    params = like[like.index("[params]"):].replace("remove_immutable_tracks=true", "remove_immutable_tracks=false")
    for name in names:
        path = "%s/%s.glb.import" % (folder, name)
        uid = ""
        if os.path.isfile(path):
            found = re.search(r'uid="[^"]+"\n', open(path, encoding="utf-8").read())
            uid = found.group(0) if found else ""
        with open(path, "w", encoding="utf-8", newline="\n") as handle:
            handle.write('[remap]\n\nimporter="scene"\nimporter_version=1\ntype="PackedScene"\n%s\n[deps]\n\nsource_file="res://%s/%s.glb"\n\n%s'
                         % (uid, folder, name, params))


def list_them(who, folder):
    text = open("data/characters/cast/%s.tres" % who, encoding="utf-8").read()
    text = re.sub(r'(\[gd_resource [^\]]*?) uid="[^"]+"', r"\1", text, count=1)
    for path in sorted(glob.glob(folder + "/Cal.glb") + glob.glob(MADE[who] + "/*.glb")):
        path = path.replace("\\", "/")
        name = os.path.splitext(os.path.basename(path))[0]
        text = K.with_clip(text, name, "res://" + path, None)
    with open(folder + "/parts.tres", "w", encoding="utf-8", newline="\n") as handle:
        handle.write(text)


def main():
    words = sys.argv[1:]
    who = [w[6:] for w in words if w.startswith("--who=")] or ["twin_boy", "twin_girl"]
    wanted = [w for w in words if not w.startswith("--")]
    for twin in who:
        folder = STORE % twin + "/clips/reef"
        model = STORE % twin + "/approved/model.glb"
        os.makedirs(folder, exist_ok=True)
        poses = folder + "/poses.json"
        if not os.path.isfile(poses):
            print(twin, "calibrating")
            run([BLENDER, "-b", "--factory-startup", "--python", "tools/anim/opening_clips.py", "--", model, poses, folder, "Cal"])
            bring_in(twin, folder, ["Cal"])
            list_them(twin, folder)
            run([GODOT, "--headless", "--path", ".", "--import"], r"^SCRIPT ERROR")
            run([GODOT, "--headless", "--path", ".", "res://tools/anim/sample_poses.tscn", "--", "res://%s/parts.tres" % folder, poses, "Cal"])
        print(twin, "making")
        run([BLENDER, "-b", "--factory-startup", "--python", "tools/anim/reef_clips.py", "--", model, poses, MADE[twin], twin] + wanted)
        made = wanted or [os.path.splitext(os.path.basename(p))[0] for p in glob.glob(MADE[twin] + "/Reef_*.glb")]
        bring_in(twin, MADE[twin], made)
        list_them(twin, folder)
    run([GODOT, "--headless", "--path", ".", "--import"], r"^SCRIPT ERROR")


if __name__ == "__main__":
    main()
