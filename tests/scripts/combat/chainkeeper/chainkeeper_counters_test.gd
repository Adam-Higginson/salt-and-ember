extends "res://tests/scripts/combat/chainkeeper/keeper_suite.gd"


func test_an_evaded_fist_exposes_him_but_a_landed_fist_does_not() -> void:
	await open_trial()
	var keeper: Chainkeeper = trial.get_node(^"Chainkeeper") as Chainkeeper
	if not await until(func() -> bool: return keeper.phase == &"punch", "pulled into range", 1300):
		return
	var health: int = _halves()
	assert_bool(keeper.cut(1)).is_false()
	if not await until(func() -> bool: return _halves() < health, "punch lands"):
		return
	if not await until(func() -> bool: return keeper.phase != &"punch" or keeper.is_open(),
			"recover after a clean hit"):
		return
	assert_bool(keeper.is_open()).is_false()
	# Only the punch following a catch is guaranteed. A free punch
	# against the same player must still offer the old flank counter.
	keeper._enter(&"punch")
	assert_bool(keeper.holding_player()).is_false()
	player.global_position = keeper.global_position + keeper.global_basis.x * 1.6
	if not await until(func() -> bool: return keeper.is_open(), "missed cross"):
		return
	assert_str(keeper.phase).is_equal("punch")
	assert_bool(keeper.cut(1)).is_true()


func test_smash_commits_to_the_bank_and_exposes_the_keeper_on_impact() -> void:
	await open_trial()
	var keeper: Chainkeeper = trial.get_node(^"Chainkeeper") as Chainkeeper
	if not await evade_opening_hook(keeper):
		return
	var health: int = _halves()
	var front: Vector3 = keeper.global_position + keeper.global_basis.z * 1.6
	player.global_position = front
	if not await until(func() -> bool: return keeper.phase == &"sweep", "sweep"):
		return
	player.global_position = keeper.global_position - keeper.global_basis.z * 1.6
	if not await until(func() -> bool: return keeper.phase == &"idle", "guard returns"):
		return
	player.global_position = front
	if not await until(func() -> bool: return keeper.phase == &"smash", "overhead"):
		return
	assert_bool(keeper.cut(1)).is_false()
	player.global_position = keeper.global_position + keeper.global_basis.x * 1.6
	if not await until(func() -> bool: return keeper.is_open(), "hook in stone"):
		return
	assert_str(keeper.phase).is_equal("smash")
	assert_int(_halves()).is_equal(health)
	assert_bool(keeper.cut(1)).is_true()


func test_front_sweep_contacts_once_and_keeps_his_guard_on_a_hit() -> void:
	await open_trial()
	var keeper: Chainkeeper = trial.get_node(^"Chainkeeper") as Chainkeeper
	if not await evade_opening_hook(keeper):
		return
	var health: int = _halves()
	player.global_position = keeper.global_position + keeper.global_basis.z * 1.6
	if not await until(func() -> bool: return keeper.phase == &"sweep", "front sweep"):
		return
	if not await until(func() -> bool: return _halves() < health, "the hook reaches the player"):
		return
	assert_str(keeper.phase).is_equal("sweep")
	if not await until(func() -> bool: return keeper.phase != &"sweep" or keeper.is_open(),
			"recover after a connected sweep"):
		return
	assert_bool(keeper.is_open()).is_false()
	assert_int(_halves()).is_equal(health - 1)


func test_back_is_vulnerable_through_a_committed_swing_even_when_front_is_armoured() -> void:
	await open_trial()
	var keeper: Chainkeeper = trial.get_node(^"Chainkeeper") as Chainkeeper
	if not await until(func() -> bool: return keeper.active, "guardian ready"):
		return
	keeper.global_position = Vector3(32.0, -2.6, 86.0)
	keeper.rotation.y = PI * 0.5
	keeper._enter(&"smash")
	var start: int = keeper.life
	player.global_position = keeper.global_position - keeper.global_basis.z * 1.4
	assert_bool(keeper.cut(10)).is_true()
	assert_int(keeper.life).is_equal(start - 10)
	assert_str(keeper.phase).is_equal("smash")
	assert_bool(keeper.is_open()).is_false()
	keeper.rotation.y += PI
	assert_bool(keeper.takes_full_damage()).is_false()
	assert_bool(keeper.cut(10)).is_true()
	assert_int(start - 10 - keeper.life).is_between(1, 9)
