"""Sets a face folder's Godot import settings (#409).

    python tools/anim/face/set_imports.py ASSET_DIR

Run it after Godot has imported the folder once (so the .import files are
there) and after tools/meshy/retarget_import.py has set the model's bone map,
then import again (godot_console.exe --headless --path . --import).

- model.glb: no automatic LODs. A LOD merges vertices, and merging a face
  vertex with one off the face smears the plate's UVs across the join.
- plate.png, eyes.png, iris.png: mipmaps on (they are seen small at a
  distance), kept lossless and never switched to a compressed format by
  Godot's "used in 3D" detection (the eyes' and irises' alpha are masks).
"""
import os
import re
import sys

folder = sys.argv[1]


def change(name, settings):
    path = os.path.join(folder, name + ".import")
    text = open(path).read()
    for key, value in settings.items():
        text, count = re.subn(r"(?m)^%s=.*$" % re.escape(key), "%s=%s" % (key, value), text)
        if count != 1:
            raise SystemExit("%s: no setting %s" % (path, key))
    open(path, "w", newline="\n").write(text)
    print("set", path)


change("model.glb", {"meshes/generate_lods": "false"})
for picture in ("plate.png", "eyes.png", "iris.png"):
    change(picture, {"mipmaps/generate": "true", "compress/mode": "0", "detect_3d/compress_to": "0"})
