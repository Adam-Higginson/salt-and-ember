#!/usr/bin/env bash
# godot.py for shell scripts, with whichever Python this computer has:
#   tools/quiet/godot.sh "$godot" --path . ...
# QUIET=0 shows the window.
here="$(dirname "${BASH_SOURCE[0]}")"
if command -v py > /dev/null; then
	exec py "$here/godot.py" "$@"
fi
exec python3 "$here/godot.py" "$@"
