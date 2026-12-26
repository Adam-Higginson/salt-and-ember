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


func test_a_long_pause_plays_the_picture_again_once_the_island_is_ready() -> void:
	_overture.begin()
	_run(_length(&"credit") + 0.2)
	var legend: Legend = _legend()
	_run(legend.starts[2] + 3.0)
	_overture.advance(Overture.LONG_PAUSE + 20.0)
	assert_bool(_overture.is_held).is_true()
	assert_bool(_stage().is_open).is_false()
	# However long the rest takes, nothing more of the story goes by.
	_run(5.0)
	_overture.advance(60.0)
	assert_bool(_overture.is_over).is_false()
	_overture.go_on()
	assert_bool(_stage().is_open).is_true()
	assert_float(legend.time).is_equal_approx(legend.starts[2], 0.05)
	# And he reads its words again.
	var line: OptionalSound = legend.get_node(^"Voice").get_child(2) as OptionalSound
	var quiet: AudioStreamWAV = AudioStreamWAV.new()
	quiet.format = AudioStreamWAV.FORMAT_16_BITS
	var silence: PackedByteArray = []
	silence.resize(quiet.mix_rate * 20)
	quiet.data = silence
	line.stream = quiet
	_run(3.0)
	assert_bool(line.playing).is_true()
	# On to the end from there.
	_run(_length(&"legend") - legend.starts[2] - 4.0)
	assert_bool(_overture.is_over).is_false()
	_run(1.5)
	assert_bool(_overture.is_over).is_true()


func test_a_long_pause_in_the_credit_shows_it_again() -> void:
	_overture.begin()
	_run(2.0)
	_overture.advance(30.0)
	_overture.go_on()
	assert_str(String(_overture.part)).is_equal("credit")
	_run(_length(&"credit") - 0.5)
	assert_str(String(_overture.part)).is_equal("credit")


func test_a_short_pause_keeps_up_with_the_storyteller() -> void:
	_overture.begin()
	_run(_length(&"credit") + 0.2)
	var before: float = _legend().time
	_overture.advance(Overture.LONG_PAUSE * 0.5)
	assert_bool(_overture.is_held).is_false()
	assert_float(_legend().time).is_equal_approx(before + Overture.LONG_PAUSE * 0.5, 0.05)


func test_pauses_once_the_island_is_ready_do_not_wait_nor_go_round_for_ever() -> void:
	_overture.begin()
	_run(_length(&"credit") + 0.2)
	_overture.go_on()
	_run(_legend().starts[1] + 2.0)
	_overture.advance(10.0)
	assert_bool(_overture.is_held).is_false()
	assert_float(_legend().time).is_equal_approx(_legend().starts[1], 0.05)
	# The same picture isn't started a third time: it goes on, by only a little.
	_run(3.0)
	_overture.advance(10.0)
	assert_float(_legend().time).is_equal_approx(
			_legend().starts[1] + 3.0 + Overture.LONG_PAUSE, 0.15)


func test_it_gets_to_the_end_though_every_frame_is_long() -> void:
	_overture.begin()
	_overture.go_on()
	for frame: int in 200:
		_overture.advance(Overture.LONG_PAUSE + 1.0)
	assert_bool(_overture.is_over).is_true()


func test_it_can_be_skipped_while_it_is_put_away() -> void:
	_overture.begin()
	_overture.advance(0.1)
	_overture.advance(10.0)
	assert_bool(_overture.is_held).is_true()
	Input.action_press(Conversation.SKIP_ACTION)
	_run(Conversation.SKIP_HOLD_SECONDS + 0.2)
	assert_bool(_overture.is_over).is_true()
	_overture.go_on()
	assert_bool(_stage(&"credit").is_open).is_false()
	assert_array(_ended).has_size(1)


func test_skipping_part_way_lets_the_world_be_drawn_again() -> void:
	_overture.begin()
	_run(_length(&"credit") + 0.2)
	assert_bool(get_viewport().disable_3d).is_true()
	_overture.skip()
	assert_bool(get_viewport().disable_3d).is_false()


func _stage(part: StringName = &"legend") -> Stage:
	return _overture._stages[part] as Stage


func _legend() -> Legend:
	return _stage().get_node(^"View") as Legend


func _length(part: StringName) -> float:
	return ((_overture._stages[part] as Stage).get_node(^"Clips") as AnimationPlayer) \
			.get_animation(part).length


func _run(seconds: float) -> void:
	for i: int in ceili(seconds / 0.1):
		_overture.advance(0.1)
