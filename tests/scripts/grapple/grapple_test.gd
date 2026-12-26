extends GrappleSuite
## Tests what the launchers bite, and the pull, the hang and the climb (#873).


func test_it_bites_wood_rope_and_iron_but_never_stone() -> void:
	for surface: String in ["wood", "rope", "iron"]:
		assert_bool(HookAim.bites(_block(surface))).is_true()
	assert_bool(HookAim.bites(_block("stone"))).is_false()
	assert_bool(HookAim.bites(_block(""))).is_false()


func test_it_stops_you_dead_where_it_bit_and_you_climb_from_there() -> void:
	await _start(Vector3(16, 0.1, 6))
	await _sight(Vector3(18, 2, 18))
	var caught: HookCatch = _hook.aim
	assert_int(caught.kind).is_equal(HookCatch.Kind.HANG)

	await _click()
	await _until(func() -> bool: return _hook.state == Grapple.State.HANGING)

	assert_float(_player.global_position.distance_to(caught.goal)).is_less(0.15)
	assert_float(_player.velocity.length()).is_equal(0.0)
	await physics_ticks(_runner, 40)
	assert_float(_player.global_position.distance_to(caught.goal)).is_less(0.15)

	await press(_runner, "jump")
	await _until(func() -> bool: return _is_down())
	_is_free()
	assert_float(_player.global_position.y).is_greater(3.0)


func test_aiming_lets_go_of_whatever_you_were_locked_on_to() -> void:
	await _start(Vector3(16, 0.1, 6))
	var lock: LockOn = _player.get_node("LockOn") as LockOn
	_beach.crab.global_position = _player.global_position + Vector3(0, 0, 4.0)
	await physics_ticks(_runner, 2)
	lock.press()
	assert_object(_player.lock_target).is_same(_beach.crab)

	await _sight(Vector3(18, 2, 18))

	assert_object(_player.lock_target).is_null()
	assert_int(_hook.aim.kind).is_equal(HookCatch.Kind.HANG)


func test_the_pull_is_straight_and_accelerates_hardest_at_the_start() -> void:
	await _start(Vector3(-2, 0.1, -6))
	await _sight(Vector3(-7, 4, -13))
	var goal: Vector3 = _hook.aim.goal
	await _click()
	await _until(func() -> bool: return _hook.state == Grapple.State.PULLING)
	var from: Vector3 = _player.global_position
	var speeds: Array[float] = []
	var astray: float = 0.0
	while _hook.state == Grapple.State.PULLING and speeds.size() < 200:
		speeds.append(_player.velocity.length())
		astray = maxf(astray, _player.global_position.distance_to(
				Geometry3D.get_closest_point_to_segment(_player.global_position, from, goal)))
		await physics_ticks(_runner, 1)

	assert_float(astray).is_less(0.4)
	var third: int = floori(speeds.size() / 3.0)
	assert_int(third).is_greater(0)
	var early: float = speeds[third] - speeds[0]
	var later: float = speeds[third * 2] - speeds[third]
	assert_float(early).is_greater(later)
	assert_float(speeds[third]).is_greater(_hook.pull_speed * 0.65)
	assert_float(speeds.max()).is_less_equal(_hook.pull_speed + 0.1)


func test_from_where_you_hang_you_can_aim_and_fire_again() -> void:
	await _start(Vector3(-2, 0.1, -6))
	await _sight(Vector3(-7, 4, -13))
	await _click()
	await _until(func() -> bool: return _hook.state == Grapple.State.HANGING)
	var first: Vector3 = _player.global_position

	# Past the very mast they're hanging on.
	await _sight(Vector3(-16, 4, -20), 40)
	assert_int(_hook.aim.kind).is_equal(HookCatch.Kind.HANG)
	await _click()
	await _until(func() -> bool: return _hook.state == Grapple.State.PULLING)
	await _until(func() -> bool: return _hook.state == Grapple.State.HANGING)

	assert_float(_player.global_position.distance_to(first)).is_greater(6.0)


