#!/usr/bin/env bash
# Tests studio.sh on throwaway repositories in a temporary folder: bare ones
# stand in for GitHub (the game, the art and the backup), a stub stands in for
# Godot, and a file stands in for the list of running processes.
#
# Usage (Git Bash):  tools/studio/test_studio.sh [case...]
set -uo pipefail
PATH="/usr/bin:$PATH"

REPO="$(cd "$(dirname "$0")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# Nothing from this machine's own Git setup (signing, logins, identity).
unset GIT_CONFIG_COUNT GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL
unset GIT_DIR GIT_WORK_TREE
export GIT_CONFIG_GLOBAL="$TMP/gitconfig" GIT_CONFIG_NOSYSTEM=1
cat > "$GIT_CONFIG_GLOBAL" << 'END'
[user]
	name = Studio Test
	email = test@example.invalid
[init]
	defaultBranch = main
[core]
	autocrlf = true
END


# ---- The stub Godot ----------------------------------------------------------

cat > "$TMP/godot_stub.sh" << 'END'
#!/usr/bin/env bash
# Stands in for godot_console.exe. STUB_AT="<staging|workspace> <step>" picks
# the run that misbehaves, and STUB_MODE how.
folder="" step=""
while [ $# -gt 0 ]; do
	case "$1" in
		--path) folder="$2"; shift ;;
		--import) step=import ;;
		--script) step=check; shift ;;
		--quit-after) step=start; shift ;;
	esac
	shift
done
where=workspace
case "$folder" in *-staging) where=staging ;; esac
echo "$where $step" >> "$STUB_LOG"
# Noise real runs print, which must not count as failure.
if [ "$step" = check ]; then
	echo 'SCRIPT ERROR: Compile Error: Identifier not found: Game'
	echo 'SCRIPT ERROR: Compile Error: Failed to compile depended scripts.'
	echo 'ERROR: Failed to load script "res://tools/story/check_problems.gd" with error "x".'
	echo 'ERROR: 2 resources still in use at exit'
fi
if [ "$where $step" = "staging start" ]; then
	echo 'ERROR: res://a.tscn:7 - Parse Error: [ext_resource] referenced non-existent resource at: res://assets/third_party/pack_a/model.glb.'
fi
mode=pass
[ "${STUB_AT:-}" = "$where $step" ] && mode="${STUB_MODE:-pass}"
case $mode in
	fail) echo "something went wrong"; exit 1 ;;
	hang) exec sleep 60 ;;
	script_error) echo 'SCRIPT ERROR: Parse Error: Expected parameter name.'; exit 0 ;;
	save_a_file) echo "saved while the update ran" > "${folder%-staging}/late.dlg" ;;
esac
# What a real import leaves behind: a new file, and a rewritten art .import.
if [ "$where $step" = "workspace import" ]; then
	echo "made by the import" > "$folder/generated.import"
	echo "rewritten by Godot" >> "$folder/assets/third_party/pack_a/model.png.import"
fi
[ "$step" = check ] && echo "Checked 1 dialogue files, 1 scripts and 1 scenes: 0 errors, 0 warnings."
exit 0
END
chmod +x "$TMP/godot_stub.sh"


# ---- Fixtures ----------------------------------------------------------------

commit_all() {
	git -C "$1" add -A && git -C "$1" commit -q -m "$2"
}

make_templates() {
	local game="$TMP/template/gamework" art="$TMP/template/artwork"
	mkdir -p "$game/scenes" "$game/data" "$game/tools/studio" "$art/pack_a"
	printf '.godot/\nassets/third_party/\n' > "$game/.gitignore"
	cp "$REPO/.gitattributes" "$game/.gitattributes"
	cp "$REPO/studio.cmd" "$game/studio.cmd"
	cp "$REPO/tools/studio/studio.sh" "$game/tools/studio/studio.sh"
	echo 'config_version=5' > "$game/project.godot"
	echo 'rock = 1' > "$game/scenes/island.tscn"
	echo 'wave = 1' > "$game/scenes/sea.tscn"
	echo 'twin: Evening.' > "$game/data/line.dlg"
	git init -q "$game" && commit_all "$game" "Start"
	git clone -q --bare "$game" "$TMP/template/game.git"

	echo '* -text' > "$art/.gitattributes"
	echo 'model 1' > "$art/pack_a/model.txt"
	echo 'png 1' > "$art/pack_a/model.png"
	echo 'mode=0' > "$art/pack_a/model.png.import"
	git init -q "$art" && commit_all "$art" "Art"
	git clone -q --bare "$art" "$TMP/template/art.git"
}

