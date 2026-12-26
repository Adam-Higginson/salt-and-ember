extends GameTestSuite
## The trail a build leaves to find a crash by (#1063).

var _folder: String = ""


func before_test() -> void:
	_folder = "user://trail_test_%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(_folder)
	CrashTrail.folder = _folder


func after_test() -> void:
	CrashTrail.stop()
	CrashTrail.folder = "user://"
	for file: String in DirAccess.get_files_at(_folder):
		DirAccess.remove_absolute(_folder.path_join(file))
	DirAccess.remove_absolute(_folder)


func test_every_line_is_on_disk_before_the_game_could_die() -> void:
	CrashTrail.start("first run")
	CrashTrail.note("talk twin to_the_wood")
	assert_str(_read("trail.log")).contains("talk twin to_the_wood")


func test_the_trail_of_a_run_that_never_quit_is_kept() -> void:
	CrashTrail.start("first run")
	CrashTrail.note("the last thing it did")
	CrashTrail.stop()
	assert_bool(CrashTrail.start("second run")).is_true()
	assert_str(_read("trail.crash.log")).contains("the last thing it did")
	CrashTrail.quit()
	# A run that quits properly leaves the crash where it is.
	assert_bool(CrashTrail.start("third run")).is_false()
	assert_str(_read("trail.crash.log")).contains("the last thing it did")


func test_nothing_is_written_until_a_trail_is_started() -> void:
	CrashTrail.note("a test, or a run from the editor")
	assert_bool(CrashTrail.is_kept()).is_false()
	assert_bool(FileAccess.file_exists(_folder.path_join("trail.log"))).is_false()


func _read(file: String) -> String:
	return FileAccess.get_file_as_string(_folder.path_join(file))
