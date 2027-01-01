extends GulletSuite
## The Gullet's three parts, played through (#1180).


func test_the_whole_fight_can_be_won_from_the_pillars() -> void:
	await _open()
	var won: Array[float] = []
	_gullet.beaten.connect(func(quality: float) -> void: won.append(quality))
	assert_bool(await _until(func() -> bool: return _gullet.step == Gullet.Step.TORRENT)).is_true()
	await _picture("torrent")
	await _stay_alive_until(Gullet.Step.OPEN)
	await _tear(0)
	assert_int(_gullet.part).is_equal(2)
	await _picture("torn")
	# It comes up somewhere else, and an arm has to be cut before it opens again.
	assert_bool(await _until(func() -> bool: return _gullet.step == Gullet.Step.UNDER)).is_true()
	assert_bool(await _until(func() -> bool: return _gullet.step == Gullet.Step.RISING)).is_true()
	assert_float(_gullet.body.position.z).is_greater(0.0)
	await _stay_alive_until(Gullet.Step.SLAM)
	assert_bool(await _until(func() -> bool: return _dodges() and _gullet.tendril.act == GulletTendril.Act.STUCK, 600)).is_true()
	await _picture("stuck")
	while _gullet.tendril.can_be_cut():
		_gullet.tendril.take_cut()
	assert_bool(await _until(func() -> bool: return _gullet.step == Gullet.Step.OPEN)).is_true()
	assert_float(_gullet.body.position.z).is_less(0.0)
	await _tear(1)
	assert_int(_gullet.part).is_equal(3)
	assert_bool(await _until(func() -> bool: return _gullet.body.iron.is_exposed)).is_true()
	_put(_arena.safe_spot(Vector3(-20, 0, -4)))
	await _hang(0)
	await _take(_gullet.body.iron)
	await _picture("iron")
	# Pulls while it is slack, and only holds on while it drinks.
	for i: int in 2400:
		if _gullet.body.iron.is_torn:
			break
		if _gullet.body.iron.is_braced:
			_runner.simulate_action_release("use_tool")
		else:
			_runner.simulate_action_press("use_tool")
		await physics_ticks(_runner, 1)
	_runner.simulate_action_release("use_tool")
	assert_bool(_gullet.body.iron.is_torn).is_true()
	assert_bool(await _until(func() -> bool: return not won.is_empty())).is_true()
	assert_array(won).has_size(1)
	assert_int(_gullet.step).is_equal(Gullet.Step.GONE)


func _tear(side: int) -> void:
	_put(_arena.safe_spot(Vector3(-20.0 if side == 0 else 20.0, 0, -4)))
	await physics_ticks(_runner, 5)
	await _hang(side)
	await _picture("hang")
	var plate: GulletPlate = _gullet.body.plates[side]
	var so_far: int = plate.times_cracked()
	await _take(plate)
	_runner.simulate_action_press("use_tool")
	await physics_ticks(_runner, 60)
	await _picture("pull")
	assert_bool(await _until(func() -> bool: return plate.is_torn or not plate.is_gripped, 300)).is_true()
	_runner.simulate_action_release("use_tool")
	_hook.release(0.0)
	# Each crack shakes them off, and it has to be got at again for the next.
	assert_bool(plate.is_torn or plate.times_cracked() == so_far + 1).is_true()
	if not plate.is_torn:
		assert_bool(plate.is_exposed).is_false()
		await _open_up()
		await _tear(side)


# Lives through whatever it does until it lies open again, cutting any arm that sticks.
func _open_up() -> void:
	assert_bool(await _until(func() -> bool:
		_dodges()
		duellist_of(_player).hearts.refill()
		if _gullet.tendril.can_be_cut():
			_gullet.tendril.take_cut()
		return _gullet.step == Gullet.Step.OPEN, 3600)).is_true()


# Steps out from under whatever is coming, by hand: this is about the order of things.
func _dodges() -> bool:
	if _gullet.tendril.act == GulletTendril.Act.RAISED and _gullet.tendril.clock > 1.2:
		var aside: Vector3 = _gullet.tendril.global_basis.x * 2.2
		var at: Vector3 = _arena.to_local(_gullet.tendril.nearest(_player.global_position) + aside)
		_put(_arena.safe_spot(at))
	return true


func _stay_alive_until(step: Gullet.Step) -> void:
	assert_bool(await _until(func() -> bool:
		_dodges()
		duellist_of(_player).hearts.refill()
		return _gullet.step == step)).is_true()
