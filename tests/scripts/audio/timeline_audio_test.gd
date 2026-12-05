extends GameTestSuite
## Tests for TimelineAudio: music and sounds asked for by a Timeline's call
## keys, and what a skipped cutscene is left with.
##
## The clips, each half a second: "arrive" brings the music in half way;
## "hush" has it on from the start and stops it half way; "chime" rings at both
## ends; "slow" (a second) brings it in at once at the start; "round" (a
## second, looping) brings it in half way, every pass.

var _player: Player3D
var _conversation: Conversation
var _clips: AnimationPlayer
var _audio: TimelineAudio
var _sounded: Array[StringName] = []
var _on_sounded: Callable


func before_test() -> void:
	Game.dialogue.reset()
	Audio.reset()
	_sounded = []
	_on_sounded = func(id: StringName) -> void: _sounded.append(id)
	Audio.sound_played.connect(_on_sounded)


func after_test() -> void:
	Audio.sound_played.disconnect(_on_sounded)
	Audio.reset()
	Game.dialogue.reset()
	Audio.reset()


func test_a_timeline_s_keys_start_the_music_and_stop_it() -> void:
	var runner: GdUnitSceneRunner = await _built()

	_clips.play(&"hush")
	await physics_ticks(runner, 5)
	assert_str(String(Audio.music.current())).is_equal("sunset_sit")

	await physics_ticks(runner, 20)
	assert_str(String(Audio.music.current())).is_empty()
	# Over the second the key asks for, not at once.
	assert_bool(Audio.music.is_fading()).is_true()


func test_a_key_s_fade_is_used() -> void:
	var runner: GdUnitSceneRunner = await _built()

	_clips.play(&"arrive")
	await physics_ticks(runner, 45)

	assert_float(Audio.music.level_of(&"sunset_sit")).is_between(0.3, 0.7)


func test_a_timeline_s_key_plays_a_library_sound() -> void:
	var runner: GdUnitSceneRunner = await _built()

	_clips.play(&"chime")
	await physics_ticks(runner, 45)

	assert_array(_sounded).contains_exactly([&"bell", &"bell"])


func test_a_key_naming_nothing_there_is_warned_about() -> void:
	await _built()

	await assert_error(func() -> void: _audio.play_music(&"nothing")) \
			.is_push_warning(any_string())
	await assert_error(func() -> void: _audio.play_sound(&"nothing")) \
			.is_push_warning(any_string())


func test_a_skipped_cutscene_has_the_clip_s_music_on_at_once() -> void:
	var runner: GdUnitSceneRunner = await _built()
	play_cutscene(_conversation, _player, "heron: Before.\n@play arrive\nset done")

	_conversation.skip()
	await physics_ticks(runner, 3)

	assert_str(String(Audio.music.current())).is_equal("sunset_sit")
	assert_float(Audio.music.level_of(&"sunset_sit")).is_equal(1.0)


func test_a_skipped_clip_that_ends_on_silence_leaves_silence() -> void:
	var runner: GdUnitSceneRunner = await _built()
	Audio.play_music(&"sunset_sit", 0.0)
	play_cutscene(_conversation, _player, "heron: Before.\n@play hush\nset done")

	_conversation.skip()
	await physics_ticks(runner, 3)

	assert_str(String(Audio.music.current())).is_empty()
	assert_bool(Audio.music.is_fading()).is_false()


func test_a_skipped_clip_makes_no_sound_and_the_next_one_does() -> void:
	var runner: GdUnitSceneRunner = await _built()
	play_cutscene(_conversation, _player, "heron: Before.\n@play chime\nset done")

	_conversation.skip()
	await physics_ticks(runner, 3)
	assert_array(_sounded).is_empty()

	_clips.play(&"chime")
	await physics_ticks(runner, 5)
	assert_array(_sounded).contains_exactly([&"bell"])


func test_clips_skipped_together_all_stay_quiet() -> void:
	var runner: GdUnitSceneRunner = await _built()
	play_cutscene(_conversation, _player, "heron: Before.\n@play chime\n@play chime\nset done")

	_conversation.skip()
	await physics_ticks(runner, 3)

	assert_array(_sounded).is_empty()


