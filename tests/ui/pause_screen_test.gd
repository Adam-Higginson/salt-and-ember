extends GameTestSuite
## Tests for the pause screen (#582): the buttons that open and close it, its
## four pages (Crafts since #743, Voyage since #878), where each may open, and leaving. Page one's contents are in
## inventory_screen_test.gd.
##
## The buttons are sent as real key and pad events, so the Input Map is tested
## too.

const START: JoyButton = JOY_BUTTON_START

var _runner: GdUnitSceneRunner
var _player: Player3D
var _conversation: Conversation
var _screen: PauseScreen


func before_test() -> void:
	InputGlyphs.reset()
	_player = new_player_3d_on_floor()
	_conversation = new_conversation(_player)
	var waits: WaitCues = WaitCues.new()
	_player.get_parent().add_child(waits)
	var hud: Hud3D = new_hud_3d(_player)
	_screen = hud.find_child("PauseScreen", true, false) as PauseScreen
	_runner = scene_runner(_player.get_parent())
	await physics_ticks(_runner, 10)


func after_test() -> void:
	get_tree().paused = false
	_send_button(START, false)
	GameSettings.set_volume(1.0)
	GameSettings.restore_defaults()
	Game.new_game()


# --- Opening and closing ------------------------------------------------------

func test_escape_opens_the_inventory_and_the_same_press_does_not_close_it() -> void:
	await _key(KEY_ESCAPE)
	await get_tree().process_frame
	assert_bool(_screen.is_open()).is_true()
	assert_int(_screen.page).is_equal(PauseScreen.Page.THINGS)
	assert_bool(get_tree().paused).is_true()


func test_escape_closes_it_again() -> void:
	await _key(KEY_ESCAPE)
	await _key(KEY_ESCAPE)
	assert_bool(_screen.is_open()).is_false()
	assert_bool(get_tree().paused).is_false()


func test_start_and_i_open_and_close_it() -> void:
	await _tap_button(START)
	assert_bool(_screen.is_open()).is_true()
	await _tap_button(START)
	assert_bool(_screen.is_open()).is_false()
	await _key(KEY_I)
	assert_int(_screen.page).is_equal(PauseScreen.Page.THINGS)
	await _key(KEY_I)
	assert_bool(_screen.is_open()).is_false()


func test_it_frees_the_mouse_and_gives_it_back() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var before: Input.MouseMode = Input.mouse_mode
	_screen.open()
	assert_int(Input.mouse_mode).is_equal(Input.MOUSE_MODE_VISIBLE)
	_screen.close()
	assert_int(Input.mouse_mode).is_equal(before)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func test_a_screen_torn_down_while_open_unpauses() -> void:
	_screen.open()
	_screen.get_parent().remove_child(_screen)
	assert_bool(get_tree().paused).is_false()
	_screen.free()


# --- The pages ----------------------------------------------------------------

func test_the_bumpers_and_q_and_e_turn_the_page() -> void:
	_screen.open()
	await get_tree().process_frame
	await _tap_button(JOY_BUTTON_RIGHT_SHOULDER)
	assert_int(_screen.page).is_equal(PauseScreen.Page.CRAFTS)
	await _tap_button(JOY_BUTTON_RIGHT_SHOULDER)
	assert_int(_screen.page).is_equal(PauseScreen.Page.SHIP)
	await _tap_button(JOY_BUTTON_RIGHT_SHOULDER)
	assert_int(_screen.page).is_equal(PauseScreen.Page.VOYAGE)
	# The last page doesn't wrap round to the first.
	await _tap_button(JOY_BUTTON_RIGHT_SHOULDER)
	assert_int(_screen.page).is_equal(PauseScreen.Page.VOYAGE)
	await _tap_button(JOY_BUTTON_LEFT_SHOULDER)
	assert_int(_screen.page).is_equal(PauseScreen.Page.SHIP)
	await _tap_button(JOY_BUTTON_LEFT_SHOULDER)
	assert_int(_screen.page).is_equal(PauseScreen.Page.CRAFTS)
	await _key(KEY_Q)
	assert_int(_screen.page).is_equal(PauseScreen.Page.THINGS)
	await _key(KEY_E)
	assert_int(_screen.page).is_equal(PauseScreen.Page.CRAFTS)


