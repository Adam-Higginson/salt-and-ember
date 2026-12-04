#!/usr/bin/env bash
# The creative workspace's commands (#344). The workspace is the user's own
# clone of the game, with the art, where they open Godot. Underneath it is
# plain Git. The user's guide is "Your workspace" in
# docs/working-in-the-editor.md.
#
# Usage (PowerShell, in the workspace folder: .\studio <command>):
#   studio setup <folder> [--from-backup <url>] [--backup <url>]
#   studio checkpoint "message"
#   studio checkpoints
#   studio go-back <number> [file]
#   studio get-updates
#   studio status
#   studio backup
#
# For the editor workspace (#350), which runs this and never Git:
#   studio status --plain
#   studio updates-waiting
#   studio checkpoint --from-editor ("message" | --message-file <file>)
#   studio get-updates --reopen [--editor-pid <n>] [--editor-exe <path>]
# What the first three print, and what the last writes to
# .git/studio/last_update, is "key=value" lines, starting with format=1.
# scripts/workspace/studio_status.gd reads them.
#
# Every command but setup works on the clone this script is in, and refuses to
# run anywhere that setup didn't make (git config studio.home).
#
# test_studio.sh stands in for the real things with environment variables:
# STUDIO_GAME_URL, STUDIO_ART_URL, STUDIO_BACKUP_URL, STUDIO_GITHUB (a folder
# for https://github.com/), STUDIO_CURL, STUDIO_GODOT, STUDIO_PROCESSES (a file
# of Godot command lines), STUDIO_PIDS (a file of running process numbers),
# STUDIO_OPEN_EDITOR (run instead of tools/godot_ai/open_editor.sh),
# STUDIO_IMPORT_TIMEOUT, STUDIO_CHECK_TIMEOUT, STUDIO_START_TIMEOUT,
# STUDIO_FETCH_TIMEOUT, STUDIO_CLOSE_TIMEOUT, STUDIO_CLOSE_POLL and
# STUDIO_TEST_STOP_AFTER_APPLY.
#
# Careful when changing it: "set -e" is off inside a function called from an
# "if", "&&" or "||", so functions that change anything are called plainly.
# And get-updates can replace this very file while it runs: that's safe only
# because everything is in functions and the last line is "main; exit".
set -euo pipefail

# Windows has its own timeout and sort, which are not the ones meant here.
PATH="/usr/bin:$PATH"

# GitHub warns at 50 MB and refuses 100 MB, and one refused file would block
# every later backup.
readonly BIGGEST_FILE=$((50 * 1024 * 1024))

GAME_URL="${STUDIO_GAME_URL:-https://github.com/Adam-Higginson/salt-and-ember.git}"
ART_URL="${STUDIO_ART_URL:-https://github.com/Adam-Higginson/restaurant-assets.git}"
BACKUP_URL="${STUDIO_BACKUP_URL:-https://github.com/Adam-Higginson/salt-and-ember-studio-backup.git}"
GITHUB="${STUDIO_GITHUB:-https://github.com/}"
CURL="${STUDIO_CURL:-curl}"
GODOT="${STUDIO_GODOT:-C:/Godot/godot_console.exe}"
# The backup must be a private repository of this account, and neither of these.
readonly OWNER="Adam-Higginson"
readonly GAME_REPO="salt-and-ember"
readonly ART_REPO="restaurant-assets"
# Lines that mean a script or a resource didn't load. Godot exits with 0 even
# then, so its output is all there is.
readonly FAILURE_LINES='SCRIPT ERROR|SHADER ERROR|Parse Error|^ERROR: (Resource file not found|Failed loading resource|Failed to load resource|Failed to load script|Failed to create an autoload|Failed to instantiate|Cannot open file|Error importing|No loader found for resource)'
# Seconds. A first import of all the art took about two minutes.
IMPORT_TIMEOUT="${STUDIO_IMPORT_TIMEOUT:-900}"
CHECK_TIMEOUT="${STUDIO_CHECK_TIMEOUT:-300}"
START_TIMEOUT="${STUDIO_START_TIMEOUT:-300}"
# Seconds updates-waiting waits for GitHub before giving up.
FETCH_TIMEOUT="${STUDIO_FETCH_TIMEOUT:-20}"
# Seconds get-updates --reopen waits for Godot to close, and between looks.
CLOSE_TIMEOUT="${STUDIO_CLOSE_TIMEOUT:-300}"
CLOSE_POLL="${STUDIO_CLOSE_POLL:-1}"

SELF="${BASH_SOURCE[0]//\\//}"
WS="$(cd "$(dirname "$SELF")/../.." && pwd)"
STATE="$WS/.git/studio"

# Whether this command holds the lock.
LOCKED=no
# A function to run as the command ends, however it ends, given the exit code.
AT_EXIT=""
# Why a command refused, as one word for the editor.
REASON=""


# ---- Small helpers -----------------------------------------------------------

say() { printf '%s\n' "$*"; }
die() {
	printf '%s\n' "$*" >&2
	exit 1
}
g() { git -C "$WS" -c core.quotePath=false -c core.safecrlf=false "$@"; }
art() { git -C "$WS/assets/third_party" -c core.quotePath=false "$@"; }
# A path as the user would write it.
shown() { if command -v cygpath > /dev/null 2>&1; then cygpath -w "$1"; else printf '%s' "$1"; fi; }
real() { (cd "$1" 2> /dev/null && pwd -P); }
indented() { sed '/./s/^/  /'; }
# One "key=value" line for the editor. A value is always kept to one line.
pair() {
	local value="${2//$'\r'/}"
	printf '%s=%s\n' "$1" "${value//$'\n'/ }"
}
# A "key=value" line for every line read.
pairs() {
	local line
	while IFS= read -r line || [ -n "$line" ]; do pair "$1" "$line"; done
}
yes_if() { if "$@"; then echo yes; else echo no; fi; }

# Set as the EXIT trap, so it runs however the command ends.
finish() {
	local code=$?
	set +e
	[ "$LOCKED" != yes ] || release_lock
	[ -z "$AT_EXIT" ] || "$AT_EXIT" "$code"
}

# Lower case with forward slashes, for comparing Windows paths.
plain_path() {
	local p="$1"
	if command -v cygpath > /dev/null 2>&1; then p="$(cygpath -m "$p")"; fi
	p="${p//\\//}"
	p="${p%/}"
	printf '%s' "${p,,}"
}


# ---- Where we may run --------------------------------------------------------

require_workspace() {
	# .git is a folder only in the workspace itself: the staging copy shares
	# its settings but has a .git file.
	if [ ! -d "$WS/.git" ] \
			|| [ "$(git -C "$WS" config --local --bool studio.home 2> /dev/null || true)" != true ]; then
		REASON=not_a_workspace
		die "$(shown "$WS") isn't a studio workspace, so nothing was done.
Run this in the folder that 'studio setup' made."
	fi
	if [ ! -e "$WS/assets/third_party/.git" ]; then
		REASON=no_art_copy
		die "assets/third_party isn't a copy of the art repository: ask Claude."
	fi
	mkdir -p "$STATE"
}

on_studio_branch() { [ "$(g symbolic-ref -q --short HEAD || true)" = studio ]; }
half_done_git() { [ -e "$WS/.git/MERGE_HEAD" ] || [ -d "$WS/.git/rebase-merge" ]; }

require_branch() {
	if ! on_studio_branch; then
		REASON=wrong_branch
		die "The workspace isn't on its 'studio' branch. Nothing was done: ask Claude."
	fi
	if half_done_git; then
		REASON=git_unfinished
		die "Someone left a Git merge or rebase half done here. Nothing was done: ask Claude."
	fi
}

require_no_unfinished_update() {
	[ -e "$STATE/update" ] || return 0
	REASON=update_interrupted
	die "An update was interrupted before it had been checked, so nothing was done.
Run  .\\studio status  to see how to put things back."
}


# ---- One command at a time ---------------------------------------------------

# The lock is a folder holding one file, owner.<process number>.
lock_owner() {
	local file
	for file in "$STATE"/lock/owner.*; do
		if [ -e "$file" ]; then
			printf '%s' "${file##*.}"
			return 0
		fi
	done
}

# Is process $1 still a running studio command? Numbers get used again, so what
# it is running is checked too.
studio_running() {
	local line
	kill -0 "$1" 2> /dev/null || return 1
	line="$(tr '\0' ' ' 2> /dev/null < "/proc/$1/cmdline")" || return 0
	case "$line " in
		*[/\\[:space:]]studio.sh[[:space:]]*) return 0 ;;
	esac
	return 1
}

release_lock() {
	rm -f "$STATE/lock/owner.$$"
	rmdir "$STATE/lock" 2> /dev/null || true
	LOCKED=no
}

