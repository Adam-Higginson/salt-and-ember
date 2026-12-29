#!/usr/bin/env bash
# Verification's quick check (#598): does the game still boot, is the story still
# wired up, and what does the change look like? For work that hangs together, not
# after every adjustment.
# It is narrow: booting loads the autoloads and the main scene, so a broken
# script reached from neither goes unnoticed unless --play or --render loads it.
# tests/code_standards_test.gd loads all of scripts/, ui/ and tests/ (play it),
# and the full suite in CI is the gate before a merge.
#
# Usage (Git Bash, from the project folder):
#   tools/verify.sh                        boot the game, check the story
#   tools/verify.sh --play tests/scripts/intro/home_walk_test.gd   ...and play it
#   tools/verify.sh --render res://scenes/prototype/galley.tscn [options]
# The options go to tools/capture/capture.gd (see the top of it); pictures go to
# a new temporary folder unless you give --out. --render comes last. A hung step
# is stopped (VERIFY_TIMEOUT sets the seconds). GODOT_BIN names another Godot. The pictures are
# taken out of sight; QUIET=0 shows the window.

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

# Runs a step into the log under a time limit, since a script error can leave
# Godot running for ever.
limited() {
    local limit="${VERIFY_TIMEOUT:-$1}"
    shift
    timeout -k 10 "$limit" "$@" > "$log" 2>&1
    code=$?
    sed -i 's/\x1b\[[0-9;]*m//g' "$log"
}

# Godot carries on, and can exit 0, after a script fails to parse or run, so
# each step also reads what it says.
says() { grep -qE "$1" "$log"; }

# One line per step; the output only when it went wrong.
report() {
    if [ "$code" -eq 0 ]; then
        echo "ok    $1 (${SECONDS}s)"
    else
        local late=""
        [[ $code == 124 || $code == 137 ]] && late=" (timed out after ${SECONDS}s)"
        echo "FAIL  $1$late"
        grep -A1 '^SCRIPT ERROR:' "$log" | head -20
        grep -v '^$' "$log" | tail -30
        failed=1
    fi
    SECONDS=0
}

SECONDS=0
limited 120 "$godot" --headless --path . --quit-after 300
if [ $code -eq 0 ]; then
    says '^(SCRIPT )?ERROR:' && code=1
    says '^Godot Engine v' || code=1
fi
report "the game boots"

# Run as a --script, the checker compiles before the autoloads exist, so a
# healthy run prints "Compile Error" lines naming them. Any other script error
# counts, and so does never reaching its summary.
autoloads=$(sed -n '/^\[autoload\]/,/^\[debug\]/s/^\([A-Za-z_0-9]*\)=.*/\1/p' project.godot | paste -sd'|')
noise="Compile Error: (Identifier not found: ($autoloads)|Failed to compile depended scripts)"
GODOT="$godot" limited 120 tools/story/check.sh
if [ $code -eq 0 ]; then
    grep '^SCRIPT ERROR:' "$log" | grep -qvE "$noise" && code=1
    says '^Checked [0-9]+ dialogue files' || code=1
fi
report "the story checker"

if [ -n "$play" ]; then
    # Only SCRIPT ERROR here: suites provoke plain errors on purpose.
    limited 900 ./run_tests.sh -a "res://${play#res://}"
    if [ $code -eq 0 ]; then
        says '^SCRIPT ERROR:' && code=1
        says '^Overall Summary: [1-9]' || code=1
    fi
    report "$play"
fi

if [ -n "$scene" ]; then
    case " $* " in
        *" --out "* | *" --out="*) ;;
        *) out=$(mktemp -d)
            command -v cygpath > /dev/null && out=$(cygpath -m "$out")
            set -- --out "$out" "$@" ;;
    esac
    # Not headless: that draws nothing.
    limited 600 bash tools/quiet/godot.sh "$godot" --path . -s res://tools/capture/capture.gd -- --scene "$scene" "$@"
    if [ $code -eq 0 ]; then
        says '^(SCRIPT )?ERROR:' && code=1
        says '^CAPTURE: ' || code=1
    fi
    report "pictures of $scene"
    grep '^CAPTURE: ' "$log"
fi

exit $failed
