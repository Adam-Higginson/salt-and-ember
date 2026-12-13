extends GameTestSuite
## The officer answers before the other lights, and the chain goes quiet
## before handing over to the break. Old evenings go straight to supper.

const SCENE: String = "res://scenes/prototype/intro/home_waters.tscn"


func before_test() -> void:
	Game.dialogue.reset()


func after_test() -> void:
	Game.dialogue.reset()


func test_the_watch_ends_only_after_the_impossible_answers_and_silence() -> void:
	Game.dialogue.set_flag(&"home_watch_agreed")
	Game.dialogue.set_flag(&"home_lantern_awake")
	Game.dialogue.set_flag(&"home_reported")
	var runner: GdUnitSceneRunner = scene_runner(SCENE)
	var world: HomeWaters = runner.scene() as HomeWaters
	var tending: BuoyTending = world.tending
	var finished: Array[bool] = []
	tending.tended.connect(func() -> void:
		finished.append(Game.dialogue.is_set(&"home_beacon_answered")))
	await _tend(runner, world)
	assert_int(tending.phase).is_equal(BuoyTending.Phase.ANSWERING)
	assert_bool(tending.interact()).is_false()
	var answer: BeaconAnswer = tending.get_node("BeaconAnswer") as BeaconAnswer
	assert_int(answer.beat).is_equal(BeaconAnswer.Beat.CALL)
	assert_bool(tending.chain_hand.is_humming()).is_true()
	answer.advance(BeaconAnswer.WHITE_AT - answer.elapsed)
	assert_int(answer.beat).is_equal(BeaconAnswer.Beat.WHITE)
	answer.advance(BeaconAnswer.ECHO_AT - answer.elapsed)
	assert_int(answer.beat).is_equal(BeaconAnswer.Beat.ECHOES)
	var vale: FarShip = world.get_node(^"FarWorld/Ships/ShipRight") as FarShip
	var heading: float = vale.heading_degrees
	assert_float(vale.speed).is_zero()
	answer.advance(BeaconAnswer.FLARE_AT - answer.elapsed)
	assert_int(answer.beat).is_equal(BeaconAnswer.Beat.FLARE)
	assert_bool(tending.chain_hand.is_humming()).is_true()
	answer.advance(BeaconAnswer.SILENT_AT - answer.elapsed)
	assert_float(vale.speed).is_greater(0.0)
	assert_float(vale.heading_degrees).is_not_equal(heading)
	assert_bool(tending.chain_hand.is_humming()).is_false()
	assert_bool(Game.dialogue.is_set(&"home_beacon_answered")).is_false()
	assert_array(finished).is_empty()
	answer.advance(BeaconAnswer.END_AT - answer.elapsed - 0.02)
	await physics_ticks(runner, 5)
	assert_int(tending.phase).is_equal(BuoyTending.Phase.TENDED)
	assert_array(finished).is_equal([true])
	assert_bool(Game.dialogue.is_set(&"home_buoy_tended")).is_true()


func test_the_watch_without_the_awakened_lantern_keeps_the_original_exit() -> void:
	Game.dialogue.set_flag(&"home_watch_agreed")
	var runner: GdUnitSceneRunner = scene_runner(SCENE)
	var world: HomeWaters = runner.scene() as HomeWaters
	await _tend(runner, world)
	assert_int(world.tending.phase).is_equal(BuoyTending.Phase.TENDED)
	assert_bool(world.tending.chain_hand.is_humming()).is_true()
	assert_bool(Game.dialogue.is_set(&"home_beacon_answered")).is_false()


func test_the_first_watch_waits_for_the_player_to_aim_and_send() -> void:
	for flag: StringName in [&"home_first_watch", &"home_watch_agreed", &"home_reported",
			&"home_lantern_awake", &"home_bell_song"]:
		Game.dialogue.set_flag(flag)
	var runner: GdUnitSceneRunner = scene_runner(SCENE)
	var world: HomeWaters = runner.scene() as HomeWaters
	await _tend(runner, world)
	var tending: BuoyTending = world.tending
	assert_int(tending.phase).is_equal(BuoyTending.Phase.SIGHTING)
	var sight: BeaconSight = tending.get_node(^"BeaconSight") as BeaconSight
	assert_bool(sight.aligned()).is_false()
	assert_bool(tending.interact()).is_true()
	assert_bool(sight.assisted).is_true()
	Input.action_press("interact")
	await physics_ticks(runner, 115)
	Input.action_release("interact")
	assert_bool(sight.aligned()).is_true()
	assert_int(tending.phase).is_equal(BuoyTending.Phase.SIGHTING)
	assert_bool(tending.interact()).is_true()
	assert_int(tending.phase).is_equal(BuoyTending.Phase.ANSWERING)
	assert_bool(tending.interact()).is_false()


func _tend(runner: GdUnitSceneRunner, world: HomeWaters) -> void:
	var tending: BuoyTending = world.tending
	tending.climb_seconds = 0.05
	tending.tie_seconds = 0.05
	tending.rise_seconds = 0.05
	world.boat.global_position = Vector3(-10, 0, -126)
	world.boat.velocity = Vector2.ZERO
	await physics_ticks(runner, 10)
	assert_bool(tending.tie_up()).is_true()
	await physics_ticks(runner, 10)
	assert_bool(tending.use_spot(_spot(tending, BuoySpot.Kind.CHAIN))).is_true()
	assert_bool(tending.use_spot(_spot(tending, BuoySpot.Kind.LAMP))).is_true()
	await physics_ticks(runner, 160)
	assert_bool(tending.is_ready_to_leave()).is_true()
	assert_bool(tending.use_spot(_spot(tending, BuoySpot.Kind.LADDER))).is_true()
	await physics_ticks(runner, 8)


func _spot(tending: BuoyTending, kind: BuoySpot.Kind) -> BuoySpot:
	for spot: BuoySpot in tending.spots:
		if spot.kind == kind:
			return spot
	return null
