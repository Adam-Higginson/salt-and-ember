extends GameTestSuite
## Tests for "start the game here" (#350): the one-shot note the editor leaves.
## It counts once, only while fresh, and only in a game with a debugger, so
## test runs and headless checks never act on one.

const NOW: float = 1000000.0

# Worktrees and runs share the user folder: the name is this process's own.
var _path: String = "user://test_launch%s_%d.cfg" % [
		OS.get_environment("TEST_SHARD"), OS.get_process_id()]


func after_test() -> void:
	if FileAccess.file_exists(_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_path))


func test_a_fresh_note_is_read_by_a_game_with_a_debugger() -> void:
	var written: LaunchRequest = LaunchRequest.make(&"home_stew", "cutscene_demo.go",
			&"home_errand", &"stew")
	assert_int(written.write(_path, NOW)).is_equal(OK)

	var taken: LaunchRequest = LaunchRequest.take(_path, true, NOW + 2.0)

	assert_str(String(taken.moment)).is_equal("home_stew")
	assert_str(taken.run).is_equal("cutscene_demo.go")
	assert_str(String(taken.quest)).is_equal("home_errand")
	assert_str(String(taken.stage)).is_equal("stew")


func test_a_note_counts_once() -> void:
	LaunchRequest.make(&"home_stew").write(_path, NOW)

	assert_object(LaunchRequest.take(_path, true, NOW)).is_not_null()
	assert_object(LaunchRequest.take(_path, true, NOW)).is_null()
	assert_bool(FileAccess.file_exists(_path)).is_false()


func test_an_old_note_is_ignored_and_removed() -> void:
	LaunchRequest.make(&"home_stew").write(_path, NOW)

	var late: float = NOW + LaunchRequest.MAX_AGE_SECONDS
	assert_object(LaunchRequest.take(_path, true, late)).is_null()
	assert_bool(FileAccess.file_exists(_path)).is_false()


func test_without_a_debugger_a_fresh_note_is_left_for_the_game_it_was_for() -> void:
	LaunchRequest.make(&"home_stew").write(_path, NOW)

	assert_object(LaunchRequest.take(_path, false, NOW)).is_null()
	assert_bool(FileAccess.file_exists(_path)).is_true()


func test_without_a_debugger_an_old_note_is_still_removed() -> void:
	LaunchRequest.make(&"home_stew").write(_path, NOW)

	assert_object(LaunchRequest.take(_path, false, NOW + 60.0)).is_null()
	assert_bool(FileAccess.file_exists(_path)).is_false()


func test_a_broken_note_is_removed() -> void:
	var file: FileAccess = FileAccess.open(_path, FileAccess.WRITE)
	file.store_string("[launch]\nwritten_at=")
	file.close()

	assert_object(LaunchRequest.take(_path, true, NOW)).is_null()
	assert_bool(FileAccess.file_exists(_path)).is_false()


func test_a_test_run_never_honours_a_note() -> void:
	LaunchRequest.make(&"home_stew").write(_path)

	# The real hub, asked as it asks itself when the game starts.
	assert_bool(DebugTools.take_launch_request(_path, EngineDebugger.is_active())).is_false()

	assert_object(DebugTools.pending).is_null()
	assert_bool(DebugTools.link != null).is_equal(EngineDebugger.is_active())


func test_a_request_goes_through_a_message_unchanged() -> void:
	var sent: LaunchRequest = LaunchRequest.make(&"home_stew", "stew", &"home_errand", &"stew")

	var received: LaunchRequest = LaunchRequest.from_dict(sent.to_dict())

	assert_dict(received.to_dict()).is_equal(sent.to_dict())
	assert_object(LaunchRequest.from_dict({"run": "stew"})).is_null()
