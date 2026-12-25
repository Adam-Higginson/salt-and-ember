extends GameTestSuite
## Tests for the Resolution setting (#1010). The tests have no screen, so a
## stand-in is the one the game covers.

const TV: Vector2i = Vector2i(3840, 2160)

var _file: String = "user://test_resolution%s_%d.cfg" % [OS.get_environment("TEST_SHARD"),
		OS.get_process_id()]


## Says DLSS works here.
class FakeAddon extends RefCounted:
	var dlss_enabled: bool = false
	var dlss_quality: int = 0


	func is_dlss_supported() -> bool:
		return true


func before_test() -> void:
	Resolution.stand_in = TV
	GameSettings.restore_defaults()


func after_test() -> void:
	Resolution.stand_in = Vector2i.ZERO
	Dlss.stand_in = null
	GameSettings.path = ""
	GameSettings.restore_defaults()
	DirAccess.remove_absolute(_file)


func test_it_starts_at_the_screens_own_and_steps_down_and_round_again() -> void:
	GameSettings.set_render_scale(1.0)
	var own: String = GameSettings.resolution_text()
	assert_str(own).contains(Resolution.words(TV))
	var last: float = _drawn_at()
	assert_float(last).is_equal_approx(1.0, 0.001)
	for i: int in Resolution.heights_for(TV).size() - 1:
		GameSettings.next_resolution()
		assert_float(_drawn_at()).is_less(last)
		last = _drawn_at()
	GameSettings.next_resolution()
	assert_str(GameSettings.resolution_text()).is_equal(own)
	assert_float(_drawn_at()).is_equal_approx(1.0, 0.001)


func test_nothing_bigger_than_the_screen_is_offered_and_its_shape_is_kept() -> void:
	for screen: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1600), Vector2i(3440, 1440), TV]:
		for height: int in Resolution.heights_for(screen):
			var size: Vector2i = Resolution.size_for(height, screen)
			assert_int(size.y).is_less_equal(screen.y)
			assert_float(float(size.x) / size.y).is_equal_approx(float(screen.x) / screen.y, 0.01)


func test_the_render_scale_is_a_share_of_it_and_stays_the_players_own() -> void:
	GameSettings.set_render_scale(1.5)
	GameSettings.set_resolution(1080)
	assert_float(GameSettings.render_scale()).is_equal_approx(1.5, 0.001)
	assert_float(_drawn_at()).is_equal_approx(0.75, 0.001)
	assert_int(get_tree().root.scaling_3d_mode).is_equal(Viewport.SCALING_3D_MODE_FSR)
	GameSettings.next_render_scale()
	assert_float(GameSettings.render_scale()).is_equal_approx(1.25, 0.001)
	assert_float(_drawn_at()).is_equal_approx(0.625, 0.001)


func test_a_preset_leaves_it_alone_and_still_knows_itself() -> void:
	GameSettings.set_resolution(1080)
	for preset: GraphicsPreset in GraphicsPreset.all():
		preset.use()
		assert_object(GraphicsPreset.now()).is_same(preset)
		assert_float(_drawn_at()).is_equal_approx(preset.render_scale * 0.5, 0.001)


func test_another_screen_or_a_window_fits_it_again() -> void:
	GameSettings.set_render_scale(1.0)
	GameSettings.set_resolution(1080)
	Resolution.stand_in = Vector2i(2560, 1440)
	GameSettings.refit()
	assert_float(_drawn_at()).is_equal_approx(0.75, 0.001)
	# A screen no bigger than the choice, then a window, are drawn whole.
	for smaller: Vector2i in [Vector2i(1280, 720), Vector2i.ZERO]:
		Resolution.stand_in = smaller
		GameSettings.refit()
		assert_float(_drawn_at()).is_equal_approx(1.0, 0.001)
	Resolution.stand_in = TV
	GameSettings.refit()
	assert_float(_drawn_at()).is_equal_approx(0.5, 0.001)


func test_dlss_decides_it_while_on_and_gives_it_back() -> void:
	Dlss.stand_in = FakeAddon.new()
	GameSettings.set_render_scale(1.0)
	GameSettings.set_resolution(1080)
	GameSettings.set_dlss(Dlss.MODES.find("Quality"))
	assert_str(GameSettings.resolution_text()).contains("DLSS")
	GameSettings.next_resolution()
	GameSettings.set_dlss(Dlss.OFF)
	for i: int in 4:
		await get_tree().process_frame
	assert_str(GameSettings.resolution_text()).contains("1920x1080")
	assert_float(_drawn_at()).is_equal_approx(0.5, 0.001)


