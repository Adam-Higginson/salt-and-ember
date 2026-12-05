extends GameTestSuite
## The Script panel with a stand-in editor: what it shows, and that its commands
## add, undo, save and look after outside changes.

const TEXT: String = """~ start
@shot the_whole_room cut
twin: First.
lantern: Second.
"""

var _editor: SeFakeEditor
var _services: SeServices
var _folder: String
var _path: String
var _said: PackedStringArray = PackedStringArray()


func before_test() -> void:
	_editor = SeFakeEditor.new()
	_services = SeServices.new(_editor)
	_said = PackedStringArray()
	_services.status_message.connect(func(text: String, _bad: bool) -> void:
			_said.append(text))
	_folder = "user://script_panel%s_%d" % [OS.get_environment("TEST_SHARD"),
			OS.get_process_id()]
	DirAccess.make_dir_recursive_absolute(_folder)
	# The name of a real conversation, so there's a moment to play it in.
	_path = _folder.path_join("workshop.dlg")
	_write(TEXT)
	_services.player.launch_path = _folder.path_join("launch.cfg")


func after_test() -> void:
	_services.shutdown()
	for file: String in DirAccess.get_files_at(_folder):
		DirAccess.remove_absolute(_folder.path_join(file))
	DirAccess.remove_absolute(_folder)
	await get_tree().process_frame


func test_it_shows_the_sections_cards() -> void:
	var panel: SeScriptPanel = _open()

	var cards: Array = panel.se_report()["cards"]

	assert_int(cards.size()).is_equal(2)
	assert_str(str(cards[0]["who"])).is_equal("Your twin")
	assert_str(str(cards[0]["words"])).contains("First.")
	assert_str(str(cards[0]["chips"])).contains("The whole room · cut")
	assert_str(str(panel.se_report()["save"]["text"])).is_equal("✓ Saved")


func test_adding_a_line_can_be_undone_and_redone() -> void:
	var panel: SeScriptPanel = _open()

	_run(SeScriptPanel.COMMAND_LINE)
	panel.refresh_now()
	assert_int(_cards(panel).size()).is_equal(3)
	assert_bool(panel.document().is_dirty()).is_true()

	_run(SeScriptPanel.COMMAND_UNDO)
	panel.refresh_now()
	assert_int(_cards(panel).size()).is_equal(2)
	assert_bool(panel.document().is_dirty()).is_false()

	_run(SeScriptPanel.COMMAND_REDO)
	panel.refresh_now()
	assert_int(_cards(panel).size()).is_equal(3)


func test_words_being_typed_count_as_unsaved_and_are_saved() -> void:
	var panel: SeScriptPanel = _open()
	var line: DlgLine = panel.model().sections()[0].statements[1]

	panel.card_view().field_for(line.id).type("Typed, not yet taken.")

	assert_str(_services.documents.unsaved_status("")).contains("Workshop")
	_run(SeScriptPanel.COMMAND_SAVE)
	assert_str(_read()).is_equal(TEXT.replace("First.", "Typed, not yet taken."))
	assert_bool(panel.document().is_dirty()).is_false()


func test_its_keys_belong_to_it_only_while_it_has_the_keyboard() -> void:
	var panel: SeScriptPanel = _open()
	var undo: InputEventKey = InputEventKey.new()
	undo.keycode = KEY_Z
	undo.ctrl_pressed = true
	undo.pressed = true

	assert_bool(_services.commands.handle_key(undo)).is_false()

	# Even with nothing to undo, so the scene isn't undone instead.
	panel.grab_focus()
	assert_bool(_services.commands.handle_key(undo)).is_true()


func test_a_change_made_outside_is_not_overwritten() -> void:
	var panel: SeScriptPanel = _open()
	_run(SeScriptPanel.COMMAND_LINE)
	_write(TEXT.replace("Second.", "Theirs."))

	_services.documents.check_disk()
	panel.refresh_now()

	var banner: Dictionary = panel.se_report()["banner"]
	var actions: PackedStringArray = banner["actions"]
	assert_array(Array(actions)).contains_exactly(["Compare", "Take theirs", "Keep mine"])
	_run(SeScriptPanel.COMMAND_SAVE)
	assert_str(_read()).contains("Theirs.")
	assert_str(_read()).not_contains("…")

	panel.toggle_compare()
	panel.refresh_now()
	assert_str(str(panel.se_report()["compare"])).contains("Theirs.")

	panel.keep_mine()
	_run(SeScriptPanel.COMMAND_SAVE)
	assert_str(_read()).contains("…")
	assert_str(_read()).not_contains("Theirs.")


