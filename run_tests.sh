#!/usr/bin/env bash
# Runs the gdUnit4 tests, fast.
#
# With no arguments it runs every test, split across several copies of Godot
# at once (JOBS of them: three for every four processor cores unless you say
# otherwise, so 12 on a 16-thread machine), so the whole suite takes about
# three and a half minutes instead of over twenty. That figure assumes one
# test run at a time: a second run, or an open editor, shares out the same
# cores and both slow down. Three quarters is measured rather than guessed
# (#569): on the 8-core/16-thread machine, 8 copies took 263s, 12 took 204s
# and 16 took 191s, so more copies than cores is faster, and 12 comes within
# about 6% of the best while leaving room for an editor beside it.
#
# Each copy runs a share of the test suites; the shares are balanced using how
# long each suite took last time (kept in reports/suite_times.txt), so no copy
# is left with all the slow ones. A run that was sharing the machine writes
# inflated times there, which then skews how the next run is shared out.
# At the end it prints any failures and one summary.
#
# With arguments (-a ...) it runs just those in a single copy, as
# addons/gdUnit4/runtest.sh would (we can't edit that one).
#
# Either way Godot runs with --fixed-fps 60: every frame still advances
# exactly 1/60 s of game time, but Godot starts the next one straight away
# instead of waiting for the real clock. A higher number wouldn't be faster:
# tests wait for a number of physics ticks, and Godot already runs them as
# fast as one processor core can.
#
# --fast leaves out the slowest suites, the ones that took 10 seconds or more
# last time, for while you're working. It is not a substitute for the full run:
# the slow suites are the ones that walk the island and sail the ship, which
# CI runs for every pull request. Set FAST_UNDER_MS to move the line.
#
# --changed runs only the suites your changes could affect (how it works is
# above pick_changed_suites); --list prints them and runs nothing. They are
# for iterating: CI runs everything. CHANGED_BASE compares with something
# other than origin/main, and CHANGED_FILES names the changed files outright.
# A data file with a short, common id is also matched by that word on its own,
# so it picks far more suites than load it (look.dlg 160, tomato.tres 155 on
# 16 December 2026). It errs towards running too much, so it is left that way.
#
# PART=2/4 runs only the second of four shares of the suites. CI uses it to
# split the run across four machines (#857). Every machine must start from the
# same reports/suite_times.txt, or they would deal the suites out differently.
#
# Usage (Git Bash):
#   ./run_tests.sh                                  every test, in parallel
#   ./run_tests.sh --changed                        ...only what's affected
#   ./run_tests.sh --list                           ...which suites those are
#   ./run_tests.sh --fast                           ...but not the slow suites
#   JOBS=12 ./run_tests.sh                          ...across 12 copies
#   JOBS=1 ./run_tests.sh                           ...one after another
#   ./run_tests.sh -a res://tests/scripts/sea       one folder or suite
# A run across several copies first waits for any other big run or import on
# this computer to finish, so run it in the background. TURN=0 doesn't wait.
# Set GODOT_BIN if Godot isn't at C:\Godot\godot_console.exe, and GODOT_ARGS
# for anything more to pass Godot (CI passes --audio-driver Dummy).

# --fast, --changed and --list are ours, not gdUnit's, so they come off the
# arguments.
asked=("$@")
fast=0
changed=0
list=0
while :; do
    case "${1:-}" in
        --fast) fast=1; shift ;;
        --changed) changed=1; shift ;;
        --list) changed=1; list=1; shift ;;
        *) break ;;
    esac
done
fast_under_ms="${FAST_UNDER_MS:-10000}"
part=1
parts=1
if [ -n "${PART:-}" ]; then
    part="${PART%/*}"
    parts="${PART#*/}"
    if ! [[ $PART =~ ^[1-9][0-9]*/[1-9][0-9]*$ ]] || [ "$part" -gt "$parts" ]; then
        echo "PART should be like 2/4, the second of four shares, not '$PART'."
        exit 1
    fi
fi

godot="${GODOT_BIN:-/c/Godot/godot_console.exe}"
if [ ! -f "$godot" ]; then
    echo "Godot not found at '$godot'. Set GODOT_BIN to your Godot binary."
    exit 1
