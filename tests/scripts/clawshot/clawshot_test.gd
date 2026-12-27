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
