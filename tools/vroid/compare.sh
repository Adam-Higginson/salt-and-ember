#!/usr/bin/env bash
# Photographs characters side by side in the game and lays out the sheets.
#   tools/vroid/compare.sh OUT_DIR NAME [NAME ...]
# NAME is a character under data/characters/ (kid_boy) or data/characters/vroid/.
# The first is the reference. OUT_DIR must be outside the repo (pictures of art).
# REFERENCE=<picture> puts a concept picture first on the main sheet.
set -euo pipefail
out="$1"; shift
godot="${GODOT:-C:/Godot/godot_console.exe}"
parts=""
for name in "$@"; do
	path="res://data/characters/$name.tres"
	[ -f "data/characters/$name.tres" ] || path="res://data/characters/vroid/$name.tres"
	parts="$parts,$path"
done
faces="joy:Fcl_ALL_Joy=1,fun:Fcl_ALL_Fun=1,sorrow:Fcl_ALL_Sorrow=1,angry:Fcl_ALL_Angry=1"
faces="$faces,surprised:Fcl_ALL_Surprised=1,blink:Fcl_EYE_Close=1,aa:Fcl_MTH_A=1,oh:Fcl_MTH_O=1,ee:Fcl_MTH_I=1"
rm -rf "$out"
bash tools/quiet/godot.sh "$godot" --path . --quit-after 6000 res://scenes/tools/character_compare.tscn -- "--parts=${parts#,}" \
	"--shots=$out" "--faces=$faces" --clips=Idle,Walk \
	--looks=left:20:0,right:-20:0,up:0:10,down:0:-10 --turn=40 2>&1 | grep -E "COMPARE|ERROR" | head -20
first="$1"; shift
for name in "$@"; do
	lead=()
	if [ -n "${REFERENCE:-}" ]; then
		python -c "import sys; from PIL import Image; Image.open(sys.argv[1]).convert('RGB').resize((1152, 648)).save(sys.argv[2])" \
			"$REFERENCE" "$out/reference.png"
		lead=(reference,)
	fi
	python tools/vroid/sheet.py "$out" "$out/sheet_${name}_look.png" \
		"${lead[0]:-}${first}_close_front_neutral,${name}_close_front_neutral,${first}_close_angle_neutral,${name}_close_angle_neutral" \
		"${first}_talk_angle_neutral,${name}_talk_angle_neutral,${first}_play_front_neutral,${name}_play_front_neutral,${name}_move_Walk_20" --scale 0.6
	python tools/vroid/sheet.py "$out" "$out/sheet_${name}_join.png" \
		"${first}_join_profile,${name}_join_profile,${first}_join_chin,${name}_join_chin" \
		"${name}_join_behind,${name}_turn_front,${name}_turn_angle,${first}_turn_angle" --scale 0.6
	python tools/vroid/sheet.py "$out" "$out/sheet_${name}_faces.png" \
		"${name}_close_front_neutral,${name}_close_front_joy,${name}_close_front_fun,${name}_close_front_sorrow,${name}_close_front_angry" \
		"${name}_close_front_surprised,${name}_close_front_blink,${name}_close_front_aa,${name}_close_front_oh,${name}_close_front_ee" \
		"${name}_look_left,${name}_look_right,${name}_look_up,${name}_look_down,${name}_close_angle_joy" --scale 0.5
done