# Is a studio command running in this workspace now?
command_running() {
	local owner
	owner="$(lock_owner)"
	[ -n "$owner" ] && studio_running "$owner"
}

# Held until the command ends, however it ends. A command that was killed leaves
# it behind, and the next one takes it over.
take_lock() {
	local new="$STATE/lock.$$" owner
	mkdir -p "$new"
	: > "$new/owner.$$"
	# Renaming onto a held lock fails, and only one command can rename a dead
	# owner's file, so two can't both get it.
	if ! mv -T "$new" "$STATE/lock" 2> /dev/null; then
		rm -rf "$new"
		owner="$(lock_owner)"
		if [ "$owner" != "$$" ]; then
			if [ -z "$owner" ] || studio_running "$owner" \
					|| ! mv "$STATE/lock/owner.$owner" "$STATE/lock/owner.$$" 2> /dev/null; then
				REASON=locked
				die "Another studio command is running in this workspace, so nothing was done.
Wait for it to finish, then try again. (If you are sure none is, delete
$(shown "$STATE/lock") )"
			fi
		fi
	fi
	LOCKED=yes
}


# ---- Is Godot open? ----------------------------------------------------------

godot_command_lines() {
	if [ -n "${STUDIO_PROCESSES:-}" ]; then
		cat "$STUDIO_PROCESSES"
	else
		# Windows hides some processes' command lines. Those give their name alone,
		# which counts as a Godot whose project can't be told.
		powershell.exe -NoProfile -NonInteractive -Command "\$ErrorActionPreference = 'Stop'; Get-CimInstance Win32_Process -Filter \"Name like 'godot%' and Name <> 'godot-ai.exe'\" | ForEach-Object { if (\$_.CommandLine) { \$_.CommandLine } else { \$_.Name } }"
	fi
}

# 0: a Godot has folder $1 open. 1: none has. 2: couldn't find out. 3: one is
# running and what it has open can't be told.
# The Project Manager starts an editor with "--path C:/folder --editor", and
# tools/godot_ai/open_editor.sh with --path "C:\folder" -e.
godot_open() {
	local want lines line project unclear=no
	local quoted=' --path +"([^"]*)"' bare=' --path +([^ "]+)'
	local quoted_file=' "([^"]*)/project\.godot"' bare_file=' ([^ "]+)/project\.godot '
	want="$(plain_path "$1")"
	lines="$(godot_command_lines 2> /dev/null)" || return 2
	while IFS= read -r line; do
		line="${line//$'\r'/}"
		[ -n "$line" ] || continue
		line="${line//\\//}"
		line=" ${line,,} "
		# After " -- " come the game's own arguments, not Godot's.
		line="${line%% -- *} "
		project=""
		if [[ $line =~ $quoted ]] || [[ $line =~ $bare ]] \
				|| [[ $line =~ $quoted_file ]] || [[ $line =~ $bare_file ]]; then
			project="${BASH_REMATCH[1]%/}"
		fi
		case "$project" in
			"$want" | "$want"/*) return 0 ;;
			[a-z]:* | /*) ;; # Another folder.
			*)
				# Only a window someone could be working in matters: every headless
				# check runs with "--path .", and the Project Manager says what it is.
				case "$line" in
					*" --headless "* | *" --project-manager "* | *" -p "*) ;;
					*) unclear=yes ;;
				esac
				;;
		esac
	done <<< "$lines"
	[ $unclear = no ] || return 3
	return 1
}

refuse_if_godot_open() {
	local found=0
	godot_open "$WS" || found=$?
	case $found in
		0) die "Godot has the workspace open, so nothing was done.
Save what you want to keep, close Godot, then $1 again." ;;
		2) die "Couldn't check whether Godot is open, so nothing was done." ;;
		3) die "A Godot is running and it isn't clear which project it has open (it wasn't
started with a project's full path; a Project Manager window can be like that).
Nothing was done. Save your work, close every Godot window, then $1 again." ;;
	esac
}


# ---- The art -----------------------------------------------------------------

# Art files that are new or changed and in no art revision. Godot rewrites
# .import files by itself, so those don't count.
art_changes() {
	local all
	all="$(art status --porcelain --untracked-files=all)"
	printf '%s\n' "$all" | grep -v '\.import"\{0,1\}$' || true
}

# Changed art files that are tracked, apart from .import files.
art_tracked_changes() {
	local all
	all="$(art status --porcelain --untracked-files=no)"
	printf '%s\n' "$all" | grep -v '\.import"\{0,1\}$' || true
}

warn_art() {
	local changes
	changes="$(art_changes)"
	ART_UNSAVED="$(printf '%s' "$changes" | grep -c '' || true)"
	if [ -n "$changes" ]; then
		say "Note: $(printf '%s\n' "$changes" | wc -l | tr -d ' ') new or changed art files are in NO checkpoint. Art belongs to the art"
		say "repository: ask Claude to back it up."
		printf '%s\n' "$changes" | sed -n '1,8p' | indented
	fi
	if art_unpushed; then
		say "Note: the art's revision isn't in restaurant-assets yet, so a rebuild couldn't fetch it."
	fi
}

# Is the art's revision one restaurant-assets doesn't have yet?
art_unpushed() { ! art merge-base --is-ancestor HEAD '@{upstream}' 2> /dev/null; }

# Of a sorted list of folders, only those whose parents aren't listed.
topmost() {
	awk 'NF { p = $0; while (sub(/\/[^\/]*$/, "", p)) if (p in seen) next; seen[$0] = 1; print }'
}

# What differs between art revisions $1 (older) and $2.
art_summary() {
	local before after added removed
	before="$(art ls-tree -r -d --name-only "$1" | LC_ALL=C sort)"
	after="$(art ls-tree -r -d --name-only "$2" | LC_ALL=C sort)"
	added="$(LC_ALL=C comm -13 <(printf '%s\n' "$before") <(printf '%s\n' "$after") | topmost)"
	removed="$(LC_ALL=C comm -23 <(printf '%s\n' "$before") <(printf '%s\n' "$after") | topmost)"
	say "  $(art diff --name-only "$1" "$2" | wc -l | tr -d ' ') art files differ."
	if [ -n "$added" ]; then
		say "  Folders added:"
		printf '%s\n' "$added" | sed -n '1,15p' | sed 's/^/    /'
	fi
	if [ -n "$removed" ]; then
		say "  Folders removed:"
		printf '%s\n' "$removed" | sed -n '1,15p' | sed 's/^/    /'
	fi
}


# ---- Checkpoints -------------------------------------------------------------

# A trailer ("Art: <sha>") of commit $1.
trailer() { g log -1 --format="%(trailers:key=$2,valueonly,separator=%x2C)" "$1"; }

# The newest of the game's commits that the workspace has merged.
game_base() { g merge-base studio refs/remotes/origin/main; }

# Checkpoints, newest first, so the first line is number 1.
checkpoint_shas() {
	g log --first-parent --grep='^Game-base: ' \
		--format='%H %(trailers:key=Game-base,valueonly,separator=%x2C)' studio \
		| awk 'NF > 1 { print $1 }'
}

# Commits what is staged, even if that's nothing, as a checkpoint.
commit_checkpoint() {
	local base rev changed=no
	base="$(game_base)"
	rev="$(art rev-parse HEAD)"
	[ -z "$(art_changes)" ] || changed=yes
	g commit -q --allow-empty -m "$1" -m "Game-base: $base
Art: $rev
Art-changed: $changed" || {
		REASON=git_failed
		die "Git couldn't make the checkpoint (see above). Your files are untouched."
	}
}

refuse_big_files() {
	local entry path big=""
	while IFS= read -r -d '' entry; do
		path="${entry:3}"
		case "${entry:0:2}" in
			*R* | *C*) IFS= read -r -d '' _ || true ;;
		esac
		if [ -f "$WS/$path" ] && [ "$(stat -c %s "$WS/$path")" -gt "$BIGGEST_FILE" ]; then
			big+="  $path"$'\n'
		fi
	done < <(g status --porcelain -z --untracked-files=all)
	[ -n "$big" ] || return 0
	REASON=big_files
	die "Nothing was saved. These files are over 50 MB, and GitHub would refuse the backup:
${big}Move them out of the project (big art belongs in the art folder), then try again."
}

# Saves everything that isn't ignored. Sets SAVED to no if nothing had changed.
save_checkpoint() {
	refuse_big_files
	g add -A
	SAVED=yes
	if g diff --cached --quiet && [ -n "$(trailer studio Game-base)" ] \
			&& [ "$(trailer studio Art)" = "$(art rev-parse HEAD)" ]; then
		SAVED=no
		return 0
	fi
	commit_checkpoint "$1"
}


# ---- The backup --------------------------------------------------------------

# Only a private repository of the user's own gets the checkpoints. Sets WHY_NOT
# to why the address $1 isn't one, or to nothing.
check_destination() {
	local url="$1" path="" repo code
	WHY_NOT="it isn't one of $OWNER's repositories on GitHub"
	case "$url" in
		"$GITHUB"*) path="${url#"$GITHUB"}" ;;
		https://*@github.com/*)
			path="${url#https://}"
			case "${path%%/*}" in
				*@github.com) path="${path#*/}" ;;
				*) return 0 ;;
			esac
			;;
		git@github.com:*) path="${url#git@github.com:}" ;;
		ssh://git@github.com/*) path="${url#ssh://git@github.com/}" ;;
		*) return 0 ;;
	esac
	path="${path,,}"
	path="${path%/}"
	path="${path%.git}"
	[[ $path =~ ^${OWNER,,}/([a-z0-9._-]+)$ ]] || return 0
	repo="${BASH_REMATCH[1]}"
	case "$repo" in
		"$GAME_REPO") WHY_NOT="that is the public game itself" ;;
		"$ART_REPO") WHY_NOT="that is the art repository" ;;
		*)
			# Asked without signing in: a public repository answers 200, any other 401.
			code="$("$CURL" -q -s -o /dev/null --max-time 20 -w '%{http_code}' \
				"$GITHUB$OWNER/$repo.git/info/refs?service=git-upload-pack")" || true
			case "$code" in
				401) WHY_NOT="" ;;
				200) WHY_NOT="it is PUBLIC: anyone could read it" ;;
				*) WHY_NOT="it couldn't be checked that it is private (is GitHub reachable?)" ;;
			esac
			;;
	esac
}

