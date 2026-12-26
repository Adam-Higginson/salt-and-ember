extends GameTestSuite
## Checks that every row of the GDD's Controls table works from both the
## keyboard and a controller, so core play never depends on one of them.

const ACTIONS: Array[StringName] = [
	&"move_up", &"move_down", &"move_left", &"move_right",
	&"interact", &"use_tool", &"lock_on", &"parry", &"sprint", &"local_map", &"pocket_flute", &"map_read",
	&"journal_recipes", &"show_hud", &"sneak",
]


func test_every_action_has_keyboard_and_controller_bindings() -> void:
	for action: StringName in ACTIONS:
		assert_bool(InputMap.has_action(action)).override_failure_message(
			"Missing input action: %s" % action
		).is_true()
		var has_key: bool = false
		var has_joypad: bool = false
		for event: InputEvent in InputMap.action_get_events(action):
			has_key = has_key or event is InputEventKey
			has_joypad = has_joypad or event is InputEventJoypadButton \
					or event is InputEventJoypadMotion
		assert_bool(has_key).override_failure_message(
			"%s has no keyboard binding" % action
		).is_true()
		assert_bool(has_joypad).override_failure_message(
			"%s has no controller binding" % action
		).is_true()


func test_menus_can_be_chosen_from_with_a_key_or_a_controller() -> void:
	# Godot binds only keys to this one by itself.
	for button: InputEvent in [_key(KEY_ENTER), _key(KEY_KP_ENTER), _key(KEY_SPACE),
			_pad(JOY_BUTTON_A)]:
		assert_bool(button.is_action_pressed(&"ui_accept")) \
				.override_failure_message("%s doesn't choose" % button.as_text()).is_true()


func test_every_key_has_a_button_on_a_controller() -> void:
	# These do their work through another button: the bumpers pick the toolbar's
	# slot, Start pauses, B goes back, fullscreen is a row in Settings, and quick
	# saving and loading are on the pause screen's Voyage page.
	var instead: Dictionary[StringName, StringName] = {
		&"pause": &"inventory", &"ui_cancel": &"menu_back", &"toggle_fullscreen": &"ui_accept",
		&"quick_save": &"ui_accept", &"quick_load": &"ui_accept",
	}
	for i: int in Toolbar.SLOT_COUNT:
		instead[StringName("select_slot_%d" % (i + 1))] = &"select_slot_next"
	for action: StringName in InputMap.get_actions():
		var named: String = action
		# Godot's own, the developer's keys, and the old 2D game's stack.
		if action == &"rotate_stack" or named.begins_with("debug_") \
				or (named.begins_with("ui_") and not instead.has(action)):
			continue
		if not _has_event(action, "InputEventKey"):
			continue
		var button: StringName = instead.get(action, action)
		assert_bool(_has_event(button, "InputEventJoypadButton")
				or _has_event(button, "InputEventJoypadMotion")) \
				.override_failure_message("%s has no controller button" % action).is_true()


func _key(code: Key) -> InputEventKey:
	var key: InputEventKey = InputEventKey.new()
	key.keycode = code
	key.pressed = true
	return key


func _pad(index: JoyButton) -> InputEventJoypadButton:
	var pad: InputEventJoypadButton = InputEventJoypadButton.new()
	pad.button_index = index
	pad.pressed = true
	return pad


func test_interact_and_jump_have_separate_buttons() -> void:
	assert_bool(InputMap.has_action(&"pick_up")).is_false()
	var keys: Array[Key] = []
	var buttons: Array[JoyButton] = []
	for event: InputEvent in InputMap.action_get_events(&"interact"):
		if event is InputEventKey:
			keys.append((event as InputEventKey).physical_keycode)
		elif event is InputEventJoypadButton:
			buttons.append((event as InputEventJoypadButton).button_index)
	assert_array(keys).contains_exactly_in_any_order([KEY_E])
	assert_array(buttons).contains_exactly_in_any_order([JOY_BUTTON_X])
	var jump: Array[InputEvent] = InputMap.action_get_events(&"jump")
	assert_int(jump.size()).is_equal(2)
	assert_int((jump[0] as InputEventKey).physical_keycode).is_equal(KEY_SPACE)
	assert_int((jump[1] as InputEventJoypadButton).button_index).is_equal(JOY_BUTTON_A)


