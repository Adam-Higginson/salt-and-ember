extends GameTestSuite
## The Studio service: it runs only the studio command, only in the workspace,
## saves everything before a checkpoint or an update, and closes Godot only
## once an update says it is waiting. No test starts a program.

const BASH: String = "C:/somewhere/Git/bin/bash.exe"
const SCENE: String = "res://scenes/workshop/workshop.tscn"

var _editor: SeFakeEditor
var _services: SeServices
var _studio: SeStudio
var _folder: String
var _time: float = 5000.0
var _calls: Array[Dictionary] = []
var _laters: Array[Callable] = []
var _windows: Array[StudioCommand] = []
var _opens: bool = true
var _said: Array[String] = []


func before_test() -> void:
	_editor = SeFakeEditor.new()
	_services = SeServices.new(_editor)
	_studio = _services.studio
	_folder = ProjectSettings.globalize_path("user://se_studio%s_%d"
			% [OS.get_environment("TEST_SHARD"), OS.get_process_id()])
	_time = 5000.0
	_calls = []
	_laters = []
	_windows = []
	_opens = true
	_said = []
	_remove_report()
	_make_workspace(_folder)
	_services.status_message.connect(func(text: String, _bad: bool) -> void: _said.append(text))
	_studio.runner = func(kind: StringName, command: StudioCommand, finish_first: bool,
			done: Callable) -> void:
		_calls.append({"kind": kind, "command": command, "finish_first": finish_first,
				"done": done})
	_studio.later = func(_seconds: float, then: Callable) -> void: _laters.append(then)
	_studio.clock = func() -> float: return _time
	_studio.opener = func(command: StudioCommand) -> bool:
		_windows.append(command)
		return _opens
	_studio.set_up(_folder, BASH)


func after_test() -> void:
	_services.shutdown()
	_remove_report()
	await get_tree().process_frame


func test_a_copy_that_is_not_the_workspace_runs_nothing() -> void:
	_studio.set_up(_folder.path_join("not_there"), BASH)

	_studio.refresh()
	_studio.look_for_updates()
	assert_bool(_studio.checkpoint("A name")).is_false()
	assert_bool(_studio.update(1, "godot.exe")).is_false()
	_studio.read_last_update()

	assert_array(_calls).is_empty()
	assert_array(_windows).is_empty()
	assert_str(_studio.why_not()).contains("isn't your Studio workspace")


func test_without_git_bash_it_says_so_and_runs_nothing() -> void:
	_studio.set_up(_folder, "")

	_studio.refresh()

	assert_array(_calls).is_empty()
	assert_str(_studio.why_not()).contains("Git Bash")


func test_status_fills_the_footer_and_homes_line() -> void:
	_studio.refresh()
	_answer(SeStudio.STATUS_KIND, _status({"changed": "2", "checkpoint_time": "4640"}))

	assert_str(_studio.checkpoint_segment()).is_equal("checkpoint 6 min ago")
	assert_str(_studio.backup_segment()).is_equal("backed up")
	assert_str(_studio.summary_line()) \
			.is_equal("Checkpoint 6 min ago · 2 files changed since · backed up")
	assert_bool(_studio.needs_attention()).is_false()


func test_a_checkpoint_saves_everything_first() -> void:
	_editor.unsaved_paths = PackedStringArray([SCENE])

	assert_bool(_studio.checkpoint("Moved the rocks")).is_true()

	assert_array(_calls).is_empty()
	assert_bool(_services.save_first.is_asking()).is_true()

	_services.save_first.save_all_and_continue()

	assert_int(_editor.scene_saves).is_equal(1)
	assert_int(_calls.size()).is_equal(1)
	var command: StudioCommand = _calls[0]["command"]
	assert_array(command.arguments).contains(["checkpoint", "--from-editor", "--message-file"])
	assert_str(FileAccess.get_file_as_string(_folder.path_join(StudioCommand.MESSAGE_PATH))) \
			.is_equal("Moved the rocks")


