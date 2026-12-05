extends GameTestSuite
## Cues go into a conversation as one step of undo, and nobody's work is
## written over.

var _folder: String
var _path: String
var _cues: SeCueEditor
var _undo: SeAudioUndo


func before_test() -> void:
	_folder = SeAudioTestFiles.fresh()
	_path = _folder.path_join("talk.dlg")
	SeAudioTestFiles.write(_path, SeAudioTestFiles.CONVERSATION)
	_cues = SeCueEditor.new()
	_undo = SeAudioUndo.new()


func after_test() -> void:
	_undo.dispose()
	SeAudioTestFiles.remove(_folder)


func test_the_places_are_the_lines_of_each_section() -> void:
	var labels: Array[String] = []
	for spot: SeCueEditor.Spot in _cues.spots(_path):
		labels.append("%s/%s" % [spot.section, spot.label])

	assert_array(labels).contains_exactly([
		"start/Fisher: Evening.", "start/Fisher: Sit down.", "start/Choice: Yes",
		"start/Choice: No", "yes/Fisher: Good.", "yes/Fisher: Again.",
		"yes/After the last line",
	])


func test_a_cue_goes_in_before_the_line_chosen_and_is_saved() -> void:
	var added: SeCueEditor.Added = _add("Fisher: Sit down.", &"sunset_sit")

	assert_object(added).is_not_null()
	assert_str(_text()).contains("fisher: Evening.\n@music sunset_sit 2.0\nfisher: Sit down.")
	assert_object(_cues.last_added).is_same(added)


func test_a_cue_before_a_choice_goes_before_all_of_it() -> void:
	_add("Choice: No", &"sunset_sit")

	assert_str(_text()).contains("fisher: Sit down.\n@music sunset_sit 2.0\n- Yes -> yes\n")


func test_a_cue_can_go_after_the_last_line() -> void:
	_add("After the last line", &"sunset_sit")

	assert_str(_text()).ends_with("fisher: Again.\n@music sunset_sit 2.0\n")


func test_a_line_that_can_be_skipped_is_marked() -> void:
	var added: SeCueEditor.Added = _add("Fisher: Again.", &"sunset_sit")

	assert_bool(added.guarded).is_true()


func test_undo_takes_the_cue_out_and_redo_puts_it_back() -> void:
	var before: String = _text()
	_add("Fisher: Evening.", &"sunset_sit")
	var after: String = _text()

	_undo.undo()
	assert_str(_text()).is_equal(before)
	assert_object(_cues.last_added).is_null()

	_undo.redo()
	assert_str(_text()).is_equal(after)
	assert_object(_cues.last_added).is_not_null()


func test_two_cues_come_out_in_turn() -> void:
	var before: String = _text()
	_add("Fisher: Evening.", &"sunset_sit")
	var once: String = _text()
	_add("Fisher: Good.", &"low_tide")

	_undo.undo()
	assert_str(_text()).is_equal(once)
	_undo.undo()
	assert_str(_text()).is_equal(before)


func test_taking_it_back_twice_is_harmless() -> void:
	var before: String = _text()
	var added: SeCueEditor.Added = _add("Fisher: Evening.", &"sunset_sit")

	assert_bool(_cues.take_back(added)).is_true()
	assert_bool(_cues.take_back(added)).is_true()
	_undo.undo()

	assert_str(_text()).is_equal(before)


func test_undo_leaves_a_file_someone_else_changed() -> void:
	var added: SeCueEditor.Added = _add("Fisher: Evening.", &"sunset_sit")
	var changed: String = _text() + "fisher: Written by hand.\n"
	SeAudioTestFiles.write(_path, changed)

	assert_bool(_cues.take_back(added)).is_false()

	assert_str(_text()).is_equal(changed)
	assert_str(_cues.last_error).contains("has changed")


