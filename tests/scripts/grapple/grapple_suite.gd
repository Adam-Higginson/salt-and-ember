class_name GrappleSuite
extends GameTestSuite
## What the chain launchers' suites share (#873): the test beach, and aiming and
## firing as a player would.

const BEACH: String = "res://scenes/prototype/islands/test_beach.tscn"
const FAR_OUT: Vector3 = Vector3(12, 0.1, 14)

var _runner: GdUnitSceneRunner = null
var _beach: TestBeach = null
var _player: Player3D = null
var _hook: Grapple = null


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
