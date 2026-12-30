extends MooringSuite
## The rules a player leans on in the Great Mooring: you can't be shut in, hurt by
## a fall the story asks for, or lose what you have done.

const Map = preload("res://scripts/great_mooring/map_data.gd")


func test_the_shutter_never_closes_on_anybody() -> void:
	await open("falls")
	without_guards()
	place_player_3d(runner, Vector3(-4, 6.04, 52.6))
	await physics_ticks(runner, 10)
	if not await heave_shutter():
		return
	var twin: Crewmate = trial.get_node(^"Clem") as Crewmate
	trial.current.companion.halt()
	trial.current.follow = false
	place_player_3d(runner, Vector3(-4, 6.04, 60))
	trial.set_physics_process(false)
	var sill: Vector3 = trial.door.global_position + Vector3.UP * 0.04
	twin.global_position = sill
	await physics_ticks(runner, 40)
	assert_int(trial.door.phase).is_equal(Door.Phase.OPEN)
	twin.global_position = sill + Vector3.BACK * 5
	await physics_ticks(runner, 10)
	assert_int(trial.door.phase).is_equal(Door.Phase.FALL)
	twin.global_position = sill
	await physics_ticks(runner, 40)
	assert_int(trial.door.phase).is_equal(Door.Phase.OPEN)
	twin.global_position = sill + Vector3.BACK * 5
	await physics_ticks(runner, 60)
	assert_int(trial.door.phase).is_equal(Door.Phase.CLOSED)


func test_the_shutter_waits_for_both_guards_and_losing_to_them_starts_again() -> void:
	await open("falls")
	var falls: Falls = trial.spaces["falls"] as Falls
	place_player_3d(runner, Vector3(-4, 6.04, 52.8))
	await physics_ticks(runner, 10)
	await use("Try door")
	await physics_ticks(runner, 5)
	assert_int(trial.door.phase).is_equal(Door.Phase.CLOSED)
	assert_bool(falls.is_fighting()).is_true()
	# Its claw is stuck, so the blow counts, but one opening is never enough.
	falls.guards[0].cycle.tire()
	falls.guards[0].take_strike(Vector3.ZERO, 999)
	assert_bool(falls.guards[0].is_dead()).is_false()
	assert_bool(falls.guards[0].cycle.is_open()).is_false()
	assert_bool(falls.guards[0].is_wrenching()).is_true()
	falls.guards[0].cycle.tire()
	falls.guards[0].take_strike(Vector3.ZERO, 999)
	await physics_ticks(runner, 2)
	assert_int(falls.guards.size()).is_equal(1)
	assert_bool(trial.done(Falls.CLEARED)).is_false()
	(player.get_node(^"Duellist") as Duellist).receive_hit(99, player.global_position + Vector3.FORWARD)
	await try_again(runner)
	await physics_ticks(runner, 30)
	# Back up the stair with the one still standing at its post, and the other still beaten.
	assert_float(player.global_position.distance_to(Falls.WAKES_AT)).is_less(1.0)
	assert_int(_halves()).is_greater(1)
	assert_int(falls.guards.size()).is_equal(1)
	assert_bool(falls.is_fighting()).is_false()
	# Cut late, its claw is out of the sand already, and doesn't go back in to come out again.
	falls.guards[0].cycle.tire()
	falls.guards[0].cycle.tick(falls.guards[0].cycle.opening_seconds * 0.7)
	assert_bool(falls.guards[0].take_strike(Vector3.ZERO, 999)).is_true()
	assert_bool(falls.guards[0].is_wrenching()).is_false()
	falls.guards[0].cycle.tire()
	falls.guards[0].take_strike(Vector3.ZERO, 999)
	await physics_ticks(runner, 2)
	assert_bool(trial.done(Falls.CLEARED)).is_true()
	assert_bool(falls.is_guarded()).is_false()


