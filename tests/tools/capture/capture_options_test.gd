extends GameTestSuite
## Tests for tools/capture/capture_options.gd: the capture tool's command line.

const GOOD: PackedStringArray = [
	"--scene", "res://scenes/prototype/galley.tscn", "--out", "C:/shots",
]


func _parse(extra: PackedStringArray = []) -> CaptureOptions:
	return CaptureOptions.parse(GOOD + extra)


func test_a_minimal_command_line_is_fine_and_uses_the_scene_camera() -> void:
	var opts: CaptureOptions = _parse()
	assert_array(opts.errors).is_empty()
	assert_str(opts.scene).is_equal("res://scenes/prototype/galley.tscn")
	assert_array(opts.view_names).contains_exactly(["scene"])
	assert_int(opts.settle).is_equal(CaptureOptions.DEFAULT_SETTLE)
	assert_bool(opts.freeze).is_false()


func test_views_are_split_on_commas() -> void:
	var opts: CaptureOptions = _parse(["--views", "HeroView, Doorway,scene"])
	assert_array(opts.errors).is_empty()
	assert_array(opts.view_names).contains_exactly(["HeroView", "Doorway", "scene"])


func test_options_can_use_equals() -> void:
	var opts: CaptureOptions = _parse(["--settle=30", "--size=1600x900", "--freeze"])
	assert_array(opts.errors).is_empty()
	assert_int(opts.settle).is_equal(30)
	assert_vector(opts.size).is_equal(Vector2i(1600, 900))
	assert_bool(opts.freeze).is_true()


func test_toggles_can_be_repeated() -> void:
	var opts: CaptureOptions = _parse(
			["--toggle", "Island/Fog:visible", "--toggle", "Lamp:enabled"])
	assert_array(opts.errors).is_empty()
	assert_int(opts.toggles.size()).is_equal(2)
	assert_str(opts.toggles[0]["path"]).is_equal("Island/Fog")
	assert_str(opts.toggles[0]["property"]).is_equal("visible")


func test_a_toggle_without_a_property_is_an_error() -> void:
	assert_array(_parse(["--toggle", "Fog"]).errors).is_not_empty()
	assert_array(_parse(["--toggle", "Fog:"]).errors).is_not_empty()


func test_a_missing_scene_or_out_folder_is_an_error() -> void:
	assert_array(CaptureOptions.parse(["--out", "C:/shots"]).errors).is_not_empty()
	assert_array(CaptureOptions.parse(["--scene", "res://a.tscn"]).errors).is_not_empty()


func test_the_out_folder_must_be_absolute_and_the_scene_a_res_path() -> void:
	assert_array(CaptureOptions.parse(
			["--scene", "res://a.tscn", "--out", "shots"]).errors).is_not_empty()
	assert_array(CaptureOptions.parse(
			["--scene", "a.tscn", "--out", "C:/shots"]).errors).is_not_empty()


func test_unknown_options_and_stray_words_are_errors() -> void:
	assert_array(_parse(["--bogus"]).errors).is_not_empty()
	assert_array(_parse(["stray"]).errors).is_not_empty()
	assert_array(_parse(["--views"]).errors).is_not_empty()


func test_bad_numbers_are_errors() -> void:
	assert_array(_parse(["--settle", "soon"]).errors).is_not_empty()
	assert_array(_parse(["--settle", "-4"]).errors).is_not_empty()
	assert_array(_parse(["--fov", "300"]).errors).is_not_empty()
	assert_array(_parse(["--size", "big"]).errors).is_not_empty()


func test_an_empty_views_list_is_an_error() -> void:
	assert_array(_parse(["--views", ","]).errors).is_not_empty()


func test_a_views_file_means_no_scene_camera_unless_asked_for() -> void:
	var opts: CaptureOptions = _parse(["--views-file", "C:/views.json"])
	assert_array(opts.errors).is_empty()
	assert_array(opts.view_names).is_empty()


func test_parse_size() -> void:
	assert_vector(CaptureOptions.parse_size("1600x900")).is_equal(Vector2i(1600, 900))
	assert_vector(CaptureOptions.parse_size("1600X900")).is_equal(Vector2i(1600, 900))
	assert_vector(CaptureOptions.parse_size("1600")).is_equal(Vector2i.ZERO)
	assert_vector(CaptureOptions.parse_size("10x10")).is_equal(Vector2i.ZERO)


func test_a_varied_value_may_hold_commas_of_its_own() -> void:
	# A position is three numbers. Splitting on every comma made Vector3(0,
	# 0.3, 0) into three values, so nothing moved and the sheet showed six
	# columns of the same picture (#616).
	var values: PackedStringArray = CaptureOptions.split_values(
			"Vector3(0, 0, 0),Vector3(0, 0.3, 0)")
	assert_array(values).is_equal(["Vector3(0, 0, 0)", "Vector3(0, 0.3, 0)"])


func test_plain_values_still_split() -> void:
	assert_array(CaptureOptions.split_values("1,2.5,true")).is_equal(["1", "2.5", "true"])
	assert_array(CaptureOptions.split_values(" a , b ")).is_equal(["a", "b"])
	assert_array(CaptureOptions.split_values("")).is_empty()


func test_varying_a_position_is_read_as_one_value_each() -> void:
	var opts: CaptureOptions = _parse(["--scene", "res://x.tscn", "--out", "C:/out",
			"--vary", "Rig:position=Vector3(0, 0, 0),Vector3(0, 0.6, 0)"])
	assert_array(opts.errors).is_empty()
	var values: PackedStringArray = opts.vary["values"]
	assert_array(values).is_equal(["Vector3(0, 0, 0)", "Vector3(0, 0.6, 0)"])
