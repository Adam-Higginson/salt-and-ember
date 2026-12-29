extends GameTestSuite

const PREVIEW = preload("res://scenes/prototype/great_mooring/expedition.tscn")
const Expedition = preload("res://scripts/great_mooring/expedition.gd")
const WheelRoom = preload("res://scripts/great_mooring/cistern/great_wheel.gd")


func test_falling_returns_the_cradle_and_the_player_can_still_cross() -> void:
	var trial: Expedition = auto_free(PREVIEW.instantiate())
	trial.preview_room = 9
	var runner: GdUnitSceneRunner = scene_runner(trial)
	var wheel: WheelRoom = trial.current as WheelRoom
	var player: Player3D = trial.get_node(^"Player") as Player3D
	await physics_ticks(runner, 5)
	# Step off during a ride. The cradle must be callable again from the near side.
	await _board(runner, wheel, player)
	await physics_ticks(runner, 36)
	assert_float(player.global_position.y).is_greater(WheelRoom.BOARDING.y + 0.5)
	place_player_3d(runner, Vector3.DOWN * 5)
	await physics_ticks(runner, 6)
	assert_bool(player.is_on_floor()).is_true()
	assert_bool(wheel.near(wheel.spawn)).is_true()
	assert_bool(wheel.done("clawshot")).is_true()
	await _board(runner, wheel, player)
	for i: int in 720:
		if not wheel.prompt.is_empty() and player.global_position.x > 0:
			break
		await physics_ticks(runner, 1)
	assert_bool(player.is_on_floor()).is_true()
	assert_bool(player.global_position.x > 0).is_true()
	await _hook(runner, wheel)
	assert_bool(wheel.near(WheelRoom.LANDING)).is_true()
	assert_bool(await walk_to_3d(runner, player, WheelRoom.EXIT)).is_true()
	await walk(runner, "interact", 1)
	await physics_ticks(runner, 3)
	assert_int(trial.current.room_id).is_equal(10)


func _board(runner: GdUnitSceneRunner, wheel: WheelRoom, player: Player3D) -> void:
	assert_bool(await walk_to_3d(runner, player, WheelRoom.BOARDING, 150, 0.5)).is_true()
	await physics_ticks(runner, 6)
	await _hook(runner, wheel)
	assert_bool(player.is_on_floor()).is_true()
	assert_bool(not wheel.near(WheelRoom.BOARDING)).is_true()
	await walk(runner, "interact", 1)


func _hook(runner: GdUnitSceneRunner, wheel: WheelRoom) -> void:
	await walk(runner, "interact", 1)
	assert_bool(await signal_within_ticks(runner, wheel.claw.let_go, 150)).is_true()
	await physics_ticks(runner, 8)
