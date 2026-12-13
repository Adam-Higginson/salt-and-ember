extends GameTestSuite
## The editable paths (#330): the same seed lays the same stones, nothing
## depends on a path's name or place in the tree, and Fit ground carves and
## paints the corridor.

const HEIGHT: float = 5.0


func _path(name: String, seed_value: int, points: Array[Vector3]) -> IslandPath:
	var path: IslandPath = auto_free(IslandPath.new())
	path.name = name
	path.seed_value = seed_value
	path.curve = Curve3D.new()
	for at: Vector3 in points:
		path.curve.add_point(at)
	add_child(path)
	return path


func _stones(path: IslandPath) -> PackedVector3Array:
	var found: PackedVector3Array = PackedVector3Array()
	for child: Node in path.get_children(true):
		var stones: PathStones = child as PathStones
		if stones == null:
			continue
		for title: String in stones.placed:
			for spot: Transform3D in stones.placed[title]:
				found.append(spot.origin)
	return found


func _line_points() -> Array[Vector3]:
	return [Vector3(10, HEIGHT, 10), Vector3(14, HEIGHT, 13), Vector3(20, HEIGHT, 13),
			Vector3(26, HEIGHT, 18)]


func test_steps_above_unfitted_ground_do_not_make_a_bridge() -> void:
	new_test_terrain(HEIGHT)
	var path: IslandPath = _path("Floating", 4, [
			Vector3(10, HEIGHT + 0.4, 10), Vector3(15, HEIGHT + 2.4, 10)])
	assert_bool(path.line().steps.is_empty()).is_false()
	assert_object(path.get_node_or_null("StepSupport")).is_null()


func test_the_same_seed_lays_the_same_stones() -> void:
	new_test_terrain(HEIGHT)
	var one: PackedVector3Array = _stones(_path("A", 4, _line_points()))
	var two: PackedVector3Array = _stones(_path("B", 4, _line_points()))
	assert_int(one.size()).is_greater(0)
	assert_array(Array(one)).is_equal(Array(two))


func test_a_different_seed_lays_different_stones() -> void:
	new_test_terrain(HEIGHT)
	var one: PackedVector3Array = _stones(_path("A", 4, _line_points()))
	var two: PackedVector3Array = _stones(_path("B", 5, _line_points()))
	assert_array(Array(one)).is_not_equal(Array(two))


func test_order_in_the_tree_changes_nothing() -> void:
	new_test_terrain(HEIGHT)
	var other: Array[Vector3] = [Vector3(40, HEIGHT, 40), Vector3(46, HEIGHT, 44)]
	var first: IslandPath = _path("First", 1, _line_points())
	_path("Second", 2, other)
	var before: PackedVector3Array = _stones(first)
	var last: IslandPath = _path("Third", 1, _line_points())
	assert_array(Array(_stones(last))).is_equal(Array(before))


func test_moving_a_point_moves_the_stones() -> void:
	new_test_terrain(HEIGHT)
	var path: IslandPath = _path("A", 4, _line_points())
	var before: PackedVector3Array = _stones(path)
	path.curve.set_point_position(3, Vector3(30, HEIGHT, 25))
	path.rebuild()
	assert_array(Array(_stones(path))).is_not_equal(Array(before))


func test_stones_sit_on_the_ground() -> void:
	new_test_terrain(HEIGHT)
	var path: IslandPath = _path("A", 4, _line_points())
	var stones: PackedVector3Array = _stones(path)
	assert_int(stones.size()).is_greater(10)
	var low: float = INF
	var high: float = -INF
	for at: Vector3 in stones:
		low = minf(low, at.y)
		high = maxf(high, at.y)
	assert_float(low).override_failure_message("low %f high %f" % [low, high]).is_greater(HEIGHT - 0.2)
	assert_float(high).override_failure_message("low %f high %f" % [low, high]).is_less(HEIGHT + 0.3)


func test_the_paths_are_found_by_group_and_asked_about_together() -> void:
	new_test_terrain(HEIGHT)
	_path("A", 4, _line_points())
	var near: Vector2 = IslandPaths.nearest(get_tree(), 14.0, 15.0)
	assert_float(near.x).is_between(1.0, 3.0)
	assert_float(near.y).is_equal_approx(HEIGHT, 0.05)
	assert_float(IslandPaths.nearest(get_tree(), 200.0, 200.0).x).is_greater(100.0)
	assert_int(IslandPaths.walked(get_tree(), 2.0).size()).is_equal(1)


func test_nearest_follows_a_moved_point() -> void:
	new_test_terrain(HEIGHT)
	var path: IslandPath = _path("A", 4, _line_points())
	var before: float = IslandPaths.nearest(get_tree(), 40.0, 40.0).x
	path.curve.set_point_position(3, Vector3(40, HEIGHT, 38))
	path.rebuild()
	assert_float(IslandPaths.nearest(get_tree(), 40.0, 40.0).x).is_less(before)


