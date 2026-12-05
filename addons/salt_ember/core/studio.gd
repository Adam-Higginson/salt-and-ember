@tool
class_name SeStudio
extends RefCounted
## The user's Studio as the dock sees it: what isn't in a checkpoint yet, the
## backup, updates waiting, making a checkpoint and getting updates. All of it
## through tools/studio/studio.sh (never Git), and only in the workspace.
##
## Nothing runs until [member runner] is set: the plugin sets it, so tests
## (which build the services without it) never start a program. Status,
## checkpoint and the look for updates are three kinds of job, so a status that
## is asked for never takes a checkpoint's place.

## Something here changed.
signal changed

## The command that takes you to making a checkpoint (the footer's button).
const CHECKPOINT_COMMAND: StringName = &"studio.checkpoint"
## Memory: the time written in the last update report already shown.
const UPDATE_SHOWN: StringName = &"studio_update_shown"
const STATUS_KIND: StringName = &"studio_status"
const CHECKPOINT_KIND: StringName = &"studio_checkpoint"
const UPDATES_KIND: StringName = &"studio_updates"
## How old the status may be before coming back to Godot reads it again.
const STATUS_SECONDS: float = 10.0
## How old the answer about updates may be before it is asked for again.
const UPDATES_SECONDS: float = 900.0
## How long nothing must be saved before the status is read again.
const QUIET_SECONDS: float = 2.0
## How often an update's report is looked at while it starts.
const POLL_SECONDS: float = 1.0
## How long an update has to say it is waiting for Godot to close.
const START_SECONDS: float = 30.0
## Every this many looks, ask whether the update's window is still there.
const WINDOW_LOOKS: int = 5
## The results with which an update is over.
const FINAL: PackedStringArray = [
	"updated", "up_to_date", "put_back", "not_updated", "timed_out", "unfinished",
]
const GOOD_RESULTS: PackedStringArray = ["updated", "up_to_date"]

## Runs a command: [code]func(kind: StringName, command: StudioCommand,
## finish_first: bool, done: Callable)[/code], where [code]done[/code] takes a
## [SeJobs.Result].
var runner: Callable
## Starts a command in a window of its own:
## [code]func(command: StudioCommand) -> bool[/code].
var opener: Callable
## [code]func(seconds: float, then: Callable)[/code].
var later: Callable
## [code]func() -> float[/code]: the Unix time.
var clock: Callable

## The last status read, or null.
var status: StudioStatus = null
## What the command said when it couldn't report the status, or "".
var status_problem: String = ""
## Another studio command (a terminal, an update window) holds the workspace.
var busy_elsewhere: bool = false
## The last answer about updates, or null.
var updates: StudioStatus.Updates = null
var updates_problem: String = ""
## What the last checkpoint made from here said, or null.
var last_checkpoint: StudioStatus.Checkpoint = null
## What the last update left, if it hasn't been shown before this session.
var last_update: StudioStatus.UpdateReport = null
## What the update under way is doing, or "".
var update_note: String = ""

var _editor: SeEditor
var _save_first: SeSaveFirst
var _memory: SeMemory
var _say: Callable
var _dir: String = ""
var _bash: String = ""
var _workspace: bool = false
var _reading: bool = false
var _read_again: bool = false
var _read_at: float = 0.0
var _looking: bool = false
var _looked_at: float = 0.0
var _checkpointing: bool = false
var _updating: bool = false
var _asked_to_close: bool = false
var _update_started: float = 0.0
var _looks: int = 0
var _quiet: int = 0
# A report left saying "waiting" or "running", until a status says whether a
# command is still at work.
var _unfinished: StudioStatus.UpdateReport = null


func _init(editor: SeEditor, save_first: SeSaveFirst, memory: SeMemory, say: Callable) -> void:
	_editor = editor
	_save_first = save_first
	_memory = memory
	_say = say
	later = _after
	clock = Time.get_unix_time_from_system
	opener = _open_window


## The [member runner] the plugin uses.
static func jobs_runner(jobs: SeJobs) -> Callable:
	return func(kind: StringName, command: StudioCommand, finish_first: bool,
			done: Callable) -> void:
		jobs.run_process(kind, command.program, command.arguments, done, finish_first)


## Says which project this is and where Git Bash is ("" for none).
func set_up(project_dir: String, bash: String) -> void:
	_dir = project_dir.trim_suffix("/")
	_bash = bash
	_workspace = not _dir.is_empty() and StudioCommand.is_workspace(_dir)


func is_workspace() -> bool:
	return _workspace


## The Unix time, by [member clock].
func now() -> float:
	var seconds: float = clock.call()
	return seconds


## Why the Studio can't be used here, in plain words, or "".
func why_not() -> String:
	if not _workspace:
		return "This isn't your Studio workspace, so there is nothing to checkpoint or update " \
				+ "here. Open Salt & Ember Studio for that."
	if _bash.is_empty():
		return "Git Bash isn't on this PC, and studio needs it. Install Git for Windows, " \
				+ "then open Godot again."
	return ""


func available() -> bool:
	return runner.is_valid() and why_not().is_empty()


func is_checkpointing() -> bool:
	return _checkpointing


