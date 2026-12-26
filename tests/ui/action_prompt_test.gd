extends GameTestSuite
## Tests for ActionPrompt: the corner lines saying what Interact and Use tool
## would do, and naming the buttons for the device last used.

const COUNTER_SCENE: String = "res://scenes/prototype/props/counter.tscn"
const BOARD: Item = preload("res://data/items/chopping_board.tres")
const LETTUCE: Item = preload("res://data/items/lettuce.tres")
## A counter 1.2 m ahead of the player (who faces -Z), within reach.
const AHEAD: Vector3 = Vector3(0, 0, -1.2)


# The last device used is the whole game's, so each case starts at the keyboard.
func before_test() -> void:
	InputGlyphs.reset()


func test_both_lines_hide_with_nothing_in_reach() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var prompt: ActionPrompt = _prompt(new_hud_3d(player))
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)

	assert_bool(_line(prompt, "InteractLine").visible).is_false()
	assert_bool(_line(prompt, "ToolLine").visible).is_false()


func test_names_the_mouse_buttons_by_default() -> void:
	var player: Player3D = new_player_3d_on_floor()
	_add_board(player)
	var prompt: ActionPrompt = _prompt(new_hud_3d(player))
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	player.arms.add(ItemInstance.new(LETTUCE))
	await physics_ticks(runner, 5)

	assert_int(InputGlyphs.device()).is_equal(InputGlyphs.Device.KEYBOARD_MOUSE)
	_check_action(prompt, "ToolLine", "LMB", "Put Lettuce on Chopping Board")
	_check_action(prompt, "InteractLine", "RMB", "Pick up Chopping Board")

	await press(runner, "use_tool")
	player.toolbar.select(0)
	await physics_ticks(runner, 2)

	_check_action(prompt, "InteractLine", "RMB", "Take Lettuce")
	_check_action(prompt, "ToolLine", "LMB", "Chop")


func test_names_controller_buttons_until_the_keyboard_is_used() -> void:
	var player: Player3D = new_player_3d_on_floor()
	_add_board(player)
	var prompt: ActionPrompt = _prompt(new_hud_3d(player))
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)

	# Y isn't bound to anything in the galley, so the press changes nothing else.
	var pad_press: InputEventJoypadButton = InputEventJoypadButton.new()
	pad_press.button_index = JOY_BUTTON_Y
	pad_press.pressed = true
	InputGlyphs.note(pad_press)
	await physics_ticks(runner, 2)

	assert_int(InputGlyphs.device()).is_equal(InputGlyphs.Device.PAD)
	_check_action(prompt, "InteractLine", "X", "Pick up Chopping Board")

	# Walking with WASD is keyboard and mouse again: back to the mouse names.
	var key: InputEventKey = InputEventKey.new()
	key.physical_keycode = KEY_W
	key.pressed = true
	InputGlyphs.note(key)
	await physics_ticks(runner, 2)

	assert_int(InputGlyphs.device()).is_equal(InputGlyphs.Device.KEYBOARD_MOUSE)
	_check_action(prompt, "InteractLine", "RMB", "Pick up Chopping Board")


func test_a_drifting_stick_keeps_the_mouse_names() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var prompt: ActionPrompt = _prompt(new_hud_3d(player))
	scene_runner(player.get_parent())
	var drift: InputEventJoypadMotion = InputEventJoypadMotion.new()
	drift.axis = JOY_AXIS_LEFT_X
	drift.axis_value = 0.2

	InputGlyphs.note(drift)
	assert_int(InputGlyphs.device()).is_equal(InputGlyphs.Device.KEYBOARD_MOUSE)

	drift.axis_value = -0.8
	InputGlyphs.note(drift)
	assert_int(InputGlyphs.device()).is_equal(InputGlyphs.Device.PAD)


func _add_board(player: Player3D) -> Counter3D:
	var counter: Counter3D = (load(COUNTER_SCENE) as PackedScene).instantiate() as Counter3D
	counter.start_item = BOARD
	counter.position = AHEAD
	player.get_parent().add_child(counter)
	return counter


func _prompt(hud: Hud3D) -> ActionPrompt:
	return hud.find_child("ActionPrompt") as ActionPrompt


# A prompt line, freshly updated: the prompt updates on rendered frames, and
# the tests wait on physics ticks.
func _line(prompt: ActionPrompt, line_name: String) -> Label:
	prompt.refresh()
	return prompt.get_node(line_name) as Label


func _check_action(prompt: ActionPrompt, path: String, button: String, words: String) -> void:
	var line: Label = _line(prompt, path)
	var cap: Label = line.get_node("Keycap") as Label
	assert_bool(line.visible).is_true()
	assert_bool(cap.visible).is_true()
	assert_str(InputGlyphs.spoken(cap.text)).is_equal(button)
	assert_str(line.text).is_equal(words)
	assert_float(line.get_theme_stylebox(&"normal").content_margin_left).is_greater(cap.size.x)


func test_long_actions_wrap_inside_the_view_and_leave_the_tool_line_clear() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var prompt: ActionPrompt = _prompt(new_hud_3d(player))
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	prompt.set_process(false)
	prompt._show_lines("Put the bowl of sliced tomatoes on the kitchen table by the door", "Chop")
	await physics_ticks(runner, 4)
	var top: Label = prompt.get_node("InteractLine") as Label
	var bottom: Label = prompt.get_node("ToolLine") as Label
	assert_int(top.get_line_count()).is_greater(1)
	assert_float(top.get_global_rect().end.y).is_less_equal(bottom.global_position.y)
	assert_float(top.global_position.x).is_equal(bottom.global_position.x)
	assert_bool(prompt.get_viewport_rect().encloses(prompt.get_global_rect())).is_true()


func test_a_scene_can_say_what_interact_does_with_no_player_to_ask() -> void:
	var prompt: ActionPrompt = auto_free(ActionPrompt.make())
	add_child(prompt)
	assert_bool(_line(prompt, "InteractLine").visible).is_false()
	prompt.says = "Pinch out the candle"
	_check_action(prompt, "InteractLine", "RMB", "Pinch out the candle")
	prompt.says = ""
	assert_bool(_line(prompt, "InteractLine").visible).is_false()


func test_old_releases_and_idle_motion_do_not_change_the_active_controls() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var prompt: ActionPrompt = _prompt(new_hud_3d(player))
	scene_runner(player.get_parent())
	var pad: InputEventJoypadButton = InputEventJoypadButton.new()
	pad.pressed = true
	InputGlyphs.note(pad)
	InputGlyphs.note(InputEventKey.new())
	InputGlyphs.note(InputEventMouseButton.new())
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	InputGlyphs.note(motion)
	assert_int(InputGlyphs.device()).is_equal(InputGlyphs.Device.PAD)

	motion.relative = Vector2(5, 2)
	InputGlyphs.note(motion)
	pad.pressed = false
	InputGlyphs.note(pad)
	assert_int(InputGlyphs.device()).is_equal(InputGlyphs.Device.KEYBOARD_MOUSE)


## The project draws textures unsmoothed, which would leave the pictures ragged.
func test_a_screen_of_buttons_draws_them_smoothed() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	auto_free(layer)
	var words: Label = Label.new()
	layer.add_child(words)

	InputGlyphs.smooth(layer)

	assert_int(words.texture_filter).is_equal(CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS)
