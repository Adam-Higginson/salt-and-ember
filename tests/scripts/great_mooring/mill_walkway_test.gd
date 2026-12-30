extends MooringSuite
## The mill hall's walkway goes all the way round, and nobody can walk into the wheel.


func test_the_walkway_is_clear_all_round_and_closed_to_the_wheel() -> void:
	await open("mill")
	var hall: Mill = mill()
	var pose: Transform3D = Transform3D(Basis.IDENTITY, Vector3.ZERO)
	var count: int = Mill.Deck.COUNT
	for i: int in count:
		var way: float = TAU * i / count
		var from: Vector3 = hall.to_global(Mill.on_walk(way) + Vector3.UP * 0.08)
		var to: Vector3 = hall.to_global(Mill.on_walk(way + TAU / count) + Vector3.UP * 0.08)
		pose.origin = from
		assert_bool(player.test_move(pose, to - from)).override_failure_message(
				"Blocked at panel %d" % i).is_false()
		assert_bool(player.test_move(pose, Vector3.DOWN * 0.3)).override_failure_message(
				"No floor at panel %d" % i).is_true()
		var half: float = way + PI / count
		pose.origin = hall.to_global(Mill.on_walk(half) + Vector3.UP * 0.08)
		var inward: Vector3 = hall.to_global(Mill.on_walk(half, 10.7) + Vector3.UP * 0.08) - pose.origin
		assert_bool(player.test_move(pose, inward)).override_failure_message(
				"The inner rail at panel %d" % i).is_true()
	for way: float in [0.0, Mill.SLUICE_WAY, Mill.EAST_WAY, Mill.PIER_WAY, Mill.HOIST_WAY]:
		var from: Vector3 = hall.to_global(Mill.on_walk(way) + Vector3.UP * 0.08)
		pose.origin = from
		var out: Vector3 = hall.to_global(Mill.on_walk(way, 16.6) + Vector3.UP * 0.08) - from
		assert_bool(player.test_move(pose, out)).override_failure_message(
				"The way at %.2f is blocked" % way).is_false()


func test_clem_keeps_up_all_the_way_round() -> void:
	await open("mill")
	var twin: Crewmate = trial.get_node(^"Clem") as Crewmate
	for i: int in 9:
		var way: float = TAU * i / 8.0
		if not await go_to([in_space("mill", Mill.on_walk(way - TAU / 16)),
				in_space("mill", Mill.on_walk(way))], "round the walkway"):
			return
		assert_float(twin.global_position.distance_to(player.global_position)).is_less(7.0)
		var at: Vector3 = mill().to_local(twin.global_position)
		assert_float(Vector2(at.x, at.z).length()).is_greater(Mill.Deck.RADIUS - Mill.Deck.HALF)


func test_the_wheel_waits_for_the_water() -> void:
	await open("mill")
	var turned: float = mill()._turned
	await physics_ticks(runner, 40)
	assert_float(mill()._turned).is_equal(turned)
	trial.get_parent().remove_child(trial)
	await open("well")
	trial.flags["freed"] = true
	turned = mill()._turned
	await until(func() -> bool: return not is_equal_approx(mill()._turned, turned), "the wheel turning")
