extends GrappleSuite
## Both claws at once (#1141), on the test beach with the experiment's launchers in hand.

var _claw: Clawshot = null


func _start_claws() -> void:
	await _start(FAR_OUT)
	var plain: Grapple = _hook
	_claw = Clawshot.new()
	_claw.player = plain.player
	_claw.sneaker = plain.sneaker
	plain.free()
	_beach.add_child(_claw)
	_hook = _claw
	await physics_ticks(_runner, 4)


func _hold(at: Vector3) -> HookCatch:
	var caught: HookCatch = HookCatch.new()
	caught.kind = HookCatch.Kind.HANG
	caught.point = at
	caught.goal = at + Vector3(0, -1.5, 0)
	caught.out = Vector3.BACK
	return caught


func _wall_at(at: Vector3, leaning: float = 0.0) -> void:
	var wall: StaticBody3D = _block("wood")
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(8, 30, 1)
	shape.shape = box
	wall.add_child(shape)
	_beach.add_child(wall)
	wall.global_position = at
	wall.rotation.x = leaning
	await physics_ticks(_runner, 2)


# You reach the wall with the second claw still in the air, and press fire again.
func test_a_third_shot_never_leaves_you_stuck_with_both_claws_out() -> void:
	await _start_claws()
	var here: Vector3 = _player.global_position
	assert_bool(_claw.fire_at(_hold(here + Vector3(0, 8, -8)))).is_true()
	await _until(func() -> bool: return _claw.state == Grapple.State.PULLING)
	assert_bool(_claw.fire_at(_hold(here + Vector3(8, 14, -8)))).is_true()
	_claw._weight = null
	_claw._hanging = true
	_claw._enter(Grapple.State.HANGING)
	_claw.fire_at(_hold(here + Vector3(-8, 14, -8)))
	var out_for: int = 0
	for i: int in 120:
		await physics_ticks(_runner, 1)
		out_for = out_for + 1 if _claw.state == Grapple.State.OUT else 0
	assert_int(out_for).is_equal(0)


# Close to a wall the middle of the view only ever meets it just over your head.
func test_looking_up_a_wall_reaches_past_the_hold_beside_you() -> void:
	await _start_claws()
	var here: Vector3 = _player.global_position
	await _wall_at(here + Vector3(0, 10, -2))
	var from: Vector3 = here + Vector3(0, 1.3, 0)
	var eye: Transform3D = Transform3D(Basis.looking_at(Vector3(0, 1, -1)), from)
	var aim: ClawAim = ClawAim.new(_player)
	var beside: HookCatch = aim.find(eye)
	aim.climb_reach = 7.0
	var above: HookCatch = aim.find(eye)
	assert_int(beside.kind).is_equal(HookCatch.Kind.HANG)
	assert_float(above.point.y).is_greater(beside.point.y + 2.0)
	# Looking level at the same wall, you get what you're looking at.
	var level: Transform3D = Transform3D(Basis.looking_at(Vector3.FORWARD), from)
	assert_float(aim.find(level).point.y).is_equal_approx(from.y, 0.5)


# Too near to fire at the rock beside you, you can still fire at the rock above it.
func test_looking_up_a_wall_you_are_right_against_still_finds_a_hold() -> void:
	await _start_claws()
	var here: Vector3 = _player.global_position
	await _wall_at(here + Vector3(0, 10, -1.4))
	var from: Vector3 = here + Vector3(0, 1.3, 0)
	var eye: Transform3D = Transform3D(Basis.looking_at(Vector3(0, 1, -1)), from)
	var aim: ClawAim = ClawAim.new(_player)
	assert_int(aim.find(eye).kind).is_equal(HookCatch.Kind.MISS)
	aim.climb_reach = 7.0
	var above: HookCatch = aim.find(eye)
	assert_int(above.kind).is_equal(HookCatch.Kind.HANG)
	assert_float(above.point.y).is_greater(from.y + HookAim.NEAREST)


