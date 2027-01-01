class_name GulletSuite
extends GameTestSuite
## Plays the Gullet as somebody would (#1180): aims, fires, hangs, pulls, dodges and cuts, with
## the buttons. Set GULLET_PICTURES to a folder to photograph the way through.

const TRIAL: String = "res://scenes/prototype/great_mooring/gullet_trial.tscn"

var _runner: GdUnitSceneRunner = null
var _player: Player3D = null
var _hook: Grapple = null
var _gullet: Gullet = null
var _arena: GulletArena = null
var _heard: Array[StringName] = []
var _pictures: String = OS.get_environment("GULLET_PICTURES")
var _taken: int = 0


func _open(from: int = 1) -> void:
	_runner = scene_runner(TRIAL)
	var trial: Node = _runner.scene()
	_player = trial.get_node("Player") as Player3D
	_hook = trial.get_node("Grapple") as Grapple
	_gullet = trial.get_node("Gullet") as Gullet
	_arena = trial.get_node("Arena") as GulletArena
	_heard.clear()
	_gullet.cue.connect(func(title: StringName, _at: Vector3) -> void: _heard.append(title))
	await physics_ticks(_runner, 30)
	_gullet.is_first_look = false
	_put(Vector3(0, 0.05, 5))
	if from > 1:
		_gullet.take_up(from, [true, from > 2] as Array[bool])
	await physics_ticks(_runner, 5)


func _put(at: Vector3) -> void:
	_player.global_position = _arena.to_global(at)
	_player.reset_motion()
	_player.reset_physics_interpolation()


func _look(at: Vector3) -> void:
	var way: Vector3 = at - _player.camera_rig.camera.global_position
	_player.camera_rig.look_along(way)
	_player.camera_rig.pitch = asin(way.normalized().y)


func _fire(at: Callable, ticks: int = 30) -> void:
	_runner.simulate_action_press("lock_on")
	for i: int in ticks:
		var spot: Vector3 = at.call()
		_look(spot)
		await physics_ticks(_runner, 1)
	await press(_runner, "use_tool")
	_runner.simulate_action_release("lock_on")


func _until(ready: Callable, ticks: int = 1500) -> bool:
	for i: int in ticks:
		if ready.call():
			return true
		await physics_ticks(_runner, 1)
	return false


## Hangs from the anchor on [param side], from wherever they can see it.
func _hang(side: int) -> void:
	await _fire(func() -> Vector3: return _arena.anchors[side].ring())
	await _picture("hooking_%d" % side)
	await _until(func() -> bool: return _hook.state == Grapple.State.HANGING, 200)
	assert_int(_hook.state).is_equal(Grapple.State.HANGING)


## Puts the other hook through [param plate] and keeps hold of the button.
func _take(plate: GulletPlate) -> void:
	await _fire(func() -> Vector3: return plate.to_global(plate.rings[0].origin))
	await _until(func() -> bool: return plate.is_gripped, 90)
	assert_bool(plate.is_gripped).is_true()


func _picture(what: String) -> void:
	if _pictures.is_empty():
		return
	await RenderingServer.frame_post_draw
	_runner.scene().get_viewport().get_texture().get_image().save_png(
			"%s/%02d_%s.png" % [_pictures, _taken, what])
	_taken += 1


func _stay_alive_until(step: Gullet.Step) -> void:
	assert_bool(await _until(func() -> bool:
		_dodges()
		duellist_of(_player).hearts.refill()
		return _gullet.step == step)).is_true()


# Steps out from under whatever is coming, by hand: this is about the order of things.
func _dodges() -> bool:
	if _gullet.tendril.act == GulletTendril.Act.RAISED and _gullet.tendril.clock > 1.2:
		var aside: Vector3 = _gullet.tendril.global_basis.x * 2.2
		var at: Vector3 = _arena.to_local(_gullet.tendril.nearest(_player.global_position) + aside)
		_put(_arena.safe_spot(at))
	return true
