extends GameTestSuite
## What each edit of the dialogue model does, what it refuses, and what the panel can ask.

const TALK: String = """# The heading.

~ start
? morning
-> chat
twin: Hm.

# About the chat.
~ chat
heron: Wet. [gruff]
? raining
heron: Very wet.
? else
heron: Less so.
- Ask -> chat
? not asked
- Leave -> END
"""

const REMARKS: String = """# Remarks.

? night
~ pipe [weight 2]
heron: Hrrm. [sound]

~ other
heron: Fine.
"""


func test_the_sections_and_what_they_hold() -> void:
	var document: DlgDocument = DlgDocument.from_text(TALK)

	var chat: DlgSection = document.section_named(&"chat")
	assert_array(document.sections().map(func(section: DlgSection) -> StringName:
		return section.name)).is_equal([&"start", &"chat"])
	assert_int(chat.header_number).is_equal(9)
	assert_int(chat.first_number).is_equal(8)
	assert_int(chat.last_number).is_equal(17)
	assert_int(chat.statements.size()).is_equal(5)
	assert_str(document.line_at(12).guard).is_equal("raining")
	assert_int(document.line_at(12).guard_number).is_equal(11)
	assert_bool(document.line_at(14).is_else).is_true()
	assert_int(chat.menu_at(17).size()).is_equal(2)
	assert_int(document.line_at(17).choice_number).is_equal(15)
	assert_array(document.speakers()).is_equal([&"twin", &"heron"])
	assert_array(document.cue_verbs()).is_empty()
	assert_array(document.jumps_to(&"chat").map(func(line: DlgLine) -> String:
		return "%s:%d" % [line.section, line.number])).is_equal(["start:5", "chat:15"])


func test_what_sits_above_a_section_belongs_to_it() -> void:
	var talk: DlgDocument = DlgDocument.from_text(TALK)
	var remarks: DlgDocument = DlgDocument.from_text(REMARKS, true)
	var unheaded: DlgDocument = DlgDocument.from_text("# About.\n\n? morning\nheron: Hm.\n")

	assert_that(talk.line_at(8).section).is_equal(&"chat")
	assert_that(talk.line_at(7).section).is_equal(&"start")
	assert_that(remarks.line_at(3).section).is_equal(&"pipe")
	assert_that(unheaded.line_at(3).section).is_equal(&"start")
	assert_that(unheaded.line_at(1).section).is_equal(&"")


func test_changing_words_keeps_the_tag() -> void:
	var document: DlgDocument = DlgDocument.from_text(TALK)

	var undo: DlgEdit = document.set_words(10, "  Dry.  ")

	assert_str(document.line_at(10).raw).is_equal("heron: Dry. [gruff]")
	assert_str(document.text()).is_equal(TALK.replace("Wet. [gruff]", "Dry. [gruff]"))
	var redo: DlgEdit = document.apply(undo)
	assert_str(document.text()).is_equal(TALK)
	document.apply(redo)
	assert_str(document.line_at(10).text).is_equal("Dry.")


func test_words_that_would_read_wrongly_are_refused() -> void:
	var document: DlgDocument = DlgDocument.from_text(TALK)
	var version: int = document.version

	for words: String in ["Look [here]", "   ", "Two\nlines"]:
		assert_object(document.set_words(6, words)).is_null()
		assert_str(document.last_error).is_not_empty()
	assert_object(document.set_words(5, "Hello.")).is_null()

	assert_str(document.text()).is_equal(TALK)
	assert_int(document.version).is_equal(version)


func test_changing_who_speaks() -> void:
	var document: DlgDocument = DlgDocument.from_text(TALK)

	assert_bool(document.set_speaker(6, &"twin").is_empty()).is_true()
	assert_object(document.set_speaker(6, &"Your Twin")).is_null()
	document.set_speaker(6, &"")

	assert_str(document.line_at(6).raw).is_equal("narrator: Hm.")
	document.set_speaker(6, &"lantern")
	assert_str(document.line_at(6).raw).is_equal("lantern: Hm.")


