extends GameTestSuite


class Ridge extends HomeSurvey:
	func _read_height(cell: Vector2i) -> float:
		return 6.0 if cell.x == 99 else 0.0


class Trail extends IslandPath:
	func _build() -> void:
		pass


func after_test() -> void:
	Game.dialogue.reset()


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
		home.visit(mark.global_position)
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
	# As a place you find for yourself, not one Nell has marked for you.
	var mark: MapLandmark = shop.get_node("MapLandmark") as MapLandmark
	var marked_when: StringName = mark.marked_when
	mark.marked_when = &""
	shop.position = Vector3(36.6, 1.6, 26.8)
	home.visit(Vector3(38, 1, 10))
	assert_int(HomeChart.landmarks(root, home).size()).is_equal(1)
	shop.position = Vector3(39.9, 13.85, 46.6)
	assert_int(HomeChart.landmarks(root, home).size()).is_zero()
	home.visit(Vector3(22, 10, 32))
	var places: Array[HomeChart.Place] = HomeChart.landmarks(root, home)
	assert_int(places.size()).is_equal(1)
	assert_vector(places[0].at).is_equal(HomeExploration.point(shop.position))
	assert_str(places[0].caption).is_equal(mark.display_name)
	assert_bool(places[0].told).is_false()
	# Nell's map has it from the start, and its name always written in (#862).
	mark.marked_when = marked_when
	Game.dialogue.set_flag(marked_when)
	home = HomeExploration.new()
	home.visit(Vector3(38, 1, 10))
	places = HomeChart.landmarks(root, home)
	assert_int(places.size()).is_equal(1)
	assert_bool(places[0].told).is_true()


func test_secret_entrance_requires_a_close_clear_visit_even_after_region_entry() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var root: Node = player.get_parent()
	var building: Node3D = Node3D.new()
	root.add_child(building)
	building.position.x = 6.0
	var mark: MapLandmark = MapLandmark.new()
	mark.discovery = MapLandmark.Discovery.APPROACH
	mark.discovery_radius = 2.0
	building.add_child(mark)
	var wall: StaticBody3D = static_box(Vector3(1, 5, 5), Vector3(3, 2, 0))
	root.add_child(wall)
	var runner: GdUnitSceneRunner = scene_runner(root)
	await physics_ticks(runner, 2)
	var home: HomeExploration = HomeExploration.new()
	var survey: HomeSurvey = HomeSurvey.new(null)
	survey.observe(player, home, 0.2)
	home.visit(mark.global_position)
	mark.discovery = MapLandmark.Discovery.REGION
	assert_bool(home.knows(mark)).is_true()
	mark.discovery = MapLandmark.Discovery.APPROACH
	mark.discovery_radius = 8.0
	survey.observe(player, home, 0.2)
	assert_bool(home.knows(mark)).is_false()
	wall.queue_free()
	await physics_ticks(runner, 3)
	mark.discovery_radius = 2.0
	survey.observe(player, home, 0.2)
	assert_int(HomeChart.landmarks(root, home).size()).is_zero()
	place_player_3d(runner, Vector3(5, 0, 0))
	await physics_ticks(runner, 2)
	survey.observe(player, home, 0.2)
	assert_bool(home.knows(mark)).is_true()
	var copy: HomeExploration = HomeExploration.new()
	copy.restore([], JSON.parse_string(JSON.stringify(home.discoveries())))
	assert_bool(copy.knows(mark)).is_true()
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


func test_relief_is_cached_and_fades_to_paper_only_offshore() -> void:
	var survey: Ridge = Ridge.new(null)
	var relief: Image = survey.relief()
	assert_float(relief.get_pixel(99, 48).r).is_equal_approx(0.2, 0.005)
	assert_float(relief.get_pixel(99, 48).g).is_equal(1.0)
	assert_float(relief.get_pixel(75, 48).g).is_zero()
	assert_object(survey.relief()).is_same(relief)


func test_a_place_somebody_marks_shows_before_youve_been() -> void:
	Game.dialogue.reset()
	var root: Node3D = Node3D.new()
	auto_free(root)
	var mark: MapLandmark = MapLandmark.new()
	mark.marked_when = &"home_bees_told"
	root.add_child(mark)
	mark.position = Vector3(21, 28, 99)
	var runner: GdUnitSceneRunner = scene_runner(root)
	await physics_ticks(runner, 1)
	var home: HomeExploration = HomeExploration.new()
	assert_int(HomeChart.landmarks(root, home).size()).is_zero()
	Game.dialogue.set_flag(&"home_bees_told")
	assert_bool(HomeChart.landmarks(root, home)[0].pointed_out).is_true()
	home.visit(mark.global_position)
	assert_bool(HomeChart.landmarks(root, home)[0].pointed_out).is_false()
	Game.dialogue.reset()