# A fresh game, art, backup and workspace for one case.
new_workspace() {
	cp -r "$TMP/template/game.git" "$CASE/game.git"
	cp -r "$TMP/template/art.git" "$CASE/art.git"
	git init -q --bare "$CASE/backup.git"
	: > "$CASE/processes.txt"
	export STUDIO_GAME_URL="$CASE/game.git" STUDIO_ART_URL="$CASE/art.git"
	export STUDIO_BACKUP_URL="$CASE/backup.git" STUDIO_PROCESSES="$CASE/processes.txt"
	export STUDIO_GODOT="$TMP/godot_stub.sh" STUB_LOG="$CASE/godot.log" STUB_AT="" STUB_MODE=pass
	: > "$STUB_LOG"
	WS="$CASE/ws"
	tool setup "$WS"
	expect_ok "setup"
}

# The engineering side: a pull request merged into the game's main.
merge_into_game() {
	local file="$1" content="$2" title="$3" dev="$CASE/dev"
	[ -d "$dev" ] || git clone -q "$CASE/game.git" "$dev"
	git -C "$dev" pull -q --no-rebase
	git -C "$dev" checkout -q -b "pr"
	mkdir -p "$dev/$(dirname "$file")"
	printf '%s\n' "$content" > "$dev/$file"
	commit_all "$dev" "$title"
	git -C "$dev" checkout -q main
	git -C "$dev" merge -q --no-ff pr -m "Merge pull request #1 from someone/pr" -m "$title"
	git -C "$dev" branch -q -D pr
	git -C "$dev" push -q origin main
}

# New work pushed to the art repository.
push_art() {
	local file="$1" content="$2" dev="$CASE/artdev"
	[ -d "$dev" ] || git clone -q "$CASE/art.git" "$dev"
	git -C "$dev" pull -q --no-rebase
	mkdir -p "$dev/$(dirname "$file")"
	printf '%s\n' "$content" > "$dev/$file"
	commit_all "$dev" "Art: $file"
	git -C "$dev" push -q origin main
}

# Godot's command line, as the Project Manager starts an editor on folder $1.
godot_is_open_on() {
	local folder="$1"
	if command -v cygpath > /dev/null 2>&1; then folder="$(cygpath -m "$folder")"; fi
	printf '"C:\\Godot\\godot.exe" --path %s --editor\n' "$folder" > "$CASE/processes.txt"
}


# ---- Running and checking ----------------------------------------------------

# Runs the tool: from this checkout for setup, from the workspace otherwise.
tool() {
	local script="$WS/tools/studio/studio.sh"
	[ "$1" != setup ] || script="$REPO/tools/studio/studio.sh"
	OUT="$(bash "$script" "$@" 2>&1)"
	CODE=$?
}

fail() {
	echo "  FAIL: $*"
	printf '%s\n' "${OUT:-}" | sed 's/^/      | /'
	echo x >> "$CASE/failed"
}
expect_ok() { [ "$CODE" -eq 0 ] || fail "$1: expected it to work, got exit $CODE"; }
expect_refused() { [ "$CODE" -ne 0 ] || fail "$1: expected it to refuse or fail"; }
expect_says() { grep -qF -- "$1" <<< "$OUT" || fail "expected the output to say: $1"; }
expect_silent_on() { ! grep -qF -- "$1" <<< "$OUT" || fail "expected the output not to say: $1"; }
expect_same() { [ "$1" = "$2" ] || fail "$3: '$1' is not '$2'"; }
expect_file() {
	local got
	got="$(cat "$1" 2> /dev/null | tr -d '\r' || true)"
	[ "$got" = "$2" ] || fail "${1#"$CASE"/} holds '$got', not '$2'"
}
expect_no_file() { [ ! -e "$1" ] || fail "${1#"$CASE"/} should not exist"; }

head_of() { git -C "$1" rev-parse HEAD; }
art_head() { git -C "$WS/assets/third_party" rev-parse HEAD; }
main_head() { git -C "$CASE/game.git" rev-parse main; }
backup_head() { git -C "$CASE/backup.git" rev-parse studio; }
trailer_of() { git -C "$WS" log -1 --format="%(trailers:key=$1,valueonly,separator=%x2C)"; }
count_checkpoints() { git -C "$WS" log --first-parent --grep='^Game-base: ' --oneline | wc -l | tr -d ' '; }


