extends GameTestSuite
## Tests for what a new game shows while its island is made (#974).

var _overture: Overture = null
var _ended: Array[bool] = []


func before_test() -> void:
	_ended = []
	_overture = auto_free(Overture.new())
	_overture.finished.connect(func() -> void: _ended.append(true))
	_overture.by_the_clock = false
	add_child(_overture)
	# Moved on by hand here, as it is from inside a build.
	_overture.set_process(false)


func after_test() -> void:
	Input.action_release(Conversation.SKIP_ACTION)
	get_viewport().disable_3d = false


func test_the_credit_gives_way_to_the_legend_and_then_it_ends_once() -> void:
	_overture.begin()
	assert_str(String(_overture.part)).is_equal("credit")
	_run(_length(&"credit") + 0.2)
	assert_str(String(_overture.part)).is_equal("legend")
	assert_bool(_overture.is_over).is_false()
	_run(_length(&"legend") + 0.2)
	assert_bool(_overture.is_over).is_true()
	_overture.skip()
	assert_array(_ended).has_size(1)


func test_holding_the_button_ends_it_and_a_press_does_not() -> void:
	_overture.begin()
	_overture.advance(0.1)
	Input.action_press(Conversation.SKIP_ACTION)
	_overture.advance(0.1)
	Input.action_release(Conversation.SKIP_ACTION)
	_overture.advance(0.1)
	assert_float(_overture.skip_progress()).is_equal(0.0)
	assert_bool(_overture.is_over).is_false()
	Input.action_press(Conversation.SKIP_ACTION)
	_run(Conversation.SKIP_HOLD_SECONDS + 0.2)
	assert_bool(_overture.is_over).is_true()


func test_a_button_still_held_from_the_title_does_not_skip_it() -> void:
	Input.action_press(Conversation.SKIP_ACTION)
	_overture.begin()
	_run(Conversation.SKIP_HOLD_SECONDS + 0.5)
	assert_bool(_overture.is_over).is_false()


func test_a_press_across_a_long_stall_is_not_a_hold() -> void:
	_overture.begin()
	_overture.advance(0.1)
	Input.action_press(Conversation.SKIP_ACTION)
	_overture.advance(5.0)
	assert_bool(_overture.is_over).is_false()
	assert_float(_overture.skip_progress()).is_less(0.5)


func test_skipping_part_way_lets_the_world_be_drawn_again() -> void:
	_overture.begin()
	_run(_length(&"credit") + 0.2)
	assert_bool(get_viewport().disable_3d).is_true()
	_overture.skip()
	assert_bool(get_viewport().disable_3d).is_false()


func _length(part: StringName) -> float:
	return ((_overture._stages[part] as Stage).get_node(^"Clips") as AnimationPlayer) \
			.get_animation(part).length


func _run(seconds: float) -> void:
	for i: int in ceili(seconds / 0.1):
		_overture.advance(0.1)