func test_a_music_cue_after_a_skipped_clip_has_the_last_word() -> void:
	var runner: GdUnitSceneRunner = await _built()
	play_cutscene(_conversation, _player,
			"heron: Before.\n@play arrive\n@music stop 0\nset done")

	_conversation.skip()
	await physics_ticks(runner, 3)

	assert_str(String(Audio.music.current())).is_empty()


func test_clips_skipped_together_leave_the_later_one_s_music() -> void:
	var runner: GdUnitSceneRunner = await _built()
	play_cutscene(_conversation, _player, "heron: Before.\n@play hush\n@play arrive\nset done")

	_conversation.skip()
	await physics_ticks(runner, 3)

	assert_str(String(Audio.music.current())).is_equal("sunset_sit")


func test_skipping_does_not_do_again_what_the_clip_has_already_done() -> void:
	var runner: GdUnitSceneRunner = await _built()
	play_cutscene(_conversation, _player, "@start slow\nheron: Listen.")
	await physics_ticks(runner, 10)
	assert_str(String(Audio.music.current())).is_equal("sunset_sit")
	# Something later stops it; the key that brought it in is long past.
	Audio.stop_music(0.0)

	_conversation.skip()
	await physics_ticks(runner, 3)

	assert_str(String(Audio.music.current())).is_empty()


func test_skipping_a_loop_that_s_been_round_leaves_the_music_as_it_is() -> void:
	var runner: GdUnitSceneRunner = await _built()
	play_cutscene(_conversation, _player, "@start round
heron: Listen.")
	# Once round and a little way into the next pass.
	await physics_ticks(runner, 70)
	assert_str(String(Audio.music.current())).is_equal("sunset_sit")
	Audio.stop_music(0.0)

	_conversation.skip()
	await physics_ticks(runner, 3)

	assert_str(String(Audio.music.current())).is_empty()


func test_a_loop_started_while_skipping_has_its_music_on() -> void:
	var runner: GdUnitSceneRunner = await _built()
	play_cutscene(_conversation, _player, "heron: Before.
@start round
set done")

	_conversation.skip()
	await physics_ticks(runner, 3)

	assert_str(String(Audio.music.current())).is_equal("sunset_sit")


# The player, a conversation, the clip cues, a TimelineAudio and an
# AnimationPlayer whose call keys target it.
func _built() -> GdUnitSceneRunner:
	_player = new_player_3d_on_floor()
	var world: Node = _player.get_parent()
	_conversation = new_conversation(_player)
	world.add_child(ClipCues.new())
	_audio = TimelineAudio.new()
	_audio.name = "TimelineAudio"
	world.add_child(_audio)
	_clips = AnimationPlayer.new()
	_clips.name = "Clips"
	var library: AnimationLibrary = AnimationLibrary.new()
	library.add_animation(&"arrive", _clip(0.5, [[0.25, &"play_music", [&"sunset_sit", 1.0]]]))
	library.add_animation(&"hush", _clip(0.5, [[0.0, &"play_music", [&"sunset_sit", 0.0]],
			[0.25, &"stop_music", [1.0]]]))
	library.add_animation(&"chime", _clip(0.5, [[0.0, &"play_sound", [&"bell"]],
			[0.5, &"play_sound", [&"bell"]]]))
	library.add_animation(&"slow", _clip(1.0, [[0.0, &"play_music", [&"sunset_sit", 0.0]]]))
	var round_clip: Animation = _clip(1.0, [[0.5, &"play_music", [&"sunset_sit", 0.0]]])
	round_clip.loop_mode = Animation.LOOP_LINEAR
	library.add_animation(&"round", round_clip)
	_clips.add_animation_library(&"", library)
	_clips.add_to_group(ClipCues.GROUP)
	world.add_child(_clips)
	var runner: GdUnitSceneRunner = scene_runner(world)
	await physics_ticks(runner, 3)
	return runner


# A clip of [param length] seconds with one call track: [param keys] are
# [time, method, args].
func _clip(length: float, keys: Array) -> Animation:
	var clip: Animation = Animation.new()
	clip.length = length
	var track: int = clip.add_track(Animation.TYPE_METHOD)
	clip.track_set_path(track, NodePath("TimelineAudio"))
	for key: Array in keys:
		var at: float = key[0]
		clip.track_insert_key(track, at, {"method": key[1], "args": key[2]})
	return clip
