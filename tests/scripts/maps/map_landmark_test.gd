extends GameTestSuite


class Ridge extends HomeSurvey:
	func _read_height(cell: Vector2i) -> float:
		return 6.0 if cell.x == 99 else 0.0


class Trail extends IslandPath:
	func _build() -> void:
		pass


func test_a_ridge_hides_the_ground_beyond_it() -> void:
	var home: HomeExploration = HomeExploration.new()
	home.visit(Vector3.ZERO, Ridge.new(null))
	assert_float(home.wash().get_pixel(99, 48).r).is_equal(1.0)
	assert_float(home.wash().get_pixel(101, 48).r).is_zero()
	var restored: HomeExploration = HomeExploration.new()
	restored.restore(home.save(), JSON.parse_string(JSON.stringify(home.discoveries())))
	assert_float(restored.wash().get_pixel(101, 48).r).is_zero()
	assert_float(home.turn_page().get_pixel(99, 48).r).is_zero()
	assert_float(home.turn_page().get_pixel(99, 48).r).is_equal(1.0)


func test_duplicating_turning_renaming_hiding_and_removing_a_cottage() -> void:
	var root: Node3D = Node3D.new()
	auto_free(root)
	var cottage: Node3D = (load("res://scenes/props/home/cottage.tscn")
			as PackedScene).instantiate() as Node3D
	root.add_child(cottage)
	var copy: Node3D = cottage.duplicate() as Node3D
	copy.position.x = 6.0
	copy.rotation.y = 0.5
	root.add_child(copy)
	var runner: GdUnitSceneRunner = scene_runner(root)
	await physics_ticks(runner, 2)
	var home: HomeExploration = HomeExploration.new()
	for building: Node3D in [cottage, copy]:
		var mark: MapLandmark = building.get_node("MapLandmark") as MapLandmark
		mark.display_name = "A cottage"
		home.discover(mark, 2)
	var places: Array[HomeChart.Place] = HomeChart.landmarks(root, home)
	assert_int(places.size()).is_equal(2)
	assert_float(places[1].angle).is_equal_approx(-0.5, 0.01)
	cottage.hide()
	copy.name = "SeaView"
	var second: MapLandmark = copy.get_node("MapLandmark") as MapLandmark
	second.display_name = ""
	places = HomeChart.landmarks(root, home)
	assert_int(places.size()).is_equal(1)
	assert_str(places[0].caption).is_equal("Sea View")
	copy.queue_free()
	assert_int(HomeChart.landmarks(root, home).size()).is_zero()


func test_the_store_follows_its_own_scene_across_the_shop_clearing_move() -> void:
	var root: Node3D = Node3D.new()
	auto_free(root)
	var shop: Node3D = (load("res://scenes/prototype/shops/home_shops.tscn")
			as PackedScene).instantiate() as Node3D
	root.add_child(shop)
	var runner: GdUnitSceneRunner = scene_runner(root)
	await physics_ticks(runner, 2)
	var home: HomeExploration = HomeExploration.new()
	var mark: MapLandmark = shop.get_node("MapLandmark") as MapLandmark
	shop.position = Vector3(36.6, 1.6, 26.8)
	home.discover(mark, 2)
	for at: Vector3 in [shop.position, Vector3(39.9, 13.85, 46.6)]:
		home.visit(at)
		shop.position = at
		var places: Array[HomeChart.Place] = HomeChart.landmarks(root, home)
		assert_int(places.size()).is_equal(1)
		assert_vector(places[0].at).is_equal(HomeExploration.point(at))
		assert_str(places[0].caption).is_equal("General Store")


