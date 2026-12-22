extends GameTestSuite
## The answer survives the cooking steps and a save. Skipping leaves no invented answer.

const REPLY: StringName = &"home_crossing_reply"
const ANSWERS: Array[StringName] = [&"keen", &"together", &"stay"]


func test_clem_listens_after_the_song_and_reaches_the_window_before_counting_sails() -> void:
	var talk: DialogueRunner = DialogueRunner.new()
	var cues: Array[StringName] = []
	talk.cue.connect(func(cue: StringName, _args: PackedStringArray) -> void: cues.append(cue))
	talk.cue.connect(talk.hold.unbind(2))
	assert_bool(talk.start(DialogueLibrary.find(&"family_table"), DialogueState.new(), &"remember_song")).is_true()
	talk.advance()
	assert_array(cues).is_equal([&"hum_together"])
	talk.release()
	assert_str(talk.section()).is_equal("bell")
	talk.advance()
	assert_array(cues).is_equal([&"hum_together", &"leave_table"])
	talk.advance()
	assert_bool(talk.is_held()).is_true()
	talk.release()
	assert_str(talk.section()).is_equal("window")
	talk.stop()


func test_each_reply_is_remembered_after_the_herbs_go_in() -> void:
	for index: int in ANSWERS.size():
		var state: DialogueState = DialogueState.new()
		var talk: DialogueRunner = DialogueRunner.new()
		assert_bool(talk.start(DialogueLibrary.find(StewBeat.HAND_TALK), state)).is_true()
		for step: int in 8:
			if talk.is_choosing():
				break
			talk.advance()
		assert_int(talk.choices.size()).is_equal(ANSWERS.size())
		talk.choose(index)
		_finish(talk)
		assert_array(talk.visited_sections()).contains([ANSWERS[index], &"board"])
		assert_int(state.value(REPLY)).is_equal(index + 1)

		var restored: DialogueState = DialogueState.new()
		restored.restore(state.to_dict())
		assert_bool(talk.start(DialogueLibrary.find(StewBeat.DONE_TALK), restored)).is_true()
		_finish(talk)
		assert_array(talk.visited_sections()).is_equal([&"start", ANSWERS[index], &"bowls"])
		# StewBeat sets this only after the conversation ends.
		assert_bool(restored.is_set(StewBeat.STEW_FLAG)).is_false()


func test_a_skipped_question_still_leaves_two_bowls() -> void:
	var state: DialogueState = DialogueState.new()
	var talk: DialogueRunner = DialogueRunner.new()
	assert_bool(talk.start(DialogueLibrary.find(StewBeat.DONE_TALK), state)).is_true()
	_finish(talk)
	assert_array(talk.visited_sections()).is_equal([&"start", &"bowls"])
	assert_bool(state.is_set(REPLY)).is_false()


func test_ship_remembers_supper_and_the_first_cove_even_after_reloading() -> void:
	var callbacks: Array[String] = ["dry socks", "two names", "breakfast"]
	for answer: int in 4:
		var state: DialogueState = DialogueState.new()
		state.set_flag(&"home_first_watch")
		state.set_flag(&"ship_lantern_low")
		if answer > 0:
			state.set_flag(REPLY, answer)
		var meal: String = _read(state, &"remedy")
		assert_str(meal).contains("two bowls")
		assert_bool(state.is_set(&"ship_lantern_low")).is_false()
		assert_bool(state.is_set(&"ship_warmed_lantern")).is_true()
		var restored: DialogueState = DialogueState.new()
		restored.restore(state.to_dict())
		var talk: String = _read(restored, &"deck_talk")
		assert_bool(restored.is_set(&"ship_deck_talk")).is_true()
		assert_str(talk).contains("crooked little tail")
		assert_str(talk).contains("cove")
		for index: int in callbacks.size():
			assert_bool(talk.contains(callbacks[index])).is_equal(answer == index + 1)


func test_old_ship_start_does_not_remember_a_box_it_never_saw() -> void:
	var state: DialogueState = DialogueState.new()
	assert_str(_read(state, &"remedy")).contains("never had soup")
	assert_str(_read(state, &"deck_talk")).contains("last mark on the old chart")


func test_the_mast_only_appears_if_the_toy_was_found() -> void:
	for status: int in 4:
		var state: DialogueState = DialogueState.new()
		state.set_flag(&"job_boat", status)
		var lines: String = _read(state, &"twin", &"box")
		assert_bool(lines.contains("mast")).is_equal(status >= 2)
		assert_bool(state.is_set(&"home_box_open")).is_true()


func _read(state: DialogueState, id: StringName, section: StringName = &"start") -> String:
	var talk: DialogueRunner = DialogueRunner.new()
	assert_bool(talk.start(DialogueLibrary.find(id), state, section)).is_true()
	var lines: PackedStringArray = []
	for step: int in 40:
		if not talk.is_active():
			break
		if talk.is_choosing():
			talk.choose(0)
		else:
			lines.append(talk.line.text)
			talk.advance()
	assert_bool(talk.is_active()).is_false()
	return "\n".join(lines)


func _finish(talk: DialogueRunner) -> void:
	for step: int in 8:
		if not talk.is_active():
			break
		talk.advance()
	assert_bool(talk.is_active()).is_false()
