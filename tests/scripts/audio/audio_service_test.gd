extends GameTestSuite
## Tests for the Audio autoload: the @music cue, music carrying into play and
## across scenes, replaying and restarting, ducking under dialogue, and @sound
## in scenes with and without their own SoundCues.


## Notes whether a service is listening as a later node enters the tree.
class EnteringProbe extends Node:
	var service: AudioService
	var heard: bool = false

	func _enter_tree() -> void:
		heard = get_tree().node_added.is_connected(Callable(service, &"_on_node_added"))


var _player: Player3D
var _conversation: Conversation
var _started: Array[StringName] = []
var _sounded: Array[StringName] = []
var _on_started: Callable
var _on_sounded: Callable


func before_test() -> void:
	Game.dialogue.reset()
	Audio.reset()
	_started = []
	_sounded = []
	_on_started = func(id: StringName) -> void: _started.append(id)
	_on_sounded = func(id: StringName) -> void: _sounded.append(id)
	Audio.music.track_started.connect(_on_started)
	Audio.sound_played.connect(_on_sounded)


func after_test() -> void:
	Audio.music.track_started.disconnect(_on_started)
	Audio.sound_played.disconnect(_on_sounded)
	Audio.reset()
	Game.dialogue.reset()
	Audio.reset()


func test_the_music_cue_plays_a_track_and_the_script_carries_straight_on() -> void:
	var runner: GdUnitSceneRunner = await _world()

	play_cutscene(_conversation, _player, "@music sunset_sit 1.0\nheron: Listen.")

	assert_str(String(Audio.music.current())).is_equal("sunset_sit")
	assert_str(_conversation.where()).contains("line 2")
	await physics_ticks(runner, 30)
	assert_float(Audio.music.level_of(&"sunset_sit")).is_between(0.4, 0.6)
	var playing: Dictionary = Audio.now_playing()["music"]
	assert_str(str(playing["title"])).contains("Sunset")


func test_music_from_a_cutscene_carries_into_play() -> void:
	var runner: GdUnitSceneRunner = await _world()
	play_cutscene(_conversation, _player, "@music sunset_sit 0\nheron: Off you go.")

	_conversation.press()
	assert_bool(_conversation.is_active()).is_false()
	assert_bool(_player.controls_enabled).is_true()
	await physics_ticks(runner, 60)

	assert_str(String(Audio.music.current())).is_equal("sunset_sit")
	assert_float(Audio.music.level_of(&"sunset_sit")).is_equal(1.0)


func test_the_music_stop_cue_fades_it_away() -> void:
	var runner: GdUnitSceneRunner = await _world()

	play_cutscene(_conversation, _player,
			"@music sunset_sit 0\n@music stop 1.0\nheron: Quiet now.")

	assert_str(String(Audio.music.current())).is_empty()
	await physics_ticks(runner, 65)
	var playing: Dictionary = Audio.now_playing()["music"]
	assert_dict(playing).is_empty()


func test_the_crossfade_cue_takes_the_seconds_it_gives() -> void:
	var runner: GdUnitSceneRunner = await _world()

	play_cutscene(_conversation, _player, "@music crossfade sunset_sit 2.0\nheron: Slowly.")
	await physics_ticks(runner, 60)

	assert_float(Audio.music.level_of(&"sunset_sit")).is_between(0.4, 0.6)


func test_a_skipped_cutscene_still_ends_with_its_music_at_once() -> void:
	await _world()
	play_cutscene(_conversation, _player,
			"heron: One.\n@music sunset_sit 4.0\n@sound confirm\nheron: Two.\nset done")

	_conversation.skip()

	assert_bool(Game.dialogue.is_set(&"done")).is_true()
	assert_str(String(Audio.music.current())).is_equal("sunset_sit")
	assert_float(Audio.music.level_of(&"sunset_sit")).is_equal(1.0)
	assert_array(_sounded).is_empty()


