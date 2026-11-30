extends GameTestSuite
## The small test terrain the other suites stand things on (#330).


func test_a_flat_test_terrain_has_one_height_everywhere() -> void:
	var terrain: Terrain3D = new_test_terrain(3.0)
	assert_float(GroundSnap.height_at(terrain, 10.2, 20.7)).is_equal_approx(3.0, 0.001)
	assert_float(GroundSnap.height_or_sea(terrain, 40.0, 40.0)).is_equal_approx(3.0, 0.001)


func test_a_shaped_test_terrain_follows_the_function() -> void:
	var terrain: Terrain3D = new_test_terrain(0.0, func(x: float, _z: float) -> float: return x * 0.1)
	assert_float(GroundSnap.height_at(terrain, 20.0, 5.0)).is_equal_approx(2.0, 0.05)


func test_no_terrain_means_sea_level() -> void:
	assert_float(GroundSnap.height_or_sea(null, 1.0, 1.0)).is_equal(0.0)
	# Off the edge of the regions there is no ground: sea level again.
	var terrain: Terrain3D = new_test_terrain(3.0)
	assert_float(GroundSnap.height_or_sea(terrain, -500.0, -500.0)).is_equal(0.0)
