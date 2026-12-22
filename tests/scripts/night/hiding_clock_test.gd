extends GameTestSuite
## Hiding under Nell's table: your choices change how close it comes, never
## whether you get out.

const HidingClock = preload("res://scripts/night/hiding_clock.gd")
const TICK: float = 0.05
const LONGEST: float = 300.0


func test_hiding_always_ends_whatever_the_player_does() -> void:
	assert_float(_seconds_until_over(HidingClock.new(), -1)).is_less(LONGEST)
	for step: int in HidingClock.Step.DONE:
		assert_float(_seconds_until_over(HidingClock.new(), step)).is_less(LONGEST)


func test_pinching_the_candle_keeps_the_cold_further_off() -> void:
	var left: HidingClock = HidingClock.new()
	var pinched: HidingClock = HidingClock.new()
	_seconds_until_over(left, -1)
	_seconds_until_over(pinched, HidingClock.Step.TURNED)
	assert_bool(left.pinched).is_false()
	assert_bool(pinched.pinched).is_true()
	assert_float(pinched.frost).is_less(left.frost)
	assert_float(left.frost).is_equal_approx(1.0, 0.02)


func test_help_never_comes_the_moment_the_candle_goes_out() -> void:
	var clock: HidingClock = HidingClock.new()
	_run_to(clock, HidingClock.Step.TURNED)
	assert_bool(clock.pinch()).is_true()
	assert_float(_seconds_until_over(clock, -1)).is_greater(HidingClock.PASSING_SECONDS)


func test_a_candle_goes_out_once() -> void:
	var clock: HidingClock = HidingClock.new()
	assert_bool(clock.pinch()).is_true()
	assert_bool(clock.pinch()).is_false()


func test_the_mugs_go_cold_one_after_another() -> void:
	var clock: HidingClock = HidingClock.new()
	for mug: int in HidingClock.MUGS:
		assert_float(clock.cold(mug)).is_equal(0.0)
	_run_to(clock, HidingClock.Step.MUGS)
	while clock.step == HidingClock.Step.MUGS:
		for mug: int in range(1, HidingClock.MUGS):
			assert_float(clock.cold(mug)).is_less_equal(clock.cold(mug - 1))
		clock.advance(TICK)
	for mug: int in HidingClock.MUGS:
		assert_float(clock.cold(mug)).is_equal(1.0)


func _run_to(clock: HidingClock, step: int) -> void:
	while clock.step < step:
		clock.advance(TICK)


# Pinches the candle on reaching [param pinch_at], or never for -1.
func _seconds_until_over(clock: HidingClock, pinch_at: int) -> float:
	var gone: float = 0.0
	while clock.step != HidingClock.Step.DONE and gone < LONGEST:
		if clock.step == pinch_at:
			clock.pinch()
		clock.advance(TICK)
		gone += TICK
	return gone