func test_a_line_that_changed_since_it_was_chosen_is_not_guessed_at() -> void:
	var spot: SeCueEditor.Spot = _spot("Fisher: Sit down.")
	var changed: String = SeAudioTestFiles.CONVERSATION.replace("Sit down.", "Stay a while.")
	SeAudioTestFiles.write(_path, changed)

	var added: SeCueEditor.Added = _cues.add(_path, spot, &"sound",
			PackedStringArray(["gull"]), _undo)

	assert_object(added).is_null()
	assert_str(_cues.last_error).contains("Choose it again")
	assert_str(_text()).is_equal(changed)


func test_the_file_keeps_everything_else_as_it_was_written() -> void:
	var odd: String = "# mine\r\n~ start\r\nfisher: Evening.   \r\n\r\n\r\n# the end"
	SeAudioTestFiles.write(_path, odd)

	_add("Fisher: Evening.", &"sunset_sit")

	assert_str(_text()).is_equal(odd.replace("fisher: Evening.",
			"@music sunset_sit 2.0\r\nfisher: Evening."))


func _spot(label: String) -> SeCueEditor.Spot:
	for spot: SeCueEditor.Spot in _cues.spots(_path):
		if spot.label.strip_edges() == label:
			return spot
	fail("No place says '%s'." % label)
	return null


func test_a_cue_goes_into_the_open_conversation_and_leaves_the_file_alone() -> void:
	var held: SeDlgDocument = _held_open()
	var before: String = _text()

	var added: SeCueEditor.Added = _add("Fisher: Sit down.", &"sunset_sit")

	assert_object(added).is_not_null()
	assert_bool(held.is_dirty()).is_true()
	assert_str(_in(held)).contains("@music sunset_sit 2.0")
	assert_str(_text()).is_equal(before)
	assert_str(held.undo_label()).is_equal("Add cue")


func test_the_editor_s_ctrl_z_and_redo_work_on_the_open_conversation_too() -> void:
	var held: SeDlgDocument = _held_open()
	_add("Fisher: Sit down.", &"sunset_sit")

	assert_bool(_undo.undo()).is_true()
	assert_str(_in(held)).not_contains("@music")
	assert_bool(_undo.redo()).is_true()
	assert_str(_in(held)).contains("@music sunset_sit 2.0")


func test_redo_does_not_bring_back_something_else() -> void:
	var held: SeDlgDocument = _held_open()
	var added: SeCueEditor.Added = _add("Fisher: Sit down.", &"sunset_sit")
	_cues.take_back(added)
	# Another change in the Script panel, then undone there.
	held.take(ScriptEdits.add_cue(held.model, &"yes", null, &"sound", PackedStringArray(["bells"])))
	held.undo()

	assert_bool(_cues.put_back(added)).is_false()

	assert_str(_in(held)).not_contains("@sound").not_contains("@music")


func test_taking_it_back_undoes_it_in_the_open_conversation() -> void:
	var held: SeDlgDocument = _held_open()
	var added: SeCueEditor.Added = _add("Fisher: Sit down.", &"sunset_sit")

	assert_bool(_cues.take_back(added)).is_true()

	assert_bool(held.is_dirty()).is_false()
	assert_str(_in(held)).not_contains("@music")


func test_it_does_not_undo_over_a_later_change_in_the_script_panel() -> void:
	var held: SeDlgDocument = _held_open()
	var added: SeCueEditor.Added = _add("Fisher: Sit down.", &"sunset_sit")
	held.take(ScriptEdits.add_cue(held.model, &"yes", null, &"sound", PackedStringArray(["bells"])))

	assert_bool(_cues.take_back(added)).is_false()

	assert_str(_cues.last_error).contains("Undo it in the Script panel")
	assert_str(_in(held)).contains("@music sunset_sit 2.0")


func test_an_undo_made_in_the_script_panel_is_noticed() -> void:
	var held: SeDlgDocument = _held_open()
	var added: SeCueEditor.Added = _add("Fisher: Sit down.", &"sunset_sit")

	held.undo()
	_cues.sync_shared()

	assert_bool(added.applied).is_false()
	assert_object(_cues.last_added).is_null()
	held.redo()
	_cues.sync_shared()
	assert_bool(added.applied).is_true()
	assert_object(_cues.last_added).is_same(added)


