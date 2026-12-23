extends GameTestSuite
## Tests for Swinging: a gentle sway that stays within its angle.


func test_starts_where_its_phase_says() -> void:
	var swing: Swinging = _new_swing(4.0, 2.0, 0.25)
	# A quarter of the way through, the side-to-side sway is at its widest.
	assert_float(rad_to_deg(swing.angle_at(0.0).z)).is_equal_approx(4.0, 0.001)


func test_never_swings_past_its_angle() -> void:
	var swing: Swinging = _new_swing(5.0, 1.7, 0.0)
	var widest: float = deg_to_rad(5.0) + 0.0001
	for step: int in 200:
		var angle: Vector3 = swing.angle_at(step * 0.037)
		assert_float(absf(angle.z)).is_less_equal(widest)
		assert_float(absf(angle.x)).is_less_equal(widest)
		assert_float(angle.y).is_equal(0.0)


func test_comes_back_after_one_period() -> void:
	var swing: Swinging = _new_swing(4.0, 3.0, 0.1)
	assert_float(swing.angle_at(3.0).z).is_equal_approx(swing.angle_at(0.0).z, 0.0001)


func test_hangs_still_without_a_period() -> void:
	var swing: Swinging = _new_swing(4.0, 0.0, 0.0)
	assert_vector(swing.angle_at(1.0)).is_equal(Vector3.ZERO)


func test_moves_as_time_passes() -> void:
	var swing: Swinging = _new_swing(4.0, 2.0, 0.0)
	var runner: GdUnitSceneRunner = scene_runner(swing)
	await physics_ticks(runner, 10)
	assert_float(swing.rotation.z).is_not_equal(0.0)


func test_keeps_facing_the_way_it_was_turned() -> void:
	# Like the pan by the porthole: turned to hang flat along the wall.
	var swing: Swinging = _new_swing(4.0, 2.0, 0.0)
	swing.rotation_degrees = Vector3(0, 90, 0)
	var runner: GdUnitSceneRunner = scene_runner(swing)
	await physics_ticks(runner, 10)
	# Still turned about 90 degrees, give or take the small sway.
	assert_float(swing.rotation_degrees.y).is_equal_approx(90.0, 5.0)
	assert_float(swing.rotation.length()).is_greater(0.0)


func test_a_gale_never_tips_it_sideways_past_its_limit() -> void:
	# Like the bag of floats beside its post: whichever way the wind blows.
	var swing: Swinging = _new_swing(0.0, 2.0, 0.0)
	swing.wind_lean_degrees = 8.0
	swing.gale_shake_degrees = 9.0
	swing.most_sideways_degrees = 2.0
	var wind: WindModel = WindModel.new()
	wind.strength = WindModel.MAX_STRENGTH
	for step: int in 200:
		wind.time = step * 0.31
		var angle: Vector3 = swing.wind_angle(wind, Basis.from_euler(Vector3(0.0, step * 0.1, 0.0)))
		assert_float(absf(angle.z)).is_less_equal(deg_to_rad(2.0) + 0.0001)


func test_only_a_strong_wind_shakes_it() -> void:
	var still: Swinging = _new_swing(0.0, 2.0, 0.0)
	var shaken: Swinging = _new_swing(0.0, 2.0, 0.0)
	shaken.gale_shake_degrees = 9.0
	var added: Array[float] = []
	for strength: float in [0.0, 1.0, WindModel.MAX_STRENGTH]:
		var wind: WindModel = WindModel.new()
		wind.strength = strength
		var most: float = 0.0
		for step: int in 60:
			wind.time = step * 0.05
			most = maxf(most, (shaken.wind_angle(wind, Basis.IDENTITY)
					- still.wind_angle(wind, Basis.IDENTITY)).length())
		added.append(most)
	assert_float(added[0]).is_equal_approx(0.0, 0.0001)
	assert_float(added[2]).is_greater(added[1] * 4.0)



func _new_swing(degrees: float, period: float, phase: float) -> Swinging:
	var swing: Swinging = Swinging.new()
	swing.swing_degrees = degrees
	swing.period = period
	swing.phase = phase
	auto_free(swing)
	return swing
