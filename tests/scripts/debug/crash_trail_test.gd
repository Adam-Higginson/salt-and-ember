extends GameTestSuite
## The trail a build leaves to find a crash by (#1063).

const TrailKeeper = preload("res://scripts/debug/trail_keeper.gd")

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


func test_an_earlier_crash_survives_a_later_one() -> void:
	CrashTrail.start("first crash")
	CrashTrail.stop()
	CrashTrail.start("second crash")
	CrashTrail.stop()
	CrashTrail.start("third run")
	assert_str(_read("trail.crash.log")).contains("second crash")
	assert_str(_read("trail.crash.2.log")).contains("first crash")


# Only a build makes one, so nothing else would run it.
func test_the_keeper_writes_the_story_and_memory_and_says_it_quit() -> void:
	var keeper: Node = TrailKeeper.new()
	Game.add_child(keeper)
	Game.dialogue.set_flag(&"home_lamp")
	await await_idle_frame()
	await await_idle_frame()
	# A loaded voyage sets no flags one by one: the whole story is noted again.
	Game.dialogue.restore({"home_oil": 1})
	await get_tree().create_timer(2.2).timeout
	keeper.free()
	var trail: String = _read("trail.log")
	assert_str(trail).contains("flag home_lamp=1")
	assert_str(trail).contains("memory video=")
	assert_str(trail).contains("story ")
	assert_str(trail).contains("home_oil")
	var free_mb: int = trail.get_slice("free_ram=", 1).get_slice("MB", 0).to_int()
	var physical: int = OS.get_memory_info().get("physical", 0)
	assert_int(free_mb).is_less_equal(physical >> 20)
	assert_str(trail.strip_edges()).ends_with(CrashTrail.QUIT)


func _read(file: String) -> String:
	return FileAccess.get_file_as_string(_folder.path_join(file))
