extends GameTestSuite
## Tests for the DLSS setting (#962), with a stand-in for the addon: CI has no
## graphics card, and no library for it.


## What the game asks of the addon, and no more.
class FakeAddon extends RefCounted:
	var supported: bool = true
	var dlss_enabled: bool = true
	var dlss_quality: int = -1


	func is_dlss_supported() -> bool:
		return supported


## One that also says how big it draws, as the real one does.
class TellingAddon extends FakeAddon:
	var share: float = 0.0


	func get_dlss_render_size(_quality: int, target: Vector2i) -> Vector2i:
		var size: Vector2i = target / 4
		share = float(size.y) / target.y
		return size


var _addon: FakeAddon = null
var _file: String = "user://test_dlss%s_%d.cfg" % [OS.get_environment("TEST_SHARD"),
		OS.get_process_id()]


func before_test() -> void:
	_addon = FakeAddon.new()
	Dlss.stand_in = _addon
	GameSettings.restore_defaults()


func after_test() -> void:
	GameSettings.path = ""
	GameSettings.restore_defaults()
	Dlss.stand_in = null
	DirAccess.remove_absolute(_file)


func test_it_is_off_until_chosen_and_steps_through_every_mode_and_round_again() -> void:
	assert_bool(Dlss.is_on()).is_false()
	assert_bool(_addon.dlss_enabled).is_false()
	var asked: Array[int] = []
	for i: int in Dlss.MODES.size() - 1:
		GameSettings.next_dlss()
		assert_bool(_addon.dlss_enabled).is_true()
		assert_bool(asked.has(_addon.dlss_quality)).is_false()
		asked.append(_addon.dlss_quality)
	GameSettings.next_dlss()
	assert_int(Dlss.mode()).is_equal(Dlss.OFF)
	assert_bool(_addon.dlss_enabled).is_false()


func test_the_row_is_only_there_where_dlss_works() -> void:
	assert_bool(_has_row()).is_true()
	_addon.supported = false
	assert_bool(_has_row()).is_false()


func test_it_decides_the_render_scale_and_gives_the_players_own_back() -> void:
	GameSettings.set_render_scale(1.25)
	GameSettings.set_dlss(Dlss.MODES.find("Quality"))
	# The addon draws at a scale of its own while it is on.
	get_tree().root.scaling_3d_scale = 0.5
	assert_float(GameSettings.render_scale()).is_equal_approx(1.25, 0.001)
	assert_str(GameSettings.render_scale_text()).contains("DLSS")
	GameSettings.next_render_scale()
	assert_float(GameSettings.render_scale()).is_equal_approx(1.25, 0.001)

	GameSettings.set_dlss(Dlss.OFF)

	assert_float(get_tree().root.scaling_3d_scale).is_equal_approx(1.25, 0.001)


func test_views_dlss_cannot_reach_are_drawn_as_small_as_the_main_one() -> void:
	GameSettings.set_render_scale(1.0)
	assert_float(GameSettings.view_scale()).is_equal_approx(1.0, 0.001)
	var last: float = 1.0
	for mode: String in ["Quality", "Balanced", "Performance", "Ultra Performance"]:
		GameSettings.set_dlss(Dlss.MODES.find(mode))
		assert_float(GameSettings.view_scale()).is_less(last)
		last = GameSettings.view_scale()
	GameSettings.set_dlss(Dlss.MODES.find("DLAA"))
	assert_float(GameSettings.view_scale()).is_equal_approx(1.0, 0.001)


func test_the_addon_has_the_say_over_how_big_those_views_are() -> void:
	var telling: TellingAddon = TellingAddon.new()
	Dlss.stand_in = telling
	GameSettings.set_dlss(Dlss.MODES.find("Quality"))
	var drawn: float = GameSettings.view_scale()
	assert_float(telling.share).is_greater(0.0)
	assert_float(drawn).is_equal_approx(telling.share, 0.001)


