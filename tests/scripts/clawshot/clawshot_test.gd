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
	var wall: StaticBody3D = _block("wood")
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(8, 30, 1)
	shape.shape = box
	wall.add_child(shape)
	_beach.add_child(wall)
	wall.global_position = here + Vector3(0, 10, -2)
	await physics_ticks(_runner, 2)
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
