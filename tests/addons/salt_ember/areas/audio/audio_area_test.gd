extends GameTestSuite
## The Audio area on the dock, with a stand-in editor and throwaway files.

const WORKSHOP: String = "res://scenes/workshop/workshop.tscn"


## Records what the area asks of Godot.
class FakeHooks extends SeAudioHooks:
	var history: SeAudioUndo = SeAudioUndo.new()
	var added: Array[String] = []
	var edited: Array[String] = []
	var shown: Array[String] = []
	var timelines: Array[String] = []

	func undo_history() -> SeAudioUndo:
		return history

	func edit_resource(path: String) -> void:
		edited.append(path)

	func show_in_files(path: String) -> void:
		shown.append(path)

	func file_added(path: String) -> void:
		added.append(path)

	func show_timeline(_player: AnimationPlayer, animation: StringName) -> void:
		timelines.append(String(animation))


## A story with one throwaway conversation and a moment that runs it.
class FakeStory extends SeCatalogStory:
	var path: String

	func conversations() -> Array[SeCatalogStory.Talk]:
		var talk: SeCatalogStory.Talk = SeCatalogStory.Talk.new()
		talk.id = &"talk"
		talk.title = "Talk"
		talk.path = path
		return [talk]

	func moments() -> Array[SeCatalogStory.Moment]:
		var moment: SeCatalogStory.Moment = SeCatalogStory.Moment.new()
		moment.id = &"hear_it"
		moment.title = "Hear it"
		moment.scene = WORKSHOP
		moment.run = "talk"
		return [moment]


var _folder: String
var _launch: String
var _path: String
var _editor: SeFakeEditor
var _services: SeServices
var _hooks: FakeHooks
var _view: SeDockView
var _area: SeAudioPanel


func before_test() -> void:
	_folder = SeAudioTestFiles.fresh()
	_path = _folder.path_join("talk.dlg")
	SeAudioTestFiles.write(_path, SeAudioTestFiles.CONVERSATION)
	_editor = SeFakeEditor.new()
	_services = SeServices.new(_editor)
	_launch = _folder.path_join("launch.cfg")
	_services.player.launch_path = _launch
	for info: SeAreaRegistry.Info in SeAreaRegistry.discover():
		if info.id == SeDockView.HOME or info.id == &"audio" or info.id == &"play":
			_services.areas.append(info)
	var story: FakeStory = FakeStory.new()
	story.path = _path
	story.attach(_services.catalog)
	_services.catalog._domains[&"story"] = story
	var audio: SeCatalogAudio = SeCatalogAudio.of(_services.catalog)
	audio.music_folder = _folder.path_join("music")
	audio.sound_folder = _folder.path_join("sounds")
	audio.dialogue_folder = _folder
	audio.script_folders = PackedStringArray()
	audio.mention_folders = PackedStringArray()
	audio.scene_folders = PackedStringArray()
	SeAudioFiles.make_track(audio.music_folder, "Low tide", SeAudioTestFiles.RECORDING, true,
			0.0, false, [])
	SeAudioFiles.make_sound(audio.sound_folder, "Bells", SeAudioTestFiles.RECORDING, 0.0,
			1.0, [])
	_view = auto_free(SeDockView.new(_services))
	_view.size = Vector2(640, 1400)
	add_child(_view)
	_services.show_area(&"audio")
	_area = (_view.area(&"audio") as SeAudioArea).panel as SeAudioPanel
	_hooks = FakeHooks.new()
	_area.hooks = _hooks
	await _settle()


func after_test() -> void:
	_area.audition.stop()
	_hooks.history.dispose()
	_services.shutdown()
	await get_tree().process_frame
	SeAudioTestFiles.remove(_folder)


func test_the_panel_is_not_loaded_until_the_area_is_wanted() -> void:
	var services: SeServices = SeServices.new(SeFakeEditor.new())
	services.areas.assign(_services.areas)
	var view: SeDockView = auto_free(SeDockView.new(services))
	add_child(view)
	var area: SeAudioArea = view.area(&"audio") as SeAudioArea

	assert_object(area.panel).is_null()
	assert_bool(services.commands.find(SeAudioArea.STOP_HERE).is_enabled()).is_false()
	assert_bool(services.commands.run(SeAudioArea.NEW_TRACK)).is_true()
	assert_object(area.panel).is_not_null()
	assert_str(String(view.current_area())).is_equal("audio")
	services.shutdown()


