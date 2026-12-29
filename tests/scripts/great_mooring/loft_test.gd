extends GameTestSuite

const PREVIEW = preload("res://scenes/prototype/great_mooring/expedition.tscn")
const Trial = preload("res://scripts/great_mooring/expedition.gd")
const Mill = preload("res://scripts/great_mooring/mill_visit.gd")
const Wheel = preload("res://scripts/great_mooring/cistern/great_wheel.gd")


func test_lift_keeps_twins_apart_and_beacons_survive_the_return() -> void:
	var trial: Trial = auto_free(PREVIEW.instantiate())
	trial.preview_room = 9
	var runner: GdUnitSceneRunner = scene_runner(trial)
	await physics_ticks(runner, 4)
	place_player_3d(runner, Wheel.HOIST + Vector3.BACK * -0.8)
	await physics_ticks(runner, 4)
	await walk(runner, "interact", 1)
	await physics_ticks(runner, 6)
	assert_int(trial.current.room_id).is_equal(2)
	var mill: Mill = trial.current as Mill
	if not mill:
		return
	assert_bool(mill.clem.visible).is_false()
	await walk(runner, "interact", 1)
	await physics_ticks(runner, 105)
	assert_bool(mill.near(Mill.LOFT, 1.6)).override_failure_message(
			"Gallery landing was %s" % mill.player.position).is_true()
	assert_bool(await walk_to_3d(runner, mill.player, Mill.SIGNAL)).is_true()
	await walk(runner, "interact", 1)
	assert_bool(mill.done("beacons")).is_true()
	assert_bool(await walk_to_3d(runner, mill.player, Mill.LOFT, 150, 0.6)).is_true()
	await walk(runner, "interact", 1)
	assert_bool(mill.near(Mill.QUAY)).is_true()
	var lift: Node3D = mill.find_child("LiftC", true, false) as Node3D
	assert_bool(await walk_to_3d(runner, mill.player, lift.global_position, 240, 1.7)).is_true()
	await walk(runner, "interact", 1)
	await physics_ticks(runner, 5)
	assert_int(trial.current.room_id).is_equal(9)
	assert_bool(trial.current.done("beacons")).is_true()
	assert_bool(trial.current.near(Wheel.BALCONY)).is_true()
