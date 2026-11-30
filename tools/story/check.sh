#!/usr/bin/env bash
# The story's "Check For Problems": lists every flag, cutscene, mark, shot,
# clip and animation track that doesn't lead anywhere. Run it from the project
# folder: tools/story/check.sh
GODOT="${GODOT:-C:/Godot/godot_console.exe}"
"$GODOT" --headless --path . --script res://tools/story/check_problems.gd
