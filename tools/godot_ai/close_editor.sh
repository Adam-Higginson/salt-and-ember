#!/usr/bin/env bash
# Closes the Godot editor that tools/godot_ai/open_editor.sh opened on a
# project folder (default: this checkout), and no other. It asks the editor to
# close rather than killing it, so the godot-ai plugin stops its own server.
# A hidden editor's game is closed first. A hidden editor that hasn't closed
# after 30 seconds is stopped: nobody can see it to answer a question.
#
# Usage: tools/godot_ai/close_editor.sh [project folder]
set -euo pipefail

folder="${1:-$(git rev-parse --show-toplevel)}"
project="$(cygpath -w "$folder")"

open="$folder/.godot/quiet_editor"
if [ -f "$open" ]; then
	pid="$(cat "$open")"
	running() { tasklist //NH //FI "PID eq $pid" | grep -qi godot; }
	if running; then
		echo "Closing the hidden Godot editor on $project (process $pid)"
		# Its launcher sees this and asks it, from its own desktop.
		rm -f "$open"
		for _ in $(seq 50); do
			running || break
			sleep 1
		done
		grep '^quiet:' "$folder/.godot/quiet_editor.log" || true
		if running; then
			echo "It is still running" >&2
			exit 1
		fi
		py "$(cygpath -w "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/run_options.py")" restore "$project"
		exit 0
	fi
	rm -f "$open"
fi

pids="$(powershell.exe -NoProfile -Command \
	"Get-CimInstance Win32_Process -Filter \"Name='godot.exe'\" | ForEach-Object { \"\$(\$_.ProcessId)|\$(\$_.CommandLine)\" }" \
	| tr -d '\r' | grep -F -- "--path \"$project\" -e" | cut -d'|' -f1 || true)"
if [ -z "$pids" ]; then
	echo "No Godot editor is open on $project"
	exit 0
fi
for pid in $pids; do
	echo "Closing the Godot editor on $project (process $pid)"
	taskkill //PID "$pid" > /dev/null
done
