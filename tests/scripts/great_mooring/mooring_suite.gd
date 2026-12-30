class_name MooringSuite
extends GameTestSuite
## Playing the Great Mooring as a player would: sticks, buttons and the hook.

const SCENE: PackedScene = preload("res://scenes/prototype/great_mooring/expedition.tscn")
const Expedition = preload("res://scripts/great_mooring/expedition.gd")
const Mill = preload("res://scripts/great_mooring/spaces/mill.gd")
const Sluices = preload("res://scripts/great_mooring/spaces/sluices.gd")
const Crossing = preload("res://scripts/great_mooring/spaces/crossing.gd")
const Nest = preload("res://scripts/great_mooring/roots/guardians_nest.gd")
const Chamber = preload("res://scripts/great_mooring/roots/chain_chamber.gd")
const Hoist = preload("res://scripts/great_mooring/spaces/hoist.gd")
const Door = preload("res://scripts/great_mooring/lift_door.gd")

var trial: Expedition
var player: Player3D
var hook: Grapple
var runner: GdUnitSceneRunner
## The furthest the player has been moved in one tick, and where.
var furthest: float = 0.0
var furthest_at: Vector3 = Vector3.ZERO
var _last: Vector3 = Vector3.INF


func open(from: String, path: String = "") -> void:
	trial = SCENE.instantiate() as Expedition
	auto_free(trial)
	trial.preview = from
	trial.checkpoint_path = path
	runner = scene_runner(trial)
	await physics_ticks(runner, 4)
	player = trial.get_node(^"Player") as Player3D
	hook = trial.get_node(^"Grapple") as Grapple
	furthest = 0.0
	_last = Vector3.INF
	if not get_tree().physics_frame.is_connected(_measure):
		get_tree().physics_frame.connect(_measure)


func after_test() -> void:
	if get_tree().physics_frame.is_connected(_measure):
		get_tree().physics_frame.disconnect(_measure)
	for action: String in ["interact", "lock_on", "use_tool", "move_up", "move_down",
			"move_left", "move_right"]:
		Input.action_release(action)


func _measure() -> void:
	if not is_instance_valid(player):
		return
	var at: Vector3 = player.global_position
	if _last.is_finite() and at.distance_to(_last) > furthest:
		furthest = at.distance_to(_last)
		furthest_at = at
	_last = at


func mill() -> Mill:
	return trial.spaces["mill"] as Mill


func in_space(key: String, at: Vector3) -> Vector3:
	return trial.spaces[key].to_global(at)


func go_to(points: Array[Vector3], what: String, reach: float = 0.6, ticks: int = 700) -> bool:
	for point: Vector3 in points:
		if not await walk_to_3d(runner, player, point, ticks, reach):
			fail("Couldn't walk to %s for %s: stopped at %s in %s" % [
					point, what, player.global_position, trial.space])
			return false
	return true


## Round the hall's walkway, from one way to another.
func round_walk(from: float, to: float) -> Array[Vector3]:
	var points: Array[Vector3] = []
	var count: int = ceili(absf(to - from) / 0.24)
	for i: int in range(count + 1):
		points.append(in_space("mill", Mill.on_walk(lerpf(from, to, float(i) / count))))
	return points


func until(ready: Callable, what: String, ticks: int = 900) -> bool:
	for i: int in ticks:
		if ready.call():
			return true
		await physics_ticks(runner, 1)
	fail("It never happened: %s. Player at %s in %s, flags %s" % [
			what, player.global_position, trial.space, trial.flags.keys()])
	return false


## Waits for the button prompt, and presses it.
func use(label: String) -> bool:
	if not await until(func() -> bool: return trial.current.prompt == label, "prompt " + label, 240):
		return false
	await press(runner, "interact")
	await physics_ticks(runner, 2)
	return true


## Holds the aim on a ring until the hook has it, and fires.
func hook_ring(at: Callable, what: String) -> bool:
	if not await until(func() -> bool: return player.controls_enabled, "a free hand"):
		return false
	var before: Vector3 = player.global_position
	var ring: Vector3
	runner.simulate_action_press("lock_on")
	for i: int in 45:
		ring = at.call()
		_aim_at(ring)
		await physics_ticks(runner, 1)
	var found: bool = false
	for i: int in 240:
		ring = at.call()
		_aim_at(ring)
		if hook.aim != null and hook.aim.kind == HookCatch.Kind.LAND \
				and hook.aim.point.distance_to(ring) < 1.3:
			found = true
			break
		await physics_ticks(runner, 1)
	if not found:
		runner.simulate_action_release("lock_on")
		var caught: String = "nothing"
		if hook.aim != null:
			caught = "%s at %s" % [HookCatch.Kind.keys()[hook.aim.kind], hook.aim.point]
		fail("The hook never found %s from %s: %s" % [what, player.global_position, caught])
		return false
	await press(runner, "use_tool")
	runner.simulate_action_release("lock_on")
	var landed: Callable = func() -> bool:
		return not hook.is_busy() and player.is_on_floor() \
				and player.global_position.distance_to(before) > 1.5
	return await until(landed, "carried to " + what, 400)


func _aim_at(at: Vector3) -> void:
	var way: Vector3 = at - player.camera_rig.camera.global_position
	player.camera_rig.yaw = CameraRig.yaw_along(way)
	player.camera_rig.pitch = asin(way.normalized().y)


func heave_shutter() -> bool:
	if not await use("Lift door"):
		return false
	var lifted: Callable = func() -> bool:
		return trial.door.phase == Door.Phase.OPEN and player.controls_enabled
	return await until(lifted, "the shutter", 400)


func _halves() -> int:
	return (player.get_node(^"Duellist") as Duellist).hearts.halves
