extends "res://tests/scripts/combat/chainkeeper/keeper_suite.gd"


func test_the_spin_warns_to_clear_the_area_and_a_backflip_gets_clear() -> void:
	await open_trial()
	var keeper: Chainkeeper = trial.get_node(^"Chainkeeper") as Chainkeeper
	if not await evade_opening_hook(keeper):
		return
	keeper.rig.hold()
	keeper.furious = true
	keeper.rotation.y = PI
	player.global_position = keeper.global_position + Vector3.FORWARD * 1.65
	var before: int = _halves()
	keeper._decide(1.65)
	if not await until(func() -> bool: return keeper.phase == &"spin", "spin"):
		return
	assert_int(keeper.lock_sign()).is_equal(LockOn.Sign.CLEAR)
	var escape: Vector3 = Duellist.flat_direction(keeper.global_position, player.global_position)
	assert_bool(player.dodge(preload("res://data/combat/backflip.tres"), escape)).is_true()
	if not await until(func() -> bool: return keeper.is_open(), "winded"):
		return
	assert_int(_halves()).is_equal(before)
	assert_bool(player.is_on_floor()).is_true()
	assert_float(player.global_position.y).is_greater(-2.95)


func test_no_spin_when_a_backflip_would_leave_the_safe_area() -> void:
	await open_trial()
	var keeper: Chainkeeper = trial.get_node(^"Chainkeeper") as Chainkeeper
	if not await evade_opening_hook(keeper):
		return
	keeper.rig.hold()
	keeper.furious = true
	for dir: Vector3 in [Vector3.BACK, Vector3.FORWARD]:
		keeper.global_position = Vector3(33.6, -2.6, 86.1)
		player.global_position = keeper.global_position + dir * 1.75
		keeper.rotation.y = atan2(dir.x, dir.z)
		keeper._close = 0
		keeper._steps = 1
		keeper._decide(1.75)
		assert_str(keeper.phase).is_not_equal("spin")
		assert_int(keeper.lock_sign()).is_not_equal(LockOn.Sign.CLEAR)
