extends GameTestSuite

const PREVIEW = preload("res://scenes/prototype/great_mooring/great_mooring.tscn")
const Wheel = preload("res://scripts/great_mooring/wheel.gd")
const Deck = preload("res://scripts/great_mooring/walkway.gd")


func test_twins_can_reach_the_split_but_not_walk_into_the_wheel() -> void:
	var world: Node = auto_free(PREVIEW.instantiate())
	var runner: GdUnitSceneRunner = scene_runner(world)
	var player: Player3D = world.get_node(^"Player") as Player3D
	var clem: Crewmate = world.get_node(^"Clem") as Crewmate
	var wheel: Wheel = world.get_node(^"MillHall/GreatWaterwheel") as Wheel
	var rotor: Node3D = wheel.get_node(^"Rotor") as Node3D
	var initial: Transform3D = rotor.global_transform
	await physics_ticks(runner, 5)
	var start: Vector3 = clem.global_position
	var junction: Vector3 = Vector3.BACK * Deck.RADIUS
	assert_bool(await walk_to_3d(runner, player, junction, 180, 0.3)).is_true()
	await walk(runner, "move_up", 60)
	assert_bool(player.is_on_floor()).is_true()
	assert_float(player.position.z).is_greater(Deck.RADIUS - Deck.HALF)
	assert_float(clem.global_position.distance_to(start)).is_greater(0.5)
	assert_bool(rotor.global_transform.is_equal_approx(initial)).is_true()
	wheel.restored_preview = true
	await physics_ticks(runner, 10)
	assert_bool(rotor.global_basis.is_equal_approx(initial.basis)).is_false()
	assert_bool(rotor.global_position.is_equal_approx(initial.origin)).is_true()
	assert_bool(rotor.global_basis.z.is_equal_approx(initial.basis.z)).is_true()


func test_clem_and_player_can_circle_the_wheel_and_return_to_the_entrance() -> void:
	var world: Node = auto_free(PREVIEW.instantiate())
	var runner: GdUnitSceneRunner = scene_runner(world)
	var player: Player3D = world.get_node(^"Player") as Player3D
	var clem: Crewmate = world.get_node(^"Clem") as Crewmate
	await physics_ticks(runner, 5)
	var start: Vector3 = player.global_position
	for i: int in 17:
		var target: Vector3 = Vector3.BACK.rotated(Vector3.UP, TAU * i / 16.0) * Deck.RADIUS
		var reached: bool = await walk_to_3d(runner, player, target, 160, 0.35)
		assert_bool(reached).override_failure_message("Blocked near %s" % player.position).is_true()
		if not reached:
			return
		assert_bool(player.is_on_floor()).is_true()
		assert_float(clem.position.distance_to(player.position)).is_less(7.0)
		assert_float(Vector2(clem.position.x, clem.position.z).length()).is_greater(
				Deck.RADIUS - Deck.HALF)
	assert_bool(await walk_to_3d(runner, player, start)).is_true()


func test_walkway_is_clear_all_the_way_around_and_out_to_each_landing() -> void:
	var world: Node = auto_free(PREVIEW.instantiate())
	var runner: GdUnitSceneRunner = scene_runner(world)
	var player: Player3D = world.get_node(^"Player") as Player3D
	await physics_ticks(runner, 5)
	var pose: Transform3D = player.global_transform
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	for i: int in Deck.COUNT:
		var radial: Vector3 = Vector3.BACK.rotated(Vector3.UP, TAU * i / Deck.COUNT)
		var next: Vector3 = radial.rotated(Vector3.UP, TAU / Deck.COUNT)
		pose.origin = radial * Deck.RADIUS + Vector3.UP * 0.08
		assert_bool(player.test_move(pose, (next - radial) * Deck.RADIUS)).is_false()
		var centre: Vector3 = (next + radial) * 0.5 * Deck.RADIUS
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
				centre + Vector3.UP * 0.1, centre + Vector3.DOWN * 0.1)
		assert_bool(space.intersect_ray(ray).is_empty()).is_false()
		assert_bool(player.test_move(pose, -radial * (Deck.HALF + 1.0))).is_true()
	for path: NodePath in [^"From01", ^"To03", ^"To04", ^"LiftC"]:
		var links: Node = world.get_node(^"MillHall/Connections")
		var exit: Marker3D = links.get_node(path) as Marker3D
		var heading: Vector3 = -exit.global_basis.z
		pose.origin = heading * Deck.RADIUS + Vector3.UP * 0.08
		var reach: float = exit.global_position.length() - Deck.RADIUS
		assert_bool(player.test_move(pose, heading * (reach - 1.7))).is_false()
		assert_bool(player.test_move(pose, heading * (reach + 0.5))).is_true()
