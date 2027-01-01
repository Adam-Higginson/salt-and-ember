extends "res://tests/scripts/combat/chainkeeper/keeper_suite.gd"


func _run_up(start: Vector3, direction: Vector3) -> Chainkeeper:
	await open_trial()
	var keeper: Chainkeeper = trial.get_node(^"Chainkeeper") as Chainkeeper
	await until(func() -> bool: return keeper.active, "guardian ready")
	keeper.global_position = start
	keeper.rotation.y = atan2(direction.x, direction.z)
	player.reset_motion()
	player.global_position = start + direction * 3.3
	keeper._enter(&"brace")
	return keeper


func test_charge_launches_once_then_slides_and_leaves_room_to_recover() -> void:
	var keeper: Chainkeeper = await _run_up(Vector3(32.0, -2.6, 84.0), Vector3.BACK)
	var before: Vector3 = player.global_position
	var health: int = _halves()
	if not await until(func() -> bool: return keeper.charge_airborne, "shoulder connects"):
		return
	if not await until(func() -> bool: return player.global_position.y > before.y + 0.1, "airborne"):
		return
	assert_bool(player.can_dodge()).is_false()
	if not await until(func() -> bool: return not keeper.charge_airborne, "touchdown"):
		return
	assert_bool(player.is_on_floor()).is_true()
	var floor_at: Vector3 = player.global_position
	assert_float(floor_at.z - before.z).is_greater(1.5)
	if not await until(func() -> bool: return player.can_dodge(), "get up"):
		return
	assert_float(player.global_position.z).is_greater(floor_at.z)
	assert_int(_halves()).is_equal(health - 1)
	assert_str(keeper.phase).is_equal("idle")


func test_a_wall_arrests_the_throw_without_extra_damage() -> void:
	var keeper: Chainkeeper = await _run_up(Vector3(32.0, -2.6, 84.0), Vector3.BACK)
	var wall: StaticBody3D = StaticBody3D.new()
	var collision: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(3, 4, 0.25)
	collision.shape = box
	wall.add_child(collision)
	trial.add_child(wall)
	wall.global_position = player.global_position + Vector3.BACK * 1.3
	var health: int = _halves()
	if not await until(func() -> bool: return keeper.charge_airborne, "shoulder connects"):
		return
	if not await until(func() -> bool: return player.can_dodge(), "get up at wall"):
		return
	assert_float(player.global_position.z).is_less(wall.global_position.z)
	assert_int(_halves()).is_equal(health - 1)


func test_launch_down_the_wet_steps_recovers_in_the_pool() -> void:
	var keeper: Chainkeeper = await _run_up(Vector3(33.25, -2.6, 86.55), Vector3.FORWARD)
	var health: int = _halves()
	if not await until(func() -> bool: return keeper.charge_airborne, "launched down steps"):
		return
	if not await until(func() -> bool: return player.global_position.y < keeper.water_level, "splash"):
		return
	if not await until(func() -> bool: return player.can_dodge(), "recover in pool"):
		return
	assert_bool(keeper.charge_airborne).is_false()
	assert_bool(keeper.active).is_true()
	assert_int(_halves()).is_equal(health - 1)