func test_only_the_page_on_show_is_visible() -> void:
	_screen.open()
	_screen.show_page(PauseScreen.Page.SHIP)
	assert_bool((_node("InventoryScreen") as Control).visible).is_false()
	assert_bool((_node("SystemPage") as Control).visible).is_true()
	assert_bool((_node("Volume") as Control).has_focus()).is_true()


func test_the_crafts_page_shows_the_levels_the_crafts_hold() -> void:
	var crafts: Crafts = Crafts.new()
	var cooking: Craft = crafts.craft(Crafts.COOKING)
	for source: StringName in cooking.home_path:
		crafts.grant(Crafts.COOKING, source)
	_screen.use_crafts(crafts)
	_screen.open()
	(_node("CraftsTab") as Button).pressed.emit()
	assert_int(_screen.page).is_equal(PauseScreen.Page.CRAFTS)
	var page: PauseCraftsPage = _node("CraftsPage") as PauseCraftsPage
	assert_bool(page.visible).is_true()
	assert_bool((_node("InventoryScreen") as Control).visible).is_false()
	assert_bool((_node("SystemPage") as Control).visible).is_false()
	var shown: Dictionary[StringName, int] = page.levels_shown()
	assert_array(shown.keys()).contains_exactly(crafts.ids())
	for id: StringName in crafts.ids():
		assert_int(shown[id]).is_equal(crafts.level(id))
	assert_int(shown[Crafts.COOKING]).is_greater_equal(2)
	# Each card says its level in words too.
	var words: Array[String] = []
	for label: Node in page.find_children("*", "Label", true, false):
		words.append((label as Label).text)
	assert_array(words).contains(["Level %d" % crafts.level(Crafts.COOKING)])


func test_the_crafts_page_is_up_to_date_each_time_it_opens() -> void:
	var crafts: Crafts = Crafts.new()
	_screen.use_crafts(crafts)
	var page: PauseCraftsPage = _node("CraftsPage") as PauseCraftsPage
	_screen.open(PauseScreen.Page.CRAFTS)
	assert_int(page.levels_shown()[Crafts.COMBAT]).is_equal(1)
	_screen.close()
	crafts.grant(Crafts.COMBAT, crafts.craft(Crafts.COMBAT).home_path[0])
	_screen.open(PauseScreen.Page.CRAFTS)
	assert_int(page.levels_shown()[Crafts.COMBAT]).is_equal(crafts.level(Crafts.COMBAT))
	assert_int(crafts.level(Crafts.COMBAT)).is_greater(1)


# --- Where it opens -----------------------------------------------------------

func test_refuses_over_a_tree_already_paused() -> void:
	get_tree().paused = true
	await _key(KEY_ESCAPE)
	await _tap_button(START)
	assert_bool(_screen.is_open()).is_false()
	assert_bool(get_tree().paused).is_true()


func test_a_conversation_gets_the_settings_with_the_inventory_locked() -> void:
	play_cutscene(_conversation, _player, "heron: Hello.")
	await _key(KEY_ESCAPE)
	assert_int(_screen.page).is_equal(PauseScreen.Page.SHIP)
	assert_bool(_screen.is_open()).is_true()
	assert_bool((_node("ThingsTab") as Button).disabled).is_true()
	# Crafts only shows things, so it turns to; the inventory stays locked.
	await _key(KEY_Q)
	assert_int(_screen.page).is_equal(PauseScreen.Page.CRAFTS)
	await _key(KEY_Q)
	assert_int(_screen.page).is_equal(PauseScreen.Page.CRAFTS)


func test_i_does_nothing_while_the_inventory_are_locked() -> void:
	play_cutscene(_conversation, _player, "heron: Hello.")
	await _key(KEY_I)
	assert_bool(_screen.is_open()).is_false()


func test_a_player_who_cannot_act_still_gets_the_settings() -> void:
	_player.controls_enabled = false
	await _key(KEY_ESCAPE)
	assert_int(_screen.page).is_equal(PauseScreen.Page.SHIP)


func test_refuses_while_the_title_is_asking() -> void:
	var title: HomeTitle = HomeTitle.new()
	title.process_mode = Node.PROCESS_MODE_DISABLED
	_player.get_parent().add_child(title)
	title.phase = HomeTitle.Phase.HELD
	await _key(KEY_ESCAPE)
	assert_bool(_screen.is_open()).is_false()