func test_it_lists_the_music_and_the_sounds() -> void:
	assert_array(_titles("row")).contains(["Low tide", "Bells"])
	assert_array(_titles("section")).contains(["Music", "Sounds", "Sound files"])


func test_searching_narrows_the_lists_and_says_when_nothing_matches() -> void:
	_area.search("tide")
	await _settle()
	assert_array(_titles("row")).contains(["Low tide"]).not_contains(["Bells"])

	_area.search("zzzz")
	await _settle()
	var notice: Dictionary = _item("notice")
	assert_str(str(notice.get("text", ""))).contains("Nothing matches")
	assert_str(str(notice.get("action", ""))).is_equal("Clear the search")


func test_choosing_a_track_shows_what_it_is_and_where_it_is_used() -> void:
	_area.choose(SeAudioPanel.Kind.MUSIC, "low_tide")
	await _settle()

	var card: Dictionary = _item("card")
	assert_str(str(card["title"])).is_equal("Low tide")
	assert_str(str(card["meta"])).contains("Loops").contains("Not used anywhere yet")


func test_listening_plays_one_thing_and_stops() -> void:
	_area.choose(SeAudioPanel.Kind.MUSIC, "low_tide")
	assert_bool(_services.commands.run(SeAudioArea.LISTEN)).is_true()
	assert_bool(_area.audition.is_playing()).is_true()
	var first: String = _area.audition.key()

	_area.choose(SeAudioPanel.Kind.SOUND, "bells")
	_services.commands.run(SeAudioArea.LISTEN)
	assert_str(_area.audition.key()).is_not_equal(first)
	assert_int(_players(_area.audition)).is_equal(1)

	_services.commands.run(SeAudioArea.STOP_LISTENING)
	assert_bool(_area.audition.is_playing()).is_false()


func test_listening_stops_when_the_area_is_left_or_the_game_starts() -> void:
	_area.choose(SeAudioPanel.Kind.MUSIC, "low_tide")
	_services.commands.run(SeAudioArea.LISTEN)

	_services.show_area(&"home")
	assert_bool(_area.audition.is_playing()).is_false()

	_services.show_area(&"audio")
	_services.commands.run(SeAudioArea.LISTEN)
	_services.workspace.set_running(true)
	assert_bool(_area.audition.is_playing()).is_false()


func test_music_goes_before_the_chosen_line_with_the_chosen_fade() -> void:
	assert_bool(_services.commands.find(SeAudioArea.ADD_MUSIC).is_enabled()).is_false()
	_area.use_conversation(&"talk")
	await _settle()
	_area.choose(SeAudioPanel.Kind.MUSIC, "low_tide")
	_area.use_spot(_spot("Fisher: Sit down."))

	assert_bool(_services.commands.run(SeAudioArea.ADD_MUSIC)).is_true()
	await _settle()

	assert_str(_text()).contains("fisher: Evening.\n@music low_tide 2.0\nfisher: Sit down.")
	assert_array(_hooks.added).contains([_path])
	var banner: Dictionary = _item("banner")
	assert_str(str(banner["text"])).contains("Fade in Low tide over 2 s") \
			.ends_with("before “Fisher: Sit down.”")
	# The line stays chosen, so a second cue goes after the first.
	assert_str(_area.spot().label).is_equal("Fisher: Sit down.")
	assert_str(str(_item("card")["meta"])).contains("Used in").contains("Talk")


func test_undo_takes_the_cue_out_and_the_banner_says_so() -> void:
	var before: String = _text()
	_area.use_conversation(&"talk")
	_area.choose(SeAudioPanel.Kind.SOUND, "bells")
	await _settle()
	_services.commands.run(SeAudioArea.ADD_SOUND)
	assert_str(_text()).contains("@sound bells\n")

	assert_bool(_services.commands.run(SeAudioArea.UNDO)).is_true()
	await _settle()

	assert_str(_text()).is_equal(before)
	assert_str(str(_item("banner")["text"])).is_equal("Taken out again.")
	assert_bool(_services.commands.find(SeAudioArea.UNDO).is_enabled()).is_false()


