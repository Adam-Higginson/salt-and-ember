extends GameTestSuite
## What the Script panel does to a conversation, each step undoing as one.

const TEXT: String = """~ start
@shot wide cut
twin: One.
lantern: Two.
- Yes. -> yes
- No. -> END

~ yes
twin: Good.
-> END
"""


func test_a_new_line_goes_after_the_chosen_card() -> void:
	var model: DlgDocument = _model()
	var cards: Array[ScriptView.Card] = ScriptView.cards(model, &"start")

	var step: ScriptStep = ScriptEdits.add_line(model, &"start", cards[0], &"lantern", "New.")

	assert_bool(step.failed()).is_false()
	assert_str(model.text()).contains("twin: One.\nlantern: New.\nlantern: Two.")
	assert_str(model.line_by_id(step.focus_id).text).is_equal("New.")


func test_a_line_added_at_a_choice_goes_before_it() -> void:
	var model: DlgDocument = _model()
	var cards: Array[ScriptView.Card] = ScriptView.cards(model, &"start")

	ScriptEdits.add_line(model, &"start", cards[2], &"twin", "Before the choice.")

	assert_str(model.text()).contains("lantern: Two.\ntwin: Before the choice.\n- Yes.")


# bell_ringer's "ask": only the first reply has a condition, so a line after the
# menu would never be reached.
func test_a_line_added_at_a_partly_conditional_choice_goes_before_it() -> void:
	var model: DlgDocument = DlgDocument.new()
	model.load_bytes("~ ask\n? met\n- Carving. -> END\n- Goodnight. -> END\n".to_utf8_buffer())
	var cards: Array[ScriptView.Card] = ScriptView.cards(model, &"ask")

	ScriptEdits.add_line(model, &"ask", cards[0], &"twin", "Well.")

	assert_str(model.text()).contains("~ ask\ntwin: Well.\n? met\n- Carving.")


func test_choosing_another_track_keeps_how_the_music_comes_in() -> void:
	var cases: Array[Array] = [
		["a", "b", "b"], ["a 3.0", "b", "b 3.0"], ["crossfade a 3.0", "b", "crossfade b 3.0"],
		["crossfade a", "b", "crossfade b"], ["crossfade a 3.0", "stop", "stop 3.0"],
		["stop 2.0", "b", "b 2.0"],
	]
	for case: Array in cases:
		var had: String = case[0]
		var track: String = case[1]
		var wanted: String = case[2]
		var args: PackedStringArray = ScriptEdits.music_args(had.split(" "), track)
		assert_str(" ".join(args)).is_equal(wanted)
		assert_str(CueList.error_in(&"music", args)).is_empty()


func test_with_no_card_chosen_a_line_goes_before_what_ends_the_section() -> void:
	var model: DlgDocument = _model()

	ScriptEdits.add_line(model, &"yes", null, &"lantern", "Last words.")

	assert_str(model.text()).contains("twin: Good.\nlantern: Last words.\n-> END")


func test_a_cue_goes_with_the_card_before_its_words_and_after_its_other_cues() -> void:
	var model: DlgDocument = _model()
	var cards: Array[ScriptView.Card] = ScriptView.cards(model, &"start")

	var step: ScriptStep = ScriptEdits.add_cue(model, &"start", cards[0], &"wait",
			PackedStringArray(["1.0"]))

	assert_str(model.text()).contains("@shot wide cut\n@wait 1.0\ntwin: One.")
	assert_int(step.focus_id).is_equal(cards[0].id)
	assert_int(ScriptView.cards(model, &"start")[0].cue_ids.size()).is_equal(2)


func test_a_cue_with_no_card_goes_at_the_end() -> void:
	var model: DlgDocument = DlgDocument.from_text("~ start\ntwin: Hi.\n")

	ScriptEdits.add_cue(model, &"start", null, &"shot", PackedStringArray(["free"]))

	assert_str(model.text()).is_equal("~ start\ntwin: Hi.\n@shot free\n")


func test_a_cue_the_game_would_not_read_is_refused() -> void:
	var model: DlgDocument = _model()
	var cards: Array[ScriptView.Card] = ScriptView.cards(model, &"start")

	var step: ScriptStep = ScriptEdits.add_cue(model, &"start", cards[0], &"wait",
			PackedStringArray(["soon"]))

	assert_bool(step.failed()).is_true()
	assert_str(step.error).is_not_empty()
	assert_str(model.text()).is_equal(TEXT)


