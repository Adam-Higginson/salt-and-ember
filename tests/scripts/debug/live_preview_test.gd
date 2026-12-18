extends GameTestSuite
## Tests for [LivePreview]: a preview can't touch the player's save, a film is
## put back at a section without reloading, and a shot's camera can be moved.

const FILM: String = """
set home_asked
heron: One.
-> middle
~ middle
set home_chain
heron: Two.
-> last
~ last
set home_bell_song
heron: Three.
"""

var _player: Player3D
var _conversation: Conversation


# A shot on the move, as a clip moves one.
class Drifter:
	extends Camera3D

	func _physics_process(_delta: float) -> void:
		position.x += 1.0


class TickTally:
	extends Node
	var ticks: int = 0

	func _physics_process(_delta: float) -> void:
		ticks += 1


func before_test() -> void:
	Game.dialogue.reset()


func after_test() -> void:
	Game.dialogue.reset()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(test_save + ".preview"))
	SaveGame.path = test_save
	SaveGame.erase()


func test_a_preview_cannot_touch_the_real_save() -> void:
	SaveGame.write({"version": SaveGame.VERSION, "flags": {"home_asked": 1}})
	var real: String = FileAccess.get_file_as_string(test_save)

	LivePreview.protect_saves()

	assert_str(SaveGame.path).is_not_equal(test_save)
	# Continue still finds the voyage, in the copy.
	assert_str(FileAccess.get_file_as_string(SaveGame.path)).is_equal(real)
	SaveGame.write({"version": SaveGame.VERSION, "flags": {}})
	SaveGame.erase()
	assert_str(FileAccess.get_file_as_string(test_save)).is_equal(real)


func test_a_run_with_nothing_asked_of_it_saves_as_usual() -> void:
	var hub: DebugHub = auto_free(DebugHub.new())

	hub._open_link()

	assert_str(SaveGame.path).is_equal(test_save)


func test_a_film_command_sends_saves_to_a_copy_from_then_on() -> void:
	_play_to_the_last_line()
	var preview: LivePreview = LivePreview.new()
	_player.get_parent().add_child(preview)

	preview.handle(LinkMessages.TRANSPORT, {"paused": false})

	assert_str(SaveGame.path).is_not_equal(test_save)


func test_replaying_from_the_link_sends_saves_to_a_copy() -> void:
	_player = new_player_3d_on_floor()
	var hub: DebugHub = DebugHub.new()
	_player.get_parent().add_child(hub)
	hub._open_link()

	hub.replay_cutscene()

	assert_str(SaveGame.path).is_not_equal(test_save)


func test_a_replay_leaves_the_film_starting_where_it_started() -> void:
	_play_to_the_last_line()
	var ship: FarShip = FarShip.new()
	ship.speed = 1.0
	_player.get_parent().add_child(ship)
	var from: Vector3 = ship.position
	ship.set_process(false)
	ship.position += Vector3(40.0, 0.0, 0.0)

	# What F8 does, part-way through.
	assert_bool(_conversation.replay()).is_true()
	get_tree().call_group(FarShip.DRIFTING, &"seek_film", 0.0)

	assert_vector(ship.position).is_equal_approx(from, Vector3.ONE * 0.01)
	assert_bool(_conversation.rewind_to(&"middle")).is_true()
	# Not set until after "middle": the story goes back to how the film found it.
	assert_bool(Game.dialogue.is_set(&"home_bell_song")).is_false()


func test_what_the_timeline_says_is_reachable_is_what_a_rewind_can_reach() -> void:
	# The preview holds two ideas of the film: film_timeline.gd walks the
	# script to work out where a shot is, and rewind_to replays and skips to
	# get there. They are separate code, and when they disagreed the jump
	# answered with a success it had not achieved -- the answer names the
	# section asked for, so nothing showed it up. This pins the two together.
	var script: String = "~ start\nheron: Well.\n-> ask\n~ ask\n" \
			+ "- (This way) -> here\n- (That way) -> here\n~ here\nheron: Here."
	_player = new_player_3d_on_floor()
	_conversation = new_conversation(_player)
	var _runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	var tree: DialogueTree = DialogueScript.parse(script, &"test")
	assert_array(tree.errors).is_empty()

	for answers: PackedInt32Array in [PackedInt32Array(), PackedInt32Array([0])]:
		play_cutscene(_conversation, _player, script)
		var says: bool = FilmTimeline.read(tree, &"here", {}, answers).found
		assert_bool(_conversation.rewind_to(&"here", answers)).is_true()
		var reached: bool = String(_conversation.section()) == "here"
		assert_bool(reached == says).override_failure_message(
				"with answers %s the timeline says it gets there: %s, but the rewind got to '%s'"
				% [answers, says, _conversation.section()]).is_true()
		_conversation.stop()


