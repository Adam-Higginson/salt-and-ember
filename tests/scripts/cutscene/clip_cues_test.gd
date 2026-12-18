extends GameTestSuite
## Tests for clips (movements made on the animation timeline) in a cutscene:
## @play holds the script until the clip ends, @start doesn't, @queue lines
## one up to follow another, and skipping leaves whatever a clip moves where
## the clip leaves it.
##
## The clip "slide" moves a thing from x = 0 to x = 2 in half a second;
## "bob" loops, between x = 5 and x = 6.

var _player: Player3D
var _conversation: Conversation
var _cues: ClipCues
var _thing: Node3D
var _clips: AnimationPlayer
## How many lines have been said.
var _lines: int


func before_test() -> void:
	Game.dialogue.reset()


func after_test() -> void:
	Game.dialogue.reset()


func test_play_holds_the_script_until_the_clip_ends() -> void:
	_build()
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 3)

	play_cutscene(_conversation, _player, "@play slide\nheron: After.")
	await physics_ticks(runner, 15)
	assert_int(_lines).is_equal(0)
	assert_float(_thing.position.x).is_between(0.2, 1.8)

	await physics_ticks(runner, 25)
	assert_int(_lines).is_equal(1)
	assert_float(_thing.position.x).is_equal_approx(2.0, 0.001)


func test_start_plays_a_clip_and_carries_straight_on() -> void:
	_build()
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 3)

	play_cutscene(_conversation, _player, "@start bob\nheron: Meanwhile.")
	assert_int(_lines).is_equal(1)

	await physics_ticks(runner, 20)
	assert_bool(_clips.is_playing()).is_true()
	assert_float(_thing.position.x).is_between(5.0, 6.0)


func test_a_clip_puts_what_it_moves_on_its_first_key_at_once() -> void:
	_build()
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 3)
	_thing.position.x = 9.0

	play_cutscene(_conversation, _player, "@start slide\nheron: Meanwhile.")

	# Not one tick later: in the frame the clip started. A cut reads where a
	# shot is drawn this frame, so a camera left on its old spot for a frame
	# is a frame of the wrong picture.
	assert_float(_thing.position.x).is_equal_approx(0.0, 0.01)


func test_a_clip_is_placed_as_far_along_as_it_would_be_by_now() -> void:
	_build()
	scene_runner(_player.get_parent())

	assert_bool(ClipCues.place(_clips, &"slide", 0.25)).is_true()
	assert_float(_thing.position.x).is_equal_approx(1.0, 0.01)
	assert_bool(_clips.is_playing()).is_true()
	# A looping one is wherever it has come round to.
	assert_bool(ClipCues.place(_clips, &"bob", 2.5)).is_true()
	assert_float(_thing.position.x).is_equal_approx(6.0, 0.01)


func test_a_clip_that_has_finished_by_now_is_not_placed() -> void:
	_build()
	scene_runner(_player.get_parent())
	_thing.position.x = 9.0

	assert_bool(ClipCues.place(_clips, &"slide", 0.6)).is_false()
	assert_float(_thing.position.x).is_equal(9.0)


func test_the_nodes_a_clip_moves_are_the_ones_it_has_tracks_for() -> void:
	_build()
	var moved: Array[Node3D] = ClipCues.nodes_moved_by(_clips, &"slide")

	assert_int(moved.size()).is_equal(1)
	assert_object(moved[0]).is_same(_thing)


func test_a_clip_that_isnt_there_moves_nothing() -> void:
	_build()

	assert_int(ClipCues.nodes_moved_by(_clips, &"nothing_like_it").size()).is_equal(0)


func test_a_looping_clip_keeps_going_however_long_the_script_waits() -> void:
	_build()
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 3)
	play_cutscene(_conversation, _player, "@start bob\nheron: Meanwhile.")

	await physics_ticks(runner, 200)

	assert_bool(_clips.is_playing()).is_true()
	assert_str(String(_clips.current_animation)).is_equal("bob")


func test_queue_lines_a_clip_up_to_follow_the_one_thats_playing() -> void:
	_build()
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 3)

	play_cutscene(_conversation, _player, "@start slide
@queue bob
heron: Meanwhile.")
	assert_int(_lines).is_equal(1)

	# The first clip plays through...
	await physics_ticks(runner, 15)
	assert_float(_thing.position.x).is_between(0.2, 1.8)

	# ...and the loop takes over from it.
	await physics_ticks(runner, 40)
	assert_bool(_clips.is_playing()).is_true()
	assert_float(_thing.position.x).is_between(5.0, 6.0)


func test_queued_with_nothing_playing_a_clip_just_starts() -> void:
	_build()
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 3)

	play_cutscene(_conversation, _player, "@queue bob
heron: Meanwhile.")
	await physics_ticks(runner, 10)

	assert_bool(_clips.is_playing()).is_true()
	assert_float(_thing.position.x).is_between(5.0, 6.0)


func test_skipping_past_a_clip_leaves_things_where_it_ends() -> void:
	_build()
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 3)
	play_cutscene(_conversation, _player, "heron: Before.\n@play slide\nset done")

	_conversation.skip()

	assert_bool(Game.dialogue.is_set(&"done")).is_true()
	assert_float(_thing.position.x).is_equal_approx(2.0, 0.001)
	assert_bool(_clips.is_playing()).is_false()


