@tool
class_name SeProblems
extends RefCounted
## The story check, run in the background in its own Godot (never inside the
## editor): two quiet seconds after the last save, and when asked. Story shows
## what it found and Home says it in one line.
##
## Nothing runs until [member runner] is set: the plugin sets it, so tests
## (which build the services without it) never start a program.

## Something changed: a check started or finished.
signal changed

enum State {
	## Never checked, and no result kept from before.
	NEVER,
	CHECKING,
	CHECKED,
	## The check couldn't be run or didn't finish: see [member failure].
	FAILED,
}

const SCENE_PATH: String = "res://tools/story/list_problems.tscn"
## How long nothing must be saved before it checks.
const QUIET_SECONDS: float = 2.0
## Stops a check that never ends (a script that doesn't compile keeps Godot
## running), in the main loop's frames.
const QUIT_AFTER: int = 3000
## The last result, so a new editor can show it at once.
const KEPT: String = "res://.godot/salt_ember/problems.txt"
## The folders holding files Godot may not tell us have changed (a .dlg edited
## in another program), and the kind of file watched in each: see
## [method check_if_files_changed]. Not a typed array of pairs: Godot reads
## those wrongly from a constant, and the folders came out empty.
const WATCHED: Dictionary[String, String] = {
	"res://data/dialogue": ".dlg",
	"res://data/story": ".txt",
	"res://data/beats": ".tres",
	"res://data/quests": ".tres",
}

var state: State = State.NEVER
## What the last finished check found.
var findings: Array[StoryReport.Finding] = []
## When the last check finished (Unix time), or 0.
var checked_at: float = 0.0
## Why the last check couldn't be done, in plain words.
var failure: String = ""
## Runs the check: [code]func(done: Callable) -> void[/code], where
## [code]done[/code] takes what the check printed (a [String]).
var runner: Callable
## Where the last result is kept; tests use their own.
var kept_path: String = KEPT

var _running: bool = false
var _again: bool = false
var _request: int = 0
var _fingerprint: String = ""


## The [member runner] the plugin uses: this Godot again, headless, in its own
## process, read as it prints.
static func godot_runner(jobs: SeJobs) -> Callable:
	return func(done: Callable) -> void:
			jobs.run_process(&"story_check", OS.get_executable_path(), arguments(),
					func(result: SeJobs.Result) -> void: done.call(result.output))


## What the check's Godot is started with. The project is "." (an editor's
## working folder is its project's), never its full path: [code]studio[/code]
## takes any Godot naming the workspace's folder for one the user has open, and
## would refuse to update or go back while a check ran.
static func arguments() -> PackedStringArray:
	return PackedStringArray(["--headless", "--path", ".", "--quit-after", str(QUIT_AFTER),
			SCENE_PATH])


## Checks after [constant QUIET_SECONDS] with no further request.
func request_soon() -> void:
	if not runner.is_valid():
		return
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	_request += 1
	var request: int = _request
	tree.create_timer(QUIET_SECONDS).timeout.connect(func() -> void:
			if request == _request:
				check_now())


## Checks if nothing has ever been checked since this editor started.
func check_if_never() -> void:
	if state == State.NEVER or (_fingerprint.is_empty() and not _running):
		check_now()


## Checks if one of the watched files changed since the last check, and returns
## whether one had: for coming back to the editor after editing a conversation
## in another program.
func check_if_files_changed() -> bool:
	if _fingerprint.is_empty() or fingerprint(watched_files()) == _fingerprint:
		return false
	request_soon()
	return true


func check_now() -> void:
	if not runner.is_valid():
		return
	_request += 1
	if _running:
		# Something changed while it was checking: check once more afterwards.
		_again = true
		return
	_running = true
	_fingerprint = fingerprint(watched_files())
	state = State.CHECKING
	changed.emit()
	runner.call(_finished)


func is_checking() -> bool:
	return _running


## How many of the findings stop the game being built.
func error_count() -> int:
	var found: int = 0
	for finding: StoryReport.Finding in findings:
		if finding.is_error():
			found += 1
	return found


## Reads the result kept by the editor before this one, if any.
func load_kept() -> void:
	if not FileAccess.file_exists(kept_path):
		return
	var text: String = FileAccess.get_file_as_string(kept_path)
	var result: StoryReport.Result = StoryReport.read(text)
	if not result.finished:
		return
	findings = result.items
	checked_at = FileAccess.get_modified_time(kept_path)
	state = State.CHECKED
	changed.emit()


## The files watched for changes.
static func watched_files() -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for folder: String in WATCHED:
		for file: String in DirAccess.get_files_at(folder):
			if file.ends_with(WATCHED[folder]):
				found.append(folder.path_join(file))
	return found


## [param files]' paths and times, as one short text.
static func fingerprint(files: PackedStringArray) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for path: String in files:
		parts.append("%s %d" % [path, FileAccess.get_modified_time(path)])
	return "\n".join(parts).md5_text()


func _finished(output: String) -> void:
	_running = false
	var result: StoryReport.Result = StoryReport.read(output)
	if result.finished:
		findings = result.items
		checked_at = Time.get_unix_time_from_system()
		failure = ""
		state = State.CHECKED
		_keep(result)
	else:
		failure = "The story check didn't finish. Try again; if it keeps happening, tell Claude."
		state = State.FAILED
	changed.emit()
	if _again:
		_again = false
		request_soon()


func _keep(result: StoryReport.Result) -> void:
	DirAccess.make_dir_recursive_absolute(kept_path.get_base_dir())
	var file: FileAccess = FileAccess.open(kept_path, FileAccess.WRITE)
	if file == null:
		return
	for finding: StoryReport.Finding in result.items:
		file.store_line(StoryReport.line_for(finding.severity, finding.category, finding.place,
				finding.message))
	file.store_line(StoryReport.done_line(result.errors(), result.warnings()))