func test_a_rewind_given_a_reply_gets_past_a_question_it_would_stop_at() -> void:
	# A rewind reaches its section by skipping, and a skip stops at a question
	# with more than one reply. Chapter One's bench asks one, so without this
	# the whole last part of the opening could not be previewed.
	_player = new_player_3d_on_floor()
	_conversation = new_conversation(_player)
	var _runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	play_cutscene(_conversation, _player, "~ start\nheron: Well.\n-> ask\n~ ask\n"
			+ "- (This way) -> here\n- (That way) -> there\n~ here\nheron: Here.\n"
			+ "-> end\n~ there\nheron: There.\n-> end\n~ end\nheron: Done.")

	# Told nothing, the skip stops at the question and goes no further.
	assert_bool(_conversation.rewind_to(&"end")).is_true()
	assert_str(String(_conversation.section())).is_equal("ask")

	# Told which reply to give, it answers and carries on to the section.
	assert_bool(_conversation.rewind_to(&"end", PackedInt32Array([1]))).is_true()
	assert_str(String(_conversation.section())).is_equal("end")
	assert_bool(_conversation.is_skipping()).is_false()


func test_a_reply_a_rewind_did_not_use_is_not_left_lying_about_for_the_player() -> void:
	# Given two replies and only one question on the way, the rewind uses one
	# and the other is spare. It must not still be there when the player skips
	# later, or their own question would be answered for them.
	_player = new_player_3d_on_floor()
	_conversation = new_conversation(_player)
	var _runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	play_cutscene(_conversation, _player, "~ start\nheron: Well.\n-> ask\n~ ask\n"
			+ "- (This way) -> here\n- (That way) -> here\n~ here\nheron: Here.\n-> later\n"
			+ "~ later\n- (Yes) -> done\n- (No) -> done\n~ done\nheron: Done.")
	assert_bool(_conversation.rewind_to(&"here", PackedInt32Array([0, 1]))).is_true()
	assert_str(String(_conversation.section())).is_equal("here")

	# The player skips on from there: the spare reply must not answer 'later'.
	_conversation.skip()

	assert_str(String(_conversation.section())).is_equal("later")
	assert_bool(_conversation.is_skipping()).is_false()


func test_a_reply_a_rewind_was_given_is_not_given_to_a_skip_the_player_starts() -> void:
	# The rule #602 chose stands: a question is the player's to answer, and a
	# skip they started still stops and hands it over.
	_player = new_player_3d_on_floor()
	_conversation = new_conversation(_player)
	var _runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	play_cutscene(_conversation, _player, "~ start\nheron: Well.\n-> ask\n~ ask\n"
			+ "- (This way) -> here\n- (That way) -> here\n~ here\nheron: Here.")
	assert_bool(_conversation.rewind_to(&"here", PackedInt32Array([0]))).is_true()
	_conversation.stop()

	# A fresh film, and a skip of the player's own: it stops to be answered.
	play_cutscene(_conversation, _player, "~ start\nheron: Well.\n-> ask\n~ ask\n"
			+ "- (This way) -> here\n- (That way) -> here\n~ here\nheron: Here.")
	_conversation.skip()

	assert_str(String(_conversation.section())).is_equal("ask")
	assert_bool(_conversation.is_skipping()).is_false()


func test_rewinding_puts_the_story_back_and_plays_on_from_the_section() -> void:
	_play_to_the_last_line()
	assert_bool(Game.dialogue.is_set(&"home_bell_song")).is_true()

	assert_bool(_conversation.rewind_to(&"middle")).is_true()

	assert_str(String(_conversation.section())).is_equal("middle")
	assert_bool(_conversation.is_skipping()).is_false()
	# What was set before the section, and before the film, and nothing after.
	assert_bool(Game.dialogue.is_set(&"home_first_watch")).is_true()
	assert_bool(Game.dialogue.is_set(&"home_asked")).is_true()
	assert_bool(Game.dialogue.is_set(&"home_bell_song")).is_false()


func test_rewinding_to_a_section_that_is_not_there_changes_nothing() -> void:
	_play_to_the_last_line()

	assert_bool(_conversation.rewind_to(&"nowhere")).is_false()

	assert_str(String(_conversation.section())).is_equal("last")


