extends GameTestSuite
## Tests for the settings kept between runs (#669): the render scale, the
## frame-rate cap and how much of the world is drawn (#714) step through
## what's offered, and everything saved comes back.

## This copy's own file: several copies of Godot run the tests at once.
var _file: String = "user://test_settings%s_%d.cfg" % [OS.get_environment("TEST_SHARD"),
		OS.get_process_id()]


func after_test() -> void:
	GameSettings.path = ""
	GameSettings.restore_defaults()
	DirAccess.remove_absolute(_file)


func test_the_game_starts_at_the_projects_render_scale_with_no_cap() -> void:
	assert_float(GameSettings.render_scale()).is_equal_approx(
			GameSettings.default_render_scale(), 0.001)
	assert_int(GameSettings.frame_cap()).is_equal(0)
	assert_str(GameSettings.frame_cap_text()).is_equal("Frame rate cap: Off")


func test_the_render_scale_steps_through_those_offered_and_round_again() -> void:
	var seen: Array[float] = []
	for i: int in GameSettings.RENDER_SCALES.size():
		seen.append(GameSettings.render_scale())
		GameSettings.next_render_scale()
	assert_float(GameSettings.render_scale()).is_equal_approx(seen[0], 0.001)
	for scale: float in GameSettings.RENDER_SCALES:
		assert_bool(seen.has(scale)).is_true()
	GameSettings.set_render_scale(1.0)
	assert_float(get_tree().root.scaling_3d_scale).is_equal_approx(1.0, 0.001)
	assert_str(GameSettings.render_scale_text()).is_equal("Render scale: 100%")


func test_the_frame_cap_steps_through_those_offered_and_round_again() -> void:
	var seen: Array[int] = []
	for i: int in GameSettings.FRAME_CAPS.size():
		seen.append(GameSettings.frame_cap())
		GameSettings.next_frame_cap()
	assert_int(GameSettings.frame_cap()).is_equal(0)
	assert_array(seen).contains_exactly_in_any_order(Array(GameSettings.FRAME_CAPS))
	GameSettings.set_frame_cap(60)
	assert_int(Engine.max_fps).is_equal(60)
	assert_str(GameSettings.frame_cap_text()).is_equal("Frame rate cap: 60")


func test_what_was_set_comes_back_next_time() -> void:
	GameSettings.path = _file
	GameSettings.set_volume(0.3)
	GameSettings.set_talking(0.4)
	GameSettings.set_render_scale(1.0)
	GameSettings.set_frame_cap(120)
	GameSettings.restore_defaults()
	assert_float(GameSettings.talking()).is_equal(1.0)
	assert_int(GameSettings.frame_cap()).is_equal(0)

	GameSettings.load_saved()

	assert_float(GameSettings.volume()).is_equal_approx(0.3, 0.01)
	assert_float(GameSettings.talking()).is_equal_approx(0.4, 0.01)
	assert_float(GameSettings.render_scale()).is_equal_approx(1.0, 0.001)
	assert_int(GameSettings.frame_cap()).is_equal(120)


func test_the_whole_picture_is_drawn_until_something_is_set() -> void:
	assert_int(GameSettings.shadow_level()).is_equal(0)
	assert_bool(GameSettings.stone_shadows()).is_true()
	assert_int(GameSettings.draw_distance()).is_equal(0)
	assert_str(GameSettings.shadows_text()).is_equal("Shadows: High")
	assert_str(GameSettings.draw_distance_text()).is_equal("Draw distance: Far")


func test_the_shadows_and_draw_distance_step_through_those_offered_and_round_again() -> void:
	var shadows: Array[String] = []
	for i: int in GameSettings.SHADOW_LEVELS.size():
		shadows.append(GameSettings.shadows_text())
		GameSettings.next_shadow_level()
	assert_int(GameSettings.shadow_level()).is_equal(0)
	assert_int(shadows.size()).is_equal(GameSettings.SHADOW_LEVELS.size())
	for level: String in GameSettings.SHADOW_LEVELS:
		assert_bool(shadows.has("Shadows: " + level)).is_true()
	var distances: Array[String] = []
	for i: int in GameSettings.DRAW_DISTANCES.size():
		distances.append(GameSettings.draw_distance_text())
		GameSettings.next_draw_distance()
	assert_int(GameSettings.draw_distance()).is_equal(0)
	for distance: String in GameSettings.DRAW_DISTANCES:
		assert_bool(distances.has("Draw distance: " + distance)).is_true()


func test_the_picture_settings_come_back_next_time() -> void:
	GameSettings.path = _file
	GameSettings.set_shadow_level(2)
	GameSettings.set_stone_shadows(false)
	GameSettings.set_draw_distance(1)
	GameSettings.set_lamp_shadows(false)
	GameSettings.set_grass(2)
	GameSettings.set_effects(1)
	GameSettings.restore_defaults()
	assert_int(GameSettings.shadow_level()).is_equal(0)

	GameSettings.load_saved()

	assert_int(GameSettings.shadow_level()).is_equal(2)
	assert_bool(GameSettings.stone_shadows()).is_false()
	assert_int(GameSettings.draw_distance()).is_equal(1)
	assert_bool(GameSettings.lamp_shadows()).is_false()
	assert_int(GameSettings.grass()).is_equal(2)
	assert_int(GameSettings.effects()).is_equal(1)


