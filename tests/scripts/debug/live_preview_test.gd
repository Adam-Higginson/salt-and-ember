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


func test_opening_the_link_sends_saves_to_a_copy_first() -> void:
	var hub: DebugHub = auto_free(DebugHub.new())

	hub._open_link()

	assert_str(SaveGame.path).is_not_equal(test_save)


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


func test_a_jump_goes_to_the_section_in_the_scene_as_it_is() -> void:
	var runner: GdUnitSceneRunner = _play_to_the_last_line()
	var preview: LivePreview = LivePreview.new()
	_player.get_parent().add_child(preview)

	preview.jump(&"middle")
	await physics_ticks(runner, 3)

	assert_str(String(_conversation.section())).is_equal("middle")


func test_a_jump_moves_drifting_scenery_by_the_film_time_it_passes_over() -> void:
	var runner: GdUnitSceneRunner = _play_to_the_last_line()
	var ship: FarShip = FarShip.new()
	ship.speed = 10.0
	_player.get_parent().add_child(ship)
	ship.set_process(false)
	# As if the film had been running a while: a jump to near its start.
	_conversation.film_seconds = 5.0
	var from: Vector3 = ship.position
	var preview: LivePreview = LivePreview.new()
	_player.get_parent().add_child(preview)
	# As the returning fleet does when the story is put back.
	var moor: Callable = func() -> void: ship.position = Vector3.ZERO
	Game.dialogue.restored.connect(moor)
	ship.position = Vector3(100.0, 0.0, 0.0)
	from = ship.position

	preview.jump(&"middle")
	await physics_ticks(runner, 3)

	# Back the five seconds: nothing before "middle" takes any. The story being
	# put back mustn't move it first.
	assert_float(ship.position.distance_to(from)).is_equal_approx(50.0, 1.0)
	Game.dialogue.restored.disconnect(moor)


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
