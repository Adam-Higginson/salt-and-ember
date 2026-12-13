extends GameTestSuite
## The meadow (#330): plants grow only on ground painted meadow, the same
## every run, thicker when asked.


func _painted(terrain: Terrain3D, box: Rect2) -> void:
	for at: Vector2 in IslandCurve.vertices_in(terrain, box):
		IslandCurve.paint(terrain.data, at.x, at.y, IslandGrass.MEADOW)


func _meadow(terrain: Terrain3D) -> IslandMeadow:
	var meadow: IslandMeadow = auto_free(IslandMeadow.new())
	meadow.terrain = terrain
	meadow.area = Rect2(0.0, 0.0, 60.0, 60.0)
	meadow.per_square_metre = 0.5
	add_child(meadow)
	return meadow


func test_plants_grow_only_on_painted_meadow() -> void:
	var terrain: Terrain3D = new_test_terrain(3.0)
	var box: Rect2 = Rect2(10.0, 10.0, 12.0, 12.0)
	_painted(terrain, box)
	var meadow: IslandMeadow = _meadow(terrain)
	assert_int(meadow.spots.size()).is_greater(20)
	for spot: IslandSpot in meadow.spots:
		assert_bool(box.grow(0.6).has_point(Vector2(spot.position.x, spot.position.z))).is_true()
		assert_float(spot.position.y).is_equal_approx(3.0, 0.01)


func test_no_meadow_no_plants() -> void:
	assert_int(_meadow(new_test_terrain(3.0)).spots.size()).is_equal(0)


func test_the_same_seed_grows_the_same_plants() -> void:
	var terrain: Terrain3D = new_test_terrain(3.0)
	_painted(terrain, Rect2(10.0, 10.0, 12.0, 12.0))
	var one: IslandMeadow = _meadow(terrain)
	var two: IslandMeadow = _meadow(terrain)
	assert_int(one.spots.size()).is_equal(two.spots.size())
	for i: int in one.spots.size():
		assert_vector(one.spots[i].position).is_equal(two.spots[i].position)
	two.seed_value = 5
	assert_array(two.scatter().map(func(s: IslandSpot) -> Vector3: return s.position)) \
			.is_not_equal(one.spots.map(func(s: IslandSpot) -> Vector3: return s.position))


func test_a_denser_meadow_grows_more() -> void:
	var terrain: Terrain3D = new_test_terrain(3.0)
	_painted(terrain, Rect2(10.0, 10.0, 12.0, 12.0))
	var meadow: IslandMeadow = _meadow(terrain)
	var sparse: int = meadow.spots.size()
	meadow.per_square_metre = 1.0
	assert_int(meadow.scatter().size()).is_greater(sparse)


func test_all_four_kinds_grow() -> void:
	var terrain: Terrain3D = new_test_terrain(3.0)
	_painted(terrain, Rect2(5.0, 5.0, 50.0, 50.0))
	var kinds: Dictionary[int, bool] = {}
	for spot: IslandSpot in _meadow(terrain).spots:
		kinds[spot.kind] = true
	assert_int(kinds.size()).is_equal(4)


func test_tall_grass_follows_the_verge_without_moving_the_wildflowers() -> void:
	var terrain: Terrain3D = new_test_terrain(3.0)
	_painted(terrain, Rect2(5.0, 5.0, 50.0, 50.0))
	var meadow: IslandMeadow = _meadow(terrain)
	var original: Dictionary[Vector3, float] = {}
	for spot: IslandSpot in meadow.spots:
		original[spot.position] = spot.size
	var path: IslandPath = auto_free(IslandPath.new())
	path.curve = Curve3D.new()
	path.curve.add_point(Vector3(6.0, 3.0, 30.0))
	path.curve.add_point(Vector3(54.0, 3.0, 30.0))
	add_child(path)
	var trimmed: int = 0
	var wild: int = 0
	for spot: IslandSpot in meadow.scatter():
		var at: Vector3 = spot.position
		var distance: float = IslandPaths.nearest(get_tree(), at.x, at.z).x
		if spot.kind == IslandSpot.Kind.GRASS and distance < 2.2:
			assert_float(spot.size).is_less(original[at] * 0.55)
			trimmed += 1
		elif spot.kind != IslandSpot.Kind.GRASS or distance > 4.0:
			assert_float(spot.size).is_equal_approx(original[at], 0.001)
			wild += 1
	assert_int(trimmed).is_greater(0)
	assert_int(wild).is_greater(0)
