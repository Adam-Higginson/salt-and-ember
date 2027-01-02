class_name MooringSuite
extends GameTestSuite
## Playing the Great Mooring as a player would: sticks, buttons and the hook.

const SCENE: PackedScene = preload("res://scenes/prototype/great_mooring/expedition.tscn")
const Expedition = preload("res://scripts/great_mooring/expedition.gd")
const Mill = preload("res://scripts/great_mooring/spaces/mill.gd")
const Sluices = preload("res://scripts/great_mooring/spaces/sluices.gd")
const Crossing = preload("res://scripts/great_mooring/spaces/crossing.gd")
const Nest = preload("res://scripts/great_mooring/roots/guardians_nest.gd")
const Swallow = preload("res://scripts/great_mooring/roots/swallow.gd")
const Vault = preload("res://scripts/great_mooring/roots/stone_vault.gd")
const Chamber = preload("res://scripts/great_mooring/roots/chain_chamber.gd")
const Falls = preload("res://scripts/great_mooring/spaces/falls.gd")
const Guard = preload("res://scripts/great_mooring/shutter_guard.gd")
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
	# Between closing the dungeon and opening it again, the player is nowhere.
	if not is_instance_valid(player) or not player.is_inside_tree():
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


## Waits until the room has nothing more to show for now.
func sights_seen(what: String) -> bool:
	var free: Array[int] = [0]
	return await until(func() -> bool:
		free[0] = free[0] + 1 if player.controls_enabled and player.camera_rig.held_shot() == null else 0
		return free[0] > 5, what, 1500)


## Waits for the button prompt, and presses it.
func use(label: String) -> bool:
	if not await until(func() -> bool: return trial.current.prompt == label, "prompt " + label, 240):
		return false
	await press(runner, "interact")
	await physics_ticks(runner, 2)
	return true


## Holds the aim on a ring until the hook has it, and fires.
func hook_ring(at: Callable, what: String, settle: int = 45) -> bool:
	if not await until(func() -> bool: return player.controls_enabled or hook.state == Grapple.State.HANGING,
			"a free hand"):
		return false
	var before: Vector3 = player.global_position
	var ring: Vector3
	runner.simulate_action_press("lock_on")
	for i: int in settle:
		ring = at.call()
		_aim_at(ring)
		await physics_ticks(runner, 1)
	var found: bool = false
	for i: int in 240:
		ring = at.call()
		_aim_at(ring)
		if hook.aim != null and hook.aim.kind in [HookCatch.Kind.LAND, HookCatch.Kind.HANG] \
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
		return (hook.hangs_from() != null or not hook.is_busy() and player.is_on_floor()) \
				and player.global_position.distance_to(before) > 1.5
	return await until(landed, "carried to " + what, 400)


## Hangs from each ring in turn and drags the stone a groove nearer home.
func bring_stone_home() -> bool:
	var vault: Vault = trial.spaces["vault"] as Vault
	for i: int in 3:
		if not await hook_ring(func() -> Vector3: return in_space("vault", Vault.HOOKS[i]), "ring %d" % i):
			return false
		if not await drag_stone(i + 1):
			return false
		await press(runner, "use_tool")
		if not await until(func() -> bool: return player.is_on_floor() and not hook.is_busy(), "down again"):
			return false
	return await until(func() -> bool: return vault.is_at_rest(), "the bars") \
			and await sights_seen("the bars going up")


## Hanging by one hook, fires the other at the stone and waits for it to reach [param stop].
func drag_stone(stop: int) -> bool:
	var vault: Vault = trial.spaces["vault"] as Vault
	runner.simulate_action_press("lock_on")
	for i: int in 45:
		_aim_at(vault.stone.global_position)
		await physics_ticks(runner, 1)
	var sighted: Callable = func() -> bool:
		_aim_at(vault.stone.global_position)
		return hook.aim != null and hook.aim.kind == HookCatch.Kind.HEAVE
	if not await until(sighted, "the stone in the sights", 300):
		runner.simulate_action_release("lock_on")
		return false
	await press(runner, "use_tool")
	runner.simulate_action_release("lock_on")
	return await until(func() -> bool: return vault.stone.at_stop == stop and not vault.stone.is_moving() \
			and hook.state == Grapple.State.HANGING, "the stone at stop %d" % stop, 700)


