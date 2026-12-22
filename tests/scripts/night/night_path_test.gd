extends GameTestSuite

const Trail = preload("res://scripts/night/night_path.gd")


func test_both_a_side_lane_and_abandoning_clem_allow_warning_before_recovery() -> void:
	assert_float(Trail.danger(0.0, 0.0)).is_zero()
	for side_lane: bool in [true, false]:
		var warned: bool = false
		var turned_back: bool = false
		for step: int in 100:
			var metres: float = step * 0.25
			var depth: float = Trail.danger(metres, 0.) if side_lane else Trail.danger(0., metres)
			if depth == 1.0:
				turned_back = true
				break
			if depth > 0.16:
				warned = true
		assert_bool(warned).is_true()
		assert_bool(turned_back).is_true()


func test_being_turned_back_never_leaves_them_where_they_would_be_caught_again() -> void:
	var road: Curve3D = Curve3D.new()
	for point: Vector3 in [Vector3.ZERO, Vector3(12, 1, 0), Vector3(14, 3, 9), Vector3(2, 5, 12)]:
		road.add_point(point)
	for along: float in range(0, int(road.get_baked_length()) + 1):
		# Anywhere they could have been put back: on the way, or a little off it.
		var safe: Vector3 = road.sample_baked(along) + Vector3(0.9, 0, 0.9)
		var clem: Vector3 = Trail.beside(road, safe)
		var off: float = safe.distance_to(road.get_closest_point(safe))
		assert_float(Trail.danger(off, safe.distance_to(clem))).is_zero()