# The arm would otherwise swing the camera down to the ground behind them.
func test_looking_up_keeps_the_camera_up_and_still_looks_where_you_look() -> void:
	await _start_claws()
	var rig: CameraRig = _player.camera_rig
	rig.look_up = 50.0
	rig.pitch = deg_to_rad(45.0)
	rig.head_tilt = 0.0
	_claw.set_physics_process(false)
	await physics_ticks(_runner, 30)
	var low: float = rig.camera.global_position.y
	var near: float = rig.camera.global_position.distance_to(rig.global_position)
	assert_float(near).is_less(rig.zoom - 0.3)
	rig.head_tilt = 22.0
	await physics_ticks(_runner, 30)
	assert_float(rig.camera.global_position.y).is_greater(low)
	# The ground no longer cuts the arm short.
	assert_float(rig.camera.global_position.distance_to(rig.global_position)) \
			.is_greater(rig.zoom - 0.2)
	var looks: float = asin(-rig.camera.global_basis.z.y)
	assert_float(rad_to_deg(looks)).is_equal_approx(45.0, 1.0)


# Rock that slopes out under your feet isn't ground, so it mustn't put you down.
func test_a_cliff_that_leans_leaves_you_hanging_from_it() -> void:
	await _start_claws()
	var here: Vector3 = _player.global_position
	await _wall_at(here + Vector3(0, 10, -4), deg_to_rad(-15.0))
	var from: Vector3 = here + Vector3(0, 1.3, 0)
	var eye: Transform3D = Transform3D(Basis.looking_at(Vector3(0, 1.8, -1)), from)
	var caught: HookCatch = ClawAim.new(_player).find(eye)
	assert_int(caught.kind).is_equal(HookCatch.Kind.HANG)
	Input.action_press(&"use_tool")
	assert_bool(_claw.fire_at(caught)).is_true()
	await physics_ticks(_runner, 150)
	Input.action_release(&"use_tool")
	assert_int(_claw.state).is_equal(Grapple.State.HANGING)
	assert_float(_player.global_position.y).is_greater(here.y + 1.5)


# A block with its edge above the claw, and too little room to stand right at the lip.
func _cliff_with_a_top(here: Vector3) -> HookCatch:
	await _wall_at(here + Vector3(0, -8.5, -4))
	var lip: StaticBody3D = _block("wood")
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(8, 1, 6)
	shape.shape = box
	lip.add_child(shape)
	_beach.add_child(lip)
	lip.global_position = here + Vector3(0, 6, -6.7)
	await physics_ticks(_runner, 2)
	var from: Vector3 = here + Vector3(0, 1.3, 0)
	var to: Vector3 = here + Vector3(0, 4.2, -3.5)
	var aim: ClawAim = ClawAim.new(_player)
	var plain: HookCatch = aim.find(Transform3D(Basis.looking_at(to - from), from))
	assert_bool(plain.has_top).is_false()
	aim.climb_reach = 0.1
	return aim.find(Transform3D(Basis.looking_at(to - from), from))


func _climbs_over(asking: StringName) -> void:
	await _start_claws()
	var here: Vector3 = _player.global_position
	var caught: HookCatch = await _cliff_with_a_top(here)
	assert_bool(caught.has_top).is_true()
	Input.action_press(&"use_tool")
	assert_bool(_claw.fire_at(caught)).is_true()
	await _until(func() -> bool: return _claw.state == Grapple.State.HANGING)
	Input.action_release(&"use_tool")
	await physics_ticks(_runner, 30)
	_player.camera_rig.yaw = 0.0
	_runner.simulate_action_press(asking)
	await physics_ticks(_runner, 40)
	_runner.simulate_action_release(asking)
	await physics_ticks(_runner, 40)
	assert_bool(_player.is_on_floor()).is_true()
	assert_float(_player.global_position.y).is_equal_approx(caught.top.y, 0.3)


func test_pushing_on_from_a_hang_gets_you_over_the_top() -> void:
	await _climbs_over(&"move_up")


