#!/usr/bin/env bash
# Tests studio.sh on throwaway repositories in a temporary folder: bare ones
# stand in for GitHub (the game, the art and the backup), stubs stand in for
# Godot and curl, and a file stands in for the list of running processes.
#
# Usage (Git Bash):  tools/studio/test_studio.sh [case...]
set -uo pipefail
PATH="/usr/bin:$PATH"

REPO="$(cd "$(dirname "$0")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# Nothing from this machine's own Git setup (signing, logins, identity).
unset GIT_CONFIG_COUNT GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL
unset GIT_DIR GIT_WORK_TREE GIT_ASKPASS SSH_ASKPASS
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
		res://tools/story/check_problems.tscn) step=check ;;
		--quit-after) step=start; shift ;;
	esac
	shift
done
where=workspace
case "$folder" in *-staging) where=staging ;; esac
echo "$where $step" >> "$STUB_LOG"
# The check runs as a scene now, with the autoloads in place, so it prints
# its report and nothing else. It used to print a compile error for every
# game script naming an autoload, which studio.sh had to filter back out.
if [ "$where $step" = "staging start" ]; then
	# No art here: what uses it complains.
	echo 'ERROR: Resource file not found: res://assets/third_party/pack_a/model.glb (expected type: PackedScene)'
	echo 'ERROR: res://a.tscn:7 - Parse Error: [ext_resource] referenced non-existent resource at: res://assets/third_party/pack_a/model.glb.'
	echo 'ERROR: res://my things/m.tres:6 - Parse Error: [ext_resource] referenced non-existent resource at: res://assets/third_party/pack_a/tex.png.'
	echo 'ERROR: Failed loading resource: res://my things/m.tres.'
fi
[ "$step" = import ] || echo 'ERROR: 2 resources still in use at exit (run with --verbose for details).'
# A first import of the real art says this of models that lack a texture.
[ "$where $step" != "workspace import" ] || echo 'ERROR: Resource file not found: res:// (expected type: Texture2D)'
mode=pass
[ "${STUB_AT:-}" = "$where $step" ] && mode="${STUB_MODE:-pass}"
case $mode in
	fail) echo "something went wrong"; exit 1 ;;
	hang) exec sleep 60 ;;
	script_error) echo 'SCRIPT ERROR: Parse Error: Expected parameter name.'; exit 0 ;;
	line) printf '%s\n' "$STUB_LINE" ;;
	save_a_file) echo "saved while the update ran" > "${folder%-staging}/late.dlg" ;;
	change_scene) echo "wave = 99" > "$folder/scenes/sea.tscn" ;;
	stray_file) echo stray > "$folder/stray.txt" ;;
	change_art) echo changed > "$folder/assets/third_party/pack_a/model.txt" ;;
	open_godot) printf 'godot.exe --path %s --editor\n' "${folder%-staging}" > "$STUDIO_PROCESSES" ;;
	open_unclear_godot) echo 'godot.exe -e' > "$STUDIO_PROCESSES" ;;
	contend)
		# Others try the workspace while this update holds it.
		for tried in get-updates "checkpoint x" "go-back 1" backup status; do
			out="$(bash "$folder/tools/studio/studio.sh" $tried 2>&1)"
			printf '%s: exit %s\n%s\n' "${tried%% *}" "$?" "$out" >> "$STUB_LOG.contend"
		done
		;;
	kill)
		# The update is cut off dead: no tidying of any kind.
		for owner in "$folder"/.git/studio/lock/owner.*; do
			kill -9 "${owner##*.}"
		done
		exit 1
		;;
esac
# What a real import may leave behind: new files, and a rewritten art .import.
if [ "$where $step" = "workspace import" ]; then
	echo "made by the import" > "$folder/generated.import"
	echo "uid://made" > "$folder/generated.gd.uid"
	echo "rewritten by Godot" >> "$folder/assets/third_party/pack_a/model.png.import"
fi
[ "$step" = check ] && echo "Checked 1 dialogue files, 1 scripts and 1 scenes: 0 errors, 0 warnings."
exit 0
END
chmod +x "$TMP/godot_stub.sh"

cat > "$TMP/curl_stub.sh" << 'END'
#!/usr/bin/env bash
# Stands in for curl asking GitHub, without signing in, whether a repository can
# be read: answers with the status in $CURL_ANSWER, and notes what was asked.
echo "${!#}" >> "$CURL_LOG"
cat "$CURL_ANSWER"
END
chmod +x "$TMP/curl_stub.sh"

cat > "$TMP/editor_stub.sh" << 'END'
#!/usr/bin/env bash
# Stands in for tools/godot_ai/open_editor.sh: notes what it was asked to open,
# with which Godot, whether a studio command still held the workspace, and what
# the editor would read there.
locked=no
[ ! -d "$1/.git/studio/lock" ] || locked=yes
echo "opened $1 locked=$locked $(grep '^result=' "$1/.git/studio/last_update") godot=${GODOT_EDITOR:-default}" >> "$EDITOR_LOG"
exit "${EDITOR_CODE:-0}"
END
chmod +x "$TMP/editor_stub.sh"


# ---- Fixtures ----------------------------------------------------------------

commit_all() {
	git -C "$1" add -A && git -C "$1" commit -q -m "$2"
}

