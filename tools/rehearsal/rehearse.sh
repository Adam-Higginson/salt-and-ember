#!/usr/bin/env bash
# The rehearsal room: plays the fixed rehearsal sequence on characters and saves
# its pictures, a report of what each face could do and a strip of frames.
#   tools/rehearsal/rehearse.sh OUT_DIR NAME [NAME ...] [-- extra user args]
# NAME is a character under data/characters/ (kid_boy) or data/characters/vroid/.
# Extra user arguments go to the room: --view=close|talk|play, --every=<frames>,
# --steps=idle,walk,mood_smile. OUT_DIR must be outside the repo (pictures of art).
# Needs the art. Not headless: it draws out of sight (QUIET=0 shows the window).
set -euo pipefail
out="$1"; shift
godot="${GODOT:-C:/Godot/godot.exe}"
parts=""
names=()
while [ $# -gt 0 ] && [ "$1" != "--" ]; do
	name="$1"; shift
	path="res://data/characters/$name.tres"
	[ -f "data/characters/$name.tres" ] || path="res://data/characters/vroid/$name.tres"
	parts="$parts,$path"
	names+=("$name")
done
[ $# -gt 0 ] && shift
rm -rf "$out"
# --fixed-fps makes every frame the same length, so the same rehearsal gives the same pictures.
bash tools/quiet/godot.sh "$godot" --path . --fixed-fps 30 --quit-after 20000 res://scenes/tools/character_compare.tscn -- \
	"--parts=${parts#,}" "--rehearse=$out" "$@" 2>&1 | grep -E "COMPARE|REHEARSAL|ERROR" | head -40
for name in "${names[@]}"; do
	python tools/rehearsal/strip.py "$out" "$name"
done