func test_stopping_the_music_needs_nothing_from_the_library() -> void:
	_area.use_conversation(&"talk")
	await _settle()

	assert_bool(_services.commands.run(SeAudioArea.STOP_HERE)).is_true()

	assert_str(_text()).starts_with("~ start\n@music stop 2.0\n")


func test_a_new_track_is_made_from_a_file_and_chosen() -> void:
	_services.commands.run(SeAudioArea.NEW_TRACK)
	await _settle()
	var form: SeAudioForm = _area.form()
	assert_bool(form.visible).is_true()
	assert_bool(_area.create_from_form()).is_false()

	form.set_recording(SeAudioTestFiles.RECORDING)
	form.set_title("Night harbour")
	assert_bool(_area.create_from_form()).is_true()
	await _settle()

	var made: String = _folder.path_join("music/night_harbour.tres")
	assert_bool(FileAccess.file_exists(made)).is_true()
	assert_array(_hooks.added).contains([made])
	assert_str(_area.chosen_id()).is_equal("night_harbour")
	assert_bool(form.visible).is_false()
	assert_str(str(_item("card")["title"])).is_equal("Night harbour")


func test_a_sound_file_can_be_made_into_a_sound() -> void:
	_area.choose(SeAudioPanel.Kind.FILE, SeAudioTestFiles.RECORDING)

	assert_bool(_services.commands.run(SeAudioArea.SOUND_FROM_FILE)).is_true()

	assert_str(_area.form().recording).is_equal(SeAudioTestFiles.RECORDING)
	assert_str(_area.form().title()).is_equal("Island bells")
	assert_bool(_area.form().music).is_false()


func test_a_sound_goes_on_the_open_location_s_timeline() -> void:
	var root: Node3D = auto_free(SeAudioTestFiles.location())
	add_child(root)
	_editor.root = root
	_area.choose(SeAudioPanel.Kind.SOUND, "bells")
	await _settle()

	assert_bool(_services.commands.run(SeAudioArea.ADD_TO_TIMELINE)).is_true()

	var clip: Animation = (root.get_node("Clips") as AnimationPlayer).get_animation(&"arrive")
	assert_int(clip.find_track(^"BellsSound", Animation.TYPE_AUDIO)).is_greater_equal(0)
	assert_array(_hooks.timelines).contains_exactly(["arrive"])
	await _settle()
	assert_array(_banners()).contains(
			["Added “Bells” to Arrive, at the start. Ctrl+Z takes it out; save the location to keep it."])

	_hooks.history.undo()
	await _settle()

	assert_int(clip.get_track_count()).is_equal(0)
	assert_array(_banners()).contains(["Taken off the timeline again."])


func test_a_timeline_in_a_named_library_is_the_one_added_to() -> void:
	var root: Node3D = auto_free(SeAudioTestFiles.location())
	add_child(root)
	var swing: Animation = Animation.new()
	swing.length = 2.0
	var library: AnimationLibrary = AnimationLibrary.new()
	library.add_animation(&"swing", swing)
	(root.get_node("Clips") as AnimationPlayer).add_animation_library(&"extra", library)
	_editor.root = root
	_area.choose(SeAudioPanel.Kind.SOUND, "bells")
	await _settle()

	_press("Arrive ▾")
	assert_bool(_area.picker().choose("0/extra/swing")).is_true()
	assert_bool(_services.commands.run(SeAudioArea.ADD_TO_TIMELINE)).is_true()

	assert_int(swing.get_track_count()).is_equal(1)
	assert_array(_hooks.timelines).contains(["extra/swing"])