func test_one_hand_holds_on_until_the_other_hook_bites() -> void:
	await _start(Vector3(-2, 0.1, -6))
	await _sight(Vector3(-7, 4, -13))
	await _click()
	await _until(func() -> bool: return _hook.state == Grapple.State.HANGING)
	var held: HookLauncher = _gun(HookLauncher.Mode.HELD)
	await _sight(Vector3(-16, 4, -20), 40)

	await _click()

	assert_int(_hook.state).is_equal(Grapple.State.OUT)
	assert_int(held.mode).is_equal(HookLauncher.Mode.HELD)
	assert_bool(_gun(HookLauncher.Mode.OUT).left).is_not_equal(held.left)
	# Letting go of aim must not put the player in front of the flying hook.
	_runner.simulate_action_release("interact")
	await _until(func() -> bool: return _hook.state == Grapple.State.TAUT)
	assert_float(_player.camera_rig.shoulder).is_greater(0.9)
	assert_int(held.mode).is_equal(HookLauncher.Mode.HELD)
	await _until(func() -> bool: return _hook.state == Grapple.State.PULLING)
	assert_int(held.mode).is_not_equal(HookLauncher.Mode.HELD)
	assert_bool(_gun(HookLauncher.Mode.HELD).left).is_not_equal(held.left)


func test_missing_from_a_hang_leaves_you_hanging_where_you_were() -> void:
	await _start(Vector3(16, 0.1, 6))
	await _sight(Vector3(18, 2, 18))
	await _click()
	await _until(func() -> bool: return _hook.state == Grapple.State.HANGING)
	var hung: Vector3 = _player.global_position
	var miss: HookCatch = HookCatch.new()
	miss.kind = HookCatch.Kind.MISS
	miss.point = hung + Vector3(0, 3, -8)

	assert_bool(_hook.fire_at(miss)).is_true()
	await _until(func() -> bool: return _hook.state == Grapple.State.HANGING)

	assert_float(_player.global_position.distance_to(hung)).is_less(0.15)
	await press(_runner, "jump")
	await _until(func() -> bool: return _is_down())
	assert_float(_player.global_position.y).is_greater(3.0)


func test_the_chain_gets_heavier_the_further_it_goes() -> void:
	var gun: HookLauncher = HookLauncher.new()
	add_child(gun)
	auto_free(gun)
	gun.fire(Vector3.ZERO)
	gun.carry(Vector3(0, 0, -20), 0.05)
	var first: float = gun.tip.length()
	gun.tip = Vector3(0, 0, -15)
	gun.carry(Vector3(0, 0, -20), 0.05)

	assert_float(gun.tip.length() - 15.0).is_between(0.1, first * 0.8)


func test_letting_go_of_a_hang_drops_you_on_your_feet() -> void:
	await _start(Vector3(-2, 0.1, -6))
	await _sight(Vector3(-7, 4, -13))
	await _click()
	_runner.simulate_action_release("interact")
	await _until(func() -> bool: return _hook.state == Grapple.State.HANGING)
	await physics_ticks(_runner, 3)

	await _click()

	_is_free()
	await _until(func() -> bool: return _player.is_on_floor())


func test_a_miss_comes_back_and_leaves_you_where_you_were() -> void:
	await _start(FAR_OUT)
	await _sight(Vector3(23, 3, 3.5))
	assert_int(_hook.aim.kind).is_equal(HookCatch.Kind.MISS)

	await _click()
	await _until(func() -> bool: return _hook.state == Grapple.State.READY)

	_is_free()
	assert_float(_player.global_position.distance_to(FAR_OUT)).is_less(0.5)


func test_a_tap_still_does_what_the_button_does_and_a_hold_only_aims() -> void:
	await _start(Vector3(3, 0.1, 12.6))
	_player.face_towards(_beach.fish_barrel.global_position)
	await physics_ticks(_runner, 6)

	_runner.simulate_action_press("interact")
	await physics_ticks(_runner, 30)
	assert_bool(_hook.is_aiming()).is_true()
	_runner.simulate_action_release("interact")
	await physics_ticks(_runner, 6)
	assert_bool(_has(TestBeach.HERRING.id)).is_false()

	_runner.simulate_action_press("interact")
	await physics_ticks(_runner, 3)
	_runner.simulate_action_release("interact")
	await physics_ticks(_runner, 6)
	assert_bool(_has(TestBeach.HERRING.id)).is_true()
