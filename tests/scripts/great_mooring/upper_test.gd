extends GameTestSuite
## A working catch opens the raised passage in both directions. The bridge
## still needs both catches, even if the twins have used the shortcut.

const PREVIEW = preload("res://scenes/prototype/great_mooring/expedition.tscn")
const Expedition = preload("res://scripts/great_mooring/expedition.gd")
const Balance = preload("res://scripts/great_mooring/upper/balance.gd")


func test_taking_the_raised_walk_both_ways_keeps_the_catch() -> void:
	var trip: Expedition = auto_free(PREVIEW.instantiate())
	trip.preview_room = 4
	var runner: GdUnitSceneRunner = scene_runner(trip)
	await physics_ticks(runner, 5)
	var hero: Player3D = trip.current.player
	await _move(runner, hero, Vector3(-8.6, 0, 8))
	await _move(runner, hero, Vector3(-8.6, 2, 0))
	assert_bool(hero.is_on_floor()).is_true()
	assert_float(hero.global_position.y).is_greater(1.0)
	await _use(runner)
	assert_int(trip.current.room_id).is_equal(4)
	await _move(runner, hero, Vector3(-8.6, 0, 8))
	# Balance the heavy crate with the light one and a single twin.
	await _move(runner, hero, Vector3(1.8, 0, -1.4))
	await _use(runner)
	await _move(runner, hero, Vector3(-1.8, 0, -1.4))
	await _use(runner)
	await physics_ticks(runner, 36)
	await _use(runner)
	await _move(runner, hero, Vector3(Balance.TRAVEL, 0, 1))
	await physics_ticks(runner, 72)
	assert_bool(trip.current.done("balance")).is_true()
	await _move(runner, hero, Vector3(-8.6, 0, 8))
	await _move(runner, hero, Vector3(-8.6, 2, 0))
	await _use(runner)
	assert_int(trip.current.room_id).is_equal(3)
	assert_bool(hero.is_on_floor()).is_true()
	assert_bool(trip.current.done("sluices")).is_false()
	await _move(runner, hero, Vector3(8.6, 0, -8))
	await _move(runner, hero, Vector3(8.6, 2, 0))
	await _use(runner)
	assert_int(trip.current.room_id).is_equal(4)
	assert_bool(trip.current.done("balance")).is_true()
	assert_bool(hero.is_on_floor()).is_true()


func test_sprinting_cannot_beat_clem_onto_the_breaking_span() -> void:
	var trip: Expedition = auto_free(PREVIEW.instantiate())
	trip.preview_room = 5
	var runner: GdUnitSceneRunner = scene_runner(trip)
	await physics_ticks(runner, 5)
	runner.simulate_action_press("sprint")
	var reached: bool = await walk_until(runner, "move_up",
			func() -> bool: return trip.current.player.global_position.z < 1.0, 480)
	assert_bool(reached).is_true()
	assert_int(trip.current.room_id).is_equal(5)
	assert_float(trip.current.clem.global_position.z).is_less(-6.0)
	var fell: bool = await walk_until(runner, "move_up",
			func() -> bool: return trip.current.room_id != 5, 180)
	runner.simulate_action_release("sprint")
	assert_bool(fell).is_true()
	assert_int(trip.current.room_id).is_equal(6)
	assert_bool(trip.current.done("separated")).is_true()


func test_both_aisles_lead_past_the_streams_without_jumping() -> void:
	var trip: Expedition = auto_free(PREVIEW.instantiate())
	trip.preview_room = 3
	var runner: GdUnitSceneRunner = scene_runner(trip)
	await physics_ticks(runner, 5)
	var hero: Player3D = trip.current.player
	for side: float in [1.0, -1.0]:
		place_player_3d(runner, Vector3(side * 6.2, 0.05, -1))
		await physics_ticks(runner, 5)
		await _move(runner, hero, Vector3(side * 6.2, 0, -8.5))
		await _move(runner, hero, Vector3(0, 0, -10))


func _move(runner: GdUnitSceneRunner, hero: Player3D, target: Vector3) -> void:
	var reached: bool = await walk_to_3d(runner, hero, target, 330, 0.55)
	assert_bool(reached).override_failure_message(
			"Blocked near %s heading to %s" % [hero.global_position, target]).is_true()
	await physics_ticks(runner, 5)


func _use(runner: GdUnitSceneRunner) -> void:
	await walk(runner, "interact", 1)
	await physics_ticks(runner, 6)
