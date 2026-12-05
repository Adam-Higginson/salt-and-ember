extends GameTestSuite
## The story check as the workspace runs it: here with a stand-in runner, so no
## second Godot is started.

var _problems: SeProblems
var _runs: Array[Callable] = []


func before_test() -> void:
	_runs.clear()
	_problems = SeProblems.new()
	_problems.kept_path = "user://se_problems%s_%d.txt" % [
			OS.get_environment("TEST_SHARD"), OS.get_process_id()]
	_problems.runner = func(done: Callable) -> void: _runs.append(done)


func after_test() -> void:
	if FileAccess.file_exists(_problems.kept_path):
		DirAccess.remove_absolute(_problems.kept_path)


func test_it_says_it_is_checking_then_what_it_found() -> void:
	_problems.check_now()
	assert_bool(_problems.is_checking()).is_true()

	_finish(_output(1))

	assert_int(_problems.state).is_equal(SeProblems.State.CHECKED)
	assert_int(_problems.error_count()).is_equal(1)
	assert_float(_problems.checked_at).is_greater(0.0)
	# Nothing was saved since, so coming back to Godot asks for no new check.
	assert_bool(_problems.check_if_files_changed()).is_false()


func test_a_check_that_does_not_finish_keeps_the_last_findings_and_says_so() -> void:
	_problems.check_now()
	_finish(_output(1))
	_problems.check_now()
	_finish("SCRIPT ERROR: it fell over")

	assert_int(_problems.state).is_equal(SeProblems.State.FAILED)
	assert_str(_problems.failure).is_not_empty()
	assert_int(_problems.error_count()).is_equal(1)


func test_only_one_runs_at_a_time_and_a_change_during_it_checks_again() -> void:
	_problems.check_now()
	_problems.check_now()
	assert_int(_runs.size()).is_equal(1)

	_finish(_output(0))
	await await_millis(int(SeProblems.QUIET_SECONDS * 1000.0) + 300)

	assert_int(_runs.size()).is_equal(2)


func test_several_saves_close_together_check_once_when_it_goes_quiet() -> void:
	for save: int in 3:
		_problems.request_soon()
	assert_int(_runs.size()).is_equal(0)

	await await_millis(int(SeProblems.QUIET_SECONDS * 1000.0) + 300)

	assert_int(_runs.size()).is_equal(1)


func test_the_next_editor_shows_the_last_result_at_once() -> void:
	_problems.check_now()
	_finish(_output(2))
	var next: SeProblems = SeProblems.new()
	next.kept_path = _problems.kept_path

	next.load_kept()

	assert_int(next.state).is_equal(SeProblems.State.CHECKED)
	assert_int(next.error_count()).is_equal(2)


# tools/studio/studio.sh refuses to update or go back while a Godot naming the
# workspace's folder runs; a headless one started with "--path ." is let be.
func test_its_godot_is_not_taken_for_one_the_user_has_open() -> void:
	var arguments: PackedStringArray = SeProblems.arguments()

	assert_array(Array(arguments)).contains(["--headless"])
	assert_str(arguments[arguments.find("--path") + 1]).is_equal(".")
	for argument: String in arguments:
		assert_str(argument).not_contains(ProjectSettings.globalize_path("res://"))


func test_nothing_runs_without_a_runner() -> void:
	var idle: SeProblems = SeProblems.new()

	idle.check_now()
	idle.check_if_never()
	idle.request_soon()

	assert_int(idle.state).is_equal(SeProblems.State.NEVER)


# It once watched the project's top folder instead of these, so coming back
# from editing a conversation checked nothing.
func test_it_watches_the_story_files() -> void:
	var files: PackedStringArray = SeProblems.watched_files()

	assert_array(Array(files)).contains(
			["res://data/dialogue/workshop.dlg", "res://data/story/registry.txt",
			"res://data/beats/workshop.tres", "res://data/quests/home_errand.tres"])
	for path: String in files:
		assert_str(path).starts_with("res://data/")


func test_a_changed_or_new_file_changes_the_fingerprint() -> void:
	var path: String = "user://se_watched%s_%d.dlg" % [
			OS.get_environment("TEST_SHARD"), OS.get_process_id()]
	var nothing: String = SeProblems.fingerprint(PackedStringArray())
	FileAccess.open(path, FileAccess.WRITE).close()
	var first: String = SeProblems.fingerprint(PackedStringArray([path]))
	# Files' times are kept to the second, and tests run faster than the clock.
	OS.delay_msec(1100)
	FileAccess.open(path, FileAccess.WRITE).close()

	assert_str(first).is_not_equal(nothing)
	assert_str(SeProblems.fingerprint(PackedStringArray([path]))).is_not_equal(first)
	DirAccess.remove_absolute(path)


func _finish(output: String) -> void:
	var done: Callable = _runs.back()
	done.call(output)


func _output(errors: int) -> String:
	var lines: PackedStringArray = PackedStringArray()
	for index: int in errors:
		lines.append(StoryReport.line_for("error", "flag", "talk.dlg line %d" % index, "bad"))
	lines.append(StoryReport.done_line(errors, 0))
	return "\n".join(lines)