func test_jumping_from_a_hang_gets_you_over_the_top() -> void:
	await _climbs_over(&"jump")


# Climbing hand over hand, you never let go of fire: that's no slingshot.
func test_holding_on_after_the_second_claw_hauls_you_to_it() -> void:
	await _swing_free(0.0)
	var here: Vector3 = _player.global_position
	_runner.simulate_action_press("lock_on")
	await physics_ticks(_runner, 3)
	Input.action_press(&"use_tool")
	assert_bool(_claw.fire_at(_hold(here + Vector3(9, 4, -4)))).is_true()
	await _until(func() -> bool: return _claw.is_between())
	await _until(func() -> bool: return not _claw.is_between())
	_runner.simulate_action_release("lock_on")
	assert_bool(_claw._held).is_true()
	await physics_ticks(_runner, 60)
	Input.action_release(&"use_tool")
	assert_bool(_claw._held or _claw._hanging).is_true()
	assert_float(_player.global_position.x).is_greater(here.x + 4.0)


# Something in the way of the winch isn't a reason to lose your hold.
func test_a_winch_that_pulls_you_against_something_leaves_you_on_the_chain() -> void:
	await _start_claws()
	var here: Vector3 = _player.global_position
	_player.global_position = here + Vector3.UP * 4.0
	await _block_of("wood", here + Vector3(0, 8.2, 0), Vector3(6, 1, 6))
	Input.action_press(&"use_tool")
	assert_bool(_claw.fire_at(_hold(here + Vector3(0, 13, 0)))).is_true()
	await _until(func() -> bool: return _claw.state == Grapple.State.PULLING)
	await physics_ticks(_runner, 120)
	assert_bool(_claw._held).is_true()
	assert_bool(_claw._stalled).is_true()
	assert_float(_player.global_position.y).is_greater(here.y + 2.0)
	Input.action_release(&"use_tool")
	await physics_ticks(_runner, 4)
	assert_bool(_claw._stalled).is_false()


# Hauls up to [param at] still pushing on, and gives back the top it was making for.
func _hauled_over(at: Vector3) -> float:
	var from: Vector3 = _player.global_position + Vector3(0, 1.3, 0)
	var aim: ClawAim = ClawAim.new(_player)
	aim.climb_reach = 0.1
	var caught: HookCatch = aim.find(Transform3D(Basis.looking_at(at - from), from))
	assert_bool(caught.has_top).is_true()
	_player.camera_rig.yaw = 0.0
	Input.action_press(&"use_tool")
	Input.action_press(&"move_up")
	assert_bool(_claw.fire_at(caught)).is_true()
	await _until(func() -> bool: return _claw._over_left > 0.0)
	Input.action_release(&"use_tool")
	await _until(func() -> bool: return _player.is_on_floor())
	Input.action_release(&"move_up")
	await physics_ticks(_runner, 30)
	return caught.top.y


# Rock often stands up in front of the ledge behind it.
func test_a_lip_in_front_of_a_ledge_does_not_stop_you_getting_over() -> void:
	await _start_claws()
	var here: Vector3 = _player.global_position
	await _block_of("wood", here + Vector3(0, 3, -4), Vector3(8, 6, 0.3))
	await _block_of("wood", here + Vector3(0, 2.4, -7.2), Vector3(8, 4.8, 6))
	var top: float = await _hauled_over(here + Vector3(0, 5.7, -3.85))
	assert_float(top).is_equal_approx(here.y + 4.8, 0.1)
	assert_float(_player.global_position.y).is_equal_approx(top, 0.3)


func test_you_come_down_on_a_narrow_top_and_not_past_it() -> void:
	await _start_claws()
	var here: Vector3 = _player.global_position
	await _block_of("wood", here + Vector3(0, 3, -4.6), Vector3(3, 6, 1.5))
	var top: float = await _hauled_over(here + Vector3(0, 5.7, -3.85))
	assert_float(top).is_equal_approx(here.y + 6.0, 0.1)
	assert_float(_player.global_position.y).is_equal_approx(top, 0.3)


