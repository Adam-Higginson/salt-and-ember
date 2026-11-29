extends GameTestSuite
## Tests for PathLine (#306): a path's control points made into a smooth line
## that turns on level landings, swings gently on long stretches, and climbs
## as earth ramps or flights of steps between landings.


func _line(points: Array[Vector3]) -> PathLine:
	return PathLine.from_controls(PackedVector3Array(points), 1)


func test_it_passes_through_its_ends_and_its_turns_at_their_heights() -> void:
	var line: PathLine = _line([Vector3(0, 0, 0), Vector3(10, 1, 0), Vector3(10, 2, 10)])
	assert_float(line.points[0].distance_to(Vector3(0, 0, 0))).is_less(0.001)
	assert_float(line.points[line.points.size() - 1].distance_to(Vector3(10, 2, 10))).is_less(0.001)
	# The turn is rounded: the line passes near the corner, at its height.
	var nearest: float = INF
	var height: float = 0.0
	for p: Vector3 in line.points:
		var d: float = Vector2(p.x - 10.0, p.z).length()
		if d < nearest:
			nearest = d
			height = p.y
	assert_float(nearest).is_between(0.05, PathLine.TURN_RADIUS)
	assert_float(height).is_equal_approx(1.0, 0.01)


func test_its_points_are_close_together_and_never_jump() -> void:
	var line: PathLine = _line([Vector3(0, 0, 0), Vector3(12, 3, 4), Vector3(4, 6, 12)])
	for i: int in line.points.size() - 1:
		var step: float = Vector2(line.points[i + 1].x - line.points[i].x,
				line.points[i + 1].z - line.points[i].z).length()
		assert_float(step).is_less_equal(PathLine.SPACING * 1.6)


func test_a_gentle_stretch_is_one_earth_ramp_with_no_steps() -> void:
	# 1 m up over 10 m: under 6 degrees.
	var line: PathLine = _line([Vector3(0, 0, 0), Vector3(10, 1, 0)])
	assert_int(line.steps.size()).is_equal(0)


func test_a_long_stretch_swings_to_the_side_and_back() -> void:
	var line: PathLine = _line([Vector3(0, 0, 0), Vector3(20, 0.5, 0)])
	var widest: float = 0.0
	for p: Vector3 in line.points:
		widest = maxf(widest, absf(p.z))
	assert_float(widest).is_between(0.3, PathLine.SWING + 0.01)
	# A short one stays straight.
	var short: PathLine = _line([Vector3(0, 0, 0), Vector3(4, 0.2, 0)])
	for p: Vector3 in short.points:
		assert_float(absf(p.z)).is_less(0.001)


func test_a_steep_stretch_climbs_in_flights_with_landings_between() -> void:
	# 4 m up over 12 m: about 18 degrees.
	var line: PathLine = _line([Vector3(0, 0, 0), Vector3(12, 4, 0)])
	assert_int(line.steps.size()).is_greater(8)
	var flights: int = 1
	for i: int in range(1, line.steps.size()):
		var gap: float = Vector2(line.steps[i].x - line.steps[i - 1].x,
				line.steps[i].z - line.steps[i - 1].z).length()
		if gap > line.step_sizes[i].y * 1.6:
			flights += 1
	# Flights of three to six steps, as in the painted reference.
	assert_int(flights).is_greater(1)
	assert_float(float(line.steps.size()) / flights).is_between(3.0, 6.0)
	# Every step rises evenly in its stretch, a comfortable amount.
	for size: Vector2 in line.step_sizes:
		assert_float(size.x).is_between(0.13, PathLine.TALLEST_RISE + 0.001)
		assert_float(size.x).is_equal_approx(line.step_sizes[0].x, 0.001)
	# The steps climb the right way, and the top one is just under the end.
	assert_float(line.steps[line.steps.size() - 1].y).is_greater(line.steps[0].y)
	assert_float(line.steps[line.steps.size() - 1].y).is_less_equal(4.0 + 0.001)


func test_steps_face_the_way_the_path_climbs() -> void:
	var line: PathLine = _line([Vector3(0, 0, 0), Vector3(0, 4, 12)])
	# Along the line as it swings, so never more than about 35 degrees off.
	for step: Vector4 in line.steps:
		var climb: Vector3 = Basis(Vector3.UP, step.w) * Vector3.BACK
		assert_float(climb.z).is_greater(0.8)
	# Down the other way, they still face uphill.
	var down: PathLine = _line([Vector3(0, 4, 12), Vector3(0, 0, 0)])
	for step: Vector4 in down.steps:
		var climb: Vector3 = Basis(Vector3.UP, step.w) * Vector3.BACK
		assert_float(climb.z).is_greater(0.8)


func test_a_short_steep_stretch_borrows_length_from_its_turns() -> void:
	# A switchback: a short steep leg between two turns.
	var line: PathLine = _line([Vector3(0, 0, 0), Vector3(6, 0, 0), Vector3(6, 2, 4), Vector3(0, 2, 4)])
	for i: int in line.points.size() - 1:
		var a: Vector3 = line.points[i]
		var b: Vector3 = line.points[i + 1]
		var run: float = Vector2(b.x - a.x, b.z - a.z).length()
		if run > 0.05:
			assert_float(rad_to_deg(atan2(absf(b.y - a.y), run))).is_less(40.0)
