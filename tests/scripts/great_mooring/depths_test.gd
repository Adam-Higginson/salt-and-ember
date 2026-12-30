extends GameTestSuite
## Either way through the Maw must still work after interruption.

const PREVIEW = preload("res://scenes/prototype/great_mooring/expedition.tscn")
const Expedition = preload("res://scripts/great_mooring/expedition.gd")
const Chamber = preload("res://scripts/great_mooring/roots/chain_chamber.gd")
const Maw = preload("res://scripts/great_mooring/roots/guardians_nest.gd")


func test_jet_knocks_player_back_without_losing_bait() -> void:
	var trial: Expedition = auto_free(PREVIEW.instantiate())
	trial.preview_room = 12
	var runner: GdUnitSceneRunner = scene_runner(trial)
	await physics_ticks(runner, 4)
	await _use(runner, Maw.NET)
	await physics_ticks(runner, 195)
	assert_float(trial.current.player.position.z).is_greater(Maw.NET.z + 0.5)
	assert_bool(trial.current.done("fish")).is_true()
	await _use(runner, Maw.PAN)
	assert_bool(trial.current.done("guardian")).is_false()
	await walk(runner, "move_right", 55)
	await physics_ticks(runner, 135)
	assert_bool(trial.current.done("guardian")).is_true()
	place_player_3d(runner, Vector3(0, 0.05, 4))
	await physics_ticks(runner, 5)
	var crossed: bool = await walk_to_3d(runner, trial.current.player, Maw.DOOR, 420)
	assert_bool(crossed).is_true()


func test_spillways_can_finish_after_room_reset_without_bait() -> void:
	var trial: Expedition = auto_free(PREVIEW.instantiate())
	trial.preview_room = 12
	var runner: GdUnitSceneRunner = scene_runner(trial)
	await physics_ticks(runner, 4)
	await _use(runner, Maw.RINGS[1])
	await physics_ticks(runner, 80)
	assert_bool(trial.current.done("sluice1")).is_true()
	assert_bool(trial.current.done("guardian")).is_false()
	trial.current.go(12)
	await physics_ticks(runner, 8)
	await _use(runner, Maw.RINGS[0])
	await physics_ticks(runner, 100)
	assert_bool(trial.current.done("guardian")).is_true()
	assert_bool(trial.current.done("fish")).is_false()


func test_windlass_accepts_a_tap_just_before_the_ratchet_catches() -> void:
	var trial: Expedition = auto_free(PREVIEW.instantiate())
	trial.preview_room = 13
	var runner: GdUnitSceneRunner = scene_runner(trial)
	await physics_ticks(runner, 4)
	await _use(runner, Chamber.WINCH + Vector3.BACK)
	await physics_ticks(runner, 23)
	await walk(runner, "interact", 1)
	await physics_ticks(runner, 85)
	await walk(runner, "interact", 1)
	await physics_ticks(runner, 45)
	await _use(runner, Chamber.LEFT + Vector3.BACK)
	await physics_ticks(runner, 130)
	await _use(runner, Chamber.RIGHT + Vector3.BACK)
	assert_bool(trial.current.done("restored")).is_true()


func test_a_secured_chain_is_still_awake_after_coming_back() -> void:
	var trial: Expedition = auto_free(PREVIEW.instantiate())
	trial.preview_room = 13
	var runner: GdUnitSceneRunner = scene_runner(trial)
	await physics_ticks(runner, 4)
	var hum: ChainHum = trial.current.get_node(^"Hum") as ChainHum
	assert_bool(hum.is_humming).is_false()
	trial.current.mark("restored")
	trial.current.go(13)
	await physics_ticks(runner, 6)
	hum = trial.current.get_node(^"Hum") as ChainHum
	assert_bool(hum.is_humming).is_true()
	await _use(runner, Chamber.LIFT)
	assert_int(trial.current.room_id).is_equal(2)


func test_moving_takes_the_camera_back_from_the_first_look() -> void:
	var trial: Expedition = auto_free(PREVIEW.instantiate())
	trial.preview_room = 13
	var runner: GdUnitSceneRunner = scene_runner(trial)
	await physics_ticks(runner, 4)
	var player: Player3D = trial.current.player
	assert_object(player.camera_rig.held_shot()).is_not_null()
	var start: float = player.global_position.z
	await walk(runner, "move_up", 20)
	assert_object(player.camera_rig.held_shot()).is_null()
	assert_float(player.global_position.z).is_less(start - 0.2)


func _use(runner: GdUnitSceneRunner, at: Vector3) -> void:
	place_player_3d(runner, at + Vector3.UP * 0.04)
	await physics_ticks(runner, 16)
	await walk(runner, "interact", 1)
	await physics_ticks(runner, 4)