make_templates() {
	local game="$TMP/template/gamework" art="$TMP/template/artwork"
	mkdir -p "$game/scenes" "$game/data" "$game/tools/studio" "$game/tools/godot_ai" "$art/pack_a"
	printf '.godot/\nassets/third_party/\n' > "$game/.gitignore"
	cp "$REPO/.gitattributes" "$game/.gitattributes"
	cp "$REPO/studio.cmd" "$game/studio.cmd"
	cp "$REPO/tools/studio/studio.sh" "$game/tools/studio/studio.sh"
	cp "$REPO/tools/godot_ai/open_editor.sh" "$game/tools/godot_ai/open_editor.sh"
	printf 'config_version=5\n\n[autoload]\n\nGame="*res://game.gd"\n\n[debug]\n' > "$game/project.godot"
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

# A fresh game, art and backup for one case. The backup sits in a folder that
# stands in for https://github.com/.
fixtures() {
	HUB="$CASE/github"
	mkdir -p "$HUB/Adam-Higginson"
	if command -v cygpath > /dev/null 2>&1; then HUB="$(cygpath -m "$HUB")"; fi
	BACKUP="$HUB/Adam-Higginson/studio-backup.git"
	cp -r "$TMP/template/game.git" "$CASE/game.git"
	cp -r "$TMP/template/art.git" "$CASE/art.git"
	git init -q --bare "$BACKUP"
	: > "$CASE/processes.txt"
	echo 401 > "$CASE/visibility"
	export STUDIO_GAME_URL="$CASE/game.git" STUDIO_ART_URL="$CASE/art.git"
	export STUDIO_BACKUP_URL="$BACKUP" STUDIO_PROCESSES="$CASE/processes.txt"
	export STUDIO_GITHUB="$HUB/" STUDIO_CURL="$TMP/curl_stub.sh"
	export CURL_ANSWER="$CASE/visibility" CURL_LOG="$CASE/curl.log"
	export STUDIO_GODOT="$TMP/godot_stub.sh" STUB_LOG="$CASE/godot.log" STUB_AT="" STUB_MODE=pass
	export STUB_LINE=""
	export STUDIO_PIDS="$CASE/pids.txt" STUDIO_CLOSE_POLL=0.2 STUDIO_CLOSE_TIMEOUT=60
	export STUDIO_OPEN_EDITOR="$TMP/editor_stub.sh" EDITOR_LOG="$CASE/editor.log" EDITOR_CODE=0
	: > "$STUB_LOG"
	: > "$CURL_LOG"
	: > "$STUDIO_PIDS"
	: > "$EDITOR_LOG"
	WS="$CASE/ws"
}

new_workspace() {
	fixtures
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
	OUT="$(bash "$script" "$@" 2>&1 < /dev/null)"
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

expect_line() { grep -qxF -- "$1" <<< "$OUT" || fail "expected a line: $1"; }
expect_no_line() { ! grep -qE -- "$1" <<< "$OUT" || fail "expected no line like: $1"; }
# Nothing but "key=value" lines, for the editor, starting with the format.
expect_pairs_only() {
	[ "$(head -n 1 <<< "$OUT")" = "format=1" ] || fail "the first line should be format=1"
	! grep -qvE '^[a-z_]+=' <<< "$OUT" || fail "a line that isn't key=value"
}
# The keys printed are the keys in the sample the GDScript parser is tested on.
expect_keys_of() {
	local sample="$REPO/tests/scripts/workspace/fixtures/$1" got want
	got="$(grep -oE '^[a-z_]+=' <<< "$OUT" | LC_ALL=C sort -u)"
	want="$(grep -oE '^[a-z_]+=' "$sample" | LC_ALL=C sort -u)"
	[ "$got" = "$want" ] || fail "keys differ from $1: got $(echo $got) want $(echo $want)"
}
expect_opened() {
	grep -qE "^opened .*/ws locked=no result=$1 " "$EDITOR_LOG" \
		|| fail "the editor should have been opened with result=$1: $(cat "$EDITOR_LOG")"
	[ "$(wc -l < "$EDITOR_LOG")" -eq 1 ] || fail "the editor was opened more than once"
}
expect_not_opened() { [ ! -s "$EDITOR_LOG" ] || fail "no editor should have been opened: $(cat "$EDITOR_LOG")"; }
expect_report() {
	grep -qx "result=$1" "$WS/.git/studio/last_update" 2> /dev/null \
		|| fail "last_update should say result=$1: $(cat "$WS/.git/studio/last_update" 2> /dev/null)"
}

# A process that looks like a studio command, holding the workspace's lock.
hold_lock() {
	bash -c 'sleep 60; :' x/studio.sh > /dev/null 2>&1 &
	HOLDER=$!
	mkdir -p "$WS/.git/studio/lock"
	: > "$WS/.git/studio/lock/owner.$HOLDER"
}
drop_lock() {
	kill "$HOLDER" 2> /dev/null
	wait "$HOLDER" 2> /dev/null || true
	rm -rf "$WS/.git/studio/lock"
}

# Everything a look must leave alone: files, the index and every ref of the game
# and the art, but for the ref updates-waiting keeps for itself.
fingerprint() {
	local repo
	for repo in "$WS" "$WS/assets/third_party"; do
		git -C "$repo" for-each-ref | grep -v 'refs/studio/waiting'
		git -C "$repo" rev-parse HEAD
		cksum < "$repo/.git/index"
		[ ! -e "$repo/.git/FETCH_HEAD" ] || cksum < "$repo/.git/FETCH_HEAD"
	done
	git -C "$WS" --no-optional-locks status --porcelain --untracked-files=all
}

head_of() { git -C "$1" rev-parse HEAD; }
art_head() { git -C "$WS/assets/third_party" rev-parse HEAD; }
main_head() { git -C "$CASE/game.git" rev-parse main; }
backup_head() { git -C "$BACKUP" rev-parse studio; }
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
	tool setup "$CASE/third" --backup "$HUB/Adam-Higginson/nowhere.git"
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

	# A window whose project can't be told stops anything that rewrites files.
	local line
	for line in '"C:\Godot\godot.exe" -e' 'C:\Godot\godot.exe --path . --editor' 'godot.exe'; do
		printf '%s\n' "$line" > "$CASE/processes.txt"
		tool get-updates
		expect_refused "$line"
		expect_says "isn't clear which project"
		tool go-back 1
		expect_refused "go-back, $line"
	done
	tool checkpoint "With an unclear Godot"
	expect_ok "checkpoint with an unclear Godot"
	expect_says "may have the workspace open"
	# Headless checks run with "--path .", and the Project Manager says what it is.
	for line in '"C:\Godot\godot_console.exe" --headless --path . --quit-after 300' \
			'C:\Godot\godot.exe --project-manager' 'C:\Godot\godot.exe -p' \
			'godot.exe --path C:/elsewhere --editor -- --path .'; do
		printf '%s\n' "$line" > "$CASE/processes.txt"
		tool get-updates
		expect_ok "$line"
	done
	# The project file named instead of the folder.
	local folder="$WS"
	if command -v cygpath > /dev/null 2>&1; then folder="$(cygpath -m "$folder")"; fi
	printf 'C:\\Godot\\godot.exe "%s/project.godot" -e\n' "$folder" > "$CASE/processes.txt"
	tool get-updates
	expect_refused "project.godot named"
	expect_says "Godot has the workspace open"
}

case_backup_failure() {
	new_workspace
	git -C "$WS" remote set-url backup "$HUB/Adam-Higginson/nowhere.git"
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
	git -C "$WS" remote set-url backup "$BACKUP"
	tool backup
	expect_ok "backup"
	expect_same "$(backup_head)" "$(head_of "$WS")" "backup"

	# A backup that has moved elsewhere is never overwritten.
	git clone -q -b studio "$BACKUP" "$CASE/other"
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
	git -C "$WS" config credential.helper '!f() { echo username=stub-account; echo password=hush; }; f'
	echo 'rock = 2' > "$WS/scenes/island.tscn"
	tool checkpoint "Who pushed"
	expect_says "GitHub account that pushed: stub-account"
	expect_silent_on "hush"
}

# Nothing is sent anywhere but a private repository of the user's own.
case_backup_destination() {
	fixtures
	local owner="$HUB/Adam-Higginson"
	echo 200 > "$CASE/visibility"
	tool setup "$WS"
	expect_refused "setup with a public backup"
	expect_says "PUBLIC"
	echo 000 > "$CASE/visibility"
	tool setup "$WS"
	expect_refused "setup when GitHub can't be asked"
	expect_says "couldn't be checked"
	echo 401 > "$CASE/visibility"
	local url
	for url in "$owner/salt-and-ember.git" "git@github.com:Adam-Higginson/salt-and-ember" \
			"https://someone@github.com/adam-higginson/Salt-And-Ember.git/"; do
		tool setup "$WS" --backup "$url"
		expect_refused "$url"
		expect_says "the public game itself"
	done
	# By the name it had before, too: GitHub still sends that address to it.
	for url in "$owner/salt-and-ember-assets.git" "$owner/restaurant-assets.git"; do
		tool setup "$WS" --backup "$url"
		expect_refused "$url"
		expect_says "the art repository"
	done
	for url in "$HUB/somebody-else/studio-backup.git" "$CASE/game.git" \
			"https://evil.invalid/@github.com/Adam-Higginson/studio-backup.git"; do
		tool setup "$WS" --backup "$url"
		expect_refused "$url"
		expect_says "isn't one of Adam-Higginson's repositories"
	done
	expect_no_file "$WS"

	tool setup "$WS"
	expect_ok "setup with a private backup"
	grep -qF "Adam-Higginson/studio-backup.git/info/refs" "$CURL_LOG" || fail "the backup wasn't asked about"
	local sent
	sent="$(backup_head)"
	# Asked again before every push. The checkpoint is saved either way.
	echo 200 > "$CASE/visibility"
	echo 'rock = 2' > "$WS/scenes/island.tscn"
	tool checkpoint "Made public"
	expect_ok "a checkpoint with a public backup"
	expect_says "NOT BACKED UP"
	expect_says "PUBLIC"
	echo 000 > "$CASE/visibility"
	echo 'rock = 3' > "$WS/scenes/island.tscn"
	tool checkpoint "No network"
	expect_ok "a checkpoint with no network"
	expect_says "NOT BACKED UP"
	tool backup
	expect_refused "backup with no network"
	expect_same "$(backup_head)" "$sent" "something was sent"
	expect_same "$(trailer_of Game-base)" "$(main_head)" "the checkpoint"
	echo 401 > "$CASE/visibility"

	# Pointed at the public game by the ways Git has of rewriting an address.
	cp -r "$CASE/game.git" "$owner/salt-and-ember.git"
	git -C "$WS" config remote.backup.pushurl "$owner/salt-and-ember.git"
	tool backup
	expect_refused "pushurl at the game"
	expect_says "the public game itself"
	git -C "$WS" config --unset remote.backup.pushurl
	git -C "$WS" config "url.$owner/salt-and-ember.git.pushInsteadOf" "$BACKUP"
	tool backup
	expect_refused "pushInsteadOf the game"
	expect_says "the public game itself"
	git -C "$owner/salt-and-ember.git" rev-parse -q --verify studio > /dev/null && fail "the game got a branch"
	git -C "$WS" config --unset "url.$owner/salt-and-ember.git.pushInsteadOf"
	tool backup
	expect_ok "the private backup again"
	expect_same "$(backup_head)" "$(head_of "$WS")" "backup"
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
	# Only what Godot wrote itself is left over, and it is said.
	expect_says "Godot wrote 2 .import or .uid file(s)"
	expect_same "$(git -C "$WS" status --porcelain | tr '\n' ',')" \
		"?? generated.gd.uid,?? generated.import," "what the update left"
	expect_no_file "$WS/.git/studio/lock"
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

	# Resources that don't load, and a compile error that isn't the checker's noise.
	STUB_LINE='ERROR: Resource file not found: res://scenes/gone.glb (expected type: PackedScene)' \
		expect_untouched_when "staging import" line
	STUB_LINE='ERROR: Failed loading resource: res://data/broken.tres.' \
		expect_untouched_when "staging start" line
	STUB_LINE='ERROR: res://a.tscn:7 - Parse Error: [ext_resource] referenced non-existent resource at: res://scenes/gone.tscn.' \
		expect_untouched_when "staging start" line
	STUB_LINE='SCRIPT ERROR: Compile Error: Identifier not found: Wave' \
		expect_untouched_when "staging check" line
	STUB_LINE='ERROR: Failed to load script "res://scripts/a.gd" with error "Compilation failed".' \
		expect_untouched_when "staging check" line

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

	# With the art there, a missing art file is a failure too.
	STUB_LINE='ERROR: Resource file not found: res://assets/third_party/pack_a/model.glb (expected type: PackedScene)' \
		STUB_AT="workspace start" STUB_MODE=line tool get-updates
	expect_refused "art missing with the art there"
	expect_file "$WS/scenes/sea.tscn" "wave = 1"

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

case_updates_verify_the_result() {
	new_workspace
	echo 'rock = 2' > "$WS/scenes/island.tscn"
	merge_into_game scenes/sea.tscn "wave = 2" "Bigger waves"
	push_art pack_b/thing.txt "thing"
	local mode art_before
	art_before="$(art_head)"
	for mode in change_scene stray_file; do
		STUB_AT="workspace start" STUB_MODE=$mode tool get-updates
		expect_refused "$mode"
		expect_says "Game files changed while it was being checked"
		expect_says "back as they were"
		expect_file "$WS/scenes/sea.tscn" "wave = 1"
		expect_file "$WS/scenes/island.tscn" "rock = 2"
		expect_no_file "$WS/stray.txt"
		expect_same "$(art_head)" "$art_before" "art ($mode)"
		expect_no_file "$WS/.git/studio/update"
	done
	# An art file changed meanwhile is never thrown away, so this needs a person.
	STUB_AT="workspace start" STUB_MODE=change_art tool get-updates
	expect_refused "change_art"
	expect_says "Art files changed while it was being checked"
	expect_says "COULD NOT put back the art"
	expect_file "$WS/assets/third_party/pack_a/model.txt" "changed"
	tool status
	expect_says "AN UPDATE WAS INTERRUPTED"
}

case_lock_contention() {
	new_workspace
	merge_into_game scenes/sea.tscn "wave = 2" "Bigger waves"
	push_art pack_b/thing.txt "thing"
	STUB_AT="workspace import" STUB_MODE=contend tool get-updates
	expect_ok "an update with others trying meanwhile"
	expect_says "Updated."
	expect_file "$WS/scenes/sea.tscn" "wave = 2"
	expect_no_file "$WS/.git/studio/lock"
	OUT="$(cat "$STUB_LOG.contend")"
	local tried
	for tried in get-updates checkpoint go-back backup; do
		expect_says "$tried: exit 1"
	done
	expect_says "Another studio command is running"
	expect_says "A studio command is running in this workspace now"
	expect_silent_on "Putting things back"
	expect_silent_on "AN UPDATE WAS INTERRUPTED"
}

case_lock_after_a_kill() {
	new_workspace
	merge_into_game scenes/sea.tscn "wave = 2" "Bigger waves"
	push_art pack_b/thing.txt "thing"
	local before art_before
	before="$(head_of "$WS")"
	art_before="$(art_head)"
	STUB_AT="workspace import" STUB_MODE=kill tool get-updates
	expect_refused "a killed update"
	ls "$WS"/.git/studio/lock/owner.* > /dev/null 2>&1 || fail "the lock should have been left"
	expect_file "$WS/scenes/sea.tscn" "wave = 2"
	tool status
	expect_says "AN UPDATE WAS INTERRUPTED"
	tool get-updates
	expect_ok "putting back after a kill"
	expect_says "back as they were"
	expect_same "$(head_of "$WS")" "$before" "HEAD"
	expect_same "$(art_head)" "$art_before" "art"
	expect_no_file "$WS/.git/studio/lock"

	# A process number now used by something else doesn't hold the lock.
	sleep 60 > /dev/null 2>&1 &
	local other=$!
	mkdir -p "$WS/.git/studio/lock"
	: > "$WS/.git/studio/lock/owner.$other"
	tool checkpoint "Past an old lock"
	expect_ok "a lock left by a number someone else has"
	expect_no_file "$WS/.git/studio/lock"
	kill "$other" 2> /dev/null
	wait "$other" 2> /dev/null || true
}

case_import_recovery() {
	new_workspace
	echo 'rewritten here' > "$WS/assets/third_party/pack_a/model.png.import"
	push_art pack_a/model.png.import "mode=2"
	STUDIO_TEST_STOP_AFTER_APPLY=1 tool get-updates
	expect_refused "interrupted"
	echo 'not a patch' > "$WS/.git/studio/art-aside/modified.patch"
	tool get-updates
	expect_ok "putting back when the patch won't apply"
	expect_says "could be put back"
	expect_says "kept in"
	grep -q 'not a patch' "$WS"/.git/studio/art-imports-*/modified.patch \
		|| fail "what was set aside was thrown away"
	expect_no_file "$WS/.git/studio/art-aside"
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
	tool setup "$WS" --from-backup "$BACKUP"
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


# ---- For the editor (#350) ---------------------------------------------------

case_status_plain() {
	new_workspace
	tool status --plain
	expect_ok "status --plain"
	expect_pairs_only
	local line
	for line in running=no on_studio_branch=yes git_unfinished=no interrupted_update=no \
			interrupted_go_back=no changed=0 scenes_changed=no "checkpoint_message=Workspace set up" \
			has_backup=yes not_backed_up=0 art_changes=0 art_moved=no art_unpushed=no; do
		expect_line "$line"
	done
	grep -qE '^checkpoint_time=[0-9]+$' <<< "$OUT" || fail "checkpoint_time"

	echo 'twin: Night.' > "$WS/data/line.dlg"
	tool status --plain
	expect_line "changed=1"
	expect_line "scenes_changed=no"
	expect_line "file=M data/line.dlg"

	echo 'rock = 2' > "$WS/scenes/island.tscn"
	echo 'new' > "$WS/data/my new line.dlg"
	git -C "$WS" mv scenes/sea.tscn scenes/ocean.tscn
	echo gate > "$WS/assets/third_party/gate.glb"
	tool status --plain
	expect_line "changed=4"
	expect_line "scenes_changed=yes"
	expect_line "file=?? data/my new line.dlg"
	expect_line "file=R scenes/ocean.tscn"
	expect_line "art_changes=1"

	# A message is one value, whatever it holds. Unbacked checkpoints are counted.
	git -C "$WS" remote set-url backup "$HUB/Adam-Higginson/nowhere.git"
	tool checkpoint 'size = 2 "big" *'
	tool status --plain
	expect_line 'checkpoint_message=size = 2 "big" *'
	expect_line "changed=0"
	expect_line "not_backed_up=1"

	# A rich state, for the sample's keys.
	echo 'rock = 3' > "$WS/scenes/island.tscn"
	git -C "$WS" rev-parse HEAD > "$WS/.git/studio/goback"
	git -C "$WS" rev-parse HEAD > "$WS/.git/MERGE_HEAD"
	tool status --plain
	expect_line "interrupted_go_back=yes"
	expect_line "go_back_number=1"
	expect_line "git_unfinished=yes"
	expect_keys_of studio_status_plain.txt
	rm "$WS/.git/studio/goback" "$WS/.git/MERGE_HEAD"

	git -C "$WS" update-ref -d refs/remotes/backup/studio
	tool status --plain
	expect_line "has_backup=no"
	expect_line "not_backed_up=2"

	git -C "$WS" checkout -q -b elsewhere
	tool status --plain
	expect_line "on_studio_branch=no"

	tool status --plane
	expect_refused "an unknown option"
}

case_status_plain_interrupted_and_busy() {
	new_workspace
	merge_into_game scenes/sea.tscn "wave = 2" "Bigger waves"
	STUDIO_TEST_STOP_AFTER_APPLY=1 tool get-updates
	tool status --plain
	expect_ok "status after an interrupted update"
	expect_line "interrupted_update=yes"

	# While a command runs, its half-done work isn't reported.
	hold_lock
	tool status --plain
	expect_ok "status while busy"
	expect_same "$OUT" "$(printf 'format=1\nrunning=yes')" "busy"
	drop_lock
	tool status --plain
	expect_line "running=no"
}

# It is polled, so it must never touch the index or get in a command's way.
case_status_plain_only_looks() {
	new_workspace
	echo 'rock = 2' > "$WS/scenes/island.tscn"
	touch -d '2001-01-01' "$WS/scenes/sea.tscn" "$WS/assets/third_party/pack_a/model.txt"
	local before
	before="$(fingerprint)"
	tool status --plain
	expect_ok "status --plain"
	expect_same "$(fingerprint)" "$before" "something changed"
	expect_no_file "$WS/.git/studio/lock"
	# Another Git command's lock on the index doesn't stop it either.
	: > "$WS/.git/index.lock"
	tool status --plain
	expect_ok "status with the index locked"
	expect_line "changed=1"
	rm "$WS/.git/index.lock"
}

case_updates_waiting() {
	new_workspace
	local before
	before="$(fingerprint)"
	tool updates-waiting
	expect_ok "updates-waiting"
	expect_pairs_only
	expect_line "running=no"
	expect_line "checked=yes"
	expect_line "waiting=0"
	expect_line "art_checked=yes"
	expect_line "art_waiting=no"
	expect_same "$(fingerprint)" "$before" "something changed"

	merge_into_game scenes/sea.tscn "wave = 2" "Bigger waves"
	merge_into_game data/line.dlg "twin: Morning." "A new line"
	push_art pack_b/thing.txt "thing"
	echo 'rock = 2' > "$WS/scenes/island.tscn"
	before="$(fingerprint)"
	tool updates-waiting
	expect_line "waiting=2"
	expect_line "change=A new line"
	expect_line "change=Bigger waves"
	expect_line "art_waiting=yes"
	expect_keys_of studio_updates_waiting.txt
	expect_same "$(fingerprint)" "$before" "something changed"
	expect_file "$WS/scenes/sea.tscn" "wave = 1"
	expect_file "$WS/scenes/island.tscn" "rock = 2"

	tool get-updates
	expect_ok "the update afterwards"
	tool updates-waiting
	expect_line "waiting=0"
	expect_line "art_waiting=no"

	# Art of the user's own that isn't sent yet isn't art waiting to come in.
	echo gate > "$WS/assets/third_party/gate.glb"
	commit_all "$WS/assets/third_party" "My gate"
	tool updates-waiting
	expect_line "art_waiting=no"

	hold_lock
	tool updates-waiting
	expect_same "$OUT" "$(printf 'format=1\nrunning=yes')" "busy"
	drop_lock
}

case_updates_waiting_offline() {
	new_workspace
	merge_into_game scenes/sea.tscn "wave = 2" "Bigger waves"
	git -C "$WS" remote set-url origin "$CASE/nowhere.git"
	git -C "$WS/assets/third_party" remote set-url origin "$CASE/nowhere-art.git"
	local before
	before="$(fingerprint)"
	tool updates-waiting
	expect_ok "offline"
	expect_pairs_only
	expect_line "checked=no"
	expect_line "art_checked=no"
	expect_no_line '^waiting='
	expect_same "$(fingerprint)" "$before" "something changed"

	# A connection that never answers is given up on.
	git -C "$WS" config protocol.ext.allow always
	git -C "$WS" remote set-url origin "ext::sleep 40"
	local started=$SECONDS
	STUDIO_FETCH_TIMEOUT=2 tool updates-waiting
	expect_ok "a hung connection"
	expect_line "checked=no"
	[ $((SECONDS - started)) -lt 30 ] || fail "it waited $((SECONDS - started)) seconds"

	git clone -q "$CASE/game.git" "$CASE/plain"
	OUT="$(bash "$CASE/plain/tools/studio/studio.sh" updates-waiting 2>&1)"
	CODE=$?
	expect_refused "updates-waiting in a plain clone"
}

case_checkpoint_from_editor() {
	new_workspace
	echo 'rock = 2' > "$WS/scenes/island.tscn"
	godot_is_open_on "$WS"
	tool checkpoint --from-editor "Moved the rock"
	expect_ok "a checkpoint from the editor"
	expect_pairs_only
	expect_line "result=ok"
	expect_line "message=Moved the rock"
	expect_line "files=1"
	expect_line "backed_up=yes"
	expect_line "art_changes=0"
	expect_line "text=Checkpoint saved: Moved the rock"
	expect_silent_on "Godot is open"
	expect_keys_of studio_checkpoint.txt
	expect_same "$(backup_head)" "$(head_of "$WS")" "backup"
	expect_no_file "$WS/.git/studio/lock"
	echo 'godot.exe -e' > "$CASE/processes.txt"
	tool checkpoint --from-editor "Unclear Godot"
	expect_silent_on "may have the workspace open"

	# From a file, so that nothing in it is changed on the way.
	local message='Say "hi" to * and @all, 100% {a,b} \ café'
	printf '%s\n' "$message" > "$CASE/message.txt"
	tool checkpoint --from-editor --message-file "$CASE/message.txt"
	expect_ok "a message from a file"
	expect_line "message=$message"
	expect_same "$(git -C "$WS" log -1 --format=%s)" "$message" "the message"
	printf 'Two\r\nlines\n' > "$CASE/message.txt"
	tool checkpoint --from-editor --message-file "$CASE/message.txt"
	expect_same "$(git -C "$WS" log -1 --format=%s)" "Two  lines" "one line"
	expect_same "$(trailer_of Game-base)" "$(main_head)" "Game-base"

	# Saved, though not backed up.
	git -C "$WS" remote set-url backup "$HUB/Adam-Higginson/nowhere.git"
	echo gate > "$WS/assets/third_party/gate.glb"
	tool checkpoint --from-editor "Offline"
	expect_ok "a checkpoint whose backup fails"
	expect_line "result=ok"
	expect_line "backed_up=no"
	expect_line "art_changes=1"
	expect_says "text=NOT BACKED UP"
}

# Every refusal "checkpoint" has, it still has for the editor.
case_checkpoint_from_editor_refusals() {
	new_workspace
	local before
	echo 'rock = 2' > "$WS/scenes/island.tscn"

	refused() {
		expect_refused "$1"
		expect_pairs_only
		expect_line "result=refused"
		expect_line "reason=$1"
		grep -q '^text=' <<< "$OUT" || fail "$1: nothing said in words"
		expect_same "$(head_of "$WS")" "$before" "HEAD ($1)"
	}
	before="$(head_of "$WS")"

	tool checkpoint --from-editor ""
	refused no_message
	tool checkpoint --from-editor
	refused no_message
	tool checkpoint --from-editor --message-file "$CASE/not-there.txt"
	refused no_message

	truncate -s 51M "$WS/scenes/huge.bin"
	tool checkpoint --from-editor "Too big"
	refused big_files
	expect_says "text=  scenes/huge.bin"
	rm "$WS/scenes/huge.bin"

	git -C "$WS" rev-parse HEAD > "$WS/.git/MERGE_HEAD"
	tool checkpoint --from-editor "x"
	refused git_unfinished
	rm "$WS/.git/MERGE_HEAD"

	git -C "$WS" checkout -q -b elsewhere
	tool checkpoint --from-editor "x"
	refused wrong_branch
	git -C "$WS" checkout -q studio

	: > "$WS/.git/studio/update"
	tool checkpoint --from-editor "x"
	refused update_interrupted
	rm "$WS/.git/studio/update"

	hold_lock
	tool checkpoint --from-editor "x"
	refused locked
	drop_lock

	mv "$WS/assets/third_party/.git" "$CASE/art-git"
	tool checkpoint --from-editor "x"
	refused no_art_copy
	mv "$CASE/art-git" "$WS/assets/third_party/.git"

	git clone -q "$CASE/game.git" "$CASE/plain"
	OUT="$(bash "$CASE/plain/tools/studio/studio.sh" checkpoint --from-editor x 2>&1)"
	CODE=$?
	expect_refused "a plain clone"
	expect_line "result=refused"
	expect_line "reason=not_a_workspace"
	expect_no_file "$CASE/plain/.git/studio"

	# Something unforeseen is reported too, and saves nothing.
	: > "$WS/.git/index.lock"
	tool checkpoint --from-editor "x"
	expect_refused "the index locked"
	expect_line "result=failed"
	expect_says "index.lock"
	expect_same "$(head_of "$WS")" "$before" "HEAD"
	expect_no_file "$WS/.git/studio/lock"
	rm "$WS/.git/index.lock"
	expect_file "$WS/scenes/island.tscn" "rock = 2"
}

# Godot open on the workspace, as editor process 4242, closing after a moment.
editor_closes_soon() {
	godot_is_open_on "$WS"
	echo 4242 > "$STUDIO_PIDS"
	(
		sleep 2
		: > "$CASE/processes.txt"
		sleep 1
		: > "$STUDIO_PIDS"
	) &
}

case_reopen() {
	new_workspace
	merge_into_game scenes/sea.tscn "wave = 2" "Bigger waves"
	push_art pack_b/thing.txt "thing"
	editor_closes_soon
	tool get-updates --reopen --editor-pid 4242 --editor-exe "$CASE/my godot.exe"
	wait
	expect_ok "update and reopen"
	expect_says "Waiting for Godot to close..."
	expect_says "Updated to the latest game and art."
	expect_file "$WS/scenes/sea.tscn" "wave = 2"
	expect_file "$WS/assets/third_party/pack_b/thing.txt" "thing"
	expect_opened updated
	grep -qE 'godot=.*my godot\.exe$' "$EDITOR_LOG" || fail "the editor's own Godot: $(cat "$EDITOR_LOG")"
	expect_report updated
	expect_no_file "$WS/.git/studio/lock"
	OUT="$(cat "$WS/.git/studio/last_update")"
	expect_pairs_only
	expect_line "summary=Updated to the latest game and art."
	expect_line "text=  - Bigger waves"
	expect_keys_of studio_last_update.txt

	: > "$EDITOR_LOG"
	tool get-updates --reopen
	expect_ok "nothing to update"
	expect_opened up_to_date
	expect_report up_to_date
}

# Nothing is touched, and no second editor is opened, until Godot has closed.
case_reopen_waits() {
	new_workspace
	merge_into_game scenes/sea.tscn "wave = 2" "Bigger waves"
	local before
	before="$(head_of "$WS")"
	nothing_happened() {
		expect_refused "$1"
		expect_report timed_out
		expect_not_opened
		expect_same "$(head_of "$WS")" "$before" "HEAD ($1)"
		expect_file "$WS/scenes/sea.tscn" "wave = 1"
		expect_same "$(cat "$STUB_LOG")" "" "no Godot runs ($1)"
		expect_no_file "$WS/.git/studio/lock"
	}
	export STUDIO_CLOSE_TIMEOUT=2
	godot_is_open_on "$WS"
	tool get-updates --reopen
	nothing_happened "still open"
	# Godot looks closed, but the editor that asked is still there.
	: > "$CASE/processes.txt"
	echo 4242 > "$STUDIO_PIDS"
	tool get-updates --reopen --editor-pid 4242
	nothing_happened "its process still there"
	: > "$STUDIO_PIDS"
	echo 'godot.exe -e' > "$CASE/processes.txt"
	tool get-updates --reopen --editor-pid 4242
	nothing_happened "an unclear Godot"
	expect_says "Close every"
	# The report says why: not that Godot didn't close.
	grep -q '^summary=A Godot was running that may have had the workspace open' \
		"$WS/.git/studio/last_update" || fail "the report should say why"
}

case_reopen_refused() {
	new_workspace
	merge_into_game scenes/sea.tscn "wave = 2" "Bigger waves"

	not_updated() {
		expect_refused "$1"
		expect_report not_updated
		expect_opened not_updated
		expect_file "$WS/scenes/sea.tscn" "wave = $2"
		expect_no_file "$WS/.git/studio/update"
		expect_no_file "$WS/.git/studio/lock"
		: > "$EDITOR_LOG"
	}
	STUB_AT="staging check" STUB_MODE=fail tool get-updates --reopen
	not_updated "failed in the staging copy" 1
	expect_says "NOT UPDATED"
	STUB_AT="workspace start" STUB_MODE=script_error tool get-updates --reopen
	not_updated "failed in the workspace" 1
	expect_says "back as they were"

	# A plain command failing partway must stop the update, as it does without
	# --reopen: here, before anything is applied.
	mkdir "$WS/.git/studio/update-art"
	tool get-updates --reopen
	rmdir "$WS/.git/studio/update-art"
	not_updated "a command failing partway" 1

	echo 'wave = 9' > "$WS/scenes/sea.tscn"
	tool get-updates --reopen
	not_updated "a clash" 9
	expect_says "clash"
}

# The user opens Godot again while the update runs.
case_reopen_godot_opened_meanwhile() {
	new_workspace
	merge_into_game scenes/sea.tscn "wave = 2" "Bigger waves"
	STUB_AT="staging start" STUB_MODE=open_godot tool get-updates --reopen
	expect_refused "opened while preparing"
	expect_report not_updated
	expect_not_opened
	expect_file "$WS/scenes/sea.tscn" "wave = 1"
	expect_says "already has the workspace open"

	: > "$CASE/processes.txt"
	STUB_AT="workspace start" STUB_MODE=open_godot tool get-updates --reopen
	expect_ok "opened after applying"
	expect_report updated
	expect_not_opened

	: > "$CASE/processes.txt"
	merge_into_game data/line.dlg "twin: Morning." "A new line"
	STUB_AT="workspace start" STUB_MODE=open_unclear_godot tool get-updates --reopen
	expect_ok "an unclear Godot after applying"
	expect_report updated
	expect_not_opened
	expect_says "Godot wasn't opened again"
}

case_reopen_interrupted() {
	new_workspace
	merge_into_game scenes/sea.tscn "wave = 2" "Bigger waves"
	local before
	before="$(head_of "$WS")"
	# Left half done: no editor is opened on it.
	STUDIO_TEST_STOP_AFTER_APPLY=1 tool get-updates --reopen
	expect_refused "interrupted"
	expect_report unfinished
	expect_not_opened
	tool status --plain
	expect_line "interrupted_update=yes"

	tool get-updates --reopen
	expect_ok "putting it back"
	expect_report put_back
	expect_opened put_back
	expect_same "$(head_of "$WS")" "$before" "HEAD"
	expect_file "$WS/scenes/sea.tscn" "wave = 1"

	# It can't be put back: that needs a person, not an editor.
	: > "$EDITOR_LOG"
	STUB_AT="workspace start" STUB_MODE=change_art tool get-updates --reopen
	expect_refused "can't be put back"
	expect_says "COULD NOT put back"
	expect_report unfinished
	expect_not_opened
}

case_reopen_refuses_early() {
	new_workspace
	merge_into_game scenes/sea.tscn "wave = 2" "Bigger waves"
	hold_lock
	tool get-updates --reopen
	expect_refused "while another command runs"
	expect_says "Another studio command is running"
	expect_no_file "$WS/.git/studio/last_update"
	expect_not_opened
	drop_lock

	local args
	for args in "--reopen --editor-pid x" "--reopen --editor-pid" "--reopen --editor-exe" \
			"--reopen --bogus" "--bogus"; do
		# shellcheck disable=SC2086
		tool get-updates $args
		expect_refused "$args"
		expect_file "$WS/scenes/sea.tscn" "wave = 1"
	done
	expect_not_opened

	git clone -q "$CASE/game.git" "$CASE/plain"
	OUT="$(bash "$CASE/plain/tools/studio/studio.sh" get-updates --reopen 2>&1 < /dev/null)"
	CODE=$?
	expect_refused "a plain clone"
	expect_not_opened
}

case_reopen_replaces_the_tool() {
	new_workspace
	# The update changes the very script that will go on to open the editor.
	local newer
	newer="$(sed '2i # A newer studio.\n# With more lines, so everything after moves.' \
		"$WS/tools/studio/studio.sh")"
	merge_into_game tools/studio/studio.sh "$newer" "Newer studio script"
	tool get-updates --reopen
	expect_ok "updating the tool itself"
	expect_opened updated
	expect_report updated
	grep -q 'A newer studio' "$WS/tools/studio/studio.sh" || fail "the script wasn't updated"
	expect_no_file "$WS/.git/studio/lock"
}

case_reopen_editor_fails() {
	new_workspace
	EDITOR_CODE=1 tool get-updates --reopen
	expect_ok "an editor that won't open"
	expect_says "Open your workspace in Godot yourself"
	expect_report up_to_date
}

# Through the real tools/godot_ai/open_editor.sh, with Windows Explorer stubbed.
case_reopen_uses_open_editor() {
	new_workspace
	mkdir -p "$CASE/bin"
	printf '#!/usr/bin/env bash\nbat="$1"\ncommand -v cygpath > /dev/null && bat="$(cygpath -u "$1")"\ncat "$bat" >> "$EDITOR_LOG"\n' \
		> "$CASE/bin/explorer.exe"
	command -v cygpath > /dev/null 2>&1 || printf '#!/bin/sh\necho "$2"\n' > "$CASE/bin/cygpath"
	chmod +x "$CASE/bin"/*
	unset STUDIO_OPEN_EDITOR
	PATH="$CASE/bin:$PATH" tool get-updates --reopen
	expect_ok "reopening"
	grep -q 'start "" ".*godot.exe" --path ".*ws" -e' "$EDITOR_LOG" \
		|| fail "Godot wasn't started on the workspace: $(cat "$EDITOR_LOG")"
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