# A wall you hang against, with no edge to go over: here you'd once hung with nowhere to go.
func _hang_at_a_wall() -> Vector3:
	await _start_claws()
	var here: Vector3 = _player.global_position
	await _block_of("wood", here + Vector3(0, 10, -5.5), Vector3(24, 20, 1))
	var caught: HookCatch = _hold(here + Vector3(0, 9, -5))
	caught.out = Vector3.BACK
	_player.camera_rig.yaw = 0.0
	Input.action_press(&"use_tool")
	assert_bool(_claw.fire_at(caught)).is_true()
	await _until(func() -> bool: return _claw.state == Grapple.State.HANGING)
	Input.action_release(&"use_tool")
	await physics_ticks(_runner, 40)
	return _player.global_position


func test_pulling_back_at_a_wall_lets_you_down_the_chain_and_pushing_climbs_it() -> void:
	var hung: Vector3 = await _hang_at_a_wall()
	Input.action_press(&"move_down")
	await physics_ticks(_runner, 60)
	Input.action_release(&"move_down")
	var low: float = _player.global_position.y
	assert_float(low).is_less(hung.y - 1.5)
	# It stays as long as you made it.
	await physics_ticks(_runner, 60)
	assert_float(_player.global_position.y).is_equal_approx(low, 0.3)
	Input.action_press(&"move_up")
	await physics_ticks(_runner, 60)
	Input.action_release(&"move_up")
	assert_float(_player.global_position.y).is_greater(low + 0.8)
	assert_bool(_claw._held).is_true()


# You fetch up under a bulge in the rock, before the winch has you clear of what's below the claw.
func test_you_can_push_off_from_a_hang_under_a_bulge_in_the_rock() -> void:
	await _start_claws()
	var here: Vector3 = _player.global_position
	await _block_of("wood", here + Vector3(0, 10, -5.5), Vector3(24, 20, 1))
	await _block_of("wood", here + Vector3(0, 7.5, -4.4), Vector3(3, 0.3, 1.2))
	var caught: HookCatch = _hold(here + Vector3(0, 9, -5))
	caught.out = Vector3.BACK
	_player.camera_rig.yaw = 0.0
	Input.action_press(&"use_tool")
	assert_bool(_claw.fire_at(caught)).is_true()
	await _until(func() -> bool: return _claw.state == Grapple.State.HANGING)
	Input.action_release(&"use_tool")
	await physics_ticks(_runner, 40)
	assert_int(_claw.state).is_equal(Grapple.State.HANGING)
	var hung: Vector3 = _player.global_position
	Input.action_press(&"move_down")
	await physics_ticks(_runner, 60)
	Input.action_release(&"move_down")
	assert_float(_player.global_position.y).is_less(hung.y - 1.5)


func test_pushing_sideways_at_a_wall_runs_you_along_it() -> void:
	var hung: Vector3 = await _hang_at_a_wall()
	Input.action_press(&"move_down")
	await physics_ticks(_runner, 60)
	Input.action_release(&"move_down")
	Input.action_press(&"move_right")
	var furthest: Array[float] = [0.0]
	for tick: int in 90:
		await physics_ticks(_runner, 1)
		furthest[0] = maxf(furthest[0], _player.global_position.x - hung.x)
	Input.action_release(&"move_right")
	assert_float(furthest[0]).is_greater(2.0)
	assert_bool(_claw._held).is_true()


func test_holding_sprint_climbs_a_chain_that_hangs_free() -> void:
	await _swing_free(0.0)
	var was: float = _player.global_position.y
	Input.action_press(&"sprint")
	Input.action_press(&"move_up")
	await physics_ticks(_runner, 60)
	assert_float(_player.global_position.y).is_between(was + 0.9, was + 2.0)
	# Hand over hand as far as the claw, and no further.
	await physics_ticks(_runner, 900)
	Input.action_release(&"move_up")
	Input.action_release(&"sprint")
	assert_bool(_claw._held).is_true()
	assert_float(_claw.length).is_greater_equal(_claw.feel.shimmy_least - 0.01)