# ---- The cases ---------------------------------------------------------------

case_setup() {
	new_workspace
	expect_same "$(git -C "$WS" symbolic-ref --short HEAD)" studio "branch"
	expect_same "$(git -C "$WS" config --local studio.home)" true "mark"
	expect_same "$(backup_head)" "$(head_of "$WS")" "backup"
	expect_file "$WS/assets/third_party/pack_a/model.txt" "model 1"
	! git -C "$WS" push -q origin studio > /dev/null 2>&1 || fail "pushing to the game worked"
	git -C "$CASE/game.git" rev-parse -q --verify studio > /dev/null && fail "the game got a branch"
	tool status
	expect_says "Nothing has changed"
	tool setup "$WS"
	expect_refused "setup over a workspace"
	tool setup "$CASE/second"
	expect_refused "setup against a used backup"
	expect_says "--from-backup"
	expect_no_file "$CASE/second"
	tool setup "$CASE/third" --backup "$CASE/nowhere.git"
	expect_refused "setup with a backup that can't be reached"
	expect_says "Couldn't reach the backup"
	expect_no_file "$CASE/third"
}

case_refuses_elsewhere() {
	new_workspace
	# An ordinary clone is not a workspace.
	git clone -q "$CASE/game.git" "$CASE/plain"
	OUT="$(bash "$CASE/plain/tools/studio/studio.sh" checkpoint x 2>&1)"
	CODE=$?
	expect_refused "checkpoint in a plain clone"
	expect_says "isn't a studio workspace"
	# Nor is the staging copy, though it shares the workspace's settings.
	merge_into_game scenes/sea.tscn "wave = 2" "Bigger waves"
	tool get-updates
	OUT="$(bash "$WS-staging/tools/studio/studio.sh" checkpoint x 2>&1)"
	CODE=$?
	expect_refused "checkpoint in the staging copy"
}

case_checkpoint() {
	new_workspace
	echo 'rock = 2' > "$WS/scenes/island.tscn"
	tool checkpoint "Moved the rock"
	expect_ok checkpoint
	expect_same "$(trailer_of Game-base)" "$(main_head)" "Game-base"
	expect_same "$(trailer_of Art)" "$(art_head)" "Art"
	expect_same "$(trailer_of Art-changed)" no "Art-changed"
	expect_same "$(backup_head)" "$(head_of "$WS")" "backup"
	expect_silent_on "Godot is open"

	# A named checkpoint is made even with nothing changed, as a mark.
	tool checkpoint "Again"
	expect_says "Checkpoint saved: Again (no files had changed)"
	expect_same "$(count_checkpoints)" 3 "checkpoints"

	echo 'rewritten' >> "$WS/assets/third_party/pack_a/model.png.import"
	echo 'rock = 3' > "$WS/scenes/island.tscn"
	tool checkpoint "Only Godot's own art churn"
	expect_silent_on "art files are in NO checkpoint"
	expect_same "$(trailer_of Art-changed)" no "Art-changed after .import churn"

	mkdir -p "$WS/assets/third_party/meshy/gate"
	echo gate > "$WS/assets/third_party/meshy/gate/model.glb"
	echo 'rock = 4' > "$WS/scenes/island.tscn"
	tool checkpoint "With new art"
	expect_says "are in NO checkpoint"
	expect_says "meshy/gate/model.glb"
	expect_same "$(trailer_of Art-changed)" yes "Art-changed"

	godot_is_open_on "$WS"
	echo 'rock = 5' > "$WS/scenes/island.tscn"
	tool checkpoint "While Godot is open"
	expect_ok "checkpoint with Godot open"
	expect_says "Godot is open"

	tool checkpoints
	expect_says "1. "
	expect_says "While Godot is open"
	expect_says "scenes/island.tscn"
	expect_silent_on "[not backed up]"
}

