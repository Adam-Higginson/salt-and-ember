extends GameTestSuite
## Tests for the music player: tracks fade in, crossfade and fade out over
## their seconds (counted in physics ticks), the same track is never started
## again, and a track ducks only if it asks to.

const TUNE: String = "res://assets/audio/intro/sunset_sit_placeholder.wav"
const BLIP: String = "res://assets/audio/ui/confirmation_001.wav"

var _player: MusicPlayer
var _started: Array[StringName] = []


func test_play_fades_in_over_its_seconds() -> void:
	var runner: GdUnitSceneRunner = _run()

	_player.play(&"tune", _track(), 1.0)
	assert_float(_player.level_of(&"tune")).is_equal(0.0)
	await physics_ticks(runner, 30)
	assert_float(_player.level_of(&"tune")).is_between(0.4, 0.6)
	assert_str(str(_player.now_playing()["fading"])).is_equal("in")
	await physics_ticks(runner, 35)

	assert_float(_player.level_of(&"tune")).is_equal(1.0)
	assert_str(str(_player.now_playing()["fading"])).is_empty()
	assert_bool(_player.is_fading()).is_false()


func test_a_fade_of_nothing_is_at_once_and_at_the_tracks_volume() -> void:
	_run()

	_player.play(&"tune", _track(-8.0), 0.0)

	assert_float(_player.level_of(&"tune")).is_equal(1.0)
	assert_float(_player.player_of(&"tune").volume_db).is_equal_approx(-8.0, 0.01)
	assert_str(String(_player.player_of(&"tune").bus)).is_equal("Music")


func test_a_crossfade_swaps_one_for_the_other_over_its_seconds() -> void:
	var runner: GdUnitSceneRunner = _run()
	_player.play(&"tune", _track(), 0.0)

	_player.crossfade(&"blip", _track(0.0, BLIP), 1.0)
	assert_str(String(_player.current())).is_equal("blip")
	await physics_ticks(runner, 30)
	assert_float(_player.level_of(&"tune")).is_between(0.4, 0.6)
	assert_float(_player.level_of(&"blip")).is_between(0.4, 0.6)
	assert_str(str(_player.now_playing()["track"])).is_equal("blip")
	assert_str(str(_player.now_playing()["fading"])).is_equal("crossfade")
	await physics_ticks(runner, 35)

	assert_int(_player.sounding()).is_equal(1)
	assert_float(_player.level_of(&"blip")).is_equal(1.0)


func test_play_gets_the_old_track_out_of_the_way_quickly() -> void:
	var runner: GdUnitSceneRunner = _run()
	_player.play(&"tune", _track(), 0.0)

	_player.play(&"blip", _track(0.0, BLIP), 3.0)
	await physics_ticks(runner, 40)

	assert_int(_player.sounding()).is_equal(1)
	assert_float(_player.level_of(&"blip")).is_less(0.4)


func test_stop_fades_out_and_leaves_silence() -> void:
	var runner: GdUnitSceneRunner = _run()
	_player.play(&"tune", _track(), 0.0)

	_player.stop(1.0)
	assert_str(String(_player.current())).is_empty()
	assert_str(str(_player.now_playing()["fading"])).is_equal("out")
	await physics_ticks(runner, 30)
	assert_float(_player.level_of(&"tune")).is_between(0.4, 0.6)
	await physics_ticks(runner, 35)

	assert_int(_player.sounding()).is_equal(0)
	assert_dict(_player.now_playing()).is_empty()


func test_asking_for_the_same_track_never_starts_it_again() -> void:
	var runner: GdUnitSceneRunner = _run()
	_player.play(&"tune", _track(), 0.0)
	var speaker: AudioStreamPlayer = _player.player_of(&"tune")

	_player.play(&"tune", _track(), 2.0)
	_player.crossfade(&"tune", _track(), 2.0)
	await physics_ticks(runner, 5)

	assert_array(_started).contains_exactly([&"tune"])
	assert_object(_player.player_of(&"tune")).is_same(speaker)
	assert_float(_player.level_of(&"tune")).is_equal(1.0)


func test_a_track_on_its_way_out_is_brought_back_not_restarted() -> void:
	var runner: GdUnitSceneRunner = _run()
	_player.play(&"tune", _track(), 0.0)
	var speaker: AudioStreamPlayer = _player.player_of(&"tune")
	_player.stop(2.0)
	await physics_ticks(runner, 30)

	_player.play(&"tune", _track(), 0.5)
	await physics_ticks(runner, 35)

	assert_array(_started).contains_exactly([&"tune"])
	assert_object(_player.player_of(&"tune")).is_same(speaker)
	assert_float(_player.level_of(&"tune")).is_equal(1.0)


func test_a_track_ducks_under_dialogue_only_if_it_asks_to() -> void:
	var runner: GdUnitSceneRunner = _run()
	var ducks: MusicTrack = _track(-4.0)
	ducks.duck_under_dialogue = true
	ducks.duck_db = -10.0
	_player.play(&"tune", ducks, 0.0)

	_player.set_ducked(true)
	await physics_ticks(runner, 30)
	assert_float(_player.player_of(&"tune").volume_db).is_equal_approx(-14.0, 0.01)
	var ducked: bool = _player.now_playing()["ducked"]
	assert_bool(ducked).is_true()
	_player.set_ducked(false)
	await physics_ticks(runner, 30)
	assert_float(_player.player_of(&"tune").volume_db).is_equal_approx(-4.0, 0.01)

	_player.play(&"blip", _track(-4.0, BLIP), 0.0)
	_player.set_ducked(true)
	await physics_ticks(runner, 30)
	assert_float(_player.player_of(&"blip").volume_db).is_equal_approx(-4.0, 0.01)


func test_a_track_whose_file_isnt_here_is_asked_for_but_silent() -> void:
	_run()
	var missing: MusicTrack = _track(0.0, "res://assets/third_party/audio/not_recorded_yet.ogg")

	_player.play(&"gone", missing, 0.0)

	assert_str(String(_player.current())).is_equal("gone")
	var silent: bool = _player.now_playing()["silent"]
	assert_bool(silent).is_true()
	assert_array(_started).is_empty()


func test_a_track_loops_or_not_as_it_says() -> void:
	var looping: AudioStreamWAV = _track().load_stream() as AudioStreamWAV
	assert_int(looping.loop_mode).is_equal(AudioStreamWAV.LOOP_FORWARD)
	assert_int(looping.loop_end).is_greater(0)

	var once: MusicTrack = _track()
	once.loop = false

	assert_int((once.load_stream() as AudioStreamWAV).loop_mode) \
			.is_equal(AudioStreamWAV.LOOP_DISABLED)


# A fresh [MusicPlayer] in a world of its own, running.
func _run() -> GdUnitSceneRunner:
	_started = []
	var world: Node = Node.new()
	auto_free(world)
	_player = MusicPlayer.new()
	world.add_child(_player)
	_player.track_started.connect(func(id: StringName) -> void: _started.append(id))
	return scene_runner(world)


func _track(volume_db: float = 0.0, recording: String = TUNE) -> MusicTrack:
	var track: MusicTrack = MusicTrack.new()
	track.title = recording.get_file()
	track.recording = recording
	track.volume_db = volume_db
	return track