func test_taking_theirs_can_be_undone() -> void:
	var panel: SeScriptPanel = _open()
	_run(SeScriptPanel.COMMAND_LINE)
	_write(TEXT.replace("Second.", "Theirs."))
	_services.documents.check_disk()

	panel.take_theirs()
	panel.refresh_now()
	assert_str(panel.model().text()).contains("Theirs.")
	assert_bool(panel.document().is_dirty()).is_false()

	_run(SeScriptPanel.COMMAND_UNDO)
	assert_str(panel.model().text()).contains("…")
	assert_bool(panel.document().is_dirty()).is_true()
	assert_bool(panel.document().conflicted).is_true()


func test_a_saved_conversation_changed_outside_is_read_again() -> void:
	var panel: SeScriptPanel = _open()
	panel.select_card(panel.cards_now()[1].id)
	_write(TEXT.replace("Second.", "Theirs."))

	_services.documents.check_disk()
	panel.refresh_now()

	var cards: Array = _cards(panel)
	assert_str(str(cards[1]["words"])).contains("Theirs.")
	# The same place is still the one in hand.
	var selected: bool = cards[1]["selected"]
	assert_bool(selected).is_true()
	assert_str(" ".join(_said)).contains("read again")


func test_a_camera_cut_is_chosen_from_a_picker() -> void:
	var panel: SeScriptPanel = _open()
	panel.select_card(panel.cards_now()[1].id)

	_run(SeScriptPanel.COMMAND_CAMERA)
	assert_bool(panel.popups.picker.choose("=free")).is_true()

	assert_str(panel.model().text()).contains("@shot free\nlantern: Second.")


func test_a_choice_and_a_new_branch() -> void:
	var panel: SeScriptPanel = _open()
	panel.select_card(panel.cards_now()[1].id)
	_run(SeScriptPanel.COMMAND_CHOICE)
	panel.refresh_now()
	var reply: int = panel.cards_now()[2].reply_ids[0]

	assert_bool(panel.apply(ScriptEdits.branch_to_new_section(panel.model(), reply,
			"You ring", &"twin"))).is_true()
	panel.refresh_now()

	assert_str(panel.model().text()).contains("-> you_ring")
	assert_str(str(panel.se_report()["pills"]["pills"])).contains("You ring")


func test_a_saved_conversation_plays_where_it_runs_at_once() -> void:
	_open()

	_run(SeScriptPanel.COMMAND_PLAY)

	assert_array(_editor.played).contains_exactly(["res://scenes/workshop/workshop.tscn"])
	var note: LaunchRequest = LaunchRequest.take(_services.player.launch_path, true,
			Time.get_unix_time_from_system())
	assert_str(note.run).is_equal("workshop.start")


func test_playing_unsaved_words_asks_first_then_saves_and_plays() -> void:
	var panel: SeScriptPanel = _open()
	_run(SeScriptPanel.COMMAND_LINE)

	_run(SeScriptPanel.COMMAND_PLAY)

	assert_bool(_services.save_first.is_asking()).is_true()
	assert_bool(panel.document().is_dirty()).is_true()
	assert_array(_editor.played).is_empty()

	_services.save_first.save_all_and_continue()

	assert_bool(panel.document().is_dirty()).is_false()
	assert_array(_editor.played).contains_exactly(["res://scenes/workshop/workshop.tscn"])


func test_cancelling_the_question_saves_and_plays_nothing() -> void:
	var panel: SeScriptPanel = _open()
	_run(SeScriptPanel.COMMAND_LINE)
	_run(SeScriptPanel.COMMAND_PLAY)

	_services.save_first.cancel()

	assert_bool(panel.document().is_dirty()).is_true()
	assert_str(FileAccess.get_file_as_string(_path)).is_equal(TEXT)
	assert_array(_editor.played).is_empty()


func test_playing_from_the_panel_brings_it_back_from_output() -> void:
	var panel: SeScriptPanel = _open()
	var asked: Array[bool] = []
	panel.show_requested.connect(func() -> void: asked.append(true))

	_run(SeScriptPanel.COMMAND_PLAY)
	await get_tree().process_frame

	assert_int(asked.size()).is_equal(1)


