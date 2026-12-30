extends GameTestSuite
## The two wings are independent, and either order must open the way down.

const PREVIEW = preload("res://scenes/prototype/great_mooring/expedition.tscn")
const Expedition = preload("res://scripts/great_mooring/expedition.gd")
const Companion = preload("res://scripts/night/clem_follows.gd")
const Door = preload("res://scripts/great_mooring/lift_door.gd")
const Works = preload("res://scripts/great_mooring/upper/works.gd")
const Sluice = preload("res://scripts/great_mooring/upper/sluices.gd")
const Balance = preload("res://scripts/great_mooring/upper/balance.gd")


func test_water_first() -> void:
	await _both_wings(3)


func test_counterweight_first() -> void:
	await _both_wings(4)


func _both_wings(first: int) -> void:
	var trial: Expedition = auto_free(PREVIEW.instantiate())
	trial.preview_room = 1
	var runner: GdUnitSceneRunner = scene_runner(trial)
	await physics_ticks(runner, 4)
	var mouth: Vector3 = trial.current.to_global(Works.DOOR + Vector3.BACK * 2)
	place_player_3d(runner, mouth + Vector3.UP * 0.04)
	await physics_ticks(runner, 4)
	assert_bool(trial.current.done(Door.DISTURBED)).is_false()
	await _lift(runner, trial, 1.0)
	assert_bool(await walk_to_3d(runner, trial.current.player, Vector3(0, 0, 23))).is_true()
	assert_int(trial.current.room_id).is_equal(2)
	if first == 3:
		await _guard_threshold(runner, trial)
	for wing: int in [first, 7 - first]:
		var entrance: String = "To03" if wing == 3 else "To04"
		var gate: Node3D = trial.current.find_child(entrance, true, false) as Node3D
		await _use(runner, gate.global_position.normalized() * 16.9)
		assert_int(trial.current.room_id).is_equal(wing)
		if wing == 3:
			await _use(runner, Sluice.BRAKE)
			await physics_ticks(runner, 110)
			await _use(runner, Vector3(-4.5, 0, -1))
			await _use(runner, Vector3(4.5, 0, -1))
			assert_bool(trial.current.done("sluices")).is_true()
		else:
			for i: int in 2:
				await _use(runner, Vector3(1.8, 0, -1))
				await physics_ticks(runner, 40)
			await _use(runner, Vector3(-Balance.TRAVEL, 0, 1))
			await physics_ticks(runner, 190)
			assert_bool(trial.current.done("balance")).is_true()
		await _use(runner, Works.DOOR)
		if wing == first:
			assert_int(trial.current.room_id).is_equal(first)
			await _use(runner, Works.HALL)
			assert_int(trial.current.room_id).is_equal(2)
	assert_int(trial.current.room_id).is_equal(5)


func _lift(runner: GdUnitSceneRunner, trial: Expedition, side: float) -> void:
	var player: Player3D = trial.current.player
	var door: Door = trial.get_node(^"LiftDoor") as Door
	var target: Vector3 = door.global_position - Vector3.BACK * side
	# Walking alone stops at the panel. The player chooses when to lift it.
	assert_bool(await walk_to_3d(runner, player, target, 115, 0.2)).is_false()
	assert_float((player.global_position.z - door.global_position.z) * side).is_greater(0.0)
	assert_int(door.phase).is_equal(Door.Phase.CLOSED)
	await walk(runner, "interact", 1)
	assert_bool(player.controls_enabled).is_false()
	for i: int in 240:
		assert_object(player.camera_rig.held_shot()).is_null()
		if player.controls_enabled:
			break
		await physics_ticks(runner, 1)
	assert_bool(player.controls_enabled).is_true()
	assert_bool(trial.current.done(Door.DISTURBED)).is_true()
	assert_int(door.phase).is_equal(Door.Phase.OPEN)
	assert_object(player.camera_rig.held_shot()).is_null()


func _guard_threshold(runner: GdUnitSceneRunner, trial: Expedition) -> void:
	var door: Door = trial.get_node(^"LiftDoor") as Door
	var twin: Crewmate = trial.current.clem
	trial.current.follow = false
	(trial.get_node(^"Companion") as Companion).halt()
	var sill: Vector3 = door.global_position + Vector3.UP * 0.04
	place_player_3d(runner, sill + Vector3.FORWARD * 6)
	twin.global_position = sill + Vector3.BACK * 2
	await physics_ticks(runner, 5)
	assert_int(door.phase).is_equal(Door.Phase.OPEN)
	twin.global_position = sill + Vector3.FORWARD * 3
	await physics_ticks(runner, 8)
	assert_int(door.phase).is_equal(Door.Phase.FALL)
	twin.global_position = sill
	await physics_ticks(runner, 40)
	assert_int(door.phase).is_equal(Door.Phase.OPEN)
	twin.global_position = sill + Vector3.FORWARD * 3
	await physics_ticks(runner, 55)
	assert_int(door.phase).is_equal(Door.Phase.CLOSED)
	trial.current.follow = true
	(trial.get_node(^"Companion") as Companion).join()


func _use(runner: GdUnitSceneRunner, at: Vector3) -> void:
	place_player_3d(runner, at + Vector3.UP * 0.04)
	await physics_ticks(runner, 4)
	await walk(runner, "interact", 1)
	await physics_ticks(runner, 4)


func test_resume_after_reunion_can_secure_chain_and_leave() -> void:
	var path: String = "user://mooring_%s_%d.cfg" % [
		OS.get_environment("TEST_SHARD"), OS.get_process_id()]
	var first: Expedition = auto_free(PREVIEW.instantiate())
	first.resume_trial = false
	first.checkpoint_path = path
	var runner: GdUnitSceneRunner = scene_runner(first)
	await physics_ticks(runner, 4)
	first.current.mark(Door.DISTURBED)
	first.current.mark("clawshot")
	first.current.go(13)
	await physics_ticks(runner, 4)
	first.process_mode = Node.PROCESS_MODE_DISABLED
	first.get_parent().remove_child(first)
	var trial: Expedition = auto_free(PREVIEW.instantiate())
	trial.checkpoint_path = path
	runner = scene_runner(trial)
	await physics_ticks(runner, 4)
	assert_int(trial.current.room_id).is_equal(13)
	assert_bool(trial.current.done("clawshot")).is_true()
	assert_bool(trial.current.done(Door.DISTURBED)).is_true()
	assert_bool(trial.current.clem.visible).is_true()
	await _use(runner, Vector3(10, 0, 1))
	assert_int(trial.current.room_id).is_equal(13)
	for i: int in 3:
		await _use(runner, Vector3(0, 0, 3))
		await physics_ticks(runner, 40)
	await _use(runner, Vector3(-3.5, 0, 3))
	await physics_ticks(runner, 155)
	await _use(runner, Vector3(3.5, 0, 3))
	assert_bool(trial.current.done("restored")).is_true()
	await _use(runner, Vector3(10, 0, 1))
	assert_int(trial.current.room_id).is_equal(2)
	place_player_3d(runner, Vector3(0, 0.04, 25))
	await physics_ticks(runner, 4)
	await _lift(runner, trial, -1.0)
	assert_bool(await walk_to_3d(runner, trial.current.player, Vector3(0, 0, 34))).is_true()
	assert_int(trial.current.room_id).is_equal(1)
	await _use(runner, trial.current.to_global(Vector3(-3, 0, 10)))
	assert_bool(FileAccess.file_exists(path)).is_false()