func test_settings_saved_before_the_new_ones_keep_their_own_and_the_full_rest() -> void:
	# A file from before #928: nobody's picture may change under them.
	var file: ConfigFile = ConfigFile.new()
	file.set_value("display", "render_scale", 1.25)
	file.set_value("display", "shadows", "Medium")
	file.save(_file)
	GameSettings.path = _file

	GameSettings.load_saved()

	assert_float(GameSettings.render_scale()).is_equal_approx(1.25, 0.001)
	assert_int(GameSettings.shadow_level()).is_equal(1)
	assert_bool(GameSettings.lamp_shadows()).is_true()
	assert_int(GameSettings.grass()).is_equal(0)
	assert_int(GameSettings.effects()).is_equal(0)


func test_drawn_smaller_than_the_window_the_picture_is_fitted_with_fsr() -> void:
	for scale: float in GameSettings.RENDER_SCALES:
		GameSettings.set_render_scale(scale)
		assert_int(get_tree().root.scaling_3d_mode).is_equal(
				Viewport.SCALING_3D_MODE_FSR if scale < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR)
		assert_bool(GameSettings.render_scale_text().contains("FSR")).is_equal(scale < 1.0)


func test_picture_settings_not_offered_are_read_as_the_whole_picture() -> void:
	var file: ConfigFile = ConfigFile.new()
	file.set_value("display", "shadows", "Ultra")
	file.set_value("display", "stone_shadows", "maybe")
	file.set_value("display", "draw_distance", 3)
	file.save(_file)
	GameSettings.path = _file

	GameSettings.load_saved()

	assert_int(GameSettings.shadow_level()).is_equal(0)
	assert_bool(GameSettings.stone_shadows()).is_true()
	assert_int(GameSettings.draw_distance()).is_equal(0)


func test_a_mute_comes_back_muted_and_unmutes_to_its_level() -> void:
	GameSettings.path = _file
	GameSettings.set_volume(0.6)
	GameSettings.toggle_sound()
	GameSettings.restore_defaults()

	GameSettings.load_saved()

	assert_float(GameSettings.volume()).is_equal(0.0)
	GameSettings.toggle_sound()
	assert_float(GameSettings.volume()).is_equal_approx(0.6, 0.01)


func test_a_file_with_values_not_offered_is_read_as_the_nearest_or_none() -> void:
	var file: ConfigFile = ConfigFile.new()
	file.set_value("display", "render_scale", 1.3)
	file.set_value("display", "frame_cap", 75)
	file.set_value("audio", "volume", "loud")
	file.save(_file)
	GameSettings.path = _file

	GameSettings.load_saved()

	assert_float(GameSettings.render_scale()).is_equal_approx(1.25, 0.001)
	assert_int(GameSettings.frame_cap()).is_equal(0)
	assert_float(GameSettings.volume()).is_equal_approx(1.0, 0.01)


func test_with_no_file_named_nothing_is_kept() -> void:
	# The test base sets no file, so the player's own settings are never touched.
	assert_str(GameSettings.path).is_empty()
	GameSettings.set_frame_cap(60)
	assert_bool(FileAccess.file_exists(_file)).is_false()


func test_the_fading_hud_is_on_until_turned_off_and_is_kept() -> void:
	assert_bool(GameSettings.fades_hud()).is_true()
	GameSettings.path = _file
	GameSettings.toggle_hud_fades()
	GameSettings.learn_show_hud()
	GameSettings.restore_defaults()
	assert_bool(GameSettings.fades_hud()).is_true()
	GameSettings.load_saved()
	assert_bool(GameSettings.fades_hud()).is_false()
	assert_bool(GameSettings.knows_show_hud).is_true()


func test_high_contrast_keeps_the_hud_up() -> void:
	GameSettings.set_interface(false, true)
	assert_bool(GameSettings.fades_hud()).is_false()


func test_interface_options_round_trip_and_old_files_keep_the_defaults() -> void:
	GameSettings.path = _file
	GameSettings.set_interface(true, true)
	GameSettings.restore_defaults()
	GameSettings.load_saved()
	assert_bool(GameSettings.steady_hud).is_true()
	assert_bool(GameSettings.high_contrast).is_true()
	var older: ConfigFile = ConfigFile.new()
	older.set_value("audio", "volume", 0.5)
	assert_int(older.save(_file)).is_equal(OK)
	GameSettings.load_saved()
	assert_bool(GameSettings.steady_hud).is_false()
	assert_bool(GameSettings.high_contrast).is_false()
