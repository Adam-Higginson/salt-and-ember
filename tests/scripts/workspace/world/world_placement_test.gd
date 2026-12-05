extends GameTestSuite
## Where something added from the World area goes.


func test_it_goes_where_the_view_meets_something_solid() -> void:
	var spot: Vector3 = WorldPlacement.view_spot(
			Vector3(0, 3, 0), Vector3(0, -1, -1), Vector3(1, 2, 3))

	assert_vector(spot).is_equal(Vector3(1, 2, 3))


func test_without_collision_it_lands_on_the_sculpted_ground() -> void:
	var one_metre: Callable = func(_point: Vector3) -> float: return 1.0

	var spot: Vector3 = WorldPlacement.view_spot(
			Vector3(0, 5, 0), Vector3(0, -1, -1), null, one_metre)

	assert_float(spot.y).is_equal_approx(1.0, 0.02)
	assert_float(spot.z).is_equal_approx(-4.0, 0.02)


func test_ground_with_no_height_there_falls_back_to_the_floor() -> void:
	var nowhere: Callable = func(_point: Vector3) -> float: return NAN

	var spot: Vector3 = WorldPlacement.view_spot(
			Vector3(0, 2, 0), Vector3(0, -1, -1), null, nowhere)

	assert_vector(spot).is_equal_approx(Vector3(0, 0, -2), Vector3.ONE * 0.001)


func test_looking_level_it_goes_a_few_metres_ahead() -> void:
	var spot: Vector3 = WorldPlacement.view_spot(Vector3(0, 2, 0), Vector3(0, 0, -1), null)

	assert_vector(spot).is_equal_approx(
			Vector3(0, 2, -WorldPlacement.FALLBACK_DISTANCE), Vector3.ONE * 0.001)


func test_a_character_turns_to_face_the_view() -> void:
	var yaw: float = WorldPlacement.yaw_towards(Vector3.ZERO, Vector3(5, 2, 0))

	var front: Vector3 = WorldPlacement.standing(Vector3.ZERO, yaw).basis * Vector3.FORWARD
	assert_vector(front).is_equal_approx(Vector3.RIGHT, Vector3.ONE * 0.001)
	assert_float(WorldPlacement.yaw_of(Basis(Vector3.UP, yaw))).is_equal_approx(yaw, 0.001)


func test_something_hanging_below_its_origin_is_lifted_to_rest_on_its_bottom() -> void:
	var hanging: AABB = AABB(Vector3(-0.1, -0.75, -0.1), Vector3(0.2, 0.75, 0.2))
	var centred: AABB = AABB(Vector3(-0.5, -0.5, -0.5), Vector3.ONE)

	assert_float(WorldPlacement.lift_for(hanging)).is_equal_approx(0.75, 0.001)
	assert_float(WorldPlacement.lift_for(centred)).is_equal_approx(0.5, 0.001)


func test_something_standing_with_a_sunk_foot_is_left_as_made() -> void:
	var sunk: AABB = AABB(Vector3(-0.5, -0.1, -0.5), Vector3.ONE)

	assert_float(WorldPlacement.lift_for(sunk)).is_equal(0.0)
	assert_float(WorldPlacement.lift_for(AABB())).is_equal(0.0)


func test_it_goes_into_the_selected_group_or_beside_the_last_one() -> void:
	var root: Node3D = auto_free(Node3D.new())
	var props: Node3D = _child(root, root, "Props", Node3D.new()) as Node3D
	var crate: Node = _child(root, props, "Crate", MeshInstance3D.new())

	assert_object(WorldPlacement.parent_for(root, _selected(props))).is_same(props)
	assert_object(WorldPlacement.parent_for(root, _selected(crate))).is_same(props)
	assert_object(WorldPlacement.parent_for(root, _selected(root))).is_same(root)
	assert_object(WorldPlacement.parent_for(root, _selected(null))).is_same(root)


func test_the_inside_of_something_placed_is_never_a_group() -> void:
	var root: Node3D = auto_free(Node3D.new())
	# Owned by its own scene, not by the location.
	var inner: Node3D = Node3D.new()
	root.add_child(inner)

	assert_bool(WorldPlacement.is_folder(inner, root)).is_false()


func test_a_local_placement_lands_at_the_world_one_under_a_moved_group() -> void:
	var root: Node3D = auto_free(Node3D.new())
	var group: Node3D = Node3D.new()
	group.position = Vector3(10, 0, 0)
	group.rotation.y = PI / 2.0
	root.add_child(group)
	var wanted: Transform3D = WorldPlacement.standing(Vector3(2, 0, 3), 0.5)

	var local: Transform3D = WorldPlacement.local_to(group, wanted)

	assert_bool((group.transform * local).is_equal_approx(wanted)).is_true()


func _child(root: Node, parent: Node, node_name: String, node: Node) -> Node:
	node.name = node_name
	parent.add_child(node)
	node.owner = root
	return node


func _selected(node: Node) -> Array[Node]:
	var found: Array[Node] = []
	if node != null:
		found.append(node)
	return found