func test_sight_requires_a_clear_view_and_an_entrance_needs_a_visit() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var root: Node = player.get_parent()
	var building: Node3D = Node3D.new()
	root.add_child(building)
	building.position.x = 12.0
	var mark: MapLandmark = MapLandmark.new()
	building.add_child(mark)
	var wall: StaticBody3D = static_box(Vector3(1, 5, 5), Vector3(3, 2, 0))
	root.add_child(wall)
	var runner: GdUnitSceneRunner = scene_runner(root)
	await physics_ticks(runner, 2)
	var home: HomeExploration = HomeExploration.new()
	var survey: HomeSurvey = HomeSurvey.new(null)
	survey.observe(player, home, 0.2)
	assert_int(home.knowledge(mark)).is_zero()
	wall.queue_free()
	await physics_ticks(runner, 3)
	survey.observe(player, home, 0.2)
	assert_int(home.knowledge(mark)).is_equal(1)
	assert_str(HomeChart.landmarks(root, home)[0].caption).is_empty()
	mark.discovery = MapLandmark.Discovery.APPROACH
	mark.discovery_radius = 2.0
	assert_int(HomeChart.landmarks(root, home).size()).is_zero()
	place_player_3d(runner, Vector3(11, 0, 0))
	await physics_ticks(runner, 2)
	survey.observe(player, home, 0.2)
	assert_int(home.knowledge(mark)).is_equal(2)
	var copy: HomeExploration = HomeExploration.new()
	copy.restore(home.save(), JSON.parse_string(JSON.stringify(home.discoveries())))
	assert_int(copy.knowledge(mark)).is_equal(2)
	mark.discovery = MapLandmark.Discovery.HIDDEN
	assert_int(HomeChart.landmarks(root, copy).size()).is_zero()


func test_moving_the_path_parent_clears_the_old_line_and_caches_the_new_one() -> void:
	var root: Node3D = Node3D.new()
	auto_free(root)
	var trail: Trail = Trail.new()
	trail.curve = Curve3D.new()
	trail.curve.add_point(Vector3.ZERO)
	trail.curve.add_point(Vector3(6, 0, 0))
	root.add_child(trail)
	var runner: GdUnitSceneRunner = scene_runner(root)
	await physics_ticks(runner, 2)
	var lines: ChartLines = ChartLines.new()
	assert_float(lines.sheet(root).get_pixel(99, 48).r).is_greater(0.5)
	root.position.z = 10
	var moved: Image = lines.sheet(root)
	assert_float(moved.get_pixel(99, 48).r).is_zero()
	assert_float(moved.get_pixel(99, 58).r).is_greater(0.5)
	assert_object(lines.sheet(root)).is_same(moved)
	trail.hide()
	assert_float(lines.sheet(root).get_pixel(99, 58).r).is_zero()


func test_projecting_sea_level_a_slope_and_the_edge_of_the_page() -> void:
	var size: int = HomeExploration.SIDE
	var grid: Image = Image.create_empty(size, size, false, Image.FORMAT_RF)
	var shore: Vector2 = HomeChart.project_over(grid, Vector2(4, 10))
	assert_float(shore.y).is_equal_approx(10 * cos(HomeChart.TILT), 0.001)
	grid.set_pixel(4, 10, Color(0.08, 0, 0))
	grid.set_pixel(5, 10, Color(0.88, 0, 0))
	var slope: Vector2 = HomeChart.project_over(grid, Vector2(4.5, 10))
	assert_float(slope.x).is_equal(4.5)
	assert_float(slope.y).is_equal_approx(shore.y - 20 * HomeChart.LIFT * sin(HomeChart.TILT), 0.001)
	var edge: Vector2 = HomeChart.project_over(grid, Vector2(size - 1, size - 1))
	assert_float(edge.y).is_equal_approx((size - 1) * cos(HomeChart.TILT), 0.001)


func test_the_mesh_continues_past_the_last_ink_without_revealing_more_ground() -> void:
	var survey: Ridge = Ridge.new(null)
	var mask: Image = Image.create_empty(HomeExploration.SIDE, HomeExploration.SIDE,
			false, Image.FORMAT_R8)
	mask.set_pixel(98, 48, Color.WHITE)
	var relief: Image = survey.relief(mask)
	assert_float(relief.get_pixel(99, 48).r).is_equal_approx(0.2, 0.005)
	assert_float(mask.get_pixel(99, 48).r).is_zero()
