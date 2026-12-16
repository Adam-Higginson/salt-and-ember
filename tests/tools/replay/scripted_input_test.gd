extends GameTestSuite
## The tools' presses reach a listener as well as polling, and last a number of
## game ticks (#599).


## Hears the skip button every way the game does.
class Ear:
	extends Node

	var heard: int = 0
	var held_frames: int = 0

	func _unhandled_input(event: InputEvent) -> void:
		if event.is_action_pressed(Conversation.SKIP_ACTION):
			heard += 1

	func _process(_delta: float) -> void:
		if Input.is_action_pressed(Conversation.SKIP_ACTION):
			held_frames += 1


func after_test() -> void:
	Input.action_release(Conversation.SKIP_ACTION)


func test_a_hold_reaches_a_listener_and_polling() -> void:
	var ear: Ear = Ear.new()
	auto_free(ear)
	add_child(ear)
	var started: int = Engine.get_physics_frames()

	await ScriptedInput.hold(get_tree(), Conversation.SKIP_ACTION, 20)

	assert_int(ear.heard).is_equal(1)
	assert_int(Engine.get_physics_frames() - started).is_equal(20)
	assert_int(ear.held_frames).is_greater(0)
	assert_bool(Input.is_action_pressed(Conversation.SKIP_ACTION)).is_false()


func test_seconds_become_whole_ticks() -> void:
	var rate: int = Engine.physics_ticks_per_second

	assert_int(ScriptedInput.ticks_in(1.0)).is_equal(rate)
	assert_int(ScriptedInput.ticks_in(1.4)).is_equal(ceili(rate * 7.0 / 5.0))
