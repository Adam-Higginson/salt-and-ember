#!/usr/bin/env bash
# build.sh VRM SHOTDIR [head_on_body options]
set -euo pipefail
vrm="$1"; shots="$2"; shift 2
O=assets/third_party/vroid/boy_tucked; S=$SCRATCH
rm -rf $O && "/c/Program Files/Blender Foundation/Blender 4.4/blender.exe" -b -P tools/vroid/head_on_body.py -- assets/third_party/meshy/kid_boy_everyday/rig/rigged_character_fingers.glb "$vrm" $O "$@" 2>&1 | grep -E "^wrote|Error|Traceback|line " | cut -c120-500
C:/Godot/godot_console.exe --headless --path . --import 2>&1 | grep -i "error" | head -5 || true
python tools/meshy/retarget_import.py meshy_graft $O/model.glb
C:/Godot/godot_console.exe --headless --path . --import 2>&1 | grep -i "error" | head -5 || true
tools/vroid/compare.sh "$S/$shots" kid_boy boy_tucked 2>&1 | grep COMPARE; python "$S/sheet3.py" "$S/$shots" boy_tucked "$S/$shots/sheet3.png"
