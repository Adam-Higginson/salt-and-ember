@tool
class_name StudioCommand
extends RefCounted
## How the editor runs the Studio tool (#350): always tools/studio/studio.sh
## through Git Bash, never Git itself. A command is a [member program] and its
## [member arguments]; this only builds them.
##
## Run one with OS.execute_with_pipe and read what it prints, except
## [method update_and_reopen]: see [member own_window].
##
## Text the user typed never goes in an argument: between Windows and Git Bash,
## quotes are lost, "*" becomes a list of files, a leading "@" crashes bash and
## a new line splits it in two. A checkpoint's message goes in a file.
##
## @tool because the editor workspace calls it: without it, it would fail only
## in the editor, where tests don't run.

const SCRIPT_PATH: String = "tools/studio/studio.sh"
## Under the project's own .godot folder, which Git ignores.
const MESSAGE_PATH: String = ".godot/salt_ember/checkpoint_message.txt"
const REPORT_PATH: String = ".git/studio/last_update"
## Where Git for Windows puts the bash that studio.cmd runs. It comes first:
## two different installs wouldn't see each other's lock.
const USUAL_BASH: String = "C:/Program Files/Git/bin/bash.exe"

## Git Bash, or "" if none was found.
var program: String = ""
var arguments: PackedStringArray = []
## Start this one with OS.create_process(program, arguments, true), in a console
## window of its own, never through a pipe: it must outlive the editor.
var own_window: bool = false


## Whether [param project_dir] is the user's workspace: `studio setup` made
## .git/studio/, and the branch checked out is studio. studio.sh checks for
## itself too; this only decides what the editor offers.
static func is_workspace(project_dir: String) -> bool:
	var git: String = project_dir.path_join(".git")
	if not DirAccess.dir_exists_absolute(git.path_join("studio")):
		return false
	var head: String = FileAccess.get_file_as_string(git.path_join("HEAD"))
	return head.strip_edges() == "ref: refs/heads/studio"


## Git Bash on this PC, or "" if there is none.
static func git_bash() -> String:
	var roots: PackedStringArray = [
		OS.get_environment("ProgramW6432"),
		OS.get_environment("ProgramFiles"),
		OS.get_environment("LOCALAPPDATA").path_join("Programs"),
	]
	return find_bash(roots, func(path: String) -> bool: return FileAccess.file_exists(path))


## The first Git Bash that [param exists] finds: studio.cmd's, then one under
## each of [param roots]. Never a plain "bash", which on Windows can be WSL's.
static func find_bash(roots: PackedStringArray, exists: Callable) -> String:
	var candidates: PackedStringArray = [USUAL_BASH]
	for root: String in roots:
		if root.is_absolute_path():
			candidates.append(root.replace("\\", "/").path_join("Git/bin/bash.exe"))
	for path: String in candidates:
		var found: bool = exists.call(path)
		if found:
			return path
	return ""


## `studio status --plain`, read by [method StudioStatus.parse].
static func status(project_dir: String, bash: String) -> StudioCommand:
	return _studio(project_dir, bash, ["status", "--plain"])


## `studio updates-waiting`, read by [method StudioStatus.parse_updates]. It
## asks GitHub, so it can take some seconds.
static func updates_waiting(project_dir: String, bash: String) -> StudioCommand:
	return _studio(project_dir, bash, ["updates-waiting"])


## `studio checkpoint --from-editor`, read by
## [method StudioStatus.parse_checkpoint]. Save everything first. Writes the
## message to a file for it; null if that couldn't be written.
static func checkpoint(project_dir: String, bash: String, message: String) -> StudioCommand:
	var path: String = project_dir.path_join(MESSAGE_PATH)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return null
	file.store_string(message)
	file.close()
	return _studio(project_dir, bash, ["checkpoint", "--from-editor", "--message-file", path])


## `studio get-updates --reopen`: waits for this editor to close, updates, and
## opens it again. [param editor_pid] and [param editor_exe] are
## OS.get_process_id() and OS.get_executable_path().
##
## 1. Save everything.
## 2. Note the time, and start it (see [member own_window]).
## 3. Close the editor only once [method report_path] says it is waiting
##    ([method StudioStatus.UpdateReport.is_waiting_since]).
## 4. When the editor is open again, show that report.
static func update_and_reopen(
		project_dir: String, bash: String, editor_pid: int, editor_exe: String
) -> StudioCommand:
	var command: StudioCommand = _studio(project_dir, bash, [
		"get-updates", "--reopen", "--editor-pid", str(editor_pid), "--editor-exe", editor_exe,
	])
	command.own_window = true
	return command


## The report [method update_and_reopen] leaves, read by
## [method StudioStatus.parse_update_report]. It may not exist. If it says
## "waiting" or "running" while no studio command is running, the update window
## was closed.
static func report_path(project_dir: String) -> String:
	return project_dir.path_join(REPORT_PATH)


static func _studio(project_dir: String, bash: String, words: PackedStringArray) -> StudioCommand:
	var command: StudioCommand = StudioCommand.new()
	command.program = bash
	command.arguments = PackedStringArray([project_dir.path_join(SCRIPT_PATH)])
	command.arguments.append_array(words)
	return command
