extends GameTestSuite
## Scripted presses land on the ticks they name, tick 0 included (#599).


## Writes down, on each physics tick, whether an action is held, and counts the
## presses that reach [method Node._input].
class Listener:
	extends Node
	var held: Array[bool] = []
	var pressed: int = 0

	func _input(event: InputEvent) -> void:
		if event.is_action_pressed(&"move_up"):
			pressed += 1

	func _physics_process(_delta: float) -> void:
		held.append(Input.is_action_pressed(&"move_up"))


func after_test() -> void:
	Input.action_release(&"move_up")


func test_a_press_from_tick_zero_is_held_in_the_tick_it_starts_in() -> void:
	assert_array(await _held_over("move_up:0-1", 4)).is_equal([true, false, false, false])


func test_a_later_press_is_held_from_its_first_tick_to_its_last() -> void:
	assert_array(await _held_over("move_up:2-4", 5)).is_equal(
			[false, false, true, true, false])


func test_one_press_can_end_as_the_next_begins() -> void:
	var listener: Listener = Listener.new()

	var held: Array[bool] = await _held_over("move_up:2-3,move_up:0-2", 4, listener)

	assert_array(held).is_equal([true, true, true, false])
	assert_int(listener.pressed).is_equal(2)


func test_a_press_that_ends_as_it_starts_is_refused() -> void:
	assert_str(PressSchedule.read("move_up:5-5").error).contains("end after it starts")


func test_a_press_that_ends_before_it_starts_is_refused() -> void:
	assert_str(PressSchedule.read("move_up:10-5").error).contains("end after it starts")


func test_two_presses_of_an_action_cannot_overlap() -> void:
	assert_str(PressSchedule.read("move_up:0-10,move_up:5-20").error).contains("overlaps")
	assert_str(PressSchedule.read("move_up:0-10,move_down:5-20").error).is_empty()


func test_an_action_the_game_does_not_have_is_refused() -> void:
	assert_str(PressSchedule.read("move_upp:0-5").error).contains("no action called move_upp")


func test_text_that_is_not_a_press_is_refused() -> void:
	assert_str(PressSchedule.read("move_up").error).contains("action:from-to")
	assert_str(PressSchedule.read("move_up:a-b").error).contains("action:from-to")
	assert_str(PressSchedule.read("").error).is_empty()


# What a node added on the schedule's first tick sees over [param ticks] ticks.
func _held_over(text: String, ticks: int, listener: Listener = null) -> Array[bool]:
	if listener == null:
		listener = Listener.new()
	auto_free(listener)
	var schedule: PressSchedule = PressSchedule.read(text)
	await get_tree().physics_frame
	add_child(listener)
	schedule.start(get_tree())
	while listener.held.size() < ticks:
		await get_tree().process_frame
	var seen: Array[bool] = listener.held.slice(0, ticks)
	remove_child(listener)
	get_tree().physics_frame.disconnect(schedule._send_due)
	return seen
