extends GameTestSuite
## Tests for StrokeData: the rowing stroke's timing and curves, as measured
## off the rowing clip (#291).

const RELAXED: StrokeData = preload("res://data/rowing/relaxed_stroke.tres")


func test_the_relaxed_stroke_is_unhurried_with_a_short_drive() -> void:
	assert_float(RELAXED.length).is_between(2.5, 3.0)
	# Drive to recovery about 1 : 2.
	assert_float(RELAXED.finish / RELAXED.length).is_equal_approx(1.0 / 3.0, 0.03)
	assert_float(RELAXED.blade_in).is_less(RELAXED.blade_out)
	assert_float(RELAXED.blade_out).is_less_equal(RELAXED.finish)
	# It rests in the recovery, after the finish.
	assert_float(RELAXED.rest).is_between(RELAXED.finish, RELAXED.length)
	assert_int(RELAXED.reach.size()).is_equal(roundi(RELAXED.length * RELAXED.fps) + 1)
	assert_int(RELAXED.blade.size()).is_equal(RELAXED.reach.size())


func test_the_hands_reach_furthest_at_the_catch_and_nearest_at_the_finish() -> void:
	assert_float(RELAXED.reach_at(0.0)).is_equal_approx(1.0, 0.01)
	assert_float(RELAXED.reach_at(RELAXED.finish)).is_equal_approx(0.0, 0.02)
	# It loops: a stroke on is the same moment.
	assert_float(RELAXED.reach_at(RELAXED.length + 0.5)).is_equal_approx(RELAXED.reach_at(0.5),
			0.0001)


func test_the_oars_sweep_from_the_catch_to_the_finish() -> void:
	var sweep: float = deg_to_rad(20.0)

	assert_float(RELAXED.oar_angle(0.0, sweep)).is_equal_approx(sweep, 0.01)
	assert_float(RELAXED.oar_angle(RELAXED.finish, sweep)).is_equal_approx(-sweep, 0.02)
	assert_float(absf(RELAXED.oar_angle(RELAXED.rest, sweep))).is_less(deg_to_rad(2.0))


func test_the_blades_are_in_only_through_the_drive() -> void:
	var sweep: float = deg_to_rad(20.0)

	assert_bool(RELAXED.is_driving(0.4)).is_true()
	assert_bool(RELAXED.is_driving(RELAXED.rest)).is_false()
	assert_float(RELAXED.oar_dip(0.4, sweep)).is_greater(0.0)
	assert_float(RELAXED.oar_dip(RELAXED.rest, sweep)).is_equal(0.0)
	assert_float(RELAXED.push_at(RELAXED.rest)).is_equal(0.0)
	# The push swells to its height midway through the blades' time in.
	var middle: float = (RELAXED.blade_in + RELAXED.blade_out) / 2.0
	assert_float(RELAXED.push_at(middle)).is_equal_approx(1.0, 0.001)
	assert_float(RELAXED.push_at(RELAXED.blade_in + 0.05)).is_between(0.05, 0.5)


func test_passing_a_moment_counts_once_and_wraps() -> void:
	assert_bool(StrokeData.passes(0.0, 0.1, 0.05, 2.7)).is_true()
	assert_bool(StrokeData.passes(0.05, 0.1, 0.05, 2.7)).is_false()
	assert_bool(StrokeData.passes(0.0, 0.05, 0.05, 2.7)).is_true()
	assert_bool(StrokeData.passes(0.1, 0.2, 0.05, 2.7)).is_false()
	# Round past the end of the stroke and on.
	assert_bool(StrokeData.passes(2.68, 0.01, 2.69, 2.7)).is_true()
	assert_bool(StrokeData.passes(2.68, 0.06, 0.05, 2.7)).is_true()
	assert_bool(StrokeData.passes(2.68, 0.01, 0.05, 2.7)).is_false()
	assert_bool(StrokeData.passes(0.3, 0.3, 0.3, 2.7)).is_false()


func test_a_curve_is_read_between_its_frames() -> void:
	var curve: PackedFloat32Array = PackedFloat32Array([0.0, 1.0, 0.0])

	assert_float(StrokeData.sample(curve, 0.5)).is_equal_approx(0.5, 0.0001)
	assert_float(StrokeData.sample(curve, 1.0)).is_equal(1.0)
	# Past either end it holds the end.
	assert_float(StrokeData.sample(curve, 5.0)).is_equal(0.0)
	assert_float(StrokeData.sample(curve, -1.0)).is_equal(0.0)
	assert_float(StrokeData.sample(PackedFloat32Array(), 1.0)).is_equal(0.0)
