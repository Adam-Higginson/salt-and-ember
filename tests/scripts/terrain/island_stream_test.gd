extends GameTestSuite
## The editable stream (#330): water on the ground, the same every run, fords
## where a path crosses, and Fit ground digs and paints the bed.


func _down(_x: float, z: float) -> float:
	return 6.0 - z * 0.12


func _stream(points: Array[Vector2]) -> IslandStream:
	var stream: IslandStream = auto_free(IslandStream.new())
	stream.curve = Curve3D.new()
	for at: Vector2 in points:
		stream.curve.add_point(Vector3(at.x, 0.0, at.y))
	add_child(stream)
	return stream


func _run() -> Array[Vector2]:
	return [Vector2(30, 5), Vector2(32, 15), Vector2(29, 25), Vector2(31, 35)]


func test_the_water_is_laid_over_the_ground() -> void:
	var terrain: Terrain3D = new_test_terrain(0.0, _down)
	var stream: IslandStream = _stream(_run())
	assert_object(stream.water).is_not_null()
	assert_float(stream.water.run).is_greater(20.0)
	assert_float(stream.water.top).is_greater(stream.water.bottom - 0.001)
	assert_float(stream.water.top).is_less(GroundSnap.height_over(terrain, 30.0, 5.0) + 1.0)


## Anyone in it is wet to where the water is seen to be, pools and lifted mouth and all (#1210).
func test_it_says_how_high_it_is_drawn() -> void:
	new_test_terrain(0.0, _down)
	var water: StreamWater = _stream(_run()).water
	var ribbon: MeshInstance3D = water.get_node("Water") as MeshInstance3D
	var drawn: PackedVector3Array = ribbon.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var rows: int = drawn.size() / StreamWater.ACROSS
	for row: int in range(4, rows - 4, 7):
		var middle: Vector3 = drawn[row * StreamWater.ACROSS + StreamWater.ACROSS / 2]
		assert_float(water.level_at(middle)).is_equal_approx(middle.y, 0.03)
	assert_float(water.level_at(Vector3(60.0, 0.0, 15.0))).is_equal(-INF)


func test_it_is_the_same_every_run() -> void:
	new_test_terrain(0.0, _down)
	var one: IslandStream = _stream(_run())
	var two: IslandStream = _stream(_run())
	assert_float(one.water.run).is_equal(two.water.run)
	assert_int(one.water.stones).is_equal(two.water.stones)
	assert_int(one.water.falls).is_equal(two.water.falls)


func test_a_path_crossing_the_stream_gets_a_ford() -> void:
	new_test_terrain(0.0, _down)
	var path: IslandPath = auto_free(IslandPath.new())
	path.curve = Curve3D.new()
	path.curve.add_point(Vector3(20, 4.8, 15))
	path.curve.add_point(Vector3(44, 4.8, 15))
	add_child(path)
	var stream: IslandStream = _stream(_run())
	assert_int(stream.water.stepping_stones).is_greater(0)


func test_no_path_means_no_ford() -> void:
	new_test_terrain(0.0, _down)
	assert_int(_stream(_run()).water.stepping_stones).is_equal(0)


func test_rounding_cuts_the_corners() -> void:
	new_test_terrain(0.0, _down)
	var stream: IslandStream = _stream(_run())
	assert_int(stream.course().size()).is_greater(_run().size() * 3)
	stream.rounding_passes = 0
	assert_int(stream.course().size()).is_equal(_run().size())


func test_fit_ground_digs_and_paints_the_bed_and_leaves_the_banks() -> void:
	var terrain: Terrain3D = new_test_terrain(4.0)
	var stream: IslandStream = _stream(_run())
	var far: float = GroundSnap.height_at(terrain, 70.0, 70.0)
	stream.fit_now(terrain)
	assert_float(GroundSnap.height_at(terrain, 31.5, 15.0)).is_less(4.0 - stream.deep + 0.1)
	assert_int(terrain.data.get_control_base_id(Vector3(31.5, 0.0, 15.0))).is_equal(IslandStream.STREAM_BED)
	assert_float(GroundSnap.height_at(terrain, 70.0, 70.0)).is_equal(far)


func test_fitting_again_digs_no_deeper() -> void:
	var terrain: Terrain3D = new_test_terrain(4.0)
	var stream: IslandStream = _stream(_run())
	stream.fit_now(terrain)
	var once: float = GroundSnap.height_at(terrain, 31.5, 15.0)
	stream.fit_now(terrain)
	assert_float(GroundSnap.height_at(terrain, 31.5, 15.0)).is_equal_approx(once, 0.02)


func test_a_moved_curve_draws_where_it_is_not_twice_over() -> void:
	new_test_terrain(0.0, _down)
	var stream: IslandStream = _stream(_run())
	var plain: float = stream.water.top
	stream.position = Vector3(0.0, 0.0, 0.0)
	assert_float(plain).is_equal(stream.water.top)


func test_one_ledge_has_one_landing_even_with_a_long_level_pool() -> void:
	var water: StreamWater = auto_free(StreamWater.new())
	water.course = PackedVector2Array([Vector2.ZERO, Vector2(0, 12)])
	water.ground = func(_x: float, z: float) -> float:
		return 8.0 if z < 4.0 else 3.0
	water.build(IslandPath.STONE_MATERIAL)
	assert_int(water.falls).is_equal(1)
	assert_int(water.find_children("Fall*", "Waterfall", false, false).size()).is_equal(1)
	assert_float(water.top - water.bottom).is_equal_approx(5.0, 0.001)


