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