func test_closing_the_scene_of_a_chosen_timeline_is_not_held_against_the_next() -> void:
	var first: Node3D = SeAudioTestFiles.location()
	add_child(first)
	_editor.root = first
	_area.choose(SeAudioPanel.Kind.SOUND, "bells")
	await _settle()
	_press("Arrive ▾")
	assert_bool(_area.picker().choose("0/arrive")).is_true()
	# Its scene tab is closed, and another location is shown.
	first.free()
	var next: Node3D = auto_free(SeAudioTestFiles.location())
	add_child(next)
	_editor.root = next

	assert_bool(_services.commands.run(SeAudioArea.ADD_TO_TIMELINE)).is_true()

	var clip: Animation = (next.get_node("Clips") as AnimationPlayer).get_animation(&"arrive")
	assert_int(clip.get_track_count()).is_equal(1)


func test_music_goes_on_the_timeline_with_the_chosen_fade() -> void:
	var root: Node3D = auto_free(SeAudioTestFiles.location())
	add_child(root)
	_editor.root = root
	_area.choose(SeAudioPanel.Kind.MUSIC, "low_tide")
	await _settle()

	assert_bool(_services.commands.run(SeAudioArea.ADD_TO_TIMELINE)).is_true()

	var clip: Animation = (root.get_node("Clips") as AnimationPlayer).get_animation(&"arrive")
	var track: int = clip.find_track(^"TimelineAudio", Animation.TYPE_METHOD)
	assert_str(String(clip.method_track_get_name(track, 0))).is_equal("play_music")
	assert_array(clip.method_track_get_params(track, 0)).contains_exactly([&"low_tide", 2.0])
	assert_array(_hooks.timelines).contains_exactly(["arrive"])
	await _settle()
	assert_array(_banners()).contains(["Added to Arrive, at the start: Fade in Low tide over 2 s."
			+ " It happens in the game, so nothing sounds while you scrub."
			+ " Ctrl+Z takes it out; save the location to keep it."])
	# Used there before the location is saved.
	assert_str(str(_item("card").get("meta", ""))).contains("Here")

	_hooks.history.undo()
	await _settle()

	assert_int(clip.get_track_count()).is_equal(0)
	assert_array(_banners()).contains(["Taken off the timeline again."])
	assert_str(str(_item("card").get("meta", ""))).contains("Not used anywhere yet.")


func test_the_music_can_be_stopped_on_the_timeline_with_nothing_chosen() -> void:
	var root: Node3D = auto_free(SeAudioTestFiles.location())
	add_child(root)
	_editor.root = root
	_services.catalog.clear()
	await _settle()

	assert_bool(_services.commands.find(SeAudioArea.ADD_TO_TIMELINE).is_enabled()).is_false()
	assert_bool(_services.commands.run(SeAudioArea.STOP_ON_TIMELINE)).is_true()

	var clip: Animation = (root.get_node("Clips") as AnimationPlayer).get_animation(&"arrive")
	assert_str(String(clip.method_track_get_name(0, 0))).is_equal("stop_music")
	assert_array(clip.method_track_get_params(0, 0)).contains_exactly([2.0])


func test_a_third_party_sound_goes_on_the_timeline_by_its_name() -> void:
	# The recording need not be here: the key only names the sound.
	var clip_data: SoundClip = SoundClip.new()
	clip_data.title = "Waves"
	clip_data.recording = "res://assets/third_party/audio/ship/waves_shore.ogg"
	var audio: SeCatalogAudio = SeCatalogAudio.of(_services.catalog)
	assert_int(ResourceSaver.save(clip_data, audio.sound_folder.path_join("waves.tres"))) \
			.is_equal(OK)
	_services.catalog.clear()
	var root: Node3D = auto_free(SeAudioTestFiles.location())
	add_child(root)
	_editor.root = root
	_area.choose(SeAudioPanel.Kind.SOUND, "waves")
	await _settle()

	assert_bool(_services.commands.run(SeAudioArea.ADD_TO_TIMELINE)).is_true()

	var clip: Animation = (root.get_node("Clips") as AnimationPlayer).get_animation(&"arrive")
	assert_str(String(clip.method_track_get_name(0, 0))).is_equal("play_sound")
	assert_array(clip.method_track_get_params(0, 0)).contains_exactly([&"waves"])
	assert_array(root.find_children("*", "AudioStreamPlayer", true, false)).is_empty()


