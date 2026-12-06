#!/usr/bin/env bash
# build2.sh NAME REF MESHY VRM SHOTDIR [head_on_body options]
set -euo pipefail
name="$1"; ref="$2"; meshy="$3"; vrm="$4"; shots="$5"; shift 5
O=assets/third_party/vroid/$name; S=$SCRATCH
rm -rf $O && "/c/Program Files/Blender Foundation/Blender 4.4/blender.exe" -b -P tools/vroid/head_on_body.py -- "$meshy" "$vrm" $O "$@" 2>&1 | grep -E "^wrote|Error|Traceback|line " | cut -c1-400
C:/Godot/godot_console.exe --headless --path . --import 2>&1 | grep -i "error" | head -5 || true
python tools/meshy/retarget_import.py meshy_graft $O/model.glb
C:/Godot/godot_console.exe --headless --path . --import 2>&1 | grep -i "error" | head -5 || true
tools/vroid/compare.sh "$S/$shots" $ref $name 2>&1 | grep COMPARE; python "$S/sheet4.py" "$S/$shots" $name "$S/$shots/sheet3.png" $ref
