class_name MooringWalk
extends MooringSuite
## The way through the whole dungeon, from the waterfall to the chain and back out.

## Quits and loads wherever the walk calls [method _stop_here].
var quits: bool = false
var stops: int = 0


func walk_it_all() -> bool:
	return await _to_the_sluices() and await _over_the_bridge() and await _up_to_the_loft() \
			and await _down_to_the_chain() and await _out_again()


# What a player who closes the game here comes back to.
func _stop_here() -> void:
	if not quits:
		return
	await until(func() -> bool: return player.controls_enabled and player.is_on_floor(), "solid ground")
	var path: String = trial.checkpoint_path
	var had: Dictionary = trial.flags.duplicate()
	trial.get_parent().remove_child(trial)
	await open("saved", path)
	await physics_ticks(runner, 12)
	assert_dict(trial.flags).is_equal(had)
	stops += 1


func _to_the_sluices() -> bool:
	if not await go_to([Vector3(-12, 0, 41), Vector3(-12, 0, 50.2),
			Vector3(-9.0, 0, 50.5)], "the foot of the stair"):
		return false
	if not await beat_guards():
		return false
	assert_bool(trial.done(Falls.CLEARED)).is_true()
	await _stop_here()
	if quits and not await go_to([Vector3(-12, 0, 41), Vector3(-12, 0, 50.2)], "the stair again"):
		return false
	if not await go_to([Vector3(-4, 0, 50.4)], "the shutter"):
		return false
	# Walking alone stops at the panel. The player chooses when to lift it.
	assert_bool(await walk_to_3d(runner, player, Vector3(-4, 0, 55), 110, 0.3)).is_false()
	assert_int(trial.door.phase).is_equal(Door.Phase.CLOSED)
	if not await heave_shutter():
		return false
	assert_bool(trial.done(Door.DISTURBED)).is_true()
	assert_object(player.camera_rig.held_shot()).is_null()
	if not await go_to([Vector3(-4, 0, 60), Vector3(-4, 0, 67)], "the hall"):
		return false
	assert_str(trial.space).is_equal("mill")
	await _stop_here()
	if not await go_to(round_walk(0, Mill.SLUICE_WAY), "the sluices"):
		return false
	if not await go_to([Vector3(-20.3, 0, 66.7), Vector3(-23.4, 0, 63.6),
			in_space("sluices", Sluices.PLATE)], "the plate", 0.4):
		return false
	if not await use("Call Clem"):
		return false
	for wheel: int in [1, 0]:
		var at: Vector3 = in_space("sluices", Sluices.WHEELS[wheel] + Vector3.BACK * 1.2)
		if not await go_to([at], "a wheel", 0.4):
			return false
		await physics_ticks(runner, 150)
		if not await use("Turn"):
			return false
	await physics_ticks(runner, 10)
	if not await until(func() -> bool: return trial.done("sluices"), "the spillways shut"):
		return false
	assert_str(trial.space).is_equal("sluices")
	await _stop_here()
	return true


func _over_the_bridge() -> bool:
	if not await go_to([in_space("sluices", Vector3(0, 6, 4)), Vector3(-23.4, 0, 63.6),
			Vector3(-20.3, 0, 66.7)], "the hall again"):
		return false
	if not await go_to(round_walk(Mill.SLUICE_WAY, Mill.EAST_WAY), "the east gate"):
		return false
	await physics_ticks(runner, 60)
	if not await go_to([Vector3(18.6, 0, 88.9), Vector3(22.8, 0, 88.9), Vector3(25.25, 0, 87)],
			"the bridge"):
		return false
	var crossing: Crossing = trial.spaces["crossing"] as Crossing
	if not await until(func() -> bool: return crossing._stage == 2, "Clem over the bridge"):
		return false
	var hearts: int = _halves()
	await walk_to_3d(runner, player, Vector3(25.25, 0, 76), 260, 0.5)
	if not await until(func() -> bool: return trial.done("parted") and player.is_on_floor(), "the fall"):
		return false
	assert_int(_halves()).is_equal(hearts)
	await _stop_here()
	crossing = trial.spaces["crossing"] as Crossing
	if not await go_to([Vector3(33.2, 0, 79.5), Vector3(33.4, 0, 86), Vector3(33.6, 0, 89.2)], "the chest"):
		return false
	await walk_to_3d(runner, player, Vector3(33.6, 0, 91), 40, 0.2)
	await press(runner, "interact")
	for i: int in 60:
		await physics_ticks(runner, 20)
		if trial.done("launcher") and player.controls_enabled:
			break
		await press(runner, "interact")
	if not trial.done("launcher"):
		fail("The chest gave no launcher: at %s, opening %s, open %s, has %s, controls %s" % [
				player.global_position, crossing.chest.is_opening(), crossing.chest.is_opened(),
				Game.dialogue.is_set(Crossing.OWNED), player.controls_enabled])
		return false
	await _stop_here()
	trial._draw_launcher()
	if not await go_to([Vector3(31, 0, 84)], "the first shot"):
		return false
	if not await hook_ring(func() -> Vector3: return Vector3(23.5, 1.6, 84), "the culvert's ring"):
		return false
	if not await until(func() -> bool: return trial.done("culvert"), "the plate stamped"):
		return false
	await physics_ticks(runner, 110)
	if not await go_to([Vector3(17, 0, 84), Vector3(10, 0, 84)], "the well"):
		return false
	await _stop_here()
	# Loading stands them at the culvert's door, a few steps back.
	return await go_to([Vector3(10, 0, 84)], "the well again")