func test_a_checkpoint_is_never_killed_and_closing_says_to_wait() -> void:
	_studio.checkpoint("A name")

	assert_bool(_calls[0]["finish_first"]).is_true()
	assert_str(_studio.closing_status()).contains("still being saved")

	_answer(SeStudio.CHECKPOINT_KIND, _saved("A name"))

	assert_str(_studio.closing_status()).is_empty()
	assert_array(_said).contains(["Checkpoint saved: A name"])


func test_reading_the_status_does_not_take_a_checkpoints_place() -> void:
	_studio.refresh()
	_studio.checkpoint("A name")
	_studio.refresh()

	assert_array(_kinds()).contains_exactly([SeStudio.STATUS_KIND, SeStudio.CHECKPOINT_KIND])

	_answer(SeStudio.STATUS_KIND, _status({}))

	assert_array(_kinds()).contains_exactly(
			[SeStudio.STATUS_KIND, SeStudio.CHECKPOINT_KIND, SeStudio.STATUS_KIND])


func test_a_checkpoint_with_no_message_is_not_made() -> void:
	assert_bool(_studio.checkpoint("   ")).is_false()

	assert_array(_calls).is_empty()


func test_a_refused_checkpoint_shows_the_commands_own_words() -> void:
	_studio.checkpoint("A name")

	_answer(SeStudio.CHECKPOINT_KIND, "format=1\nresult=refused\nreason=big_files\n"
			+ "message=A name\ntext=One file is too big for GitHub.\ntext=huge.png\n")

	assert_bool(_studio.last_checkpoint.saved()).is_false()
	assert_array(_said).contains(["One file is too big for GitHub. huge.png"])


func test_a_command_that_prints_no_report_is_said_as_it_is() -> void:
	_studio.checkpoint("A name")

	_answer(SeStudio.CHECKPOINT_KIND, "", "bash: studio.sh: No such file or directory")

	assert_str(_said[-1]).contains("No such file or directory")


func test_while_another_command_is_at_work_what_was_known_stays() -> void:
	_studio.refresh()
	_answer(SeStudio.STATUS_KIND, _status({"changed": "3"}))
	_studio.refresh()

	_answer(SeStudio.STATUS_KIND, "format=1\nrunning=yes\n")

	assert_bool(_studio.busy_elsewhere).is_true()
	assert_int(_studio.status.changed).is_equal(3)


func test_updates_waiting_are_read() -> void:
	_studio.look_for_updates()
	assert_bool(_studio.is_looking()).is_true()

	_answer(SeStudio.UPDATES_KIND, "format=1\nrunning=no\nchecked=yes\nwaiting=2\n"
			+ "change=A new lantern\nchange=Fix the door\nart_checked=yes\nart_waiting=no\n")

	assert_int(_studio.updates.waiting).is_equal(2)
	assert_array(_studio.updates.changes).contains_exactly(["A new lantern", "Fix the door"])


func test_an_update_closes_godot_only_once_it_is_waiting() -> void:
	_editor.playing = true
	_studio.update(42, "C:/Godot/godot.exe")

	assert_int(_editor.stops).is_equal(1)
	assert_int(_windows.size()).is_equal(1)
	assert_array(_windows[0].arguments).contains(["get-updates", "--reopen", "42"])
	assert_bool(_studio.can_checkpoint()).is_false()

	_report("waiting", _time - 100.0)
	_fire()

	assert_int(_editor.closes).is_equal(0)

	_report("waiting", _time)
	_fire()
	_fire()

	assert_int(_editor.closes).is_equal(1)


func test_an_update_saves_everything_first() -> void:
	_editor.unsaved_paths = PackedStringArray([SCENE])

	_studio.update(42, "godot.exe")

	assert_array(_windows).is_empty()

	_services.save_first.save_all_and_continue()

	assert_int(_editor.scene_saves).is_equal(1)
	assert_int(_windows.size()).is_equal(1)


func test_an_update_that_never_starts_is_given_up() -> void:
	_studio.update(42, "godot.exe")

	_time += SeStudio.START_SECONDS
	_fire()

	assert_bool(_studio.is_updating()).is_false()
	assert_int(_editor.closes).is_equal(0)
	assert_str(_said[-1]).contains("didn't start")
	assert_array(_laters).is_empty()