func test_changing_replies_and_jumps() -> void:
	var document: DlgDocument = DlgDocument.from_text(TALK)

	document.set_reply_text(15, "Ask -> again")
	document.set_reply_target(15, &"start")
	document.set_jump_target(5, &"END")

	assert_str(document.line_at(15).raw).is_equal("- Ask -> again -> start")
	assert_str(document.line_at(15).text).is_equal("Ask -> again")
	assert_str(document.line_at(5).raw).is_equal("-> END")
	assert_object(document.set_reply_target(15, &"nowhere")).is_null()
	assert_str(document.last_error).contains("no section called 'nowhere'")
	assert_object(document.set_jump_target(5, &"two words")).is_null()


func test_changing_a_cue_keeps_its_spacing() -> void:
	var document: DlgDocument = DlgDocument.from_text(
			"~ start\n@wait    1.5  \n@title Somewhere  at sea\n@hold_up frying_pan\n")

	document.set_cue_args(2, ["3"])
	document.set_cue_args(3, ["Somewhere", "on", "land", "now"])
	document.set_cue_args(4, [])

	assert_str(document.text()).is_equal(
			"~ start\n@wait    3  \n@title Somewhere on land now\n@hold_up\n")
	assert_object(document.set_cue_args(2, ["soon"])).is_null()
	assert_str(document.last_error).contains("@wait")
	assert_object(document.set_cue_args(2, ["1 2"])).is_null()
	document.set_cue_args(4, ["saucepan"])
	assert_str(document.line_at(4).raw).is_equal("@hold_up saucepan")


func test_new_lines_copy_the_files_spacing() -> void:
	var document: DlgDocument = DlgDocument.from_text(
			"~ start\n  twin :Hm.\n  -Go->start\n  ->END\n")

	document.insert_line(&"start", 1, &"lantern", "Yes.")
	document.insert_reply(&"start", 2, "Stay", &"start")
	document.insert_jump(&"start", 3, &"start")

	assert_str(document.text()).is_equal(
			"~ start\n  twin :Hm.\n  lantern :Yes.\n  -Stay->start\n  ->start\n"
			+ "  -Go->start\n  ->END\n")


func test_a_new_statement_goes_under_the_one_before_it() -> void:
	var text: String = "~ start\n# first\ntwin: One.\n# second\ntwin: Two.\n"
	var document: DlgDocument = DlgDocument.from_text(text)

	document.insert_cue(&"start", 0, &"wait", ["1"])
	assert_str(document.line_at(2).raw).is_equal("@wait 1")
	document.insert_set(&"start", 2, &"home_new")
	document.insert_clear(&"start", 4, &"home_new")

	assert_str(document.text()).is_equal("~ start\n@wait 1\n# first\ntwin: One.\n"
			+ "set home_new\n# second\ntwin: Two.\nclear home_new\n")
	assert_str(document.line_by_id(document.focus_id).raw).is_equal("clear home_new")


func test_lines_before_any_section_are_start() -> void:
	var document: DlgDocument = DlgDocument.from_text("# A note.\n? morning\ntwin: Hm.\n")

	document.insert_line(&"start", 0, &"twin", "First.")

	assert_str(document.text()).is_equal("# A note.\ntwin: First.\n? morning\ntwin: Hm.\n")
	assert_object(document.rename_section(&"start", &"talk")).is_null()
	assert_object(document.remove_section(&"start")).is_null()


func test_inserts_that_would_break_the_file_are_refused() -> void:
	var document: DlgDocument = DlgDocument.from_text(TALK)

	assert_object(document.insert_cue(&"chat", 0, &"dance")).is_null()
	assert_str(document.last_error).contains("no cue called")
	assert_object(document.insert_jump(&"chat", 0, &"nowhere")).is_null()
	assert_object(document.insert_line(&"chat", 6, &"twin", "Past the end.")).is_null()
	assert_object(document.insert_line(&"nowhere", 0, &"twin", "Hm.")).is_null()
	assert_object(document.insert_set(&"chat", 0, &"Not A Flag")).is_null()
	assert_object(document.insert_line(&"chat", 0, &"twin", "Hm [sigh]")).is_null()
	assert_str(document.text()).is_equal(TALK)


