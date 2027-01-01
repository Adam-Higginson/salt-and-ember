extends GameTestSuite
## The rope you swing on (#1204): what must hold however the sliders are set.

const TRIAL: String = "res://scenes/prototype/islands/rope_trial.tscn"
const ACTIONS: Array[StringName] = [&"move_up", &"move_down", &"move_left", &"move_right",
		&"sprint", &"jump", &"sneak"]

var _runner: GdUnitSceneRunner = null
var _player: Player3D = null
var _rope: RopeSwing = null


func before_test() -> void:
	_runner = scene_runner(TRIAL)
	var trial: RopeTrial = _runner.scene() as RopeTrial
	_player = trial.player
	_rope = trial.swing
	_rope.feel = _rope.feel.duplicate() as RopeSwingFeel
	# Up is towards the west bank, down towards the east one.
	_player.camera_rig.yaw = CameraRig.yaw_along(Vector3.LEFT)
	await physics_ticks(_runner, 6)


func after_test() -> void:
	for action: StringName in ACTIONS:
		_runner.simulate_action_release(action)


func test_timed_pushes_build_the_swing_and_holding_one_way_does_not() -> void:
	await _hang(0.0)
	_runner.simulate_action_press("move_up")
	var held: float = await _highest(360)
	_runner.simulate_action_release("move_up")
	assert_float(held).is_less(15.0)
	await _hang(0.0)
	assert_float(await _pump(360)).is_greater(30.0)


func test_it_never_goes_past_its_greatest_angle_or_lets_go() -> void:
	await _hang(0.0, Vector3(-30, 0, 0))
	var most: float = await _highest(120)
	most = maxf(most, await _pump(600))
	assert_float(most).is_less_equal(_rope.feel.max_angle + 1.0)
	assert_bool(_rope.is_riding()).is_true()


func test_the_speed_you_bring_is_kept_through_the_catch_and_the_leap() -> void:
	_place(Vector3(0.3, _rope.handhold().y - _rope.feel.hang_height, 0))
	_player.launch(Vector3(-4, 0, 0))
	await physics_ticks(_runner, 2)
	assert_bool(_rope.is_riding()).is_true()
	assert_float(_rope.swing_velocity().x).is_less(-3.0)
	await physics_ticks(_runner, 15)
	var was: Vector3 = _rope.swing_velocity()
	_rope.leap()
	assert_float(_player.velocity.x).is_less_equal(was.x + 0.3)
	assert_float(_player.velocity.y).is_greater(was.y + _rope.feel.kick * 0.5)
	assert_bool(_player.controls_enabled).is_true()
	# Not snatched straight back.
	await physics_ticks(_runner, 6)
	assert_bool(_rope.is_riding()).is_false()


func test_a_run_and_a_jump_crosses_from_either_bank() -> void:
	for side: float in [1.0, -1.0]:
		var towards: String = "move_up" if side > 0.0 else "move_down"
		_place(Vector3(6.5 * side, 8.15, 0))
		await physics_ticks(_runner, 10)
		_runner.simulate_action_press("sprint")
		assert_bool(await walk_until(_runner, towards,
				func() -> bool: return _player.global_position.x * side < 3.0)).is_true()
		_runner.simulate_action_press(towards)
		_runner.simulate_action_press("jump")
		await _until(func() -> bool: return _rope.is_riding())
		_runner.simulate_action_release("jump")
		_runner.simulate_action_release("sprint")
		_runner.simulate_action_release(towards)
		await _until(func() -> bool: return _rope.angle() > 20.0 \
				and _player.global_position.x * side < 0.0)
		await press(_runner, "jump")
		await _until(func() -> bool: return _player.is_on_floor())
		# Up on the far bank, not down in the brook.
		assert_float(_player.global_position.x * side).is_less(-2.2)
		assert_float(_player.global_position.y).is_greater(8.0)


func test_a_jump_pressed_just_before_the_catch_is_not_lost() -> void:
	var leapt: Array[bool] = []
	_rope.released.connect(func(how: bool) -> void: leapt.append(how))
	_place(Vector3(1.6, _rope.handhold().y - _rope.feel.hang_height + 0.3, 0))
	_player.launch(Vector3(-8, 1, 0))
	await physics_ticks(_runner, 1)
	await press(_runner, "jump")
	await physics_ticks(_runner, 20)
	assert_array(leapt).contains_exactly([true])