# The stick is rarely dead straight at the wall as you go over.
func test_pushing_along_the_wall_still_gets_you_on_to_a_wide_top() -> void:
	await _start_claws()
	var here: Vector3 = _player.global_position
	await _block_of("wood", here + Vector3(0, 3, -8.0), Vector3(16, 6, 8))
	var from: Vector3 = here + Vector3(0, 1.3, 0)
	var aim: ClawAim = ClawAim.new(_player)
	aim.climb_reach = 0.1
	var caught: HookCatch = aim.find(Transform3D(
			Basis.looking_at(here + Vector3(0, 5.7, -4.0) - from), from))
	assert_bool(caught.has_top).is_true()
	_player.camera_rig.yaw = 0.0
	Input.action_press(&"use_tool")
	Input.action_press(&"move_up")
	assert_bool(_claw.fire_at(caught)).is_true()
	await _until(func() -> bool: return _claw._over_left > 0.0)
	Input.action_release(&"use_tool")
	Input.action_release(&"move_up")
	# A little away from the wall, but not enough to mean no.
	_player.camera_rig.yaw = -0.25
	Input.action_press(&"move_right")
	await physics_ticks(_runner, 2)
	assert_float(_player.stick_direction().z).is_between(0.1, 0.29)
	await _until(func() -> bool: return _player.is_on_floor())
	Input.action_release(&"move_right")
	assert_float(_player.global_position.y).is_equal_approx(caught.top.y, 0.3)


# Letting go of the button at once mustn't waste the shot: it takes you off the ground.
func test_a_quick_press_from_the_ground_leaves_you_on_the_chain() -> void:
	await _start_claws()
	var here: Vector3 = _player.global_position
	await _wall_at(here + Vector3(0, 10, -5))
	assert_bool(_claw.fire_at(_hold(here + Vector3(0, 8, -4.5)))).is_true()
	await _until(func() -> bool: return _claw.state == Grapple.State.PULLING)
	await physics_ticks(_runner, 60)
	assert_int(_claw.state).is_equal(Grapple.State.PULLING)
	assert_bool(_player.is_on_floor()).is_false()
	# It lifts you clear and no further: the rest of the way is for the held button.
	assert_float(_player.global_position.y).is_less(here.y + 5.0)
	assert_bool(_claw.is_winding()).is_false()


# Swinging in clear air under a hold, going [param speed] at the bottom.
func _swing_free(speed: float) -> void:
	await _start_claws()
	var here: Vector3 = _player.global_position
	assert_bool(_claw.fire_at(_hold(here + Vector3(0, 12, 0)))).is_true()
	await _until(func() -> bool: return _claw.state == Grapple.State.PULLING)
	await _until(func() -> bool: return not _claw.is_winding())
	await physics_ticks(_runner, 60)
	_player.velocity = Vector3(0, 0, -speed)


func test_taking_in_chain_makes_a_swing_faster() -> void:
	await _swing_free(9.0)
	var long: float = _claw.length
	# The real button, with nothing but sky to fire at.
	_player.camera_rig.pitch = 0.6
	_runner.simulate_action_press("use_tool")
	await physics_ticks(_runner, 10)
	_runner.simulate_action_release("use_tool")
	await physics_ticks(_runner, 1)
	assert_float(_claw.length).is_less(long - 0.5)
	assert_float(_player.velocity.length()).is_greater(9.0)


func test_a_press_too_soon_for_the_second_claw_still_fires_it() -> void:
	await _swing_free(4.0)
	var under: Vector3 = _player.global_position
	assert_bool(_claw.fire_at(_hold(under + Vector3(0, 7, -9)))).is_true()
	await physics_ticks(_runner, 1)
	var shots: Array[int] = [0]
	_claw.took_hold.connect(func(_speed: float) -> void: shots[0] += 1)
	await _wall_at(_player.global_position + Vector3(0, 6, -14))
	_player.camera_rig.yaw = 0.0
	_player.camera_rig.pitch = 0.35
	assert_bool(_claw.fire()).is_false()
	await physics_ticks(_runner, 60)
	assert_int(shots[0]).is_equal(2)