func test_removing_takes_the_guard_and_keeps_comments() -> void:
	var document: DlgDocument = DlgDocument.from_text(
			"~ start\n# keep me\n? morning\n# and me\ntwin: One.\ntwin: Two.\n")

	var undo: DlgEdit = document.remove_statement(5)

	assert_str(document.text()).is_equal("~ start\n# keep me\n# and me\ntwin: Two.\n")
	document.apply(undo)
	assert_str(document.line_at(5).guard).is_equal("morning")


func test_an_else_never_ends_up_answering_another_question() -> void:
	var document: DlgDocument = DlgDocument.from_text(TALK)

	assert_object(document.remove_statement(12)).is_null()
	assert_str(document.last_error).contains("? else")
	assert_object(document.move_statement(14, 0)).is_null()
	assert_object(document.move_statement(12, 4)).is_null()
	assert_str(document.text()).is_equal(TALK)

	assert_object(document.remove_statement(14)).is_not_null()
	assert_object(document.remove_statement(12)).is_not_null()


func test_an_else_is_followed_past_statements_the_game_drops() -> void:
	# The game can't read line 5, so it never asks "? night": the else answers "? morning".
	var source: String = "~ start\n? morning\ntwin: A.\n? night\nbroken\n? else\ntwin: B.\n"
	var document: DlgDocument = DlgDocument.from_text(source)

	assert_object(document.remove_statement(3)).is_null()
	assert_str(document.last_error).contains("? else")
	assert_str(document.text()).is_equal(source)

	assert_object(document.remove_statement(5)).is_not_null()
	assert_str(document.text()).is_equal(source.replace("? night\nbroken\n", ""))


func test_a_cue_the_game_drops_doesnt_split_a_menu() -> void:
	var source: String = "~ start\n- One -> END\n@nonsense\n- Two -> END\n"
	var document: DlgDocument = DlgDocument.from_text(source)

	assert_int(document.section_named(&"start").menu_at(2).size()).is_equal(2)


func test_removing_a_section_takes_every_question_waiting_on_it() -> void:
	var source: String = "? morning\n# note\n? night\n~ spare\nheron: S.\n\n~ other\nheron: O.\n"
	var document: DlgDocument = DlgDocument.from_text(source, true)

	assert_object(document.remove_section(&"spare")).is_not_null()
	assert_str(document.text()).is_equal("~ other\nheron: O.\n")


func test_a_stray_question_is_never_put_onto_something_else() -> void:
	var source: String = "~ a\nheron: A.\n? night\n"
	var document: DlgDocument = DlgDocument.from_text(source, true)

	assert_object(document.add_section(&"b")).is_null()
	assert_str(document.last_error).contains("'?'")
	assert_str(document.text()).is_equal(source)


func test_an_edit_never_wakes_a_second_section_of_the_same_name() -> void:
	# The game ignores the second "~ a", so "x: 3." belongs to b.
	var source: String = "~ start\n-> a\n~ a\nx: 1.\n~ b\nx: 2.\n~ a\nx: 3.\n"
	var document: DlgDocument = DlgDocument.from_text(source)

	assert_object(document.rename_section(&"a", &"c")).is_null()
	assert_str(document.last_error).contains("different section")
	assert_str(document.text()).is_equal(source)


func test_a_broken_cue_with_a_question_can_still_be_mended() -> void:
	var document: DlgDocument = DlgDocument.from_text("~ start\n? night\n@shot\n")

	assert_object(document.set_cue_args(3, PackedStringArray(["stove_nook"]))).is_not_null()
	assert_array(document.errors()).is_empty()


func test_a_name_with_a_line_break_in_it_is_refused() -> void:
	var document: DlgDocument = DlgDocument.from_text(TALK)

	assert_object(document.add_section(&"new\n")).is_null()
	assert_object(document.rename_section(&"chat", &"talk\n")).is_null()
	assert_object(document.set_speaker(10, &"twin\n")).is_null()
	assert_object(document.insert_set(&"chat", 0, &"home_flag\n")).is_null()
	assert_str(document.text()).is_equal(TALK)


func test_remarks_start_nothing_for_a_line_the_game_drops() -> void:
	# Remarks can't offer a reply, so the game drops line 1 and "~ start" is the first "start".
	var source: String = "- A -> END\n~ start\nheron: Hi.\n"
	var document: DlgDocument = DlgDocument.from_text(source, true)

	assert_int(document.section_named(&"start").header_number).is_equal(2)
	assert_object(document.remove_statement(1)).is_not_null()
	assert_str(document.text()).is_equal("~ start\nheron: Hi.\n")


