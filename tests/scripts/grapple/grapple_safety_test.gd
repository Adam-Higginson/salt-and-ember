extends GrappleSuite
## Tests that a launcher never takes you through anything or leaves you stuck, and
## what it does to lines, food and the crab (#873).


func test_a_wall_in_the_way_stops_you_and_lets_you_go() -> void:
	await _start(FAR_OUT)
	var wall: StaticBody3D = static_box(Vector3(12, 8, 0.4), Vector3(12, 4, 9))
	_beach.add_child(wall)
	auto_free(wall)
	await physics_ticks(_runner, 2)
	var caught: HookCatch = HookCatch.new()
	caught.kind = HookCatch.Kind.LAND
	caught.point = Vector3(12, 1, 2)
	caught.goal = Vector3(12, 0, 2)

	_hook.fire_at(caught)
	await _until_down()

	_is_free()
	assert_float(_player.global_position.z).is_greater(9.2)


func test_letting_go_part_way_gives_you_back_your_controls() -> void:
	await _start_pulling()

	await press(_runner, "jump")

	_is_free()
	assert_int(_hook.state).is_not_equal(Grapple.State.PULLING)


func test_being_hurt_frees_you() -> void:
	await _start_pulling()

	duellist_of(_player).hurt.emit(1)
	await physics_ticks(_runner, 3)

	_is_free()
	assert_int(_hook.state).is_not_equal(Grapple.State.PULLING)


func test_a_blow_while_the_chain_is_out_is_over_once_it_lifts_you() -> void:
	await _start(FAR_OUT)
	var caught: HookCatch = HookCatch.new()
	caught.kind = HookCatch.Kind.LAND
	caught.point = Vector3(12, 1, 2)
	caught.goal = Vector3(12, 0, 2)
	assert_bool(_hook.fire_at(caught)).is_true()
	# Nothing else counts it down while the hook has you.
	await _until(func() -> bool:
		if _hook.state == Grapple.State.OUT:
			_player.knock_back(Vector3.RIGHT, 5.0)
		return _hook.state == Grapple.State.PULLING)

	assert_bool(_player.is_stumbling()).is_false()
	await _until_down()
	_is_free()


func test_being_moved_away_frees_you() -> void:
	await _start_pulling()

	# As a defeat does, back to the landing.
	_player.global_position = Vector3(3, 0.2, 17)
	await physics_ticks(_runner, 3)

	_is_free()
	assert_float(_player.global_position.distance_to(Vector3(3, 0.2, 17))).is_less(1.0)


func test_hooking_a_line_rides_it_from_there() -> void:
	await _start(Vector3(12, 0.1, -12))
	var line_at: Vector3 = (_beach.get_node("LongLine") as HookLine).point(0.4)
	var caught: Array[HookCatch] = []
	_hook.bit.connect(func(what: HookCatch) -> void: caught.append(what))
	await _sight(line_at)

	await _click()
	await _until(func() -> bool: return not caught.is_empty())
	assert_int(caught[0].kind).is_equal(HookCatch.Kind.LINE)
	var line: HookLine = caught[0].line
	await _until(func() -> bool: return line.is_ridden())

	assert_float(line.along).is_greater_equal(caught[0].along)
	await _until(func() -> bool: return not line.is_ridden())
	_is_free()


func test_something_light_comes_to_you_and_the_hook_stays_in_hand() -> void:
	await _start(FAR_OUT)
	var at: Vector3 = FAR_OUT + Vector3(3, 0, -6)
	Smell.lay(_beach, Vector3(at.x, 0, at.z), ItemInstance.new(TestBeach.HERRING))
	await physics_ticks(_runner, 3)
	await _sight(at)

	await _click()
	await physics_ticks(_runner, 60)

	assert_bool(_has(TestBeach.HERRING.id)).is_true()
	assert_bool(_hook.is_in_hand()).is_true()
	assert_float(_player.global_position.distance_to(FAR_OUT)).is_less(0.5)


func test_the_crab_hears_it_bite() -> void:
	await _start(Vector3(0.5, 0.1, 5))
	# Only its ears, this time.
	_beach.crab.sight = 0.0
	await _sight(Vector3(0, 0.8, -9))
	assert_float(_beach.crab.alarm).is_less(HungryCrab.NOISE_ALARM)

	await _click()
	# It forgets from the moment it hears, so look at once.
	await _until(func() -> bool: return _hook.state == Grapple.State.TAUT)
	await physics_ticks(_runner, 3)

	assert_float(_beach.crab.alarm).is_greater_equal(HungryCrab.NOISE_ALARM - 0.05)


func test_a_crack_with_no_way_out_sends_you_back() -> void:
	await _start(Vector3(26, 0.1, 21))
	var back: SafeReturn = _beach.get_node("SafeReturn") as SafeReturn
	_player.global_position = Vector3(26, 0.3, 25)
	await physics_ticks(_runner, 20)

	for way: String in ["move_up", "move_left"]:
		await walk(_runner, way, ceili(back.stuck_seconds * 60.0 * 0.7))
	await physics_ticks(_runner, 60)

	assert_float(_player.global_position.distance_to(Vector3(26, 0, 25))).is_greater(1.5)
	assert_bool(_player.controls_enabled).is_true()


func test_pushing_at_a_wall_you_can_walk_away_from_does_nothing() -> void:
	await _start(Vector3(12, 0.1, -0.2))
	_player.camera_rig.yaw = 0.0
	await walk(_runner, "move_up", 240)

	assert_float(_player.global_position.distance_to(Vector3(12, 0, -0.4))).is_less(1.0)


func test_small_steps_in_the_open_are_not_being_stuck() -> void:
	await _start(FAR_OUT)
	var back: SafeReturn = _beach.get_node("SafeReturn") as SafeReturn
	var helped: Array[bool] = []
	back.brought_back.connect(func() -> void: helped.append(true))
	for i: int in 40:
		await walk(_runner, "move_left" if i % 2 == 0 else "move_right", 6)
		await physics_ticks(_runner, 6)
	await physics_ticks(_runner, 60)

	assert_array(helped).is_empty()


func test_a_conversation_on_the_way_keeps_the_controls() -> void:
	await _start_pulling()

	_player.controls_enabled = false
	await physics_ticks(_runner, 60)

	assert_bool(_player.controls_enabled).is_false()
	assert_bool(_player.is_physics_processing()).is_true()
	assert_int(_hook.state).is_not_equal(Grapple.State.PULLING)


func test_being_moved_part_way_leaves_you_where_you_were_put() -> void:
	await _start_pulling()

	_player.global_position = Vector3(3, 0.2, 17)
	await physics_ticks(_runner, 40)

	assert_float(_player.global_position.distance_to(Vector3(3, 0, 17))).is_less(0.5)


func test_a_ride_taken_over_from_another_still_ends_with_controls() -> void:
	await _start(FAR_OUT)
	var first: int = _player.take_controls()
	var second: int = _player.take_controls()
	_player.give_back_controls(first)
	assert_bool(_player.controls_enabled).is_false()
	_player.give_back_controls(second)
	assert_bool(_player.controls_enabled).is_true()

	# A conversation had them already, so it keeps them.
	_player.controls_enabled = false
	_player.give_back_controls(_player.take_controls())
	assert_bool(_player.controls_enabled).is_false()