func test_the_escape_that_stops_chopping_does_not_open_it() -> void:
	var counter: Counter3D = (load("res://scenes/prototype/props/counter.tscn") as PackedScene) \
			.instantiate() as Counter3D
	counter.start_item = Catalog.load_default().find_item(&"chopping_board")
	_player.get_parent().add_child(counter)
	counter.slot.get_item().contents.add_item(
			ItemInstance.new(Catalog.load_default().find_item(&"tomato")))
	await physics_ticks(_runner, 2)
	var knife: HandTool = load("res://data/tools/chefs_knife.tres") as HandTool
	assert_bool(counter.start_chopping(_player, knife)).is_true()
	await _key(KEY_ESCAPE)
	assert_bool(counter.is_chopping()).is_false()
	assert_bool(_screen.is_open()).is_false()


func test_the_escape_that_closes_a_container_does_not_open_it() -> void:
	var panel: ContainerPanel = (load("res://ui/container_panel.tscn") as PackedScene) \
			.instantiate() as ContainerPanel
	_player.get_parent().add_child(panel)
	panel.open("Fridge", StorageContents.new(Item.StorageKind.FRIDGE, 12), _player.toolbar)
	await get_tree().process_frame
	await _key(KEY_ESCAPE)
	assert_bool(panel.is_open()).is_false()
	assert_bool(_screen.is_open()).is_false()


# --- Start in a cutscene ------------------------------------------------------

func test_a_tap_of_start_in_a_cutscene_opens_on_release() -> void:
	play_cutscene(_conversation, _player, "@wait 30\nheron: After.")
	await physics_ticks(_runner, 2)
	_send_button(START, true)
	await physics_ticks(_runner, 5)
	assert_bool(_screen.is_open()).is_false()
	_send_button(START, false)
	await get_tree().process_frame
	assert_bool(_screen.is_open()).is_true()
	assert_int(_screen.page).is_equal(PauseScreen.Page.SHIP)


func test_holding_start_still_skips_and_opens_nothing() -> void:
	play_cutscene(_conversation, _player, "@wait 30\nheron: After.")
	await physics_ticks(_runner, 2)
	_send_button(START, true)
	assert_bool(await signal_within_ticks(_runner, _conversation.skip_started, 180)).is_true()
	_send_button(START, false)
	await get_tree().process_frame
	assert_bool(_screen.is_open()).is_false()


func test_the_tap_that_closes_it_does_not_open_it_again() -> void:
	play_cutscene(_conversation, _player, "@wait 30\nheron: After.")
	await physics_ticks(_runner, 2)
	await _tap_button(START)
	await get_tree().process_frame
	await _tap_button(START)
	assert_bool(_screen.is_open()).is_false()


func test_a_cutscene_stands_still_while_paused() -> void:
	var said: Array[int] = [0]
	_conversation.line_said.connect(func(_speaker: Person) -> void: said[0] += 1)
	play_cutscene(_conversation, _player, "@wait 0.2\nheron: After.")
	await _key(KEY_ESCAPE)
	for i: int in 40:
		await get_tree().physics_frame
	assert_int(said[0]).is_equal(0)
	_screen.close()
	await physics_ticks(_runner, 30)
	assert_int(said[0]).is_equal(1)


func test_a_title_card_waits_for_the_pause_to_lift() -> void:
	var fade: ScreenFade = (load("res://ui/screen_fade.tscn") as PackedScene).instantiate() \
			as ScreenFade
	fade.fade_seconds = 0.05
	_player.get_parent().add_child(fade)
	var fades: FadeCues = FadeCues.new()
	fades.fade = fade
	_player.get_parent().add_child(fades)
	var said: Array[int] = [0]
	_conversation.line_said.connect(func(_speaker: Person) -> void: said[0] += 1)
	play_cutscene(_conversation, _player, "@title The end\nheron: After.")
	await _key(KEY_ESCAPE)
	await physics_ticks(_runner, 30)
	assert_int(said[0]).is_equal(0)
	_screen.close()
	await physics_ticks(_runner, 10)
	assert_int(said[0]).is_equal(1)