func test_a_choice_adds_two_replies_that_end_the_conversation_for_now() -> void:
	var model: DlgDocument = DlgDocument.from_text("~ start\ntwin: Hi.\n")

	var step: ScriptStep = ScriptEdits.add_choice(model, &"start", null,
			PackedStringArray(["Yes.", "No."]))

	assert_str(model.text()).is_equal("~ start\ntwin: Hi.\n- Yes. -> END\n- No. -> END\n")
	assert_str(model.line_by_id(step.focus_id).text).is_equal("Yes.")


func test_a_choice_is_not_put_against_another_one() -> void:
	var model: DlgDocument = _model()
	var cards: Array[ScriptView.Card] = ScriptView.cards(model, &"start")

	assert_bool(ScriptEdits.add_choice(model, &"start", cards[2]).failed()).is_true()
	assert_bool(ScriptEdits.add_choice(model, &"start", cards[1]).failed()).is_true()
	assert_str(model.text()).is_equal(TEXT)


func test_a_choice_can_have_another_reply() -> void:
	var model: DlgDocument = _model()
	var cards: Array[ScriptView.Card] = ScriptView.cards(model, &"start")

	ScriptEdits.add_reply(model, &"start", cards[2], "Maybe.", &"END")

	assert_str(model.text()).contains("- No. -> END\n- Maybe. -> END\n")


func test_a_branch_makes_a_section_named_from_the_words_and_sends_the_reply_there() -> void:
	var model: DlgDocument = _model()
	var reply: int = ScriptView.cards(model, &"start")[2].reply_ids[1]

	var step: ScriptStep = ScriptEdits.branch_to_new_section(model, reply, "I'll ring them.",
			&"twin")

	assert_bool(step.failed()).is_false()
	assert_str(model.line_by_id(reply).target).is_equal("ill_ring_them")
	assert_str(model.text()).contains("~ ill_ring_them\ntwin: …\n")
	var back: ScriptStep = step.apply(model)
	assert_str(model.text()).is_equal(TEXT)
	assert_object(back).is_not_null()


func test_section_names_are_plain_and_never_taken() -> void:
	var model: DlgDocument = _model()

	assert_str(String(ScriptEdits.section_name(model, "You ring"))).is_equal("you_ring")
	assert_str(String(ScriptEdits.section_name(model, "Yes"))).is_equal("yes_2")
	assert_str(String(ScriptEdits.section_name(model, "  ??? "))).is_equal("part")
	assert_str(String(ScriptEdits.section_name(model, "2nd go"))).is_equal("part_2nd_go")
	assert_str(String(ScriptEdits.section_name(model, "Yes", &"yes"))).is_equal("yes")


func test_a_card_moves_up_with_its_cues() -> void:
	var model: DlgDocument = _model()

	var step: ScriptStep = ScriptEdits.move_card(model, &"start", 1, -1)

	assert_bool(step.failed()).is_false()
	assert_str(model.text()).contains("~ start\nlantern: Two.\n@shot wide cut\ntwin: One.\n")
	step.apply(model)
	assert_str(model.text()).is_equal(TEXT)


func test_a_card_moves_down_with_its_cues() -> void:
	var model: DlgDocument = _model()

	ScriptEdits.move_card(model, &"start", 0, 1)

	assert_str(model.text()).contains("~ start\nlantern: Two.\n@shot wide cut\ntwin: One.\n")


func test_moving_past_either_end_does_nothing() -> void:
	var model: DlgDocument = _model()

	assert_bool(ScriptEdits.move_card(model, &"start", 0, -1).is_empty()).is_true()
	assert_bool(ScriptEdits.move_card(model, &"start", 2, 1).is_empty()).is_true()
	assert_str(model.text()).is_equal(TEXT)


func test_removing_a_card_takes_its_cues() -> void:
	var model: DlgDocument = _model()
	var cards: Array[ScriptView.Card] = ScriptView.cards(model, &"start")

	var step: ScriptStep = ScriptEdits.remove_card(model, cards[0])

	assert_str(model.text()).starts_with("~ start\nlantern: Two.\n")
	step.apply(model)
	assert_str(model.text()).is_equal(TEXT)


