extends GameTestSuite
## The run for somewhere to hide: it catches whoever it reaches, never at once,
## and never anybody already hidden.

const HuntClock = preload("res://scripts/night/hunt_clock.gd")
const BrokenWalk = preload("res://scripts/night/broken_walk.gd")
const TICK: float = 1.0 / 60.0
const FAR: float = 6.0


func test_it_gives_you_a_moment_even_when_you_stand_beside_it() -> void:
	var clock: HuntClock = HuntClock.new()
	clock.advance(HuntClock.STANDS * 0.9, 0.0)
	assert_bool(clock.caught).is_false()
	assert_float(clock.haste()).is_equal(0.0)


func test_it_catches_whoever_it_reaches_and_then_it_is_too_late() -> void:
	var clock: HuntClock = HuntClock.new()
	clock.advance(HuntClock.STANDS + 1.0, FAR)
	assert_bool(clock.caught).is_false()
	clock.advance(TICK, 0.2)
	assert_bool(clock.caught).is_true()
	assert_bool(clock.hide()).is_false()


func test_nobody_hidden_is_caught() -> void:
	var clock: HuntClock = HuntClock.new()
	assert_bool(clock.hide()).is_true()
	for i: int in 60 * 60:
		clock.advance(TICK, 0.0)
	assert_bool(clock.caught).is_false()


func test_running_in_circles_does_not_save_you() -> void:
	var clock: HuntClock = HuntClock.new()
	var gait: BrokenWalk = BrokenWalk.new(271)
	var player: Player3D = auto_free(Player3D.new())
	var gap: float = 12.0
	for i: int in 60 * 120:
		gait.advance(TICK, clock.haste() > 0.0)
		gap = maxf(0.0, gap + (player.speed * player.sprint_factor - gait.pace * clock.haste()) * TICK)
		clock.advance(TICK, gap)
	assert_bool(clock.caught).is_true()
