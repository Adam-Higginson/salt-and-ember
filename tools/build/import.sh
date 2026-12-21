#!/usr/bin/env bash
# Imports the project headless, as a fresh checkout needs before anything
# else runs (#753). Used by tools/build/export.sh and the tests workflow.
#
# Godot loads the project theme (gui/theme/custom) as it starts, before the
# import has made the theme's fonts, so a fresh import began with a run of
# harmless errors about book_font.tres and game_theme.tres. Importing doesn't
# need the theme, so the line is left out for the import and put back after,
# even if the import fails or is stopped.
#   tools/build/import.sh
# Set GODOT to use another Godot binary.
set -euo pipefail

GODOT="${GODOT:-/c/Godot/godot_console.exe}"
cd "$(dirname "$0")/../.."

backup="$(mktemp)"
cp project.godot "$backup"
restore() {
	cp "$backup" project.godot
	rm -f "$backup"
}
trap restore EXIT

sed '/^theme\/custom=/d' "$backup" > project.godot
"$GODOT" --headless --path . --import
