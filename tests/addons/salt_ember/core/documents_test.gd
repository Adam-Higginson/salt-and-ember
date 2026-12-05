extends GameTestSuite
## Unsaved work in the workspace's panels counts like an unsaved scene, and a
## change made outside is never overwritten without that being chosen.


## A document holding a piece of text.
class Notes extends SeDocument:
	var text: String = ""
	var _saved: String = ""

	func is_dirty() -> bool:
		return text != _saved

	func edit(new_text: String) -> void:
		text = new_text
		changed.emit()

	func _text_to_save() -> String:
		return text

	func _take_text(read: String) -> void:
		text = read
		_saved = read

	func _mark_saved() -> void:
		_saved = text


var _path: String
var _documents: SeDocuments
var _notes: Notes


func before_test() -> void:
	_path = "user://se_notes%s_%d.txt" % [OS.get_environment("TEST_SHARD"), OS.get_process_id()]
	_write("first")
	_documents = SeDocuments.new()
	_notes = Notes.new(_path, "Notes")
	_notes.reload()
	_documents.add(_notes)


func after_test() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_path))


func test_a_saved_document_asks_nothing_on_close() -> void:
	assert_str(_documents.unsaved_status("")).is_empty()


func test_godot_is_told_what_is_unsaved_when_it_closes() -> void:
	_notes.edit("second")

	assert_str(_documents.unsaved_status("")).contains("Notes")
	assert_array(Array(_documents.unsaved_titles())).contains_exactly(["Notes"])


func test_closing_a_scene_does_not_ask_about_documents() -> void:
	_notes.edit("second")

	assert_str(_documents.unsaved_status("res://scenes/boot.tscn")).is_empty()


func test_save_all_writes_the_unsaved_ones() -> void:
	_notes.edit("second")

	var failed: PackedStringArray = _documents.save_all()

	assert_array(Array(failed)).is_empty()
	assert_str(FileAccess.get_file_as_string(_path)).is_equal("second")
	assert_bool(_notes.is_dirty()).is_false()


func test_words_still_being_typed_go_in_before_saving_or_asking() -> void:
	_documents.gathering.connect(_notes.edit.bind("typed"))

	assert_str(_documents.unsaved_status("res://scenes/boot.tscn")).is_empty()
	assert_str(_notes.text).is_equal("first")
	assert_str(_documents.unsaved_status("")).contains("Notes")

	assert_array(Array(_documents.save_all())).is_empty()
	assert_str(FileAccess.get_file_as_string(_path)).is_equal("typed")


func test_playing_asks_about_words_still_being_typed() -> void:
	var services: SeServices = SeServices.new(SeFakeEditor.new())
	services.documents.add(_notes)
	services.documents.gathering.connect(_notes.edit.bind("typed"))

	assert_bool(services.save_first.run(func() -> void: pass)).is_false()


func test_a_clean_document_is_read_again_when_its_file_changes() -> void:
	_write("from outside")

	_documents.check_disk()

	assert_str(_notes.text).is_equal("from outside")
	assert_bool(_notes.conflicted).is_false()


func test_unsaved_edits_survive_an_outside_change_and_are_flagged() -> void:
	_notes.edit("mine")
	_write("from outside")

	_documents.check_disk()

	assert_str(_notes.text).is_equal("mine")
	assert_bool(_notes.conflicted).is_true()


func test_saving_never_overwrites_an_outside_change_unasked() -> void:
	_notes.edit("mine")
	_write("from outside")

	var failed: PackedStringArray = _documents.save_all()

	assert_array(Array(failed)).contains_exactly(["Notes"])
	assert_str(FileAccess.get_file_as_string(_path)).is_equal("from outside")


func test_keeping_mine_lets_the_next_save_overwrite() -> void:
	_notes.edit("mine")
	_write("from outside")
	_documents.check_disk()

	_notes.keep_mine()
	var failed: PackedStringArray = _documents.save_all()

	assert_array(Array(failed)).is_empty()
	assert_str(FileAccess.get_file_as_string(_path)).is_equal("mine")


func test_a_removed_document_no_longer_counts() -> void:
	_notes.edit("second")

	_documents.remove(_notes)

	assert_str(_documents.unsaved_status("")).is_empty()


func _write(text: String) -> void:
	var file: FileAccess = FileAccess.open(_path, FileAccess.WRITE)
	file.store_string(text)
	file.close()