## From beside the capstan: a hook in one jaw, a hook in the other, and both come.
func close_jaws() -> bool:
	var room: Chamber = trial.spaces["chamber"] as Chamber
	if not await until(func() -> bool: return room._clem_hold == 2, "Clem at the capstan") \
			or not await sights_seen("the jaws' rings"):
		return false
	if not await go_to([in_space("chamber", Vector3(-1.6, 0, 1.6))], "between the jaws", 0.4):
		return false
	for i: int in 2:
		var jaw: HeavyBlock = room._jaws[i]
		var eye: Vector3 = Chamber.EYE * Vector3(-1 if i == 0 else 1, 1, 1)
		runner.simulate_action_press("lock_on")
		for tick: int in 45:
			_aim_at(jaw.to_global(eye))
			await physics_ticks(runner, 1)
		var sighted: Callable = func() -> bool:
			_aim_at(jaw.to_global(eye))
			return hook.aim != null and hook.aim.heavy == jaw
		var found: bool = await until(sighted, "jaw %d in the sights" % i, 300)
		if found:
			await press(runner, "use_tool")
		runner.simulate_action_release("lock_on")
		if not found or i == 0 and not await until(func() -> bool:
				return hook.state == Grapple.State.HANGING, "the first jaw hooked", 200):
			return false
	return await until(func() -> bool: return trial.done("chain"), "both on the move", 200) \
			and await until(func() -> bool: return room._met, "the jaws together", 500)


## Hangs from the Maw's ring between blasts and pulls a plug, as often as it takes for two.
func pull_plugs() -> bool:
	var nest: Nest = trial.spaces["nest"] as Nest
	var spot: Vector3 = in_space("nest", Vector3(3.4, 0, 5.6))
	for tries: int in 6:
		if trial.done("teeth"):
			return true
		if not await go_to([spot], "a shot at the ring", 0.6):
			return false
		if nest._warning <= 0.0:
			await until(func() -> bool: return nest._warning > 0.0, "a blast to come")
		await walk_to_3d(runner, player, player.global_position + Vector3.LEFT * 3.0, 70, 0.4)
		await until(func() -> bool: return nest._warning <= 0.0 and nest._splash <= 0.0, "the blast over")
		if not await hook_ring(func() -> Vector3: return in_space("nest", Nest.RING), "the ring", 12):
			return false
		for i: int in 2:
			if not trial.done("sluice%d" % i) and hook.state == Grapple.State.HANGING:
				await _pull_plug(i)
		await until(func() -> bool: return hook.state == Grapple.State.HANGING or not hook.is_busy(),
				"both hands", 200)
		if hook.is_busy():
			await press(runner, "use_tool")
		await until(func() -> bool: return player.is_on_floor() and not hook.is_busy(), "the floor", 300)
	return trial.done("teeth")


func deep() -> Swallow:
	return trial.spaces["gullet"] as Swallow


## From the passage behind the teeth to the foot of the well.
func ride_down() -> bool:
	if not await go_to([in_space("gullet", Vector3(3.6, 0, 37.5)), in_space("gullet", Swallow.WELL)],
			"the stone in the well", 0.5):
		return false
	return await until(func() -> bool: return deep().here().y < 0.2 and not deep().is_riding(),
			"the foot of the well", 1500)


## Along the causeway and in through the gate, until it has them.
func meet_it() -> bool:
	if not await go_to([in_space("gullet", Vector3(0, 0, 8.0))], "the cistern", 0.5):
		return false
	return await until(func() -> bool: return deep().is_fighting(), "it to wake", 60)


## The fight itself is gullet_test.gd's job. Here it is only over.
func lay_it_to_rest() -> void:
	for side: int in 2:
		deep().gullet.plate_lost.emit(side)
	deep().gullet.be_gone()
	deep().gullet.beaten.emit(1.0)


func ride_up() -> bool:
	if not await go_to([in_space("gullet", Vector3(0, 0, 32)), in_space("gullet", Swallow.WELL)], "the well", 0.5):
		return false
	return await until(func() -> bool: return deep().here().y > Swallow.TOP - 0.3 and not deep().is_riding(),
			"the top of the well", 1500)


