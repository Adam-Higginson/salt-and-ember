#!/usr/bin/env bash
# Fits the clothes to both kids, then tucks them (#278): the linen shirt
# made for them, and the boy's old clothes (the blue shirt, trousers, boots,
# sea coat and sea boots). fit_layer.py drops each piece's lining as it fits
# it. Then import the art again (godot_console.exe --headless --path . --import).
#
#     tools/meshy/fit_kids.sh [kid_boy] [kid_girl]
set -e
cd "$(dirname "$0")/../.."
BLENDER="C:/Program Files/Blender Foundation/Blender 4.4/blender.exe"
M=assets/third_party/meshy
kids=("$@")
if [ ${#kids[@]} -eq 0 ]; then
	kids=(kid_boy kid_girl)
fi
for kid in "${kids[@]}"; do
	body=$M/$kid/rig/rigged_character.glb
	out=$M/$kid/layers
	mkdir -p "$out"
	fit() { "$BLENDER" -b -P tools/meshy/fit_layer.py -- "$body" "$1" "$out/$2.glb" "$3" 2>&1 | grep -E "fitted|dropped|Error|error" || true; }
	fit $M/kid_shirt/model/model.glb linen_shirt shirt
	fit $M/boy/outfit_start/top/model/model.glb start_top top
	fit $M/boy/outfit_start/legs/model/model.glb start_legs legs
	fit $M/boy/outfit_start/feet/model/model.glb start_feet feet
	fit $M/boy/outfit_sea/coat/model/model.glb sea_coat coat
	fit $M/sea_boots/model/model.glb sea_feet boots
	tuck() { "$BLENDER" -b -P tools/meshy/tuck_layer.py -- "$out/$1.glb" "$out/$2.glb" "$out/$3.glb" "$4" 2>&1 | grep -E "tucked|moved|Error|error" || true; }
	# Everyday: the shirt into the trousers, the trousers into the boots.
	tuck linen_shirt start_legs linen_shirt waist
	tuck start_top start_legs start_top waist
	cp "$out/start_legs.glb" "$out/sea_legs.glb"
	tuck start_legs start_feet start_legs legs
	# At sea: the same trousers, into the sea boots instead.
	tuck sea_legs sea_feet sea_legs legs
done
echo done
