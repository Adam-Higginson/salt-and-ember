#!/usr/bin/env bash
# Dresses a whole VRoid character in separately made garments and brings it into the game.
#   tools/vroid/dress.sh VROID.vrm NAME SLOT=PIECE.glb [SLOT=PIECE.glb ...]
# SLOT is one of tools/meshy/fit_layer.py's (top, shirt, legs, feet, coat, boots);
# PIECE is the garment as Meshy made it. ARMS=<degrees> lowers the arms that far (40).
# Writes assets/third_party/vroid/NAME/ and imports it with the bone map.
set -euo pipefail
vroid="$1"; name="$2"; shift 2
out="assets/third_party/vroid/$name"
blender="${BLENDER:-/c/Program Files/Blender Foundation/Blender 4.4/blender.exe}"
godot="${GODOT:-C:/Godot/godot_console.exe}"
show="^bare|^wore|fitted|dropped|relaxed|Error|Traceback|line "
rm -rf "$out"
"$blender" -b -P tools/vroid/dress.py -- bare "$vroid" "$out" --arms "${ARMS:-40}" 2>&1 | grep -E "$show" | cut -c1-400
[ -f "$out/work/bare.glb" ] || { echo "no bare body"; exit 1; }
fitted=()
for pair in "$@"; do
	slot="${pair%%=*}"; piece="${pair#*=}"
	"$blender" -b -P tools/meshy/fit_layer.py -- "$out/work/bare.glb" "$piece" "$out/work/$slot.glb" "$slot" \
		--body-height "$(cat "$out/work/fit_height.txt")" 2>&1 \
		| grep -E "$show" | cut -c1-400 || true
	[ -f "$out/work/$slot.glb" ] || { echo "no fitted $slot"; exit 1; }
	fitted+=("$out/work/$slot.glb")
done
"$blender" -b -P tools/vroid/dress.py -- wear "$out" "${fitted[@]}" 2>&1 | grep -E "$show" | cut -c1-400
[ -f "$out/model.glb" ] || { echo "no model"; exit 1; }
"$godot" --headless --path . --import 2>&1 | grep -i "error" | head -5 || true
python tools/meshy/retarget_import.py vroid "$out/model.glb"
"$godot" --headless --path . --import 2>&1 | grep -i "error" | head -5 || true