func test_the_wheels_are_locked_until_somebody_holds_the_plate() -> void:
	await open("sluices")
	var room: Sluices = trial.current as Sluices
	var before: Array[bool] = room.pouring.duplicate()
	if not await go_to([in_space("sluices", Sluices.WHEELS[1] + Vector3.BACK * 1.2)], "a wheel", 0.4):
		return
	await use("Turn")
	await physics_ticks(runner, 40)
	assert_array(room.pouring).is_equal(before)
	if not await go_to([in_space("sluices", Sluices.PLATE)], "the plate", 0.4):
		return
	await use("Call Clem")
	# Either order works, and every turn can be undone.
	for wheel: int in [0, 0, 0, 1]:
		await go_to([in_space("sluices", Sluices.WHEELS[wheel] + Vector3.BACK * 1.2)], "a wheel", 0.4)
		await physics_ticks(runner, 120)
		await use("Turn")
		await physics_ticks(runner, 90)
	assert_bool(trial.done("sluices")).is_true()


func test_dropping_through_the_rail_into_the_deep_water_is_free() -> void:
	await open("well")
	var hall: Mill = mill()
	trial.flags["loft"] = true
	hall.restore()
	var gate: float = TAU * (Mill.Deck.GATE + 0.5) / Mill.Deck.COUNT
	place_player_3d(runner, in_space("mill", Mill.on_walk(gate) + Vector3.UP * 0.05))
	await physics_ticks(runner, 10)
	var whole: int = _halves()
	await walk_to_3d(runner, player, in_space("mill", Mill.on_walk(gate, 9.5)), 90, 0.4)
	await until(func() -> bool: return player.is_on_floor() and player.global_position.y < 0.0, "the drop")
	assert_int(_halves()).is_equal(whole)
	# And there is a way out of the water, up by the stair.
	assert_bool(await go_to([in_space("mill", Mill.on_wheel(Vector3(-7, 0, 0))),
			in_space("mill", Mill.on_wheel(Vector3(-13, 0, 0)))], "out of the water")).is_true()
	assert_float(player.global_position.y).is_greater(-1.2)


func test_bait_ends_the_maw_too_and_a_blast_never_costs_the_fish() -> void:
	await open("nest")
	var nest: Nest = trial.spaces["nest"] as Nest
	if not await go_to([in_space("nest", Nest.NET + Vector3(0, 0, 1.4))], "the net", 0.5):
		return
	await use("Take")
	await until(func() -> bool: return nest._splash > 0.0, "a blast")
	await physics_ticks(runner, 60)
	assert_bool(trial.done("fish")).is_true()
	place_player_3d(runner, in_space("nest", Nest.PAN + Vector3(0, 0.05, 1.5)))
	await physics_ticks(runner, 4)
	await use("Put down")
	await until(func() -> bool: return trial.done("nest"), "the teeth lift", 400)
	await physics_ticks(runner, 80)
	assert_bool(nest._jet.visible or nest._pool.visible).override_failure_message(
			"the Maw's water hangs in the air after it is beaten").is_false()
	assert_bool(await go_to([in_space("nest", Vector3(0, 0, 4)),
			in_space("nest", Vector3(0, 0, -11))], "through the teeth")).is_true()


func test_the_cradle_gives_whoever_rode_it_down_time_to_step_off() -> void:
	await open("well")
	var hall: Mill = trial.spaces["mill"] as Mill
	trial.set_physics_process(false)
	player.set_physics_process(false)
	hall._turned = Mill.LOW_STOP - 0.01
	hall._rest = 0.0
	hall._place_cradle()
	player.global_position = hall._cradle.global_position + Vector3.UP * 0.2
	assert_bool(hall.is_aboard()).is_true()
	hall._turn_cradle(0.05)
	hall._turn_cradle(0.05)
	assert_float(hall._rest).is_greater(3.0)
	# Off and on again, they want to go.
	player.global_position += Vector3.UP * 5.0
	hall._turn_cradle(0.05)
	player.global_position -= Vector3.UP * 5.0
	hall._turn_cradle(0.05)
	assert_float(hall._rest).is_less_equal(1.0)


