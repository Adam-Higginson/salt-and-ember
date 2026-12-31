extends GrappleSuite
## Things a claw pulls rather than being pulled to (#1141).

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


func _barrel_at(at: Vector3) -> LooseThing:
	var prop: StaticBody3D = (load("res://scenes/prototype/props/barrel.tscn") as PackedScene) \
			.instantiate() as StaticBody3D
	_beach.add_child(prop)
	prop.global_position = at
	return LooseThing.from(prop, 0.4)


# Fires at [param pull] by looking at it, as you would.
func _fire_at(pull: ClawPull) -> void:
	await _sight(pull.global_position)
	assert_object(_claw._find()).is_instanceof(ClawPull.Catch)
	_runner.simulate_action_press("use_tool")
	await _until(func() -> bool: return _claw.is_pulling_something())


func test_holding_on_brings_a_barrel_to_you_and_letting_go_leaves_it() -> void:
	await _start_claws()
	var here: Vector3 = _player.global_position
	var barrel: LooseThing = _barrel_at(here + Vector3(0, 0.3, -9))
	await physics_ticks(_runner, 40)
	await _fire_at(barrel.pull)
	await physics_ticks(_runner, 150)
	var near: float = barrel.global_position.distance_to(_player.global_position)
	assert_float(near).is_less(5.0)
	assert_bool(_player.controls_enabled).is_true()
	_runner.simulate_action_release("use_tool")
	await _until(func() -> bool: return _claw.state == Grapple.State.READY)
	assert_bool(_claw.is_pulling_something()).is_false()
	assert_vector(_player.global_position).is_equal_approx(here, Vector3.ONE * 0.6)


func test_a_quick_press_is_one_yank() -> void:
	await _start_claws()
	var here: Vector3 = _player.global_position
	var barrel: LooseThing = _barrel_at(here + Vector3(0, 0.3, -8))
	await physics_ticks(_runner, 40)
	var hauls: Array[int] = [0]
	barrel.pull.hauled.connect(func(_hand: Vector3, _delta: float) -> void: hauls[0] += 1)
	await _fire_at(barrel.pull)
	_runner.simulate_action_release("use_tool")
	await _until(func() -> bool: return _claw.state == Grapple.State.READY)
	await physics_ticks(_runner, 40)
	assert_int(hauls[0]).is_equal(0)
	assert_float(barrel.global_position.z).is_greater(here.z - 7.8)


func test_something_taken_away_while_you_pull_it_lets_you_go() -> void:
	await _start_claws()
	var barrel: LooseThing = _barrel_at(_player.global_position + Vector3(0, 0.3, -8))
	await physics_ticks(_runner, 40)
	await _fire_at(barrel.pull)
	barrel.queue_free()
	await _until(func() -> bool: return _claw.state == Grapple.State.READY)
	_runner.simulate_action_release("use_tool")
	assert_bool(_claw.can_fire()).is_true()


func test_a_wheel_spins_the_way_its_rim_is_pulled_and_runs_down() -> void:
	var wheel: Node3D = auto_free(Node3D.new())
	add_child(wheel)
	var turning: ClawWheel = ClawWheel.on(wheel, Vector3.RIGHT, 1.5)
	var pull: ClawPull = turning._pull
	pull.bite(Vector3(0, 1.5, 0))
	pull.yanked.emit(Vector3(0, 1.5, 8))
	var one_way: float = turning.spin
	assert_float(absf(one_way)).is_greater(1.0)
	turning._physics_process(1.0)
	assert_float(absf(turning.spin)).is_less(absf(one_way))
	turning.spin = 0.0
	wheel.rotation = Vector3.ZERO
	pull.yanked.emit(Vector3(0, 1.5, -8))
	assert_float(signf(turning.spin)).is_equal(-signf(one_way))


func test_you_lean_on_the_chain_and_stand_up_again_when_you_let_go() -> void:
	await _start_claws()
	var barrel: LooseThing = _barrel_at(_player.global_position + Vector3(0, 0.3, -9))
	await physics_ticks(_runner, 40)
	await _fire_at(barrel.pull)
	await physics_ticks(_runner, 3)
	assert_str(String(_claw._clip)).is_equal("Fish_Yank")
	await _until(func() -> bool: return _claw._clip == &"Fish_Brace")
	_runner.simulate_action_release("use_tool")
	await _until(func() -> bool: return _claw._clip.is_empty())
	assert_bool(_claw.is_pulling_something()).is_false()


func test_walking_away_with_the_chain_steps_backwards_with_the_arm_out() -> void:
	await _start_claws()
	var barrel: LooseThing = _barrel_at(_player.global_position + Vector3(0, 0.3, -9))
	await physics_ticks(_runner, 40)
	await _fire_at(barrel.pull)
	_runner.simulate_action_press("move_down")
	await _until(func() -> bool: return _claw._character.backing)
	assert_str(String(_claw._clip)).is_empty()
	assert_bool(_claw._is_arm_up()).is_true()
	assert_vector(_player.facing).is_equal_approx(Vector3.FORWARD, Vector3.ONE * 0.3)
	_runner.simulate_action_release("move_down")
	_runner.simulate_action_release("use_tool")
	await _until(func() -> bool: return not _claw.is_pulling_something())
	await physics_ticks(_runner, 3)
	assert_bool(_claw._character.backing).is_false()


func test_a_barrel_is_marked_to_pull_and_not_to_hold() -> void:
	await _start_claws()
	var barrel: LooseThing = _barrel_at(_player.global_position + Vector3(0, 0, -6))
	await physics_ticks(_runner, 30)
	await _sight(barrel.global_position)
	await _until(func() -> bool: return _claw.aim != null)
	assert_str(_claw._prompt()).is_equal("Pull")