func test_it_comes_back_after_the_question_only_if_the_game_started() -> void:
	var panel: SeScriptPanel = _open()
	var asked: Array[bool] = []
	panel.show_requested.connect(func() -> void: asked.append(true))
	_run(SeScriptPanel.COMMAND_LINE)

	_run(SeScriptPanel.COMMAND_PLAY)
	_services.save_first.cancel()
	await get_tree().process_frame

	assert_array(asked).is_empty()

	_run(SeScriptPanel.COMMAND_PLAY)
	await get_tree().process_frame
	assert_array(asked).is_empty()
	_services.save_first.save_all_and_continue()
	await get_tree().process_frame

	assert_int(asked.size()).is_equal(1)


func test_the_line_the_running_game_plays_is_filled_as_it_moves_on() -> void:
	var panel: SeScriptPanel = _open()
	_services.link.session_started()

	_game_says("start", 3, "First.")
	assert_array(_marked(panel)).contains_exactly([true, false])
	_game_says("start", 4, "Second.")
	assert_array(_marked(panel)).contains_exactly([false, true])
	_services.link.session_stopped()

	assert_array(_marked(panel)).contains_exactly([false, false])


func test_a_cue_the_game_waits_at_fills_its_card() -> void:
	var panel: SeScriptPanel = _open()
	_services.link.session_started()

	_game_says("start", 2, "")

	assert_array(_marked(panel)).contains_exactly([true, false])


func test_the_mark_follows_the_words_when_an_edit_has_moved_them() -> void:
	var panel: SeScriptPanel = _open()
	_services.link.session_started()
	panel.select_card(panel.cards_now()[0].id)
	_run(SeScriptPanel.COMMAND_LINE)
	panel.refresh_now()

	# The game still counts the file it read, where "Second." is line 4.
	_game_says("start", 4, "Second.")

	assert_array(_marked(panel)).contains_exactly([false, false, true])


func test_another_section_or_conversation_playing_fills_nothing() -> void:
	var panel: SeScriptPanel = _open()
	_services.link.session_started()

	_game_says("again", 3, "First.")
	assert_array(_marked(panel)).contains_exactly([false, false])
	_game_says("start", 3, "First.", "heron")

	assert_array(_marked(panel)).contains_exactly([false, false])
	assert_str(String(panel.section())).is_equal("start")


func test_the_mark_is_kept_when_the_cards_are_drawn_again() -> void:
	var panel: SeScriptPanel = _open()
	_services.link.session_started()
	_game_says("start", 4, "Second.")

	panel.select_card(panel.cards_now()[0].id)
	_run(SeScriptPanel.COMMAND_LINE)
	panel.refresh_now()

	assert_array(_marked(panel)).contains_exactly([false, false, true])


func test_replay_asks_the_running_game_once_the_words_are_saved() -> void:
	var panel: SeScriptPanel = _open()
	var sent: Array[String] = []
	_services.link.send = func(message: String, _data: Array) -> bool:
		sent.append(message)
		return true
	assert_bool(_services.commands.run(SeScriptPanel.COMMAND_REPLAY)).is_false()
	_services.link.session_started()

	_run(SeScriptPanel.COMMAND_LINE)
	_run(SeScriptPanel.COMMAND_REPLAY)
	assert_array(sent).is_empty()
	assert_str(_said[-1]).contains("Ctrl+S")
	_run(SeScriptPanel.COMMAND_SAVE)
	_run(SeScriptPanel.COMMAND_REPLAY)

	assert_array(sent).contains_exactly([LinkMessages.REPLAY])
	assert_bool(panel.document().is_dirty()).is_false()


func test_the_playing_card_is_brought_into_view_even_after_being_hidden() -> void:
	var panel: SeScriptPanel = await _long_conversation()
	_services.link.session_started()

	var scroll: ScrollContainer = panel.card_view().get_parent().get_parent() as ScrollContainer
	panel.visible = false
	_game_says("start", 22, "Line 21")
	await _scrolled()

	# Nothing is scrolled while there's no list to see.
	assert_int(scroll.scroll_vertical).is_equal(0)
	panel.visible = true
	await _scrolled()
	assert_bool(_in_view(panel, 20)).is_true()
	_game_says("start", 3, "Line 2")
	await _scrolled()
	assert_bool(_in_view(panel, 1)).is_true()


