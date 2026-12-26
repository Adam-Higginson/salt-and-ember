extends GameTestSuite
## Tests for InputGlyphs: which controller is in hand, what its buttons are called,
## and that nothing written down types a button name in.

const SONY: Dictionary = {"vendor_id": "1356"}
const MICROSOFT: Dictionary = {"vendor_id": "1118"}
const NINTENDO: Dictionary = {"vendor_id": "1406"}
## Button names a line shouldn't spell out: they are only right on one device.
const TYPED: String = "\\b(LMB|RMB|LB|RB|LT|RT|L1|R1|L2|R2|ZL|ZR|Esc|D-pad)\\b" \
		+ "|(?i:\\b(left|right)[- ](click|stick|trigger|bumper))\\b" \
		+ "|\\b[Pp]ress \\*?[A-Z]\\*?\\b|\\b[Hh]old \\*?[B-HJ-Z]\\b|\\b[Tt]ap [B-HJ-Z]\\b" \
		+ "|\\*View\\*|\\bView button\\b"


# The last device used is the whole game's, so each case starts at the keyboard.
func before_test() -> void:
	InputGlyphs.reset()


func test_family_comes_from_the_makers_number_then_the_name() -> void:
	assert_int(InputGlyphs.detect(SONY, "Controller")).is_equal(InputGlyphs.Family.PLAYSTATION)
	assert_int(InputGlyphs.detect(MICROSOFT, "")).is_equal(InputGlyphs.Family.XBOX)
	assert_int(InputGlyphs.detect(NINTENDO, "")).is_equal(InputGlyphs.Family.NINTENDO)
	assert_int(InputGlyphs.detect({}, "PS5 Controller")).is_equal(InputGlyphs.Family.PLAYSTATION)
	assert_int(InputGlyphs.detect({"raw_name": "DualSense Wireless Controller"}, "Pad")) \
			.is_equal(InputGlyphs.Family.PLAYSTATION)
	assert_int(InputGlyphs.detect({}, "Nintendo Switch Pro Controller")) \
			.is_equal(InputGlyphs.Family.NINTENDO)
	assert_int(InputGlyphs.detect({}, "XInput Gamepad")).is_equal(InputGlyphs.Family.XBOX)
	assert_int(InputGlyphs.detect({"vendor_id": "11720"}, "Some pad")) \
			.is_equal(InputGlyphs.Family.UNKNOWN)


func test_each_family_names_the_button_in_the_same_place() -> void:
	var names: Dictionary[InputGlyphs.Family, PackedStringArray] = {
		InputGlyphs.Family.XBOX: ["A", "B", "X", "Y", "LB", "RT", "Menu"],
		InputGlyphs.Family.NINTENDO: ["B", "A", "Y", "X", "L", "ZR", "+"],
		# An unknown pad is shown as an Xbox one.
		InputGlyphs.Family.UNKNOWN: ["A", "B", "X", "Y", "LB", "RT", "Menu"],
	}
	for family: InputGlyphs.Family in names:
		_hold_pad(family)
		assert_array([InputGlyphs.pad_name(JOY_BUTTON_A), InputGlyphs.pad_name(JOY_BUTTON_B),
				InputGlyphs.pad_name(JOY_BUTTON_X), InputGlyphs.pad_name(JOY_BUTTON_Y),
				InputGlyphs.pad_name(JOY_BUTTON_LEFT_SHOULDER), InputGlyphs.trigger_name(true),
				InputGlyphs.pad_name(JOY_BUTTON_START)]).is_equal(Array(names[family]))