func test_only_a_near_miss_is_helped_onto_the_landing() -> void:
	var from: Vector3 = Vector3(0, 9, 0)
	var edge: float = _rope.landings[1].global_position.x
	var up: float = 3.0
	var fall: float = _player.get_gravity().length()
	var seconds: float = (up + sqrt(up * up + 2.0 * fall * (from.y - 8.1))) / fall
	var helped: int = 0
	for step: int in 80:
		var speed: Vector3 = Vector3(-0.1 * step - 0.6, up, 0)
		var short: float = speed.x * seconds - edge
		var near: bool = short > 0.0 and short <= _rope.feel.nudge_reach
		var after: Vector3 = _rope._nudged(from, speed)
		assert_bool(after.is_equal_approx(speed)).is_equal(not near)
		if near:
			helped += 1
			assert_float(after.x * seconds).is_equal_approx(edge, 0.05)
	assert_int(helped).is_greater(0)


func test_a_tap_of_sneak_drops_and_holding_it_steadies() -> void:
	await _hang(35.0)
	_runner.simulate_action_press("sneak")
	await physics_ticks(_runner, 150)
	assert_float(await _highest(90)).is_less(12.0)
	_runner.simulate_action_release("sneak")
	await physics_ticks(_runner, 3)
	assert_bool(_rope.is_riding()).is_true()
	await press(_runner, "sneak")
	await physics_ticks(_runner, 3)
	assert_bool(_rope.is_riding()).is_false()
	assert_bool(_player.is_physics_processing()).is_true()
	assert_bool(_player.controls_enabled).is_true()


func test_a_looser_body_changes_neither_the_swing_nor_the_leap() -> void:
	var paths: Array[PackedVector3Array] = []
	var tips: Array[float] = []
	var model: Node3D = _player.get_node(^"Model") as Node3D
	for loose: float in [0.0, 2.0]:
		_rope.feel.body_looseness = loose
		_rope.feel.leg_throw = loose * 0.5
		_rope.feel.arm_give = loose * 0.05
		await _hang(30.0, Vector3(-3, 0, 0))
		var path: PackedVector3Array = []
		var tip: float = 0.0
		for i: int in 40:
			await physics_ticks(_runner, 1)
			path.append(_player.global_position)
			tip += model.global_basis.y.angle_to(
					_player.global_position.direction_to(_rope.global_position))
		_rope.leap()
		for i: int in 20:
			await physics_ticks(_runner, 1)
			path.append(_player.global_position)
		paths.append(path)
		tips.append(tip)
	# The body did hang differently, and the player went exactly the same way.
	assert_float(absf(tips[1] - tips[0])).is_greater(0.2)
	for i: int in paths[0].size():
		assert_vector(paths[1][i]).is_equal_approx(paths[0][i], Vector3.ONE * 0.001)


func test_the_body_is_handed_back_after_a_dry_landing_and_a_wet_one_is_none() -> void:
	# Out at speed to the far bank, then a dead hang straight down into the brook.
	for speed: float in [5.6, 0.0]:
		await _hang(0.0, Vector3(-speed, 0, 0))
		if speed > 0.0:
			await _until(func() -> bool: return _rope.angle() > 20.0 \
					and _player.global_position.x < 0.0)
		_rope.leap()
		var seen: Array[RopeLeap.Phase] = []
		await _until(func() -> bool:
			seen.append(_rope.leap_phase())
			return _rope.leap_phase() == RopeLeap.Phase.NONE)
		assert_bool(seen.has(RopeLeap.Phase.LANDING)).is_equal(speed > 0.0)
		assert_bool(_player.controls_enabled).is_true()


func test_a_dry_landing_is_heard_and_the_camera_comes_home() -> void:
	var thuds: Array[bool] = []
	var contact: Node = _player.get_node("GroundContact")
	contact.connect(&"sounded", func(_surface: StringName, landing: bool, _skid: bool) -> void:
		thuds.append(landing))
	await _hang(0.0, Vector3(-5.6, 0, 0))
	await _until(func() -> bool: return _rope.angle() > 20.0 and _player.global_position.x < 0.0)
	assert_float(_player.camera_rig.ride_hold).is_greater(0.0)
	thuds.clear()
	_rope.leap()
	await _until(func() -> bool: return _player.is_on_floor())
	await physics_ticks(_runner, 40)
	assert_bool(thuds.has(true)).is_true()
	assert_float(_player.camera_rig.ride_hold).is_zero()
	assert_float(_player.camera_rig.ride_back).is_zero()


