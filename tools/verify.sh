#!/usr/bin/env bash
# The creative loop's check (#598): is what you just changed still sound, and
# what does it look like? Seconds, not the test suite. Run it from the project
# folder, as often as you like. It is not the gate: run ./run_tests.sh before
# you push.
#
# Usage (Git Bash):
#   tools/verify.sh                        boot the game, check the story
#   tools/verify.sh --play tests/scripts/intro/home_walk_test.gd
#                                          ...and play one scenario suite
#   tools/verify.sh --render res://scenes/prototype/galley.tscn [options]
#                                          ...and photograph the scene
#
# Everything after the scene goes to tools/capture/capture.gd (--views,
# --toggle, --sheet and so on; see the top of that file). The pictures go to
# a new temporary folder unless you give --out. --render comes last.
# Set GODOT_BIN if Godot isn't at C:\Godot\godot_console.exe.

godot="${GODOT_BIN:-/c/Godot/godot_console.exe}"
play=""
scene=""
while [ $# -gt 0 ]; do
    case "$1" in
        --play) play="${2:-}"; [ -n "$play" ] || { echo "--play needs a suite"; exit 2; }; shift 2 ;;
        --render) scene="${2:-}"; [ -n "$scene" ] || { echo "--render needs a scene"; exit 2; }; shift 2; break ;;
        *) echo "Unknown option $1: see the top of tools/verify.sh"; exit 2 ;;
    esac
done
failed=0
log=$(mktemp)
trap 'rm -f "$log"' EXIT

# Godot carries on, and exits 0, after a script fails to parse or run, so read
# what it says.
said_error() { grep -qE '^(SCRIPT )?ERROR:' "$log"; }

# One line per step; the output only when it went wrong.
report() {
    if [ "$1" -eq 0 ]; then
        echo "ok    $2 (${SECONDS}s)"
    else
        echo "FAIL  $2"
        grep -v '^$' "$log" | tail -40
        failed=1
    fi
    SECONDS=0
}

SECONDS=0
"$godot" --headless --path . --quit-after 300 > "$log" 2>&1
code=$?
said_error && code=1
report "$code" "the game boots"

GODOT="$godot" tools/story/check.sh > "$log" 2>&1
report $? "the story checker"

if [ -n "$play" ]; then
    ./run_tests.sh -a "res://${play#res://}" > "$log" 2>&1
    report $? "$play"
fi

if [ -n "$scene" ]; then
    case " $* " in
        *" --out "*) ;;
        *)
            out=$(mktemp -d)
            command -v cygpath > /dev/null && out=$(cygpath -m "$out")
            set -- --out "$out" "$@"
            ;;
    esac
    # Not headless: that draws nothing.
    "$godot" --path . -s res://tools/capture/capture.gd -- --scene "$scene" "$@" \
        > "$log" 2>&1
    code=$?
    said_error && code=1
    report "$code" "pictures of $scene"
    grep '^CAPTURE: ' "$log"
fi

exit $failed
