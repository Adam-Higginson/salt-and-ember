extends GameTestSuite
## A conversation as one of the workspace's documents: unsaved and saved like a
## scene, with its own undo, and never writing over a change made outside.

const ORIGINAL: String = "# A test conversation\n~ start\ntwin: Hello there.\n\n~ other\n" \
		+ "lantern: And you.\n"

var _path: String
var _documents: SeDocuments
var _document: SeDlgDocument


func before_test() -> void:
	_path = "user://se_talk%s_%d.dlg" % [OS.get_environment("TEST_SHARD"), OS.get_process_id()]
	_write(ORIGINAL)
	_documents = SeDocuments.new()
	_document = SeDlgDocument.open(_path)
	_documents.add(_document)


func after_test() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_path))


func test_opening_reads_it_without_anything_unsaved() -> void:
	assert_bool(_document.is_dirty()).is_false()
	assert_str(_documents.unsaved_status("")).is_empty()
	assert_str(_document.model.text()).is_equal(ORIGINAL)


func test_a_file_that_is_not_there_opens_as_nothing() -> void:
	assert_object(SeDlgDocument.open(_path + ".missing")).is_null()


func test_an_edit_is_unsaved_work_godot_is_told_about() -> void:
	_change_words("Good morning.")

	assert_bool(_document.is_dirty()).is_true()
	assert_str(_documents.unsaved_status("")).contains(_document.title)


func test_saving_changes_only_the_line_that_was_edited() -> void:
	_change_words("Good morning.")

	assert_int(_document.save()).is_equal(OK)

	assert_str(_read()).is_equal(ORIGINAL.replace("Hello there.", "Good morning."))
	assert_bool(_document.is_dirty()).is_false()


func test_saving_keeps_a_bom_and_windows_endings() -> void:
	var bytes: PackedByteArray = PackedByteArray([0xEF, 0xBB, 0xBF])
	bytes.append_array("~ start\r\ntwin: Hi.\r\n".to_utf8_buffer())
	_write_bytes(bytes)
	_document.reload()
	_change_words("Yes.")

	assert_int(_document.save()).is_equal(OK)

	var expected: PackedByteArray = PackedByteArray([0xEF, 0xBB, 0xBF])
	expected.append_array("~ start\r\ntwin: Yes.\r\n".to_utf8_buffer())
	assert_array(FileAccess.get_file_as_bytes(_path)).is_equal(expected)


func test_save_all_saves_it_like_a_scene() -> void:
	_change_words("Good morning.")

	assert_array(Array(_documents.save_all())).is_empty()

	assert_str(_read()).contains("Good morning.")
	assert_str(_documents.unsaved_status("")).is_empty()


func test_undo_and_redo_go_back_and_forth() -> void:
	_change_words("Good morning.")

	assert_str(_document.undo_label()).is_equal("Change words")
	_document.undo()
	assert_str(_document.model.text()).is_equal(ORIGINAL)
	assert_bool(_document.is_dirty()).is_false()
	assert_bool(_document.can_undo()).is_false()
	assert_str(_document.redo_label()).is_equal("Change words")
	_document.redo()
	assert_str(_document.model.text()).contains("Good morning.")
	assert_bool(_document.is_dirty()).is_true()


func test_a_new_edit_forgets_what_could_be_redone() -> void:
	_change_words("Good morning.")
	_document.undo()

	_change_words("Good night.")

	assert_bool(_document.can_redo()).is_false()


func test_undoing_with_nothing_to_undo_does_nothing() -> void:
	assert_int(_document.undo()).is_equal(-1)
	assert_int(_document.redo()).is_equal(-1)


func test_a_choice_with_two_new_branches_undoes_as_one() -> void:
	var start: Array[ScriptView.Card] = ScriptView.cards(_document.model, &"start")
	_document.take(ScriptEdits.add_choice(_document.model, &"start", start[0],
			PackedStringArray(["Yes.", "No."])))
	var choice: ScriptView.Card = ScriptView.cards(_document.model, &"start")[1]
	_document.take(ScriptEdits.branch_to_new_section(_document.model, choice.reply_ids[0],
			"Say yes", &"twin"))

	_document.undo()

	assert_object(_document.model.section_named(&"say_yes")).is_null()
	assert_str(_document.model.line_by_id(choice.reply_ids[0]).target).is_equal("END")
	_document.undo()
	assert_str(_document.model.text()).is_equal(ORIGINAL)


func test_a_refused_edit_says_why_and_changes_nothing() -> void:
	var line: ScriptView.Card = ScriptView.cards(_document.model, &"start")[0]

	var made: bool = _document.take(ScriptEdits.words(_document.model, line.id, "Hm [tag]"))

	assert_bool(made).is_false()
	assert_str(_document.last_error).contains("tag")
	assert_str(_document.model.text()).is_equal(ORIGINAL)
	assert_bool(_document.can_undo()).is_false()


