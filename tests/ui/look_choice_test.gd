extends GameTestSuite
## Tests for LookChoice, the "Who are you?" screen: it shows when asked,
## either button answers and closes it, and once closed it can't answer again.


func after_test() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func test_it_is_hidden_until_asked() -> void:
	var choice: LookChoice = _new_choice()

	assert_bool(choice.is_open()).is_false()
	choice.ask()
	assert_bool(choice.is_open()).is_true()


func test_each_button_answers_and_closes_it() -> void:
	for button: String in ["BoyButton", "GirlButton"]:
		var choice: LookChoice = _new_choice()
		var answers: Array[PlayerLook.Body] = []
		choice.chosen.connect(func(body: PlayerLook.Body) -> void: answers.append(body))
		choice.ask()

		(choice.find_child(button) as Button).pressed.emit()
		_naming(choice).finish()

		var expected: PlayerLook.Body = PlayerLook.Body.BOY if button == "BoyButton" \
				else PlayerLook.Body.GIRL
		assert_array(answers).is_equal([expected])
		assert_bool(choice.is_open()).is_false()


func test_once_closed_it_cant_answer_again() -> void:
	var choice: LookChoice = _new_choice()
	var answers: Array[int] = [0]
	choice.chosen.connect(func(_body: PlayerLook.Body) -> void: answers[0] += 1)
	choice.ask()

	choice.choose(PlayerLook.Body.GIRL)
	choice.choose(PlayerLook.Body.BOY)

	assert_int(answers[0]).is_equal(1)


func _new_choice() -> LookChoice:
	var choice: LookChoice = (load("res://ui/look_choice.tscn") as PackedScene).instantiate() \
			as LookChoice
	add_child(choice)
	auto_free(choice)
	return choice


func test_a_button_goes_on_to_ask_your_name_before_answering() -> void:
	var choice: LookChoice = _new_choice()
	var answers: Array[String] = []
	choice.chosen.connect(func(_body: PlayerLook.Body) -> void: answers.append(choice.called))
	choice.ask()
	(choice.find_child("GirlButton") as Button).pressed.emit()
	var naming: NameEntry = _naming(choice)

	assert_array(answers).is_empty()
	assert_bool(naming.visible).is_true()
	_type(naming, "sam")
	naming.finish()

	assert_array(answers).contains_exactly(["Sam"])
	assert_bool(choice.is_open()).is_false()


func test_saying_nothing_gives_the_default_name() -> void:
	var naming: NameEntry = _asked()
	_type(naming, "7*{ -")
	assert_str(naming.called()).is_equal(PlayerName.DEFAULT)


func test_picked_letters_make_a_name_like_a_typed_one() -> void:
	var naming: NameEntry = _asked()
	for button: String in ["M", "A", "Hyphen", "J", "O", "O", "Delete"]:
		(naming.find_child(button, true, false) as Button).pressed.emit()

	assert_str(naming.called()).is_equal("Ma-Jo")


func test_a_name_stops_at_its_longest() -> void:
	var naming: NameEntry = _asked()
	_type(naming, "a".repeat(PlayerName.MAX_LETTERS + 5))

	assert_int(naming.written.length()).is_equal(PlayerName.MAX_LETTERS)


func test_b_takes_a_letter_off_then_goes_back_to_boy_or_girl() -> void:
	var choice: LookChoice = _new_choice()
	choice.ask()
	choice.ask_name(PlayerLook.Body.GIRL)
	var naming: NameEntry = _naming(choice)
	_type(naming, "J")
	var back: InputEventJoypadButton = InputEventJoypadButton.new()
	back.button_index = JOY_BUTTON_B
	back.pressed = true

	naming._input(back)
	assert_str(naming.written).is_empty()
	assert_bool(naming.visible).is_true()
	naming._input(back)

	assert_bool(naming.visible).is_false()
	assert_bool(choice.is_open()).is_true()
	assert_bool((choice.find_child("GirlButton") as Button).has_focus()).is_true()


func test_a_controller_can_reach_every_button_from_done() -> void:
	var naming: NameEntry = _asked()
	await get_tree().process_frame
	var reached: Array[Control] = [naming.find_child("Done", true, false) as Control]
	var next: int = 0
	while next < reached.size():
		for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			var neighbour: Control = reached[next].find_valid_focus_neighbor(side)
			if neighbour != null and not reached.has(neighbour):
				reached.append(neighbour)
		next += 1
	for button: Node in naming.find_children("*", "Button", true, false):
		assert_bool(reached.has(button)).override_failure_message(
				"%s can't be reached" % button.name).is_true()


func test_escape_takes_one_letter_off_not_the_whole_name() -> void:
	var naming: NameEntry = _asked()
	_type(naming, "Jo")
	var escape: InputEventKey = InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true

	naming._input(escape)

	assert_str(naming.written).is_equal("J")
	assert_bool(naming.visible).is_true()


func test_space_is_only_typed_while_typing_a_name() -> void:
	var naming: NameEntry = _asked()
	_type(naming, "Mary Ann")
	assert_str(naming.called()).is_equal("Mary Ann")

	# On a letter reached with the arrows it is left to press the button.
	naming.delete_letter()
	(naming.find_child("B", true, false) as Button).grab_focus()
	_type(naming, " ")
	assert_str(naming.written).is_equal("Mary An")
	assert_bool((naming.find_child("B", true, false) as Button).has_focus()).is_true()


func _asked() -> NameEntry:
	var choice: LookChoice = _new_choice()
	choice.ask()
	choice.ask_name(PlayerLook.Body.BOY)
	return _naming(choice)


func _naming(choice: LookChoice) -> NameEntry:
	return choice.find_child("Naming") as NameEntry


func _type(naming: NameEntry, words: String) -> void:
	for letter: String in words:
		var key: InputEventKey = InputEventKey.new()
		key.unicode = letter.unicode_at(0)
		key.pressed = true
		naming._input(key)