func test_moving_takes_the_guard_along() -> void:
	var document: DlgDocument = DlgDocument.from_text(TALK)
	var id: int = document.line_at(5).id

	var undo: DlgEdit = document.move_statement(5, 1)

	assert_str(document.text()).is_equal(
			TALK.replace("? morning\n-> chat\ntwin: Hm.\n", "twin: Hm.\n? morning\n-> chat\n"))
	assert_int(document.line_by_id(id).number).is_equal(6)
	assert_int(document.focus_id).is_equal(id)
	document.apply(undo)
	assert_str(document.text()).is_equal(TALK)
	assert_int(document.line_by_id(id).number).is_equal(5)
	assert_bool(document.move_statement(5, 0).is_empty()).is_true()
	assert_object(document.move_statement(5, 2)).is_null()


func test_adding_a_section_leaves_a_gap_around_it() -> void:
	var document: DlgDocument = DlgDocument.from_text(TALK)

	document.add_section(&"between", &"start")
	assert_str(document.text()).is_equal(TALK.replace("twin: Hm.\n\n# About",
			"twin: Hm.\n\n~ between\n\n# About"))
	document.add_section(&"last")

	assert_str(document.text()).ends_with("- Leave -> END\n\n~ last\n")
	assert_object(document.add_section(&"chat")).is_null()
	assert_object(document.add_section(&"END")).is_null()
	assert_object(document.add_section(&"more", &"nowhere")).is_null()


func test_a_skip_goes_with_the_section_it_names() -> void:
	var document: DlgDocument = DlgDocument.from_text(
			"~ start\n@skip_to film\n-> END\n\n~ film\n@wait 1\n-> END\n", false)
	assert_array(document.errors()).is_empty()

	assert_object(document.remove_section(&"film")).is_null()
	assert_object(document.rename_section(&"film", &"evening")).is_not_null()

	assert_str(document.text()).contains("@skip_to evening\n")
	assert_array(document.errors()).is_empty()


func test_renaming_a_section_updates_what_jumps_to_it() -> void:
	var document: DlgDocument = DlgDocument.from_text(TALK)

	var undo: DlgEdit = document.rename_section(&"chat", &"talk")

	assert_str(document.text()).is_equal(TALK.replace("~ chat", "~ talk")
			.replace("-> chat", "-> talk"))
	assert_array(document.jumps_to(&"talk")).has_size(2)
	document.apply(undo)
	assert_str(document.text()).is_equal(TALK)
	assert_object(document.rename_section(&"start", &"begin")).is_null()
	assert_object(document.rename_section(&"chat", &"start")).is_null()
	assert_object(document.rename_section(&"chat", &"Big Talk")).is_null()
	assert_str(document.text()).is_equal(TALK)


func test_a_section_still_jumped_to_stays() -> void:
	var document: DlgDocument = DlgDocument.from_text(TALK)

	assert_object(document.remove_section(&"chat")).is_null()
	assert_str(document.last_error).contains("line 5")
	assert_object(document.remove_section(&"start")).is_null()
	assert_str(document.text()).is_equal(TALK)


func test_removing_a_section_takes_its_comments_and_no_others() -> void:
	var text: String = "~ start\ntwin: Hm.\n\n# About spare.\n~ spare\n-> spare\n# After it.\n\n" \
			+ "# --- Others ---\n\n~ other\ntwin: Other.\n"
	var document: DlgDocument = DlgDocument.from_text(text)

	var undo: DlgEdit = document.remove_section(&"spare")

	assert_str(document.text()).is_equal(
			"~ start\ntwin: Hm.\n\n# --- Others ---\n\n~ other\ntwin: Other.\n")
	document.apply(undo)
	assert_str(document.text()).is_equal(text)

	document.remove_section(&"other")
	assert_str(document.text()).is_equal("~ start\ntwin: Hm.\n\n# About spare.\n~ spare\n"
			+ "-> spare\n# After it.\n\n# --- Others ---\n")


