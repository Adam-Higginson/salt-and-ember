extends GameTestSuite
## A room built out of sight maps onto its house on the island (#719): the
## map draws you there, facing the same way, and only while you're in the room.


func _rooms() -> Dictionary[String, Node3D]:
	var root: Node3D = Node3D.new()
	auto_free(root)
	var house: Marker3D = Marker3D.new()
	house.position = Vector3(-20.0, 15.0, 30.0)
	house.rotation.y = 0.6
	root.add_child(house)
	var room: MapInterior = MapInterior.new()
	room.position = Vector3(40.0, 300.0, 0.0)
	room.bounds = AABB(Vector3(-4, -1, -4), Vector3(8, 6, 8))
	root.add_child(room)
	var window: Marker3D = Marker3D.new()
	window.position = Vector3(-1.5, 1.5, -4.0)
	room.add_child(window)
	room.inside = window
	room.outside = house
	return {"root": root, "house": house, "room": room, "window": window}


func test_standing_in_the_room_maps_onto_the_house() -> void:
	var rooms: Dictionary[String, Node3D] = _rooms()
	var runner: GdUnitSceneRunner = scene_runner(rooms["root"])
	await physics_ticks(runner, 1)
	var tree: SceneTree = rooms["root"].get_tree()
	var window: Node3D = rooms["window"]
	var house: Node3D = rooms["house"]
	var island: Transform3D = MapInterior.island_transform(tree, window.global_position)
	assert_vector(island * window.global_position).is_equal_approx(house.global_position,
			Vector3.ONE * 0.01)
	# A step into the room from the window is a step into the house, turned with it.
	var step: Vector3 = window.global_position + Vector3(0.0, 0.0, 2.0)
	assert_vector(island * step).is_equal_approx(house.global_position
			+ house.global_basis * Vector3(0.0, 0.0, 2.0), Vector3.ONE * 0.01)
	assert_vector(island.basis * Vector3.FORWARD).is_equal_approx(
			house.global_basis * Vector3.FORWARD, Vector3.ONE * 0.01)


func test_outside_the_room_or_without_a_house_nothing_moves() -> void:
	var rooms: Dictionary[String, Node3D] = _rooms()
	var runner: GdUnitSceneRunner = scene_runner(rooms["root"])
	await physics_ticks(runner, 1)
	var tree: SceneTree = rooms["root"].get_tree()
	var room: MapInterior = rooms["room"] as MapInterior
	assert_bool(MapInterior.island_transform(tree, Vector3(40.0, 2.0, 0.0))
			.is_equal_approx(Transform3D.IDENTITY)).is_true()
	assert_bool(MapInterior.island_transform(tree, room.global_position + Vector3(6, 0, 0))
			.is_equal_approx(Transform3D.IDENTITY)).is_true()
	room.outside = null
	assert_bool(MapInterior.island_transform(tree, room.global_position)
			.is_equal_approx(Transform3D.IDENTITY)).is_true()