func test_a_cue_moves_among_the_cues_of_its_card() -> void:
	var model: DlgDocument = DlgDocument.from_text(
			"~ start\n@wait 1\n@shot wide\ntwin: Hi.\n")
	var card: ScriptView.Card = ScriptView.cards(model, &"start")[0]

	ScriptEdits.move_cue(model, &"start", card, card.cue_ids[0], 1)

	assert_str(model.text()).is_equal("~ start\n@shot wide\n@wait 1\ntwin: Hi.\n")


func test_a_move_that_waits_can_become_one_that_plays_under() -> void:
	var model: DlgDocument = DlgDocument.from_text("~ start\n@play bell\ntwin: Hi.\n")
	var card: ScriptView.Card = ScriptView.cards(model, &"start")[0]

	var step: ScriptStep = ScriptEdits.cue_verb(model, card.cue_ids[0], &"start",
			PackedStringArray(["bell"]))

	assert_str(model.text()).is_equal("~ start\n@start bell\ntwin: Hi.\n")
	step.apply(model)
	assert_str(model.text()).is_equal("~ start\n@play bell\ntwin: Hi.\n")


func test_a_section_can_be_added_renamed_and_removed() -> void:
	var model: DlgDocument = _model()

	ScriptEdits.new_section(model, "The end bit", &"twin")
	ScriptEdits.rename_section(model, &"the_end_bit", "Goodbye")

	assert_object(model.section_named(&"goodbye")).is_not_null()
	assert_bool(ScriptEdits.remove_section(model, &"yes").failed()).is_true()
	assert_bool(ScriptEdits.remove_section(model, &"goodbye").failed()).is_false()
	assert_str(model.text()).is_equal(TEXT)


func test_setting_where_a_reply_goes() -> void:
	var model: DlgDocument = _model()
	var reply: int = ScriptView.cards(model, &"start")[2].reply_ids[1]

	ScriptEdits.target(model, reply, &"yes")

	assert_str(model.line_by_id(reply).target).is_equal("yes")


# Every step undone, in reverse, leaves the file byte for byte as it was: whatever
# order the panel's buttons are pressed in.
func test_any_run_of_steps_undoes_to_the_file_as_it_was() -> void:
	var model: DlgDocument = _model()
	var done: Array[ScriptStep] = []
	var steps: Array[Callable] = [
		func(c: Array[ScriptView.Card]) -> ScriptStep:
			return ScriptEdits.add_line(model, &"start", c[0], &"twin", "A."),
		func(c: Array[ScriptView.Card]) -> ScriptStep:
			return ScriptEdits.add_cue(model, &"start", c[1], &"shot",
					PackedStringArray(["wide"])),
		func(c: Array[ScriptView.Card]) -> ScriptStep:
			return ScriptEdits.move_card(model, &"start", 1, -1),
		func(c: Array[ScriptView.Card]) -> ScriptStep:
			return ScriptEdits.remove_card(model, c[0]),
		func(c: Array[ScriptView.Card]) -> ScriptStep:
			return ScriptEdits.add_flag(model, &"start", c[0], &"home_workshop_met"),
		func(c: Array[ScriptView.Card]) -> ScriptStep:
			return ScriptEdits.new_section(model, "More", &"twin"),
		func(c: Array[ScriptView.Card]) -> ScriptStep:
			return ScriptEdits.words(model, c[0].id, "Changed."),
		func(c: Array[ScriptView.Card]) -> ScriptStep:
			return ScriptEdits.speaker(model, c[0].id, &"lantern"),
	]

	for make: Callable in steps:
		var step: ScriptStep = make.call(ScriptView.cards(model, &"start"))
		assert_bool(step.failed()).override_failure_message(step.error).is_false()
		done.append(step)
	assert_str(model.text()).is_not_equal(TEXT)
	for index: int in range(done.size() - 1, -1, -1):
		assert_object(done[index].apply(model)).is_not_null()

	assert_str(model.text()).is_equal(TEXT)


func _model() -> DlgDocument:
	return DlgDocument.from_text(TEXT)
