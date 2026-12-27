extends GameTestSuite
## What a claw can hold (#1141): the rules, not which things happen to be on the island.


func _body(called: String, size: Vector3 = Vector3.ONE) -> StaticBody3D:
	var thing: Node3D = Node3D.new()
	auto_free(thing)
	thing.name = called
	var body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	thing.add_child(body)
	add_child(thing)
	return body


func test_bare_ground_holds_nothing() -> void:
	assert_int(ClawMaterial.hold(_body("Terrain"), Vector3.ZERO)).is_equal(ClawMaterial.Hold.NONE)


func test_what_a_thing_says_it_is_made_of_wins_over_its_name() -> void:
	var body: StaticBody3D = _body("Cliff")
	body.set_meta(&"step_surface", &"wood")
	assert_int(ClawMaterial.hold(body, Vector3.ZERO)).is_equal(ClawMaterial.Hold.FIRM)


func test_nothing_marked_not_for_hooks_holds_even_if_it_is_wood() -> void:
	var body: StaticBody3D = _body("Tree")
	assert_int(ClawMaterial.hold(body, Vector3.ZERO)).is_equal(ClawMaterial.Hold.FIRM)
	body.set_meta(HookAim.NOT_FOR_HOOKS, true)
	assert_int(ClawMaterial.hold(body, Vector3.ZERO)).is_equal(ClawMaterial.Hold.NONE)


func test_a_building_holds_at_its_eaves_and_not_in_its_plaster() -> void:
	var body: StaticBody3D = _body("Cottage", Vector3(4, 12, 4))
	assert_int(ClawMaterial.hold(body, Vector3(0, 5.5, 2))).is_equal(ClawMaterial.Hold.FIRM)
	assert_int(ClawMaterial.hold(body, Vector3(0, -4.0, 2))).is_equal(ClawMaterial.Hold.NONE)
