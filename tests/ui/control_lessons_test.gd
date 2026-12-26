extends GameTestSuite
## Tests for ControlLessons (#997): a control is taught when it would help, never to somebody
## who has used it, never over another lesson, and what's learnt is kept in the story.


func before_test() -> void:
	InputGlyphs.reset()
	for flag: StringName in [&"home_first_watch", &"home_island_map", &"home_learnt_map",
			&"home_learnt_hand", &"home_learnt_run", &"home_at_nells", &"has_chefs_knife", &"has_landing_net"]:
		Game.dialogue.clear(flag)
	ControlLessons.showings.clear()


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


func test_an_ignored_lesson_does_not_hold_up_the_next() -> void:
	var lessons: ControlLessons = await _lessons()
	Game.dialogue.set_flag(&"home_island_map")
	Game.dialogue.set_flag(&"has_chefs_knife")
	Game.dialogue.set_flag(&"has_landing_net")
	lessons.player.give_owned_tools()
	_wait(lessons)
	lessons.step(ControlLessons.SHOWN_SECONDS)
	lessons.step(0.1)
	_wait(lessons)
	assert_str(str(lessons.hud_hint_action())).is_not_equal("local_map")
	assert_str(lessons.hud_hint()).is_not_empty()


func test_time_under_another_lesson_is_not_counted() -> void:
	var lessons: ControlLessons = await _lessons()
	Game.dialogue.set_flag(&"home_island_map")
	_wait(lessons)
	var other: Node = _Teacher.new()
	add_child(other)
	lessons.step(ControlLessons.SHOWN_SECONDS * 2.0)
	other.free()
	assert_str(lessons.hud_hint()).is_not_empty()


func test_nothing_is_taught_over_the_words_about_walking() -> void:
	var lessons: ControlLessons = await _lessons()
	Game.dialogue.set_flag(&"home_island_map")
	var walking: ControlHints = auto_free(ControlHints.new())
	add_child(walking)
	walking.teach_walking()
	_wait(lessons)
	assert_str(lessons.hud_hint()).is_empty()


func test_the_toolbar_is_wanted_while_it_is_being_taught() -> void:
	var lessons: ControlLessons = await _lessons()
	Game.dialogue.set_flag(&"has_chefs_knife")
	Game.dialogue.set_flag(&"has_landing_net")
	lessons.player.give_owned_tools()
	assert_bool(lessons.is_about_the_toolbar()).is_false()
	_wait(lessons)
	assert_bool(lessons.is_about_the_toolbar()).is_true()


func test_running_is_not_mentioned_while_there_is_something_to_creep_up_on() -> void:
	var lessons: ControlLessons = await _lessons()
	Game.dialogue.set_flag(&"home_at_nells")
	var meter: _Meter = auto_free(_Meter.new())
	add_child(meter)
	Input.action_press(&"move_up")
	lessons.step(ControlLessons.WALKED_SECONDS)
	assert_str(str(lessons.hud_hint_action())).is_equal("sprint")

	meter.words = "Creep up"
	lessons.step(0.1)
	assert_str(lessons.hud_hint()).is_empty()

	meter.words = ""
	lessons.step(0.1)
	Input.action_release(&"move_up")
	assert_str(str(lessons.hud_hint_action())).is_equal("sprint")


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


# A noise meter that wants what it's told to.
class _Meter extends NoiseMeter:
	var words: String = ""

	func _ready() -> void:
		hide()
		set_process(false)
		add_to_group(NoiseMeter.GROUP)

	func quarry() -> String:
		return words


class _Teacher extends Node:
	func _ready() -> void:
		add_to_group(KeyHint.GROUP)

	func hud_hint() -> String:
		return "Something else"