func test_a_jump_that_overshoots_leaves_the_game_held_as_it_found_it() -> void:
	# A jump lets the game run to get where it is going, so a refusal has to
	# hold it again. A section that is gone before the jump can check it
	# landed would otherwise leave the game running, quietly undoing a pause.
	_player = new_player_3d_on_floor()
	_conversation = new_conversation(_player)
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	play_cutscene(_conversation, _player, "~ start\nheron: Well.\n-> quick\n~ quick\n"
			+ "@wait 0.05\n-> after\n~ after\nheron: There.")
	var preview: LivePreview = LivePreview.new()
	_player.get_parent().add_child(preview)
	get_tree().paused = true

	preview.jump(&"quick")
	await physics_ticks(runner, 40)

	assert_bool(get_tree().paused).is_true()
	get_tree().paused = false


func test_a_jump_goes_to_the_section_in_the_scene_as_it_is() -> void:
	var runner: GdUnitSceneRunner = _play_to_the_last_line()
	var preview: LivePreview = LivePreview.new()
	_player.get_parent().add_child(preview)

	preview.jump(&"middle")
	await physics_ticks(runner, 3)

	assert_str(String(_conversation.section())).is_equal("middle")


func test_a_jump_puts_drifting_scenery_where_the_film_has_it_however_it_got_there() -> void:
	var runner: GdUnitSceneRunner = _play_to_the_last_line()
	var ship: FarShip = FarShip.new()
	ship.speed = 10.0
	ship.position = Vector3(100.0, 0.0, 0.0)
	_player.get_parent().add_child(ship)
	ship.set_process(false)
	var from: Vector3 = ship.position
	var preview: LivePreview = LivePreview.new()
	_player.get_parent().add_child(preview)
	# As the returning fleet does when the story is put back.
	var moor: Callable = func() -> void: ship.position = Vector3.ZERO
	Game.dialogue.restored.connect(moor)
	# As if it had wandered since.
	ship.position += Vector3(7.0, 0.0, 7.0)

	preview.jump(&"middle")
	await physics_ticks(runner, 3)

	# Nothing before "middle" takes any time, so it is back where it began.
	assert_vector(ship.position).is_equal_approx(from, Vector3.ONE * 0.01)
	Game.dialogue.restored.disconnect(moor)


func test_a_step_gives_the_scene_that_many_ticks_and_holds() -> void:
	_player = new_player_3d_on_floor()
	# Ahead of the scene's nodes, as under the DebugTools autoload.
	var preview: LivePreview = LivePreview.new()
	_player.get_parent().add_child(preview)
	var counter: TickTally = TickTally.new()
	_player.get_parent().add_child(counter)
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	preview.handle(LinkMessages.TRANSPORT, {"paused": true})
	var before: int = counter.ticks

	preview.handle(LinkMessages.TRANSPORT, {"step": 3})
	await physics_ticks(runner, 10)
	var stepped: int = counter.ticks - before
	var held: bool = runner.scene().get_tree().paused
	preview.handle(LinkMessages.TRANSPORT, {"paused": false})

	assert_int(stepped).is_equal(3)
	assert_bool(held).is_true()


func test_a_step_of_a_moving_shot_shows_where_it_got_to() -> void:
	_player = new_player_3d_on_floor()
	var shot: Drifter = Drifter.new()
	_player.get_parent().add_child(shot)
	var preview: LivePreview = LivePreview.new()
	_player.get_parent().add_child(preview)
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	_player.camera_rig.hold_shot(shot, true)
	await runner.simulate_frames(3)
	preview.handle(LinkMessages.TRANSPORT, {"paused": true})

	preview.handle(LinkMessages.TRANSPORT, {"step": 1})
	await physics_ticks(runner, 5)
	var seen: Camera3D = _player.camera_rig.get_node("Camera3D") as Camera3D
	var at: float = seen.global_position.x
	var stepped_to: float = shot.global_position.x
	preview.handle(LinkMessages.TRANSPORT, {"paused": false})

	assert_float(at).is_equal_approx(stepped_to, 0.01)


func test_a_camera_move_shifts_a_clip_that_goes_on_moving_it() -> void:
	var shot: Camera3D = _moving_shot()
	var player: AnimationPlayer = _player.get_parent().get_node(^"Moves") as AnimationPlayer
	var preview: LivePreview = LivePreview.new()
	_player.get_parent().add_child(preview)
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	player.play(&"push")
	await physics_ticks(runner, 10)

	preview.camera("wide", {"position": [shot.position.x, 5, 0]})
	var at: float = shot.position.x
	await physics_ticks(runner, 20)

	assert_float(shot.position.y).is_equal_approx(5.0, 0.01)
	assert_float(shot.position.x).is_greater(at)
	assert_array(preview.edited()).contains_exactly(["wide"])