# The GitHub account Git signs in as, if the backup is on GitHub.
pushed_account() {
	local url name="" user=""
	url="$(g remote get-url --push backup 2> /dev/null || true)"
	case "$url" in
		"$GITHUB"*) ;;
		https://*@github.com/*)
			name="${url#https://}"
			name="${name%%@*}"
			;;
		*) return 0 ;;
	esac
	# Only the name is kept: sed drops the line holding the secret.
	user="$({
		printf 'protocol=https\nhost=github.com\n'
		[ -z "$name" ] || printf 'username=%s\n' "$name"
		printf '\n'
	} | GIT_TERMINAL_PROMPT=0 GIT_ASKPASS="" GCM_INTERACTIVE=never git -C "$WS" credential fill 2> /dev/null \
		| sed -n 's/^username=//p')" || user=""
	case "$user" in
		"" | x-access-token | oauth2 | PersonalAccessToken) user="not known" ;;
	esac
	printf '%s' "$user"
}

# Sends the checkpoints to the backup. A failure is reported, never fatal, and
# nothing is ever forced. Sets PUSHED.
push_backup() {
	local out account
	PUSHED=no
	# Asked of the address Git would really push to, every time.
	check_destination "$(g remote get-url --push --all backup 2> /dev/null || true)"
	if [ -n "$WHY_NOT" ]; then
		say "NOT BACKED UP: it's saved in the workspace, but nothing was sent, because"
		say "$WHY_NOT."
		say "The next checkpoint (or  .\\studio backup ) tries again. If it says this again, ask Claude."
		return 0
	fi
	if out="$(GIT_TERMINAL_PROMPT=0 git -C "$WS" push backup studio:studio 2>&1)"; then
		PUSHED=yes
		account="$(pushed_account)"
		say "Backed up.${account:+ GitHub account that pushed: $account}"
		return 0
	fi
	say "NOT BACKED UP: it's saved in the workspace, but sending it to the backup failed:"
	printf '%s\n' "$out" | tail -n 5 | indented
	case "$out" in
		*rejected*) say "The backup has checkpoints this workspace doesn't. Ask Claude." ;;
		*) say "The next checkpoint (or  .\\studio backup ) tries again." ;;
	esac
}


# ---- Running Godot -----------------------------------------------------------

# The first line of log $3, from a run on folder $4, that means it failed.
first_problem() {
	local where="$1" step="$2" log="$3" folder="$4" lines names
	lines="$(grep -E "$FAILURE_LINES" "$log" | tr -d '\r' || true)"
	if [ "$step" = import ]; then
		# A third-party model naming a texture it hasn't got asks for the empty path
		# "res://". A first import of the art prints dozens of these.
		lines="$(printf '%s\n' "$lines" \
			| grep -vxE 'ERROR: Resource file not found: res:// \(expected type: [A-Za-z0-9]+\)' || true)"
	fi
	if [ "$step" = check ]; then
		# The checker runs as a lone script, where autoload names don't compile: a
		# healthy game prints exactly these.
		names="$(tr -d '\r' < "$folder/project.godot" \
			| sed -n '/^\[autoload\]$/,/^\[[a-z0-9_]*\]$/ s/^\([A-Za-z_][A-Za-z0-9_]*\)=.*/\1/p' \
			| paste -sd '|' -)"
		lines="$(printf '%s\n' "$lines" | grep -vxE "SCRIPT ERROR: Compile Error: (Identifier not found: (${names:-no autoloads})|Failed to compile depended scripts\.)|ERROR: Failed to load script \"res://tools/story/check_problems\.gd\" with error \"Compilation failed\"\." || true)"
	fi
	if [ "$where" = staging ]; then
		# There is no art there, as in CI. Excused: a missing art file, and the
		# resource that uses it failing to load because of that.
		lines="$(printf '%s\n' "$lines" | awk '
			/^ERROR: .*:[0-9]+ - Parse Error: \[ext_resource\] referenced non-existent resource at: res:\/\/assets\/third_party\// {
				user = $0
				sub(/^ERROR: /, "", user)
				sub(/:[0-9]+ - Parse Error: .*/, "", user)
				uses_art[user] = 1
				next
			}
			/^ERROR: (Resource file not found|Failed loading resource|No loader found for resource): res:\/\/assets\/third_party\// { next }
			/^ERROR: Cannot open file .res:\/\/assets\/third_party\// { next }
			/^ERROR: Failed loading resource: / {
				name = $0
				sub(/^ERROR: Failed loading resource: /, "", name)
				sub(/\.$/, "", name)
				if (name in uses_art) next
			}
			{ print }')"
	fi
	printf '%s\n' "$lines" | awk 'NF && !found { print; found = 1 }'
}

# run_godot <staging|workspace> <import|check|start> <folder> <seconds> <args>...
# Sets FAILURE to why it failed, or to nothing.
run_godot() {
	local where="$1" step="$2" folder="$3" limit="$4" code=0 why="" log
	shift 4
	mkdir -p "$STATE/logs"
	log="$STATE/logs/$where-$step.log"
	if command -v cygpath > /dev/null 2>&1; then folder="$(cygpath -m "$folder")"; fi
	say "  Godot $step ($where)..."
	# godot_console.exe takes the Godot it started down with it.
	timeout -k 10 "$limit" "$GODOT" --headless --path "$folder" "$@" > "$log" 2>&1 || code=$?
	if [ $code -eq 124 ] || [ $code -eq 137 ]; then
		why="it was still running after $limit seconds, so it was stopped"
	elif [ $code -ne 0 ]; then
		why="it ended with exit code $code"
		if [ "$step" = check ]; then
			why="the story checker found problems: $(grep -m 1 '^ERROR *\[' "$log" || true)"
		fi
	else
		why="$(first_problem "$where" "$step" "$log" "$folder")"
		if [ -z "$why" ] && [ "$step" = check ] && ! grep -q '^Checked ' "$log"; then
			why="the story checker didn't finish"
		fi
	fi
	FAILURE=""
	[ "$where" != staging ] || where="staging copy"
	[ -z "$why" ] || FAILURE="Godot's $step in the $where failed: $why
The full log: $(shown "$log")"
}


# ---- Updates: the staging copy -----------------------------------------------

is_our_staging() {
	local top common
	top="$(git -C "$1" rev-parse --show-toplevel 2> /dev/null)" || return 1
	common="$(git -C "$1" rev-parse --path-format=absolute --git-common-dir 2> /dev/null)" || return 1
	[ "$(real "$top")" = "$(real "$1")" ] && [ "$(real "$common")" = "$(real "$WS/.git")" ]
}

stop_if_staging_failed() {
	[ -z "$FAILURE" ] || die "NOT UPDATED. $FAILURE
Your workspace is untouched. If the line names a file of yours, fix it and try again; if not, ask Claude."
}