func test_a_card_added_halfway_down_stays_in_view() -> void:
	var panel: SeScriptPanel = await _long_conversation()
	panel.select_card(panel.cards_now()[4].id)

	_run(SeScriptPanel.COMMAND_LINE)
	await _scrolled()

	assert_bool(_in_view(panel, 5)).is_true()


func test_clicking_words_opens_them_to_type_and_chooses_the_card() -> void:
	var panel: SeScriptPanel = await _laid_out()
	var line: DlgLine = panel.model().sections()[0].statements[2]
	var field: SeWordsField = panel.card_view().field_for(line.id)

	await _click(field)

	assert_bool(field.is_editing()).is_true()
	var selected: bool = _cards(panel)[1]["selected"]
	assert_bool(selected).is_true()


func test_ctrl_z_straight_after_adding_a_line_takes_the_line_back() -> void:
	var panel: SeScriptPanel = await _laid_out()
	panel.grab_focus()
	_run(SeScriptPanel.COMMAND_LINE)
	await _settle()
	# The new line is open to type into.
	assert_object(get_viewport().gui_get_focus_owner()).is_instanceof(TextEdit)

	await _press(KEY_Z, true)

	assert_int(_cards(panel).size()).is_equal(2)
	assert_str(panel.model().text()).is_equal(TEXT)
	assert_bool(panel.has_focus_inside()).is_true()


func test_undo_takes_typing_back_before_it_means_the_conversation() -> void:
	var panel: SeScriptPanel = await _laid_out()
	var line: DlgLine = panel.model().sections()[0].statements[1]
	var field: SeWordsField = panel.card_view().field_for(line.id)
	await _click(field)

	# Nothing typed yet: the words aren't blanked.
	await _press(KEY_Z, true)
	assert_str(field.current_text()).is_equal("First.")

	await _click(field)
	SeDriver.type_text(get_tree().root, "New words.")
	await _press(KEY_ENTER, false)

	assert_str(panel.model().text()).contains("twin: New words.")
	assert_bool(panel.has_focus_inside()).is_true()


func test_the_keyboard_stays_after_a_section_is_clicked() -> void:
	_write(TEXT + "\n~ later\ntwin: Third.\n")
	var panel: SeScriptPanel = await _laid_out()

	await _click(_button(panel, "Later"))

	assert_str(String(panel.section())).is_equal("later")
	assert_bool(panel.has_focus_inside()).is_true()


func test_clicking_away_keeps_the_words_and_leaves_the_keyboard_there() -> void:
	var panel: SeScriptPanel = await _laid_out()
	var elsewhere: LineEdit = auto_free(LineEdit.new())
	add_child(elsewhere)
	elsewhere.position = Vector2(1000.0, 10.0)
	elsewhere.size = Vector2(200.0, 40.0)
	var line: DlgLine = panel.model().sections()[0].statements[1]
	await _click(panel.card_view().field_for(line.id))
	SeDriver.type_text(get_tree().root, "Kept.")

	await _click(elsewhere)

	assert_str(panel.model().text()).contains("twin: Kept.")
	# Or the next Ctrl+Z would undo the conversation instead of what's there.
	assert_object(get_viewport().gui_get_focus_owner()).is_same(elsewhere)


func test_the_keyboard_stays_after_each_of_the_banners_buttons() -> void:
	var panel: SeScriptPanel = await _laid_out()
	panel.grab_focus()
	_run(SeScriptPanel.COMMAND_LINE)
	await _settle()
	for label: String in ["Compare", "Take theirs", "Keep mine"]:
		if label == "Keep mine":
			_run(SeScriptPanel.COMMAND_UNDO)
		_write(TEXT.replace("Second.", "Theirs, before %s." % label))
		_services.documents.check_disk()
		await _settle()

		await _click(_button(panel, label))

		assert_bool(panel.has_focus_inside()) \
				.override_failure_message("The keyboard left after %s" % label).is_true()


func test_a_conversation_that_has_gone_says_so_and_offers_another() -> void:
	var panel: SeScriptPanel = _panel()

	panel.open_conversation(&"no_such_conversation")
	panel.refresh_now()

	var notice: Dictionary = panel.se_report()["notice"]
	assert_str(str(notice["text"])).contains("isn't there")
	assert_str(str(notice["action"])).is_equal("Choose a conversation")


