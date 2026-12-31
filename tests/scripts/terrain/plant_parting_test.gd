extends GameTestSuite
## Plants parting round somebody's legs (#1154).


func test_a_plant_springs_back_to_rest() -> void:
	assert_float(PlantParting.spring(0.0)).is_equal_approx(1.0, 0.001)
	assert_float(PlantParting.spring(PlantParting.SETTLES)).is_equal_approx(0.0, 0.001)


func test_it_pushes_from_the_feet_and_forgets_where_they_were() -> void:
	var parting: PlantParting = auto_free(PlantParting.new())
	for i: int in 200:
		parting.step(0.02, Vector3(i * 0.1, 0, 0))
	var at: Vector3 = Vector3(19.9, 0, 0)
	var spots: PackedVector4Array = parting.treads(at)
	assert_int(spots.size()).is_equal(PlantParting.SPOTS)
	assert_vector(Vector3(spots[0].x, spots[0].y, spots[0].z)).is_equal(at)
	assert_float(spots[0].w).is_equal(1.0)
	for i: int in 200:
		parting.step(0.02, Vector3(100, 0, 0))
	for spot: Vector4 in parting.treads(Vector3(100, 0, 0)):
		assert_bool(spot.w == 0.0 or spot.x == 100.0).is_true()


func test_leaves_are_only_heard_where_something_grows() -> void:
	var parting: PlantParting = auto_free(PlantParting.new())
	parting.plant(Vector3(3, 0, 3))
	assert_bool(parting.is_leafy(Vector3(3, 0.2, 3))).is_true()
	assert_bool(parting.is_leafy(Vector3(9, 0, 9))).is_false()