func test_a_slipping_windlass_shows_who_is_needed_and_how_to_fetch_them() -> void:
	await open("chamber")
	var hoist: Hoist = trial.hoist
	if not await until(func() -> bool: return hoist.has_clem, "Clem on the hoist"):
		return
	# With nobody on the deck there is nobody to show, and it is asked again next time.
	hoist.has_clem = false
	assert_bool(hoist.show_clem()).is_false()
	assert_bool(hoist.is_wanted).is_false()
	hoist.has_clem = true
	place_player_3d(runner, in_space("chamber", Chamber.WINCH + Vector3(0.6, 0, 1.2)))
	await physics_ticks(runner, 4)
	if not await sights_seen("the first look at the chain"):
		return
	if not await use("Turn"):
		return
	if not await until(func() -> bool: return hoist.is_seen_above, "the look at Clem"):
		return
	assert_bool(hoist.is_wanted).is_true()
	# The hall has to be there to be looked at.
	await physics_ticks(runner, 2)
	assert_bool(trial.spaces["mill"].visible).is_true()
	if not await until(func() -> bool: return player.controls_enabled, "the look to end"):
		return
	assert_bool(trial.spaces["mill"].visible).is_false()
	place_player_3d(runner, Hoist.CALL + Vector3(0.3, 0.1, 1.2))
	await use("Pull")
	await until(func() -> bool: return trial.done("clem_back"), "Clem brought down")


# It is a shape and no more, so nobody may see it from close to, however fast they run.
func test_nobody_running_down_the_stair_catches_what_went_by() -> void:
	await open("nest")
	place_player_3d(runner, Vector3(11.0, -0.9, 91.2))
	await physics_ticks(runner, 6)
	runner.simulate_action_press("sprint")
	player.camera_rig.yaw = CameraRig.yaw_along(Vector3.BACK)
	runner.simulate_action_press("move_up")
	var nearest: float = INF
	var was_seen: bool = false
	for i: int in 260:
		await physics_ticks(runner, 1)
		var shape: Node3D = trial.spaces["nest"].get_node_or_null(^"GoneBy") as Node3D
		if shape:
			was_seen = true
			nearest = minf(nearest, shape.global_position.z - player.global_position.z)
	runner.simulate_action_release("move_up")
	runner.simulate_action_release("sprint")
	assert_bool(was_seen).is_true()
	assert_float(nearest).is_greater(4.0)
	assert_object(trial.spaces["nest"].get_node_or_null(^"GoneBy")).is_null()


func test_the_hoist_waits_for_whoever_is_under_it() -> void:
	await open("nest")
	var hoist: Hoist = trial.hoist
	place_player_3d(runner, Hoist.SHAFT + Vector3(0, Hoist.FOOT + 0.1, 0))
	await physics_ticks(runner, 4)
	hoist._move(Hoist.FOOT)
	await physics_ticks(runner, 420)
	assert_float(hoist._level).is_greater(player.global_position.y + 1.5)
	assert_float(player.global_position.y).is_greater(Hoist.FOOT - 0.5)
	place_player_3d(runner, Hoist.SHAFT + Vector3(-3.5, Hoist.FOOT + 0.1, 0))
	await until(func() -> bool: return not hoist.is_moving(), "the hoist comes down")


func test_the_rooms_are_built_from_the_map_that_was_checked() -> void:
	var map: Dictionary = JSON.parse_string(
			FileAccess.get_file_as_string("res://tools/mooring/map.json"))
	var rows: Array = map["spaces"]
	assert_int(rows.size()).is_equal(Map.ROOMS.size())
	for row: Dictionary in rows:
		var built: Array = Map.ROOMS[row["id"]]
		var at: Array = row.get("box", row.get("disc"))
		# A round room is as deep as it is wide.
		assert_array(built).override_failure_message(
				"%s has moved: run tools/mooring/map.py --write" % row["id"]).is_equal(
				[at[0], at[1], at[2], at.back(), row.get("yaw", 0.0), row.get("walk", row["floor"]),
				row["floor"], row["top"]])