# Merges the game's main into a copy of commit $1, records it with art revision
# $2 and checks it, without touching the workspace. Sets NEW_GAME.
prepare_in_staging() {
	local staging="$WS-staging" out files changed=no main
	say "Preparing the update in $(shown "$staging") (your workspace isn't touched yet)..."
	if [ -e "$staging" ]; then
		# Everything below empties this folder, so be sure what it is.
		is_our_staging "$staging" || die "$(shown "$staging") isn't this workspace's staging copy.
Nothing was changed: move that folder away and try again."
		git -C "$staging" merge --abort > /dev/null 2>&1 || true
		git -C "$staging" reset -q --hard
		git -C "$staging" checkout -q --detach "$1"
		# No -x: the ignored .godot folder is the import cache, and is kept.
		git -C "$staging" clean -qfd
	else
		g worktree prune
		g worktree add -q --detach "$staging" "$1"
	fi
	main="$(g rev-parse refs/remotes/origin/main)"
	if ! out="$(git -C "$staging" merge -q --no-ff --no-commit "$main" 2>&1)"; then
		files="$(git -C "$staging" -c core.quotePath=false diff --name-only --diff-filter=U)"
		git -C "$staging" merge --abort > /dev/null 2>&1 || true
		[ -n "$files" ] || die "NOT UPDATED: Git couldn't merge. Your workspace is untouched.
$out"
		die "NOT UPDATED: the game's changes clash with yours. Your workspace is untouched.
Both you and the game changed:
$(printf '%s\n' "$files" | indented)
Ask Claude to help bring them together."
	fi
	[ -z "$(art_changes)" ] || changed=yes
	git -C "$staging" commit -q -m "Got updates from the game" -m "Game-base: $main
Art: $2
Art-changed: $changed" || die "NOT UPDATED: Git couldn't record the update. Your workspace is untouched."
	NEW_GAME="$(git -C "$staging" rev-parse HEAD)"

	run_godot staging import "$staging" "$IMPORT_TIMEOUT" --import
	stop_if_staging_failed
	run_godot staging check "$staging" "$CHECK_TIMEOUT" --script res://tools/story/check_problems.gd
	stop_if_staging_failed
	run_godot staging start "$staging" "$START_TIMEOUT" --quit-after 300
	stop_if_staging_failed
}


# ---- Updates: applying and putting back --------------------------------------

state_value() { sed -n "s/^$1=//p" "$STATE/update"; }

# Moves what was set aside somewhere it stays. Sets KEPT to where.
keep_set_aside() {
	KEPT="$STATE/art-imports-$(date +%Y%m%d-%H%M%S)-$$-$RANDOM"
	mv "$STATE/art-aside" "$KEPT"
}

# Godot rewrites .import files as it runs. Where an art update changes one that
# was rewritten here, set ours aside so it doesn't block the update.
set_aside_art_imports() {
	local aside="$STATE/art-aside" incoming mine file
	local -a edited=()
	# Left over from an update that was cut off: never thrown away.
	if [ -n "$(find "$aside" -type f 2> /dev/null || true)" ]; then
		keep_set_aside
		say "(Import settings set aside earlier are kept in $(shown "$KEPT").)"
	fi
	rm -rf "$aside"
	mkdir -p "$aside/new"
	incoming="$(art diff --name-only --no-renames "$1" "$2" | grep '\.import$' | LC_ALL=C sort || true)"
	[ -n "$incoming" ] || return 0
	mine="$(art diff --name-only --no-renames | LC_ALL=C sort)"
	while IFS= read -r file; do
		[ -z "$file" ] || edited+=(":(literal)$file")
	done < <(LC_ALL=C comm -12 <(printf '%s\n' "$incoming") <(printf '%s\n' "$mine"))
	if [ ${#edited[@]} -gt 0 ]; then
		art diff --binary --no-textconv --no-ext-diff --src-prefix=a/ --dst-prefix=b/ \
			-- "${edited[@]}" > "$aside/modified.patch"
		art checkout -q -- "${edited[@]}"
	fi
	mine="$(art ls-files --others --exclude-standard | LC_ALL=C sort)"
	while IFS= read -r file; do
		[ -n "$file" ] || continue
		mkdir -p "$aside/new/$(dirname "$file")"
		mv "$WS/assets/third_party/$file" "$aside/new/$file"
	done < <(LC_ALL=C comm -12 <(printf '%s\n' "$incoming") <(printf '%s\n' "$mine"))
}

# Before the art goes back from $2 to $1: drop what the failed update's own
# import wrote about the files that came in with it.
discard_update_imports() {
	local changed mine file
	changed="$(art diff --name-only --no-renames "$1" "$2" | grep '\.import$' | LC_ALL=C sort || true)"
	mine="$(art diff --name-only --no-renames | LC_ALL=C sort)"
	while IFS= read -r file; do
		[ -z "$file" ] || art checkout -q -- ":(literal)$file"
	done < <(LC_ALL=C comm -12 <(printf '%s\n' "$changed") <(printf '%s\n' "$mine"))
	changed="$(art diff --name-only --no-renames --diff-filter=A "$1" "$2" \
		| awk '{ print $0 ".import"; print $0 ".uid" }' | LC_ALL=C sort)"
	mine="$(art ls-files --others --exclude-standard | LC_ALL=C sort)"
	while IFS= read -r file; do
		[ -z "$file" ] || rm -f "$WS/assets/third_party/$file"
	done < <(LC_ALL=C comm -12 <(printf '%s\n' "$changed") <(printf '%s\n' "$mine"))
}

restore_art_imports() {
	local aside="$STATE/art-aside" file failed=no
	[ -d "$aside" ] || return 0
	if [ -s "$aside/modified.patch" ]; then
		art apply "$aside/modified.patch" > /dev/null 2>&1 || failed=yes
	fi
	while IFS= read -r file; do
		mkdir -p "$WS/assets/third_party/$(dirname "$file")" \
			&& mv -f "$aside/new/$file" "$WS/assets/third_party/$file" || failed=yes
	done < <(cd "$aside/new" 2> /dev/null && find . -type f | sed 's/^\.\///')
	if [ $failed = yes ]; then
		keep_set_aside
		say "NOT all of the art's .import files could be put back. What was set aside is kept in"
		say "$(shown "$KEPT")"
	else
		rm -rf "$aside"
	fi
}

# After a good update ours have been replaced by the update's. A copy is kept:
# someone may have changed an import setting on purpose.
keep_art_imports() {
	local aside="$STATE/art-aside" count
	[ -d "$aside" ] || return 0
	count="$({ cat "$aside/modified.patch" 2> /dev/null || true; } | grep -c '^diff --git ' || true)"
	count=$((count + $(find "$aside/new" -type f | wc -l)))
	if [ "$count" -eq 0 ]; then
		rm -rf "$aside"
		return 0
	fi
	keep_set_aside
	say "The art update replaced $count import-settings file(s) that were changed here."
	say "The old ones are kept in $(shown "$KEPT")."
}

# Keeps a copy of anything uncommitted before it is undone, so a file saved
# during a failed update is never lost.
keep_aside() {
	local index="$STATE/aside.index" tree commit ref
	[ -n "$(g status --porcelain --untracked-files=all)" ] || return 0
	rm -f "$index"
	GIT_INDEX_FILE="$index" git -C "$WS" read-tree HEAD
	GIT_INDEX_FILE="$index" g add -A
	tree="$(GIT_INDEX_FILE="$index" git -C "$WS" write-tree)"
	commit="$(g commit-tree "$tree" -p HEAD -m "Kept aside while undoing an update")"
	ref="refs/studio/aside/$(date +%Y%m%d-%H%M%S)-$$"
	g update-ref "$ref" "$commit"
	rm -f "$index"
	say "(Files that changed during the update are kept in $ref.)"
}

# Puts the game and the art back as the state file says, then checks they are.
put_back() {
	local pre_game pre_art problem=""
	pre_game="$(state_value pre_game)"
	pre_art="$(state_value pre_art)"
	[ -n "$pre_game" ] && [ -n "$pre_art" ] \
		|| die "The note of what to go back to ($STATE/update) is damaged: ask Claude."
	keep_aside
	# Everything from before the update is in a checkpoint, nothing of the update
	# has been pushed, and keep_aside holds what is here now. So the folder can
	# be put back exactly, even from a half-applied update.
	g reset -q --hard "$pre_game" || true
	g clean -qfd -e /assets/third_party/ || true
	if [ "$(art rev-parse HEAD)" != "$pre_art" ]; then
		discard_update_imports "$pre_art" "$(art rev-parse HEAD)"
		# --keep, never --hard: the art may hold work that is nowhere else.
		art reset -q --keep "$pre_art" || true
	fi
	restore_art_imports

	[ "$(g rev-parse studio)" = "$pre_game" ] && [ -z "$(g status --porcelain --untracked-files=all)" ] \
		|| problem="the game"
	[ "$(art rev-parse HEAD)" = "$pre_art" ] \
		&& [ "$(art_tracked_changes)" = "$(cat "$STATE/update-art")" ] \
		|| problem="${problem:+$problem and }the art"
	[ -z "$problem" ] || die "COULD NOT put back $problem. Don't carry on working: ask Claude.
Before the update the game was at $pre_game and the art at $pre_art."
	rm -f "$STATE/update" "$STATE/update-art"
	say "The game and the art are back as they were before the update."
}

fail_update() {
	say "THE UPDATE FAILED. $1"
	say "Putting the game and the art back..."
	put_back
	exit 1
}

# What differs from the commit, leaving out what Godot writes by itself while it
# imports: .import files, and new .uid files.
game_changes() {
	local all
	all="$(g status --porcelain --untracked-files=all)"
	printf '%s\n' "$all" | grep -vE '^( M|\?\?) .*\.import"?$|^\?\? .*\.uid"?$|^$' || true
}

# Before an update counts as done: the game is at commit $1 with nothing but
# Godot's own writing on top, and the art at revision $2, changed no more than
# it was before.
verify_update() {
	local game="$1" rev="$2" changes
	if [ "$(g symbolic-ref -q --short HEAD || true)" != studio ] \
			|| [ "$(g rev-parse HEAD)" != "$game" ]; then
		fail_update "The game isn't at the version that was checked."
	fi
	changes="$(game_changes)"
	[ -z "$changes" ] || fail_update "Game files changed while it was being checked:
$(printf '%s\n' "$changes" | sed -n '1,10p' | indented)"
	[ "$(art rev-parse HEAD)" = "$rev" ] || fail_update "The art isn't at the revision that was checked."
	changes="$(art_tracked_changes)"
	[ "$changes" = "$(cat "$STATE/update-art")" ] || fail_update "Art files changed while it was being checked:
$(printf '%s\n' "$changes" | sed -n '1,10p' | indented)"
}

# The pull requests merged into the game between commits $1 and $2, by title.
list_updates() {
	g log --first-parent --format='%s%x1f%b%x1e' "$1..$2" \
		| awk 'BEGIN { RS = "\036"; FS = "\037" }
			{
				sub(/^\n/, "", $1)
				if ($1 == "") next
				title = $1
				if ($1 ~ /^Merge pull request/) { split($2, body, "\n"); if (body[1] != "") title = body[1] }
				if (++n <= 12) print "  - " title
			}
			END { if (n > 12) print "  and " n - 12 " more" }'
}

what_came_in() {
	local old_base="$1" old_art="$2" new_art="$3" new_base
	new_base="$(g rev-parse refs/remotes/origin/main)"
	if [ "$old_base" != "$new_base" ]; then
		say "What came into the game:"
		list_updates "$old_base" "$new_base"
	fi
	if [ "$old_art" != "$new_art" ]; then
		say "The art was updated:"
		art_summary "$old_art" "$new_art"
	fi
}


# ---- The commands ------------------------------------------------------------

cmd_setup() {
	local folder="" from="" backup="$BACKUP_URL" parent rev missing heads
	while [ $# -gt 0 ]; do
		case "$1" in
			--from-backup)
				from="${2:-}"
				[ -n "$from" ] || die "--from-backup needs the backup's address."
				shift 2
				;;
			--backup)
				backup="${2:-}"
				[ -n "$backup" ] || die "--backup needs the backup's address."
				shift 2
				;;
			-*) die "Unknown option: $1" ;;
			*)
				[ -z "$folder" ] || die "Give one folder."
				folder="${1//\\//}"
				shift
				;;
		esac
	done
	[ -n "$folder" ] || die "Usage: studio setup <folder> [--from-backup <url>] [--backup <url>]"
	[ -z "$from" ] || backup="$from"
	folder="${folder%/}"
	[ ! -e "$folder" ] || [ -z "$(ls -A "$folder" 2> /dev/null || echo file)" ] \
		|| die "$folder already has things in it. Give a new or empty folder."
	[ ! -e "$folder-staging" ] || die "$folder-staging is in the way (an old staging copy?). Move it first."
	parent="$(dirname "$folder")"
	mkdir -p "$parent"
	[ "$(git -C "$parent" rev-parse --is-inside-work-tree 2> /dev/null || true)" != true ] \
		|| die "$folder is inside another Git project. Put the workspace somewhere of its own."
	# Checkpoints go nowhere but to a private repository of the user's own.
	check_destination "$(git ls-remote --get-url "$backup")"
	[ -z "$WHY_NOT" ] || die "That backup can't be used, because $WHY_NOT.
