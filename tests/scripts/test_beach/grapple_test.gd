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


func test_it_takes_you_up_onto_a_roof_and_gives_you_back_your_feet() -> void:
	await _start(Vector3(16, 0.1, 12))
	_look_at(Vector3(18, 3, 20))

	assert_bool(_hook.fire()).is_true()
	await _until_down()

	_is_free()
	assert_float(_player.global_position.y).is_greater(3.0)


func test_flinging_past_a_mast_keeps_your_speed_and_lets_you_fire_again() -> void:
	await _start(Vector3(-2, 0.1, -6))
	_look_at(Vector3(-7, 4, -13))
	_hook.fire()
	await _until(func() -> bool: return _hook.is_flying())

	assert_float(_player.velocity.slide(Vector3.UP).length()).is_greater(_player.speed * 1.6)
	assert_bool(_player.is_on_floor()).is_false()
	await physics_ticks(_runner, 12)
	assert_bool(_hook.can_fire()).is_true()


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
	await _start(Vector3(5, 0.1, -12))
	var caught: Array[HookCatch] = []
	_hook.bit.connect(func(what: HookCatch) -> void: caught.append(what))
	_look_at(Vector3(2, 7, -12), 14.0)

	_hook.fire()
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
	_look_at(at, -12.0)

	_hook.fire()
	await physics_ticks(_runner, 60)

	assert_bool(_has(TestBeach.HERRING.id)).is_true()
	assert_bool(_hook.is_in_hand()).is_true()
	assert_float(_player.global_position.distance_to(FAR_OUT)).is_less(0.5)


func test_the_crab_hears_it_bite() -> void:
	await _start(Vector3(0.5, 0.1, 7))
	_look_at(Vector3(0, 1, -9))
	assert_float(_beach.crab.alarm).is_less(HungryCrab.NOISE_ALARM)
	_beach.crab.sight = 0.0

	_hook.fire()
	await _until(func() -> bool: return _hook.state == Grapple.State.PULLING)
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
	_look_at(Vector3(18, 3, 20))
	_hook.fire()
	await _until(func() -> bool: return _hook.state == Grapple.State.PULLING)
	await physics_ticks(_runner, 4)


func _look_at(at: Vector3, pitch: float = 5.0) -> void:
	_player.camera_rig.yaw = CameraRig.yaw_along(at - _player.global_position)
	_player.camera_rig.pitch = deg_to_rad(pitch)
	_player.camera_rig.camera.global_transform = Transform3D(
			Basis(Vector3.UP, _player.camera_rig.yaw) * Basis(Vector3.RIGHT, deg_to_rad(pitch)),
			_player.global_position + Vector3.UP * 1.3
			- Vector3.FORWARD.rotated(Vector3.UP, _player.camera_rig.yaw) * 4.0)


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