func test_it_comes_back_next_time_and_an_unknown_one_is_the_screens_own() -> void:
	GameSettings.path = _file
	GameSettings.set_render_scale(1.25)
	GameSettings.set_resolution(1440)
	var said: String = GameSettings.resolution_text()
	GameSettings.path = ""
	GameSettings.restore_defaults()
	assert_str(GameSettings.resolution_text()).is_not_equal(said)
	GameSettings.path = _file
	GameSettings.load_saved()
	assert_str(GameSettings.resolution_text()).is_equal(said)
	assert_float(GameSettings.render_scale()).is_equal_approx(1.25, 0.001)
	var file: ConfigFile = ConfigFile.new()
	file.set_value("display", "resolution", 1234)
	file.set_value("display", "window", "big")
	file.save(_file)
	GameSettings.load_saved()
	assert_str(GameSettings.resolution_text()).contains(Resolution.words(TV))


func test_a_height_kept_from_a_bigger_screen_still_steps_down_at_once() -> void:
	GameSettings.set_resolution(1440)
	Resolution.stand_in = Vector2i(1920, 1080)
	var shown: String = GameSettings.resolution_text()
	assert_str(shown).contains("1920x1080")
	GameSettings.next_resolution()
	assert_str(GameSettings.resolution_text()).is_not_equal(shown)


func test_the_game_refits_it_when_what_it_covers_changes_size() -> void:
	GameSettings.set_render_scale(1.0)
	GameSettings.set_resolution(1080)
	Resolution.stand_in = Vector2i(2560, 1440)
	get_tree().root.size_changed.emit()
	assert_float(_drawn_at()).is_equal_approx(0.75, 0.001)


func test_a_stage_and_a_window_pane_follow_it_as_it_changes() -> void:
	var view: StageView = auto_free(StageView.new())
	var world: SubViewport = SubViewport.new()
	world.name = "World"
	view.add_child(world)
	var picture: TextureRect = TextureRect.new()
	picture.name = "Picture"
	view.add_child(picture)
	add_child(view)
	var pane: PortalWindow = auto_free(PortalWindow.new())
	pane.resolution = 1.0
	GameSettings.set_render_scale(1.0)
	var whole: Vector2i = pane.render_size(world, GameSettings.view_scale())
	assert_vector(whole).is_equal(world.size)

	GameSettings.set_resolution(1080)

	assert_float(world.scaling_3d_scale).is_equal_approx(0.5, 0.001)
	assert_int(world.scaling_3d_mode).is_equal(Viewport.SCALING_3D_MODE_FSR)
	assert_vector(pane.render_size(world, GameSettings.view_scale())).is_equal(whole / 2)
	# More than the window's own size is for the main view alone.
	GameSettings.set_resolution(Resolution.NATIVE)
	GameSettings.set_render_scale(1.5)
	assert_float(world.scaling_3d_scale).is_equal_approx(1.0, 0.001)


func test_a_window_size_is_kept_from_one_run_to_the_next() -> void:
	var file: ConfigFile = ConfigFile.new()
	file.set_value("display", "window", Vector2i(1600, 900))
	file.save(_file)
	GameSettings.path = _file
	GameSettings.load_saved()
	DirAccess.remove_absolute(_file)
	GameSettings.save()
	var kept: ConfigFile = ConfigFile.new()
	kept.load(_file)
	assert_vector(kept.get_value("display", "window")).is_equal(Vector2i(1600, 900))


func test_windows_step_down_through_those_that_fit_and_round_again() -> void:
	var room: Vector2i = Vector2i(1920, 1040)
	var size: Vector2i = Resolution.next_window(Vector2i(1440, 810), room)
	assert_vector(size).is_equal(Vector2i(1280, 720))
	size = Resolution.next_window(size, room)
	assert_vector(size).is_equal(Vector2i(1600, 900))
	# Nothing fits: it stays as it is.
	var tiny: Vector2i = Vector2i(800, 600)
	assert_vector(Resolution.next_window(tiny, tiny)).is_equal(tiny)


func _drawn_at() -> float:
	return get_tree().root.scaling_3d_scale
