#!/usr/bin/env bash
# Opens a Godot editor on a project folder (default: this checkout) so the
# godot-ai plugin connects Claude Code to it (#237). See "Seeing the game" in
# CLAUDE.md.
#
# The editor runs out of sight, and so do the games played from it, so they
# never come in front of what the user is doing (#1181; how is in
# tools/quiet/godot.py). --show, or QUIET=0, opens it on their screen. The
# user's own workspace, which is on the branch "studio", always is.
#
# The editor is started through Windows Explorer, as an ordinary app. Started
# straight from the Claude desktop app, it would get the app's private copy of
# AppData\Local, and godot-ai's key file would land where Claude Code's
# godot-ai server can't read it.
#
# Usage: tools/godot_ai/open_editor.sh [--show] [--drive] [--perf] [project folder]
#   --drive  lets tools/workspace/drive.sh work the Salt & Ember dock (#349)
#   --perf   has the workspace print its timings to Output
# Neither of those two is for the user's own workspace.
set -euo pipefail

# Set inside the launcher: Explorer doesn't pass this shell's environment on.
extra=''
show="${QUIET:-1}"
while [[ "${1:-}" == --* ]]; do
	case "$1" in
		--show) show=0 ;;
		--drive) extra+='set SALT_EMBER_DRIVE=1\r\n' ;;
		--perf) extra+='set SALT_EMBER_PERF=1\r\n' ;;
		*) echo "Unknown option $1" >&2; exit 2 ;;
	esac
	shift
done

folder="${1:-$(git rev-parse --show-toplevel)}"
project="$(cygpath -w "$folder")"
godot="${GODOT_EDITOR:-C:\\Godot\\godot.exe}"
launcher="$(mktemp -d)/open_godot_editor.bat"
if [ "$(git -C "$folder" symbolic-ref -q --short HEAD || true)" = studio ]; then
	show=0
fi

runs="$(cygpath -w "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/run_options.py")"

# A hidden editor stays open while this file, which holds its process id, is there.
open="$folder/.godot/quiet_editor"
log="$folder/.godot/quiet_editor.log"
if [ -f "$open" ]; then
	if tasklist //NH //FI "PID eq $(cat "$open")" | grep -qi godot; then
		echo "A hidden Godot editor is already open on $project"
		[ "$show" != 0 ] || { echo "Close it first, with tools/godot_ai/close_editor.sh" >&2; exit 1; }
		exit 0
	fi
	rm -f "$open"
fi

if [ "$show" = 0 ]; then
	# Left by a hidden editor that never got to put it back.
	[ ! -f "$folder/.godot/quiet_editor_runs.cfg" ] || py "$runs" restore "$project"
	printf '@echo off\r\nset GODOT_AI_DISABLE_TELEMETRY=1\r\n%bstart "" "%s" --path "%s" -e\r\n' \
		"$extra" "$godot" "$project" > "$launcher"
	# Explorer exits with 1 even when it has opened the file.
	explorer.exe "$(cygpath -w "$launcher")" || true
	echo "Opening the Godot editor on $project"
	exit 0
fi

mkdir -p "$folder/.godot"
rm -f "$log"
py "$runs" hide "$project"
python="$(py -c 'import sys; print(sys.executable)' | tr -d '\r')"
quiet="$(cygpath -w "$(cd "$(dirname "${BASH_SOURCE[0]}")/../quiet" && pwd)/godot.py")"
# Direct3D because an editor ignores being told to leave vsync off, and with
# Vulkan it then waits half a second a frame for a screen that isn't there. The
# games it plays still use Vulkan.
printf '@echo off\r\nset GODOT_AI_DISABLE_TELEMETRY=1\r\n%b"%s" "%s" --while "%s" "%s" --rendering-driver d3d12 --path "%s" -e > "%s" 2>&1\r\n' \
	"$extra" "$python" "$quiet" "$(cygpath -w "$open")" "$godot" "$project" "$(cygpath -w "$log")" \
	> "$launcher"
# Run through a script that opens no console window either (the 0).
printf 'CreateObject("WScript.Shell").Run """%s""", 0, False\r\n' "$(cygpath -w "$launcher")" \
	> "${launcher%.bat}.vbs"
explorer.exe "$(cygpath -w "${launcher%.bat}.vbs")" || true
for _ in $(seq 40); do
	if [ -f "$open" ]; then
		echo "Opened the Godot editor on $project, out of sight. Close it with tools/godot_ai/close_editor.sh"
		exit 0
	fi
	sleep 0.5
done
echo "The Godot editor didn't open on $project:" >&2
tail -5 "$log" >&2 || true
exit 1
