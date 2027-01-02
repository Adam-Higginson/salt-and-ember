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


## Hooked from the floor it is you that goes, and the stone says so by giving a little.
func test_a_plug_hooked_from_the_floor_shudders_with_its_light_left_alone() -> void:
	await open("nest")
	var nest: Nest = trial.spaces["nest"] as Nest
	var plug: HeavyBlock = nest.plugs[0]
	var light: OmniLight3D = plug.find_children("*", "OmniLight3D", true, false)[0] as OmniLight3D
	var stood: float = light.position.z
	var caught: HookCatch = HookCatch.new()
	caught.kind = HookCatch.Kind.HANG
	caught.heavy = plug
	nest.hooked(caught)
	await physics_ticks(runner, 5)
	assert_float(absf((plug.get_node(^"View") as Node3D).position.z)).is_greater(0.005)
	assert_float(light.position.z).is_equal_approx(stood, 0.001)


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