func test_music_carries_on_when_the_scene_changes_and_the_next_one_directs_it() -> void:
	var runner: GdUnitSceneRunner = await _world()
	play_cutscene(_conversation, _player, "@music sunset_sit 0\nheron: Away we go.")
	_conversation.press()

	# What a scene change does: the old scene goes and another one comes.
	var old_world: Node = _player.get_parent()
	old_world.get_parent().remove_child(old_world)
	old_world.free()
	var next: GdUnitSceneRunner = await _world()
	await physics_ticks(next, 5)

	assert_str(String(Audio.music.current())).is_equal("sunset_sit")
	assert_array(_started).contains_exactly([&"sunset_sit"])
	play_cutscene(_conversation, _player, "@music stop 0\nheron: Hush.")
	assert_str(String(Audio.music.current())).is_empty()


func test_a_jump_to_another_moment_takes_the_music_out() -> void:
	var runner: GdUnitSceneRunner = await _world()
	Audio.play_music(&"sunset_sit", 0.0)

	# A beat, F7 and a new game all start the story over.
	Game.dialogue.reset()

	assert_str(String(Audio.music.current())).is_empty()
	await physics_ticks(runner, 40)
	assert_int(Audio.music.sounding()).is_equal(0)


func test_loading_a_saved_voyage_leaves_the_titles_music_on() -> void:
	var runner: GdUnitSceneRunner = await _world()
	play_cutscene(_conversation, _player, "@music sunset_sit 0
heron: Welcome back.")

	# The Opening loads the voyage once the title cutscene is over.
	_conversation.press()
	Game.dialogue.restore({"ship_met_heron": 1})
	await physics_ticks(runner, 40)

	assert_str(String(Audio.music.current())).is_equal("sunset_sit")
	assert_float(Audio.music.level_of(&"sunset_sit")).is_equal(1.0)


func test_a_moment_that_asks_for_the_same_track_brings_it_back_without_restarting() -> void:
	var runner: GdUnitSceneRunner = await _world()
	Audio.play_music(&"sunset_sit", 0.0)
	Game.dialogue.reset()
	await physics_ticks(runner, 5)

	play_cutscene(_conversation, _player, "@music sunset_sit 0.2\nheron: Again.")
	await physics_ticks(runner, 30)

	assert_array(_started).contains_exactly([&"sunset_sit"])
	assert_float(Audio.music.level_of(&"sunset_sit")).is_equal(1.0)


func test_replaying_a_scene_that_began_the_music_does_not_start_it_again() -> void:
	await _world()
	play_cutscene(_conversation, _player, "heron: Hm.\n@music sunset_sit 0\nheron: There.")
	_conversation.press()

	assert_bool(_conversation.replay()).is_true()

	# Silence again, as it was when the scene first began, until the cue.
	assert_str(String(Audio.music.current())).is_empty()
	_conversation.press()
	assert_str(String(Audio.music.current())).is_equal("sunset_sit")
	assert_array(_started).contains_exactly([&"sunset_sit"])


func test_replaying_a_part_puts_back_what_was_on_when_it_began() -> void:
	await _world()
	play_cutscene(_conversation, _player, "\n".join([
		"~ start",
		"@music sunset_sit 0",
		"heron: One.",
		"-> two",
		"~ two",
		"heron: Two.",
		"@music stop 0",
		"heron: Three.",
	]))
	_conversation.press()
	_conversation.press()
	assert_str(String(Audio.music.current())).is_empty()

	assert_bool(_conversation.replay()).is_true()

	assert_str(String(Audio.music.current())).is_equal("sunset_sit")
	assert_str(String(_conversation.section())).is_equal("two")


func test_replaying_leaves_music_that_was_already_on_playing() -> void:
	await _world()
	Audio.play_music(&"sunset_sit", 0.0)
	play_cutscene(_conversation, _player, "heron: Nothing about music here.")

	assert_bool(_conversation.replay()).is_true()

	assert_str(String(Audio.music.current())).is_equal("sunset_sit")
	assert_array(_started).contains_exactly([&"sunset_sit"])


func test_music_ducks_while_words_are_on_screen() -> void:
	var runner: GdUnitSceneRunner = await _world()
	var track: MusicTrack = MusicTrack.new()
	track.recording = "res://assets/audio/intro/sunset_sit_placeholder.wav"
	track.duck_under_dialogue = true
	track.duck_db = -10.0
	Audio.music.play(&"quiet_tune", track, 0.0)
	play_cutscene(_conversation, _player, "heron: A long thought.")

	await physics_ticks(runner, 30)
	assert_float(Audio.music.player_of(&"quiet_tune").volume_db).is_equal_approx(-10.0, 0.01)
	_conversation.press()
	await physics_ticks(runner, 30)

	assert_float(Audio.music.player_of(&"quiet_tune").volume_db).is_equal_approx(0.0, 0.01)


func test_sound_works_in_a_scene_with_no_node_of_its_own() -> void:
	await _world()

	play_cutscene(_conversation, _player, "@sound confirm\nheron: Right.")

	assert_array(_sounded).contains_exactly([&"confirm"])
	assert_array(Audio.sounds_playing()).contains_exactly(["confirm"])


func test_the_scenes_own_sound_wins_over_the_librarys() -> void:
	await _world(["Confirm"])

	play_cutscene(_conversation, _player, "@sound confirm\nheron: Right.")

	assert_array(_sounded).is_empty()


func test_a_sound_the_scene_hasnt_got_comes_from_the_library() -> void:
	await _world(["Splash"])

	play_cutscene(_conversation, _player, "@sound confirm\nheron: Right.")

	assert_array(_sounded).contains_exactly([&"confirm"])


func test_a_sound_whose_file_isnt_here_is_silent_without_complaint() -> void:
	await _world()

	await assert_error(func() -> void:
		play_cutscene(_conversation, _player, "@sound flare\nheron: Dark.")
	).is_success()

	assert_array(_sounded).contains_exactly([&"flare"])


func test_a_track_or_sound_there_isnt_one_of_says_where_in_the_script() -> void:
	await _world()

	await assert_error(func() -> void:
		play_cutscene(_conversation, _player, "@music nothing_like_it\nheron: Hm.")
	).is_push_warning("test.dlg, line 1: no music track called 'nothing_like_it' in "
			+ AudioLibrary.MUSIC_FOLDER)


# A scene the game starts on (F6, or the main scene) enters the tree before any
# autoload's _ready, so the service can't wait until then to listen.
func test_it_is_listening_before_the_first_scene_enters_the_tree() -> void:
	var start: Node = auto_free(Node.new())
	var service: AudioService = AudioService.new()
	var probe: EnteringProbe = EnteringProbe.new()
	probe.service = service
	start.add_child(service)
	start.add_child(probe)

	add_child(start)

	assert_bool(probe.heard).is_true()


func test_every_track_and_sound_in_the_library_loads() -> void:
	assert_array(AudioLibrary.music_ids()).contains([&"sunset_sit"])
	for id: StringName in AudioLibrary.music_ids():
		assert_object(AudioLibrary.music(id)).override_failure_message(String(id)).is_not_null()
	for id: StringName in AudioLibrary.sound_ids():
		assert_object(AudioLibrary.sound(id)).override_failure_message(String(id)).is_not_null()


func test_a_build_carries_the_third_party_recordings_the_data_names() -> void:
	var text: String = FileAccess.get_file_as_string("res://data/audio/sounds/bell.tres")

	assert_array(Array(ExportList.named_in(text))) \
			.contains(["res://assets/third_party/audio/bell_far.ogg"])


# A world with a player and a conversation, running. With [param sounds], it
# has a SoundCues node holding a silent sound of each name.
func _world(sounds: Array[String] = []) -> GdUnitSceneRunner:
	_player = new_player_3d_on_floor()
	var world: Node = _player.get_parent()
	_conversation = new_conversation(_player)
	if not sounds.is_empty():
		var cues: SoundCues = SoundCues.new()
		cues.name = "SoundCues"
		for sound_name: String in sounds:
			var speaker: AudioStreamPlayer = AudioStreamPlayer.new()
			speaker.name = sound_name
			cues.add_child(speaker)
		world.add_child(cues)
	var runner: GdUnitSceneRunner = scene_runner(world)
	await physics_ticks(runner, 3)
	return runner