func test_now_playing_says_when_the_game_is_not_running() -> void:
	var said: Dictionary = _item("now_playing")

	assert_str(str(said["text"])).is_equal("The game isn't running.")
	assert_array(said["buttons"]).contains_exactly(["Play"])


func test_now_playing_shows_the_music_and_sounds_the_game_reports() -> void:
	_services.link.session_started()
	_services.link.now = {"music": {"title": "Low tide", "position": 7.0, "length": 120.0},
			"sounds": ["bells"]}
	_services.link.now_msec = Time.get_ticks_msec()
	_services.link.now_changed.emit()

	var said: Dictionary = _item("now_playing")
	assert_str(str(said["text"])).starts_with("Low tide · 0:0").contains("of 2:00")
	assert_str(str(said["sounds"])).is_equal("Sounds: Bells")
	assert_array(said["buttons"]).contains_exactly(["Stop", "Replay this part"])

	_services.link.now = {}
	_services.link.now_changed.emit()
	assert_str(str(_item("now_playing")["text"])).is_equal("No music is playing.")
	_services.link.session_stopped()
	assert_str(str(_item("now_playing")["text"])).is_equal("The game isn't running.")


func test_play_this_section_starts_the_game_where_the_cue_goes() -> void:
	_area.use_conversation(&"talk")
	await _settle()
	_area.use_spot(_spot("Fisher: Good."))

	assert_bool(_services.commands.run(SeAudioArea.PLAY_HERE)).is_true()

	assert_array(_editor.played).contains_exactly([WORKSHOP])
	assert_str(FileAccess.get_file_as_string(_launch)).contains("talk.yes")


func test_a_cue_goes_into_the_conversation_the_script_panel_has_open() -> void:
	var held: SeDlgDocument = SeDlgDocument.open(_path)
	_services.documents.add(held)
	var before: String = _text()
	_area.use_conversation(&"talk")
	await _settle()
	_area.choose(SeAudioPanel.Kind.MUSIC, "low_tide")
	_area.use_spot(_spot("Fisher: Sit down."))

	assert_bool(_services.commands.run(SeAudioArea.ADD_MUSIC)).is_true()
	await _settle()

	assert_str(_text()).is_equal(before)
	assert_bool(held.is_dirty()).is_true()
	assert_str(str(_item("banner")["text"])).contains("Not saved yet")

	assert_int(held.save()).is_equal(OK)
	await _settle()

	assert_str(str(_item("banner")["text"])).starts_with("Added:") \
			.not_contains("Not saved yet")
	assert_str(str(_item("card")["meta"])).contains("Used in")

	held.undo()
	await _settle()

	assert_array(_banners()).contains(["Taken out again."])
	_services.documents.remove(held)


func test_a_conversation_opened_after_the_cue_is_read_again_when_it_is_taken_out() -> void:
	_area.use_conversation(&"talk")
	_area.choose(SeAudioPanel.Kind.SOUND, "bells")
	await _settle()
	_services.commands.run(SeAudioArea.ADD_SOUND)
	var held: SeDlgDocument = SeDlgDocument.open(_path)
	_services.documents.add(held)

	assert_bool(_services.commands.run(SeAudioArea.UNDO)).is_true()
	await _settle()

	assert_str(held.model.text()).is_equal(_text()).not_contains("@sound")
	assert_bool(held.is_dirty()).is_false()
	_services.documents.remove(held)


func test_just_before_follows_the_line_selected_in_the_script_panel() -> void:
	var held: SeDlgDocument = SeDlgDocument.open(_path)
	_services.documents.add(held)

	_select_in_script(held, &"yes", 1)
	await _settle()

	assert_str(_area.spot().label).is_equal("Fisher: Again.")

	_select_in_script(held, &"start", 1)
	await _settle()

	assert_str(_area.spot().label).is_equal("Fisher: Sit down.")
	_services.documents.remove(held)


