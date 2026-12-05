extends GameTestSuite
## Starting the game at a moment: one load, save first, and a running game
## changes moment where it is.

const WORKSHOP: String = "res://scenes/workshop/workshop.tscn"

var _editor: SeFakeEditor
var _services: SeServices
var _launch: String
var _sent: Array[Array] = []
var _said: Array[String] = []


## A document with something not yet saved.
class Draft extends SeDocument:
	var saved: bool = false
	var fails: bool = false

	func is_dirty() -> bool:
		return not saved

	func save() -> Error:
		if fails:
			return ERR_CANT_CREATE
		saved = true
		changed.emit()
		return OK


func before_test() -> void:
	_editor = SeFakeEditor.new()
	_services = SeServices.new(_editor)
	_launch = "user://se_launch%s_%d.cfg" % [OS.get_environment("TEST_SHARD"), OS.get_process_id()]
	_services.player.launch_path = _launch
	_services.player.pictures_dir = "user://se_pictures%d" % OS.get_process_id()
	_sent = []
	_said = []
	_services.status_message.connect(func(text: String, _bad: bool) -> void: _said.append(text))
	_services.link.send = func(message: String, data: Array) -> bool:
		_sent.append([message, data])
		return true


func after_test() -> void:
	_services.shutdown()
	if FileAccess.file_exists(_launch):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_launch))
	await get_tree().process_frame


func test_play_leaves_the_note_and_plays_the_moments_own_scene() -> void:
	assert_bool(_services.player.play(&"workshop")).is_true()

	assert_array(_editor.played).contains_exactly([WORKSHOP])
	var request: LaunchRequest = LaunchRequest.take(_launch, true,
			Time.get_unix_time_from_system())
	assert_str(String(request.moment)).is_equal("workshop")
	assert_str(String(_services.workspace.moment)).is_equal("workshop")
	assert_str(String(_services.link.moment)).is_equal("workshop")


func test_play_can_ask_for_a_section_or_a_quest_stage() -> void:
	_services.player.play(&"workshop", "workshop.again", &"errand", &"fetch")

	var request: LaunchRequest = LaunchRequest.take(_launch, true,
			Time.get_unix_time_from_system())
	assert_str(request.run).is_equal("workshop.again")
	assert_str(String(request.quest)).is_equal("errand")
	assert_str(String(request.stage)).is_equal("fetch")


func test_a_running_game_changes_moment_where_it_is() -> void:
	_services.link.session_started()

	_services.player.play(&"workshop")

	assert_array(_editor.played).is_empty()
	assert_str(str(_sent[0][0])).is_equal(LinkMessages.START)
	assert_bool(FileAccess.file_exists(_launch)).is_false()


func test_asked_for_a_fresh_game_a_running_one_is_stopped_first() -> void:
	_services.link.session_started()
	_editor.playing = true

	_services.player.play(&"workshop", "", &"errand", &"fetch", true)

	assert_array(_sent).is_empty()
	assert_int(_editor.stops).is_equal(1)
	assert_array(_editor.played).contains_exactly([WORKSHOP])
	assert_bool(FileAccess.file_exists(_launch)).is_true()


func test_a_game_frozen_on_an_error_is_stopped_and_started_afresh() -> void:
	_services.link.session_started()
	_services.link.session_broken(true)
	_editor.playing = true

	_services.player.play(&"workshop")

	assert_array(_sent).is_empty()
	assert_int(_editor.stops).is_equal(1)
	assert_array(_editor.played).contains_exactly([WORKSHOP])


func test_a_moment_that_isnt_there_says_so() -> void:
	assert_bool(_services.player.play(&"no_such_moment")).is_false()

	assert_array(_editor.played).is_empty()
	assert_array(_said).contains(["That moment isn't there any more."])


func test_unsaved_work_is_asked_about_before_playing() -> void:
	var asked: Array[PackedStringArray] = []
	_services.save_first.asked.connect(func(names: PackedStringArray, _doing: String) -> void:
			asked.append(names))
	_editor.unsaved_paths = PackedStringArray([WORKSHOP])
	var notes: Draft = Draft.new("res://data/notes.txt", "Notes")
	_services.documents.add(notes)

	_services.player.play(&"workshop")

	assert_array(_editor.played).is_empty()
	assert_array(Array(asked[0])).contains_exactly(["Notes", "Workshop (the scene)"])
	assert_bool(_services.save_first.is_asking()).is_true()

	_services.save_first.save_all_and_continue()

	assert_int(_editor.scene_saves).is_equal(1)
	assert_bool(notes.saved).is_true()
	assert_array(_editor.played).contains_exactly([WORKSHOP])


func test_cancel_saves_and_starts_nothing() -> void:
	_editor.unsaved_paths = PackedStringArray([WORKSHOP])
	_services.player.play(&"workshop")

	_services.save_first.cancel()

	assert_int(_editor.scene_saves).is_equal(0)
	assert_array(_editor.played).is_empty()
	assert_bool(_services.save_first.is_asking()).is_false()


func test_a_failed_save_stops_the_play() -> void:
	var notes: Draft = Draft.new("res://data/notes.txt", "Notes")
	notes.fails = true
	_services.documents.add(notes)
	_services.player.play(&"workshop")

	_services.save_first.save_all_and_continue()

	assert_array(_editor.played).is_empty()
	assert_array(_said).contains(["Not saved: Notes."])


func test_a_scene_left_unsaved_stops_the_play() -> void:
	_editor.unsaved_paths = PackedStringArray([WORKSHOP])
	_editor.unsaveable_paths = PackedStringArray([WORKSHOP])
	_services.player.play(&"workshop")

	_services.save_first.save_all_and_continue()

	assert_array(_editor.played).is_empty()
	assert_array(_said).contains(["Not saved: Workshop (the scene)."])


# A new scene has no name to be saved under, so it is still unsaved afterwards.
func test_a_new_scene_with_no_name_says_what_to_do() -> void:
	_editor.unsaved_paths = PackedStringArray([""])
	_editor.unsaveable_paths = PackedStringArray([""])
	_services.player.play(&"workshop")

	_services.save_first.save_all_and_continue()

	assert_array(_editor.played).is_empty()
	assert_array(_said).contains(
			["A new scene has no file name yet. Save or close it, then try again."])


func test_two_pictures_at_once_get_two_names() -> void:
	_services.link.session_started()

	var first: String = _services.player.picture()
	var second: String = _services.player.picture()

	assert_str(second).is_not_equal(first)


func test_replay_and_restart_need_a_running_game() -> void:
	assert_bool(_services.player.replay()).is_false()
	assert_bool(_services.player.restart()).is_false()

	_services.link.session_started()
	assert_bool(_services.player.replay()).is_true()
	assert_bool(_services.player.restart()).is_true()


func test_a_picture_goes_in_the_pictures_folder_named_for_the_moment() -> void:
	assert_str(_services.player.picture()).is_empty()

	_services.link.session_started()
	_services.link.receive(LinkMessages.STARTED, [LinkMessages.started(&"workshop")])
	var path: String = _services.player.picture()

	assert_str(path).starts_with(_services.player.pictures_dir)
	assert_str(path).ends_with(" workshop.png")
	assert_str(path.get_file()).not_contains(":")


func test_stop_closes_the_game() -> void:
	_editor.playing = true

	_services.player.stop()

	assert_int(_editor.stops).is_equal(1)
