#!/usr/bin/env bash
# Works the Salt & Ember dock in an editor opened with
# `tools/godot_ai/open_editor.sh --drive` (#349): sends one request, waits for
# the answer and prints it. The requests are listed at the top of
# addons/salt_ember/core/driver.gd.
#
# Usage: tools/workspace/drive.sh '<json request>' [project folder]
#   tools/workspace/drive.sh '{"do":"state"}'
#   tools/workspace/drive.sh '{"do":"screenshot","target":"dock","path":"C:/shots/home.png"}'
set -euo pipefail

request="${1:?Usage: tools/workspace/drive.sh '<json request>' [project folder]}"
project="${2:-$(git rev-parse --show-toplevel)}"
drive="$project/.godot/salt_ember/drive"
mkdir -p "$drive/inbox" "$drive/outbox"
name="$(date +%s%N)-$$.json"
printf '%s' "$request" > "$drive/inbox/$name.tmp"
mv "$drive/inbox/$name.tmp" "$drive/inbox/$name"
for _ in $(seq 1 150); do
	if [ -f "$drive/outbox/$name" ]; then
		cat "$drive/outbox/$name"
		echo
		failed=0
		grep -q '"ok": false' "$drive/outbox/$name" && failed=1
		rm -f "$drive/outbox/$name"
		exit "$failed"
	fi
	sleep 0.2
done
rm -f "$drive/inbox/$name"
echo "No answer from the editor in 30 s. Was it opened with open_editor.sh --drive?" >&2
exit 2
