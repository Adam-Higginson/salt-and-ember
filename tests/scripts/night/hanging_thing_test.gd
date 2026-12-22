extends GameTestSuite
## Things hanging in Nell's cellar: they get out of your way, and they settle.

const HangingThing = preload("res://scripts/night/hanging_thing.gd")
const TICK: float = 1.0 / 60.0


func test_walking_into_it_pushes_it_out_of_the_way() -> void:
	var ham: HangingThing = HangingThing.new(0.8, 0.18)
	var hit: float = ham.meet(Vector2(-0.2, 0.0), 0.25, Vector2(2.0, 0.0))
	assert_float(hit).is_greater(0.0)
	assert_float(ham.offset.x).is_greater(0.0)
	assert_float(ham.speed.x).is_greater(0.0)


func test_passing_clear_of_it_does_nothing() -> void:
	var ham: HangingThing = HangingThing.new(0.8, 0.18)
	assert_float(ham.meet(Vector2(-0.6, 0.0), 0.25, Vector2(2.0, 0.0))).is_equal(0.0)
	assert_vector(ham.offset).is_equal(Vector2.ZERO)


func test_against_a_wall_it_gets_out_of_your_way_and_never_goes_into_it() -> void:
	var herbs: HangingThing = HangingThing.new(0.4, 0.15)
	herbs.wall = Vector2.RIGHT
	assert_float(herbs.meet(Vector2(0.2, 0.1), 0.25, Vector2(-1.5, 0.4))).is_greater(0.0)
	var swung: float = 0.0
	for i: int in 120:
		herbs.advance(TICK)
		swung = maxf(swung, absf(herbs.offset.y))
		assert_float(herbs.offset.x).is_greater_equal(-0.001)
	assert_float(swung).is_greater(0.03)


func test_it_swings_back_and_settles() -> void:
	var ham: HangingThing = HangingThing.new(0.8, 0.18)
	ham.meet(Vector2(-0.2, 0.0), 0.25, Vector2(2.0, 0.0))
	var came_back: bool = false
	for i: int in 60 * 25:
		ham.advance(TICK)
		came_back = came_back or ham.offset.x < 0.0
	assert_bool(came_back).is_true()
	assert_float(ham.offset.length()).is_less(0.01)


func test_no_shove_or_slow_frame_throws_it_through_the_roof() -> void:
	var ham: HangingThing = HangingThing.new(0.8, 0.18)
	ham.meet(Vector2(-0.1, 0.0), 0.25, Vector2(40.0, 0.0))
	for i: int in 40:
		ham.advance(0.4)
		assert_float(ham.offset.length()).is_less_equal(ham.drop * HangingThing.FURTHEST + 0.001)
