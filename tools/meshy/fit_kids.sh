#!/usr/bin/env bash
# Fits the boy's clothes to both kids, then tucks them (#278).
set -e
cd "$(dirname "$0")/../.."
BLENDER="C:/Program Files/Blender Foundation/Blender 4.4/blender.exe"
M=assets/third_party/meshy
for kid in kid_boy kid_girl; do
	body=$M/$kid/rig/rigged_character.glb
	out=$M/$kid/layers
	mkdir -p "$out"
	fit() { "$BLENDER" -b -P tools/meshy/fit_layer.py -- "$body" "$1" "$out/$2.glb" "$3" 2>&1 | grep -E "fitted|Error|error" || true; }
	fit $M/boy/outfit_start/top/model/model.glb start_top top
	fit $M/boy/outfit_start/legs/model/model.glb start_legs legs
	fit $M/boy/outfit_start/feet/model/model.glb start_feet feet
	fit $M/boy/outfit_sea/coat/model/model.glb sea_coat coat
	fit $M/sea_boots/model/model.glb sea_feet boots
	tuck() { "$BLENDER" -b -P tools/meshy/tuck_layer.py -- "$out/$1.glb" "$out/$2.glb" "$out/$3.glb" "$4" 2>&1 | grep -E "tucked|moved|Error|error" || true; }
	# Everyday: the shirt into the trousers, the trousers into the boots.
	tuck start_top start_legs start_top waist
	cp "$out/start_legs.glb" "$out/sea_legs.glb"
	tuck start_legs start_feet start_legs legs
	# At sea: the same trousers, into the sea boots instead.
	tuck sea_legs sea_feet sea_legs legs
done
echo done