func test_toolbar_slots_are_selectable_from_keyboard_and_controller() -> void:
	# No single action has both: the keyboard picks slots 1 to 12 directly
	# (1-9, 0, - and =), and the controller cycles with the bumpers. The
	# scroll wheel zooms the camera instead.
	for i: int in Toolbar.SLOT_COUNT:
		var action: StringName = StringName("select_slot_%d" % (i + 1))
		assert_bool(_has_event(action, "InputEventKey")).override_failure_message(
			"%s has no keyboard binding" % action
		).is_true()
	for action: StringName in [&"select_slot_next", &"select_slot_previous"]:
		assert_bool(_has_event(action, "InputEventJoypadButton")).is_true()
		assert_bool(_has_event(action, "InputEventMouseButton")).is_false()


func test_the_scroll_wheel_zooms_the_camera() -> void:
	assert_array(_mouse_buttons(&"zoom_in")).contains_exactly([MOUSE_BUTTON_WHEEL_UP])
	assert_array(_mouse_buttons(&"zoom_out")).contains_exactly([MOUSE_BUTTON_WHEEL_DOWN])


func test_the_mouse_buttons_interact_and_use_tools() -> void:
	# Like Stardew Valley: right click does things, left click uses the tool.
	assert_array(_mouse_buttons(&"interact")).contains_exactly([MOUSE_BUTTON_RIGHT])
	assert_array(_mouse_buttons(&"use_tool")).contains_exactly([MOUSE_BUTTON_LEFT])


func test_lock_on_is_the_left_trigger_and_using_is_the_right() -> void:
	# The left trigger takes aim or targets, the right does it. See Controls in
	# docs/gdd/player.md.
	assert_array(_keys(&"lock_on")).contains_exactly([KEY_Q])
	assert_array(_mouse_buttons(&"lock_on")).contains_exactly([MOUSE_BUTTON_MIDDLE])
	assert_array(_axes(&"lock_on")).contains_exactly([JOY_AXIS_TRIGGER_LEFT])
	assert_array(_keys(&"parry")).contains_exactly([KEY_R])
	assert_array(_axes(&"use_tool")).contains_exactly([JOY_AXIS_TRIGGER_RIGHT])
	assert_array(_buttons(&"parry")).contains_exactly([JOY_BUTTON_Y])


func test_sprint_is_b_and_sneaking_is_the_left_stick() -> void:
	assert_array(_keys(&"sprint")).contains_exactly([KEY_SHIFT])
	assert_array(_buttons(&"sprint")).contains_exactly([JOY_BUTTON_B])
	assert_array(_keys(&"sneak")).contains_exactly([KEY_C])
	assert_array(_buttons(&"sneak")).contains_exactly([JOY_BUTTON_LEFT_STICK])


func test_no_button_does_two_things_on_foot() -> void:
	# These are all read while walking about. Each must have a control to itself.
	var taken: Dictionary[String, StringName] = {}
	for action: StringName in [&"jump", &"interact", &"use_tool", &"lock_on", &"parry",
			&"sprint", &"sneak", &"camera_zoom", &"pocket_flute", &"show_hud", &"local_map",
			&"inventory", &"select_slot_next", &"select_slot_previous"]:
		for event: InputEvent in InputMap.action_get_events(action):
			var control: String = ""
			if event is InputEventJoypadButton:
				control = "button %d" % (event as InputEventJoypadButton).button_index
			elif event is InputEventJoypadMotion:
				control = "axis %d" % (event as InputEventJoypadMotion).axis
			else:
				continue
			assert_bool(taken.has(control)).override_failure_message(
					"%s does both %s and %s" % [control, taken.get(control), action]).is_false()
			taken[control] = action


