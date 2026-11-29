extends GameTestSuite
## Tests for tools/capture/capture_naming.gd: output names that never collide.

const WHEN: Dictionary = {
	"year": 2026, "month": 11, "day": 28, "hour": 9, "minute": 5, "second": 7,
}


func test_the_run_id_has_the_time_and_the_process() -> void:
	assert_str(CaptureNaming.run_id(WHEN, 4321)).is_equal("20261128-090507-p4321")


func test_two_runs_in_the_same_second_get_different_ids() -> void:
	assert_str(CaptureNaming.run_id(WHEN, 1)).is_not_equal(CaptureNaming.run_id(WHEN, 2))


func test_slug_keeps_letters_and_digits_only() -> void:
	assert_str(CaptureNaming.slug("Hero View #2")).is_equal("hero-view-2")
	assert_str(CaptureNaming.slug("  --a__b--  ")).is_equal("a-b")
	assert_str(CaptureNaming.slug("***")).is_equal("x")
	assert_str(CaptureNaming.slug("")).is_equal("x")


func test_an_image_name_carries_scene_run_view_and_state() -> void:
	var run: String = CaptureNaming.run_id(WHEN, 7)
	var name: String = CaptureNaming.image_name(
			"res://scenes/prototype/intro/home_waters.tscn", run, "HeroView", "off")
	assert_str(name).is_equal("capture_home-waters_20261128-090507-p7_heroview_off.png")


func test_the_state_is_left_out_when_there_is_no_toggle() -> void:
	var name: String = CaptureNaming.image_name("res://a/b.tscn", "r1", "Door", "")
	assert_str(name).is_equal("capture_b_r1_door.png")


func test_two_runs_never_share_a_file_name() -> void:
	var names: Dictionary = {}
	for pid: int in [10, 11]:
		var run: String = CaptureNaming.run_id(WHEN, pid)
		for view: String in ["a", "b"]:
			for state: String in ["off", "on"]:
				names[CaptureNaming.image_name("res://s.tscn", run, view, state)] = true
		names[CaptureNaming.sheet_name("res://s.tscn", run)] = true
	# Two runs, each with 2 views x 2 states and a sheet.
	assert_int(names.size()).is_equal(10)


func test_is_inside_tells_a_folder_from_its_neighbours() -> void:
	assert_bool(CaptureNaming.is_inside("C:/Repo/shots", "C:/Repo")).is_true()
	assert_bool(CaptureNaming.is_inside("c:\\repo\\shots", "C:/Repo/")).is_true()
	assert_bool(CaptureNaming.is_inside("C:/Repo", "C:/Repo")).is_true()
	assert_bool(CaptureNaming.is_inside("C:/Repository", "C:/Repo")).is_false()
	assert_bool(CaptureNaming.is_inside("D:/shots", "C:/Repo")).is_false()


func test_a_sheet_can_never_share_a_name_with_a_view() -> void:
	var run: String = CaptureNaming.run_id(WHEN, 7)
	for view: String in ["sheet", "Sheet", "_sheet", "x__sheet", "__sheet"]:
		for state: String in ["", "on"]:
			assert_str(CaptureNaming.image_name("res://s.tscn", run, view, state)).is_not_equal(
					CaptureNaming.sheet_name("res://s.tscn", run))
	assert_str(CaptureNaming.sheet_name("res://s.tscn", run).to_lower()).contains("__sheet")


func test_res_and_user_paths_become_real_folders_before_the_repo_check() -> void:
	var project: String = ProjectSettings.globalize_path("res://")
	var out: String = CaptureNaming.normalise_dir("res://shots")
	assert_bool(out.is_absolute_path()).is_true()
	assert_bool(out.begins_with("res://")).is_false()
	assert_bool(CaptureNaming.is_inside(out, project)).is_true()
	assert_bool(CaptureNaming.is_inside(
			CaptureNaming.normalise_dir(project + "/../elsewhere"), project)).is_false()
	assert_bool(CaptureNaming.is_inside(
			CaptureNaming.normalise_dir(project + "/tools/../shots"), project)).is_true()
	assert_bool(CaptureNaming.normalise_dir("user://x").begins_with("user://")).is_false()