func test_closing_over_a_cutscene_leaves_the_hearts_hidden() -> void:
	play_cutscene(_conversation, _player, "@wait 30\nheron: After.")
	var hearts: Control = _screen.get_parent().find_child("HeartsBar", true, false) as Control
	assert_float(hearts.modulate.a).is_equal(0.0)
	await _key(KEY_ESCAPE)
	await _key(KEY_ESCAPE)
	assert_float(hearts.modulate.a).is_equal(0.0)


func test_the_score_holds_with_a_paused_cutscene_and_not_otherwise() -> void:
	play_cutscene(_conversation, _player, "@wait 30\nheron: After.")
	await _key(KEY_ESCAPE)
	assert_bool(Audio.music.can_process()).is_false()
	await _key(KEY_ESCAPE)
	assert_bool(Audio.music.can_process()).is_true()
	_conversation.stop()
	await _key(KEY_ESCAPE)
	assert_bool(Audio.music.can_process()).is_true()


func test_escape_is_not_the_any_button_a_cutscene_waits_for() -> void:
	var said: Array[int] = [0]
	_conversation.line_said.connect(func(_speaker: Person) -> void: said[0] += 1)
	play_cutscene(_conversation, _player, "@wait_for any\nheron: After.")
	await physics_ticks(_runner, 2)
	await _key(KEY_ESCAPE)
	assert_bool(_screen.is_open()).is_true()
	_screen.close()
	await physics_ticks(_runner, 5)
	assert_int(said[0]).is_equal(0)


# --- Settings -----------------------------------------------------------------

func test_the_slider_sets_the_volume_and_the_bottom_mutes() -> void:
	_screen.open()
	_screen.show_page(PauseScreen.Page.SHIP)
	var slider: HSlider = _node("Volume") as HSlider
	slider.value = 0.5
	assert_float(GameSettings.volume()).is_equal_approx(0.5, 0.01)
	slider.value = 0.0
	assert_bool(AudioServer.is_bus_mute(GameSettings.MASTER_BUS)).is_true()
	GameSettings.toggle_sound()
	assert_float(GameSettings.volume()).is_equal_approx(0.5, 0.01)


func test_the_talking_slider_leaves_the_rest_of_the_sound_alone() -> void:
	_screen.open()
	_screen.show_page(PauseScreen.Page.SHIP)
	var before: float = GameSettings.volume()
	(_node("Talking") as HSlider).value = 0.0
	assert_float(GameSettings.talking()).is_equal(0.0)
	assert_float(GameSettings.volume()).is_equal(before)


func test_the_picture_rows_change_the_picture_and_say_what_it_is() -> void:
	# #669: the render scale and the frame-rate cap, each a row that steps
	# through what's offered.
	_screen.open()
	_screen.show_page(PauseScreen.Page.SHIP)
	var scale: Button = _node("RenderScale") as Button
	var cap: Button = _node("FrameCap") as Button
	assert_str(scale.text).is_equal("Render scale: 150%")
	assert_str(cap.text).is_equal("Frame rate cap: Off")
	scale.pressed.emit()
	assert_float(get_tree().root.scaling_3d_scale).is_equal_approx(1.25, 0.001)
	assert_str(scale.text).is_equal("Render scale: 125%")
	cap.pressed.emit()
	assert_int(Engine.max_fps).is_equal(120)
	assert_str(cap.text).is_equal("Frame rate cap: 120")


func test_the_picture_rows_change_what_is_drawn_and_say_so() -> void:
	_screen.open()
	_screen.show_page(PauseScreen.Page.SHIP)
	var shadows: Button = _node("Shadows") as Button
	var stones: Button = _node("StoneShadows") as Button
	var reach: Button = _node("DrawDistance") as Button
	assert_str(shadows.text).is_equal("Shadows: High")
	assert_str(stones.text).is_equal("Pebble shadows: On")
	assert_str(reach.text).is_equal("Draw distance: Far")
	shadows.pressed.emit()
	assert_int(GameSettings.shadow_level()).is_equal(1)
	assert_str(shadows.text).is_equal(GameSettings.shadows_text())
	stones.pressed.emit()
	assert_bool(GameSettings.stone_shadows()).is_false()
	assert_str(stones.text).is_equal("Pebble shadows: Off")
	reach.pressed.emit()
	assert_int(GameSettings.draw_distance()).is_equal(1)
	assert_str(reach.text).is_equal(GameSettings.draw_distance_text())


