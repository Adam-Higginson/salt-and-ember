extends GameTestSuite
## A section of a conversation as the Script panel's cards.

const TEXT: String = """~ start
# Said the first time only.
? met
-> again
@shot wide cut
@face twin player
twin: So this is it.
set met
@shot close
lantern: Look.
- Yes. -> again
- No. -> END
@walk twin window
twin: Bye.
@shot free

~ again
twin: Back again?
-> END
"""


func test_cues_go_with_the_line_they_come_before() -> void:
	var cards: Array[ScriptView.Card] = _cards(&"start")

	assert_int(cards.size()).is_equal(6)
	assert_int(cards[0].kind).is_equal(ScriptView.Kind.JUMP)
	assert_int(cards[1].kind).is_equal(ScriptView.Kind.LINE)
	assert_int(cards[1].cue_ids.size()).is_equal(2)
	assert_int(cards[2].kind).is_equal(ScriptView.Kind.LINE)
	assert_int(cards[2].cue_ids.size()).is_equal(2)
	assert_int(cards[3].kind).is_equal(ScriptView.Kind.CHOICE)
	assert_int(cards[3].reply_ids.size()).is_equal(2)
	assert_int(cards[4].kind).is_equal(ScriptView.Kind.LINE)
	assert_int(cards[5].kind).is_equal(ScriptView.Kind.EFFECTS)
	assert_int(cards[5].cue_ids.size()).is_equal(1)


func test_each_card_knows_which_statements_it_holds() -> void:
	var model: DlgDocument = _model()
	var cards: Array[ScriptView.Card] = ScriptView.cards(model, &"start")
	var total: int = 0

	for card: ScriptView.Card in cards:
		assert_int(card.statement_ids().size()).is_equal(card.last_index - card.first_index + 1)
		assert_int(card.first_index).is_equal(total)
		total += card.statement_ids().size()

	assert_int(total).is_equal(model.section_named(&"start").statements.size())


func test_the_playing_card_is_found_by_its_words_and_line() -> void:
	var model: DlgDocument = _model()
	var cards: Array[ScriptView.Card] = ScriptView.cards(model, &"start")

	# A line, a reply on the choice's card, and a cue a script waits at.
	assert_int(ScriptView.card_playing(cards, model, 7, "So this is it.")).is_equal(cards[1].id)
	assert_int(ScriptView.card_playing(cards, model, 12, "No.")).is_equal(cards[3].id)
	assert_int(ScriptView.card_playing(cards, model, 13, "")).is_equal(cards[4].id)
	# The number the game gave is stale: the words say which.
	assert_int(ScriptView.card_playing(cards, model, 7, "Bye.")).is_equal(cards[4].id)
	# A number that now falls on a line of words isn't the cue the game waits at.
	assert_int(ScriptView.card_playing(cards, model, 7, "")).is_equal(0)
	# Not in this section, and words that are nowhere.
	assert_int(ScriptView.card_playing(cards, model, 18, "Back again?")).is_equal(0)
	assert_int(ScriptView.card_playing(cards, model, 7, "Never written.")).is_equal(0)
	assert_int(ScriptView.card_playing(cards, model, 0, "")).is_equal(0)


func test_words_said_twice_are_told_apart_only_by_the_line() -> void:
	var model: DlgDocument = DlgDocument.from_text("""~ start
twin: Hm.
lantern: Well.
twin: Hm.
""")
	var cards: Array[ScriptView.Card] = ScriptView.cards(model, &"start")

	assert_int(ScriptView.card_playing(cards, model, 4, "Hm.")).is_equal(cards[2].id)
	assert_int(ScriptView.card_playing(cards, model, 3, "Hm.")).is_equal(0)


func test_comments_are_shown_above_the_card_they_come_before() -> void:
	var cards: Array[ScriptView.Card] = _cards(&"start")

	assert_array(Array(cards[0].comments)).contains_exactly(["Said the first time only."])
	assert_array(Array(cards[1].comments)).is_empty()


func test_a_guarded_jump_does_not_end_the_section_for_good() -> void:
	var model: DlgDocument = _model()
	var cards: Array[ScriptView.Card] = ScriptView.cards(model, &"start")

	assert_bool(ScriptView.leaves(model, cards[0])).is_false()
	assert_bool(ScriptView.leaves(model, cards[3])).is_true()
	assert_bool(ScriptView.leaves(model, ScriptView.cards(model, &"again")[1])).is_true()