func _up_to_the_loft() -> bool:
	assert_str(trial.space).is_equal("mill")
	var hall: Mill = mill()
	if not await pull_timber():
		return false
	if not await go_to([in_space("mill", Mill.on_wheel(Vector3(-9, 0, 9.5))),
			in_space("mill", Mill.on_wheel(Vector3(-2.2, 0, 8.6)))], "the cradle's stop"):
		return false
	if not await until(func() -> bool: return hall._rest > 3.0 and hall._turned < 1.0, "the cradle to come round", 1500):
		return false
	var ring: Callable = func() -> Vector3: return hall._cradle_ring.ring()
	if not await hook_ring(ring, "the cradle"):
		return false
	assert_bool(hall.is_aboard()).is_true()
	if not await until(func() -> bool: return is_equal_approx(hall._turned, Mill.LOFT_STOP), "the ride up", 1200):
		return false
	if not await hook_ring(func() -> Vector3: return hall._loft_ring.ring(), "the loft"):
		return false
	if not await go_to([in_space("mill", Mill.on_wheel(Mill.LOFT_LEVER + Vector3.LEFT * 0.9))], "the lever", 0.4):
		return false
	if not await use("Pull"):
		return false
	assert_bool(trial.done("loft")).is_true()
	if not await until(func() -> bool: return is_equal_approx(hall._turned, Mill.LOFT_STOP),
			"the cradle at the loft", 1500):
		return false
	if not await hook_ring(ring, "the cradle again"):
		return false
	if not await until(func() -> bool: return is_equal_approx(hall._turned, Mill.LOW_STOP),
			"the ride down", 1200):
		return false
	# Into the shallows, and out by the steps.
	await press(runner, "use_tool")
	if not await until(func() -> bool: return player.is_on_floor() and player.controls_enabled, "the drop"):
		return false
	if quits:
		# Loading stands them at the open stair.
		await _stop_here()
		return true
	return await go_to([in_space("mill", Mill.on_wheel(Vector3(-5.5, 0, 3.4))),
			in_space("mill", Mill.on_wheel(Vector3(-7.6, 0, 0.6))),
			in_space("mill", Mill.on_wheel(Vector3(-12.4, 0, 0))),
			in_space("mill", Mill.on_walk(Mill.STAIR_WAY, 14.5))], "the stair")


func _down_to_the_chain() -> bool:
	if not await go_to([Vector3(11.0, 0, 92.6), Vector3(11.2, 0, 104.8)], "the foot of the stair"):
		return false
	assert_str(trial.space).is_equal("nest")
	await _stop_here()
	if not await go_to([in_space("vault", Vault.WAY_IN + Vector3(2.2, 0, 0))], "the vault"):
		return false
	assert_str(trial.space).is_equal("vault")
	await _stop_here()
	if not await sights_seen("the vault") or not await go_to([in_space("vault", Vector3(-2.4, 0, 1.4))], "a shot"):
		return false
	if not await bring_stone_home():
		return false
	assert_bool(trial.done("vault")).is_true()
	await _stop_here()
	# Loading puts you back by the way in, so there is no low wall to go round.
	if not quits and not await go_to([in_space("vault", Vector3(5.7, 0, -5.4)),
			in_space("vault", Vector3(5.7, 0, 3.6))], "round the stone"):
		return false
	if not await go_to([in_space("vault", Vault.WAY_IN + Vector3(2.2, 0, 0)), Vector3(11.2, 0, 105.6),
			Vector3(8, 0, 105.7)], "the nest"):
		return false
	assert_str(trial.space).is_equal("nest")
	await _stop_here()
	for i: int in 2:
		for tries: int in 5:
			if not await go_to([in_space("nest", Nest.HOOKS[i] + Vector3(0, 0, 5.5))], "a shot", 0.6):
				return false
			if await _quick_hook(in_space("nest", Nest.HOOKS[i])):
				break
		await physics_ticks(runner, 30)
		if not trial.done("sluice%d" % i):
			fail("Spillway %d stayed shut" % i)
			return false
	assert_bool(trial.done("nest")).is_true()
	await physics_ticks(runner, 80)
	await _stop_here()
	if not await go_to([in_space("nest", Vector3(0, 0, 4)), in_space("nest", Vector3(0, 0, -11.3)),
			in_space("nest", Nest.WAY_OUT), Vector3(-19, 0, 101.7), Vector3(-22.5, 0, 101.4)], "the chamber"):
		return false
	assert_str(trial.space).is_equal("chamber")
	await _stop_here()
	return true