func test_playstation_face_buttons_are_pictures() -> void:
	_hold_pad(InputGlyphs.Family.PLAYSTATION)
	var shapes: Array[String] = []
	for button: JoyButton in [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y]:
		var shape: String = InputGlyphs.pad_name(button)
		assert_bool(InputGlyphs.is_picture(shape)).is_true()
		assert_bool(shapes.has(shape)).is_false()
		shapes.append(shape)
		# The game's fonts draw it.
		assert_bool(HearthUI.BODY.has_char(shape.unicode_at(0))
				or HearthUI.BODY.get_string_size(shape, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x > 0) \
				.is_true()
	assert_str(InputGlyphs.pad_name(JOY_BUTTON_LEFT_SHOULDER)).is_equal("L1")
	assert_str(InputGlyphs.trigger_name(false)).is_equal("L2")
	assert_bool(InputGlyphs.is_face(&"interact")).is_true()
	assert_bool(InputGlyphs.is_face(&"lock_on")).is_false()


func test_button_names_come_from_the_input_map() -> void:
	var desk: InputGlyphs.Device = InputGlyphs.Device.KEYBOARD_MOUSE
	var pad: InputGlyphs.Device = InputGlyphs.Device.PAD
	_hold_pad(InputGlyphs.Family.XBOX)
	assert_str(InputGlyphs.name_on(&"interact", desk)).is_equal("RMB")
	assert_str(InputGlyphs.name_on(&"interact", desk, true)).is_equal("E")
	assert_str(InputGlyphs.name_on(&"interact", pad)).is_equal("X")
	assert_str(InputGlyphs.name_on(&"use_tool", desk)).is_equal("LMB")
	assert_str(InputGlyphs.name_on(&"use_tool", pad)).is_equal("B")
	# No mouse button for walking: fall back to the key.
	assert_str(InputGlyphs.name_on(&"move_up", desk)).is_equal("W")
	assert_str(InputGlyphs.name_on(&"move_up", pad)).is_equal("Left stick")
	# A press of the mouse wheel is named by its key instead (#997).
	assert_str(InputGlyphs.name_on(&"lock_on", desk)).is_equal("Q")
	assert_str(InputGlyphs.name_on(&"aim", desk)).is_equal("RMB")
	assert_str(InputGlyphs.name_on(&"aim", pad)).is_equal("LT")
	assert_str(InputGlyphs.name_on(&"back", desk)).is_equal("Esc")
	assert_str(InputGlyphs.name_on(&"back", pad)).is_equal("B")
	assert_str(InputGlyphs.name_on(&"no_such_action", desk)).is_equal("?")
	assert_str(InputGlyphs.name_on(&"no_such_action", pad)).is_equal("?")


func test_the_last_device_used_names_the_buttons() -> void:
	var press: InputEventJoypadButton = InputEventJoypadButton.new()
	press.pressed = true
	InputGlyphs.note(press)
	assert_str(InputGlyphs.fill("Press {button:interact}.")).is_equal("Press X.")
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.pressed = true
	InputGlyphs.note(click)
	assert_str(InputGlyphs.fill("Press {button:interact}.")).is_equal("Press RMB.")


func test_the_games_own_cursor_changes_keep_the_pads_names() -> void:
	_hold_pad(InputGlyphs.Family.XBOX)
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.relative = Vector2(500, 300)
	InputGlyphs._cursor = Input.MOUSE_MODE_CAPTURED
	InputGlyphs.note(motion)
	assert_bool(InputGlyphs.on_pad()).is_true()
	# The next one is the player's.
	InputGlyphs.note(motion)
	assert_bool(InputGlyphs.on_pad()).is_false()


func test_two_pads_are_each_named_as_they_are() -> void:
	InputGlyphs.remember(0, InputGlyphs.Family.XBOX)
	InputGlyphs.remember(1, InputGlyphs.Family.NINTENDO)
	var press: InputEventJoypadButton = InputEventJoypadButton.new()
	press.pressed = true
	press.device = 1
	InputGlyphs.note(press)
	assert_int(InputGlyphs.family()).is_equal(InputGlyphs.Family.NINTENDO)
	press.device = 0
	InputGlyphs.note(press)
	assert_int(InputGlyphs.family()).is_equal(InputGlyphs.Family.XBOX)


func test_unplugging_the_pad_in_use_goes_back_to_the_keyboard() -> void:
	_hold_pad(InputGlyphs.Family.PLAYSTATION)
	InputGlyphs.connection_changed(1, false)
	assert_bool(InputGlyphs.on_pad()).is_true()
	InputGlyphs.connection_changed(0, false)
	assert_bool(InputGlyphs.on_pad()).is_false()


func test_the_chosen_button_icons_beat_the_pads_own_and_are_kept() -> void:
	_hold_pad(InputGlyphs.Family.XBOX)
	GameSettings.path = "user://test_glyphs_%d.cfg" % OS.get_process_id()
	GameSettings.set_button_icons(GameSettings.BUTTON_ICONS.find("PlayStation"))
	assert_int(InputGlyphs.family()).is_equal(InputGlyphs.Family.PLAYSTATION)
	GameSettings._button_icons = 0
	GameSettings.load_saved()
	assert_int(InputGlyphs.family()).is_equal(InputGlyphs.Family.PLAYSTATION)
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.path = ""
	GameSettings.restore_defaults()
	assert_int(InputGlyphs.family()).is_equal(InputGlyphs.Family.XBOX)


func test_dialogue_and_beats_never_type_a_button_name() -> void:
	var typed: RegEx = RegEx.create_from_string(TYPED)
	var button: RegEx = RegEx.create_from_string(InputGlyphs.TOKEN_PATTERN)
	var found: PackedStringArray = []
	for folder: String in ["res://data/dialogue", "res://data/beats"]:
		for file: String in DirAccess.get_files_at(folder):
			if file.get_extension() not in ["dlg", "tres"]:
				continue
			for line: String in FileAccess.get_file_as_string(folder.path_join(file)).split("\n"):
				for token: RegExMatch in button.search_all(line):
					assert_bool(InputGlyphs.knows(StringName(token.get_string(1)))) \
							.override_failure_message("%s: %s" % [file, token.get_string()]) \
							.is_true()
				if line.strip_edges().begins_with("#"):
					continue
				if typed.search(line) != null:
					found.append("%s: %s" % [file, line.strip_edges()])
	assert_array(found).is_empty()


func _hold_pad(family: InputGlyphs.Family) -> void:
	InputGlyphs.remember(0, family)
	var press: InputEventJoypadButton = InputEventJoypadButton.new()
	press.pressed = true
	InputGlyphs.note(press)