func test_down_goes_from_the_slate_to_the_quit_rows_and_back() -> void:
	await _key(KEY_ESCAPE)
	_screen.show_page(PauseScreen.Page.SHIP)
	await get_tree().process_frame
	for expected: String in ["Talking", "Fullscreen", "Graphics", "AdvancedGraphics",
			"HudFades", "SteadyHUD", "HighContrast", "ButtonIcons", "QuitToTitle", "QuitToDesktop"]:
		await _key(KEY_DOWN)
		assert_object(get_viewport().gui_get_focus_owner()).is_same(_node(expected))
	for expected: String in ["QuitToTitle", "ButtonIcons", "HighContrast", "SteadyHUD", "HudFades",
			"AdvancedGraphics", "Graphics", "Fullscreen", "Talking", "Volume"]:
		await _key(KEY_UP)
		assert_object(get_viewport().gui_get_focus_owner()).is_same(_node(expected))


func test_advanced_graphics_turns_over_and_escape_turns_back_before_it_closes() -> void:
	await _key(KEY_ESCAPE)
	_screen.show_page(PauseScreen.Page.SHIP)
	await get_tree().process_frame
	(_node("AdvancedGraphics") as Button).pressed.emit()
	await get_tree().process_frame
	# Every row can be reached with the keys alone, and Back comes last.
	var rows: Array[GraphicsRows.Row] = GraphicsRows.all()
	for i: int in rows.size():
		assert_str(get_viewport().gui_get_focus_owner().name).is_equal(rows[i].name)
		await _key(KEY_DOWN)
	assert_object(get_viewport().gui_get_focus_owner()).is_same(_node("AdvancedBack"))
	var board: Rect2 = (_node("Board") as Control).get_global_rect()
	assert_bool(board.encloses((_node("Advanced") as Control).get_global_rect())).is_true()
	assert_bool((_node("QuitToTitle") as Control).is_visible_in_tree()).is_false()
	await _key(KEY_ESCAPE)
	assert_bool(_screen.is_open()).is_true()
	assert_bool((_node("QuitToTitle") as Control).is_visible_in_tree()).is_true()
	assert_object(get_viewport().gui_get_focus_owner()).is_same(_node("AdvancedGraphics"))
	await _key(KEY_ESCAPE)
	assert_bool(_screen.is_open()).is_false()


func test_a_preset_moves_the_rows_and_a_row_makes_it_custom() -> void:
	_screen.open()
	_screen.show_page(PauseScreen.Page.SHIP)
	(_node("AdvancedGraphics") as Button).pressed.emit()
	var preset: Button = _node("Advanced").get_node(^"Graphics") as Button
	assert_str(preset.text).is_equal("Graphics: Ultra")
	preset.pressed.emit()
	assert_str(preset.text).is_equal("Graphics: Low")
	for row: GraphicsRows.Row in GraphicsRows.all():
		assert_str((_node("Advanced").get_node(NodePath(row.name)) as Button).text) \
				.is_equal(row.says.call())
	(_node("Grass") as Button).pressed.emit()
	assert_str(preset.text).is_equal("Graphics: Custom")
	(_node("AdvancedBack") as Button).pressed.emit()
	assert_str((_node("Options").get_node(^"Graphics") as Button).text) \
			.is_equal("Graphics: Custom")


func test_quitting_asks_first_and_no_stays_paused() -> void:
	var quits: Array[int] = [0]
	_screen.quitter = func() -> void: quits[0] += 1
	_screen.open()
	_screen.show_page(PauseScreen.Page.SHIP)
	(_node("QuitToDesktop") as Button).pressed.emit()
	assert_bool(_confirm().is_open()).is_true()
	assert_int(quits[0]).is_equal(0)
	await _key(KEY_ESCAPE)
	assert_bool(_confirm().is_open()).is_false()
	assert_bool(_screen.is_open()).is_true()
	assert_bool(get_tree().paused).is_true()


func test_the_page_cannot_be_turned_behind_the_question() -> void:
	await _key(KEY_ESCAPE)
	_screen.show_page(PauseScreen.Page.SHIP)
	(_node("QuitToDesktop") as Button).pressed.emit()
	_screen.show_page(PauseScreen.Page.THINGS)
	assert_int(_screen.page).is_equal(PauseScreen.Page.SHIP)
	assert_bool((_node("Shield") as Control).visible).is_true()
	(_confirm().find_child("NoButton") as Button).pressed.emit()
	assert_bool((_node("Shield") as Control).visible).is_false()


