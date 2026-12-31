extends GameTestSuite
## The journal's order, and one push of a stick being one step.


func test_the_newest_page_is_the_last_to_read() -> void:
	var pages: DayPages = DayPages.new()
	pages.write(DayPages.RESTED)
	pages.write(DayPages.BOAT)
	assert_array(pages.to_read()).is_equal([DayPages.RESTED, DayPages.BOAT])
	pages.write(DayPages.AFLOAT)
	pages.write(DayPages.FISH)
	assert_array(pages.to_read()).is_equal([DayPages.RESTED, DayPages.AFLOAT, DayPages.FISH])


func test_the_boats_spread_waits_for_the_boat() -> void:
	var pages: DayPages = DayPages.new()
	pages.write(DayPages.LENS)
	assert_str(pages.spread(DayPages.LENS)).is_equal(DayPages.PLAIN_SPREAD)
	pages.write(DayPages.BOAT)
	assert_str(pages.spread(DayPages.LENS)).is_equal(DayPages.BOAT_SPREAD)


func test_the_hideout_is_a_separate_discovery_and_keeps_its_own_leaf() -> void:
	var pages: DayPages = DayPages.new()
	pages.write(DayPages.OUTING)
	var shortcut: DayPages = DayPages.new()
	shortcut.restore(pages.to_array())
	shortcut.write(DayPages.BOAT)
	assert_array(shortcut.to_read()).is_equal([DayPages.OUTING, DayPages.BOAT])
	assert_bool(pages.write(DayPages.HIDEOUT)).is_true()
	pages.restore(pages.to_array())
	assert_bool(pages.write(DayPages.HIDEOUT)).is_false()
	assert_array(pages.to_read()).is_equal([DayPages.OUTING, DayPages.HIDEOUT])
	pages.write(DayPages.BOAT)
	assert_str(pages.spread(DayPages.HIDEOUT)).is_equal(DayPages.PLAIN_SPREAD)


func test_every_page_has_words_and_a_spread_that_exists() -> void:
	var pages: DayPages = DayPages.new()
	for page: StringName in DayPages.WORDS:
		assert_bool(ResourceLoader.exists(pages.spread(page))).is_true()


func test_a_kept_order_comes_back() -> void:
	var pages: DayPages = DayPages.new()
	pages.write(DayPages.FISH)
	pages.write(DayPages.BOAT)
	var again: DayPages = DayPages.new()
	again.restore(pages.to_array())
	assert_array(again.written).is_equal(pages.written)


func test_one_push_of_the_stick_is_one_step() -> void:
	var stick: StickStep = StickStep.new()
	var steps: int = 0
	for lean: float in [0.1, 0.3, 0.6, 0.8, 1.0, 0.9, 0.7, 1.0, 0.4, 0.0]:
		steps += stick.read(_lean(lean))
	assert_int(steps).is_equal(1)
	assert_int(stick.read(_lean(-1.0))).is_equal(-1)


func test_a_stick_that_drifts_does_nothing() -> void:
	var stick: StickStep = StickStep.new()
	for lean: float in [0.22, 0.3, 0.25, 0.35, 0.21]:
		assert_int(stick.read(_lean(lean))).is_equal(0)


func _lean(by: float) -> InputEventJoypadMotion:
	var event: InputEventJoypadMotion = InputEventJoypadMotion.new()
	event.axis = JOY_AXIS_LEFT_X
	event.axis_value = by
	return event
