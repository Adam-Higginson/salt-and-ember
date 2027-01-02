#!/usr/bin/env bash
# Checks that smoke_errors.sh lets the stand-in renderer's noise by and nothing else.
set -euo pipefail
cd "$(dirname "$0")"
log="$(mktemp)"
trap 'rm -f "$log"' EXIT

expect() { # expect <what> <wanted output>, with the log on stdin
	cat > "$log"
	local got
	got="$(bash smoke_errors.sh "$log")"
	if [ "$got" != "$2" ]; then
		printf 'FAILED: %s\nwanted: %s\ngot: %s\n' "$1" "$2" "$got" >&2
		exit 1
	fi
}

expect "the stand-in renderer's noise is left out" "" <<'LOG'
ERROR: Parameter "material" is null.
   at: material_get_instance_shader_parameters (servers/rendering/dummy/storage/material_storage.cpp:264)
ERROR: Initializing already initialized RID
   at: get_or_null (./core/templates/rid_owner.h:236)
ERROR: Parameter "mem" is null.
   at: initialize_rid (./core/templates/rid_owner.h:284)
ERROR: 52 resources still in use at exit (run with --verbose for details).
   at: clear (core/io/resource.cpp:822)
Reached play in the first voyage
LOG
expect "the same words from anywhere else are kept" 'ERROR: Parameter "material" is null.' <<'LOG'
ERROR: Parameter "material" is null.
   at: set_material (scene/3d/mesh_instance_3d.cpp:9)
LOG
expect "a script error is kept" "SCRIPT ERROR: Invalid call." <<'LOG'
SCRIPT ERROR: Invalid call.
          at: _ready (res://scripts/a.gd:3)
LOG
expect "an error on the last line is kept" "ERROR: Export stalled at the opening film" <<'LOG'
Loaded 11 playtest sounds
ERROR: Export stalled at the opening film
LOG
echo "smoke_errors.sh: all passed"