case_godot_detection() {
	new_workspace
	local path="$WS"
	if command -v cygpath > /dev/null 2>&1; then path="$(cygpath -w "$WS")"; fi
	# tools/godot_ai/open_editor.sh's form, with the case changed.
	printf '"c:\\godot\\GODOT.EXE" --path "%s" -e\n' "${path^^}" > "$CASE/processes.txt"
	tool get-updates
	expect_refused "get-updates with Godot open (quoted, other case)"
	expect_says "Godot has the workspace open"
	godot_is_open_on "$WS-staging"
	tool get-updates
	expect_ok "a Godot on the staging copy doesn't count"
	godot_is_open_on "${WS%ws}other"
	tool get-updates
	expect_ok "a Godot on another folder doesn't count"
}

case_backup_failure() {
	new_workspace
	git -C "$WS" remote set-url backup "$CASE/nowhere.git"
	echo 'rock = 2' > "$WS/scenes/island.tscn"
	tool checkpoint "Offline"
	expect_ok "a checkpoint whose backup fails"
	expect_says "NOT BACKED UP"
	tool checkpoints
	expect_says "Offline  [not backed up]"
	tool status
	expect_says "1 checkpoint(s) NOT BACKED UP"
	tool backup
	expect_refused "backup that still fails"
	git -C "$WS" remote set-url backup "$CASE/backup.git"
	tool backup
	expect_ok "backup"
	expect_same "$(backup_head)" "$(head_of "$WS")" "backup"

	# A backup that has moved elsewhere is never overwritten.
	git clone -q -b studio "$CASE/backup.git" "$CASE/other"
	echo other > "$CASE/other/other.txt"
	commit_all "$CASE/other" "From another PC"
	git -C "$CASE/other" push -q origin studio
	local theirs
	theirs="$(backup_head)"
	echo 'rock = 3' > "$WS/scenes/island.tscn"
	tool checkpoint "Apart"
	expect_says "NOT BACKED UP"
	expect_same "$(backup_head)" "$theirs" "the backup was forced"
}

case_account() {
	new_workspace
	local bare="$CASE/backup.git"
	if command -v cygpath > /dev/null 2>&1; then bare="$(cygpath -m "$bare")"; fi
	git -C "$WS" remote set-url backup https://github.com/someone/backup.git
	git -C "$WS" config "url.$bare.insteadOf" https://github.com/someone/backup.git
	git -C "$WS" config credential.helper '!f() { echo username=stub-account; echo password=hush; }; f'
	echo 'rock = 2' > "$WS/scenes/island.tscn"
	tool checkpoint "Who pushed"
	expect_says "GitHub account that pushed: stub-account"
	expect_silent_on "hush"
}

case_big_file() {
	new_workspace
	local before
	before="$(head_of "$WS")"
	truncate -s 51M "$WS/scenes/huge.bin"
	tool checkpoint "Too big"
	expect_refused "a 51 MB file"
	expect_says "over 50 MB"
	expect_says "scenes/huge.bin"
	expect_same "$(head_of "$WS")" "$before" "HEAD"
	rm "$WS/scenes/huge.bin"
}

case_go_back() {
	new_workspace
	echo 'rock = 2' > "$WS/scenes/island.tscn"
	tool checkpoint "Two"
	echo 'rock = 3' > "$WS/scenes/island.tscn"
	echo 'extra' > "$WS/data/extra.dlg"
	tool checkpoint "Three"
	echo 'rock = 4' > "$WS/scenes/island.tscn"

	godot_is_open_on "$WS"
	local before
	before="$(head_of "$WS")"
	tool go-back 2
	expect_refused "go-back with Godot open"
	expect_same "$(head_of "$WS")" "$before" "HEAD"
	expect_file "$WS/scenes/island.tscn" "rock = 4"
	: > "$CASE/processes.txt"

	# 2 is "Two" as listed now, though a checkpoint is made before going back.
	tool go-back 2
	expect_ok go-back
	expect_file "$WS/scenes/island.tscn" "rock = 2"
	expect_no_file "$WS/data/extra.dlg"
	expect_says "The art is at the same revision"
	expect_same "$(count_checkpoints)" 5 "checkpoints"
	expect_same "$(git -C "$WS" status --porcelain)" "" "clean after go-back"
	expect_same "$(backup_head)" "$(head_of "$WS")" "backup"
	tool checkpoints
	expect_says "Before going back to: Two"

	# Back to what was there before going back: nothing was lost.
	tool go-back 2
	expect_file "$WS/scenes/island.tscn" "rock = 4"
	expect_file "$WS/data/extra.dlg" "extra"

	# One file, and one that didn't exist then.
	tool checkpoints
	local setup_number
	setup_number="$(count_checkpoints)"
	tool go-back "$setup_number" 'scenes\island.tscn'
	expect_ok "one file"
	expect_file "$WS/scenes/island.tscn" "rock = 1"
	expect_file "$WS/data/extra.dlg" "extra"
	tool go-back "$(count_checkpoints)" res://data/extra.dlg
	expect_says "didn't exist"
	expect_no_file "$WS/data/extra.dlg"

	before="$(head_of "$WS")"
	tool go-back 99
	expect_refused "a number that isn't there"
	tool go-back 1 scenes/Island.tscn.typo
	expect_refused "a file that isn't there"
	tool go-back 1 scenes
	expect_refused "a folder"
	expect_same "$(head_of "$WS")" "$before" "HEAD after refusals"
}