func is_updating() -> bool:
	return _updating


func is_looking() -> bool:
	return _looking


func can_checkpoint() -> bool:
	return available() and not _checkpointing and not _updating


func can_update() -> bool:
	return available() and not _checkpointing and not _updating


## Reads the status again, or as soon as the reading under way has finished.
func refresh() -> void:
	if not available():
		return
	if _reading:
		_read_again = true
		return
	_reading = true
	runner.call(STATUS_KIND, StudioCommand.status(_dir, _bash), false, _on_status)


## Reads the status if there is none, or it is old.
func refresh_if_old() -> void:
	if not _reading and (_read_at == 0.0 or now() - _read_at >= STATUS_SECONDS):
		refresh()


## Reads the status after [constant QUIET_SECONDS] with no further request.
func refresh_soon() -> void:
	if not available():
		return
	_quiet += 1
	var request: int = _quiet
	later.call(QUIET_SECONDS, func() -> void:
			if request == _quiet:
				refresh())


## Asks GitHub whether updates are waiting.
func look_for_updates() -> void:
	if not available() or _looking or _updating:
		return
	_looking = true
	changed.emit()
	runner.call(UPDATES_KIND, StudioCommand.updates_waiting(_dir, _bash), false, _on_updates)


func look_if_old() -> void:
	if _looked_at == 0.0 or now() - _looked_at >= UPDATES_SECONDS:
		look_for_updates()


## Saves everything (asking first, if anything isn't saved), then makes a
## checkpoint called [param message]. Returns whether it was taken on.
func checkpoint(message: String) -> bool:
	if not can_checkpoint():
		return false
	var words: String = message.strip_edges()
	if words.is_empty():
		_say.call("Say what this checkpoint is first.", true)
		return false
	_save_first.run(_make_checkpoint.bind(words), "making the checkpoint")
	return true


## What Godot should say before closing, or "".
func closing_status() -> String:
	if not _checkpointing:
		return ""
	return "A checkpoint is still being saved. Wait for it to finish before closing."


## Saves everything (asking first), starts the update in its own window and,
## once that is waiting, closes Godot. [param editor_pid] and [param editor_exe]
## are this editor's, so the update can wait for it and open it again.
func update(editor_pid: int, editor_exe: String) -> bool:
	if not can_update():
		return false
	_save_first.run(_start_update.bind(editor_pid, editor_exe), "getting updates")
	return true


## For when the editor opens: shows what the last update left, once.
func read_last_update() -> void:
	if not _workspace:
		return
	var report: StudioStatus.UpdateReport = _update_report()
	if report == null:
		return
	if FINAL.has(report.result):
		_show_update(report, report.summary)
		return
	_unfinished = report
	refresh()


## The footer's part about the last checkpoint, or "".
func checkpoint_segment() -> String:
	if _checkpointing:
		return "saving a checkpoint…"
	if status == null:
		return ""
	if status.checkpoint_time <= 0:
		return "no checkpoint yet"
	return "checkpoint %s" % SeStoryArea.ago(now() - status.checkpoint_time)


## The footer's part about the backup, or "".
func backup_segment() -> String:
	if status == null:
		return ""
	if not status.has_backup:
		return "not backed up"
	if status.not_backed_up > 0:
		return "%d not backed up" % status.not_backed_up
	return "backed up"


## One line for Home, or "" when there is nothing to say yet.
func summary_line() -> String:
	if _checkpointing:
		return "Saving a checkpoint…"
	if status == null:
		return "" if status_problem.is_empty() else "studio couldn't say how things stand."
	var parts: PackedStringArray = PackedStringArray()
	var last: String = checkpoint_segment()
	parts.append(last[0].to_upper() + last.substr(1))
	if status.changed > 0:
		parts.append("%d file%s changed since" % [status.changed, "" if status.changed == 1 else "s"])
	parts.append(backup_segment())
	if updates != null and updates.checked and updates.waiting > 0:
		parts.append("%d update%s waiting" % [updates.waiting, "" if updates.waiting == 1 else "s"])
	return " · ".join(parts)


## Whether something needs the user: Home marks its line.
func needs_attention() -> bool:
	if status == null:
		return not status_problem.is_empty()
	return status.interrupted_update or status.interrupted_go_back or status.git_unfinished \
			or not status.has_backup or status.not_backed_up > 0


func _make_checkpoint(message: String) -> void:
	# The question was asked first and answered later: things may have moved on.
	if not can_checkpoint():
		return
	var command: StudioCommand = StudioCommand.checkpoint(_dir, _bash, message)
	if command == null:
		_say.call("The checkpoint's message couldn't be written, so no checkpoint was made.", true)
		return
	_checkpointing = true
	last_checkpoint = null
	_say.call("Saving a checkpoint…", false)
	changed.emit()
	runner.call(CHECKPOINT_KIND, command, true, _on_checkpoint)