func test_two_claws_throw_you_through_the_gap() -> void:
	await _swing_free(0.0)
	var here: Vector3 = _player.global_position
	_runner.simulate_action_press("lock_on")
	await physics_ticks(_runner, 3)
	assert_bool(_claw.is_aiming()).is_true()
	assert_bool(_claw.fire_at(_hold(here + Vector3(9, 4, -4)))).is_true()
	await _until(func() -> bool: return _claw.is_between())
	_runner.simulate_action_release("lock_on")
	await physics_ticks(_runner, 40)
	assert_bool(_claw.is_between()).is_true()
	Input.action_press(&"use_tool")
	await _until(func() -> bool: return not _claw.is_between())
	Input.action_release(&"use_tool")
	assert_float(_player.velocity.length()).is_between(6.0, _claw.feel.top_speed)
	assert_bool(_claw.is_flying()).is_true()


func _block_of(made_of: String, at: Vector3, size: Vector3) -> void:
	var body: StaticBody3D = _block(made_of)
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	_beach.add_child(body)
	body.global_position = at
	await physics_ticks(_runner, 2)


func _why_not_at(point: Vector3) -> ClawAim.Why:
	var from: Vector3 = _player.global_position + Vector3(0, 2.2, 1.5)
	var caught: HookCatch = _claw._finder.find(
			Transform3D(Basis.looking_at(point - from), from))
	var why: ClawAim.Why = (_claw._finder as ClawAim).why
	assert_bool(caught.kind == HookCatch.Kind.MISS).is_equal(why != ClawAim.Why.NONE)
	return why


func test_it_says_why_nothing_would_catch() -> void:
	await _start_claws()
	var here: Vector3 = _player.global_position
	# Short, to keep inside the beach's edge.
	_claw._finder.reach = 9.0
	await _block_of("wood", here + Vector3(0, 8, -8), Vector3(8, 16, 1))
	assert_int(_why_not_at(here + Vector3(0, 6, -8))).is_equal(ClawAim.Why.NONE)
	await _block_of("wood", here + Vector3(13, 8, 0), Vector3(1, 30, 30))
	assert_int(_why_not_at(here + Vector3(13, 6, 0))).is_equal(ClawAim.Why.TOO_FAR)
	await _block_of("stone", here + Vector3(0, 3, 9), Vector3(12, 12, 1))
	assert_int(_why_not_at(here + Vector3(0, 4, 9))).is_equal(ClawAim.Why.SKIDS)


# The rock behind a pot would hold the claw, but the pot is what you're looking at.
func test_a_claw_fired_at_a_pot_breaks_it_and_comes_back() -> void:
	await _start_claws()
	var here: Vector3 = _player.global_position
	await _wall_at(here + Vector3(0, 10, -9))
	var pot: Breakable = (load("res://scenes/props/breakables/pot_blue_wave.tscn") as PackedScene)\
			.instantiate() as Breakable
	_beach.add_child(pot)
	pot.global_position = here + Vector3(0, 1.0, -7)
	await physics_ticks(_runner, 2)
	var from: Vector3 = here + Vector3(0, 1.3, 0)
	var eye: Transform3D = Transform3D(Basis(), from).looking_at(pot.global_position + Vector3.UP * 0.2)
	var aimed: HookCatch = ClawAim.new(_player).find(eye)
	assert_int(aimed.kind).is_equal(HookCatch.Kind.MISS)
	assert_bool(_claw.fire_at(aimed)).is_true()
	await _until(func() -> bool: return pot.is_broken)
	assert_bool(pot.is_broken).is_true()
	assert_bool(_claw.is_pulling_something()).is_false()
	await _until(func() -> bool: return _claw.can_fire())
	assert_bool(_claw.can_fire()).is_true()
