extends GameTestSuite
## The time to find somewhere to hide: it always runs out, and never on anybody
## already hidden.

const HuntClock = preload("res://scripts/night/hunt_clock.gd")
const TICK: float = 1.0 / 60.0


func test_it_has_you_when_the_time_is_up_and_not_before() -> void:
	var clock: HuntClock = HuntClock.new()
	clock.advance(HuntClock.SECONDS - 0.5)
	assert_bool(clock.caught).is_false()
	clock.advance(1.0)
	assert_bool(clock.caught).is_true()
	assert_bool(clock.hide()).is_false()


func test_nobody_hidden_is_caught() -> void:
	var clock: HuntClock = HuntClock.new()
	clock.advance(HuntClock.SECONDS * 0.9)
	assert_bool(clock.hide()).is_true()
	clock.advance(HuntClock.SECONDS * 3.0)
	assert_bool(clock.caught).is_false()


func test_it_only_ever_comes_nearer() -> void:
	var clock: HuntClock = HuntClock.new()
	var last: float = -1.0
	while not clock.caught:
		assert_float(clock.nearness()).is_greater(last)
		last = clock.nearness()
		clock.advance(TICK)
	assert_float(clock.nearness()).is_equal(1.0)
