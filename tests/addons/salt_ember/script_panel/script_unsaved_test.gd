extends GameTestSuite
## Words still being typed in a Script card are unsaved work, wherever that is
## shown or asked about: as seriously as an unsaved scene.

const TEXT: String = """~ start
twin: First.
lantern: Second.
"""
const TYPED: String = "Typed, not yet taken."
const BASH: String = "C:/somewhere/Git/bin/bash.exe"

var _editor: SeFakeEditor
var _services: SeServices
var _folder: String
var _path: String
var _view: SeDockView
var _panel: SeScriptPanel
var _field: SeWordsField
var _commands: Array[StudioCommand] = []
var _windows: Array[StudioCommand] = []
# What the conversation's file held as each program was started.
var _read_by: Array[String] = []


func before_test() -> void:
	_editor = SeFakeEditor.new()
	_services = SeServices.new(_editor)
	_folder = ProjectSettings.globalize_path("user://script_unsaved%s_%d"
			% [OS.get_environment("TEST_SHARD"), OS.get_process_id()])
	DirAccess.make_dir_recursive_absolute(_folder)
	make_studio_copy(_folder)
	# The name of a real conversation, so there's a moment to play it in.
	_path = _folder.path_join("workshop.dlg")
	_write(TEXT)
	_commands = []
	_windows = []
	_read_by = []
	_services.player.launch_path = _folder.path_join("launch.cfg")
	_services.studio.runner = func(_kind: StringName, command: StudioCommand,
			_finish_first: bool, _done: Callable) -> void:
		_commands.append(command)
		_read_by.append(_read())
	_services.studio.opener = func(command: StudioCommand) -> bool:
		_windows.append(command)
		_read_by.append(_read())
		return true
	_services.studio.later = func(_seconds: float, _then: Callable) -> void: pass
	_services.studio.set_up(_folder, BASH)
	_view = auto_free(SeDockView.new(_services))
	add_child(_view)
	_panel = auto_free(SeScriptPanel.new(_services))
	add_child(_panel)
	_panel.build()
	assert_bool(_panel.open_file(_path)).is_true()
	_panel.refresh_now()
	_field = _panel.card_view().field_for(_panel.model().sections()[0].statements[0].id)
	await get_tree().process_frame


func after_test() -> void:
	_services.shutdown()
	for folder: String in [_folder.path_join(".git/studio"), _folder.path_join(".git"), _folder]:
		for file: String in DirAccess.get_files_at(folder):
			DirAccess.remove_absolute(folder.path_join(file))
		DirAccess.remove_absolute(folder)
	await get_tree().process_frame


func test_the_footer_and_the_dot_count_words_as_they_are_typed() -> void:
	assert_str(_footer()).contains("All saved")

	_field.type(TYPED)
	await get_tree().process_frame
	await get_tree().process_frame

	assert_str(_footer()).contains("1 unsaved: Workshop")
	assert_bool(_view.report()["unsaved_dot"]).is_true()
	# Saying so doesn't take the words or close the box under them.
	assert_bool(_field.is_editing()).is_true()
	assert_str(_field.current_text()).is_equal(TYPED)
	assert_str(_read()).is_equal(TEXT)


func test_typing_put_back_or_dropped_counts_as_saved_again() -> void:
	_field.type(TYPED)
	assert_str(_footer()).contains("1 unsaved")
	_field.type("First.")
	assert_str(_footer()).contains("All saved")

	_field.type(TYPED)
	assert_str(_footer()).contains("1 unsaved")
	_field.cancel()

	assert_str(_footer()).contains("All saved")
	assert_bool(_view.report()["unsaved_dot"]).is_false()


func test_words_taken_stay_unsaved_until_saved() -> void:
	_field.type(TYPED)
	_field.commit()
	assert_str(_footer()).contains("1 unsaved: Workshop")

	_panel.save()

	assert_str(_footer()).contains("All saved")


func test_saving_words_still_in_their_box_leaves_everything_saved() -> void:
	_field.type(TYPED)

	assert_array(Array(_services.documents.save_all())).is_empty()

	assert_str(_read()).contains(TYPED)
	assert_str(_footer()).contains("All saved")


func test_a_checkpoint_asks_about_words_still_being_typed() -> void:
	_field.type(TYPED)
	var asked: Array[PackedStringArray] = []
	_services.save_first.asked.connect(func(names: PackedStringArray, _doing: String) -> void:
			asked.append(names))

	assert_bool(_services.studio.checkpoint("A name")).is_true()

	assert_array(_commands).is_empty()
	assert_array(Array(asked[0])).contains_exactly(["Workshop"])
	_services.save_first.save_all_and_continue()
	assert_int(_commands.size()).is_equal(1)
	assert_array(_commands[0].arguments).contains(["checkpoint", "--from-editor"])
	# Written before the checkpoint was started, so it is in it.
	assert_str(_read_by[0]).contains(TYPED)


func test_getting_updates_asks_about_words_still_being_typed() -> void:
	_field.type(TYPED)

	assert_bool(_services.studio.update(42, "godot.exe")).is_true()

	assert_array(_windows).is_empty()
	assert_bool(_services.save_first.is_asking()).is_true()
	_services.save_first.save_all_and_continue()
	assert_int(_windows.size()).is_equal(1)
	assert_str(_read_by[0]).contains(TYPED)


func test_play_asks_about_words_still_being_typed() -> void:
	_field.type(TYPED)
	var moment: SeCatalogStory.Moment = SeCatalogStory.of(_services.catalog) \
			.moments().filter(func(each: SeCatalogStory.Moment) -> bool:
				return not _services.player.scene_of(each.id).is_empty())[0]

	# What the Play area's button does.
	assert_bool(_services.player.play(moment.id)).is_true()

	assert_array(_editor.played).is_empty()
	assert_bool(_services.save_first.is_asking()).is_true()
	_services.save_first.save_all_and_continue()
	assert_int(_editor.played.size()).is_equal(1)
	assert_str(_read()).contains(TYPED)


func test_words_that_cannot_be_written_hold_a_checkpoint_back() -> void:
	_field.type("Wait [here]")
	_services.studio.checkpoint("A name")

	_services.save_first.save_all_and_continue()

	assert_array(_commands).is_empty()
	assert_str(_read()).is_equal(TEXT)
	assert_str(_footer()).contains("1 unsaved: Workshop")


func test_a_change_made_outside_does_not_pass_by_words_being_typed() -> void:
	_field.type(TYPED)
	var theirs: String = TEXT.replace("Second.", "Theirs.")
	_write(theirs)

	_services.documents.check_disk()
	_panel.refresh_now()

	var banner: Dictionary = _panel.se_report()["banner"]
	var actions: PackedStringArray = banner["actions"]
	assert_array(Array(actions)).contains_exactly(["Compare", "Take theirs", "Keep mine"])
	assert_str(_field.current_text()).is_equal(TYPED)
	assert_array(Array(_services.documents.save_all())).contains_exactly(["Workshop"])
	assert_str(_read()).is_equal(theirs)
	assert_str(_footer()).contains("1 unsaved: Workshop")


func test_closing_godot_asks_about_words_still_being_typed() -> void:
	_field.type(TYPED)

	assert_str(_services.documents.unsaved_status("")).contains("Workshop")


func _footer() -> String:
	var status: Dictionary = _view.report()["status"]
	return str(status["text"])


func _write(text: String) -> void:
	var file: FileAccess = FileAccess.open(_path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _read() -> String:
	return FileAccess.get_file_as_string(_path)