# The game offers a menu if any reply passes, so one reply is enough to be sure.
func test_a_choice_ends_the_section_if_it_is_always_offered() -> void:
	var offered: Dictionary[String, bool] = {
		"? met\n- A. -> END\n- B. -> END": true,
		"? met\n- A. -> END\n? else\n- B. -> END": true,
		"? met\n- A. -> END": false,
		"? met\n- A. -> END\n? asked\n- B. -> END": false,
	}
	for menu: String in offered:
		var model: DlgDocument = DlgDocument.new()
		model.load_bytes(("~ start\n%s\n" % menu).to_utf8_buffer())
		var cards: Array[ScriptView.Card] = ScriptView.cards(model, &"start")
		var left: bool = ScriptView.leaves(model, cards[0])
		assert_bool(left).override_failure_message(menu).is_equal(offered[menu])


func test_the_shot_showing_at_a_line_is_the_last_one_before_it() -> void:
	var model: DlgDocument = _model()
	var cards: Array[ScriptView.Card] = ScriptView.cards(model, &"start")

	assert_str(ScriptView.shot_at(model, cards[1].id)).is_equal("wide")
	assert_str(ScriptView.shot_at(model, cards[2].id)).is_equal("close")
	assert_str(ScriptView.shot_at(model, cards[4].id)).is_equal("close")
	assert_str(ScriptView.shot_at(model, ScriptView.cards(model, &"again")[0].id)).is_empty()


func test_a_card_is_seen_from_the_last_cut_it_holds() -> void:
	var model: DlgDocument = _model()
	var cards: Array[ScriptView.Card] = ScriptView.cards(model, &"start")

	# Cuts before a line, none of its own, a menu, and cues with no line.
	assert_str(ScriptView.shot_for(model, cards[2])).is_equal("close")
	assert_str(ScriptView.shot_for(model, cards[4])).is_equal("close")
	assert_str(ScriptView.shot_for(model, cards[3])).is_equal("close")
	assert_str(ScriptView.shot_for(model, cards[5])).is_equal("free")
	assert_str(ScriptView.shot_for(model, cards[0])).is_empty()


func test_doings_that_let_the_camera_go_are_seen_from_the_shot_they_held() -> void:
	var model: DlgDocument = DlgDocument.from_text("~ start\n@shot close\n@wait 1\n@shot free\n")
	var cards: Array[ScriptView.Card] = ScriptView.cards(model, &"start")

	assert_int(cards.size()).is_equal(1)
	assert_str(ScriptView.shot_for(model, cards[0])).is_equal("close")


func test_finding_the_card_a_line_is_in() -> void:
	var model: DlgDocument = _model()
	var cards: Array[ScriptView.Card] = ScriptView.cards(model, &"start")

	assert_object(ScriptView.card_with(cards, cards[2].cue_ids[1])).is_same(cards[2])
	assert_object(ScriptView.card_with(cards, cards[3].reply_ids[1])).is_same(cards[3])
	assert_object(ScriptView.card_with(cards, 9999)).is_null()


func test_a_section_that_is_not_there_has_no_cards() -> void:
	assert_array(_cards(&"nowhere")).is_empty()


func test_an_unreadable_line_is_a_card_of_its_own() -> void:
	var model: DlgDocument = DlgDocument.from_text("~ start\ntwin: Hi.\nnonsense here\n")

	var cards: Array[ScriptView.Card] = ScriptView.cards(model, &"start")

	assert_int(cards.size()).is_equal(2)
	assert_int(cards[1].kind).is_equal(ScriptView.Kind.OTHER)


func test_every_conversation_in_the_game_reads_into_cards() -> void:
	for file: String in DirAccess.get_files_at("res://data/dialogue"):
		if not file.ends_with(".dlg"):
			continue
		var model: DlgDocument = DlgDocument.load_file("res://data/dialogue/" + file)
		for section: DlgSection in model.sections():
			var held: int = 0
			for card: ScriptView.Card in ScriptView.cards(model, section.name):
				held += card.statement_ids().size()
			assert_int(held).override_failure_message("%s ~ %s" % [file, section.name]) \
					.is_equal(section.statements.size())


func _model() -> DlgDocument:
	return DlgDocument.from_text(TEXT)


func _cards(section: StringName) -> Array[ScriptView.Card]:
	return ScriptView.cards(_model(), section)
