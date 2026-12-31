extends GameTestSuite
## The weight on a chain (#1141): what must hold whatever the sliders are set to.

const TICK: float = 1.0 / 60.0
const RING: Vector3 = Vector3(0, 10, 0)


func _swing(from: Vector3, moving: Vector3) -> ChainSwing:
	return ChainSwing.new(SwingFeel.new(), from, moving, RING)


func test_the_chain_never_stretches() -> void:
	var weight: ChainSwing = _swing(RING + Vector3(0, -2.8, 0), Vector3(0, 0, -12))
	for i: int in 300:
		weight.step(RING, 2.8, Vector3.ZERO, 0.5, TICK)
		assert_float(weight.at.distance_to(RING)).is_less_equal(2.81)


func test_the_chain_only_pulls() -> void:
	# Closer to the ring than the chain is long: it's slack, so you simply fall.
	var weight: ChainSwing = _swing(RING + Vector3(0, -1.0, 0), Vector3.ZERO)
	weight.length = 2.8
	weight.step(RING, 2.8, Vector3.ZERO, 0.0, TICK)
	assert_float(weight.velocity.y).is_equal_approx(-weight.feel.gravity * TICK, 0.001)


func test_left_alone_it_settles_under_the_ring() -> void:
	var weight: ChainSwing = _swing(RING + Vector3(0, -2.8, 0), Vector3(3, 0, -7))
	for i: int in 1200:
		weight.step(RING, 2.8, Vector3.ZERO, 0.55, TICK)
	assert_vector(weight.at).is_equal_approx(RING + Vector3(0, -2.8, 0), Vector3.ONE * 0.1)


func test_a_rider_trails_a_line_that_pulls_away_and_swings_on_when_it_stops() -> void:
	var weight: ChainSwing = _swing(RING + Vector3(0, -2, 0), Vector3.ZERO)
	var hook: Vector3 = RING
	for i: int in 10:
		hook.z -= 6.0 * TICK
		weight.step(hook, 2.0, Vector3.ZERO, 1.5, TICK)
	assert_float(weight.at.z).is_greater(hook.z)
	for i: int in 120:
		hook.z -= 6.0 * TICK
		weight.step(hook, 2.0, Vector3.ZERO, 1.5, TICK)
	for i: int in 10:
		weight.step(hook, 2.0, Vector3.ZERO, 1.5, TICK)
	assert_float(weight.at.z).is_less(hook.z)
