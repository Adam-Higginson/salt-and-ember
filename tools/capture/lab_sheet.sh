#!/usr/bin/env bash
# Photographs the Animation Lab (#286) with no one at the keys: a contact sheet
# of frames across a clip, or one picture. Not headless (that draws nothing).
#
#   tools/capture/lab_sheet.sh --sheet=C:/path/sheet.png --kid=girl --clip=R1_swift \
#       --prop=rowboat --frames=8 --columns=4
#   tools/capture/lab_sheet.sh --shot=C:/path/lab.png --compare --clip=R1_prime --hide-ui
#
# Every option is the lab's own (see scripts/art/animation_lab.gd). The run
# is out of sight (QUIET=0 shows the window), quits itself when the file is written and prints "LAB: <path>".
set -euo pipefail
cd "$(dirname "$0")/../.."
exec bash tools/quiet/godot.sh "${GODOT:-C:/Godot/godot_console.exe}" --path . scenes/tools/animation_lab.tscn -- --hide-ui "$@"
