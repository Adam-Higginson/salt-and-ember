#!/usr/bin/env bash
# Print the errors in a smoke test's log that the game itself could have caused.
# Usage: smoke_errors.sh <log>. Prints nothing, and still succeeds, for a clean log.
#
# The smoke test runs with no screen, on Godot's stand-in ("dummy") renderer. It
# reports errors of its own when meshes load on several threads at once, and when
# it shuts down with a scene open. No player's game has it, so an error is left out
# if the line under it says it came from there. The two RID errors are the same
# clash, reported from the shared list of handles the stand-in keeps its meshes in.
set -euo pipefail
awk '
	function report() {
		if (held == "") return
		print held
		held = ""
	}
	{ sub(/\r$/, "") }
	held != "" && /^ +at: / {
		if ($0 ~ /\(servers\/rendering\/dummy\//) held = ""
		else if (held ~ /^ERROR: Initializing already initialized RID$/ && $0 ~ /rid_owner\.h:/) held = ""
		else if (held ~ /^ERROR: Parameter "mem" is null\.$/ && $0 ~ /rid_owner\.h:/) held = ""
	}
	{ report() }
	# Shutdown noise, and the DLSS addon, which has no library for Linux, where CI
	# runs this Windows pack.
	/resources still in use at exit/ { next }
	/^ERROR: .*GDExtension .*latency_upscaling\.gdextension/ { next }
	/^ERROR: Error loading extension: .res:\/\/addons\/latency_upscaling\// { next }
	/ERROR|Parse Error/ { held = $0 }
	END { report() }
' "$1"
