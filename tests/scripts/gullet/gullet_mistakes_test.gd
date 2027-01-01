extends GulletSuite
## What goes wrong in the Gullet costs a little and can always be put right (#1180).


func test_mistakes_cost_little_and_can_be_put_right() -> void:
	await _open(2)
	var hearts: Hearts = duellist_of(_player).hearts
	assert_bool(_gullet.body.plates[0].is_torn).is_true()
	# It is open, but they pull from the floor: it strains, and nothing breaks.
	await _stay_alive_until(Gullet.Step.SLAM)
	assert_bool(await _until(func() -> bool: return _dodges() and _gullet.tendril.act == GulletTendril.Act.STUCK, 600)).is_true()
	while _gullet.tendril.can_be_cut():
		_gullet.tendril.take_cut()
	await _stay_alive_until(Gullet.Step.OPEN)
	var plate: GulletPlate = _gullet.body.plates[1]
	_put(Vector3(5, 0.05, -2))
	await physics_ticks(_runner, 5)
	await _fire(func() -> Vector3: return plate.to_global(plate.rings[0].origin))
	_runner.simulate_action_press("use_tool")
	await physics_ticks(_runner, 90)
	_runner.simulate_action_release("use_tool")
	assert_int(plate.times_cracked()).is_equal(0)
	_hook.release(0.0)
	# They fall in: it puts them back on dry stone, half a heart poorer.
	hearts.refill()
	_put(Vector3(-14, GulletArena.DROWNS - 0.5, 0))
	await physics_ticks(_runner, 10)
	assert_float(_arena.to_local(_player.global_position).y).is_greater(-0.5)
	assert_int(hearts.halves).is_equal(hearts.max_halves - 1)
	# They lose: the same part again, whole, with what was torn off still off.
	var again: Array[int] = []
	_gullet.tried_again.connect(func() -> void: again.append(_gullet.part))
	duellist_of(_player).comes_back.call()
	assert_array(again).is_equal([2])
	assert_bool(_gullet.body.plates[0].is_torn).is_true()
	assert_bool(_gullet.body.plates[1].is_torn).is_false()
	assert_bool(_gullet.is_on()).is_true()


func test_the_way_home_can_be_walked() -> void:
	await _open()
	_gullet.be_gone()
	_put(Vector3(0, 0.05, 0))
	_player.camera_rig.look_along(Vector3.BACK)
	await walk(_runner, "move_up", 300)
	assert_float(_arena.to_local(_player.global_position).z).is_greater(14.0)
