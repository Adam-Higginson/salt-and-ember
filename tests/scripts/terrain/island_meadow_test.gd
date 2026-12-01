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
	for spot: IslandPlanner.Spot in meadow.spots:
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
	assert_array(two.scatter().map(func(s: IslandPlanner.Spot) -> Vector3: return s.position)) \
			.is_not_equal(one.spots.map(func(s: IslandPlanner.Spot) -> Vector3: return s.position))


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
	for spot: IslandPlanner.Spot in _meadow(terrain).spots:
		kinds[spot.kind] = true
	assert_int(kinds.size()).is_equal(4)
