extends GameTestSuite
## Hanging by one hook and dragging something heavy with the other (#1180).

const TRIAL: PackedScene = preload("res://scenes/prototype/great_mooring/anchor_trial.tscn")
const Trial: GDScript = preload("res://scripts/great_mooring/anchor_trial.gd")
const GoldRing = preload("res://scripts/great_mooring/spaces/gold_ring.gd")

var _runner: GdUnitSceneRunner = null
var _player: Player3D = null
var _hook: Grapple = null
var _block: HeavyBlock = null
# Set to a folder by hand to photograph the walk through.
var _pictures: String = OS.get_environment("ANCHOR_PICTURES")
var _taken: int = 0


func test_which_ring_you_hang_from_decides_where_the_block_goes() -> void:
	await _open()
	# From the ground it's you that goes to the block.
	_player.global_position = Vector3(3, 0.05, 0)
	await _fire(_on_block)
	await _settle()
	assert_int(_block.at_stop).is_equal(0)
	assert_float(_player.global_position.distance_to(_block.global_position)).is_less(3.0)
	await _drop()
	var stands: Array[Vector3] = [Vector3(3, 0.05, 0), Vector3(3.5, 0.05, 4), Vector3(4, 0.05, -4)]
	for i: int in 3:
		_player.global_position = stands[i]
		_player.reset_motion()
		await _fire(func() -> Vector3: return Trial.RINGS[i])
		await _settle()
		assert_int(_hook.state).is_equal(Grapple.State.HANGING)
		await _picture("hang")
		var from: Vector3 = _player.global_position
		await _fire(_on_block)
		await physics_ticks(_runner, 40)
		await _picture("pull")
		await _settle()
		await _picture("home")
		assert_int(_block.at_stop).is_equal(i + 1)
		assert_bool(_block.is_moving()).is_false()
		# It came to them, and they still hang where they were.
		assert_int(_hook.state).is_equal(Grapple.State.HANGING)
		assert_vector(_player.global_position).is_equal_approx(from, Vector3.ONE * 0.1)
		await _drop()
		assert_bool(_player.controls_enabled).is_true()
	assert_bool(_runner.scene().get("is_open")).is_true()


func test_every_pull_can_be_undone_from_some_ring() -> void:
	await _open()
	for at: int in Trial.STOPS.size():
		if at == 0:
			continue
		_block.at_stop = at
		var back: Array[int] = []
		for ring: Vector3 in Trial.RINGS:
			back.append(_block.next_stop(ring))
		assert_array(back).contains([at - 1])


# On a turning wheel a press that comes too early is meant for the next ring.
func test_a_bare_press_drops_you_from_a_still_ring_and_not_from_a_moving_one() -> void:
	await _open()
	var rings: Array[Grip] = []
	for x: float in [2.0, 5.0]:
		var hung: Grip = GoldRing.make(Vector3(x, 3.4, 1.0), Vector3(x, 0, 4), Vector3.BACK, 4.0, true)
		hung.hangs = true
		_runner.scene().add_child(hung)
		rings.append(hung)
	var held: Grip = rings[0]
	_player.global_position = Vector3(3.5, 0.05, 6)
	_player.reset_motion()
	await _fire(func() -> Vector3: return held.ring())
	await _settle()
	assert_int(_hook.state).is_equal(Grapple.State.HANGING)
	var moving: Tween = held.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	moving.tween_property(held, "position:x", held.position.x - 0.5, 4.0)
	await physics_ticks(_runner, 5)
	# The next one, in the middle of the view.
	var way: Vector3 = rings[1].ring() - _player.camera_rig.camera.global_position
	_player.camera_rig.yaw = CameraRig.yaw_along(way)
	_player.camera_rig.pitch = asin(way.normalized().y)
	await physics_ticks(_runner, 5)
	await press(_runner, "use_tool")
	await physics_ticks(_runner, 10)
	assert_int(_hook.state).is_equal(Grapple.State.HANGING)
	moving.kill()
	# One that travels keeps hold of them while it rests.
	held.travels = true
	await physics_ticks(_runner, 5)
	await press(_runner, "use_tool")
	await physics_ticks(_runner, 10)
	assert_int(_hook.state).is_equal(Grapple.State.HANGING)
	held.travels = false
	await press(_runner, "use_tool")
	await physics_ticks(_runner, 45)
	assert_int(_hook.state).is_equal(Grapple.State.READY)


func _open() -> void:
	_runner = scene_runner(TRIAL.resource_path)
	_player = _runner.scene().get_node("Player") as Player3D
	_hook = _runner.scene().get_node("Grapple") as Grapple
	for node: Node in _runner.scene().get_children():
		if node is HeavyBlock:
			_block = node as HeavyBlock
	await physics_ticks(_runner, 40)
	await _picture("start")


func _on_block() -> Vector3:
	return _block.global_position + (_player.global_position - _block.global_position).normalized() * 0.4


func _fire(at: Callable) -> void:
	_runner.simulate_action_press("lock_on")
	for i: int in 45:
		var spot: Vector3 = at.call()
		var way: Vector3 = spot - _player.camera_rig.camera.global_position
		_player.camera_rig.yaw = CameraRig.yaw_along(way)
		_player.camera_rig.pitch = asin(way.normalized().y)
		await physics_ticks(_runner, 1)
	await _picture("aim")
	await press(_runner, "use_tool")
	_runner.simulate_action_release("lock_on")


func _settle() -> void:
	await physics_ticks(_runner, 10)
	for i: int in 500:
		if _hook.state in [Grapple.State.HANGING, Grapple.State.READY]:
			return
		await physics_ticks(_runner, 1)
	fail("The hook never settled")


func _drop() -> void:
	if _hook.state == Grapple.State.HANGING:
		await press(_runner, "use_tool")
	await physics_ticks(_runner, 45)


func _picture(what: String) -> void:
	if _pictures.is_empty():
		return
	await RenderingServer.frame_post_draw
	_runner.scene().get_viewport().get_texture().get_image().save_png(
			"%s/%02d_%s.png" % [_pictures, _taken, what])
	_taken += 1