func test_a_line_chosen_here_stays_until_the_script_panel_s_selection_moves() -> void:
	var held: SeDlgDocument = SeDlgDocument.open(_path)
	_services.documents.add(held)
	_select_in_script(held, &"yes", 1)
	await _settle()

	_area.use_spot(_spot("Fisher: Good."))
	held.take(ScriptEdits.add_cue(held.model, &"yes", null, &"sound", PackedStringArray(["bells"])))
	await _settle()

	assert_str(_area.spot().label).is_equal("Fisher: Good.")

	_select_in_script(held, &"start", 0)
	await _settle()

	assert_str(_area.spot().label).is_equal("Fisher: Evening.")
	_services.documents.remove(held)


func test_a_line_selected_in_another_conversation_is_not_taken() -> void:
	var held: SeDlgDocument = SeDlgDocument.open(_path)
	_services.documents.add(held)
	_area.use_conversation(&"talk")
	await _settle()
	_area.use_spot(_spot("Fisher: Good."))

	# The numbers are each document's own, so the same one can turn up elsewhere.
	_services.workspace.set_conversation(&"elsewhere", &"yes")
	_services.workspace.set_line(held.model.section_named(&"yes").statements[1].id)
	await _settle()

	assert_str(_area.spot().label).is_equal("Fisher: Good.")
	_services.documents.remove(held)


# What the Script panel publishes when a line is clicked.
func _select_in_script(held: SeDlgDocument, section: StringName, index: int) -> void:
	_services.workspace.set_conversation(&"talk", section)
	_services.workspace.set_line(held.model.section_named(section).statements[index].id)


func test_a_line_typed_in_the_script_panel_can_be_chosen_at_once() -> void:
	var held: SeDlgDocument = SeDlgDocument.open(_path)
	_services.documents.add(held)
	_area.use_conversation(&"talk")
	await _settle()

	# Not "start", which ends in a choice: nothing can come after that.
	assert_bool(held.take(ScriptEdits.add_cue(held.model, &"yes", null, &"sound",
			PackedStringArray(["bells"])))).is_true()
	await _settle()

	var labels: Array[String] = []
	for spot: SeCueEditor.Spot in _area.spots():
		labels.append(spot.label)
	assert_array(labels).contains(["Sound: Bells"])
	_services.documents.remove(held)


func test_a_location_with_no_timeline_cannot_take_a_sound() -> void:
	_area.choose(SeAudioPanel.Kind.SOUND, "bells")

	assert_bool(_services.commands.find(SeAudioArea.ADD_TO_TIMELINE).is_enabled()).is_false()


func test_a_deleted_track_is_no_longer_chosen() -> void:
	_area.choose(SeAudioPanel.Kind.MUSIC, "low_tide")

	DirAccess.remove_absolute(_folder.path_join("music/low_tide.tres"))
	_services.catalog.clear()
	await _settle()

	assert_int(_area.chosen_kind()).is_equal(SeAudioPanel.Kind.NONE)
	assert_str(str(_item("notice").get("text", ""))).contains("no music yet")


func _press(label: String) -> void:
	for node: Node in _view.find_children("*", "Button", true, false):
		var button: Button = node as Button
		if button.text == label:
			button.pressed.emit()
			return
	fail("No button %s." % label)


func _settle() -> void:
	await get_tree().process_frame
	await get_tree().process_frame


func _spot(label: String) -> SeCueEditor.Spot:
	for each: SeCueEditor.Spot in _area.spots():
		if each.label == label:
			return each
	fail("No place says '%s'." % label)
	return null


func _text() -> String:
	return FileAccess.get_file_as_string(_path)


func _players(parent: Node) -> int:
	var count: int = 0
	for child: Node in parent.get_children():
		if child is AudioStreamPlayer:
			count += 1
	return count


func _banners() -> Array[String]:
	var found: Array[String] = []
	for item: Dictionary in _view.report()["items"]:
		if item["kind"] == "banner":
			found.append(str(item["text"]))
	return found


func _item(kind: String) -> Dictionary:
	for item: Dictionary in _view.report()["items"]:
		if item["kind"] == kind:
			return item
	return {}


func _titles(kind: String) -> Array[String]:
	var found: Array[String] = []
	for item: Dictionary in _view.report()["items"]:
		if item["kind"] == kind:
			found.append(str(item["title"]))
	return found
