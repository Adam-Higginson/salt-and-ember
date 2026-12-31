extends GameTestSuite
## First Voyage's clock: it runs on for ever, and what is daily is told once for every day.

var _days: Array[int] = []
var _mornings: Array[int] = []


func _clock_at(minute: float) -> VoyageClock:
	var clock: VoyageClock = VoyageClock.new()
	clock.restore({"total": minute})
	_days.clear()
	_mornings.clear()
	clock.day_rolled.connect(func(day: int) -> void: _days.append(day))
	clock.morning_came.connect(func(day: int) -> void: _mornings.append(day))
	return clock


func test_runs_through_midnight_two_and_dawn() -> void:
	var clock: VoyageClock = _clock_at(23.0 * 60.0)
	for i: int in 9 * 60:
		clock.tick(clock.real_minutes_per_day * 60.0 / VoyageClock.DAY)
	assert_int(clock.day()).is_equal(2)
	assert_float(clock.now()).is_equal_approx(8.0 * 60.0, 0.01)
	assert_array(_days).is_equal([2])
	assert_array(_mornings).is_equal([2])


func test_waiting_tells_each_day_once_and_in_order() -> void:
	var clock: VoyageClock = _clock_at(9.0 * 60.0)
	for i: int in 3:
		clock.wait_until(VoyageClock.MORNING + 20)
	assert_array(_days).is_equal([2, 3, 4])
	assert_array(_mornings).is_equal([2, 3, 4])
	clock.wait_until(12 * 60)
	assert_array(_mornings).is_equal([2, 3, 4])


func test_nothing_grows_back_before_morning() -> void:
	var clock: VoyageClock = _clock_at(22.0 * 60.0)
	clock.wait_until(2 * 60)
	assert_int(clock.day()).is_equal(2)
	assert_int(clock.morning_day()).is_equal(1)
	clock.wait_until(VoyageClock.MORNING)
	assert_int(clock.morning_day()).is_equal(2)


func test_pauses_nest() -> void:
	var clock: VoyageClock = _clock_at(600.0)
	var page: RefCounted = RefCounted.new()
	var talk: RefCounted = RefCounted.new()
	clock.pause(page)
	clock.pause(talk)
	clock.resume(page)
	clock.tick(100.0)
	assert_float(clock.total).is_equal(600.0)
	clock.resume(talk)
	clock.tick(100.0)
	assert_float(clock.total).is_greater(600.0)


func test_midnight_comes_back_as_it_was_and_tells_nobody() -> void:
	var clock: VoyageClock = _clock_at(2.0 * VoyageClock.DAY)
	var again: VoyageClock = _clock_at(0.0)
	again.restore(clock.to_dict())
	assert_int(again.day()).is_equal(3)
	assert_int(again.minutes()).is_equal(0)
	assert_array(_days).is_empty()


func test_a_voyage_from_before_there_was_time_still_opens() -> void:
	var odd: Array[Dictionary] = [{}, {"total": "noon"}, {"total": -4.0}, {"total": NAN}]
	for kept: Dictionary in odd:
		var clock: VoyageClock = VoyageClock.new()
		clock.restore(kept)
		assert_int(clock.day()).is_equal(1)
		assert_float(clock.now()).is_equal(VoyageClock.BEFORE_THERE_WAS_ONE)
