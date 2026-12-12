extends GameTestSuite
## The answer survives the cooking steps and a save. Skipping leaves no invented answer.

const REPLY: StringName = &"home_crossing_reply"
const ANSWERS: Array[StringName] = [&"keen", &"together", &"stay"]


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


func _finish(talk: DialogueRunner) -> void:
	for step: int in 8:
		if not talk.is_active():
			break
		talk.advance()
	assert_bool(talk.is_active()).is_false()