func test_remarks_keep_their_guards_and_tags_and_refuse_choices() -> void:
	var document: DlgDocument = DlgDocument.from_text(REMARKS, true)

	var pipe: DlgSection = document.section_named(&"pipe")
	assert_str(pipe.guard).is_equal("night")
	assert_str(pipe.tags).is_equal("[weight 2]")
	assert_int(pipe.first_number).is_equal(3)
	assert_object(document.insert_reply(&"pipe", 1, "No", &"END")).is_null()
	assert_str(document.last_error).contains("can't offer choices")
	assert_object(document.insert_cue(&"pipe", 1, &"wait", ["1"])).is_null()

	document.rename_section(&"pipe", &"stovepipe")
	assert_str(document.line_at(4).raw).is_equal("~ stovepipe [weight 2]")
	document.remove_section(&"stovepipe")

	assert_str(document.text()).is_equal("# Remarks.\n\n~ other\nheron: Fine.\n")


func test_a_file_with_mistakes_can_still_be_changed() -> void:
	var text: String = "~ start\nwhat is this\ntwin: Hm.\n-> nowhere\n~ start\ntwin: Again.\n"
	var document: DlgDocument = DlgDocument.from_text(text)
	assert_array(document.errors()).has_size(3)
	assert_array(document.sections()).has_size(1)
	assert_int(document.line_at(5).kind).is_equal(DlgLine.Kind.OTHER)

	assert_object(document.set_words(3, "Fine.")).is_not_null()
	assert_object(document.insert_jump(&"start", 0, &"nowhere")).is_null()
	assert_object(document.remove_statement(2)).is_not_null()
	assert_array(document.errors()).has_size(2)


func test_it_counts_changes_and_knows_when_it_differs_from_disk() -> void:
	var document: DlgDocument = DlgDocument.from_text(TALK)
	var seen: Array[int] = [0]
	document.changed.connect(func() -> void: seen[0] += 1)
	var version: int = document.version

	var undo: DlgEdit = document.set_words(6, "Hello.")
	assert_bool(document.is_dirty).is_true()
	assert_int(document.version).is_equal(version + 1)
	document.apply(undo)

	assert_bool(document.is_dirty).is_false()
	assert_int(document.version).is_equal(version + 2)
	assert_int(seen[0]).is_equal(2)
	document.set_words(6, "Hello.")
	document.mark_saved()
	assert_bool(document.is_dirty).is_false()
	assert_str(document.saved_hash).is_equal(document.text().sha256_text())


func test_an_edit_only_applies_to_the_text_it_was_made_from() -> void:
	var document: DlgDocument = DlgDocument.from_text(TALK)
	var undo: DlgEdit = document.set_words(6, "Hello.")
	document.set_words(10, "Dry.")
	var text: String = document.text()

	assert_object(document.apply(undo)).is_null()
	assert_str(document.last_error).is_not_empty()
	assert_str(document.text()).is_equal(text)
	assert_object(document.apply(null)).is_null()


func test_reading_the_file_again_replaces_everything() -> void:
	var document: DlgDocument = DlgDocument.from_text(TALK)
	document.set_words(6, "Hello.")

	document.load_bytes("~ start\ntwin: From disk.\n".to_utf8_buffer())

	assert_bool(document.is_dirty).is_false()
	assert_str(document.line_at(2).text).is_equal("From disk.")


func test_a_line_keeps_its_id_while_others_change() -> void:
	var document: DlgDocument = DlgDocument.from_text(TALK)
	var id: int = document.line_at(10).id

	var undo: DlgEdit = document.insert_line(&"start", 0, &"twin", "Above.")
	assert_int(document.line_by_id(id).number).is_equal(11)
	var added: int = document.focus_id
	var redo: DlgEdit = document.apply(undo)

	assert_object(document.line_by_id(added)).is_null()
	document.apply(redo)
	assert_str(document.line_by_id(added).text).is_equal("Above.")
	assert_int(document.focus_id).is_equal(added)


func test_an_empty_file_can_be_written_from_nothing() -> void:
	var document: DlgDocument = DlgDocument.from_text("")

	document.add_section(&"start")
	document.insert_line(&"start", 0, &"twin", "Hm.")
	document.add_section(&"next")

	assert_str(document.text()).is_equal("~ start\ntwin: Hm.\n\n~ next\n")