func _on_checkpoint(result: SeJobs.Result) -> void:
	_checkpointing = false
	var read: StudioStatus.Checkpoint = StudioStatus.parse_checkpoint(result.output)
	if not read.valid:
		_say.call("The checkpoint didn't run: %s" % _first_words(result), true)
	else:
		last_checkpoint = read
		if read.saved():
			_say.call("Checkpoint saved: %s%s" % [read.message,
					"" if read.backed_up else ". It isn't backed up yet."], false)
		else:
			_say.call(" ".join(read.text), true)
	changed.emit()
	refresh()


func _on_status(result: SeJobs.Result) -> void:
	_reading = false
	_read_at = now()
	var read: StudioStatus = StudioStatus.parse(result.output)
	if not read.valid:
		status_problem = _first_words(result)
		busy_elsewhere = false
	else:
		status_problem = ""
		# While a command is at work nothing else is reported, so what was known
		# stays on show. Our own checkpoint isn't "elsewhere".
		busy_elsewhere = read.running and not _checkpointing and not _updating
		if not read.running:
			status = read
			_check_unfinished()
			_check_window()
	changed.emit()
	if _read_again:
		_read_again = false
		refresh()


func _on_updates(result: SeJobs.Result) -> void:
	_looking = false
	_looked_at = now()
	var read: StudioStatus.Updates = StudioStatus.parse_updates(result.output)
	if not read.valid:
		updates_problem = _first_words(result)
	elif not read.running:
		updates = read
		updates_problem = ""
	changed.emit()


func _start_update(editor_pid: int, editor_exe: String) -> void:
	if not can_update():
		return
	# A running game is a Godot with the workspace open, which studio waits for.
	if _editor.is_playing():
		_editor.stop_playing()
	var started: float = now()
	var command: StudioCommand = StudioCommand.update_and_reopen(_dir, _bash, editor_pid,
			editor_exe)
	var opened: bool = opener.call(command)
	if not opened:
		_say.call("The update window couldn't be opened, so nothing was updated.", true)
		return
	_updating = true
	_asked_to_close = false
	_update_started = started
	_looks = 0
	last_update = null
	update_note = "Starting the update in its own window…"
	changed.emit()
	later.call(POLL_SECONDS, _poll_update)


# Only the report file is read, once a second, until the update has Godot's
# close in hand or is over.
func _poll_update() -> void:
	if not _updating:
		return
	var report: StudioStatus.UpdateReport = _update_report()
	var ours: bool = report != null and report.time >= floori(_update_started)
	if ours and FINAL.has(report.result):
		_end_update()
		_show_update(report, report.summary)
		return
	if not _asked_to_close:
		if report != null and report.is_waiting_since(_update_started):
			_asked_to_close = true
			update_note = "Godot is closing, and opens again when the update is done. If you " \
					+ "cancelled closing, close Godot yourself to carry on, or close the update " \
					+ "window to leave it."
			changed.emit()
			_editor.close_editor()
		elif now() - _update_started >= START_SECONDS:
			_end_update()
			_say.call("The update didn't start. Its window says why.", true)
			changed.emit()
			return
	else:
		_looks += 1
		if _looks % WINDOW_LOOKS == 0:
			refresh()
	later.call(POLL_SECONDS, _poll_update)


# Still here after asking to close: if no command is at work any more and the
# report never finished, the update's window was closed.
func _check_window() -> void:
	if not _updating or not _asked_to_close:
		return
	var report: StudioStatus.UpdateReport = _update_report()
	if report != null and FINAL.has(report.result):
		return
	_end_update()
	_say.call("The update window was closed, so Godot wasn't updated.", false)


func _end_update() -> void:
	_updating = false
	_asked_to_close = false
	update_note = ""


func _check_unfinished() -> void:
	if _unfinished == null:
		return
	var left: StudioStatus.UpdateReport = _unfinished
	_unfinished = null
	var says_now: StudioStatus.UpdateReport = _update_report()
	if says_now != null and FINAL.has(says_now.result):
		_show_update(says_now, says_now.summary)
	else:
		_show_update(left, "The update window was closed before it finished. Press Get updates " \
				+ "to try again.")


func _show_update(report: StudioStatus.UpdateReport, words: String) -> void:
	var key: String = str(report.time)
	if _memory.text(UPDATE_SHOWN) == key:
		return
	_memory.remember(UPDATE_SHOWN, key)
	report.summary = words
	last_update = report
	_say.call(words, not GOOD_RESULTS.has(report.result))
	changed.emit()


func _update_report() -> StudioStatus.UpdateReport:
	var path: String = StudioCommand.report_path(_dir)
	if not FileAccess.file_exists(path):
		return null
	var report: StudioStatus.UpdateReport = StudioStatus.parse_update_report(
			FileAccess.get_file_as_string(path))
	return report if report.valid else null


# What a command that didn't report printed: its own words, as far as three
# lines.
static func _first_words(result: SeJobs.Result) -> String:
	for text: String in [result.output, result.errors]:
		var lines: PackedStringArray = text.strip_edges().split("\n", false)
		if not lines.is_empty():
			return " ".join(lines.slice(0, 3)).strip_edges()
	return "studio didn't start."


func _after(seconds: float, then: Callable) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.create_timer(seconds).timeout.connect(then)


func _open_window(command: StudioCommand) -> bool:
	return OS.create_process(command.program, command.arguments, true) > 0