func test_an_old_scale_the_addon_puts_back_late_does_not_stick() -> void:
	GameSettings.set_dlss(Dlss.MODES.find("DLAA"))
	GameSettings.set_render_scale(1.0)
	GameSettings.set_dlss(Dlss.OFF)
	# What the addon does as it lets go, at the end of that frame.
	get_tree().root.scaling_3d_scale = 0.67
	assert_float(GameSettings.render_scale()).is_equal_approx(1.0, 0.001)
	for i: int in 4:
		await get_tree().process_frame
	assert_float(get_tree().root.scaling_3d_scale).is_equal_approx(1.0, 0.001)
	assert_float(GameSettings.render_scale()).is_equal_approx(1.0, 0.001)


func test_auto_rests_in_a_small_window() -> void:
	GameSettings.set_dlss(Dlss.AUTO)
	assert_bool(Dlss.is_resting(Vector2i(1440, 810))).is_true()
	assert_bool(Dlss.is_resting(Vector2i(1920, 1080))).is_false()
	GameSettings.set_dlss(Dlss.MODES.find("Quality"))
	assert_bool(Dlss.is_resting(Vector2i(1440, 810))).is_false()


func test_restoring_the_defaults_turns_it_off() -> void:
	GameSettings.set_dlss(Dlss.MODES.find("Quality"))
	GameSettings.restore_defaults()
	assert_int(Dlss.mode()).is_equal(Dlss.OFF)
	assert_bool(_addon.dlss_enabled).is_false()


func test_a_preset_leaves_it_alone() -> void:
	GameSettings.set_dlss(Dlss.MODES.find("DLAA"))
	GraphicsPreset.named("Low").use()
	assert_str(Dlss.MODES[Dlss.mode()]).is_equal("DLAA")
	assert_object(GraphicsPreset.now()).is_same(GraphicsPreset.named("Low"))


func test_it_comes_back_next_time_with_the_players_own_scale() -> void:
	GameSettings.path = _file
	GameSettings.set_render_scale(1.25)
	GameSettings.set_dlss(Dlss.MODES.find("Balanced"))
	get_tree().root.scaling_3d_scale = 0.5
	GameSettings.save()
	GameSettings.path = ""
	GameSettings.restore_defaults()
	GameSettings.path = _file

	GameSettings.load_saved()

	assert_str(Dlss.MODES[Dlss.mode()]).is_equal("Balanced")
	assert_bool(_addon.dlss_enabled).is_true()
	assert_float(GameSettings.render_scale()).is_equal_approx(1.25, 0.001)


func test_a_choice_kept_from_a_better_card_changes_nothing_on_this_one() -> void:
	_addon.supported = false
	GameSettings.set_render_scale(1.25)
	GameSettings.set_dlss(Dlss.MODES.find("Quality"))
	assert_bool(Dlss.is_on()).is_false()
	assert_float(get_tree().root.scaling_3d_scale).is_equal_approx(1.25, 0.001)
	assert_str(GameSettings.render_scale_text()).is_equal("Render scale: 125%")


func test_the_title_still_has_room_for_every_row_with_this_one_added() -> void:
	var menu: VoyageMenu = VoyageMenu.new()
	auto_free(menu)
	add_child(menu)
	menu._toggle_settings()
	menu._turn_advanced(true)
	await get_tree().process_frame
	await get_tree().process_frame
	var row: Control = menu.find_child("Dlss", true, false) as Control
	assert_bool(row.is_visible_in_tree()).is_true()
	var page: Control = row.get_parent() as Control
	assert_bool(menu.get_global_rect().encloses(page.get_global_rect())).override_failure_message(
			"%s doesn't fit in %s" % [page.get_global_rect(), menu.get_global_rect()]).is_true()