fi

# -c runs every test rather than stopping a suite at its first failure.
# --remote-debug at port 0 stops Godot dropping into its interactive debugger
# on a script error (the port is never open, so it always fails to connect).
run_godot() {
    # GODOT_ARGS is left unquoted on purpose, to split into its arguments.
    # shellcheck disable=SC2086
    "$godot" --path . --fixed-fps 60 $GODOT_ARGS -s -d --remote-debug tcp://127.0.0.1:0 \
        res://addons/gdUnit4/bin/GdUnitCmdTool.gd "$@" -c --headless --ignoreHeadlessMode
}

# Takes the colour codes out of gdUnit's output, so it can be searched.
plain() {
    sed 's/\x1b\[[0-9;]*m//g' "$@"
}

# ---- Named tests: one copy of Godot, output straight to the screen.
if [ $# -gt 0 ]; then
    run_godot "$@"
    exit_code=$?
    echo "Run tests ends with $exit_code"
    # Copy the run's log into reports/, as runtest.sh does.
    "$godot" --headless --path . --quiet -s res://addons/gdUnit4/bin/GdUnitCopyLog.gd "$@" > /dev/null
    exit $exit_code
fi

# ---- Several copies use most of the computer, so they wait their turn behind
# any other big run or import on it (tools/turn/turn.py; TURN=0 doesn't wait).
if [ "$list" = 0 ] && [ "${JOBS:-}" != 1 ] && [ "${TURN:-}" != 0 ] && [ -z "${TURN_HELD:-}${CI:-}" ] \
        && command -v py > /dev/null && command -v cygpath > /dev/null; then
    # The full path: Windows has a bash of its own that can't run this.
    exec py tools/turn/turn.py -- "$(cygpath -w "$BASH")" ./run_tests.sh "${asked[@]}"
fi

# ---- --changed: work out which suites a change could have affected.
#
# Nothing here is hand-maintained, so nothing can go stale. A changed script
# brings in the suite that mirrors its path (scripts/player.gd ->
# tests/scripts/player_test.gd), plus every suite that names it by path or
# uses its class_name.
#
# A changed scene, resource, .dlg, shader or placeholder asset is followed
# back to whatever loads it: the files that name it, then the files that name
# those, until nothing new turns up (a prop reaches the island scene it
# stands in, and so the suites that walk the island). A data file is also
# looked for by its bare id (talk = &"fern"), and code or a suite that names
# its folder counts too, since that is how the sweeps read everything.
#
# Anything that can't be mapped -- the test base, project.godot, an addon, a
# tool, or a content file nothing names by path (or, for data, by id) -- means
# the whole suite runs. This is for iterating: it can under-select, so CI
# always runs the whole suite.

# Where a file that loads content can be. Of the add-ons only ours, which
# lists content folders.
loaders=(addons/salt_ember scenes data scripts ui shaders assets/placeholder tests)

# The files among the loaders naming any line of the file $1.
naming() {
    [ -s "$1" ] && git grep --untracked -lF -f "$1" -- "${loaders[@]}"
}

# The suites that mirror the script $1, or name it by path or class_name,
# directly or through a test helper that uses it. $2 lists the helpers already
# followed, so two that name each other stop there.
script_suites() {
    local mirror="tests/${1%.gd}_test.gd" name each visited="${2:-} $1 "
    [ -f "$mirror" ] && echo "$mirror"
    [ -f "$1" ] || return 0
    git grep --untracked -lF "res://$1" -- 'tests/*_test.gd'
    name=$(sed -n 's/^class_name \([A-Za-z0-9_]*\).*/\1/p' "$1" | head -1)
    [ -z "$name" ] && return 0
    while IFS= read -r each; do
        case "$each" in
            tests/game_test_suite.gd) ;;
            *_test.gd) echo "$each" ;;
            *) [[ $visited == *" $each "* ]] || script_suites "$each" "$visited" ;;
        esac
    done < <(git grep --untracked -lw -e "$name" -- 'tests/*.gd')
    return 0
}

