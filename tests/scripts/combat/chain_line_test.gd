extends GameTestSuite

const Line = preload("res://scripts/combat/chain_line.gd")


func test_loose_links_drop_then_straighten_under_load() -> void:
	var line: Line = Line.new()
	var eye: Vector3 = Vector3(4, 1, 0)
	var hand: Vector3 = Vector3.UP
	for tick: int in 60:
		line.advance(hand, eye, 1.5, 0.1, 1.0 / 60.0)
	assert_vector(line.points[0]).is_equal(eye)
	assert_vector(line.points[-1]).is_equal(hand)
	var low: float = line.points[Line.SPANS / 2].y
	assert_float(low).is_less(hand.y)
	for point: Vector3 in line.points:
		assert_float(point.y).is_greater_equal(0.099)
	for tick: int in 30:
		line.advance(hand, eye, 0.0, 0.1, 1.0 / 60.0)
	assert_float(line.points[Line.SPANS / 2].y).is_greater(low)


func test_fresh_throw_does_not_inherit_the_last_swings_momentum() -> void:
	var line: Line = Line.new()
	line.advance(Vector3.UP, Vector3.LEFT, 0.3, 0.0, 0.016)
	line.advance(Vector3.UP, Vector3.RIGHT, 0.3, 0.0, 0.016)
	line.clear()
	var fresh: Line = Line.new()
	for test_line: Line in [line, fresh]:
		test_line.advance(Vector3.UP, Vector3.UP, 0.0, 0.0, 0.016)
	assert_array(Array(line.points)).is_equal(Array(fresh.points))


func test_impact_moves_loose_links_but_keeps_both_ends_pinned() -> void:
	var hit: Line = Line.new()
	var loose: Line = Line.new()
	var eye: Vector3 = Vector3(3, 0.1, 0)
	var hand: Vector3 = Vector3.UP
	hit.land(Vector3(10, -8, 0))
	var swung: bool = false
	for tick: int in 24:
		for line: Line in [hit, loose]:
			line.advance(hand, eye, 0.8, 0.0, 1.0 / 60.0)
		assert_vector(hit.points[0]).is_equal(eye)
		assert_vector(hit.points[-1]).is_equal(hand)
		for point: Vector3 in hit.points:
			assert_bool(point.is_finite() and point.y >= 0.0).is_true()
		swung = swung or not hit.points[4].is_equal_approx(loose.points[4])
	assert_bool(swung).is_true()