func test_the_pause_slate_still_has_room_for_every_row_with_this_one_added() -> void:
	var player: Player3D = new_player_3d_on_floor()
	new_conversation(player)
	player.get_parent().add_child(WaitCues.new())
	var screen: PauseScreen = new_hud_3d(player).find_child("PauseScreen", true, false) as PauseScreen
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 10)
	screen.open()
	screen.show_page(PauseScreen.Page.SHIP)
	(screen.find_child("AdvancedGraphics", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	var last: Control = screen.find_child("Effects", true, false) as Control
	var back: Control = screen.find_child("AdvancedBack", true, false) as Control
	var board: Control = screen.find_child("Board", true, false) as Control
	assert_object(screen.find_child("Dlss", true, false)).is_not_null()
	# On the slate, not over its frame or the board below.
	var on_board: Rect2 = board.get_global_rect()
	var slate: Rect2 = Rect2(on_board.position + PauseSystemPage.SLATE_AREA.position * on_board.size,
			PauseSystemPage.SLATE_AREA.size * on_board.size)
	var rows: Rect2 = (last.get_parent() as Control).get_global_rect()
	assert_bool(slate.grow(-9.0).encloses(rows)).override_failure_message(
			"the rows %s don't fit on the slate %s" % [rows, slate]).is_true()
	assert_bool(last.get_global_rect().intersects(back.get_global_rect())) \
			.override_failure_message("the last row %s is over Back %s"
					% [last.get_global_rect(), back.get_global_rect()]).is_false()
	screen.close()


func test_a_build_without_dlss_starts_with_no_logo() -> void:
	var over: Node = auto_free(Node.new())
	add_child(over)
	await DlssMark.show_over(over, "user://no_such_folder")
	assert_int(over.get_child_count()).is_equal(0)


func test_any_key_passes_the_logo_and_it_leaves_nothing_behind() -> void:
	var where: String = "user://test_mark%s_%d" % [OS.get_environment("TEST_SHARD"),
			OS.get_process_id()]
	DirAccess.make_dir_recursive_absolute(where)
	Image.create_empty(8, 4, false, Image.FORMAT_RGBA8).save_png(where.path_join(DlssMark.LOGO))
	FileAccess.open(where.path_join(DlssMark.LIBRARY), FileAccess.WRITE).close()
	var over: Node = auto_free(Node.new())
	add_child(over)
	var shown: Array[bool] = []
	var show: Callable = func() -> void:
		await DlssMark.show_over(over, where)
		shown.append(true)
	show.call()
	var mark: DlssMark = over.get_child(0) as DlssMark
	var press: InputEventKey = InputEventKey.new()
	press.pressed = true
	mark._input(press)
	# Far fewer frames than the logo would hold for by itself.
	for i: int in 60:
		await get_tree().process_frame
	assert_array(shown).is_equal([true])
	assert_int(over.get_child_count()).is_equal(0)
	for file: String in DirAccess.get_files_at(where):
		DirAccess.remove_absolute(where.path_join(file))
	DirAccess.remove_absolute(where)


func test_the_logo_needs_both_the_library_and_the_picture_beside_the_game() -> void:
	var where: String = "user://test_nvidia%s_%d" % [OS.get_environment("TEST_SHARD"),
			OS.get_process_id()]
	DirAccess.make_dir_recursive_absolute(where)
	assert_bool(DlssMark.is_carried(where)).is_false()
	FileAccess.open(where.path_join(DlssMark.LOGO), FileAccess.WRITE).close()
	assert_bool(DlssMark.is_carried(where)).is_false()
	FileAccess.open(where.path_join(DlssMark.LIBRARY), FileAccess.WRITE).close()
	assert_bool(DlssMark.is_carried(where)).is_true()
	for file: String in DirAccess.get_files_at(where):
		DirAccess.remove_absolute(where.path_join(file))
	DirAccess.remove_absolute(where)


func _has_row() -> bool:
	for row: GraphicsRows.Row in GraphicsRows.all():
		if row.name == "Dlss":
			return true
	return false