func test_once_saved_and_closed_the_cue_is_taken_out_of_the_file() -> void:
	var held: SeDlgDocument = _held_open()
	var before: String = _text()
	var added: SeCueEditor.Added = _add("Fisher: Sit down.", &"sunset_sit")
	assert_int(held.save()).is_equal(OK)
	_cues.shared = func(_wanted: String) -> SeDlgDocument: return null

	assert_bool(_cues.take_back(added)).is_true()

	assert_str(_text()).is_equal(before)


func test_words_still_being_typed_that_cannot_be_written_stop_it() -> void:
	var held: SeDlgDocument = _held_open()
	held.typing = func() -> bool: return true

	var added: SeCueEditor.Added = _add("Fisher: Sit down.", &"sunset_sit")

	assert_object(added).is_null()
	assert_str(_cues.last_error).contains("being typed in the Script panel")
	assert_str(_in(held)).not_contains("@music")


func test_two_cues_undone_in_the_script_panel_are_both_noticed_and_both_redone() -> void:
	var held: SeDlgDocument = _held_open()
	var first: SeCueEditor.Added = _add("Fisher: Sit down.", &"sunset_sit")
	var second: SeCueEditor.Added = _add("Fisher: Good.", &"low_tide")
	var both: String = _in(held)

	held.undo()
	held.undo()
	_cues.sync_shared()

	assert_bool(first.applied).is_false()
	assert_bool(second.applied).is_false()
	# Godot's history still has both: back through them, then both again.
	_undo.undo()
	_undo.undo()
	_undo.redo()
	_undo.redo()
	assert_str(_in(held)).is_equal(both)


func test_a_conversation_read_from_its_file_again_says_nothing_about_the_cue() -> void:
	var held: SeDlgDocument = _held_open()
	var added: SeCueEditor.Added = _add("Fisher: Sit down.", &"sunset_sit")
	assert_int(held.save()).is_equal(OK)
	assert_int(held.reload()).is_equal(OK)

	_cues.sync_shared()

	assert_bool(added.applied).is_true()


func test_undo_leaves_a_conversation_opened_again_with_unsaved_work() -> void:
	var held: SeDlgDocument = _held_open()
	var added: SeCueEditor.Added = _add("Fisher: Sit down.", &"sunset_sit")
	assert_int(held.save()).is_equal(OK)
	var saved: String = _text()
	# Closed, and opened again: another document, with a change of its own.
	_change(_held_open())

	assert_bool(_cues.take_back(added)).is_false()

	assert_str(_text()).is_equal(saved)
	assert_str(_cues.last_error).contains("unsaved work in the Script panel")


func test_undo_leaves_the_file_of_a_conversation_opened_since_and_changed() -> void:
	var added: SeCueEditor.Added = _add("Fisher: Sit down.", &"sunset_sit")
	var saved: String = _text()
	_change(_held_open())

	assert_bool(_cues.take_back(added)).is_false()

	assert_str(_text()).is_equal(saved)
	assert_str(_cues.last_error).contains("unsaved work in the Script panel")


# A change made in the Script panel itself.
func _change(held: SeDlgDocument) -> void:
	held.take(ScriptEdits.add_cue(held.model, &"yes", null, &"sound", PackedStringArray(["bells"])))


# The Script panel has the conversation open.
func _held_open() -> SeDlgDocument:
	var held: SeDlgDocument = SeDlgDocument.open(_path)
	_cues.shared = func(wanted: String) -> SeDlgDocument:
		return held if wanted == _path else null
	return held


func _in(held: SeDlgDocument) -> String:
	return held.model.to_bytes().get_string_from_utf8()


func _add(label: String, track: StringName) -> SeCueEditor.Added:
	return _cues.add(_path, _spot(label), WorkspaceAudioCues.MUSIC,
			WorkspaceAudioCues.music_args(track, WorkspaceAudioCues.music_ways()[0]), _undo)


func _text() -> String:
	return FileAccess.get_file_as_bytes(_path).get_string_from_utf8()
