extends GameTestSuite
## Tests for ControlLessons (#997): a control is taught when it would help, never to somebody
## who has used it, never over another lesson, and what's learnt is kept in the story.


func before_test() -> void:
	for flag: StringName in [&"home_first_watch", &"home_island_map", &"home_learnt_map"]:
		Game.dialogue.clear(flag)


func after_test() -> void:
	before_test()


func test_the_map_is_taught_once_you_have_one_until_you_open_it() -> void:
	var lessons: ControlLessons = await _lessons()
	_wait(lessons)
	assert_str(lessons.hud_hint()).is_empty()

	Game.dialogue.set_flag(&"home_island_map")
	_wait(lessons)
	assert_str(str(lessons.hud_hint_action())).is_equal("local_map")

	var press: InputEventAction = InputEventAction.new()
	press.action = &"local_map"
	press.pressed = true
	lessons._input(press)
	_wait(lessons)
	assert_str(lessons.hud_hint()).is_empty()
	assert_bool(Game.dialogue.is_set(&"home_learnt_map")).is_true()


func test_a_lesson_gives_way_to_another() -> void:
	var lessons: ControlLessons = await _lessons()
	Game.dialogue.set_flag(&"home_island_map")
	_wait(lessons)
	assert_str(lessons.hud_hint()).is_not_empty()

	var other: Node = auto_free(_Teacher.new())
	add_child(other)
	assert_str(lessons.hud_hint()).is_empty()


func test_an_ignored_lesson_goes_away_by_itself() -> void:
	var lessons: ControlLessons = await _lessons()
	Game.dialogue.set_flag(&"home_island_map")
	_wait(lessons)
	lessons.step(ControlLessons.SHOWN_SECONDS)
	lessons.step(1.0)
	assert_str(lessons.hud_hint()).is_empty()


func _lessons() -> ControlLessons:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	Game.dialogue.set_flag(&"home_first_watch")
	var lessons: ControlLessons = auto_free(ControlLessons.new())
	lessons.player = player
	player.add_child(lessons)
	# Stepped by hand.
	lessons.set_process(false)
	return lessons


func _wait(lessons: ControlLessons) -> void:
	lessons.step(ControlLessons.FREE_SECONDS)


class _Teacher extends Node:
	func _ready() -> void:
		add_to_group(KeyHint.GROUP)

	func hud_hint() -> String:
		return "Something else"