func test_a_catch_or_anyone_taking_the_controls_ends_the_leap() -> void:
	await _hang(0.0)
	_rope.leap()
	await physics_ticks(_runner, 3)
	assert_int(_rope.leap_phase()).is_equal(RopeLeap.Phase.FLIGHT)
	_rope.take()
	assert_int(_rope.leap_phase()).is_equal(RopeLeap.Phase.NONE)
	_rope.leap()
	await physics_ticks(_runner, 3)
	var held: int = _player.take_controls()
	await physics_ticks(_runner, 20)
	assert_int(_rope.leap_phase()).is_equal(RopeLeap.Phase.NONE)
	_player.give_back_controls(held)


func test_braking_in_mid_leap_doesnt_let_you_save_before_you_land() -> void:
	await _hang(0.0, Vector3(6, 0, 0))
	await physics_ticks(_runner, 20)
	_rope.leap()
	# Back against the way they are flying, and not back onto the rope.
	_rope.catching = false
	_runner.simulate_action_press("move_up" if _player.velocity.x > 0.0 else "move_down")
	await physics_ticks(_runner, 5)
	assert_bool(_player.is_on_floor()).is_false()
	assert_bool(_rope.is_busy()).is_true()
	await _until(func() -> bool: return _player.is_on_floor())
	await physics_ticks(_runner, 2)
	assert_bool(_rope.is_busy()).is_false()


func test_being_put_back_takes_the_arms_off_the_rope() -> void:
	# The trial's greybox body has no pose of its own, so it is given one arm to hold with.
	var pose: RopePose = RopePose.new()
	var arm: ArmReach = ArmReach.new()
	auto_free(pose)
	auto_free(arm)
	pose._arms.append(arm)
	_rope._pose = pose
	arm.amount = 1.0
	_rope.let_go_now()
	assert_float(arm.amount).is_equal(0.0)


func test_being_put_back_leaves_none_of_the_swings_view() -> void:
	await _hang(20.0)
	await physics_ticks(_runner, 40)
	assert_float(_player.camera_rig.ride_hold).is_greater(0.0)
	var arm: SpringArm3D = _player.camera_rig.get_node(^"Pitch/SpringArm3D") as SpringArm3D
	assert_float(arm.spring_length).is_greater(_player.camera_rig.zoom + 0.2)
	_rope.let_go_now()
	assert_float(arm.spring_length).is_equal_approx(_player.camera_rig.zoom, 0.01)
	assert_float(_player.camera_rig.ride_hold).is_equal(0.0)
	assert_float(_player.camera_rig.ride_back).is_equal(0.0)
	await physics_ticks(_runner, 2)
	assert_float(_player.camera_rig.ride_hold).is_equal(0.0)


func test_you_can_walk_out_of_the_water_to_either_bank() -> void:
	for side: float in [1.0, -1.0]:
		_place(Vector3(0, 7.05, 4.5 * side))
		await physics_ticks(_runner, 20)
		assert_bool(await walk_until(_runner, "move_down" if side > 0.0 else "move_up",
				func() -> bool: return _player.global_position.x * side > 3.0 \
						and _player.global_position.y > 8.0)).is_true()


func _place(at: Vector3) -> void:
	_rope.drop()
	_player.global_position = at
	_player.reset_motion()
	_player.reset_physics_interpolation()


# Onto the rope at [param degrees] towards the east bank, going [param moving].
func _hang(degrees: float, moving: Vector3 = Vector3.ZERO) -> void:
	_rope.drop()
	await physics_ticks(_runner, 1)
	var down: float = _rope.feel.handhold + _rope.feel.hang_height
	var way: Vector3 = Vector3(sin(deg_to_rad(degrees)), -cos(deg_to_rad(degrees)), 0)
	_place(_rope.global_position + way * down)
	_player.velocity = moving
	_rope.take()


func _highest(ticks: int) -> float:
	var most: float = 0.0
	for i: int in ticks:
		await physics_ticks(_runner, 1)
		most = maxf(most, _rope.angle())
	return most


# Pushes with the swing, whichever way it is going. Gives the highest it got.
func _pump(ticks: int) -> float:
	var most: float = 0.0
	for i: int in ticks:
		var west: bool = _rope.swing_velocity().x < 0.0
		_runner.simulate_action_release("move_down" if west else "move_up")
		_runner.simulate_action_press("move_up" if west else "move_down")
		await physics_ticks(_runner, 1)
		most = maxf(most, _rope.angle())
	_runner.simulate_action_release("move_up")
	_runner.simulate_action_release("move_down")
	return most


func _until(ready: Callable) -> void:
	for i: int in 400:
		if ready.call():
			return
		await physics_ticks(_runner, 1)
	fail("It never happened")
