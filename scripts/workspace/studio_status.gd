@tool
class_name StudioStatus
extends RefCounted
## What `studio status --plain` says (#350), read from its "key=value" lines.
## The other reports studio.sh writes for the editor are read here too:
## [method parse_updates], [method parse_checkpoint] and
## [method parse_update_report]. Nothing here runs anything.
##
## @tool because the editor workspace calls it: without it, it would fail only
## in the editor, where tests don't run.

## Whether this was a report of this kind at all. False for a refusal (which
## studio.sh prints as plain words) and for a format this can't read.
var valid: bool = false
## A studio command is running, so nothing else was reported.
var running: bool = false
var on_studio_branch: bool = false
## Someone left a Git merge or rebase half done.
var git_unfinished: bool = false
var interrupted_update: bool = false
var interrupted_go_back: bool = false
## The checkpoint to go back to after an interrupted go-back.
var go_back_number: int = 0
## Files changed since the last checkpoint.
var changed: int = 0
var scenes_changed: bool = false
## Up to 100 of them, each as Git marks it, a space, and its path: "M a.tscn".
var files: PackedStringArray = []
## Unix time of the last checkpoint.
var checkpoint_time: int = 0
## The same, in words: "Fri 04 Dec 15:20".
var checkpoint_when: String = ""
var checkpoint_message: String = ""
## False until anything has ever been backed up.
var has_backup: bool = false
var not_backed_up: int = 0
## Art files that are new or changed and in no art revision.
var art_changes: int = 0
## The art has moved since the last checkpoint.
var art_moved: bool = false
## The art's revision isn't in the art repository yet.
var art_unpushed: bool = false


## The lines of one report: each key's values, in the order printed.
class Report:
	var _values: Dictionary[String, PackedStringArray] = {}


	static func read(text: String) -> Report:
		var report: Report = Report.new()
		for line: String in text.split("\n", false):
			var at: int = line.find("=")
			if at <= 0:
				continue
			var key: String = line.left(at)
			var values: PackedStringArray = report._values.get(key, PackedStringArray())
			values.append(line.substr(at + 1).trim_suffix("\r"))
			report._values[key] = values
		return report


	## Whether it is in the format this reads, and says [param key].
	func has(key: String) -> bool:
		return value("format") == "1" and _values.has(key)


	func values(key: String) -> PackedStringArray:
		return _values.get(key, PackedStringArray())


	func value(key: String) -> String:
		var found: PackedStringArray = values(key)
		return "" if found.is_empty() else found[0]


	func flag(key: String) -> bool:
		return value(key) == "yes"


	func number(key: String) -> int:
		return value(key).to_int()


## What `studio updates-waiting` says.
class Updates:
	var valid: bool = false
	## A studio command is running, so nothing was looked at.
	var running: bool = false
	## Whether GitHub answered about the game. If not, [member waiting] says
	## nothing.
	var checked: bool = false
	## Merged changes the workspace hasn't got.
	var waiting: int = 0
	## Their titles, newest first, at most 12 and then "and 3 more".
	var changes: PackedStringArray = []
	var art_checked: bool = false
	var art_waiting: bool = false


## What `studio checkpoint --from-editor` says.
class Checkpoint:
	var valid: bool = false
	## "ok", "refused" (nothing saved) or "failed" (nothing saved, unforeseen).
	var result: String = ""
	## Why it was refused: "locked", "big_files", "no_message" and so on.
	var reason: String = ""
	var message: String = ""
	var files: int = 0
	var backed_up: bool = false
	var art_changes: int = 0
	## What the command would have told a person, line by line.
	var text: PackedStringArray = []


	func saved() -> bool:
		return result == "ok"


## What `studio get-updates --reopen` leaves in .git/studio/last_update.
class UpdateReport:
	var valid: bool = false
	## "waiting" (for Godot to close), "running", "updated", "up_to_date",
	## "put_back", "not_updated", "timed_out" or "unfinished".
	var result: String = ""
	## Unix time it was written.
	var time: int = 0
	var when: String = ""
	## One plain sentence.
	var summary: String = ""
	## The end of what the update window showed.
	var text: PackedStringArray = []


	## Whether an update started at [param started] (Unix time) is now waiting
	## for Godot to close. Only then should the editor close: a command that was
	## refused writes nothing.
	func is_waiting_since(started: float) -> bool:
		return valid and result == "waiting" and time >= floori(started)


static func parse(text: String) -> StudioStatus:
	var report: Report = Report.read(text)
	var status: StudioStatus = StudioStatus.new()
	status.valid = report.has("running")
	if not status.valid:
		return status
	status.running = report.flag("running")
	status.on_studio_branch = report.flag("on_studio_branch")
	status.git_unfinished = report.flag("git_unfinished")
	status.interrupted_update = report.flag("interrupted_update")
	status.interrupted_go_back = report.flag("interrupted_go_back")
	status.go_back_number = report.number("go_back_number")
	status.changed = report.number("changed")
	status.scenes_changed = report.flag("scenes_changed")
	status.files = report.values("file")
	status.checkpoint_time = report.number("checkpoint_time")
	status.checkpoint_when = report.value("checkpoint_when")
	status.checkpoint_message = report.value("checkpoint_message")
	status.has_backup = report.flag("has_backup")
	status.not_backed_up = report.number("not_backed_up")
	status.art_changes = report.number("art_changes")
	status.art_moved = report.flag("art_moved")
	status.art_unpushed = report.flag("art_unpushed")
	return status


static func parse_updates(text: String) -> Updates:
	var report: Report = Report.read(text)
	var updates: Updates = Updates.new()
	updates.valid = report.has("running")
	if not updates.valid:
		return updates
	updates.running = report.flag("running")
	updates.checked = report.flag("checked")
	updates.waiting = report.number("waiting")
	updates.changes = report.values("change")
	updates.art_checked = report.flag("art_checked")
	updates.art_waiting = report.flag("art_waiting")
	return updates


static func parse_checkpoint(text: String) -> Checkpoint:
	var report: Report = Report.read(text)
	var checkpoint: Checkpoint = Checkpoint.new()
	checkpoint.valid = report.has("result")
	if not checkpoint.valid:
		return checkpoint
	checkpoint.result = report.value("result")
	checkpoint.reason = report.value("reason")
	checkpoint.message = report.value("message")
	checkpoint.files = report.number("files")
	checkpoint.backed_up = report.flag("backed_up")
	checkpoint.art_changes = report.number("art_changes")
	checkpoint.text = report.values("text")
	return checkpoint


static func parse_update_report(text: String) -> UpdateReport:
	var report: Report = Report.read(text)
	var update: UpdateReport = UpdateReport.new()
	update.valid = report.has("result")
	if not update.valid:
		return update
	update.result = report.value("result")
	update.time = report.number("time")
	update.when = report.value("when")
	update.summary = report.value("summary")
	update.text = report.values("text")
	return update