case_go_back_art() {
	new_workspace
	echo 'rock = 2' > "$WS/scenes/island.tscn"
	tool checkpoint "Old art"
	push_art pack_b/thing.txt "thing"
	tool get-updates
	expect_ok get-updates
	tool checkpoints
	echo 'rock = 3' > "$WS/scenes/island.tscn"
	tool checkpoint "New art"
	local art_now
	art_now="$(art_head)"
	tool go-back 3
	expect_ok "go-back across an art change only"
	expect_file "$WS/scenes/island.tscn" "rock = 2"
	expect_says "NOT restored: the art"
	expect_says "pack_b"
	expect_same "$(art_head)" "$art_now" "art"
}

case_go_back_across_update() {
	new_workspace
	echo 'rock = 2' > "$WS/scenes/island.tscn"
	tool checkpoint "Before the update"
	merge_into_game scenes/sea.tscn "wave = 2" "Bigger waves"
	tool get-updates
	expect_ok get-updates
	echo 'rock = 3' > "$WS/scenes/island.tscn"
	tool checkpoint "After the update"
	# 1 after, 2 the update, 3 before it, 4 setup.
	local before
	before="$(head_of "$WS")"
	tool go-back 3
	expect_refused "the whole workspace across an update"
	expect_says "Bigger waves"
	tool go-back 3 scenes/sea.tscn
	expect_refused "a file the update changed"
	expect_same "$(head_of "$WS")" "$before" "HEAD after refusals"
	tool go-back 3 scenes/island.tscn
	expect_ok "a file the update didn't change"
	expect_file "$WS/scenes/island.tscn" "rock = 2"
	expect_file "$WS/scenes/sea.tscn" "wave = 2"

	merge_into_game data/line.dlg "twin: Morning." "A new line"
	tool get-updates
	expect_ok "updates after going back"
	expect_file "$WS/scenes/island.tscn" "rock = 2"
	expect_file "$WS/scenes/sea.tscn" "wave = 2"
	expect_file "$WS/data/line.dlg" "twin: Morning."
}

case_updates_clean() {
	new_workspace
	echo 'rock = 2' > "$WS/scenes/island.tscn"
	merge_into_game scenes/sea.tscn "wave = 2" "Bigger waves"
	push_art pack_b/thing.txt "thing"
	tool get-updates
	expect_ok get-updates
	expect_says "Saved a checkpoint: Before updates"
	expect_says "Bigger waves"
	expect_says "pack_b"
	expect_says "Updated."
	expect_file "$WS/scenes/sea.tscn" "wave = 2"
	expect_file "$WS/scenes/island.tscn" "rock = 2"
	expect_file "$WS/assets/third_party/pack_b/thing.txt" "thing"
	expect_same "$(trailer_of Game-base)" "$(main_head)" "Game-base"
	expect_same "$(trailer_of Art)" "$(art_head)" "Art"
	expect_same "$(backup_head)" "$(head_of "$WS")" "backup"
	expect_no_file "$WS/.git/studio/update"
	expect_no_file "$WS-staging/assets/third_party"
	expect_same "$(tr '\n' ',' < "$STUB_LOG")" \
		"staging import,staging check,staging start,workspace import,workspace start," "Godot runs"
	tool get-updates
	expect_says "already have the latest"

	# Art alone: no staging copy to check, but still recorded.
	: > "$STUB_LOG"
	push_art pack_c/more.txt "more"
	tool get-updates
	expect_ok "art alone"
	expect_same "$(tr '\n' ',' < "$STUB_LOG")" "workspace import,workspace start," "Godot runs"
	expect_same "$(trailer_of Art)" "$(art_head)" "Art"
}

