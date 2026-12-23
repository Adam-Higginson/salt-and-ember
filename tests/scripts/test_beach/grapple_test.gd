extends GameTestSuite
## Tests the hook's rules (#873): what it bites, that it never takes you through
## anything or leaves you hanging, and that you can always get out again.

const BEACH: String = "res://scenes/prototype/islands/test_beach.tscn"
const FAR_OUT: Vector3 = Vector3(12, 0.1, 14)

var _runner: GdUnitSceneRunner = null
var _beach: TestBeach = null
var _player: Player3D = null
var _hook: Grapple = null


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


func test_the_pull_is_straight_and_starts_heavy() -> void:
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
	assert_float(speeds[third]).is_less(speeds[third * 2] * 0.7)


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


func _start(at: Vector3) -> void:
	_runner = scene_runner(BEACH)
	_beach = _runner.scene() as TestBeach
	_player = _beach.player
	_hook = _beach.get_node("Grapple") as Grapple
	# The hook is handed over in the first few frames, and the knife drawn after it.
	await _until(func() -> bool: return _player.toolbar.has_tool(Grapple.TOOL.id))
	await _until(func() -> bool: return _player.toolbar.selected_index == 0)
	for i: int in Toolbar.SLOT_COUNT:
		if _player.toolbar.get_tool(i) == Grapple.TOOL:
			_player.toolbar.select(i)
	_player.global_position = at
	_player.reset_motion()
	await physics_ticks(_runner, 6)


func _start_pulling() -> void:
	await _start(Vector3(16, 0.1, 6))
	await _sight(Vector3(18, 2, 18))
	await _click()
	await _until(func() -> bool: return _hook.state == Grapple.State.PULLING)
	await physics_ticks(_runner, 4)


# Holds the button and looks right at a place, as you would with the mouse.
func _sight(at: Vector3, ticks: int = 20) -> void:
	_runner.simulate_action_press("interact")
	for i: int in ticks:
		var way: Vector3 = at - _player.camera_rig.camera.global_position
		_player.camera_rig.yaw = CameraRig.yaw_along(way)
		_player.camera_rig.pitch = asin(way.normalized().y)
		await physics_ticks(_runner, 1)


func _click() -> void:
	await press(_runner, "use_tool")


func _until(ready: Callable) -> void:
	for i: int in 600:
		if ready.call():
			return
		await physics_ticks(_runner, 1)
	fail("It never happened")


func _until_down() -> void:
	await _until(func() -> bool: return _hook.state == Grapple.State.PULLING)
	await _until(func() -> bool: return _is_down())


func _is_down() -> bool:
	return _hook.state != Grapple.State.PULLING and _player.is_on_floor()


func _gun(mode: HookLauncher.Mode) -> HookLauncher:
	for node: Node in _hook.get_children():
		if node is HookLauncher and (node as HookLauncher).mode == mode:
			return node as HookLauncher
	return null


func _is_free() -> void:
	assert_bool(_player.controls_enabled).is_true()
	assert_bool(_player.is_physics_processing()).is_true()


func _has(id: StringName) -> bool:
	for i: int in Toolbar.SLOT_COUNT:
		var item: ItemInstance = _player.toolbar.get_item(i)
		if item != null and item.item.id == id:
			return true
	return false


func _block(surface: String) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	auto_free(body)
	if not surface.is_empty():
		body.set_meta(&"step_surface", surface)
	return body
