extends GameTestSuite
## Buttons and keys run the same commands, with the same enabled state.

var _commands: SeCommands
var _ran: Array[String] = []


func before_test() -> void:
	_commands = SeCommands.new()
	_ran.clear()


func test_running_a_command_by_id() -> void:
	_commands.add(SeCommand.new(&"a", "A", _ran.append.bind("a")))

	assert_bool(_commands.run(&"a")).is_true()
	assert_bool(_commands.run(&"missing")).is_false()
	assert_array(_ran).contains_exactly(["a"])


func test_a_command_that_cannot_be_done_does_not_run() -> void:
	_commands.add(SeCommand.new(&"a", "A", _ran.append.bind("a")).when(
			func() -> bool: return false))

	assert_bool(_commands.run(&"a")).is_false()
	assert_array(_ran).is_empty()


func test_its_key_runs_it() -> void:
	_commands.add(SeCommand.new(&"area.home", "Show Home", _ran.append.bind("home"))
			.with_keys(KEY_MASK_ALT | KEY_MASK_SHIFT | KEY_1))

	assert_bool(_commands.handle_key(_press(KEY_1, true, true))).is_true()
	assert_bool(_commands.handle_key(_press(KEY_1, true, false))).is_false()
	assert_bool(_commands.handle_key(_press(KEY_2, true, true))).is_false()
	assert_array(_ran).contains_exactly(["home"])


func test_a_held_key_runs_it_only_once() -> void:
	_commands.add(SeCommand.new(&"a", "A", _ran.append.bind("a"))
			.with_keys(KEY_MASK_ALT | KEY_MASK_SHIFT | KEY_E))
	var held: InputEventKey = _press(KEY_E, true, true)
	held.echo = true

	assert_bool(_commands.handle_key(held)).is_false()


func test_adding_the_same_id_replaces_it_in_place() -> void:
	_commands.add(SeCommand.new(&"a", "A", _ran.append.bind("old")))
	_commands.add(SeCommand.new(&"b", "B", _ran.append.bind("b")))
	_commands.add(SeCommand.new(&"a", "A again", _ran.append.bind("new")))

	_commands.run(&"a")

	assert_array(_ran).contains_exactly(["new"])
	assert_str(_commands.all()[0].label).is_equal("A again")
	assert_int(_commands.all().size()).is_equal(2)


func test_the_tooltip_names_the_key() -> void:
	var command: SeCommand = SeCommand.new(&"a", "Show Home", _ran.append.bind("a")) \
			.with_keys(KEY_MASK_ALT | KEY_MASK_SHIFT | KEY_1)

	assert_str(command.hint()).contains("Show Home").contains("Alt+Shift+1")


func _press(key: Key, alt: bool, shift: bool) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = key
	event.pressed = true
	event.alt_pressed = alt
	event.shift_pressed = shift
	return event