func test_a_window_that_will_not_open_leaves_godot_alone() -> void:
	_opens = false

	_studio.update(42, "godot.exe")

	assert_bool(_studio.is_updating()).is_false()
	assert_str(_said[-1]).contains("couldn't be opened")


func test_a_closed_update_window_is_noticed() -> void:
	_studio.update(42, "godot.exe")
	_report("waiting", _time)
	_fire()
	for look: int in SeStudio.WINDOW_LOOKS:
		_fire()

	_answer(SeStudio.STATUS_KIND, _status({}))

	assert_bool(_studio.is_updating()).is_false()
	assert_str(_said[-1]).contains("window was closed")


func test_the_last_updates_result_is_shown_once() -> void:
	_report("updated", 4000.0, "Updated: 2 changes.")

	_studio.read_last_update()

	assert_str(_studio.last_update.summary).is_equal("Updated: 2 changes.")
	assert_array(_said).contains_exactly(["Updated: 2 changes."])

	_studio.last_update = null
	_studio.read_last_update()

	assert_object(_studio.last_update).is_null()


func test_an_update_left_unfinished_with_nothing_running_was_closed() -> void:
	_report("running", 4000.0, "Updating. Keep the update window open.")

	_studio.read_last_update()

	assert_object(_studio.last_update).is_null()

	_answer(SeStudio.STATUS_KIND, _status({}))

	assert_str(_studio.last_update.summary).contains("closed before it finished")


func test_saves_read_the_status_once_they_stop() -> void:
	_studio.refresh_soon()
	_studio.refresh_soon()

	var waiting: Array[Callable] = _laters.duplicate()
	for then: Callable in waiting:
		then.call()

	assert_array(_kinds()).contains_exactly([SeStudio.STATUS_KIND])


func _make_workspace(folder: String) -> void:
	DirAccess.make_dir_recursive_absolute(folder.path_join(".git/studio"))
	var head: FileAccess = FileAccess.open(folder.path_join(".git/HEAD"), FileAccess.WRITE)
	head.store_string("ref: refs/heads/studio\n")


func _remove_report() -> void:
	var path: String = StudioCommand.report_path(_folder)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


func _report(result: String, time: float, summary: String = "Waiting.") -> void:
	var file: FileAccess = FileAccess.open(StudioCommand.report_path(_folder), FileAccess.WRITE)
	file.store_string("format=1\nresult=%s\ntime=%d\nwhen=Fri 04 Dec 16:02\nsummary=%s\n"
			% [result, int(time), summary])


func _status(changes: Dictionary) -> String:
	var values: Dictionary = {
		"running": "no", "on_studio_branch": "yes", "git_unfinished": "no",
		"interrupted_update": "no", "interrupted_go_back": "no", "changed": "0",
		"scenes_changed": "no", "checkpoint_time": "4990", "checkpoint_when": "Fri 04 Dec 15:20",
		"checkpoint_message": "Moved the rocks", "has_backup": "yes", "not_backed_up": "0",
		"art_changes": "0", "art_moved": "no", "art_unpushed": "no",
	}
	values.merge(changes, true)
	var text: String = "format=1\n"
	for key: String in values:
		text += "%s=%s\n" % [key, values[key]]
	return text


func _saved(message: String) -> String:
	return "format=1\nresult=ok\nmessage=%s\nfiles=1\nbacked_up=yes\nart_changes=0\n" % message


# Gives the oldest unanswered command of [param kind] what it printed.
func _answer(kind: StringName, output: String, errors: String = "") -> void:
	for call_made: Dictionary in _calls:
		if call_made["kind"] == kind and not call_made.has("answered"):
			call_made["answered"] = true
			var result: SeJobs.Result = SeJobs.Result.new()
			result.exit_code = 0
			result.output = output
			result.errors = errors
			var done: Callable = call_made["done"]
			done.call(result)
			return
	fail("no %s command is waiting" % kind)


func _kinds() -> Array[StringName]:
	var kinds: Array[StringName] = []
	for call_made: Dictionary in _calls:
		var kind: StringName = call_made["kind"]
		kinds.append(kind)
	return kinds


# Runs what was put off, as its time coming would.
func _fire() -> void:
	var due: Array[Callable] = _laters.duplicate()
	_laters.clear()
	for then: Callable in due:
		then.call()
