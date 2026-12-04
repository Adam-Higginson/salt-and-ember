extends GameTestSuite
## A sound goes onto a timeline as a key Godot's own Animation panel shows,
## and one undo takes all of it out.

var _root: Node3D
var _player: AnimationPlayer
var _clip: Animation
var _undo: SeAudioUndo
var _stream: AudioStream


func before_test() -> void:
	_root = auto_free(SeAudioTestFiles.location())
	add_child(_root)
	_player = _root.get_node("Clips") as AnimationPlayer
	_clip = _player.get_animation(&"arrive")
	_undo = SeAudioUndo.new()
	_stream = load(SeAudioTestFiles.RECORDING) as AudioStream


func after_test() -> void:
	_undo.dispose()


func test_the_target_is_the_clip_and_playhead_the_player_is_on() -> void:
	_player.assigned_animation = &"arrive"
	_player.seek(0.5, true)

	var target: SeTimelineSound.Target = SeTimelineSound.target(_root, null, null)

	assert_object(target.player).is_same(_player)
	assert_str(String(target.animation)).is_equal("arrive")
	assert_float(target.position).is_equal_approx(0.5, 0.001)


func test_a_character_own_player_is_not_a_timeline_of_the_location() -> void:
	var model: Node3D = Node3D.new()
	_root.add_child(model)
	model.owner = _root
	var inner: AnimationPlayer = AnimationPlayer.new()
	model.add_child(inner)
	inner.owner = model

	assert_array(SeTimelineSound.players(_root)).contains_exactly([_player])


func test_adding_a_sound_makes_its_player_and_a_key() -> void:
	var why: String = SeTimelineSound.add(_undo, _root, _player, &"arrive", 0.5, _stream,
			"Island bells", {"volume_db": -6.0})

	assert_str(why).is_empty()
	var sounder: AudioStreamPlayer = _root.get_node("IslandBellsSound") as AudioStreamPlayer
	assert_object(sounder.owner).is_same(_root)
	assert_float(sounder.volume_db).is_equal_approx(-6.0, 0.001)
	var track: int = _clip.find_track(^"IslandBellsSound", Animation.TYPE_AUDIO)
	assert_int(track).is_greater_equal(0)
	assert_float(_clip.track_get_key_time(track, 0)).is_equal_approx(0.5, 0.001)
	assert_object(_clip.audio_track_get_key_stream(track, 0)).is_same(_stream)


func test_one_undo_takes_the_player_and_the_track_out() -> void:
	SeTimelineSound.add(_undo, _root, _player, &"arrive", 0.5, _stream, "Island bells")

	_undo.undo()
	assert_int(_clip.get_track_count()).is_equal(0)
	assert_object(_root.get_node_or_null("IslandBellsSound")).is_null()

	_undo.redo()
	assert_int(_clip.get_track_count()).is_equal(1)
	assert_object(_root.get_node_or_null("IslandBellsSound")).is_not_null()


func test_a_second_key_shares_the_track_and_undo_leaves_the_first() -> void:
	SeTimelineSound.add(_undo, _root, _player, &"arrive", 0.5, _stream, "Island bells")
	SeTimelineSound.add(_undo, _root, _player, &"arrive", 1.5, _stream, "Island bells")
	assert_int(_clip.get_track_count()).is_equal(1)
	assert_int(_clip.track_get_key_count(0)).is_equal(2)

	_undo.undo()

	assert_int(_clip.track_get_key_count(0)).is_equal(1)
	assert_float(_clip.track_get_key_time(0, 0)).is_equal_approx(0.5, 0.001)


func test_undo_puts_back_the_key_that_was_replaced() -> void:
	var other: AudioStream = AudioStreamWAV.new()
	SeTimelineSound.add(_undo, _root, _player, &"arrive", 0.5, other, "Island bells")
	SeTimelineSound.add(_undo, _root, _player, &"arrive", 0.5, _stream, "Island bells")
	assert_object(_clip.audio_track_get_key_stream(0, 0)).is_same(_stream)

	_undo.undo()

	assert_int(_clip.track_get_key_count(0)).is_equal(1)
	assert_object(_clip.audio_track_get_key_stream(0, 0)).is_same(other)


func test_a_sound_that_plays_differently_gets_a_player_of_its_own() -> void:
	var quiet: Dictionary = {"volume_db": -6.0}
	SeTimelineSound.add(_undo, _root, _player, &"arrive", 0.5, _stream, "Bells", quiet)
	SeTimelineSound.add(_undo, _root, _player, &"arrive", 1.0, _stream, "Bells")
	SeTimelineSound.add(_undo, _root, _player, &"arrive", 1.5, _stream, "Bells", quiet)

	var first: AudioStreamPlayer = _root.get_node("BellsSound") as AudioStreamPlayer
	var second: AudioStreamPlayer = _root.get_node("BellsSound2") as AudioStreamPlayer
	assert_float(first.volume_db).is_equal_approx(-6.0, 0.001)
	assert_float(second.volume_db).is_equal_approx(0.0, 0.001)
	# The third sounds like the first, so it shares that one.
	assert_object(_root.get_node_or_null("BellsSound3")).is_null()
	assert_int(_clip.track_get_key_count(_clip.find_track(^"BellsSound", Animation.TYPE_AUDIO))) \
			.is_equal(2)


func test_what_cannot_be_added_says_why_and_changes_nothing() -> void:
	var late: String = SeTimelineSound.add(_undo, _root, _player, &"arrive", 5.0, _stream, "A")
	var missing: String = SeTimelineSound.add(_undo, _root, _player, &"arrive", 0.0, null, "A")
	var bought: AudioStream = AudioStreamWAV.new()
	bought.resource_path = "res://assets/third_party/audio/test_%d.wav" % OS.get_process_id()
	var third: String = SeTimelineSound.add(_undo, _root, _player, &"arrive", 0.0, bought, "A")
	var other: Node3D = Node3D.new()
	other.name = "ASound"
	_root.add_child(other)
	var clash: String = SeTimelineSound.add(_undo, _root, _player, &"arrive", 0.0, _stream, "A")

	assert_str(late).contains("past the end")
	assert_str(missing).contains("isn't on this machine")
	assert_str(third).contains("third-party")
	assert_str(clash).contains("already called")
	assert_int(_clip.get_track_count()).is_equal(0)