# One go at a ring between blasts. A blast can spoil it, as it can for anyone.
func _quick_hook(at: Vector3) -> bool:
	var nest: Nest = trial.spaces["nest"] as Nest
	await until(func() -> bool: return nest._warning > 0.0, "a blast to come")
	var away: Vector3 = player.global_position + Vector3.RIGHT * 3.4
	await walk_to_3d(runner, player, away, 80, 0.4)
	await until(func() -> bool: return nest._warning <= 0.0 and nest._splash <= 0.0, "the blast over")
	runner.simulate_action_press("lock_on")
	for i: int in 22:
		_aim_at(at)
		await physics_ticks(runner, 1)
	var ready: bool = hook.aim != null and hook.aim.kind == HookCatch.Kind.LAND
	await press(runner, "use_tool")
	runner.simulate_action_release("lock_on")
	await until(func() -> bool: return not hook.is_busy(), "the hook back", 400)
	return ready


func _out_again() -> bool:
	if not await go_to([Hoist.CALL + Vector3(-1.0, 0, 0.4)], "the call lever", 0.5):
		return false
	if not await until(func() -> bool: return trial.hoist.has_clem and not trial.hoist._bound,
			"Clem at the hoist", 2400):
		return false
	if not await use("Pull"):
		return false
	if not await until(func() -> bool: return trial.done("clem_back"), "Clem down"):
		return false
	await _stop_here()
	if not await go_to([in_space("chamber", Chamber.WINCH + Vector3(0.6, 0, 1.2))], "the windlass", 0.4):
		return false
	for i: int in 3:
		if not await use("Turn"):
			return false
		await physics_ticks(runner, 60)
	if not await go_to([in_space("chamber", Vector3(-3, 0, 6))], "the gap", 0.4):
		return false
	if not await hook_ring(func() -> Vector3: return in_space("chamber", Chamber.FAR_RING), "the far ring"):
		return false
	if not await go_to([in_space("chamber", Chamber.LEFT + Vector3.BACK * 1.2)], "the far lever", 0.4):
		return false
	if not await until(func() -> bool: return (trial.spaces["chamber"] as Chamber)._clem_hold == 2,
			"Clem on the lever"):
		return false
	if not await use("Pull"):
		return false
	assert_bool(trial.done("chain")).is_true()
	await physics_ticks(runner, 200)
	if not await sights_seen("what they have woken"):
		return false
	if quits:
		await _stop_here()
		return await _up_and_out()
	if not await go_to([in_space("chamber", Vector3(-10, 0, 7.4))], "the way back", 0.4):
		return false
	if not await hook_ring(func() -> Vector3: return in_space("chamber", Chamber.NEAR_RING), "the near ring"):
		return false
	return await _up_and_out()


func _up_and_out() -> bool:
	if not await go_to([Vector3(-26, 0, 88), Hoist.SHAFT], "the hoist", 0.4):
		return false
	if not await use("Ride up"):
		return false
	var risen: Callable = func() -> bool:
		return player.global_position.y > 5.9 and not trial.hoist.is_moving()
	if not await until(risen, "the hall", 900):
		return false
	assert_float((trial.get_node(^"Clem") as Node3D).global_position.y).is_greater(5.5)
	await physics_ticks(runner, 60)
	if not await go_to(round_walk(Mill.HOIST_WAY, 0), "the entrance"):
		return false
	if not await go_to([Vector3(-4, 0, 60), Vector3(-4, 0, 55)], "the shutter"):
		return false
	if trial.door.phase == Door.Phase.CLOSED and not await heave_shutter():
		return false
	if not await go_to([Vector3(-4, 0, 50.4), Vector3(-12, 0, 50.2), Vector3(-12, 0, 42),
			Vector3(-12, 0, 35), Vector3(-12, 0, 32.4)], "the waterfall"):
		return false
	# Clem comes home too.
	assert_float((trial.get_node(^"Clem") as Node3D).global_position.distance_to(
			player.global_position)).is_less(8.0)
	await walk_to_3d(runner, player, Vector3(-12, 0, 31), 60, 0.3)
	return true
