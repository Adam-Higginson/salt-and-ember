extends GameTestSuite
## A built floor over the sea is land on the local map (#735): at the
## floor's own height, paved, walled where it meets the water, and redrawn
## when the floor moves or changes.

const PROMENADE: String = "res://scenes/prototype/shops/promenade.tscn"


func _quay() -> Dictionary[String, Node3D]:
	var root: Node3D = Node3D.new()
	auto_free(root)
	var deck: CSGPolygon3D = CSGPolygon3D.new()
	deck.position = Vector3(10.0, 2.0, 20.0)
	deck.rotation = Vector3(-PI / 2.0, 0.4, 0.0)
	deck.depth = 3.0
	deck.polygon = PackedVector2Array([Vector2(-4, -3), Vector2(4, -3), Vector2(4, 3),
			Vector2(-4, 3)])
	root.add_child(deck)
	var ground: MapGround = MapGround.new()
	deck.add_child(ground)
	return {"root": root, "deck": deck, "ground": ground}


func _cell(world: Vector3) -> Vector2i:
	return Vector2i(HomeExploration.point(world).round())


func _metres(relief: Image, world: Vector3) -> float:
	return relief.get_pixelv(_cell(world)).r * 50.0 - 4.0


func after_test() -> void:
	Game.dialogue.reset()


func test_a_floor_over_the_sea_surveys_as_land_at_its_height() -> void:
	var quay: Dictionary[String, Node3D] = _quay()
	var runner: GdUnitSceneRunner = scene_runner(quay["root"])
	await physics_ticks(runner, 1)
	var deck: CSGPolygon3D = quay["deck"] as CSGPolygon3D
	var survey: HomeSurvey = HomeSurvey.new(null)
	var relief: Image = survey.relief(quay["root"])
	assert_float(_metres(relief, deck.global_position)).is_equal_approx(2.0, 0.2)
	# The shape is turned, so a corner of the unturned outline would miss.
	var corner: Vector3 = deck.global_transform * Vector3(2.8, 1.8, 0.0)
	assert_float(_metres(relief, corner)).is_equal_approx(2.0, 0.2)
	var beyond: Vector3 = deck.global_transform * Vector3(6.0, 0.0, 0.0)
	assert_float(_metres(relief, beyond)).is_less(0.0)
	assert_object(survey.relief(quay["root"])).is_same(relief)
	var was: Vector3 = deck.global_position
	deck.position.x += 30.0
	var moved: Image = survey.relief(quay["root"])
	assert_float(_metres(moved, was)).is_less(0.0)
	assert_float(_metres(moved, deck.global_position)).is_equal_approx(2.0, 0.2)
	assert_float(_metres(survey.relief(), deck.global_position)).is_less(0.0)


func test_the_floor_is_paved_and_walled_where_it_meets_the_water() -> void:
	var quay: Dictionary[String, Node3D] = _quay()
	var runner: GdUnitSceneRunner = scene_runner(quay["root"])
	await physics_ticks(runner, 1)
	var deck: CSGPolygon3D = quay["deck"] as CSGPolygon3D
	var ground: MapGround = quay["ground"] as MapGround
	var middle: Vector2i = _cell(deck.global_position)
	var edge: Vector2i = _cell(deck.global_transform * Vector3(4.0, 0.0, 0.0))
	var lines: ChartLines = ChartLines.new()
	var sheet: Image = lines.sheet(quay["root"])
	assert_float(sheet.get_pixelv(middle).a).is_greater(0.9)
	assert_float(sheet.get_pixelv(middle).b).is_zero()
	# With no terrain every side is open water.
	assert_float(sheet.get_pixelv(edge).b).is_greater(0.5)
	ground.walled = false
	assert_float(lines.sheet(quay["root"]).get_pixelv(edge).b).is_zero()
	ground.paved = false
	assert_float(lines.sheet(quay["root"]).get_pixelv(middle).a).is_zero()
	ground.paved = true
	deck.hide()
	assert_float(lines.sheet(quay["root"]).get_pixelv(middle).a).is_zero()


func test_the_promenade_is_land_and_its_fish_house_shows_once() -> void:
	var root: Node3D = Node3D.new()
	auto_free(root)
	root.add_child((load(PROMENADE) as PackedScene).instantiate())
	var runner: GdUnitSceneRunner = scene_runner(root)
	await physics_ticks(runner, 2)
	var grounds: Array[MapGround] = MapGround.under(root)
	assert_array(grounds).is_not_empty()
	var relief: Image = HomeSurvey.new(null).relief(root)
	for ground: MapGround in grounds:
		var cells: Array[Vector2i] = HomeSurvey.cells_inside(ground.outline())
		assert_array(cells).is_not_empty()
		for cell: Vector2i in cells:
			assert_float(relief.get_pixelv(cell).r * 50.0 - 4.0) \
					.override_failure_message("A built floor is sea on the map at %s." % cell) \
					.is_equal_approx(ground.height(), 0.2)
	# Tom's model hides the stand-in cottage when the art is there; either
	# way Nell's map marks the Fish House exactly once.
	Game.dialogue.set_flag(&"home_island_map")
	var known: HomeExploration = HomeExploration.new()
	known.restore([], {"regions": HomeExploration.REGIONS.anchors.keys(), "doors": []})
	var fish_houses: int = 0
	for place: HomeChart.Place in HomeChart.landmarks(root, known):
		if place.caption.ends_with("Fish House"):
			fish_houses += 1
	assert_int(fish_houses).is_equal(1)
