extends GameTestSuite

const Watch = preload("res://scripts/first_voyage/summit_watch.gd")


func test_glance_does_not_count_but_a_steady_look_does() -> void:
	var watch: Watch = Watch.new()
	watch.advance(1.0, &"", Vector2.RIGHT)
	watch.advance(0.1, &"cutter", Vector2.ZERO)
	watch.advance(0.8, &"", Vector2.RIGHT)
	assert_bool(watch.found).is_false()
	watch.advance(1.0, &"cutter", Vector2.ZERO)
	assert_bool(watch.found).is_true()
	assert_str(watch.line).is_not_empty()
	watch.advance(10.0, &"cutter", Vector2.ZERO)
	assert_str(watch.line).is_empty()


func test_lowering_hint_waits_for_quiet_without_requiring_discovery() -> void:
	var watch: Watch = Watch.new()
	assert_bool(watch.can_prompt()).is_false()
	for tick: int in 300:
		watch.advance(0.1, &"", Vector2.RIGHT)
		if not watch.line.is_empty():
			assert_bool(watch.can_prompt()).is_false()
	assert_bool(watch.found).is_false()
	assert_bool(watch.can_prompt()).is_true()


func test_returning_to_a_landmark_does_not_repeat_it() -> void:
	var watch: Watch = Watch.new()
	for tick: int in 100:
		watch.advance(0.1, &"cutter", Vector2.ZERO)
	watch.advance(2.0, &"beacon", Vector2.LEFT)
	assert_str(watch.line).is_not_empty()
	watch.advance(10.0, &"", Vector2.ZERO)
	watch.advance(2.0, &"beacon", Vector2.LEFT)
	assert_str(watch.line).is_empty()


func test_morning_allows_free_looking_without_a_ship_puzzle() -> void:
	var watch := Watch.new()
	watch.quiet_morning = true
	watch.advance(1.0, &"beacon", Vector2.ZERO)
	assert_bool(watch._spoken.has(&"six")).is_false()
	assert_str(watch.line).is_not_empty()
	watch.advance(6.0, &"gull", Vector2.ZERO)
	assert_str(watch.line).is_equal(Watch.LINES[&"gull"])
	assert_bool(watch.can_prompt()).is_false()
	watch.advance(16.0, &"gull", Vector2.ZERO)
	assert_bool(watch.can_prompt()).is_true()
	assert_bool(watch.found).is_false()