func test_a_squeezed_trigger_is_one_press() -> void:
	var presses: int = 0
	var releases: int = 0
	for pull: float in [0.3, 0.6, 0.8, 1.0, 0.7, 0.2, 0.0]:
		var motion: InputEventJoypadMotion = InputEventJoypadMotion.new()
		motion.axis = JOY_AXIS_TRIGGER_RIGHT
		motion.axis_value = pull
		Input.parse_input_event(motion)
		Input.flush_buffered_events()
		presses += 1 if PadPress.pressed(motion, &"use_tool") else 0
		releases += 1 if PadPress.released(motion, &"use_tool") else 0
	assert_int(presses).is_equal(1)
	assert_int(releases).is_equal(1)


func test_the_d_pad_is_free_of_walking_so_up_can_show_the_hud() -> void:
	for action: StringName in [&"move_up", &"move_down", &"move_left", &"move_right"]:
		assert_bool(_has_event(action, "InputEventJoypadButton")).is_false()
		assert_bool(_has_event(action, "InputEventJoypadMotion")).is_true()
	assert_bool(_pad(JOY_BUTTON_DPAD_UP).is_action_pressed(&"show_hud")).is_true()


func test_the_d_pad_still_plays_the_music_box() -> void:
	var order: Array[JoyButton] = [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_UP,
			JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_X]
	for pressed: int in order.size():
		for note: int in order.size():
			assert_bool(MusicBox.plays(_pad(order[pressed]), note)).is_equal(pressed == note)


func test_debug_keys_are_on_the_keyboard() -> void:
	# Testing shortcuts (DebugKeys), not part of play, so keyboard only.
	for action: StringName in [&"debug_skip_hour", &"debug_fast_forward", &"debug_spawn_customer"]:
		assert_bool(_has_event(action, "InputEventKey")).override_failure_message(
			"%s has no keyboard binding" % action
		).is_true()


func test_the_camera_turns_with_the_right_stick() -> void:
	# On keyboard and mouse the camera follows the mouse, which CameraRig
	# reads directly: mouse movement can't be bound to an action.
	var axes: Dictionary[StringName, Vector2] = {
		&"camera_left": Vector2(JOY_AXIS_RIGHT_X, -1.0),
		&"camera_right": Vector2(JOY_AXIS_RIGHT_X, 1.0),
		&"camera_up": Vector2(JOY_AXIS_RIGHT_Y, -1.0),
		&"camera_down": Vector2(JOY_AXIS_RIGHT_Y, 1.0),
	}
	for action: StringName in axes:
		var bound: Array[Vector2] = []
		if InputMap.has_action(action):
			for event: InputEvent in InputMap.action_get_events(action):
				var motion: InputEventJoypadMotion = event as InputEventJoypadMotion
				if motion != null:
					bound.append(Vector2(motion.axis, motion.axis_value))
		assert_array(bound).override_failure_message(
			"%s isn't bound to the right stick" % action
		).contains([axes[action]])


func _mouse_buttons(action: StringName) -> Array[MouseButton]:
	var buttons: Array[MouseButton] = []
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventMouseButton:
			buttons.append((event as InputEventMouseButton).button_index)
	return buttons


func _keys(action: StringName) -> Array[Key]:
	var keys: Array[Key] = []
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey:
			keys.append((event as InputEventKey).physical_keycode)
	return keys


func _buttons(action: StringName) -> Array[JoyButton]:
	var buttons: Array[JoyButton] = []
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventJoypadButton:
			buttons.append((event as InputEventJoypadButton).button_index)
	return buttons


func _axes(action: StringName) -> Array[JoyAxis]:
	var axes: Array[JoyAxis] = []
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventJoypadMotion:
			axes.append((event as InputEventJoypadMotion).axis)
	return axes


func _has_event(action: StringName, event_class: String) -> bool:
	if not InputMap.has_action(action):
		return false
	for event: InputEvent in InputMap.action_get_events(action):
		if event.is_class(event_class):
			return true
	return false
