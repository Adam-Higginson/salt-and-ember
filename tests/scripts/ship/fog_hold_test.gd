extends GameTestSuite
## Tests for what keeps the fog off: a light holds it as far as it reaches, the
## fog closes in again when the light fails, and the edge of thick fog slows you
## going in and never coming out.


func test_a_light_holds_the_fog_as_far_as_it_reaches() -> void:
	var hold: FogHold = _new_hold()
	var lamp: Node3D = _new_lamp(Vector3(10, 0, 0))
	hold.add(lamp, func() -> float: return 4.0)

	assert_bool(hold.holds(Vector3(13, 0, 0))).is_true()
	assert_bool(hold.holds(Vector3(15, 0, 0))).is_false()


func test_it_closes_in_when_the_light_fails() -> void:
	var hold: FogHold = _new_hold()
	var runner: GdUnitSceneRunner = scene_runner(hold)
	var reach: Array[float] = [4.0]
	hold.add(_new_lamp(Vector3.ZERO), func() -> float: return reach[0])
	reach[0] = 0.0
	hold.closes_in = 100.0
	await physics_ticks(runner, 20)

	assert_bool(hold.holds(Vector3(1, 0, 0))).is_false()
	assert_int(hold.pockets().size()).is_equal(0)


func test_the_fog_is_given_the_widest_lights_when_there_are_too_many() -> void:
	var hold: FogHold = _new_hold()
	for i: int in FogHold.MOST + 2:
		hold.add(_new_lamp(Vector3(i * 50.0, 0, 0)), func() -> float: return 1.0 + i)

	var held: PackedVector4Array = hold.pockets()
	assert_int(held.size()).is_equal(FogHold.MOST)
	assert_float(held[0].w).is_equal(float(FogHold.MOST + 2))


func test_a_light_thats_gone_holds_nothing() -> void:
	var hold: FogHold = _new_hold()
	var lamp: Node3D = _new_lamp(Vector3.ZERO)
	hold.add(lamp, func() -> float: return 4.0)
	hold.forget(lamp)

	assert_bool(hold.holds(Vector3.ZERO)).is_false()


func test_thin_fog_lets_you_by_and_thick_fog_counts_how_far_in_you_are() -> void:
	var edge: FogEdge = FogEdge.new()
	add_child(edge)
	auto_free(edge)
	edge.thickness = 0.0
	assert_float(edge.how_far_in(Vector3(0, 0, -2))).is_equal(0.0)

	edge.thickness = 1.0
	assert_float(edge.how_far_in(Vector3(0, 0, -2))).is_equal_approx(2.0, 0.01)
	assert_float(edge.how_far_in(Vector3(0, 0, 2))).is_equal(0.0)


func _new_hold() -> FogHold:
	var hold: FogHold = FogHold.new()
	add_child(hold)
	auto_free(hold)
	return hold


func _new_lamp(at: Vector3) -> Node3D:
	var lamp: Node3D = Node3D.new()
	add_child(lamp)
	auto_free(lamp)
	lamp.global_position = at
	return lamp
