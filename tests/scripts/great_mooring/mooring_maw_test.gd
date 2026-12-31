extends MooringSuite
## The two plugs, and whoever hangs about in front of the Maw.


func test_hanging_and_pulling_both_plugs_lifts_the_teeth() -> void:
	await open("nest")
	var nest: Nest = trial.spaces["nest"] as Nest
	assert_bool(await pull_plugs()).is_true()
	await physics_ticks(runner, 80)
	for plug: HeavyBlock in nest.plugs:
		assert_float(plug.position.y).is_less(0.9)
	assert_bool(nest._jet.visible or nest._pool.visible).is_false()


func test_the_maw_knocks_down_whoever_hangs_too_long() -> void:
	await open("nest")
	place_player_3d(runner, in_space("nest", Vector3(4.5, 0.05, 6.8)))
	if not await hook_ring(func() -> Vector3: return in_space("nest", Nest.RING), "the ring", 12):
		return
	assert_int(hook.state).is_equal(Grapple.State.HANGING)
	assert_bool(await until(func() -> bool: return not hook.is_busy(), "the blast", 400)).is_true()
	assert_bool(await until(func() -> bool: return player.is_on_floor() and player.controls_enabled,
			"the floor", 200)).is_true()
	# And they can go straight back to it.
	assert_bool(await pull_plugs()).is_true()
