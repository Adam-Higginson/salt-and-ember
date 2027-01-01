"""Bake the return shots on both approved armatures without changing the cast."""
import json
import re
import shutil
import struct
from pathlib import Path
import sys

import reef_build as b

DEST = "assets/placeholder/anims/lift"
BASE = Path("reports/lift")
ACTORS = ("boy", "girl")


def run(*args):
    if b.run(list(map(str, args)), "^CLIP|^SAMPLED|SCRIPT ERROR|ERROR: "):
        raise RuntimeError(args)


def sample(actor, final=False):
    folder = BASE / ("departure_" + actor)
    folder.mkdir(parents=True, exist_ok=True)
    who = "twin_" + actor
    parts = Path(f"data/characters/cast/{who}.tres").read_text(encoding="utf8")
    parts = re.sub(r'(\[gd_resource [^\]]*?) uid="[^"]+"', r"\1", parts, count=1)
    clips = {"Carry": "carry", "Return": "return"} if final else {"Lift": "twin", "Witness": "witness"}
    for name, stem in clips.items():
        parts = b.K.with_clip(parts, name, f"res://{DEST}/{stem}_{actor}.glb", None)
    (folder/"parts.tres").write_text(parts, encoding="utf8")
    run(b.GODOT, "--headless", "--path", ".", "res://tools/anim/sample_poses.tscn", "--",
        f"res://{folder.as_posix()}/parts.tres", folder/("result.json" if final else "input.json"),
        *clips, *([] if final else ["Walk"]))


def build(actor):
    who = "twin_" + actor
    folder = BASE / ("departure_" + actor)
    run(b.BLENDER, "-b", "--factory-startup", "--python-exit-code", 1, "-P",
        "tools/anim/lantern_depart.py", "--", actor)
    for stem in ("carry", "return"):
        name = stem+"_"+actor
        clip = folder/(name+".glb")
        blob = clip.read_bytes()
        data = json.loads(blob[20:20+struct.unpack_from("<I", blob, 12)[0]])
        assert data.get("animations") and not data.get("meshes") and not data.get("images")
        shutil.copyfile(clip, Path(DEST)/clip.name)
        b.bring_in(who, DEST, [name])


if __name__ == "__main__":
    for step in sys.argv[1:]:
        if step == "import":
            run(b.GODOT, "--headless", "--path", ".", "--import")
            continue
        for actor in ACTORS:
            if step == "build":
                build(actor)
            else:
                sample(actor, step == "check")