# The suites reaching the content files given. Fails if they can't be told.
content_suites() {
    local file dir stem hit exact round=1 helpers scratch
    local -A seen=()
    # Its own folder, so two runs in one checkout can't clobber each other.
    # It runs inside $( ), so the trap clears up when that ends.
    scratch=$(mktemp -d) || return 1
    trap "rm -rf '$scratch'" EXIT
    local next="$scratch/next" names="$scratch/names" own="$scratch/own"
    local folders="$scratch/folders" all="$scratch/all"
    : > "$next"; : > "$folders"
    for file in "$@"; do
        seen[$file]=1
        : > "$names"
        : > "$own"
        echo "res://$file" >> "$names"
        case "$file" in
            data/*) stem="${file##*/}"; echo "\"${stem%.*}\"" >> "$names" ;;
        esac
        # "res://data/dialogue", ".../" and ".../%s.dlg", up to the top folder.
        dir="$file"
        while [[ $dir == */* ]]; do
            dir="${dir%/*}"
            printf '"res://%s"\n"res://%s/"\n"res://%s/%%\n' "$dir" "$dir" "$dir" \
                >> "$own"
        done
        # A folder's name is no sign the file is used: almost anything names
        # res://scenes. Something has to name the file itself.
        if [ -z "$(naming "$names")" ]; then
            echo "Nothing names $file." >&2
            return 1
        fi
        cat "$names" >> "$next"
        cat "$own" >> "$folders"
    done
    : > "$all"
    while [ -s "$next" ]; do
        mv "$next" "$names"
        : > "$next"
        cat "$names" >> "$all"
        # "exact" hits name the file itself; folder hits only its folder.
        while IFS= read -r hit; do
            exact="${hit%%:*}"
            hit="${hit#*:}"
            [ -n "${seen[$hit]:-}" ] && continue
            seen[$hit]=1
            case "$hit" in
                tests/*_test.gd) echo "$hit" ;;
                tests/game_test_suite.gd) ;; # Its helpers, below.
                *.gd)
                    if grep -qF "res://$hit" project.godot; then
                        echo "An autoload, $hit, loads it." >&2
                        return 1
                    fi
                    script_suites "$hit"
                    # A script that preloads it: follow where that script hangs.
                    # One that only names its folder is a sweep: stop there.
                    [ "$exact" = 1 ] && echo "res://$hit" >> "$next"
                    ;;
                *) echo "res://$hit" >> "$next" ;;
            esac
        done < <(naming "$names" | sed 's/^/1:/'
            [ $round = 1 ] && naming "$folders" | sed 's/^/0:/')
        round=2
    done
    # A suite that walks the whole project itself reads every file in it.
    git grep --untracked --all-match -lF -e '"res://"' -e DirAccess -- 'tests/*_test.gd'
    if grep -v '^run/main_scene=' project.godot | grep -qF -f "$all"; then
        echo "project.godot loads it." >&2
        return 1
    fi
    # The test base's own helpers load scenes: take the suites calling those.
    helpers=$(awk '
        NR == FNR { wanted[$0] = 1; next }
        /^(static )?func / { name = $0; sub(/^(static )?func /, "", name); sub(/\(.*/, "", name) }
        { for (each in wanted) if (index($0, each)) print name }
    ' "$all" tests/game_test_suite.gd | sort -u | paste -sd'|' -)
    [ -n "$helpers" ] && git grep --untracked -lE "(^|[^a-z_])($helpers)\(" -- 'tests/*_test.gd'
    return 0
}