Nothing was made."
	# Asked before anything is made: a backup that can't be reached is no backup,
	# and one in use must not get a second history.
	heads="$(GIT_TERMINAL_PROMPT=0 git ls-remote "$backup" refs/heads/studio)" \
		|| die "Couldn't reach the backup at $backup
(is the repository there, and are you signed in?). Nothing was made.
Give its address with --backup <url>, or --from-backup <url> to rebuild from it."
	if [ -n "$from" ]; then
		[ -n "$heads" ] || die "That backup has no checkpoints in it. Nothing was made."
	else
		[ -z "$heads" ] || die "That backup already has checkpoints. Nothing was made.
To rebuild from them: --from-backup $backup"
	fi
	WS="$(real "$parent")/$(basename "$folder")"
	STATE="$WS/.git/studio"

	say "Getting the game..."
	git clone -q -c core.longpaths=true "$GAME_URL" "$WS" || die "Couldn't clone the game."
	# The studio never pushes to the public game: only Claude's pull requests do.
	g remote set-url --push origin "the-studio-never-pushes-to-the-game"
	g remote add backup "$backup"
	if [ -n "$from" ]; then
		g fetch -q backup || die "Couldn't read the backup. Delete $(shown "$WS") and try again."
		g checkout -q --no-track -b studio refs/remotes/backup/studio
	else
		g checkout -q --no-track -b studio refs/remotes/origin/main
	fi

	say "Getting the art (a few GB the first time)..."
	git clone -q -c core.longpaths=true "$ART_URL" "$WS/assets/third_party" \
		|| die "Couldn't clone the art. Delete $(shown "$WS") and try again."
	# A checkout that half fails shows as files already deleted.
	missing="$(art status --porcelain --untracked-files=no)"
	[ -z "$missing" ] || die "The art didn't check out completely. Delete $(shown "$WS") and try again."
	if [ -n "$from" ]; then
		rev="$(g log -1 --first-parent --grep='^Game-base: ' \
			--format='%(trailers:key=Art,valueonly,separator=%x2C)' studio)"
		if art cat-file -e "$rev^{commit}" 2> /dev/null; then
			# Moves the art's own branch, so later updates can still move it on.
			art reset -q --hard "$rev"
		else
			say "WARNING: the art revision the last checkpoint used ($rev) isn't in"
			say "restaurant-assets (it was never pushed). You have the newest art instead."
		fi
	fi

	g config studio.home true
	mkdir -p "$STATE"
	[ -n "$from" ] || commit_checkpoint "Workspace set up"
	push_backup
	say "Your workspace is ready: $(shown "$WS")"
	say "Open that folder in Godot. The first import takes a few minutes."
}

# What the editor is told about a checkpoint.
CHECKPOINTED=no
MESSAGE=""
FILES=0
ART_UNSAVED=0
PUSHED=no

# The editor reads lines, not sentences: what a person would be told is held
# back, and goes in the report as "text=" lines.
report_as_pairs() {
	REPORT="$(mktemp)"
	exec 3>&1 4>&2
	exec > "$REPORT" 2>&1
	AT_EXIT=report_checkpoint
}

report_checkpoint() {
	exec 1>&3 2>&4
	pair format 1
	if [ "$CHECKPOINTED" = yes ]; then
		pair result ok
	elif [ -n "$REASON" ]; then
		pair result refused
		pair reason "$REASON"
	else
		pair result failed
	fi
	pair message "$MESSAGE"
	if [ "$CHECKPOINTED" = yes ]; then
		pair files "$FILES"
		pair backed_up "$PUSHED"
		pair art_changes "$ART_UNSAVED"
	fi
	pairs text < "$REPORT"
	rm -f "$REPORT"
}

cmd_checkpoint() {
	local from_editor=no message unchanged="" open=0
	if [ "${1:-}" = --from-editor ]; then
		from_editor=yes
		shift
		report_as_pairs
		# The editor puts the message in a file: between Windows and bash, quotes,
		# "*" and a leading "@" in an argument don't arrive as typed.
		if [ "${1:-}" = --message-file ]; then
			message="$(tr '\r\n' '  ' < "${2:-}" || true)"
			set -- "${message%"${message##*[![:space:]]}"}"
		fi
	fi
	message="$*"
	MESSAGE="$message"
	require_workspace
	take_lock
	require_branch
	require_no_unfinished_update
	if [ -z "$message" ]; then
		REASON=no_message
		die 'Say what this checkpoint is:  .\studio checkpoint "Moved the rocks"'
	fi
	# The editor saves everything before it asks, so it needs no warning.
	if [ $from_editor = no ]; then
		godot_open "$WS" || open=$?
		case $open in
			0) say "Godot is open: edits you haven't saved there (Ctrl+S) aren't in this checkpoint." ;;
			3) say "A Godot is running that may have the workspace open: edits you haven't saved