func _pull_plug(i: int) -> void:
	var plug: HeavyBlock = (trial.spaces["nest"] as Nest).plugs[i]
	runner.simulate_action_press("lock_on")
	for ticks: int in 60:
		_aim_at(plug.global_position)
		await physics_ticks(runner, 1)
		if ticks > 18 and hook.aim != null and hook.aim.heavy == plug:
			break
	await press(runner, "use_tool")
	runner.simulate_action_release("lock_on")
	for ticks: int in 120:
		await physics_ticks(runner, 1)
		if trial.done("sluice%d" % i) and hook.state != Grapple.State.HEAVING or not hook.is_busy():
			return


## Pulls one of the bridge's timbers out by its rope: the one over the pool's ring, or the one
## that has the wheel fast.
func pull_timber(loose: LooseEnd) -> bool:
	if not await until(func() -> bool: return player.controls_enabled, "a free hand"):
		return false
	runner.simulate_action_press("lock_on")
	var sighted: Callable = func() -> bool:
		_aim_at(loose.global_position)
		return hook.aim != null and hook.aim.kind == HookCatch.Kind.TUG
	if not await until(sighted, "the timber in the sights", 240):
		runner.simulate_action_release("lock_on")
		return false
	await press(runner, "use_tool")
	runner.simulate_action_release("lock_on")
	return await until(func() -> bool: return not loose.is_loose() and player.controls_enabled \
			and not hook.is_busy(), "the timber out", 300)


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


## Beats whoever guards the shutter, by the buttons: lock on, hop aside as the claw comes
## down, and cut while it is stuck.
func beat_guards(ticks: int = 7200) -> bool:
	var falls: Falls = trial.spaces["falls"] as Falls
	var lock: LockOn = player.get_node(^"LockOn") as LockOn
	var hopped: bool = false
	for i: int in ticks:
		if not falls.is_guarded():
			_let_go_of_stick()
			if lock.target != null:
				await press(runner, "lock_on")
			return await until(func() -> bool: return not falls.is_barred() \
					and player.controls_enabled and player.camera_rig.held_shot() == null, "the end of the fight")
		var foe: Guard = lock.target as Guard
		if foe == null or foe.is_dead():
			_let_go_of_stick()
			await press(runner, "lock_on")
			await physics_ticks(runner, 6)
			continue
		var gap: float = LockOn.flat_distance(player.global_position, foe.global_position)
		var state: CrabCycle.State = foe.cycle.state
		if state == CrabCycle.State.WINDUP and foe.cycle.is_committed():
			if not hopped and gap < 3.0:
				hopped = true
				runner.simulate_action_press("move_left")
				await physics_ticks(runner, 1)
				await press(runner, "interact")
				runner.simulate_action_release("move_left")
		elif foe.cycle.is_open():
			if gap > 1.7:
				runner.simulate_action_press("move_up")
			else:
				_let_go_of_stick()
				await press(runner, "use_tool")
		else:
			hopped = false
			if gap > 2.6:
				runner.simulate_action_press("move_up")
			else:
				_let_go_of_stick()
		await physics_ticks(runner, 1)
	_let_go_of_stick()
	fail("The guards were never beaten. Player at %s with %d half-hearts" % [
			player.global_position, _halves()])
	return false


## For a test that is about something further on.
func without_guards() -> void:
	var falls: Falls = trial.spaces["falls"] as Falls
	for guard: Guard in falls.guards:
		guard.queue_free()
	falls.guards.clear()
	falls._is_barred = false


func _let_go_of_stick() -> void:
	for action: String in ["move_up", "move_down", "move_left", "move_right"]:
		runner.simulate_action_release(action)


func _halves() -> int:
	return (player.get_node(^"Duellist") as Duellist).hearts.halves


## Waits for the Chainkeeper to come, beats him, and waits for what he kept.
func beat_keeper() -> bool:
	var crossing: Crossing = trial.spaces["crossing"] as Crossing
	assert_bool(crossing.chest.visible).is_false()
	if not await until(func() -> bool: return crossing.keeper.phase == &"windup", "the Chainkeeper coming", 1500):
		return false
	if not await fight_chainkeeper(runner, player, crossing.keeper):
		return false
	return await until(func() -> bool: return crossing.chest.visible and not crossing.chest.locked \
			and player.controls_enabled and player.camera_rig.held_shot() == null, "the chest")
