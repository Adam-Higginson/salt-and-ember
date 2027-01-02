extends MooringSuite
## The heavy stone at the foot of the black stair, and the bars it holds up.


func test_the_stone_only_comes_to_somebody_who_hangs() -> void:
	await open("vault")
	await sights_seen("the vault")
	var vault: Vault = trial.spaces["vault"] as Vault
	# From the floor it is you that goes.
	place_player_3d(runner, in_space("vault", Vector3(-1, 0.05, 3.5)))
	var before: Vector3 = player.global_position
	runner.simulate_action_press("lock_on")
	await until(func() -> bool:
		_aim_at(vault.stone.global_position)
		return hook.aim != null and hook.aim.heavy == vault.stone, "the stone in the sights", 200)
	await press(runner, "use_tool")
	runner.simulate_action_release("lock_on")
	await until(func() -> bool: return player.global_position.distance_to(before) > 2.0, "the pull", 300)
	await until(func() -> bool: return player.controls_enabled and not hook.is_busy(), "the ground", 300)
	assert_int(vault.stone.at_stop).is_equal(0)
	assert_vector(vault.stone.position).is_equal(Vault.STOPS[0])
	# Hung at the end of its groove, it is the stone. Then the bars go up, for good.
	place_player_3d(runner, in_space("vault", Vector3(-2.4, 0.05, 1.4)))
	assert_float((trial.spaces["nest"] as Nest)._bars.position.y).is_less(0.5)
	if not await bring_stone_home():
		return
	assert_bool(trial.done("vault")).is_true()
	assert_int(vault.stone.next_stop(in_space("vault", Vault.HOOKS[0]))).is_equal(-1)
	assert_bool(await go_to([in_space("vault", Vector3(5.7, 0, -5.4)), in_space("vault", Vector3(5.7, 0, 3.6)),
			in_space("vault", Vault.WAY_IN + Vector3(2, 0, 0)), Vector3(11.2, 0, 105.6),
			Vector3(8.0, 0, 105.7)], "the nest")).is_true()


func test_nobody_gets_round_the_bars_before_the_stone_is_home() -> void:
	await open("vault")
	await sights_seen("the vault")
	place_player_3d(runner, Vector3(11.2, -8.95, 105.5))
	await physics_ticks(runner, 10)
	assert_bool(await walk_to_3d(runner, player, Vector3(8, 0, 105.7), 120, 0.5)).is_false()
	assert_float(player.global_position.x).is_greater(9.3)