func test_a_reset_puts_a_moved_shot_and_its_clip_back() -> void:
	var shot: Camera3D = _moving_shot()
	var player: AnimationPlayer = _player.get_parent().get_node(^"Moves") as AnimationPlayer
	var preview: LivePreview = LivePreview.new()
	_player.get_parent().add_child(preview)
	scene_runner(_player.get_parent())
	preview.camera("wide", {"position": [0, 5, 0], "fov": 40})
	preview.camera("wide", {"position": [0, 7, 0]})

	var answer: Dictionary = preview.camera("", {"reset": true})

	assert_array(answer["edited"]).is_empty()
	assert_vector(shot.position).is_equal_approx(Vector3.ZERO, Vector3.ONE * 0.001)
	assert_float(shot.fov).is_equal_approx(75.0, 0.001)
	var first: Vector3 = player.get_animation(&"push").track_get_key_value(0, 0)
	assert_vector(first).is_equal_approx(Vector3.ZERO, Vector3.ONE * 0.001)


# A 3D rotation track would put the old turn straight back.
func test_a_turn_a_clip_would_undo_is_refused_and_the_rest_still_works() -> void:
	var shot: Camera3D = _moving_shot()
	var player: AnimationPlayer = _player.get_parent().get_node(^"Moves") as AnimationPlayer
	var clip: Animation = player.get_animation(&"push")
	var track: int = clip.add_track(Animation.TYPE_ROTATION_3D)
	clip.track_set_path(track, ^"Wide")
	clip.rotation_track_insert_key(track, 0.0, Quaternion.IDENTITY)
	var preview: LivePreview = LivePreview.new()
	_player.get_parent().add_child(preview)
	scene_runner(_player.get_parent())

	preview.camera("wide", {"rotation": [0, 30, 0]})
	var turned: Vector3 = shot.rotation_degrees
	preview.camera("wide", {"fov": 40})

	assert_vector(turned).is_equal_approx(Vector3.ZERO, Vector3.ONE * 0.001)
	assert_float(shot.fov).is_equal_approx(40.0, 0.001)
	var changed: Dictionary = preview.camera("wide", {})["edited"]
	assert_bool(changed.has("rotation_degrees")).is_false()


func test_a_shot_reset_can_be_changed_again() -> void:
	_moving_shot()
	var preview: LivePreview = LivePreview.new()
	_player.get_parent().add_child(preview)
	scene_runner(_player.get_parent())
	preview.camera("wide", {"fov": 40})
	preview.camera("wide", {"reset": true})

	await assert_error(func() -> void: preview.camera("wide", {"fov": 30})).is_success()


func test_a_changed_shot_says_how_far_it_is_from_its_file() -> void:
	_moving_shot()
	var preview: LivePreview = LivePreview.new()
	_player.get_parent().add_child(preview)
	scene_runner(_player.get_parent())

	var answer: Dictionary = preview.camera("wide", {"fov": 40})

	assert_float(answer["edited"]["fov"]).is_equal_approx(-35.0, 0.001)
	assert_bool(preview.camera("wide", {}).has("edited")).is_true()


func test_a_jump_made_while_held_runs_the_scene_before_holding_again() -> void:
	var runner: GdUnitSceneRunner = _play_to_the_last_line()
	var counter: TickTally = TickTally.new()
	_player.get_parent().add_child(counter)
	var preview: LivePreview = LivePreview.new()
	_player.get_parent().add_child(preview)
	preview.handle(LinkMessages.TRANSPORT, {"paused": true})
	var before: int = counter.ticks

	preview.jump(&"middle")
	await physics_ticks(runner, 40)
	var ran: int = counter.ticks - before
	var held: bool = runner.scene().get_tree().paused
	preview.handle(LinkMessages.TRANSPORT, {"paused": false})

	assert_int(ran).is_greater_equal(LivePreview.HELD_JUMP_TICKS)
	assert_bool(held).is_true()


func test_holding_a_film_already_held_is_still_answered() -> void:
	_play_to_the_last_line()
	var preview: LivePreview = LivePreview.new()
	_player.get_parent().add_child(preview)
	var link: WorkspaceLink = auto_free(WorkspaceLink.new())
	var said: Array[String] = []
	link.send = func(message: String, _data: Array) -> void: said.append(message)
	preview.link = link

	preview.handle(LinkMessages.TRANSPORT, {"paused": true})
	preview.handle(LinkMessages.TRANSPORT, {"paused": true})
	preview.handle(LinkMessages.TRANSPORT, {"paused": false})

	assert_array(said).contains_exactly(
			[LinkMessages.TRANSPORT, LinkMessages.TRANSPORT, LinkMessages.TRANSPORT])