func test_a_clean_conversation_changed_outside_is_read_again() -> void:
	_change_words("Good morning.")
	_document.save()
	_write(ORIGINAL.replace("And you.", "And you too."))

	_documents.check_disk()

	assert_str(_document.model.text()).contains("And you too.")
	assert_bool(_document.is_dirty()).is_false()
	assert_bool(_document.conflicted).is_false()
	# The edit before was made to a text that's gone.
	assert_bool(_document.can_undo()).is_false()


func test_a_change_outside_with_unsaved_edits_is_not_written_over() -> void:
	_change_words("Mine.")
	_write(ORIGINAL.replace("And you.", "Theirs."))

	_documents.check_disk()

	assert_bool(_document.conflicted).is_true()
	assert_str(_document.model.text()).contains("Mine.")
	assert_int(_document.save()).is_equal(ERR_FILE_ALREADY_IN_USE)
	assert_str(_read()).contains("Theirs.")
	assert_array(Array(_documents.save_all())).contains_exactly([_document.title])
	assert_str(_read()).contains("Theirs.")


func test_saving_straight_away_after_a_change_outside_is_refused_too() -> void:
	_change_words("Mine.")
	_write(ORIGINAL.replace("And you.", "Theirs."))

	assert_int(_document.save()).is_equal(ERR_FILE_ALREADY_IN_USE)

	assert_bool(_document.conflicted).is_true()
	assert_str(_read()).contains("Theirs.")


func test_keep_mine_writes_over_it() -> void:
	_change_words("Mine.")
	_write(ORIGINAL.replace("And you.", "Theirs."))
	_documents.check_disk()

	_document.keep_mine()
	assert_int(_document.save()).is_equal(OK)

	assert_str(_read()).contains("Mine.")
	assert_str(_read()).not_contains("Theirs.")


func test_take_theirs_reads_the_file_and_one_undo_brings_mine_back() -> void:
	_change_words("Mine.")
	_write(ORIGINAL.replace("And you.", "Theirs."))
	_documents.check_disk()

	assert_int(_document.take_theirs()).is_equal(OK)

	assert_str(_document.model.text()).contains("Theirs.")
	assert_bool(_document.conflicted).is_false()
	assert_bool(_document.is_dirty()).is_false()
	assert_str(_document.undo_label()).is_equal("Take theirs")
	_document.undo()
	assert_str(_document.model.text()).contains("Mine.")
	assert_bool(_document.is_dirty()).is_true()
	# Still a change made outside: choose again before anything is written.
	assert_bool(_document.conflicted).is_true()
	assert_int(_document.save()).is_equal(ERR_FILE_ALREADY_IN_USE)
	assert_str(_read()).contains("Theirs.")


func test_words_still_being_typed_count_as_unsaved_and_are_saved() -> void:
	var typed: Array[String] = ["Typed but not entered."]
	_document.typing = func() -> bool: return not typed[0].is_empty()
	_document.commit_typing = func() -> void:
		if not typed[0].is_empty():
			var card: ScriptView.Card = ScriptView.cards(_document.model, &"start")[0]
			_document.take(ScriptEdits.words(_document.model, card.id, typed[0]))
			typed[0] = ""

	assert_bool(_document.is_dirty()).is_true()
	assert_array(Array(_documents.save_all())).is_empty()

	assert_str(_read()).contains("Typed but not entered.")


func test_words_that_cannot_be_written_stop_the_save() -> void:
	_document.typing = func() -> bool: return true

	assert_int(_document.save()).is_equal(ERR_INVALID_DATA)

	assert_str(_read()).is_equal(ORIGINAL)


func test_saving_an_unchanged_conversation_leaves_the_file_alone() -> void:
	var before: int = FileAccess.get_modified_time(_path)

	assert_int(_document.save()).is_equal(OK)

	assert_int(FileAccess.get_modified_time(_path)).is_equal(before)
	assert_str(_read()).is_equal(ORIGINAL)


func test_a_deleted_file_with_unsaved_edits_can_be_written_back() -> void:
	_change_words("Mine.")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_path))
	_documents.check_disk()
	assert_bool(_document.conflicted).is_true()
	assert_bool(_document.exists()).is_false()

	_document.keep_mine()
	assert_int(_document.save()).is_equal(OK)

	assert_str(_read()).contains("Mine.")


func _change_words(words: String) -> void:
	var card: ScriptView.Card = ScriptView.cards(_document.model, &"start")[0]
	assert_bool(_document.take(ScriptEdits.words(_document.model, card.id, words))).is_true()


func _write(text: String) -> void:
	_write_bytes(text.to_utf8_buffer())


func _write_bytes(bytes: PackedByteArray) -> void:
	var file: FileAccess = FileAccess.open(_path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()


func _read() -> String:
	return FileAccess.get_file_as_string(_path)