there (Ctrl+S) aren't in this checkpoint." ;;
		esac
	fi
	# Always made, even with nothing changed: the user may want the name as a
	# mark to come back to.
	refuse_big_files
	g add -A
	! g diff --cached --quiet || unchanged=" (no files had changed)"
	FILES="$(g diff --cached --name-only | grep -c '' || true)"
	commit_checkpoint "$message"
	CHECKPOINTED=yes
	rm -f "$STATE/goback"
	say "Checkpoint saved: $message$unchanged"
	warn_art
	push_backup
}

cmd_checkpoints() {
	require_workspace
	local unpushed="$STATE/unpushed.$$"
	if g rev-parse -q --verify refs/remotes/backup/studio > /dev/null; then
		g rev-list refs/remotes/backup/studio..studio > "$unpushed"
	else
		g rev-list studio > "$unpushed"
	fi
	g log --first-parent --diff-merges=first-parent --name-only --grep='^Game-base: ' \
		--date=format:'%a %d %b %H:%M' \
		--format='%x1e%H%x1f%ad%x1f%s%x1f%(trailers:key=Game-base,valueonly,separator=%x2C)' studio \
		| awk -v unpushed="$unpushed" '
			BEGIN {
				while ((getline line < unpushed) > 0) pending[line] = 1
				RS = "\036"
				FS = "\n"
			}
			$1 != "" {
				split($1, head, "\037")
				if (head[4] == "") next
				count = 0
				names = ""
				for (i = 2; i <= NF; i++) {
					if ($i == "") continue
					if (++count <= 4) names = names (names == "" ? "" : ", ") $i
				}
				if (count > 4) names = names " and " count - 4 " more"
				printf "%3d. %s  %s%s\n", ++n, head[2], head[3], (head[1] in pending) ? "  [not backed up]" : ""
				printf "       %s\n", count ? names : "(no files changed)"
			}'
	rm -f "$unpushed"
}

