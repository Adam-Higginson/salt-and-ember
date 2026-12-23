extends GameTestSuite
## The editable drystone walls (#330): a ring round a plot on a slope builds
## only where it holds something up, its stones reach the ground, and Fit
## ground levels what it holds.


func _slope(x: float, _z: float) -> float:
	return x * 0.2


func _wall(points: Array[Vector3], closed: bool, faces: IslandWall.Holds = IslandWall.Holds.LEFT) \
		-> IslandWall:
	var wall: IslandWall = auto_free(IslandWall.new())
	wall.closed = closed
	wall.faces = faces
	wall.curve = Curve3D.new()
	for at: Vector3 in points:
		wall.curve.add_point(at)
	add_child(wall)
	return wall


func _ring() -> Array[Vector3]:
	var top: float = 13.0 * 0.2 + IslandWall.PROUD
	return [Vector3(10, top, 10), Vector3(16, top, 10), Vector3(16, top, 16), Vector3(10, top, 16)]


func test_a_ring_on_a_slope_builds_only_the_downhill_side() -> void:
	new_test_terrain(0.0, _slope)
	var wall: IslandWall = _wall(_ring(), true)
	assert_int(wall.stones).is_greater(20)
	var highest: float = -INF
	for spot: Transform3D in wall.spots:
		highest = maxf(highest, spot.origin.x)
	assert_float(highest).is_less(15.0)


func test_a_wall_on_flat_ground_with_its_top_at_the_ground_builds_nothing() -> void:
	new_test_terrain(3.0)
	var flat: Array[Vector3] = [Vector3(10, 3.1, 10), Vector3(16, 3.1, 10)]
	assert_int(_wall(flat, false).stones).is_equal(0)


func test_wall_feet_reach_the_ground() -> void:
	var terrain: Terrain3D = new_test_terrain(0.0, _slope)
	var wall: IslandWall = _wall(_ring(), true)
	for spot: Transform3D in wall.spots:
		var ground: float = GroundSnap.height_at(terrain, spot.origin.x, spot.origin.z)
		# The stone's origin is the middle of its face (a cope stone's, of
		# its top): it is never wholly under the ground.
		assert_float(spot.origin.y).is_greater(ground - 0.3)


func test_the_same_seed_lays_the_same_stones() -> void:
	new_test_terrain(0.0, _slope)
	var one: IslandWall = _wall(_ring(), true)
	var two: IslandWall = _wall(_ring(), true)
	assert_array(one.spots).is_equal(two.spots)


func test_fit_ground_levels_the_inside_of_a_ring_and_nothing_outside() -> void:
	var terrain: Terrain3D = new_test_terrain(0.0, _slope)
	var wall: IslandWall = _wall(_ring(), true)
	var outside: float = GroundSnap.height_at(terrain, 30.0, 30.0)
	wall.fit_now(terrain)
	var level: float = 13.0 * 0.2
	for at: Vector2 in [Vector2(11, 11), Vector2(15, 15), Vector2(13, 12)]:
		assert_float(GroundSnap.height_at(terrain, at.x, at.y)).is_equal_approx(level, 0.05)
	assert_float(GroundSnap.height_at(terrain, 30.0, 30.0)).is_equal(outside)


func test_points_under_the_ground_are_reported() -> void:
	new_test_terrain(5.0)
	var under: Array[Vector3] = [Vector3(10, 1.0, 10), Vector3(16, 1.0, 10)]
	var wall: IslandWall = _wall(under, false)
	assert_bool(" ".join(wall._get_configuration_warnings()).contains("under the ground")).is_true()
