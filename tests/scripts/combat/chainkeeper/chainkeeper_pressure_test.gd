extends "res://tests/scripts/combat/chainkeeper/keeper_suite.gd"


func test_a_clean_punch_allows_a_dodge_before_the_next_blow() -> void:
	await open_trial()
	var keeper: Chainkeeper = trial.get_node(^"Chainkeeper") as Chainkeeper
	if not await evade_opening_hook(keeper):
		return
	keeper.rig.hold()
	player.global_position = keeper.global_position + keeper.global_basis.z * 1.6
	keeper.furious = true
	keeper._enter(&"punch")
	var before: int = _halves()
	if not await until(func() -> bool: return _halves() < before, "fist"):
		return
	if not await until(func() -> bool: return keeper.phase == &"backhand", "follow through"):
		return
	assert_bool(keeper.is_open()).is_false()
	if not await until(func() -> bool: return player.can_dodge(), "player regains control"):
		return
	assert_str(keeper.phase).is_equal("backhand")
	assert_bool(player.dodge(preload("res://data/combat/sidehop.tres"), keeper.global_basis.x)).is_true()
	if not await until(func() -> bool: return keeper.phase == &"smash", "final overhead"):
		return
	assert_bool(keeper.is_open()).is_false()
	assert_int(_halves()).is_equal(before - 1)


func test_a_flanker_can_escape_the_backhand_after_the_turn() -> void:
	await open_trial()
	var keeper: Chainkeeper = trial.get_node(^"Chainkeeper") as Chainkeeper
	if not await evade_opening_hook(keeper):
		return
	player.global_position = keeper.global_position - keeper.global_basis.z * 1.3
	var health: int = _halves()
	if not await until(func() -> bool: return keeper.phase == &"backhand", "flank response"):
		return
	assert_bool(player.dodge(preload("res://data/combat/sidehop.tres"), Vector3.LEFT)).is_true()
	if not await until(func() -> bool: return keeper.is_open(), "overcommit"):
		return
	assert_str(keeper.phase).is_equal("backhand")
	assert_int(_halves()).is_equal(health)


func test_hugging_the_front_draws_a_knee_and_makes_space() -> void:
	await open_trial()
	var keeper: Chainkeeper = trial.get_node(^"Chainkeeper") as Chainkeeper
	if not await evade_opening_hook(keeper):
		return
	keeper.rig.hold()
	keeper._enter(&"idle")
	keeper._close = 1
	keeper._wait = 0.95
	player.global_position = keeper.global_position + keeper.global_basis.z * 1.45
	var health: int = _halves()
	if not await until(func() -> bool: return keeper.phase == &"knee", "crowding counter", 95):
		return
	if not await until(func() -> bool: return _halves() < health, "knee connects", 60):
		return
	await physics_ticks(runner, 25)
	assert_float(player.global_position.distance_to(keeper.global_position)).is_greater(2.0)
	assert_int(_halves()).is_equal(health - 1)


func test_reel_uppercut_makes_room_before_the_next_cast() -> void:
	await open_trial()
	var keeper: Chainkeeper = trial.get_node(^"Chainkeeper") as Chainkeeper
	if not await until(func() -> bool: return keeper.charge_airborne, "lift after reel", 1300):
		return
	var start: Vector3 = keeper.global_position
	if not await until(func() -> bool: return keeper.phase == &"retreat", "backstep"):
		return
	if not await until(func() -> bool: return keeper.phase == &"windup", "next cast"):
		return
	assert_bool(player.can_dodge()).is_true()
	assert_float(keeper.global_position.distance_to(start)).is_greater(0.1)


func test_shove_moves_a_planted_guard_out_of_reach() -> void:
	await open_trial()
	var keeper: Chainkeeper = trial.get_node(^"Chainkeeper") as Chainkeeper
	if not await until(func() -> bool: return keeper.active, "guardian ready"):
		return
	player.global_position = keeper.global_position + keeper.global_basis.z * 1.6
	var health: int = _halves()
	keeper._enter(&"shove")
	if not await until(func() -> bool: return _halves() < health, "palms connect", 70):
		return
	await physics_ticks(runner, 34)
	assert_float(player.global_position.distance_to(keeper.global_position)).is_greater(3.0)
	assert_int(_halves()).is_equal(health - 1)


func test_clearing_the_body_slam_leaves_a_counter() -> void:
	await open_trial()
	var keeper: Chainkeeper = trial.get_node(^"Chainkeeper") as Chainkeeper
	if not await until(func() -> bool: return keeper.active, "guardian ready"):
		return
	var health: int = _halves()
	keeper._enter(&"belly_slam")
	if not await until(func() -> bool: return keeper.is_open(), "grounded after slam", 125):
		return
	assert_str(keeper.phase).is_equal("belly_slam")
	assert_int(_halves()).is_equal(health)
	assert_bool(keeper.takes_full_damage()).is_true()