func test_fit_ground_carves_and_paints_the_corridor_and_leaves_the_rest() -> void:
	var terrain: Terrain3D = new_test_terrain(0.0)
	var points: Array[Vector3] = [Vector3(10, 3.0, 10), Vector3(22, 3.0, 10)]
	var path: IslandPath = _path("A", 4, points)
	var far: float = GroundSnap.height_at(terrain, 60.0, 60.0)
	var done: Dictionary = path.fit_now(terrain)
	assert_float(GroundSnap.height_at(terrain, 16.0, 10.0)).is_equal_approx(3.0, 0.1)
	assert_int(terrain.data.get_control_base_id(Vector3(16.0, 0.0, 10.0))).is_equal(IslandPath.EARTH)
	assert_float(GroundSnap.height_at(terrain, 60.0, 60.0)).is_equal(far)
	var before: Dictionary = done["before"]
	IslandCurve.restore(terrain.data, before)
	assert_float(GroundSnap.height_at(terrain, 16.0, 10.0)).is_equal_approx(0.0, 0.01)
	assert_int(terrain.data.get_control_base_id(Vector3(16.0, 0.0, 10.0))).is_equal(0)


func test_points_off_the_ground_are_reported() -> void:
	new_test_terrain(0.0)
	var points: Array[Vector3] = [Vector3(10, 3.0, 10), Vector3(22, 3.0, 10)]
	var path: IslandPath = _path("A", 4, points)
	assert_bool(" ".join(path._get_configuration_warnings()).contains("off the ground")).is_true()


func test_a_path_under_a_moved_parent_draws_its_stones_where_they_belong() -> void:
	new_test_terrain(HEIGHT)
	var parent: Node3D = auto_free(Node3D.new())
	add_child(parent)
	parent.position = Vector3(10.0, 0.0, 0.0)
	var path: IslandPath = auto_free(IslandPath.new())
	path.curve = Curve3D.new()
	for at: Vector3 in _line_points():
		path.curve.add_point(at - Vector3(10.0, 0.0, 0.0))
	parent.add_child(path)
	for child: Node in path.get_children(true):
		if child is PathStones:
			assert_vector((child as Node3D).global_position).is_equal(Vector3.ZERO)


func test_bench_keeps_the_seat_and_boot_space_clear_as_it_turns() -> void:
	var path: IslandPath = _path("Coast", 4, _line_points())
	var bench: Node3D = auto_free(Node3D.new())
	bench.position = Vector3(16.0, HEIGHT, 13.0)
	bench.rotation.y = 0.72
	add_child(bench)
	var benches: Array[Node] = [bench]
	for x: float in [-0.8, 0.8]:
		for z: float in [-0.15, 0.4, 0.86]:
			assert_bool(path._under_bench(bench.to_global(Vector3(x, 0.04, z)), benches)).is_true()
	var bank: Vector3 = bench.to_global(Vector3(0, 0, -0.65))
	assert_bool(path._under_bench(bank, benches)).is_false()
	assert_bool(path._under_bench(bench.position + Vector3.UP, benches)).is_false()
	bench.rotate_y(PI)
	assert_bool(path._under_bench(bank, benches)).is_true()


func test_verge_distance_matches_full_search_across_cell_edges() -> void:
	var cap: float = IslandGrass.FULL_VERGE
	assert_float(IslandPaths.capped_distance(get_tree(), 0.0, 0.0, cap)).is_equal(cap)
	new_test_terrain(HEIGHT)
	var path: IslandPath = _path("Verge", 17, [
		Vector3(-6.01, HEIGHT, -3.0), Vector3(3.01, HEIGHT, 0.0)])
	var tip: float = IslandPaths.capped_distance(get_tree(), 3.01, 0.0, cap)
	assert_float(tip).is_equal_approx(0.0, 0.00001)
	for pass_index: int in 2:
		for x: float in [-8.45, -6.01, -3.0, -0.01, 0.0, 3.0, 5.45, 12.0]:
			for z: float in [-5.45, -3.0, -0.1, 0.0, 2.4, 3.01]:
				var full: float = IslandPaths.nearest(get_tree(), x, z).x
				var clipped: float = IslandPaths.capped_distance(get_tree(), x, z, cap)
				assert_float(clipped).is_equal_approx(minf(full, cap), 0.00001)
		if pass_index == 0:
			path.curve.set_point_position(1, Vector3(-2.5, HEIGHT, 3.1))
			path.rebuild()
			assert_float(IslandPaths.capped_distance(get_tree(), 3.01, 0.0, cap)).is_equal(cap)


func test_verge_reaches_an_endpoint_with_its_midpoint_in_the_next_cell() -> void:
	new_test_terrain(HEIGHT)
	_path("Short", 4, [Vector3(-0.01, HEIGHT, 0), Vector3(0.23, HEIGHT, 0)])
	var found: float = IslandPaths.capped_distance(get_tree(), -2.455, 0, IslandGrass.FULL_VERGE)
	assert_float(found).is_equal_approx(2.445, 0.00001)