func test_last_drop_reaches_the_sea() -> void:
	var water: StreamWater = auto_free(StreamWater.new())
	water.course = PackedVector2Array([Vector2.ZERO, Vector2(0, 10)])
	water.ground = func(_x: float, z: float) -> float:
		return 4.0 if z < 6.0 else -0.2
	water.build(IslandPath.STONE_MATERIAL)
	assert_int(water.falls).is_equal(1)
	assert_float(water.bottom).is_less(0.1)
	assert_float(water.run).is_greater(6.0)


func _ledge(foot_height: float) -> StreamWater:
	var water: StreamWater = auto_free(StreamWater.new())
	water.course = PackedVector2Array([Vector2.ZERO, Vector2(0, 12)])
	water.ground = func(_x: float, z: float) -> float:
		return 8.0 if z < 4.0 else foot_height
	water.build(IslandPath.STONE_MATERIAL)
	return water


func test_a_fall_lands_on_its_pool() -> void:
	var water: StreamWater = _ledge(3.0)
	var fall: Waterfall = water.find_children("Fall*", "Waterfall", false, false)[0] as Waterfall
	assert_float(fall.height).is_equal_approx(5.0, 0.001)
	assert_float(fall.foot().y).is_equal_approx(water.bottom, 0.001)


func test_a_step_too_low_to_leave_the_rock_is_not_a_waterfall() -> void:
	var water: StreamWater = _ledge(7.6)
	assert_int(water.falls).is_equal(1)
	assert_array(water.find_children("Fall*", "Waterfall", false, false)).is_empty()


func test_a_taller_fall_throws_up_more() -> void:
	var low: Waterfall = _ledge(7.0).find_children("Fall*", "Waterfall", false, false)[0] as Waterfall
	var tall: Waterfall = _ledge(3.0).find_children("Fall*", "Waterfall", false, false)[0] as Waterfall
	for part: String in ["Mist", "Drops"]:
		var few: MultiMeshInstance3D = low.get_node(part) as MultiMeshInstance3D
		var many: MultiMeshInstance3D = tall.get_node(part) as MultiMeshInstance3D
		assert_int(many.multimesh.instance_count).is_greater(few.multimesh.instance_count)


func test_a_pool_stops_where_the_ground_falls_away_beside_it() -> void:
	var water: StreamWater = auto_free(StreamWater.new())
	water.course = PackedVector2Array([Vector2.ZERO, Vector2(0, 12)])
	water.ground = func(x: float, _z: float) -> float:
		return 5.0 if x < 0.7 else 1.0
	water.build(IslandPath.STONE_MATERIAL)
	var laid: AABB = (water.get_node("Water") as MeshInstance3D).get_aabb()
	# None of it hangs down the drop, and the bank on the other side is as wide as ever.
	assert_float(laid.position.y).is_greater(4.5)
	assert_float(-laid.position.x).is_greater(laid.end.x)
	# And stones reach from the water down to the ground below.
	assert_float(water.dam_foot).is_less(1.8)


func test_no_grass_grows_in_the_water() -> void:
	new_test_terrain(0.0, _down)
	var stream: IslandStream = _stream(_run())
	var bare: Array[Node] = stream.water.find_children("Bare*", "GrassClearing", false, false)
	var kept_off: Callable = func(at: Vector2) -> bool:
		return bare.any(func(node: Node) -> bool: return (node as GrassClearing).weight_at(at) > 0.9)
	var line: PackedVector2Array = stream.course()
	for i: int in range(2, line.size() - 2):
		assert_bool(kept_off.call(line[i])).is_true()
	assert_bool(kept_off.call(Vector2(45, 15))).is_false()


func test_a_taller_fall_is_louder_and_heard_from_further() -> void:
	var low: WaterSound = _ledge(7.0).get_node("Fall1Sound") as WaterSound
	var tall: WaterSound = _ledge(3.0).get_node("Fall1Sound") as WaterSound
	assert_float(tall.full_db).is_greater(low.full_db)
	assert_float(tall.max_distance).is_greater(low.max_distance)
	# And deeper.
	assert_float(tall.pitch_scale).is_less(low.pitch_scale)


func test_a_step_too_low_for_a_waterfall_makes_no_sound_of_its_own() -> void:
	assert_array(_ledge(7.6).find_children("Fall*Sound", "", false, false)).is_empty()


func test_the_running_water_is_heard_from_the_nearest_place_on_it() -> void:
	var running: WaterSound = auto_free(WaterSound.new())
	running.follow(PackedVector3Array([Vector3.ZERO, Vector3(0, 0, 5), Vector3(0, 0, 10)]),
			PackedFloat32Array([0.0, 0.0, 0.0]), 0.0)
	assert_int(running.nearest(Vector3(4, 1, 6))).is_equal(1)
	assert_int(running.nearest(Vector3(0, 0, 40))).is_equal(2)


func test_a_fall_is_heard_from_where_it_lands() -> void:
	var water: StreamWater = _ledge(3.0)
	var fall: Waterfall = water.get_node("Fall1") as Waterfall
	var heard: WaterSound = water.get_node("Fall1Sound") as WaterSound
	assert_vector(heard.position).is_equal_approx(fall.foot(), Vector3.ONE * 0.001)


func test_a_near_silent_place_hushes_the_falls_as_well() -> void:
	var heard: WaterSound = auto_free(WaterSound.new())
	heard.fall(5.0, 0.0)
	add_child(heard)
	assert_float(heard.left_by_the_zones()).is_equal_approx(1.0, 0.001)
	var zone: AmbienceZone = auto_free(AmbienceZone.new())
	zone.silence = 1.0
	add_child(zone)
	zone.set_process(false)
	zone.weight = 1.0
	assert_float(heard.left_by_the_zones()).is_less(0.1)