func test_a_camera_move_shows_while_the_film_is_held() -> void:
	_player = new_player_3d_on_floor()
	var shot: Camera3D = Camera3D.new()
	shot.name = "Wide"
	shot.add_to_group(ShotCues.GROUP)
	_player.get_parent().add_child(shot)
	var preview: LivePreview = LivePreview.new()
	_player.get_parent().add_child(preview)
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	_player.camera_rig.hold_shot(shot, true)
	await runner.simulate_frames(3)
	preview.handle(LinkMessages.TRANSPORT, {"paused": true})

	preview.camera("wide", {"position": [1, 2, 3], "fov": 40})
	var seen: Camera3D = _player.camera_rig.get_node("Camera3D") as Camera3D
	var at: Vector3 = seen.global_position
	var fov: float = seen.fov
	preview.handle(LinkMessages.TRANSPORT, {"paused": false})

	assert_vector(at).is_equal_approx(Vector3(1.0, 2.0, 3.0), Vector3.ONE * 0.01)
	assert_float(fov).is_equal_approx(40.0, 0.001)


func test_a_rewind_to_a_section_that_is_only_a_choice_stops_there() -> void:
	_player = new_player_3d_on_floor()
	_conversation = new_conversation(_player)
	scene_runner(_player.get_parent())
	play_cutscene(_conversation, _player,
			"heron: Hm.\n-> seat\n~ seat\n- (Stand up) -> up\n~ up\nheron: There.")

	assert_bool(_conversation.rewind_to(&"seat")).is_true()

	assert_str(String(_conversation.section())).is_equal("seat")


func test_a_jump_asked_for_while_another_is_on_its_way_follows_it() -> void:
	var runner: GdUnitSceneRunner = _play_to_the_last_line()
	var preview: LivePreview = LivePreview.new()
	_player.get_parent().add_child(preview)

	preview.jump(&"last")
	preview.jump(&"middle")
	await physics_ticks(runner, 10)

	assert_str(String(_conversation.section())).is_equal("middle")


func test_a_shot_camera_can_be_moved_and_read_back() -> void:
	_player = new_player_3d_on_floor()
	var shot: Camera3D = Camera3D.new()
	shot.name = "Wide"
	shot.add_to_group(ShotCues.GROUP)
	_player.get_parent().add_child(shot)
	var preview: LivePreview = LivePreview.new()
	_player.get_parent().add_child(preview)
	scene_runner(_player.get_parent())

	var answer: Dictionary = preview.camera("wide", {"position": [1, 2, 3], "fov": 40})

	assert_vector(shot.position).is_equal(Vector3(1.0, 2.0, 3.0))
	assert_float(shot.fov).is_equal_approx(40.0, 0.001)
	assert_array(answer["position"]).contains_exactly([1.0, 2.0, 3.0])


# A shot called "wide" with a clip that pushes it along x, ready to play.
func _moving_shot() -> Camera3D:
	_player = new_player_3d_on_floor()
	var shot: Camera3D = Camera3D.new()
	shot.name = "Wide"
	shot.add_to_group(ShotCues.GROUP)
	_player.get_parent().add_child(shot)
	var animation: Animation = Animation.new()
	animation.length = 10.0
	var track: int = animation.add_track(Animation.TYPE_VALUE)
	animation.track_set_path(track, ^"Wide:position")
	animation.track_insert_key(track, 0.0, Vector3.ZERO)
	animation.track_insert_key(track, 10.0, Vector3(100.0, 0.0, 0.0))
	var library: AnimationLibrary = AnimationLibrary.new()
	library.add_animation(&"push", animation)
	var player: AnimationPlayer = AnimationPlayer.new()
	player.name = "Moves"
	player.add_animation_library(&"", library)
	player.add_to_group(ClipCues.GROUP)
	_player.get_parent().add_child(player)
	return shot


func _play_to_the_last_line() -> GdUnitSceneRunner:
	_player = new_player_3d_on_floor()
	_conversation = new_conversation(_player)
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	Game.dialogue.set_flag(&"home_first_watch")
	play_cutscene(_conversation, _player, FILM.strip_edges())
	_conversation.press()
	_conversation.press()
	assert_str(String(_conversation.section())).is_equal("last")
	return runner
