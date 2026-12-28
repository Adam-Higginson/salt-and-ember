extends GameTestSuite
## Tests for the wind lines (#257): they spawn at a rate that follows the wind,
## blow the way it does, and don't appear in a calm.


func before_test() -> void:
	WindModel.reset_shared()


func after_test() -> void:
	WindModel.reset_shared()


func _streaks() -> WindStreaks:
	var lines: WindStreaks = WindStreaks.new()
	lines.seed_value = 5
	return auto_free(lines)


func test_no_lines_spawn_at_zero_wind() -> void:
	var lines: WindStreaks = _streaks()
	var wind: WindModel = WindModel.shared
	wind.set_target(0.0, 0.0)
	wind.advance(0.1)
	assert_float(lines.spawn_rate(wind)).is_equal(0.0)
	lines.spawn(Vector3.ZERO)
	assert_int(lines.count()).is_equal(0)


func test_spawn_rate_grows_with_the_wind_strength() -> void:
	var lines: WindStreaks = _streaks()
	var wind: WindModel = WindModel.new()
	var usual: float = lines.spawn_rate(wind)
	assert_float(usual).is_greater(0.0)
	wind.strength = 2.0
	assert_float(lines.spawn_rate(wind)).is_greater(usual * 2.0)
	wind.strength = 0.5
	assert_float(lines.spawn_rate(wind)).is_less(usual)


func test_spawn_rate_follows_the_density_setting() -> void:
	var lines: WindStreaks = _streaks()
	var wind: WindModel = WindModel.new()
	var before: float = lines.spawn_rate(wind)
	lines.density *= 2.0
	assert_float(lines.spawn_rate(wind)).is_equal_approx(before * 2.0, 0.0001)


func test_a_line_blows_along_the_wind_direction() -> void:
	var lines: WindStreaks = _streaks()
	WindModel.shared.base_angle = 2.0
	WindModel.shared.advance(0.0)
	lines.spawn(Vector3.ZERO)
	assert_int(lines.count()).is_equal(1)
	var streak: WindStreaks.Streak = lines.streaks()[0]
	var along: Vector3 = streak.node.transform.basis.x
	var wind_direction: Vector3 = WindModel.shared.direction3()
	assert_float(along.dot(wind_direction)).is_greater(0.999)
	assert_float(streak.velocity.normalized().dot(wind_direction)).is_greater(0.999)


func test_no_line_blows_through_a_room() -> void:
	var lines: WindStreaks = _streaks()
	add_child(lines)
	lines.set_process(false)
	var room: RoomFloor = RoomFloor.new()
	auto_free(room)
	room.size = Vector3(90.0, 60.0, 90.0)
	add_child(room)
	room.position.y = -30.0
	lines.spawn(Vector3.ZERO)
	assert_int(lines.count()).is_equal(0)
	lines.spawn(Vector3(300.0, 0.0, 0.0))
	assert_int(lines.count()).is_equal(1)


func test_a_stronger_wind_drifts_the_lines_faster() -> void:
	var lines: WindStreaks = _streaks()
	lines.spawn(Vector3.ZERO)
	var usual: float = lines.streaks()[0].velocity.length()
	WindModel.shared.strength = 2.5
	lines.spawn(Vector3.ZERO)
	assert_float(lines.streaks()[1].velocity.length()).is_greater(usual * 2.0)


func test_never_more_than_the_pool_at_once() -> void:
	var lines: WindStreaks = _streaks()
	for i: int in WindStreaks.MAX_STREAKS + 10:
		lines.spawn(Vector3.ZERO)
	assert_int(lines.count()).is_equal(WindStreaks.MAX_STREAKS)


func test_lines_fade_away_and_are_reused() -> void:
	var lines: WindStreaks = _streaks()
	lines.spawn(Vector3.ZERO)
	var node: MeshInstance3D = lines.streaks()[0].node
	for step: int in 10:
		lines._move(1.0)
	assert_int(lines.count()).is_equal(0)
	assert_bool(node.visible).is_false()
	lines.spawn(Vector3.ZERO)
	assert_object(lines.streaks()[0].node).is_same(node)


func test_spawns_over_time_in_a_running_scene() -> void:
	var lines: WindStreaks = _streaks()
	lines.density = 20.0
	var runner: GdUnitSceneRunner = scene_runner(lines)
	await physics_ticks(runner, 30)
	assert_int(lines.count()).is_greater(0)


func test_no_lines_over_time_in_a_calm() -> void:
	var lines: WindStreaks = _streaks()
	lines.density = 20.0
	WindModel.shared.set_target(0.0, 0.0)
	WindModel.shared.advance(0.1)
	var runner: GdUnitSceneRunner = scene_runner(lines)
	await physics_ticks(runner, 30)
	assert_int(lines.count()).is_equal(0)


func test_ribbon_runs_the_length_of_the_line_and_tapers_to_its_ends() -> void:
	var points: PackedVector3Array = WindStreaks.path_points(6.0, -1.0, 1.0, 0.2, 10)
	assert_int(points.size()).is_equal(11)
	assert_vector(points[0]).is_equal_approx(Vector3.ZERO, Vector3.ONE * 0.001)
	assert_vector(points[10]).is_equal_approx(Vector3(6.0, 0.0, 0.0), Vector3.ONE * 0.001)
	var mesh: ArrayMesh = WindStreaks.build_ribbon(6.0, -1.0, 1.0, 0.2, 10)
	assert_int(mesh.get_surface_count()).is_equal(1)


func test_a_curl_loops_up_and_comes_back_to_the_line() -> void:
	var points: PackedVector3Array = WindStreaks.path_points(8.0, 0.4, 1.2, 0.25, 40)
	var highest: float = 0.0
	for point: Vector3 in points:
		highest = maxf(highest, point.y)
	assert_float(highest).is_equal_approx(1.2, 0.1)
	assert_float(points[40].y).is_equal_approx(0.0, 0.001)
	assert_float(points[40].x).is_equal_approx(8.0, 0.001)