pick_changed_suites() {
    local base files file found content=()
    if [ -n "${CHANGED_FILES:-}" ]; then
        files=$(tr ' ' '\n' <<< "$CHANGED_FILES" | sort -u)
    else
        base=$(git merge-base HEAD "${CHANGED_BASE:-origin/main}" 2> /dev/null)
        if [ -z "$base" ]; then
            echo "No ${CHANGED_BASE:-origin/main} to compare with, so running every test." >&2
            return 1
        fi
        files=$( { git diff --name-only --no-renames "$base"
            git ls-files --others --exclude-standard; } | sort -u )
    fi
    : > "$picks"
    while IFS= read -r file; do
        # A sidecar stands for the file it belongs to.
        file="${file%.uid}"
        file="${file%.import}"
        [ -z "$file" ] && continue
        case "$file" in
            tests/*_test.gd)
                [ -f "$file" ] && echo "$file" >> "$picks"
                ;;
            scripts/*.gd | ui/*.gd)
                found=$(script_suites "$file")
                # A script no suite mentions is not an untested script: it may
                # be reached through a scene, like scripts/intro/waking_set.gd,
                # which has no class_name and no suite of its own but hangs on
                # waking_set.tscn inside ship.tscn and is walked through by
                # tests/scripts/story/opening_test.gd.
                if [ -z "$found" ]; then
                    echo "No suite mentions $file, which may still be reached" \
                        "through a scene, so running every test." >&2
                    return 1
                fi
                echo "$found" >> "$picks"
                ;;
            docs/* | *.md | .github/* | CREDITS.txt)
                # Nothing under tests or scripts reads these.
                ;;
            scenes/* | data/* | shaders/* | assets/* | ui/*)
                content+=("$file")
                ;;
            *)
                echo "$file can't be mapped to suites, so running every test." >&2
                return 1
                ;;
        esac
    done <<< "$files"
    if [ ${#content[@]} -gt 0 ]; then
        if ! found=$(content_suites "${content[@]}") || [ -z "$found" ]; then
            echo "Can't tell which suites load ${content[*]}, so running every test." >&2
            return 1
        fi
        echo "$found" >> "$picks"
    fi
    sort -u -o "$picks" "$picks"
    return 0
}

if [ "$changed" = "1" ]; then
    picks=$(mktemp) || exit 1
    trap 'rm -f "$picks"' EXIT
    if pick_changed_suites; then
        picked=$(wc -l < "$picks" | tr -d ' ')
        if [ "$list" = "1" ]; then
            cat "$picks"
            exit 0
        fi
        if [ "$picked" -eq 0 ]; then
            # Only docs changed: nothing under tests or scripts reads those,
            # which is why this is the one case that can safely run nothing.
            echo "Only documentation changed, so there is nothing to test."
            exit 0
        fi
        mkdir -p reports
        cp "$picks" reports/changed_suites.txt
        echo "Running the $picked suites your changes could have affected."
        echo "They are listed in reports/changed_suites.txt."
    else
        changed=0
        if [ "$list" = "1" ]; then
            echo "EVERYTHING"
            exit 0
        fi
    fi
fi

# ---- Every test: several copies of Godot at once.
cores=$(nproc 2> /dev/null || echo 8)
default_jobs=$(( cores * 3 / 4 ))
[ "$default_jobs" -lt 1 ] && default_jobs=1
jobs="${JOBS:-$default_jobs}"
times="reports/suite_times.txt"
mkdir -p reports
rm -f reports/shard_*.log reports/shard_*.suites reports/ran_times.txt
started=$(date +%s)

# Deal the suites out: slowest first, each to whichever share is lightest so
# far. A suite never timed before counts as one second. With PART, they are
# dealt between every machine's copies and only this machine's are kept.
[ -f "$times" ] || : > "$times"
#
# With --fast, a suite that took fast_under_ms or more last time is left out.
# One never timed before counts as a second, so it is always run: a test
# written today must not be the one that gets skipped.
left_out=0
if [ "$changed" = "1" ]; then
    suites() { cat "$picks"; }
else
    suites() { find tests -name "*_test.gd" | sort; }
fi
suites | awk -v times="$times" -v fast="$fast" \
        -v limit="$fast_under_ms" '
    BEGIN {
        while ((getline line < times) > 0) {
            split(line, part, " ")
            took[part[2]] = part[1]
        }
    }
    {
        suite = "res://" $0
        ms = (suite in took) ? took[suite] : 1000
        if (fast == 1 && ms >= limit) {
            print suite > "/dev/stderr"
            next
        }
        printf "%d %s\n", ms, suite
    }' 2> reports/left_out.txt | sort -rn | awk -v jobs="$jobs" \
        -v part="$part" -v parts="$parts" '
    {
        lightest = 0
        for (i = 1; i < jobs * parts; i++) if (load[i] < load[lightest]) lightest = i
        load[lightest] += $1
        if (lightest % parts == part - 1)
            print $2 > ("reports/shard_" lightest ".suites")
    }'

left_out=$(wc -l < reports/left_out.txt | tr -d ' ')
# Every suite picked was a slow one, so the filter left nothing to deal out.
# Without this the loop below would walk an unmatched glob and report a
# "Copy *" that never existed as having stopped early.
if ! ls reports/shard_*.suites > /dev/null 2>&1; then
    echo "All $left_out of the suites picked took ${fast_under_ms}ms or more last time,"
    echo "so --fast left nothing to run. Run it without --fast."
    exit 0
fi

if [ "$fast" = "1" ]; then
    echo "Leaving out $left_out slow suites (they took ${fast_under_ms}ms or more last time)."
    echo "They are listed in reports/left_out.txt. CI runs the whole suite."
fi

[ "$parts" -gt 1 ] && echo "Share $part of $parts of the suites."
echo "Running the tests across $jobs copies of Godot..."
pids=()
shards=()
for file in reports/shard_*.suites; do
    shard="${file#reports/shard_}"
    shard="${shard%.suites}"
    args=()
    while read -r suite; do
        args+=(-a "$suite")
    done < "$file"
    # Each copy keeps its own save file and its own reports, so two never
    # write the same one.
    TEST_SHARD="$shard" run_godot "${args[@]}" -rd "res://reports/shard_$shard" \
        > "reports/shard_$shard.log" 2>&1 &
    pids+=($!)
    shards+=("$shard")
done

exit_code=0
for i in "${!pids[@]}"; do
    wait "${pids[$i]}"
    code=$?
    if [ $code -ne 0 ]; then
        exit_code=$code
    fi
done

# Remember how long each suite took, for dealing them out next time. The new
# times are merged over the old ones rather than replacing them: a --fast run
# only times the suites it ran, and wiping the rest would leave them counting
# as a second each, which would both unbalance the next full run and let them
# slip into the next --fast one.
plain reports/shard_*.log | awk '
    /^Run Test Suite: / { suite = $4 }
    /^Statistics: / && suite != "" {
        ms = 0
        for (i = 1; i <= NF; i++) {
            if ($i ~ /^[0-9]+min$/) ms += $i * 60000
            else if ($i ~ /^[0-9]+s$/) ms += $i * 1000
            else if ($i ~ /^[0-9]+ms$/) ms += $i + 0
        }
        printf "%d %s\n", ms, suite
        suite = ""
    }' > "$times.fresh"
awk '
    NR == FNR { fresh[$2] = $1; next }
    !($2 in fresh) { print $1, $2 }
    END { for (suite in fresh) printf "%d %s\n", fresh[suite], suite }
' "$times.fresh" "$times" | sort -k2 > "$times.merged"
mv "$times.merged" "$times"
# Just this run's, so CI can check that every suite finished somewhere.
mv "$times.fresh" reports/ran_times.txt

# What failed, with gdUnit's account of why: from each FAILED line up to the
# next test starting.
failures=$(plain reports/shard_*.log | awk '
    / FAILED / { showing = 1 }
    / STARTED/ || /^Run Test Suite: / || /^Statistics: / { showing = 0 }
    showing { print }')
if [ -n "$failures" ]; then
    echo
    echo "$failures"
fi

# A copy that stopped without finishing (a script error, a crash) has no
# summary: say which, so it isn't mistaken for a pass.
for shard in "${shards[@]}"; do
    if ! plain "reports/shard_$shard.log" | grep -q "^Overall Summary:"; then
        echo
        echo "Copy $shard stopped before finishing. The end of reports/shard_$shard.log:"
        plain "reports/shard_$shard.log" | grep -v "^$" | tail -15
        [ $exit_code -eq 0 ] && exit_code=1
    fi
done

echo
plain reports/shard_*.log | awk '
    /^Overall Summary:/ {
        cases += $3; errors += $7; failed += $10; flaky += $13; skipped += $16; orphans += $19
    }
    END {
        printf "Overall Summary: %d test cases | %d errors | %d failures | %d flaky | %d skipped | %d orphans |\n",
            cases, errors, failed, flaky, skipped, orphans
    }'
echo "Took $(( $(date +%s) - started )) seconds. Each copy's full output is in reports/shard_*.log."
echo "Run tests ends with $exit_code"
exit $exit_code
