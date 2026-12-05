extends GameTestSuite
## Music, a stop or a sound goes onto a timeline as a call key that Godot's own
## Animation panel shows, the game does, and one undo takes out.

var _folder: String
var _root: Node3D
var _player: AnimationPlayer
var _clip: Animation
var _undo: SeAudioUndo


func before_test() -> void:
	_folder = SeAudioTestFiles.fresh()
	_root = auto_free(SeAudioTestFiles.location())
	add_child(_root)
	_player = _root.get_node("Clips") as AnimationPlayer
	_clip = _player.get_animation(&"arrive")
	_undo = SeAudioUndo.new()


func after_test() -> void:
	_undo.dispose()
	Audio.stop_music(0.0)
	SeAudioTestFiles.remove(_folder)


func test_adding_music_makes_the_node_a_track_and_a_key() -> void:
	var why: String = _add(0.5, SeTimelineCue.music(&"sunset_sit", _way(0)))

	assert_str(why).is_empty()
	var node: TimelineAudio = _root.get_node("TimelineAudio") as TimelineAudio
	assert_object(node.owner).is_same(_root)
	assert_object(SeTimelineCue.node_in(_root)).is_same(node)
	var track: int = _clip.find_track(^"TimelineAudio", Animation.TYPE_METHOD)
	assert_int(track).is_greater_equal(0)
	assert_float(_clip.track_get_key_time(track, 0)).is_equal_approx(0.5, 0.001)
	assert_str(String(_clip.method_track_get_name(track, 0))).is_equal("play_music")
	assert_array(_clip.method_track_get_params(track, 0)) \
			.contains_exactly([&"sunset_sit", 2.0])


func test_one_undo_takes_out_the_key_the_track_and_the_node() -> void:
	_add(0.5, SeTimelineCue.music(&"sunset_sit", _way(0)))

	_undo.undo()

	assert_int(_clip.get_track_count()).is_equal(0)
	assert_object(_root.get_node_or_null("TimelineAudio")).is_null()

	_undo.redo()

	assert_int(_clip.get_track_count()).is_equal(1)
	assert_object(_root.get_node_or_null("TimelineAudio")).is_not_null()


func test_the_next_key_uses_the_node_and_the_track_there() -> void:
	_add(0.0, SeTimelineCue.music(&"sunset_sit", _way(0)))

	_add(1.5, SeTimelineCue.stop(WorkspaceAudioCues.stop_ways()[0]))

	assert_int(_clip.get_track_count()).is_equal(1)
	assert_int(_clip.track_get_key_count(0)).is_equal(2)
	assert_str(String(_clip.method_track_get_name(0, 1))).is_equal("stop_music")
	assert_array(_clip.method_track_get_params(0, 1)).contains_exactly([2.0])
	assert_int(_root.find_children("TimelineAudio*", "Node", true, false).size()).is_equal(1)


func test_a_crossfade_is_its_own_call() -> void:
	var crossfade: WorkspaceAudioCues.Way = WorkspaceAudioCues.Way.new("x", 4.0, true)

	_add(0.0, SeTimelineCue.music(&"sunset_sit", crossfade))

	assert_str(String(_clip.method_track_get_name(0, 0))).is_equal("crossfade_music")
	assert_array(_clip.method_track_get_params(0, 0)).contains_exactly([&"sunset_sit", 4.0])


func test_music_at_a_moment_takes_the_place_of_the_music_there() -> void:
	_add(0.5, SeTimelineCue.music(&"sunset_sit", _way(0)))
	var note: SeTimelineNote = SeTimelineNote.new()

	var why: String = _add(0.5, SeTimelineCue.stop(WorkspaceAudioCues.stop_ways()[1]), note)

	assert_str(why).is_empty()
	assert_bool(note.replaced).is_true()
	assert_int(_clip.get_track_count()).is_equal(1)
	assert_int(_clip.track_get_key_count(0)).is_equal(1)
	assert_str(String(_clip.method_track_get_name(0, 0))).is_equal("stop_music")

	_undo.undo()

	assert_int(_clip.track_get_key_count(0)).is_equal(1)
	assert_str(String(_clip.method_track_get_name(0, 0))).is_equal("play_music")
	assert_array(_clip.method_track_get_params(0, 0)) \
			.contains_exactly([&"sunset_sit", 2.0])


func test_a_sound_at_the_same_moment_as_music_gets_a_track_of_its_own() -> void:
	_add(0.5, SeTimelineCue.music(&"sunset_sit", _way(0)))

	_add(0.5, SeTimelineCue.sound(&"bell"))
	_add(0.5, SeTimelineCue.sound(&"gull"))
	var again: String = _add(0.5, SeTimelineCue.sound(&"bell"))

	assert_str(again).is_equal("That's already there.")
	assert_int(_clip.get_track_count()).is_equal(3)
	var said: Array[String] = []
	for track: int in _clip.get_track_count():
		said.append(String(_clip.method_track_get_name(track, 0)))
	assert_array(said).contains_exactly(["play_music", "play_sound", "play_sound"])


func test_past_the_end_is_refused_and_the_very_end_is_not() -> void:
	var why: String = _add(2.5, SeTimelineCue.sound(&"bell"))

	assert_str(why).contains("past the end")
	assert_object(_root.get_node_or_null("TimelineAudio")).is_null()
	assert_str(_add(2.0, SeTimelineCue.sound(&"bell"))).is_empty()


func test_something_else_with_the_name_is_left_alone() -> void:
	var other: Node = Node.new()
	other.name = "TimelineAudio"
	_root.add_child(other)
	other.owner = _root

	_add(0.0, SeTimelineCue.music(&"sunset_sit", _way(0)))

	assert_object(SeTimelineCue.node_in(_root)).is_same(_root.get_node("TimelineAudio2"))
	assert_str(String(_clip.track_get_path(0))).is_equal("TimelineAudio2")


func test_the_game_does_what_the_keys_say() -> void:
	_add(0.1, SeTimelineCue.music(&"sunset_sit", WorkspaceAudioCues.music_ways()[7]))

	_player.play(&"arrive")
	_player.advance(0.3)
	await get_tree().process_frame

	assert_str(String(Audio.music.current())).is_equal("sunset_sit")


func test_the_saved_location_shows_the_key_to_the_story_checker() -> void:
	_add(0.5, SeTimelineCue.music(&"sunset_sit", _way(0)))
	var packed: PackedScene = PackedScene.new()
	assert_int(packed.pack(_root)).is_equal(OK)
	var path: String = _folder.path_join("here.tscn")
	assert_int(ResourceSaver.save(packed, path)).is_equal(OK)

	var scene: SceneText = SceneText.parse(FileAccess.get_file_as_string(path))

	var found: Array[String] = []
	for node: SceneText.SceneNode in scene.nodes:
		for library: String in node.library_ids:
			var clips: Dictionary = scene.libraries.get(library, {})
			for clip: String in clips:
				for keyed: SceneText.MethodCall in scene.timeline_audio_calls(
						node, str(clips[clip])):
					found.append("%s %s %s" % [clip, keyed.method, keyed.first])
	assert_array(found).contains_exactly(["arrive play_music sunset_sit"])


func _add(time: float, key: SeTimelineCue.Call, note: SeTimelineNote = null) -> String:
	return SeTimelineCue.add(_undo, _root, _player, &"arrive", time, key, note)


func _way(index: int) -> WorkspaceAudioCues.Way:
	return WorkspaceAudioCues.music_ways()[index]