func test_skipping_in_the_middle_of_a_clip_jumps_it_to_its_end() -> void:
	_build()
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 3)
	play_cutscene(_conversation, _player, "@play slide\nset done")
	await physics_ticks(runner, 10)
	assert_float(_thing.position.x).is_less(1.5)

	_conversation.skip()

	assert_bool(Game.dialogue.is_set(&"done")).is_true()
	assert_float(_thing.position.x).is_equal_approx(2.0, 0.001)


func test_a_clip_that_isnt_there_is_warned_about_and_the_script_goes_on() -> void:
	_build()
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 3)

	await assert_error(func() -> void:
		_cues.handle(&"play", PackedStringArray(["nothing"]))) \
			.is_push_warning(any_string())

	assert_bool(_clips.is_playing()).is_false()


func test_a_clip_that_moves_a_camera_is_ticked_with_physics() -> void:
	# Moved once a drawn frame, a camera Godot smooths between ticks would
	# warn (and be smoothed between the wrong places).
	_build()
	var camera: Camera3D = Camera3D.new()
	_thing.add_child(camera)
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 3)
	assert_int(_clips.callback_mode_process) \
			.is_equal(AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE)

	play_cutscene(_conversation, _player, "@start slide")

	assert_int(_clips.callback_mode_process) \
			.is_equal(AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS)
	await physics_ticks(runner, 40)
	assert_float(_thing.position.x).is_equal_approx(2.0, 0.001)


func test_a_clip_that_moves_the_camera_itself_counts_too() -> void:
	_build()
	var camera: Camera3D = Camera3D.new()
	camera.name = "Thing2"
	_thing.get_parent().add_child(camera)
	var turn: Animation = Animation.new()
	turn.track_set_path(turn.add_track(Animation.TYPE_ROTATION_3D), NodePath("Thing2"))
	_clips.get_animation_library(&"").add_animation(&"turn", turn)

	assert_bool(ClipCues.moves_a_smoothed_camera(_clips)).is_true()


func test_a_camera_that_isnt_smoothed_or_isnt_moved_leaves_the_clips_be() -> void:
	_build()
	var still: Camera3D = Camera3D.new()
	_thing.get_parent().add_child(still)
	assert_bool(ClipCues.moves_a_smoothed_camera(_clips)).is_false()

	var carried: Camera3D = Camera3D.new()
	carried.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_thing.add_child(carried)
	assert_bool(ClipCues.moves_a_smoothed_camera(_clips)).is_false()


func test_it_finds_whichever_player_has_the_clip() -> void:
	_build()
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 3)

	assert_object(_cues.find_player(&"slide")).is_same(_clips)
	assert_object(_cues.find_player(&"nothing")).is_null()


# A clip [param length] seconds long that moves the thing's x through
# [param xs], evenly spaced.
func _clip(length: float, xs: Array[float], loops: bool) -> Animation:
	var clip: Animation = Animation.new()
	clip.length = length
	if loops:
		clip.loop_mode = Animation.LOOP_LINEAR
	var track: int = clip.add_track(Animation.TYPE_VALUE)
	clip.track_set_path(track, NodePath("Thing:position:x"))
	for i: int in xs.size():
		clip.track_insert_key(track, length * i / (xs.size() - 1), xs[i])
	return clip


# The player, a conversation, the clip cues, a thing to move and an
# AnimationPlayer with two clips. Called at the start of each test, so
# everything is made (and freed) inside it.
func _build() -> void:
	_lines = 0
	_player = new_player_3d_on_floor()
	var world: Node = _player.get_parent()
	_conversation = new_conversation(_player)
	_conversation.line_said.connect(func(_speaker: Person) -> void: _lines += 1)
	_cues = ClipCues.new()
	world.add_child(_cues)
	_thing = Node3D.new()
	_thing.name = "Thing"
	world.add_child(_thing)
	_clips = AnimationPlayer.new()
	_clips.name = "Clips"
	var library: AnimationLibrary = AnimationLibrary.new()
	library.add_animation(&"slide", _clip(0.5, [0.0, 2.0], false))
	library.add_animation(&"bob", _clip(1.0, [5.0, 6.0, 5.0], true))
	_clips.add_animation_library(&"", library)
	_clips.add_to_group(ClipCues.GROUP)
	world.add_child(_clips)