func test_yes_leaves_the_game() -> void:
	var quits: Array[int] = [0]
	_screen.quitter = func() -> void: quits[0] += 1
	_screen.open()
	(_node("QuitToDesktop") as Button).pressed.emit()
	(_confirm().find_child("YesButton", true, false) as Button).pressed.emit()
	assert_int(quits[0]).is_equal(1)


func test_quitting_to_title_starts_afresh_and_unpauses() -> void:
	var went: Array[String] = []
	_screen.changer = func(path: String) -> void: went.append(path)
	Game.pockets.keep(&"shell")
	_screen.open()
	(_node("QuitToTitle") as Button).pressed.emit()
	(_confirm().find_child("YesButton", true, false) as Button).pressed.emit()
	assert_array(went).contains_exactly([OpeningFlow.FLOW_SCENE])
	assert_array(Game.pockets.keepsakes()).is_empty()
	assert_bool(get_tree().paused).is_false()
	assert_bool(_screen.is_open()).is_false()


func test_a_screen_with_no_player_still_has_the_settings() -> void:
	var bare: PauseScreen = (load("res://ui/pause_screen.tscn") as PackedScene) \
			.instantiate() as PauseScreen
	_screen.get_parent().remove_child(_screen)
	_screen.free()
	_player.get_parent().add_child(bare)
	await _key(KEY_ESCAPE)
	assert_int(bare.page).is_equal(PauseScreen.Page.SHIP)
	assert_bool(bare.is_open()).is_true()
	bare.close()


# --- Helpers ------------------------------------------------------------------

func _node(called: String) -> Node:
	return _screen.find_child(called, true, false)


func _confirm() -> ConfirmPanel:
	return _node("ConfirmPanel") as ConfirmPanel


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		_send(event)
		await get_tree().process_frame


func _tap_button(button: JoyButton) -> void:
	for down: bool in [true, false]:
		_send_button(button, down)
		await get_tree().process_frame


func _send_button(button: JoyButton, down: bool) -> void:
	var event: InputEventJoypadButton = InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = down
	_send(event)


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func test_steady_controls_keep_selection_without_shake_and_fit_above_quit() -> void:
	await _key(KEY_ESCAPE)
	_screen.show_page(PauseScreen.Page.SHIP)
	await get_tree().process_frame
	var still: Button = _node("SteadyHUD") as Button
	var contrast: Button = _node("HighContrast") as Button
	still.pressed.emit()
	contrast.pressed.emit()
	await get_tree().process_frame
	assert_bool(GameSettings.steady_hud).is_true()
	assert_bool(GameSettings.high_contrast).is_true()
	var quit: Control = _node("QuitToTitle") as Control
	assert_float(contrast.get_global_rect().end.y).is_less(quit.global_position.y)
	var board: Control = _node("Board") as Control
	var last: Control = _node("QuitToDesktop") as Control
	assert_bool(board.get_global_rect().encloses(last.get_global_rect())).is_true()
	_screen.close()
	_player.camera_rig.shake(0.2)
	assert_float(_player.camera_rig.shake_amount()).is_equal(0.0)
	_player.toolbar.select(2)
	assert_int(_player.toolbar.selected_index).is_equal(2)
	var bar: ToolbarBar = _screen.get_parent().get_node("Toolbar") as ToolbarBar
	assert_bool(bar.is_processing()).is_false()
	var hearts: HeartsBar = _screen.get_parent().get_node("HeartsBar") as HeartsBar
	duellist_of(_player).hearts.hurt()
	assert_int(hearts.shown_halves).is_equal(5)
	assert_int(hearts.cracked_heart).is_equal(-1)
	assert_bool(HearthUI.backing(0) is StyleBoxFlat).is_true()


func test_the_satchel_opens_on_things_only() -> void:
	_screen.open(PauseScreen.Page.SHIP)
	assert_bool(_screen._satchel.playing).is_false()
	_screen.show_page(PauseScreen.Page.THINGS)
	assert_bool(_screen._satchel.playing).is_true()
	assert_bool(_screen._satchel.can_process()).is_true()
	_screen.close()
