"""The settings a hidden editor needs (#1181), chiefly vsync and the speakers off in its games:
tools/quiet/godot.py says why.

    py tools/godot_ai/run_options.py hide|restore PROJECT_FOLDER

Godot passes none of an editor's own options on to the games it plays, and turning them off once
a game is up comes too late. So they go in the editor's "Customize Run Instances", which it keeps in the
folder's .godot (never committed). Two more settings there change with them:

- Games play in a window of their own. One inside the editor's window holds the editor up as it loads.
- The upscaling add-on's offer to fetch NVIDIA's files is marked as made. Nobody can see to answer it,
  and the editor won't close under it.

`restore` puts back what was there. Run either with the editor closed.
"""
import os
import re
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "quiet"))
import godot as quiet  # noqa: E402

SECTIONS = re.compile(r"^\[(?:debug_options|game_view|latency_upscaling)\]\n.*?(?=^\[\w+\]\n|\Z)", re.M | re.S)
OURS = """[debug_options]

multiple_instances_enabled=true
run_instance_count=1
run_instances_config=[{
"arguments": "%s",
"features": "",
"override_args": false,
"override_features": false
}]

[game_view]

embed_on_play=false

[latency_upscaling]

runtime_offered=true

""" % " ".join([quiet.NO_VSYNC] + quiet.REST + quiet.SILENT)


def _read(path):
    if not os.path.exists(path):
        return ""
    with open(path, encoding="utf-8") as kept:
        return kept.read()


def _write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as out:
        out.write(text)


def _paths(project):
    godot = os.path.join(project, ".godot")
    return os.path.join(godot, "editor", "project_metadata.cfg"), os.path.join(godot, "quiet_editor_runs.cfg")


def hide(project):
    options, aside = _paths(project)
    text = _read(options)
    if not os.path.exists(aside):
        # Not when it is already ours: an editor that was cut short never put it back.
        _write(aside, "".join(found.group(0).rstrip("\n") + "\n\n" for found in SECTIONS.finditer(text)))
    _write(options, OURS + SECTIONS.sub("", text).lstrip("\n"))


def restore(project):
    options, aside = _paths(project)
    if not os.path.exists(aside):
        return
    _write(options, _read(aside) + SECTIONS.sub("", _read(options)).lstrip("\n"))
    os.remove(aside)


if __name__ == "__main__":
    if len(sys.argv) != 3 or sys.argv[1] not in ("hide", "restore"):
        sys.exit(__doc__)
    {"hide": hide, "restore": restore}[sys.argv[1]](sys.argv[2])
