extends "res://tests/scripts/combat/chainkeeper/keeper_suite.gd"


func test_first_sight_challenge_leaves_control_until_the_first_attack() -> void:
	await open_trial()
	var keeper: Chainkeeper = trial.get_node(^"Chainkeeper") as Chainkeeper
	var calls: Array[StringName] = []
	keeper.noise.connect(func(cue: StringName, _at: Vector3) -> void: calls.append(cue))
	var health: int = _halves()
	if not await until(func() -> bool: return calls.has(&"challenge"), "challenge"):
		return
	assert_bool(player.controls_enabled).is_true()
	assert_bool(keeper.holding_player()).is_false()
	if not await until(func() -> bool: return keeper.phase == &"windup", "first wind-up"):
		return
	assert_int(calls.count(&"challenge")).is_equal(1)
	assert_int(_halves()).is_equal(health)


func test_approach_ends_before_the_release_and_a_miss_pays_more_than_armour() -> void:
	await open_trial()
	var keeper: Chainkeeper = trial.get_node(^"Chainkeeper") as Chainkeeper
	var guard: Vector3 = keeper.global_position
	if not await evade_opening_hook(keeper):
		return
	var old: int = keeper.life
	assert_bool(keeper.cut(10)).is_true()
	var exposed: int = old - keeper.life
	if not await until(func() -> bool: return keeper.phase == &"windup", "advance and commit"):
		return
	assert_float(keeper.global_position.distance_to(player.global_position)).is_less(
			guard.distance_to(player.global_position))
	var plant: Vector3 = keeper.global_position
	old = keeper.life
	assert_bool(keeper.cut(10)).is_true()
	assert_int(old - keeper.life).is_between(1, exposed - 1)
	assert_bool(keeper.is_open()).is_false()
	if not await until(func() -> bool: return keeper.phase == &"reel", "catch"):
		return
	assert_vector(keeper.global_position).is_equal_approx(plant, Vector3.ONE * 0.01)
	assert_float(keeper.haul_time()).is_greater_equal(0.0)
	var fighter: Duellist = player.get_node(^"Duellist") as Duellist
	assert_bool(fighter.strike()).is_false()
	assert_bool(fighter.raise_pan()).is_false()
	if not await until(func() -> bool: return keeper.phase == &"punch", "held for the fist"):
		return
	assert_bool(player.can_dodge()).is_false()
	assert_bool(keeper.holding_player()).is_true()


func test_crossing_half_health_never_steals_a_counter_and_retry_clears_the_phase() -> void:
	await open_trial()
	var keeper: Chainkeeper = trial.get_node(^"Chainkeeper") as Chainkeeper
	if not await evade_opening_hook(keeper):
		return
	keeper.cut(Chainkeeper.HEALTH / 2)
	await physics_ticks(runner, 8)
	assert_bool(keeper.is_open()).is_true()
	assert_bool(keeper.furious).is_false()
	keeper.cut(10)
	if not await until(func() -> bool: return keeper.furious, "rage after recovery"):
		return
	assert_bool(keeper.is_open()).is_false()
	var fighter: Duellist = player.get_node(^"Duellist") as Duellist
	fighter.stand_up()
	assert_bool(keeper.furious).is_false()
	assert_bool(keeper.first_cast).is_true()
	assert_int(keeper.life).is_equal(Chainkeeper.HEALTH)
	assert_float(keeper.haul_time()).is_less(0.0)


func test_sidehop_after_a_charge_commits_leaves_the_keeper_exhausted() -> void:
	await open_trial()
	var keeper: Chainkeeper = trial.get_node(^"Chainkeeper") as Chainkeeper
	if not await evade_opening_hook(keeper):
		return
	var before: int = _halves()
	keeper._enter(&"brace")
	if not await until(func() -> bool: return keeper.phase == &"charge", "shoulder down"):
		return
	var origin: Vector3 = keeper.global_position
	var direction: Vector3 = keeper.global_basis.z
	assert_bool(player.dodge(preload("res://data/combat/sidehop.tres"), Vector3.RIGHT)).is_true()
	if not await until(func() -> bool: return keeper.is_open(), "overshoot"):
		return
	assert_str(keeper.phase).is_equal("exhausted")
	assert_int(_halves()).is_equal(before)
	assert_float((keeper.global_position - origin).dot(direction)).is_greater(1.0)
	assert_float(keeper.global_basis.z.dot(direction)).is_greater(0.99)
	assert_bool(keeper.bank.grow(0.01).has_point(
			Vector2(keeper.global_position.x, keeper.global_position.z))).is_true()


func test_retreat_into_pool_invites_a_long_cast_and_pull_over_the_lip() -> void:
	await open_trial()
	var keeper: Chainkeeper = trial.get_node(^"Chainkeeper") as Chainkeeper
	if not await evade_opening_hook(keeper):
		return
	player.global_position = Vector3(32.0, -4.0, 78.8)
	if not await until(func() -> bool: return keeper.phase == &"windup", "fish out"):
		return
	assert_bool(keeper.active).is_true()
	assert_float(keeper.global_position.distance_to(player.global_position)).is_greater(7.0)
	if not await until(func() -> bool: return keeper.phase == &"reel", "long catch"):
		return
	if not await until(func() -> bool: return keeper.phase == &"punch", "back on shore", 75):
		return
	assert_float(player.global_position.y).is_greater(keeper.water_level)
	assert_float(player.global_position.distance_to(keeper.global_position)).is_less(2.2)
	var health: int = _halves()
	if not await until(func() -> bool: return _halves() < health, "land the fist", 80):
		return
	assert_int(_halves()).is_equal(health - 1)
