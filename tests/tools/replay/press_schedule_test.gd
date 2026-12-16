extends GameTestSuite
## Scripted presses land on the ticks they name, tick 0 included (#599).


## Writes down, on each physics tick, whether an action is held.
class Listener:
	extends Node
	var held: Array[bool] = []

	func _physics_process(_delta: float) -> void:
		held.append(Input.is_action_pressed(&"move_up"))


func after_test() -> void:
	Input.action_release(&"move_up")


func test_a_press_from_tick_zero_is_held_in_the_tick_it_starts_in() -> void:
	assert_array(await _held_over("move_up:0-1", 4)).is_equal([true, false, false, false])


func test_a_later_press_is_held_from_its_first_tick_to_its_last() -> void:
	assert_array(await _held_over("move_up:2-4", 5)).is_equal(
			[false, false, true, true, false])


func test_text_that_is_not_a_press_is_left_out() -> void:
	assert_array(await _held_over("move_up,move_up:a-b", 2)).is_equal([false, false])


# What a node added on the schedule's first tick sees over [param ticks] ticks.
func _held_over(text: String, ticks: int) -> Array[bool]:
	var listener: Listener = Listener.new()
	var schedule: PressSchedule = PressSchedule.read(text)
	await get_tree().physics_frame
	add_child(listener)
	schedule.start(get_tree())
	while listener.held.size() < ticks:
		await get_tree().process_frame
	var seen: Array[bool] = listener.held.slice(0, ticks)
	remove_child(listener)
	listener.free()
	get_tree().physics_frame.disconnect(schedule._send_due)
	return seen
