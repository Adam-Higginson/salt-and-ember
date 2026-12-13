extends GameTestSuite
## Tests for the far sailing ships on the opening shot's horizon (FarShip).


func _ship() -> FarShip:
	var ship: FarShip = FarShip.new()
	add_child(ship)
	auto_free(ship)
	return ship


func test_it_builds_a_hull_masts_sails_and_a_pennant() -> void:
	var ship: FarShip = _ship()
	var body: Node = ship.get_node(^"Body")
	assert_object(body.get_node_or_null(^"Hull")).is_not_null()
	for index: int in 3:
		assert_object(body.get_node_or_null(NodePath("Mast%d" % index))).is_not_null()
		assert_object(body.get_node_or_null(NodePath("Sail%dLow" % index))).is_not_null()
		assert_object(body.get_node_or_null(NodePath("Sail%dHigh" % index))).is_not_null()
	assert_object(body.get_node_or_null(^"Pennant")).is_not_null()


func test_fewer_masts_means_fewer_sails() -> void:
	var ship: FarShip = FarShip.new()
	ship.masts = 2
	add_child(ship)
	auto_free(ship)
	var body: Node = ship.get_node(^"Body")
	assert_object(body.get_node_or_null(^"Mast0")).is_null()
	assert_object(body.get_node_or_null(^"Mast1")).is_not_null()
	assert_object(body.get_node_or_null(^"Mast2")).is_not_null()


func test_a_ship_can_stand_out_of_the_fog() -> void:
	var ship: FarShip = _ship()
	ship.through_fog = true
	for child: Node in ship.get_node(^"Body").get_children():
		var piece: MeshInstance3D = child as MeshInstance3D
		if piece == null:
			continue
		for surface: int in piece.mesh.get_surface_count():
			var worn: Material = piece.get_active_material(surface)
			if worn is BaseMaterial3D:
				assert_bool((worn as BaseMaterial3D).disable_fog).is_true()
			else:
				var cloth: Shader = (worn as ShaderMaterial).shader
				assert_bool(cloth.code.contains("fog_disabled")).is_true()


func test_the_heading_is_a_compass_bearing() -> void:
	var ship: FarShip = _ship()
	ship.heading_degrees = 0.0
	assert_vector(ship.heading_vector()).is_equal_approx(Vector3(0.0, 0.0, -1.0), Vector3.ONE * 0.001)
	ship.heading_degrees = 90.0
	assert_vector(ship.heading_vector()).is_equal_approx(Vector3(1.0, 0.0, 0.0), Vector3.ONE * 0.001)


func test_it_sails_along_its_heading_at_its_speed() -> void:
	var ship: FarShip = _ship()
	ship.heading_degrees = 90.0
	ship.speed = 0.5
	var start: Vector3 = ship.position
	ship.advance(10.0)
	assert_float(ship.position.x - start.x).is_equal_approx(5.0, 0.01)
	assert_float(ship.position.z - start.z).is_equal_approx(0.0, 0.01)


func test_it_rocks_within_its_limit_and_never_leaves_the_sea() -> void:
	var ship: FarShip = _ship()
	ship.speed = 0.0
	var body: Node3D = ship.get_node(^"Body") as Node3D
	var limit: float = deg_to_rad(ship.rock_degrees) + 0.001
	for step: int in 200:
		ship.advance(0.1)
		assert_float(absf(body.rotation.z)).is_less(limit)
		assert_float(absf(body.position.y)).is_less(ship.bob_metres + 0.001)
