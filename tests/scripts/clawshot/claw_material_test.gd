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


func test_a_house_holds_at_its_door_and_roof_and_not_in_the_wall_between() -> void:
	for path: String in ["res://scenes/props/home/cottage.tscn",
			"res://scenes/props/home/jetty_cottage.tscn"]:
		var house: Node3D = (load(path) as PackedScene).instantiate() as Node3D
		auto_free(house)
		add_child(house)
		# Wherever a house stands, whichever way it faces and whatever its size.
		house.transform = Transform3D(Basis(Vector3.UP, 1.1).scaled(Vector3.ONE * 0.8),
				Vector3(20, 3, -7))
		var walls: Node = house.get_node(^"Walls")
		var timber: Array = ClawMaterial.TIMBER[path.get_file()]
		var door: AABB = timber[0]
		var roof: AABB = timber[timber.size() - 1]
		var wall: Vector3 = Vector3(0.0, roof.position.y - 0.3, -2.5)
		assert_int(ClawMaterial.hold(walls, house.transform * door.get_center())) \
				.is_equal(ClawMaterial.Hold.FIRM)
		assert_int(ClawMaterial.hold(walls, house.transform * (wall + Vector3.UP * 0.6))) \
				.is_equal(ClawMaterial.Hold.FIRM)
		assert_int(ClawMaterial.hold(walls, house.transform * wall)) \
				.is_equal(ClawMaterial.Hold.NONE)


func test_nobody_can_be_hung_from_even_in_a_wooden_shop() -> void:
	var shop: Node3D = Node3D.new()
	auto_free(shop)
	shop.name = "Tree"
	var who: Crewmate = Crewmate.new()
	shop.add_child(who)
	assert_int(ClawMaterial.hold(who, Vector3.ZERO)).is_equal(ClawMaterial.Hold.NONE)