case_updates_clash() {
	new_workspace
	echo 'rock = 2' > "$WS/scenes/island.tscn"
	tool checkpoint "My rock"
	merge_into_game scenes/island.tscn "rock = 9" "Their rock"
	local before art_before
	before="$(head_of "$WS")"
	art_before="$(art_head)"
	tool get-updates
	expect_refused "a clash"
	expect_says "clash"
	expect_says "scenes/island.tscn"
	expect_same "$(head_of "$WS")" "$before" "HEAD"
	expect_same "$(art_head)" "$art_before" "art"
	expect_file "$WS/scenes/island.tscn" "rock = 2"
	expect_same "$(git -C "$WS" status --porcelain)" "" "clean"
	expect_no_file "$WS/.git/studio/update"
}

# $1 the Godot run that goes wrong, $2 how.
expect_untouched_when() {
	local before art_before
	before="$(head_of "$WS")"
	art_before="$(art_head)"
	STUB_AT="$1" STUB_MODE="$2" tool get-updates
	expect_refused "$1 $2"
	expect_says "NOT UPDATED"
	expect_says "The full log:"
	expect_same "$(head_of "$WS")" "$before" "HEAD ($1 $2)"
	expect_same "$(art_head)" "$art_before" "art ($1 $2)"
	expect_file "$WS/scenes/sea.tscn" "wave = 1"
	expect_no_file "$WS/.git/studio/update"
}

case_updates_validation_fails() {
	new_workspace
	merge_into_game scenes/sea.tscn "wave = 2" "Bigger waves"
	push_art pack_b/thing.txt "thing"
	expect_untouched_when "staging import" script_error
	expect_untouched_when "staging check" fail
	expect_untouched_when "staging start" script_error

	local before
	before="$(head_of "$WS")"
	STUB_AT="staging start" STUB_MODE=save_a_file tool get-updates
	expect_refused "a file saved while preparing"
	expect_says "changed while the update was being prepared"
	expect_same "$(head_of "$WS")" "$before" "HEAD"
	expect_file "$WS/late.dlg" "saved while the update ran"

	# The staging copy is reused, and left over files there don't matter.
	echo junk > "$WS-staging/junk.txt"
	tool get-updates
	expect_ok "after the fixes"
	expect_file "$WS/scenes/sea.tscn" "wave = 2"
}

case_updates_validation_hangs() {
	new_workspace
	merge_into_game scenes/sea.tscn "wave = 2" "Bigger waves"
	local started=$SECONDS
	STUDIO_IMPORT_TIMEOUT=3 expect_untouched_when "staging import" hang
	expect_says "still running after 3 seconds"
	[ $((SECONDS - started)) -lt 45 ] || fail "the hang wasn't cut short"
}

case_updates_smoke_fails() {
	new_workspace
	echo 'rock = 2' > "$WS/scenes/island.tscn"
	merge_into_game scenes/sea.tscn "wave = 2" "Bigger waves"
	push_art pack_a/model.png.import "mode=2"
	push_art pack_b/thing.txt "thing"
	local art_before
	art_before="$(art_head)"
	STUB_AT="workspace start" STUB_MODE=script_error tool get-updates
	expect_refused "a failed smoke test"
	expect_says "THE UPDATE FAILED"
	expect_says "back as they were"
	expect_file "$WS/scenes/sea.tscn" "wave = 1"
	expect_file "$WS/scenes/island.tscn" "rock = 2"
	expect_no_file "$WS/generated.import"
	expect_same "$(git -C "$WS" log -1 --format=%s)" "Before updates" "HEAD"
	expect_same "$(git -C "$WS" status --porcelain)" "" "game clean"
	expect_same "$(art_head)" "$art_before" "art"
	expect_no_file "$WS/assets/third_party/pack_b/thing.txt"
	expect_file "$WS/assets/third_party/pack_a/model.png.import" "mode=0"
	expect_same "$(backup_head)" "$(head_of "$WS")" "backup"
	expect_no_file "$WS/.git/studio/update"

	tool get-updates
	expect_ok "the next try"
	expect_file "$WS/scenes/sea.tscn" "wave = 2"
	expect_file "$WS/assets/third_party/pack_b/thing.txt" "thing"
}

