extends GameTestSuite
## The words that say which buttons do what: only while they're wanted.

## A cutscene with nothing on the screen: it only waits.
const HELD: String = "@wait 30"

var _hints: ControlHints
var _conversation: Conversation
var _player: Player3D
var _runner: GdUnitSceneRunner


func before_test() -> void:
	InputGlyphs.reset()
	var player: Player3D = new_player_3d_on_floor()
	_player = player
	_conversation = new_conversation(player)
	player.get_parent().add_child(WaitCues.new())
	_hints = ControlHints.new()
	_hints.conversation = _conversation
	player.get_parent().add_child(_hints)
	_runner = scene_runner(player.get_parent())
	await physics_ticks(_runner, 3)
	_hints.set_process(false)


func after_test() -> void:
	Input.action_release(&"move_up")


func _press(action: StringName) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = true
	InputGlyphs.note(event)
	_hints._input(event)


func test_a_press_outside_a_cutscene_says_nothing_about_skipping() -> void:
	_press(&"jump")
	assert_str(_hints.skip_text()).is_empty()


func test_a_press_in_a_cutscene_says_how_to_skip_then_goes() -> void:
	play_cutscene(_conversation, _player, HELD)
	assert_bool(_hints.can_skip()).is_true()
	assert_str(_hints.skip_text()).is_empty()
	_press(&"jump")
	assert_str(_hints.skip_text()).contains(
			InputGlyphs.name_on(Conversation.SKIP_ACTION, InputGlyphs.Device.KEYBOARD_MOUSE))
	_hints._process(ControlHints.SKIP_SECONDS + 0.1)
	assert_str(_hints.skip_text()).is_empty()


func test_the_walking_words_go_once_you_have_walked_and_looked() -> void:
	assert_str(_hints.lesson_text()).is_empty()
	_hints.teach_walking()
	assert_str(_hints.lesson_text()).contains("Walk")

	Input.action_press(&"move_up")
	_hints._process(ControlHints.LEARNT_SECONDS + 0.1)
	assert_str(_hints.lesson_text()).not_contains("Walk")
	assert_str(_hints.lesson_text()).contains("Look")

	_hints._input(InputEventMouseMotion.new())
	_hints._process(ControlHints.LEARNT_SECONDS + 0.1)
	assert_str(_hints.lesson_text()).is_empty()


func test_the_walking_words_dont_stay_for_somebody_who_only_stands() -> void:
	_hints.teach_walking()
	_hints._process(ControlHints.LESSON_SECONDS + 0.1)
	assert_str(_hints.lesson_text()).is_empty()


func test_the_legend_says_how_to_skip_as_it_begins_and_then_stops_saying_it() -> void:
	play_cutscene(_conversation, _player, "~ start\n-> legend\n\n~ legend\n@wait 30")
	_hints._process(0.1)
	assert_str(_hints.skip_text()).contains(
			InputGlyphs.name_on(Conversation.SKIP_ACTION, InputGlyphs.Device.KEYBOARD_MOUSE))
	_hints._process(ControlHints.ANNOUNCE_SECONDS + 0.1)
	assert_str(_hints.skip_text()).is_empty()


func test_the_words_are_over_the_legend_and_the_black() -> void:
	var stage: Node = auto_free((load("res://scenes/prototype/intro/legend_stage.tscn")
			as PackedScene).instantiate())
	var fade: Node = auto_free((load("res://ui/screen_fade.tscn") as PackedScene).instantiate())
	assert_int(_hints.layer).is_greater((stage as CanvasLayer).layer)
	assert_int(_hints.layer).is_greater((fade as CanvasLayer).layer)
