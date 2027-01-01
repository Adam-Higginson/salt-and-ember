extends "res://tests/scripts/combat/chainkeeper/keeper_suite.gd"


func _set_up_bank() -> Chainkeeper:
	await open_trial()
	var keeper: Chainkeeper = trial.get_node(^"Chainkeeper") as Chainkeeper
	if not await until(func() -> bool: return keeper.active, "guardian ready"):
		return keeper
	keeper.global_position = Vector3(32, -2.6, 87)
	keeper.rotation.y = PI
	player.global_position = keeper.global_position - keeper.global_basis.z * 1.55
	player.velocity = Vector3.ZERO
	keeper.first_cast = false
	keeper._enter(&"idle")
	keeper._wait = 1.25
	# Let the physics server register the new positions before probing a leap.
	await physics_ticks(runner, 4)
	return keeper


func test_rear_hits_keep_full_damage_through_the_blind_swing() -> void:
	var keeper: Chainkeeper = await _set_up_bank()
	var health: int = _halves()
	var life: int = keeper.life
	var facing: Vector3 = keeper.global_basis.z
	assert_bool(keeper.cut(5)).is_true()
	await physics_ticks(runner, 6)
	assert_str(keeper.phase).is_equal("idle")
	assert_bool(keeper.cut(5)).is_true()
	if not await until(func() -> bool: return keeper.phase == &"backswing", "blind swing", 20):
		return
	assert_bool(keeper.cut(5)).is_true()
	assert_int(keeper.life).is_equal(life - 15)
	if not await until(func() -> bool: return _halves() < health, "chain behind him", 80):
		return
	assert_vector(keeper.global_basis.z).is_equal_approx(facing, Vector3.ONE * 0.01)
	await physics_ticks(runner, 28)
	assert_float(player.global_position.distance_to(keeper.global_position)).is_greater(2.2)
	assert_int(_halves()).is_equal(health - 1)


func test_lingering_draws_a_stomp_that_can_be_escaped() -> void:
	var keeper: Chainkeeper = await _set_up_bank()
	var health: int = _halves()
	if not await until(func() -> bool: return keeper.phase == &"stomp", "stomp", 110):
		return
	assert_bool(keeper.takes_full_damage()).is_true()
	assert_bool(player.dodge(preload("res://data/combat/backflip.tres"), -keeper.global_basis.z)).is_true()
	if not await until(func() -> bool: return keeper._fired, "foot lands", 80):
		return
	assert_int(_halves()).is_equal(health)


func test_persistent_rear_pressure_draws_a_leap_then_a_turn_and_cast() -> void:
	var keeper: Chainkeeper = await _set_up_bank()
	var start: Vector3 = keeper.global_position
	keeper.furious = true
	keeper._rear_repeat = true
	keeper.cut(5)
	keeper.cut(5)
	assert_str(keeper.phase).is_equal("backswing")
	if not await until(func() -> bool: return keeper.phase == &"escape", "leap after swing", 105):
		return
	assert_bool(keeper.takes_full_damage()).is_true()
	if not await until(func() -> bool: return keeper.phase == &"windup", "turn and cast", 165):
		return
	assert_float(keeper.global_position.distance_to(start)).is_greater(1.0)
	var direction: Vector3 = Duellist.flat_direction(keeper.global_position, player.global_position)
	assert_float(keeper.global_basis.z.dot(direction)).is_greater(0.75)


func test_clearing_his_back_avoids_the_chain_and_resets_the_pair() -> void:
	var keeper: Chainkeeper = await _set_up_bank()
	var health: int = _halves()
	keeper.cut(5)
	player.global_position = keeper.global_position + keeper.global_basis.x * 1.7
	await physics_ticks(runner, 3)
	player.global_position = keeper.global_position - keeper.global_basis.z * 1.55
	keeper.cut(5)
	await physics_ticks(runner, 3)
	assert_str(keeper.phase).is_equal("idle")
	keeper.cut(5)
	if not await until(func() -> bool: return keeper.phase == &"backswing", "swing", 20):
		return
	assert_bool(player.dodge(preload("res://data/combat/backflip.tres"), -keeper.global_basis.z)).is_true()
	if not await until(func() -> bool: return keeper.phase == &"idle", "swing ends", 120):
		return
	assert_int(_halves()).is_equal(health)


func test_blocked_leap_becomes_a_stomp_on_the_bank() -> void:
	var keeper: Chainkeeper = await _set_up_bank()
	keeper.global_position = Vector3(32, -2.6, 84.1)
	player.global_position = keeper.global_position - keeper.global_basis.z * 1.55
	await physics_ticks(runner, 4)
	keeper._rear_repeat = true
	keeper.cut(5)
	keeper.cut(5)
	assert_str(keeper.phase).is_equal("backswing")
	if not await until(func() -> bool: return keeper.phase == &"stomp", "blocked leap after swing", 105):
		return
	assert_bool(keeper.takes_full_damage()).is_true()


func test_second_rear_cut_cancels_a_live_attack_on_the_same_tick() -> void:
	var keeper: Chainkeeper = await _set_up_bank()
	var health: int = _halves()
	keeper._enter(&"smash")
	keeper.elapsed = Chainkeeper.SMASH_CONTACT - 0.02
	keeper.rig.stretch(keeper.global_position + keeper.global_basis.z * 1.8)
	var impacts: Array[Vector3] = []
	keeper.hook_landed.connect(func(at: Vector3, _slam: bool) -> void: impacts.append(at))
	keeper.cut(5)
	assert_str(keeper.phase).is_equal("smash")
	keeper.cut(5)
	assert_str(keeper.phase).is_equal("backswing")
	assert_float(keeper.smash_warning()).is_zero()
	await physics_ticks(runner, 6)
	var progress: float = keeper.elapsed
	keeper.cut(5)
	keeper.cut(5)
	assert_float(keeper.elapsed).is_equal(progress)
	await physics_ticks(runner, 4)
	assert_int(impacts.size()).is_zero()
	assert_int(_halves()).is_equal(health)


func test_lethal_rear_cut_wins_over_interrupt() -> void:
	var keeper: Chainkeeper = await _set_up_bank()
	keeper._enter(&"charge")
	keeper.cut(5)
	keeper.cut(keeper.life)
	assert_str(keeper.phase).is_equal("collapse")
	assert_bool(keeper.active).is_false()


func test_backswing_launches_sideways_and_gives_time_to_get_up() -> void:
	var keeper: Chainkeeper = await _set_up_bank()
	# Leave a clear strip of dry ground along the path of the chain.
	keeper.global_position = Vector3(34.4, -2.6, 85.0)
	player.global_position = keeper.global_position - keeper.global_basis.z * 1.55
	await physics_ticks(runner, 4)
	var start: Vector3 = player.global_position
	var health: int = _halves()
	keeper.cut(5)
	keeper.cut(5)
	if not await until(func() -> bool: return keeper.charge_airborne, "chain connects", 80):
		return
	if not await until(func() -> bool: return player.global_position.y > start.y + 0.1, "lift", 30):
		return
	assert_bool(player.can_dodge()).is_false()
	if not await until(func() -> bool: return not keeper.charge_airborne, "landing", 80):
		return
	var landing: Vector3 = player.global_position
	assert_bool(player.is_on_floor()).is_true()
	assert_float(start.x - landing.x).is_greater(2.5)
	assert_bool(player.can_dodge()).is_false()
	if not await until(func() -> bool: return player.can_dodge(), "stand up", 70):
		return
	assert_float(player.global_position.x).is_less(landing.x)
	assert_str(keeper.phase).is_equal("idle")
	assert_int(_halves()).is_equal(health - 1)