# A file as the user typed it, as a path from the workspace folder.
workspace_path() {
	local p="${1//\\//}" root full
	p="${p#res://}"
	case "$p" in
		/* | [A-Za-z]:/*)
			root="$(plain_path "$WS")"
			full="$p"
			if command -v cygpath > /dev/null 2>&1; then full="$(cygpath -m "$p")"; fi
			case "${full,,}" in
				"$root"/*) p="${full:$((${#root} + 1))}" ;;
				*) die "That file isn't in the workspace." ;;
			esac
			;;
	esac
	while [[ "$p" == ./* ]]; do p="${p#./}"; done
	case "/$p/" in
		*/../*) die "Give the path from the workspace folder, without '..'." ;;
	esac
	printf '%s' "$p"
}

# Says how the art now differs from the art at checkpoint $1. It is never moved.
report_art() {
	local was now
	was="$(trailer "$1" Art)"
	now="$(art rev-parse HEAD)"
	[ "$(trailer "$1" Art-changed)" != yes ] \
		|| say "Note: that checkpoint also had art changes that were in no revision. They aren't restored."
	if [ "$was" = "$now" ]; then
		say "The art is at the same revision as it was then."
		return 0
	fi
	say "NOT restored: the art. That checkpoint used art revision ${was:0:10}; yours is ${now:0:10}."
	say "The art was left as it is."
	if art cat-file -e "$was^{commit}" 2> /dev/null; then
		art_summary "$was" "$now"
	fi
}

cmd_go_back() {
	local number="${1:-}" file="${2:-}" target was now subject when kind="" label
	require_workspace
	take_lock
	require_branch
	require_no_unfinished_update
	[[ "$number" =~ ^[1-9][0-9]*$ ]] \
		|| die 'Say which checkpoint:  .\studio go-back 2   (.\studio checkpoints numbers them)'
	[ $# -le 2 ] || die "One file at a time. Put quotes round a path with spaces."
	# Found now: the checkpoint made below would shift the numbers.
	target="$(checkpoint_shas | sed -n "${number}p")"
	[ -n "$target" ] || die "There is no checkpoint $number."
	refuse_if_godot_open "go back"
	was="$(trailer "$target" Game-base)"
	now="$(game_base)"
	subject="$(g log -1 --format=%s "$target")"
	when="$(g log -1 --date=format:'%a %d %b %H:%M' --format=%ad "$target")"

	# Restoring across an update would quietly undo the update, while Git still
	# counted it as merged.
	if [ -n "$file" ]; then
		file="$(workspace_path "$file")"
		kind="$(g cat-file -t "$target:$file" 2> /dev/null || true)"
		[ "$kind" != tree ] && [ ! -d "$WS/$file" ] || die "Give one file, not a folder."
		[ -n "$kind" ] || [ -n "$(g ls-files --cached --others --exclude-standard -- ":(literal)$file")" ] \
			|| die "$file isn't in checkpoint $number, nor in the workspace now. Check the spelling."
		if [ "$was" != "$now" ] && ! g diff --quiet "$was" "$now" -- ":(literal)$file"; then
			die "Not done: updates to the game have changed $file since checkpoint $number.
Bringing the old one back would undo their work. Ask Claude."
		fi
	elif [ "$was" != "$now" ]; then
		say "Not done: checkpoint $number is from before these updates to the game:"
		list_updates "$was" "$now"
		die "Going back to it whole would undo them. Bring back single files instead
( .\\studio go-back $number <file> ), or ask Claude."
	fi

	save_checkpoint "Before going back to: $subject"
	[ "$SAVED" = no ] || say "First saved where you were, as 'Before going back to: $subject'."
	g rev-parse studio > "$STATE/goback"
	if [ -z "$file" ]; then
		label="Went back to: $subject ($when)"
		g restore --source="$target" --staged --worktree -- :/
	else
		label="Brought back $file from: $subject ($when)"
		if [ -n "$kind" ]; then
			g restore --source="$target" --staged --worktree -- ":(literal)$file"
		else
			g rm -q -- ":(literal)$file"
		fi
	fi
	if g diff --cached --quiet; then
		say "Already the same as checkpoint $number: nothing to change."
	else
		commit_checkpoint "$label"
		if [ -z "$file" ]; then
			say "Your game files are now as they were at '$subject' ($when)."
		elif [ -n "$kind" ]; then
			say "$file is now as it was at '$subject' ($when)."
		else
			say "$file didn't exist at '$subject', so it has been removed."
		fi
	fi
	rm -f "$STATE/goback"
	report_art "$target"
	push_backup
}

cmd_get_updates() {
	case "${1:-}" in
		"") ;;
		--reopen)
			shift
			update_and_reopen "$@"
			return
			;;
		*) die "Unknown option: $1" ;;
	esac
	require_workspace
	take_lock
	run_update
}

# get-updates, once the lock is held.
run_update() {
	local pre_game pre_art up_art new_art old_base new_game game_new=no made
	require_branch
	refuse_if_godot_open "get updates"
	if [ -e "$STATE/update" ]; then
		say "The last update was interrupted before it had been checked. Putting things back first..."
		put_back
		say "Run  .\\studio get-updates  again when you want the update."
		return 0
	fi

	save_checkpoint "Before updates"
	rm -f "$STATE/goback"
	if [ "$SAVED" = yes ]; then
		say "Saved a checkpoint: Before updates"
		push_backup
	fi
	say "Looking for updates..."
	g fetch -q origin || die "Couldn't fetch the game from GitHub. Nothing was changed."
	art fetch -q origin || die "Couldn't fetch the art. Nothing was changed."
	pre_game="$(g rev-parse studio)"
	pre_art="$(art rev-parse HEAD)"
	old_base="$(game_base)"
	up_art="$(art rev-parse '@{upstream}')"
	g merge-base --is-ancestor refs/remotes/origin/main studio || game_new=yes
	if art merge-base --is-ancestor "$up_art" "$pre_art"; then
		new_art="$pre_art"
	elif art merge-base --is-ancestor "$pre_art" "$up_art"; then
		new_art="$up_art"
	else
		die "The art here and in restaurant-assets have both moved on, apart. Nothing was changed: ask Claude."
	fi
	if [ $game_new = no ] && [ "$new_art" = "$pre_art" ]; then
		say "You already have the latest game and art."
		return 0
	fi

	new_game="$pre_game"
	if [ $game_new = yes ]; then
		prepare_in_staging "$pre_game" "$new_art"
		new_game="$NEW_GAME"
		# Preparing takes minutes: Godot may have been opened, or a file saved.
		refuse_if_godot_open "get updates"
		if [ -n "$(g status --porcelain --untracked-files=all)" ] \
				|| [ "$(g rev-parse studio)" != "$pre_game" ]; then
			die "Something in the workspace changed while the update was being prepared.
Nothing was updated: run  .\\studio get-updates  again."
		fi
	fi

	# From here until "update" is removed, "status" calls the update unfinished.
	art_tracked_changes > "$STATE/update-art"
	printf 'pre_game=%s\npre_art=%s\n' "$pre_game" "$pre_art" > "$STATE/update"
	say "Applying the update..."
	if [ $game_new = yes ] && ! g merge -q --ff-only "$new_game"; then
		fail_update "The game's files couldn't be updated (see above)."
	fi
	if [ "$new_art" != "$pre_art" ]; then
		set_aside_art_imports "$pre_art" "$new_art"
		art merge -q --ff-only "$new_art" \
			|| fail_update "The art couldn't be updated: your own art changes are in the way (see above)."
	fi
	[ -z "${STUDIO_TEST_STOP_AFTER_APPLY:-}" ] || exit 9

	say "Checking it with the real art: it must import and the opening scene must start..."
	run_godot workspace import "$WS" "$IMPORT_TIMEOUT" --import
	[ -z "$FAILURE" ] || fail_update "$FAILURE"
	run_godot workspace start "$WS" "$START_TIMEOUT" --quit-after 300
	[ -z "$FAILURE" ] || fail_update "$FAILURE"

	verify_update "$new_game" "$new_art"
	[ $game_new = yes ] || commit_checkpoint "Got new art"
	rm -f "$STATE/update" "$STATE/update-art"
	say "Updated. It imports and the opening scene starts; other scenes weren't opened."
	made="$(g status --porcelain --untracked-files=all)"
	[ -z "$made" ] || say "(While checking, Godot wrote $(printf '%s\n' "$made" | wc -l | tr -d ' ') .import or .uid file(s) of its own.
They go in your next checkpoint.)"
	keep_art_imports
	what_came_in "$old_base" "$pre_art" "$new_art"
	push_backup
}


# ---- Updates asked for from the editor ---------------------------------------

# Is Windows process number $1 still there? If it can't be told, it is.
process_running() {
	local out
	if [ -n "${STUDIO_PIDS:-}" ]; then
		grep -qx "$1" "$STUDIO_PIDS"
		return
	fi
	out="$(powershell.exe -NoProfile -NonInteractive -Command "if (Get-Process -Id $1 -ErrorAction SilentlyContinue) { 'running' } else { 'ended' }" 2> /dev/null)" || return 0
	[[ $out != *ended* ]]
}

# The last answer godot_open gave while waiting.
WAIT_FOUND=0

# Waits until the editor that asked (process $1, if given) has ended and no
# Godot has the workspace open. Fails if that takes too long. It only looks.
wait_for_godot_to_close() {
	local pid="$1" deadline=$((SECONDS + CLOSE_TIMEOUT)) found now said=""
	while true; do
		found=0
		if [ -z "$pid" ] || ! process_running "$pid"; then
			godot_open "$WS" || found=$?
		fi
		WAIT_FOUND=$found
		case $found in
			1) return 0 ;;
			2) now="Couldn't check whether Godot is open. Trying again..." ;;
			3) now="A Godot is running and it isn't clear which project it has open. Close every
Godot window to carry on." ;;
			*) now="Waiting for Godot to close..." ;;
		esac
		[ "$now" = "$said" ] || say "$now"
		said="$now"
		[ "$SECONDS" -lt "$deadline" ] || return 1
		sleep "$CLOSE_POLL"
	done
}

# What the editor shows once it is open again: result $1, in the words $2, with
# the end of log $3. Written whole or not at all, and never fatal: it's only a
# report.
record_update() {
	local new="$STATE/last_update.$$" attempt
	{
		pair format 1
		pair result "$1"
		pair time "$(date +%s)"
		pair when "$(date '+%a %d %b %H:%M')"
		pair summary "$2"
		[ -z "${3:-}" ] || tail -n 60 "$3" | pairs text
	} > "$new" || true
	# Windows won't replace a file that is being read at that very moment.
	for attempt in 1 2 3 4 5; do
		mv -f "$new" "$STATE/last_update" 2> /dev/null && return 0
		sleep 0.2
	done
	rm -f "$new"
}

update_summary() {
	case "$1" in
		updated) say "Updated to the latest game and art." ;;
		up_to_date) say "You already had the latest game and art." ;;
		put_back) say "An interrupted update was put back. Get updates again when you're ready." ;;
		not_updated) say "Not updated: your workspace is as it was." ;;
		unfinished) say "The update didn't finish. Don't carry on working here until it's sorted: run  .\\studio status , or ask Claude." ;;
	esac
}

# Opens the editor on the workspace by tools/godot_ai/open_editor.sh, with Godot
# $1 if given. Only when no Godot has it open: never a second editor on it.
reopen_editor() {
	local found=0
	godot_open "$WS" || found=$?
	case $found in
		0)
			say "Godot already has the workspace open, so it wasn't opened again."
			return 0
			;;
		1) ;;
		*)
			say "Godot wasn't opened again, because it couldn't be told whether one already has
the workspace open. Close every Godot window, then open your workspace."
			return 1
			;;
	esac
	[ -z "$1" ] || export GODOT_EDITOR="$(shown "$1")"
	say "Opening Godot again..."
	if [ -n "${STUDIO_OPEN_EDITOR:-}" ]; then
		"$STUDIO_OPEN_EDITOR" "$WS" && return 0
	else
		bash "$WS/tools/godot_ai/open_editor.sh" "$WS" && return 0
	fi
	say "Godot couldn't be opened. Open your workspace in Godot yourself."
	return 1
}

# The window the editor starts for an update closes when the command ends, so it
# is kept open when there is something in it to read.
KEEP_WINDOW=yes
hold_window() {
	[ "$KEEP_WINDOW" = yes ] && [ -t 0 ] && [ -t 1 ] || return 0
	read -r -p "Press Enter to close this window. " _ || true
}

# For the editor's "Get updates": it starts this in a window of its own, then
# closes. Updates once it has, and opens it again whether that worked or not.
update_and_reopen() {
	local editor_pid="" editor_exe="" had_update=no base art_was code=0 result console why
	AT_EXIT=hold_window
	while [ $# -gt 0 ]; do
		case "$1" in
			--editor-pid)
				[[ "${2:-}" =~ ^[1-9][0-9]*$ ]] || die "--editor-pid needs the editor's process number."
				editor_pid="$2"
				shift 2
				;;
			--editor-exe)
				[ -n "${2:-}" ] || die "--editor-exe needs the path of Godot."
				editor_exe="$2"
				shift 2
				;;
			*) die "Unknown option: $1" ;;
		esac
	done
	require_workspace
	# Held to the end, so nothing else starts while Godot is closing.
	take_lock
	mkdir -p "$STATE/logs"
	# The editor waits to see this before it closes.
	record_update waiting "Waiting for Godot to close."
	say "Getting updates. First Godot has to close. To cancel, close this window now."
	if ! wait_for_godot_to_close "$editor_pid"; then
		case $WAIT_FOUND in
			2) why="It couldn't be checked whether Godot was open, so nothing was updated." ;;
			3) why="A Godot was running that may have had the workspace open, so nothing was updated. Close every Godot window, then get updates again." ;;
			*) why="Godot didn't close in time, so nothing was updated." ;;
		esac
		record_update timed_out "$why"
		die "$why"
	fi

	[ ! -e "$STATE/update" ] || had_update=yes
	base="$(game_base 2> /dev/null || true)"
	art_was="$(art rev-parse HEAD 2> /dev/null || true)"
	record_update running "Updating. Keep the update window open."
	say "Godot has closed. Keep this window open until Godot opens again."
	console="$STATE/logs/update-window.log"
	# The update ends its shell when it refuses or fails, so it runs in one of
	# its own. It needs "set -e" in there, which bash turns off for anything
	# tested by "if", "&&" or "||": hence this shape.
	set +e
	(
		set -e
		run_update
	) 2>&1 | tee "$console"
	code=${PIPESTATUS[0]}
	set -e

	# Told from what is there now, not from what was printed.
	if [ -e "$STATE/update" ]; then
		result=unfinished
	elif [ $had_update = yes ]; then
		result=not_updated
		[ "$code" -ne 0 ] || result=put_back
	elif [ "$(game_base 2> /dev/null || true)" != "$base" ] \
			|| [ "$(art rev-parse HEAD 2> /dev/null || true)" != "$art_was" ]; then
		result=updated
	elif [ "$code" -eq 0 ]; then
		result=up_to_date
	else
		result=not_updated
	fi
	record_update "$result" "$(update_summary "$result")" "$console"
	say ""
	update_summary "$result"
	# A workspace that may be half updated isn't one to open and work in.
	[ $result != unfinished ] || exit 1
	# Released first, so the editor opens on a workspace with nothing running.
	release_lock
	if reopen_editor "$editor_exe"; then
		KEEP_WINDOW=no
	fi
	[ $result != not_updated ] || exit 1
}


# ---- Status ------------------------------------------------------------------

# The number, as "checkpoints" lists them, of the checkpoint taken just before an
# interrupted go-back.
goback_number() {
	checkpoint_shas | awk -v sha="$(cat "$STATE/goback")" '$1 == sha { print NR }'
}

status_plain() {
	local list="$STATE/status.$$" entry code path changed=0 scenes=no files="" art_list
	local last time when message
	# A look must never get in the way: without this, "git status" takes the
	# index lock to tidy it, and a checkpoint running at that moment fails.
	export GIT_OPTIONAL_LOCKS=0
	require_workspace
	pair format 1
	# A running command's half-done work would look like trouble.
	if command_running; then
		pair running yes
		return 0
	fi
	pair running no
	pair on_studio_branch "$(yes_if on_studio_branch)"
	pair git_unfinished "$(yes_if half_done_git)"
	pair interrupted_update "$(yes_if test -e "$STATE/update")"
	pair interrupted_go_back "$(yes_if test -e "$STATE/goback")"
	if [ -e "$STATE/goback" ]; then
		path="$(goback_number)"
		pair go_back_number "${path:-1}"
	fi

	g status --porcelain -z --untracked-files=all > "$list"
	while IFS= read -r -d '' entry; do
		code="${entry:0:2}"
		path="${entry:3}"
		case "$code" in
			*R* | *C*) IFS= read -r -d '' _ || true ;;
		esac
		changed=$((changed + 1))
		case "$path" in
			*.tscn | *.scn) scenes=yes ;;
		esac
		[ $changed -gt 100 ] || files+="${code// /} $path"$'\n'
	done < "$list"
	rm -f "$list"
	pair changed "$changed"
	pair scenes_changed "$scenes"
	printf '%s' "$files" | pairs file

	last="$(g log -1 --first-parent --grep='^Game-base: ' --date=format:'%a %d %b %H:%M' \
		--format='%ct%x1f%ad%x1f%s' studio)"
	IFS=$'\x1f' read -r time when message <<< "$last" || true
	pair checkpoint_time "$time"
	pair checkpoint_when "$when"
	pair checkpoint_message "$message"

	if g rev-parse -q --verify refs/remotes/backup/studio > /dev/null; then
		pair has_backup yes
		pair not_backed_up "$(g rev-list --first-parent --count refs/remotes/backup/studio..studio)"
	else
		pair has_backup no
		pair not_backed_up "$(checkpoint_shas | grep -c '' || true)"
	fi

	art_list="$(art_changes)"
	pair art_changes "$(printf '%s' "$art_list" | grep -c '' || true)"
	pair art_moved "$(yes_if test "$(trailer studio Art)" != "$(art rev-parse HEAD)")"
	pair art_unpushed "$(yes_if art_unpushed)"
}

cmd_status() {
	local changes last count safety
	if [ "$*" = --plain ]; then
		status_plain
		return 0
	fi
	[ $# -eq 0 ] || die "Unknown option: $*"
	require_workspace
	if command_running; then
		say "A studio command is running in this workspace now. Ask for status again when it
has finished."
		return 0
	fi
	if [ -e "$STATE/update" ]; then
		say "AN UPDATE WAS INTERRUPTED before it had been checked."
		say "To put the game and art back as they were: close Godot, then run  .\\studio get-updates"
		say "(They were at $(state_value pre_game | cut -c1-10) and $(state_value pre_art | cut -c1-10). Until then nothing else saves or restores.)"
	fi
	if [ -e "$STATE/goback" ]; then
		safety="$(goback_number)"
		say "GOING BACK WAS INTERRUPTED partway. To return to how things were just before it:"
		say "close Godot, then run  .\\studio go-back ${safety:-1}"
	fi
	on_studio_branch || say "The workspace isn't on its 'studio' branch: ask Claude."
	[ ! -e "$WS/.git/MERGE_HEAD" ] || say "A Git merge was left half done here: ask Claude."

	last="$(g log -1 --first-parent --grep='^Game-base: ' --date=format:'%a %d %b %H:%M' \
		--format='%s (%ad)' studio)"
	changes="$(g status --porcelain --untracked-files=all)"
	if [ -z "$changes" ]; then
		say "Nothing has changed since your last checkpoint: $last"
	else
		say "Changed since your last checkpoint, $last:"
		printf '%s\n' "$changes" | sed -n '1,20p' | indented
		count="$(printf '%s\n' "$changes" | wc -l | tr -d ' ')"
		[ "$count" -le 20 ] || say "  and $((count - 20)) more"
	fi
	[ "$(trailer studio Art)" = "$(art rev-parse HEAD)" ] \
		|| say "The art has moved since your last checkpoint."
	warn_art
	if ! g rev-parse -q --verify refs/remotes/backup/studio > /dev/null; then
		say "NOTHING IS BACKED UP yet: run  .\\studio backup"
		return 0
	fi
	count="$(g rev-list --first-parent --count refs/remotes/backup/studio..studio)"
	if [ "$count" -eq 0 ]; then
		say "The backup had every checkpoint at the last push."
	else
		say "$count checkpoint(s) NOT BACKED UP yet: run  .\\studio backup"
	fi
}

cmd_backup() {
	require_workspace
	take_lock
	require_branch
	require_no_unfinished_update
	push_backup
	[ "$PUSHED" = yes ]
}

cmd_updates_waiting() {
	local log head="$STATE/art-head.$$" branch count remote=""
	# The editor runs this in the background: nothing may stop to ask for a
	# password or get in another command's way.
	export GIT_OPTIONAL_LOCKS=0 GIT_TERMINAL_PROMPT=0 GCM_INTERACTIVE=never GIT_ASKPASS=""
	[ $# -eq 0 ] || die "Unknown option: $*"
	require_workspace
	pair format 1
	if command_running; then
		pair running yes
		return 0
	fi
	pair running no
	mkdir -p "$STATE/logs"
	log="$STATE/logs/updates-waiting.log"
	: > "$log"

	# Into a ref of its own: nothing any other command reads is moved. The lock a
	# cut-off look may have left on that ref is no one else's.
	rm -f "$WS/.git/refs/studio/waiting.lock"
	if timeout -k 5 "$FETCH_TIMEOUT" git -C "$WS" fetch -q --no-tags --no-write-fetch-head \
			--no-auto-maintenance --no-recurse-submodules --refmap= \
			origin +refs/heads/main:refs/studio/waiting >> "$log" 2>&1; then
		count="$(g rev-list --first-parent --count studio..refs/studio/waiting)"
		pair checked yes
		pair waiting "$count"
		[ "$count" -eq 0 ] \
			|| list_updates studio refs/studio/waiting | sed -e 's/^  - //' -e 's/^  //' | pairs change
	else
		pair checked no
	fi

	# The art is gigabytes, so it is only asked where it has got to.
	branch="$(art rev-parse --abbrev-ref '@{upstream}' 2>> "$log" || true)"
	if [ -n "$branch" ] && timeout -k 5 "$FETCH_TIMEOUT" git -C "$WS/assets/third_party" \
			ls-remote origin "refs/heads/${branch#*/}" > "$head" 2>> "$log"; then
		remote="$(cut -f1 "$head")"
	fi
	rm -f "$head"
	if [ -z "$remote" ]; then
		pair art_checked no
		return 0
	fi
	pair art_checked yes
	if art merge-base --is-ancestor "$remote" HEAD 2> /dev/null; then
		pair art_waiting no
	else
		pair art_waiting yes
	fi
}

usage() {
	cat << 'END'
studio checkpoint "message"   save a snapshot of the whole workspace, and back it up
studio checkpoints            list the snapshots
studio go-back <n> [file]     make the workspace, or one file, as at snapshot n
studio get-updates            bring in the latest game and art
studio status                 what has changed, and what is backed up
studio updates-waiting        how many changes are waiting, without taking them
studio backup                 send any snapshots not yet backed up
studio setup <folder> [--from-backup <url>] [--backup <url>]   make a workspace

The editor workspace also uses: status --plain, checkpoint --from-editor and
get-updates --reopen.
END
}

main() {
	local command="${1:-}"
	trap finish EXIT
	[ $# -eq 0 ] || shift
	case "$command" in
		setup) cmd_setup "$@" ;;
		checkpoint) cmd_checkpoint "$@" ;;
		checkpoints) cmd_checkpoints ;;
		go-back) cmd_go_back "$@" ;;
		get-updates) cmd_get_updates "$@" ;;
		status) cmd_status "$@" ;;
		updates-waiting) cmd_updates_waiting "$@" ;;
		backup) cmd_backup ;;
		"" | help | --help | -h) usage ;;
		*)
			usage
			die "There is no command '$command'."
			;;
	esac
}

main "$@"; exit $?