case_updates_art_edit_blocks() {
	new_workspace
	merge_into_game scenes/sea.tscn "wave = 2" "Bigger waves"
	push_art pack_a/model.txt "model 2"
	echo 'my own edit' > "$WS/assets/third_party/pack_a/model.txt"
	local art_before
	art_before="$(art_head)"
	tool get-updates
	expect_refused "art edits in the way"
	expect_says "your own art changes are in the way"
	expect_says "back as they were"
	expect_file "$WS/scenes/sea.tscn" "wave = 1"
	expect_same "$(art_head)" "$art_before" "art"
	expect_file "$WS/assets/third_party/pack_a/model.txt" "my own edit"
	expect_no_file "$WS/.git/studio/update"
}

case_updates_art_import_churn() {
	new_workspace
	# Godot rewrote an .import here, and the art update changes the same one.
	echo 'rewritten here' > "$WS/assets/third_party/pack_a/model.png.import"
	push_art pack_a/model.png.import "mode=2"
	STUB_AT="workspace start" STUB_MODE=script_error tool get-updates
	expect_refused "failed smoke test"
	expect_file "$WS/assets/third_party/pack_a/model.png.import" "rewritten here"
	tool get-updates
	expect_ok "churn doesn't block an update"
	expect_says "replaced 1 import-settings file(s)"
	grep -q 'rewritten here' "$WS"/.git/studio/art-imports-*/modified.patch \
		|| fail "no copy of the replaced .import"
	expect_same "$(trailer_of Art)" "$(art_head)" "Art"
	expect_same "$(sed -n 1p "$WS/assets/third_party/pack_a/model.png.import")" "mode=2" "import"
}

case_updates_godot_open() {
	new_workspace
	merge_into_game scenes/sea.tscn "wave = 2" "Bigger waves"
	echo 'rock = 2' > "$WS/scenes/island.tscn"
	local before
	before="$(head_of "$WS")"
	godot_is_open_on "$WS"
	tool get-updates
	expect_refused "get-updates with Godot open"
	expect_same "$(head_of "$WS")" "$before" "HEAD"
	expect_file "$WS/scenes/sea.tscn" "wave = 1"
	expect_same "$(cat "$STUB_LOG")" "" "no Godot runs"
}

case_updates_interrupted() {
	new_workspace
	merge_into_game scenes/sea.tscn "wave = 2" "Bigger waves"
	push_art pack_b/thing.txt "thing"
	local before art_before
	before="$(head_of "$WS")"
	art_before="$(art_head)"
	STUDIO_TEST_STOP_AFTER_APPLY=1 tool get-updates
	expect_refused "interrupted"
	expect_file "$WS/scenes/sea.tscn" "wave = 2"
	tool status
	expect_says "AN UPDATE WAS INTERRUPTED"
	expect_says "studio get-updates"
	tool checkpoint "No"
	expect_refused "checkpoint during an unfinished update"
	tool backup
	expect_refused "backup during an unfinished update"
	# Something saved on top of the half-done update is kept.
	echo 'saved since' > "$WS/since.dlg"
	echo 'rock = 7' > "$WS/scenes/island.tscn"
	tool get-updates
	expect_ok "putting back"
	expect_says "back as they were"
	expect_says "refs/studio/aside/"
	expect_same "$(head_of "$WS")" "$before" "HEAD"
	expect_same "$(art_head)" "$art_before" "art"
	expect_file "$WS/scenes/sea.tscn" "wave = 1"
	local ref
	ref="$(git -C "$WS" for-each-ref --format='%(refname)' refs/studio/aside | sed -n 1p)"
	expect_same "$(git -C "$WS" show "$ref:scenes/island.tscn")" "rock = 7" "kept aside"
	tool get-updates
	expect_ok "the update afterwards"
	expect_file "$WS/scenes/sea.tscn" "wave = 2"

	# Cut off partway through writing the files: they are new, HEAD is still old.
	merge_into_game data/line.dlg "twin: Morning." "A new line"
	before="$(head_of "$WS")"
	STUDIO_TEST_STOP_AFTER_APPLY=1 tool get-updates
	git -C "$WS" reset -q --soft "$before"
	tool get-updates
	expect_ok "putting back a half-applied update"
	expect_says "back as they were"
	expect_file "$WS/data/line.dlg" "twin: Evening."
	expect_same "$(git -C "$WS" status --porcelain)" "" "clean"
}

