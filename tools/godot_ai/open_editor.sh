#!/usr/bin/env bash
# Opens a Godot editor on a project folder (default: this checkout) so the
# godot-ai plugin connects Claude Code to it (#237). See "Seeing the game" in
# CLAUDE.md.
#
# The editor is started through Windows Explorer, as an ordinary app. Started
# straight from the Claude desktop app, it would get the app's private copy of
# AppData\Local, and godot-ai's key file would land where Claude Code's
# godot-ai server can't read it.
#
# Usage: tools/godot_ai/open_editor.sh [--drive] [--perf] [project folder]
#   --drive  lets tools/workspace/drive.sh work the Salt & Ember dock (#349)
#   --perf   has the workspace print its timings to Output
# Neither is for the user's own workspace.
set -euo pipefail

# Set inside the launcher: Explorer doesn't pass this shell's environment on.
extra=''
while [[ "${1:-}" == --* ]]; do
	case "$1" in
		--drive) extra+='set SALT_EMBER_DRIVE=1\r\n' ;;
		--perf) extra+='set SALT_EMBER_PERF=1\r\n' ;;
		*) echo "Unknown option $1" >&2; exit 2 ;;
	esac
	shift
done

project="$(cygpath -w "${1:-$(git rev-parse --show-toplevel)}")"
godot="${GODOT_EDITOR:-C:\\Godot\\godot.exe}"
launcher="$(mktemp -d)/open_godot_editor.bat"
printf '@echo off\r\nset GODOT_AI_DISABLE_TELEMETRY=1\r\n%bstart "" "%s" --path "%s" -e\r\n' \
	"$extra" "$godot" "$project" > "$launcher"
# Explorer exits with 1 even when it has opened the file.
explorer.exe "$(cygpath -w "$launcher")" || true
echo "Opening the Godot editor on $project"
