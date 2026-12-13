extends GameTestSuite
## Keep the wall racks solid at shoulder height, with space to pass on the
## paths even when the stand-in walls sit farther out.

const ISLAND: String = "res://scenes/props/home/home_island.tscn"


func test_cottage_racks_stop_you_before_the_wall_and_leave_room_to_pass() -> void:
	var island: Node3D = (load(ISLAND) as PackedScene).instantiate() as Node3D
	auto_free(island)
	var runner: GdUnitSceneRunner = scene_runner(island)
	var garden: Node3D = island.get_node(^"Cottage2") as Node3D
	var mender: Node3D = island.get_node(^"Cottage3") as Node3D
	var porch: Node3D = island.get_node(^"Cottage4/DeliveryShelter") as Node3D
	var falls: Node3D = island.get_node(^"Cottage5") as Node3D
	# Exercise both wall positions even on machines without the private art.
	for painted: bool in [true, false, true]:
		for house: Node3D in [garden, mender, falls]:
			var model: ThirdPartyModel = house.get_node(^"Model") as ThirdPartyModel
			model.dressed.emit(painted)
		await physics_ticks(runner, 2)
		_check_stop(garden, -1.0, 3.19 if painted else 3.54)
		# The shallow net is inside the stone cottage's existing wall collider.
		_check_stop(mender, 1.0, 3.0 if painted else 3.26)
		_check_stop(falls, 1.0, 3.21 if painted else 3.49)
		_check_shelf(porch)


func test_supper_furniture_leaves_a_passage_beside_the_basket_shelf() -> void:
	var island: Node3D = (load(ISLAND) as PackedScene).instantiate() as Node3D
	auto_free(island)
	var runner: GdUnitSceneRunner = scene_runner(island)
	await physics_ticks(runner, 3)
	var space: PhysicsDirectSpaceState3D = island.get_world_3d().direct_space_state
	# Leave a player's width and 10 cm either side for the turn behind the porch.
	var shape: CapsuleShape3D = CapsuleShape3D.new()
	shape.radius = 0.5
	shape.height = 1.6
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	for z: float in [63.1, 63.4, 63.7, 64.0, 64.3]:
		query.transform = Transform3D(Basis.IDENTITY, Vector3(40.37, 17.27, z))
		assert_bool(space.intersect_shape(query).is_empty()).is_true()
	for at: Vector3 in [Vector3(39.56, 16.93, 63.77), Vector3(38.87, 17.02, 63.36)]:
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
				at + Vector3.UP, at)
		var hit: Dictionary = space.intersect_ray(ray)
		assert_bool(hit.is_empty()).is_false()
		if not hit.is_empty():
			assert_object(hit["collider"]).is_equal(
					island.get_node(^"Cottage4/SupperSetting/Frame"))


func _check_shelf(porch: Node3D) -> void:
	var space: PhysicsDirectSpaceState3D = porch.get_world_3d().direct_space_state
	# The front rail extends to 0.259 m. Leave room in front for the basket handoff.
	for across: float in [-0.375, 0.0, 0.375]:
		var start: Vector3 = porch.to_global(Vector3(across, 0.88, 1.0))
		var end: Vector3 = porch.to_global(Vector3(across, 0.88, 0.0))
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(start, end)
		var hit: Dictionary = space.intersect_ray(ray)
		assert_bool(hit.is_empty()).is_false()
		if not hit.is_empty():
			var point: Vector3 = hit["position"]
			assert_float(porch.to_local(point).z).is_between(0.259, 0.28)


func _check_stop(house: Node3D, side: float, edge: float) -> void:
	var space: PhysicsDirectSpaceState3D = house.get_world_3d().direct_space_state
	for along: float in [-0.45, 0.38, 1.15]:
		var start: Vector3 = house.to_global(Vector3(side * 4.1, -0.68, along))
		var end: Vector3 = house.to_global(Vector3(side * 2.9, -0.68, along))
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(start, end)
		var hit: Dictionary = space.intersect_ray(ray)
		assert_bool(hit.is_empty()).override_failure_message(
				"No solid rack at %s, %s" % [house.name, along]).is_false()
		if hit.is_empty():
			continue
		var point: Vector3 = hit["position"]
		assert_float(side * house.to_local(point).x).is_equal_approx(edge, 0.03)