case_updates_replace_the_tool() {
	new_workspace
	# The update changes the very script that is running it.
	local newer
	newer="$(sed '2i # A newer studio.\n# With more lines, so everything after moves.' \
		"$CASE/game.git/../ws/tools/studio/studio.sh")"
	merge_into_game tools/studio/studio.sh "$newer" "Newer studio script"
	merge_into_game studio.cmd '@rem newer' "Newer studio.cmd"
	tool get-updates
	expect_ok "updating the tool itself"
	expect_says "Updated."
	expect_says "Newer studio script"
	grep -q 'A newer studio' "$WS/tools/studio/studio.sh" || fail "the script wasn't updated"
}

case_foreign_staging() {
	new_workspace
	merge_into_game scenes/sea.tscn "wave = 2" "Bigger waves"
	mkdir -p "$WS-staging"
	echo precious > "$WS-staging/precious.txt"
	tool get-updates
	expect_refused "a folder in the staging copy's place"
	expect_file "$WS-staging/precious.txt" "precious"
	expect_file "$WS/scenes/sea.tscn" "wave = 1"
}

case_rebuild() {
	new_workspace
	echo 'rock = 2' > "$WS/scenes/island.tscn"
	echo 'new' > "$WS/data/new.dlg"
	tool checkpoint "My island"
	local tree art_then
	tree="$(git -C "$WS" rev-parse 'HEAD^{tree}')"
	art_then="$(art_head)"
	# The art moves on after the checkpoint.
	push_art pack_b/thing.txt "thing"
	local first="$WS"
	WS="$CASE/rebuilt"
	tool setup "$WS" --from-backup "$CASE/backup.git"
	expect_ok rebuild
	expect_same "$(git -C "$WS" rev-parse 'HEAD^{tree}')" "$tree" "tree"
	expect_same "$(head_of "$WS")" "$(head_of "$first")" "history"
	expect_same "$(art_head)" "$art_then" "art revision"
	expect_no_file "$WS/assets/third_party/pack_b"
	tool status
	expect_says "Nothing has changed"
	tool get-updates
	expect_ok "updating the rebuilt workspace"
	expect_file "$WS/assets/third_party/pack_b/thing.txt" "thing"
}

case_publish_subset() {
	new_workspace
	echo 'rock = 5' > "$WS/scenes/island.tscn"
	echo 'wave = 7' > "$WS/scenes/sea.tscn"
	tool checkpoint "Two features"
	# Publishing takes one file whole onto the game's main.
	git -C "$CASE" clone -q "$CASE/game.git" publish
	git -C "$CASE/publish" fetch -q "$WS" studio
	git -C "$CASE/publish" checkout -q -b pr
	git -C "$CASE/publish" checkout -q FETCH_HEAD -- scenes/island.tscn
	commit_all "$CASE/publish" "Publish the rock"
	git -C "$CASE/publish" checkout -q main
	git -C "$CASE/publish" merge -q --no-ff pr -m "Merge pull request #2 from someone/pr" -m "The rock"
	git -C "$CASE/publish" push -q origin main
	tool get-updates
	expect_ok "receiving what was published"
	expect_file "$WS/scenes/island.tscn" "rock = 5"
	expect_file "$WS/scenes/sea.tscn" "wave = 7"
	expect_same "$(git -C "$WS" diff --name-only origin/main studio -- scenes)" \
		"scenes/sea.tscn" "what is still unpublished"
}


# ---- Run ---------------------------------------------------------------------

make_templates
if [ $# -gt 0 ]; then
	cases="$*"
else
	cases="$(declare -F | sed -n 's/^declare -f case_//p')"
fi
failed=0
total=0
for name in $cases; do
	CASE="$TMP/case/$name"
	mkdir -p "$CASE"
	total=$((total + 1))
	started=$SECONDS
	(
		cd "$CASE" || exit 1
		"case_$name"
	) || echo x >> "$CASE/failed"
	if [ -e "$CASE/failed" ]; then
		failed=$((failed + 1))
		echo "FAILED $name ($((SECONDS - started))s)"
	else
		echo "passed $name ($((SECONDS - started))s)"
	fi
done
echo "$total cases, $failed failed."
[ "$failed" -eq 0 ]
