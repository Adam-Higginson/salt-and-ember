#!/usr/bin/env bash
# Builds a graft (a VRoid face on a Meshy character) and brings it into the game.
#   tools/vroid/graft.sh MESHY.glb VROID.vrm NAME [graft_head.py options]
# Writes assets/third_party/vroid/NAME/ and imports it with the bone map.
set -euo pipefail
meshy="$1"; vroid="$2"; name="$3"; shift 3
out="assets/third_party/vroid/$name"
blender="${BLENDER:-/c/Program Files/Blender Foundation/Blender 4.4/blender.exe}"
godot="${GODOT:-C:/Godot/godot_console.exe}"
rm -rf "$out"
"$blender" -b -P tools/vroid/graft_head.py -- "$meshy" "$vroid" "$out" "$@" 2>&1 | grep -E "^wrote|^cut|Error|Traceback|line " | cut -c1-400
"$godot" --headless --path . --import 2>&1 | grep -i "error" | head -5 || true
python tools/meshy/retarget_import.py meshy_graft "$out/model.glb"
"$godot" --headless --path . --import 2>&1 | grep -i "error" | head -5 || true