func test_the_teeth_and_the_rock_beside_them_stop_you() -> void:
	await open("nest")
	trial.set_physics_process(false)
	for x: float in [0.0, 1.6]:
		place_player_3d(runner, in_space("nest", Vector3(x, 0.05, 2)))
		await physics_ticks(runner, 4)
		assert_bool(await walk_to_3d(runner, player, in_space("nest", Vector3(x, 0, -5)), 110, 0.5)).is_false()


func test_a_fall_puts_you_back_in_the_same_room() -> void:
	await open("nest")
	place_player_3d(runner, in_space("nest", Vector3(4, 0.05, 2.0)))
	await physics_ticks(runner, 30)
	var edge: Vector3 = in_space("nest", Vector3(4, 0, -0.6))
	await walk_to_3d(runner, player, edge, 60, 0.2)
	await physics_ticks(runner, 120)
	assert_float(player.global_position.y).is_greater(-9.3)
	assert_bool(player.controls_enabled).is_true()
	assert_str(trial.space).is_equal("nest")


func test_missing_the_chain_chambers_gap_puts_you_back_on_its_own_floor() -> void:
	await open("chamber")
	if not await go_to([in_space("chamber", Vector3(-3, 0, 6))], "the gap", 0.4):
		return
	await walk_to_3d(runner, player, in_space("chamber", Vector3(-6, 0, 6)), 60, 0.3)
	await until(func() -> bool: return player.global_position.y < -9.6, "the fall")
	await until(func() -> bool: return player.is_on_floor() and player.controls_enabled, "the way back")
	assert_str(trial.space).is_equal("chamber")
	assert_float(player.global_position.y).is_greater(-9.2)
	assert_float((trial.spaces["chamber"] as Chamber).here().x).is_greater(Chamber.GAP.y)


func test_moving_takes_the_camera_back_from_the_first_look() -> void:
	await open("chamber")
	assert_object(player.camera_rig.held_shot()).is_not_null()
	var start: Vector3 = player.global_position
	await walk(runner, "move_up", 20)
	assert_object(player.camera_rig.held_shot()).is_null()
	assert_float(player.global_position.distance_to(start)).is_greater(0.2)


func test_no_room_talks_in_pop_ups() -> void:
	# Hints were messages once. Only the short button prompt is left.
	for one: Node3D in (await _spaces()):
		assert_bool(one.has_signal(&"message_sent")).is_false()


func _spaces() -> Array[Node3D]:
	await open("falls")
	var all: Array[Node3D] = []
	all.assign(trial.spaces.values())
	return all


func test_clem_steps_aside_instead_of_being_walked_through() -> void:
	await open("sluices")
	await physics_ticks(runner, 30)
	var clem: Node3D = trial._clem
	var from: Vector3 = player.global_position
	var ahead: Vector3 = (in_space("sluices", Sluices.PLATE) - from).slide(Vector3.UP).normalized()
	clem.global_position = from + ahead * 2.0
	var nearest: Array[float] = [INF]
	var measure: Callable = func() -> void:
		nearest[0] = minf(nearest[0], (clem.global_position - player.global_position)
				.slide(Vector3.UP).length())
	get_tree().physics_frame.connect(measure)
	await go_to([from + ahead * 4.0], "running at Clem")
	get_tree().physics_frame.disconnect(measure)
	assert_float(nearest[0]).override_failure_message(
			"They came within %.2f m" % nearest[0]).is_greater(0.4)
	assert_float(absf(clem.global_position.y - from.y)).is_less(0.5)