func test_a_file_line_number_chooses_its_card() -> void:
	_write(TEXT + "\n~ later\ntwin: Third.\n")
	var panel: SeScriptPanel = _open()

	panel.show_file_line(7)

	assert_str(String(panel.section())).is_equal("later")
	assert_bool(panel.selected_card().has_line(panel.model().line_at(7).id)).is_true()
	# A cue's line chooses the card it happens with; a line that isn't there, nothing.
	panel.show_file_line(2)
	panel.show_file_line(99)
	assert_str(String(panel.section())).is_equal("start")
	assert_bool(panel.selected_card().has_line(panel.model().line_at(2).id)).is_true()


func test_script_open_shows_the_conversation_another_area_chose() -> void:
	var panel: SeScriptPanel = _unseen_panel()
	var asked: Array[bool] = []
	panel.show_requested.connect(func() -> void: asked.append(true))
	_services.workspace.set_conversation(&"workshop", &"start")

	_run(SeScriptPanel.COMMAND_OPEN)

	assert_array(asked).is_not_empty()
	assert_str(panel.document().path).ends_with("workshop.dlg")


func test_another_area_asking_for_a_line_chooses_it_in_a_panel_never_seen() -> void:
	# The signal is the Story area's; stand in for it where it isn't yet.
	if not _services.has_signal(SeScriptPanel.WANTED_SIGNAL):
		_services.add_user_signal(SeScriptPanel.WANTED_SIGNAL)
	var panel: SeScriptPanel = _unseen_panel()
	var real: SeDlgDocument = SeDlgDocument.open("res://data/dialogue/workshop.dlg")
	var number: int = 0
	for section: DlgSection in real.model.sections():
		for line: DlgLine in section.statements:
			if not line.speaker.is_empty():
				number = line.number

	_services.emit_signal(SeScriptPanel.WANTED_SIGNAL, &"workshop", &"start", number)
	_run(SeScriptPanel.COMMAND_OPEN)

	var wanted: int = panel.model().line_at(number).id
	assert_bool(panel.selected_card().has_line(wanted)).is_true()


func test_words_that_cant_be_written_stay_in_their_box() -> void:
	_write(TEXT + "\n~ later\ntwin: Third.\n")
	var panel: SeScriptPanel = _open()
	var line: DlgLine = panel.model().sections()[0].statements[1]
	var field: SeWordsField = panel.card_view().field_for(line.id)
	field.type("Wait [here]")

	_run(SeScriptPanel.COMMAND_SAVE)
	# Nothing else happens under them: not a new line, another section or a redraw.
	_run(SeScriptPanel.COMMAND_LINE)
	panel.show_section(&"later")
	panel.take_theirs()
	_services.catalog.cleared.emit()
	panel.refresh_now()

	assert_str(field.current_text()).is_equal("Wait [here]")
	assert_bool(field.is_editing()).is_true()
	assert_bool(panel.document().is_dirty()).is_true()
	assert_str(String(panel.section())).is_equal("start")
	assert_str(_read()).not_contains("[here]")
	assert_str(panel.model().text()).is_equal(_read())
	assert_str(" ".join(_said)).contains("can't be written")

	field.cancel()
	panel.refresh_now()
	assert_bool(panel.document().is_dirty()).is_false()
	panel.show_section(&"later")
	assert_str(String(panel.section())).is_equal("later")


func test_enter_on_refused_words_keeps_the_keyboard_in_the_box() -> void:
	var panel: SeScriptPanel = await _laid_out()
	var line: DlgLine = panel.model().sections()[0].statements[1]
	var field: SeWordsField = panel.card_view().field_for(line.id)
	field.begin_edit()
	await _settle()
	field.type("Wait [here]")

	await _press(KEY_ENTER, false)

	assert_bool(field.is_editing()).is_true()
	assert_object(get_viewport().gui_get_focus_owner()).is_instanceof(TextEdit)


func test_undoing_a_new_section_goes_back_to_one_that_is_there() -> void:
	var panel: SeScriptPanel = _open()
	var name: StringName = ScriptEdits.section_name(panel.model(), "Try it")
	var step: ScriptStep = ScriptEdits.new_section(panel.model(), "Try it", &"twin")
	assert_bool(panel.apply(step)).is_true()
	panel.show_section(name)

	_run(SeScriptPanel.COMMAND_UNDO)
	panel.refresh_now()

	assert_str(String(panel.section())).is_equal("start")
	assert_int(_cards(panel).size()).is_equal(2)
	_run(SeScriptPanel.COMMAND_LINE)
	panel.refresh_now()
	assert_int(_cards(panel).size()).is_equal(3)


func test_the_chosen_line_is_said_to_the_other_areas() -> void:
	_write(TEXT + "\n~ later\ntwin: Third.\n")
	var panel: SeScriptPanel = _open()
	var heard: Array[int] = []
	_services.workspace.line_changed.connect(func(line: int) -> void: heard.append(line))
	var first: int = panel.model().sections()[0].statements[1].id

	panel.show_line(first)
	assert_int(_services.workspace.line).is_equal(first)
	# Another section: the line belonged to the one left.
	panel.show_section(&"later")
	panel.refresh_now()
	assert_int(_services.workspace.line).is_equal(0)
	# Another area meaning another conversation clears it too.
	panel.show_line(first)
	_services.workspace.set_line(first)
	_services.workspace.set_conversation(&"somewhere_else", &"start")
	assert_int(_services.workspace.line).is_equal(0)
	assert_array(heard).contains([first, 0])


# A panel in a closed bottom panel: nothing is built yet.
func _unseen_panel() -> SeScriptPanel:
	var panel: SeScriptPanel = auto_free(SeScriptPanel.new(_services))
	panel.visible = false
	add_child(panel)
	return panel


func _panel() -> SeScriptPanel:
	var panel: SeScriptPanel = auto_free(SeScriptPanel.new(_services))
	add_child(panel)
	panel.build()
	return panel


func _open() -> SeScriptPanel:
	var panel: SeScriptPanel = _panel()
	assert_bool(panel.open_file(_path)).is_true()
	panel.refresh_now()
	return panel


# Open at half-screen width with everything in its place, so it can be clicked.
func _laid_out() -> SeScriptPanel:
	var panel: SeScriptPanel = _open()
	panel.size = Vector2(900.0, 700.0)
	await _settle()
	return panel


func _button(panel: SeScriptPanel, label: String) -> Button:
	for node: Node in panel.find_children("*", "Button", true, false):
		var button: Button = node as Button
		if button.text == label and button.is_visible_in_tree():
			return button
	fail("No button %s on screen." % label)
	return null


func _settle() -> void:
	for frame: int in 3:
		await get_tree().process_frame


func _click(control: Control) -> void:
	var at: Vector2 = control.get_global_rect().get_center()
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		event.global_position = at
		get_viewport().push_input(event, true)
	await _settle()


func _press(key: Key, ctrl: bool) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = key
		event.ctrl_pressed = ctrl
		event.pressed = pressed
		get_viewport().push_input(event)
	await _settle()


func _cards(panel: SeScriptPanel) -> Array:
	var cards: Array = panel.se_report()["cards"]
	return cards


# Thirty lines, "Line 1" on the file's line 2, in a panel with room for a few.
func _long_conversation() -> SeScriptPanel:
	var text: String = "~ start\n"
	for number: int in 30:
		text += "twin: Line %d\n" % (number + 1)
	_write(text)
	var panel: SeScriptPanel = await _laid_out()
	panel.size = Vector2(900.0, 400.0)
	await _scrolled()
	return panel


# Long enough for the list to scroll to what it was asked to show.
func _scrolled() -> void:
	for frame: int in 30:
		await get_tree().process_frame


# Whether the whole of card [param index] can be seen in the list.
func _in_view(panel: SeScriptPanel, index: int) -> bool:
	var card: Control = panel.card_view().card_node(panel.cards_now()[index].id)
	var scroll: ScrollContainer = panel.card_view().get_parent().get_parent() as ScrollContainer
	var seen: Rect2 = scroll.get_global_rect().grow(1.0)
	return seen.encloses(card.get_global_rect())


# What the running game says it is playing, as the link hears it.
func _game_says(section: String, line: int, text: String,
		conversation: String = "workshop") -> void:
	var clips: Array[Dictionary] = []
	_services.link.receive(LinkMessages.NOW, [LinkMessages.now(conversation, section, line,
			text, "", "", false, clips, {}, PackedStringArray())])


# Which cards are filled as playing, in order.
func _marked(panel: SeScriptPanel) -> Array:
	return _cards(panel).map(func(card: Dictionary) -> bool:
			var filled: bool = card["now"]
			return filled)


func _run(command: StringName) -> void:
	assert_bool(_services.commands.run(command)) \
			.override_failure_message("%s didn't run" % command).is_true()


func _write(text: String) -> void:
	var file: FileAccess = FileAccess.open(_path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _read() -> String:
	return FileAccess.get_file_as_string(_path)
